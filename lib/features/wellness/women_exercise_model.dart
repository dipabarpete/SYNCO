import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum WomenExerciseCategory {
  all,
  crampRelief,
  pcos,
  pelvicFloor,
  toning,
  stressRelief,
}

extension WomenExerciseCategoryX on WomenExerciseCategory {
  String get jsonKey {
    switch (this) {
      case WomenExerciseCategory.all:
        return 'all';
      case WomenExerciseCategory.crampRelief:
        return 'cramp_relief';
      case WomenExerciseCategory.pcos:
        return 'pcos';
      case WomenExerciseCategory.pelvicFloor:
        return 'pelvic_floor';
      case WomenExerciseCategory.toning:
        return 'toning';
      case WomenExerciseCategory.stressRelief:
        return 'stress_relief';
    }
  }

  String get label {
    switch (this) {
      case WomenExerciseCategory.all:
        return 'All';
      case WomenExerciseCategory.crampRelief:
        return 'Cramp relief';
      case WomenExerciseCategory.pcos:
        return 'PCOS';
      case WomenExerciseCategory.pelvicFloor:
        return 'Pelvic floor';
      case WomenExerciseCategory.toning:
        return 'Toning';
      case WomenExerciseCategory.stressRelief:
        return 'Calm';
    }
  }

  static WomenExerciseCategory fromKey(String key) {
    switch (key.trim().toLowerCase()) {
      case 'cramp_relief':
        return WomenExerciseCategory.crampRelief;
      case 'pcos':
        return WomenExerciseCategory.pcos;
      case 'pelvic_floor':
        return WomenExerciseCategory.pelvicFloor;
      case 'toning':
        return WomenExerciseCategory.toning;
      case 'stress_relief':
        return WomenExerciseCategory.stressRelief;
      default:
        return WomenExerciseCategory.all;
    }
  }
}

class WomenExercise {
  final String id;
  final String name;
  final String description;
  final WomenExerciseCategory category;
  final List<String> cyclePhases;
  final String level;
  final int durationMinutes;
  final double playbackSpeed;
  final List<String> steps;
  final String benefits;
  final String caution;
  final String? lottieFile;
  final bool textOnly;

  const WomenExercise({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.cyclePhases,
    required this.level,
    required this.durationMinutes,
    required this.playbackSpeed,
    required this.steps,
    required this.benefits,
    required this.caution,
    this.lottieFile,
    this.textOnly = false,
  });

  bool get hasLottie =>
      !textOnly && lottieFile != null && lottieFile!.trim().isNotEmpty;

  String? get lottieAssetPath =>
      hasLottie ? 'assets/lottie/${lottieFile!.trim()}' : null;

  bool matchesPhase(String phaseKey) {
    final target = phaseKey.trim().toLowerCase();
    return cyclePhases.any((p) => p.trim().toLowerCase() == target);
  }

  factory WomenExercise.fromJson(Map<String, dynamic> json) {
    final rawPhases = json['cycle_phases'];
    final phases = rawPhases is List
        ? rawPhases.map((e) => e.toString()).toList()
        : const <String>[];

    final rawSteps = json['steps'];
    final steps = rawSteps is List
        ? rawSteps.map((e) => e.toString()).toList()
        : const <String>[];

    final lottieRaw = json['lottie']?.toString();
    final isTextOnly = json['text_only'] == true ||
        lottieRaw == null ||
        lottieRaw.trim().isEmpty;

    return WomenExercise(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Gentle Movement').toString(),
      description: (json['description'] ?? '').toString(),
      category: WomenExerciseCategoryX.fromKey(
        (json['category'] ?? 'stress_relief').toString(),
      ),
      cyclePhases: phases,
      level: (json['level'] ?? 'Gentle').toString(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 3,
      playbackSpeed: (json['playback_speed'] as num?)?.toDouble() ?? 1.0,
      steps: steps,
      benefits: (json['benefits'] ?? '').toString(),
      caution: (json['caution'] ?? 'Stop if you feel pain or dizziness.')
          .toString(),
      lottieFile: isTextOnly ? null : lottieRaw.trim(),
      textOnly: isTextOnly,
    );
  }
}

class WomenExerciseCatalog {
  final String? decorationLottieFile;
  final List<WomenExercise> exercises;
  final bool hasLoadError;

  const WomenExerciseCatalog({
    required this.decorationLottieFile,
    required this.exercises,
    this.hasLoadError = false,
  });

  String? get decorationAssetPath =>
      decorationLottieFile != null && decorationLottieFile!.trim().isNotEmpty
          ? 'assets/lottie/${decorationLottieFile!.trim()}'
          : null;

  factory WomenExerciseCatalog.fromJson(Map<String, dynamic> json) {
    final rawList = json['exercises'];
    final list = <WomenExercise>[];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is Map<String, dynamic>) {
          list.add(WomenExercise.fromJson(item));
        } else if (item is Map) {
          list.add(WomenExercise.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return WomenExerciseCatalog(
      decorationLottieFile: json['decoration_lottie']?.toString(),
      exercises: list,
    );
  }
}

class WomenExerciseRepository {
  static const String catalogAssetPath = 'assets/data/women_exercises.json';

  Future<WomenExerciseCatalog> loadCatalog({AssetBundle? bundle}) async {
    try {
      final source = bundle ?? rootBundle;
      final raw = await source.loadString(catalogAssetPath);
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return WomenExerciseCatalog.fromJson(decoded);
      }
      if (decoded is Map) {
        return WomenExerciseCatalog.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
      return const WomenExerciseCatalog(
        decorationLottieFile: null,
        exercises: [],
        hasLoadError: true,
      );
    } catch (e) {
      debugPrint('Failed to load women_exercises.json: $e');
      return const WomenExerciseCatalog(
        decorationLottieFile: null,
        exercises: [],
        hasLoadError: true,
      );
    }
  }
}
