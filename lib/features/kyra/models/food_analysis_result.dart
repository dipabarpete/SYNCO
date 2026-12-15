import 'dart:convert';

/// Strips Markdown formatting symbols (`**`, `*`, `#`, backticks) and converts
/// leading `- ` list markers into clean bullet points (`• `).
String sanitizeAiText(String input) {
  if (input.isEmpty) return '';
  var out = input
      .replaceAll('**', '')
      .replaceAll('__', '')
      .replaceAll('`', '');
  // Remove Markdown heading hashes at line starts.
  out = out.replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '');
  // Convert leading "- " or "* " bullets into clean "• ".
  out = out.replaceAll(RegExp(r'^\s*[-*]\s+', multiLine: true), '• ');
  // Remove any remaining stray single asterisks used for emphasis.
  out = out.replaceAll('*', '');
  return out.trim();
}

enum FoodVerdict {
  good,
  okay,
  avoid;

  static FoodVerdict fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'good':
        return FoodVerdict.good;
      case 'avoid':
        return FoodVerdict.avoid;
      default:
        return FoodVerdict.okay;
    }
  }

  String get label {
    switch (this) {
      case FoodVerdict.good:
        return 'Good for you';
      case FoodVerdict.okay:
        return 'Okay in moderation';
      case FoodVerdict.avoid:
        return 'Better to avoid';
    }
  }
}

class FoodNutrition {
  final String calories;
  final String protein;
  final String carbs;
  final String sugar;
  final String fat;
  final String fiber;
  final String sodium;

  const FoodNutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.sugar,
    required this.fat,
    required this.fiber,
    required this.sodium,
  });

  factory FoodNutrition.fromMap(Map<String, dynamic>? map) {
    String clean(String key) {
      final v = map?[key]?.toString().trim() ?? '';
      return v.isEmpty ? '--' : sanitizeAiText(v);
    }

    return FoodNutrition(
      calories: clean('calories'),
      protein: clean('protein'),
      carbs: clean('carbs'),
      sugar: clean('sugar'),
      fat: clean('fat'),
      fiber: clean('fiber'),
      sodium: clean('sodium'),
    );
  }
}

/// Structured, report-personalized food scan response.
class FoodAnalysisResult {
  final bool isFood;
  final String foodName;
  final String description;
  final FoodVerdict verdict;
  final String verdictReason;
  final List<String> whyForYou;
  final FoodNutrition nutrition;
  final String portion;
  final List<String> healthierWay;
  final List<String> betterAlternatives;
  final String tip;
  final bool isPartial;

  const FoodAnalysisResult({
    this.isFood = true,
    required this.foodName,
    required this.description,
    required this.verdict,
    required this.verdictReason,
    required this.whyForYou,
    required this.nutrition,
    required this.portion,
    required this.healthierWay,
    required this.betterAlternatives,
    required this.tip,
    this.isPartial = false,
  });

  /// Parses raw Gemini output tolerantly: strips code fences, repairs
  /// truncated JSON when possible, and falls back to partial data.
  factory FoodAnalysisResult.fromRawResponse(String raw) {
    final cleaned = _stripCodeFences(raw);
    final decoded = _tryDecodeWithRepair(cleaned);
    if (decoded != null) {
      return _fromMap(decoded, isPartial: false);
    }

    // Partial/regex fallback if JSON was severely truncated.
    final fallbackMap = _extractPartialFields(cleaned);
    if (fallbackMap.isNotEmpty) {
      return _fromMap(fallbackMap, isPartial: true);
    }

    return FoodAnalysisResult(
      isFood: true,
      foodName: 'Scanned Meal',
      description: sanitizeAiText(cleaned).isNotEmpty
          ? sanitizeAiText(cleaned)
          : 'Could not read all nutrition details from this image.',
      verdict: FoodVerdict.okay,
      verdictReason: 'General portion guidance shown.',
      whyForYou: const [
        'Keep portions balanced with protein and fiber to support steady blood sugar.',
      ],
      nutrition: FoodNutrition.fromMap(null),
      portion: '1 moderate serving',
      healthierWay: const [],
      betterAlternatives: const [],
      tip: 'Pair carbohydrates with protein or healthy fats.',
      isPartial: true,
    );
  }

