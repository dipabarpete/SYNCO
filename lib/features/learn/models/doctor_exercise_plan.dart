import '../../wellness/women_exercise_model.dart';

class DoctorExerciseItem {
  final String exerciseKey;
  final String name;
  final String duration;
  final int? sets;
  final int? repetitions;
  final String frequency;
  final int? daysPerWeek;
  final String instructions;
  final List<String> restDays;

  const DoctorExerciseItem({
    required this.exerciseKey,
    required this.name,
    this.duration = '',
    this.sets,
    this.repetitions,
    this.frequency = '',
    this.daysPerWeek,
    this.instructions = '',
    this.restDays = const [],
  });

  factory DoctorExerciseItem.fromMap(Map<String, dynamic> map) {
    int? toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v.trim());
      return null;
    }

    final rawRest = map['restDays'];
    final restList = <String>[];
    if (rawRest is List) {
      for (final d in rawRest) {
        final s = d.toString().trim();
        if (s.isNotEmpty) restList.add(s);
      }
    } else if (rawRest is String && rawRest.trim().isNotEmpty) {
      restList.addAll(
        rawRest.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty),
      );
    }

    final key = (map['exerciseKey'] ?? map['key'] ?? map['id'] ?? '').toString().trim();
    final name = (map['name'] ?? map['title'] ?? key).toString().trim();

    return DoctorExerciseItem(
      exerciseKey: key,
      name: name.isEmpty ? 'Prescribed Exercise' : name,
      duration: (map['duration'] ?? '').toString().trim(),
      sets: toInt(map['sets']),
      repetitions: toInt(map['repetitions'] ?? map['reps']),
      frequency: (map['frequency'] ?? '').toString().trim(),
      daysPerWeek: toInt(map['daysPerWeek']),
      instructions: (map['instructions'] ?? map['notes'] ?? '').toString().trim(),
      restDays: restList,
    );
  }
}

class DoctorExercisePlan {
  final List<DoctorExerciseItem> exercises;
  final String? startDate;
  final String? endDate;
  final String notes;

  const DoctorExercisePlan({
    this.exercises = const [],
    this.startDate,
    this.endDate,
    this.notes = '',
  });

  bool get hasData => exercises.isNotEmpty || notes.isNotEmpty;

  factory DoctorExercisePlan.fromDynamic(dynamic raw) {
    if (raw is! Map) return const DoctorExercisePlan();
    final map = Map<String, dynamic>.from(raw);

    final parsed = <DoctorExerciseItem>[];
    final rawExercises = map['exercises'];
    if (rawExercises is List) {
      for (final entry in rawExercises) {
        if (entry is Map) {
          parsed.add(DoctorExerciseItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }

    String? cleanDate(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return DoctorExercisePlan(
      exercises: parsed,
      startDate: cleanDate(map['startDate']),
      endDate: cleanDate(map['endDate']),
      notes: (map['notes'] ?? map['generalNotes'] ?? '').toString().trim(),
    );
  }
}

class ResolvedExerciseAsset {
  final WomenExercise? catalogExercise;
  final String? lottieAssetPath;

  const ResolvedExerciseAsset({
    this.catalogExercise,
    this.lottieAssetPath,
  });

  bool get hasLottie => lottieAssetPath != null && lottieAssetPath!.isNotEmpty;
}

/// Explicitly maps permanent Web Doctor Portal `exerciseKey`s to Android
/// `WomenExercise` entries and `assets/lottie/` JSON files.
class ExerciseKeyResolver {
  static const Map<String, String> webKeyToLottieAsset = {
    'bhujangasana': 'assets/lottie/Bhujangasana.json',
    'cobra_pose': 'assets/lottie/Cobras.json',
    'glute_bridge': 'assets/lottie/glute_bridge.json',
    'marching': 'assets/lottie/march.json',
    'squat': 'assets/lottie/squat.json',
    'tree_pose': 'assets/lottie/Tree pose yoga.json',
    'wall_pushup': 'assets/lottie/wall_pushup.json',
    'woman_yoga': 'assets/lottie/Woman doing Yoga.json',
    'treadmill_walk': 'assets/lottie/Work From Home - Treadmill.json',
    'general_yoga': 'assets/lottie/yoga animation.json',
  };

  static const Map<String, String> webKeyToAndroidExerciseId = {
    'bhujangasana': 'cobra_pose',
    'cobra_pose': 'cobra_pose',
    'tree_pose': 'tree_pose',
    'woman_yoga': 'seated_mindful_yoga',
    'treadmill_walk': 'light_treadmill_walk',
    'general_yoga': 'seated_mindful_yoga',
  };

  static ResolvedExerciseAsset resolve(
    String exerciseKey, {
    WomenExerciseCatalog? catalog,
  }) {
    final norm = exerciseKey.trim().toLowerCase();
    if (norm.isEmpty) return const ResolvedExerciseAsset();

    final androidId = webKeyToAndroidExerciseId[norm] ?? norm;
    WomenExercise? matchedExercise;
    if (catalog != null) {
      for (final ex in catalog.exercises) {
        if (ex.id.trim().toLowerCase() == androidId) {
          matchedExercise = ex;
          break;
        }
      }
    }

    final lottiePath =
        webKeyToLottieAsset[norm] ?? matchedExercise?.lottieAssetPath;

    return ResolvedExerciseAsset(
      catalogExercise: matchedExercise,
      lottieAssetPath: lottiePath,
    );
  }
}
