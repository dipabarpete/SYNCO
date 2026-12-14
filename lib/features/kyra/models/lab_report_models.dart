enum RangeStatus {
  low,
  normal,
  high,
  veryAbnormal,
  cannotAssess,
}

class LabTestItem {
  final String testName;
  final double? value;
  final String rawValue;
  final String unit;
  final String rangeText;
  final double? minRange;
  final double? maxRange;
  final String? reportDate;
  final bool isNutrient;

  const LabTestItem({
    required this.testName,
    required this.value,
    required this.rawValue,
    this.unit = '',
    this.rangeText = '',
    this.minRange,
    this.maxRange,
    this.reportDate,
    this.isNutrient = false,
  });

  /// Compares [value] strictly against the report's own [minRange]/[maxRange]
  /// in code. No range or unparseable value -> [RangeStatus.cannotAssess].
  RangeStatus get status {
    final v = value;
    if (v == null || (minRange == null && maxRange == null)) {
      return RangeStatus.cannotAssess;
    }
    if (minRange != null && v < minRange!) {
      final minVal = minRange!;
      if (minVal > 0 && v < minVal * 0.7) {
        return RangeStatus.veryAbnormal;
      }
      if (minVal == 0 && v < -1) {
        return RangeStatus.veryAbnormal;
      }
      return RangeStatus.low;
    }
    if (maxRange != null && v > maxRange!) {
      final maxVal = maxRange!;
      if (maxVal > 0 && v > maxVal * 1.3) {
        return RangeStatus.veryAbnormal;
      }
      return RangeStatus.high;
    }
    return RangeStatus.normal;
  }

  /// Calls it a deficiency ONLY if it is a nutrient and its value is low.
  String get summaryLabel {
    switch (status) {
      case RangeStatus.cannotAssess:
        return 'Cannot assess';
      case RangeStatus.normal:
        return 'Normal';
      case RangeStatus.low:
        return isNutrient ? 'LOW (Deficiency)' : 'LOW';
      case RangeStatus.high:
        return 'HIGH';
      case RangeStatus.veryAbnormal:
        final isBelow = minRange != null && (value ?? 0) < minRange!;
        if (isBelow) {
          return isNutrient ? 'LOW (Deficiency - Very abnormal)' : 'LOW (Very abnormal)';
        }
        return 'HIGH (Very abnormal)';
    }
  }

  LabTestItem copyWith({
    String? testName,
    double? value,
    bool clearValue = false,
    String? rawValue,
    String? unit,
    String? rangeText,
    double? minRange,
    bool clearMinRange = false,
    double? maxRange,
    bool clearMaxRange = false,
    String? reportDate,
    bool? isNutrient,
  }) {
    return LabTestItem(
      testName: testName ?? this.testName,
      value: clearValue ? null : (value ?? this.value),
      rawValue: rawValue ?? this.rawValue,
      unit: unit ?? this.unit,
      rangeText: rangeText ?? this.rangeText,
      minRange: clearMinRange ? null : (minRange ?? this.minRange),
      maxRange: clearMaxRange ? null : (maxRange ?? this.maxRange),
      reportDate: reportDate ?? this.reportDate,
      isNutrient: isNutrient ?? this.isNutrient,
    );
  }

  Map<String, dynamic> toMap() => {
        'testName': testName,
        'value': value,
        'rawValue': rawValue,
        'unit': unit,
        'rangeText': rangeText,
        'minRange': minRange,
        'maxRange': maxRange,
        'reportDate': reportDate,
        'isNutrient': isNutrient,
      };

  factory LabTestItem.fromMap(Map<String, dynamic> map) {
    final parsedRange = parseRange(map['rangeText']?.toString() ?? '');
    return LabTestItem(
      testName: map['testName']?.toString() ??
          map['test']?.toString() ??
          'Unknown test',
      value: _toDouble(map['value']) ?? _toDouble(map['rawValue']),
      rawValue: map['rawValue']?.toString() ??
          (map['value']?.toString() ?? ''),
      unit: map['unit']?.toString() ?? '',
      rangeText: map['rangeText']?.toString() ??
          map['range']?.toString() ??
          '',
      minRange: _toDouble(map['minRange']) ?? parsedRange.$1,
      maxRange: _toDouble(map['maxRange']) ?? parsedRange.$2,
      reportDate: map['reportDate']?.toString() ?? map['date']?.toString(),
      isNutrient: map['isNutrient'] == true ||
          _looksLikeNutrient(
            map['testName']?.toString() ?? map['test']?.toString() ?? '',
          ),
    );
  }

  static (double?, double?) parseRange(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return (null, null);

    final dashMatch = RegExp(
      r'(-?\d+(?:\.\d+)?)\s*(?:-|–|to)\s*(-?\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (dashMatch != null) {
      return (
        double.tryParse(dashMatch.group(1)!),
        double.tryParse(dashMatch.group(2)!),
      );
    }

    final ltMatch = RegExp(r'(?:<|<=|up to)\s*(-?\d+(?:\.\d+)?)',
            caseSensitive: false)
        .firstMatch(cleaned);
    if (ltMatch != null) {
      return (null, double.tryParse(ltMatch.group(1)!));
    }

    final gtMatch =
        RegExp(r'(?:>|>=)\s*(-?\d+(?:\.\d+)?)').firstMatch(cleaned);
    if (gtMatch != null) {
      return (double.tryParse(gtMatch.group(1)!), null);
    }

    return (null, null);
  }

