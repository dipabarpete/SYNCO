class DoctorDietMealItem {
  final String foodName;
  final String quantity;
  final String instructions;
  final String alternatives;

  const DoctorDietMealItem({
    required this.foodName,
    this.quantity = '',
    this.instructions = '',
    this.alternatives = '',
  });

  factory DoctorDietMealItem.fromMap(Map<String, dynamic> map) {
    return DoctorDietMealItem(
      foodName: (map['foodName'] ?? map['food'] ?? map['name'] ?? '').toString().trim(),
      quantity: (map['quantity'] ?? map['portion'] ?? '').toString().trim(),
      instructions: (map['instructions'] ?? map['notes'] ?? '').toString().trim(),
      alternatives: (map['alternatives'] ?? map['alternative'] ?? '').toString().trim(),
    );
  }

  bool get isNotEmpty => foodName.isNotEmpty;
}

class DoctorDietMealSection {
  final String mealSection;
  final List<DoctorDietMealItem> items;

  const DoctorDietMealSection({
    required this.mealSection,
    required this.items,
  });

  factory DoctorDietMealSection.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];
    final parsedItems = <DoctorDietMealItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          final item = DoctorDietMealItem.fromMap(Map<String, dynamic>.from(raw));
          if (item.isNotEmpty) parsedItems.add(item);
        } else if (raw is String && raw.trim().isNotEmpty) {
          parsedItems.add(DoctorDietMealItem(foodName: raw.trim()));
        }
      }
    }
    return DoctorDietMealSection(
      mealSection: (map['mealSection'] ?? map['section'] ?? map['meal'] ?? '').toString().trim(),
      items: parsedItems,
    );
  }

  bool get hasItems => mealSection.isNotEmpty && items.isNotEmpty;
}

class DoctorDietPlan {
  static const List<String> canonicalOrder = [
    'Early Morning',
    'Breakfast',
    'Mid-Morning',
    'Lunch',
    'Evening Snack',
    'Dinner',
    'Bedtime',
  ];

  final List<DoctorDietMealSection> meals;
  final List<String> restrictions;
  final List<String> foodsToAvoid;
  final String hydrationGuidance;
  final String generalAdvice;
  final String? startDate;
  final String? endDate;

  const DoctorDietPlan({
    this.meals = const [],
    this.restrictions = const [],
    this.foodsToAvoid = const [],
    this.hydrationGuidance = '',
    this.generalAdvice = '',
    this.startDate,
    this.endDate,
  });

  bool get hasData =>
      meals.any((m) => m.hasItems) ||
      restrictions.isNotEmpty ||
      foodsToAvoid.isNotEmpty ||
      hydrationGuidance.isNotEmpty ||
      generalAdvice.isNotEmpty;

  /// Returns non-empty meal sections sorted in canonical daily meal order.
  List<DoctorDietMealSection> get orderedNonEmptyMeals {
    final nonEmpty = meals.where((m) => m.hasItems).toList();
    nonEmpty.sort((a, b) {
      final ia = _orderIndex(a.mealSection);
      final ib = _orderIndex(b.mealSection);
      return ia.compareTo(ib);
    });
    return nonEmpty;
  }

  static int _orderIndex(String section) {
    final norm = section.trim().toLowerCase();
    for (var i = 0; i < canonicalOrder.length; i++) {
      if (canonicalOrder[i].toLowerCase() == norm) return i;
    }
    return canonicalOrder.length;
  }

  factory DoctorDietPlan.fromDynamic(dynamic raw) {
    if (raw is! Map) return const DoctorDietPlan();
    final map = Map<String, dynamic>.from(raw);

    final parsedMeals = <DoctorDietMealSection>[];
    final rawMeals = map['meals'];
    if (rawMeals is List) {
      for (final entry in rawMeals) {
        if (entry is Map) {
          final sec = DoctorDietMealSection.fromMap(Map<String, dynamic>.from(entry));
          if (sec.hasItems) parsedMeals.add(sec);
        }
      }
    } else if (rawMeals is Map) {
      // Defensive support for legacy map-keyed meals if any exist.
      for (final entry in rawMeals.entries) {
        if (entry.value is List) {
          final sec = DoctorDietMealSection.fromMap({
            'mealSection': entry.key.toString(),
            'items': entry.value,
          });
          if (sec.hasItems) parsedMeals.add(sec);
        }
      }
    }

    List<String> stringList(dynamic v) {
      if (v is List) {
        return v
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
      if (v is String && v.trim().isNotEmpty) {
        return v
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
      return const [];
    }

    String? cleanDate(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return DoctorDietPlan(
      meals: parsedMeals,
      restrictions: stringList(map['restrictions']),
      foodsToAvoid: stringList(map['foodsToAvoid']),
      hydrationGuidance: (map['hydrationGuidance'] ?? '').toString().trim(),
      generalAdvice: (map['generalAdvice'] ?? map['advice'] ?? '').toString().trim(),
      startDate: cleanDate(map['startDate']),
      endDate: cleanDate(map['endDate']),
    );
  }
}