  static FoodAnalysisResult _fromMap(
    Map<String, dynamic> map, {
    required bool isPartial,
  }) {
    final rawWhy = (map['whyForYou'] as List?) ?? const [];
    final whyList = rawWhy
        .map((e) => sanitizeAiText(e.toString()))
        .where((e) => e.isNotEmpty)
        .take(4)
        .toList();

    final rawHealthier = (map['healthierWay'] as List?) ?? const [];
    final healthierList = rawHealthier
        .map((e) => sanitizeAiText(e.toString()))
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();

    final rawAlts = (map['betterAlternatives'] as List?) ?? const [];
    final altsList = rawAlts
        .map((e) => sanitizeAiText(e.toString()))
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();

    final nutritionRaw = map['nutrition'];
    final nutritionMap = nutritionRaw is Map
        ? Map<String, dynamic>.from(nutritionRaw)
        : null;

    final isFoodRaw = map['isFood'];
    final isFood = isFoodRaw is bool ? isFoodRaw : true;
    final name = sanitizeAiText(map['foodName']?.toString() ?? '');
    final desc = sanitizeAiText(
      (map['description'] ?? map['summary'])?.toString() ?? '',
    );
    final verdictReason = sanitizeAiText(map['verdictReason']?.toString() ?? '');
    final portion = sanitizeAiText(map['portion']?.toString() ?? '');
    final tip = sanitizeAiText(map['tip']?.toString() ?? '');

    return FoodAnalysisResult(
      isFood: isFood,
      foodName: name.isEmpty ? 'Scanned Meal' : name,
      description: desc.isEmpty
          ? 'Nutrition overview generated for your wellness profile.'
          : desc,
      verdict: FoodVerdict.fromString(map['verdict']?.toString()),
      verdictReason: verdictReason.isEmpty
          ? 'Evaluated against your current health profile.'
          : verdictReason,
      whyForYou: whyList,
      nutrition: FoodNutrition.fromMap(nutritionMap),
      portion: portion.isEmpty ? '1 moderate serving' : portion,
      healthierWay: healthierList,
      betterAlternatives: altsList,
      tip: tip,
      isPartial: isPartial,
    );
  }

  static String _stripCodeFences(String raw) {
    var trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      trimmed = trimmed
          .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    return trimmed;
  }

  static Map<String, dynamic>? _tryDecodeWithRepair(String text) {
    final start = text.indexOf('{');
    if (start == -1) return null;
    var candidate = text.substring(start).trim();

    try {
      final parsed = jsonDecode(candidate);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {
      // Attempt structural repair for truncated JSON.
    }

    // Remove trailing comma before attempting closure.
    candidate = candidate.replaceFirst(RegExp(r',\s*$'), '');

    var inString = false;
    var escaped = false;
    final stack = <String>[];

    for (var i = 0; i < candidate.length; i++) {
      final ch = candidate[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (ch == r'\') {
        escaped = true;
        continue;
      }
      if (ch == '"') {
        inString = !inString;
        continue;
      }
      if (inString) continue;
      if (ch == '{') {
        stack.add('}');
      } else if (ch == '[') {
        stack.add(']');
      } else if ((ch == '}' || ch == ']') && stack.isNotEmpty) {
        stack.removeLast();
      }
    }

    final repaired = StringBuffer(candidate);
    if (inString) repaired.write('"');
    while (stack.isNotEmpty) {
      repaired.write(stack.removeLast());
    }

    try {
      final parsed = jsonDecode(repaired.toString());
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {
      // Fall back to regex field extraction.
    }
    return null;
  }

  static Map<String, dynamic> _extractPartialFields(String text) {
    final result = <String, dynamic>{};
    String? matchStr(String key) {
      final m = RegExp('"$key"\\s*:\\s*"([^"]*)"').firstMatch(text);
      return m?.group(1);
    }

    final foodName = matchStr('foodName');
    final description = matchStr('description') ?? matchStr('summary');
    final verdict = matchStr('verdict');
    final verdictReason = matchStr('verdictReason');
    final portion = matchStr('portion');
    final tip = matchStr('tip');

    if (foodName != null) result['foodName'] = foodName;
    if (description != null) result['description'] = description;
    if (verdict != null) result['verdict'] = verdict;
    if (verdictReason != null) result['verdictReason'] = verdictReason;
    if (portion != null) result['portion'] = portion;
    if (tip != null) result['tip'] = tip;
    return result;
  }
}