  static bool _looksLikeNutrient(String testName) {
    final lower = testName.toLowerCase();
    const keywords = [
      'vitamin',
      'vit ',
      'iron',
      'ferritin',
      'b12',
      'folate',
      'folic',
      'calcium',
      'magnesium',
      'zinc',
      'potassium',
      'sodium',
      'selenium',
      'iodine',
    ];
    return keywords.any(lower.contains);
  }

  static double? _toDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    final str = raw.toString().trim().replaceAll(',', '');
    return double.tryParse(str);
  }
}

class LabSafetyAnswers {
  final String pregnancyStatus; // 'No', 'Yes', 'Not sure'
  final bool hasHeartBpSugarProblem;
  final bool heartBpSugarClearedByDoctor;
  final bool hasInjury;
  final bool injuryClearedByDoctor;
  final String medicines;
  final List<String> foodAllergies;
  final String foodPreference; // 'Vegetarian', 'Non-vegetarian'
  final bool hasEatingDisorderHistory;
  final bool? doctorAdvisedPlan;
  final String? dietAdvised;
  final String? exerciseAdvised;

  const LabSafetyAnswers({
    this.pregnancyStatus = 'No',
    this.hasHeartBpSugarProblem = false,
    this.heartBpSugarClearedByDoctor = false,
    this.hasInjury = false,
    this.injuryClearedByDoctor = false,
    this.medicines = '',
    this.foodAllergies = const [],
    this.foodPreference = 'Vegetarian',
    this.hasEatingDisorderHistory = false,
    this.doctorAdvisedPlan,
    this.dietAdvised,
    this.exerciseAdvised,
  });

  Map<String, dynamic> toMap() => {
        'pregnancyStatus': pregnancyStatus,
        'hasHeartBpSugarProblem': hasHeartBpSugarProblem,
        'heartBpSugarClearedByDoctor': heartBpSugarClearedByDoctor,
        'hasInjury': hasInjury,
        'injuryClearedByDoctor': injuryClearedByDoctor,
        'medicines': medicines,
        'foodAllergies': foodAllergies,
        'foodPreference': foodPreference,
        'hasEatingDisorderHistory': hasEatingDisorderHistory,
        'doctorAdvisedPlan': doctorAdvisedPlan,
        'dietAdvised': dietAdvised,
        'exerciseAdvised': exerciseAdvised,
      };

  factory LabSafetyAnswers.fromMap(Map<String, dynamic> map) {
    return LabSafetyAnswers(
      pregnancyStatus: map['pregnancyStatus']?.toString() ?? 'No',
      hasHeartBpSugarProblem: map['hasHeartBpSugarProblem'] == true,
      heartBpSugarClearedByDoctor: map['heartBpSugarClearedByDoctor'] == true,
      hasInjury: map['hasInjury'] == true,
      injuryClearedByDoctor: map['injuryClearedByDoctor'] == true,
      medicines: map['medicines']?.toString() ?? '',
      foodAllergies: (map['foodAllergies'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      foodPreference: map['foodPreference']?.toString() ?? 'Vegetarian',
      hasEatingDisorderHistory: map['hasEatingDisorderHistory'] == true,
      doctorAdvisedPlan: map['doctorAdvisedPlan'] as bool?,
      dietAdvised: map['dietAdvised']?.toString(),
      exerciseAdvised: map['exerciseAdvised']?.toString(),
    );
  }
}

class ConfirmedLabReport {
  final String id;
  final String userId;
  final String fileName;
  final String? reportDate;
  final bool consentGiven;
  final List<LabTestItem> items;
  final LabSafetyAnswers safetyAnswers;
  final DateTime createdAt;

  const ConfirmedLabReport({
    required this.id,
    required this.userId,
    required this.fileName,
    this.reportDate,
    required this.consentGiven,
    required this.items,
    required this.safetyAnswers,
    required this.createdAt,
  });

  bool get hasVeryAbnormal =>
      items.any((item) => item.status == RangeStatus.veryAbnormal);

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'fileName': fileName,
        'reportDate': reportDate,
        'consentGiven': consentGiven,
        'items': items.map((e) => e.toMap()).toList(),
        'safetyAnswers': safetyAnswers.toMap(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory ConfirmedLabReport.fromMap(String id, Map<String, dynamic> map) {
    final rawItems = (map['items'] as List?) ?? const [];
    final rawSafety = map['safetyAnswers'] as Map<String, dynamic>? ?? const {};
    return ConfirmedLabReport(
      id: id,
      userId: map['userId']?.toString() ?? '',
      fileName: map['fileName']?.toString() ?? 'Lab Report',
      reportDate: map['reportDate']?.toString(),
      consentGiven: map['consentGiven'] == true,
      items: rawItems
          .whereType<Map>()
          .map((e) => LabTestItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      safetyAnswers: LabSafetyAnswers.fromMap(rawSafety),
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
