import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/features/pink_corner/data/report_learn_plan_content.dart';
import 'package:hersync/features/wellness/women_exercise_detail_screen.dart';
import 'package:hersync/features/wellness/women_exercise_model.dart';
import 'package:hersync/features/wellness/women_exercise_screen.dart';
import 'package:hersync/models/cycle_data.dart';

class _FailingAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    throw Exception('Missing asset: $key');
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    throw Exception('Missing asset: $key');
  }
}

class _FakeExerciseRepository extends WomenExerciseRepository {
  final WomenExerciseCatalog catalog;

  _FakeExerciseRepository(this.catalog);

  @override
  Future<WomenExerciseCatalog> loadCatalog({AssetBundle? bundle}) async {
    return catalog;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('WomenExerciseRepository loads women_exercises.json cleanly', () async {
    final repo = WomenExerciseRepository();
    final catalog = await repo.loadCatalog();

    expect(catalog.hasLoadError, isFalse);
    expect(catalog.decorationLottieFile, 'Woman doing Yoga.json');
    expect(catalog.exercises.length, 6);

    final animated = catalog.exercises.where((e) => e.hasLottie).toList();
    expect(animated.length, 4);
    expect(
      animated.map((e) => e.lottieFile),
      containsAll([
        'Bhujangasana.json',
        'Tree pose yoga.json',
        'Work From Home - Treadmill.json',
        'yoga animation.json',
      ]),
    );
  });

  test('WomenExerciseRepository handles missing JSON without crashing', () async {
    final repo = WomenExerciseRepository();
    final catalog = await repo.loadCatalog(bundle: _FailingAssetBundle());

    expect(catalog.hasLoadError, isTrue);
    expect(catalog.exercises, isEmpty);
  });

  testWidgets('WomenExerciseScreen renders at 360px and 1.3x text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final sampleCatalog = WomenExerciseCatalog.fromJson(
      jsonDecode('''
      {
        "decoration_lottie": null,
        "exercises": [
          {
            "id": "cobra_pose",
            "name": "Cobra Pose (Bhujangasana)",
            "description": "A gentle floor backbend that opens the chest and softens lower-back tension.",
            "category": "cramp_relief",
            "cycle_phases": ["menstrual", "luteal"],
            "level": "Gentle",
            "duration_minutes": 4,
            "playback_speed": 0.85,
            "steps": ["Lie face down on a soft mat.", "Lift your chest gently."],
            "benefits": "May help ease lower-back tightness.",
            "caution": "Stop if you feel pain or dizziness.",
            "lottie": "Bhujangasana.json",
            "text_only": false
          }
        ]
      }
      ''') as Map<String, dynamic>,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 900),
              textScaler: TextScaler.linear(1.3),
              disableAnimations: true,
            ),
            child: WomenExerciseScreen(
              repository: _FakeExerciseRepository(sampleCatalog),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Move with your cycle'), findsOneWidget);
    expect(find.text('Cobra Pose (Bhujangasana)'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Cramp relief'), findsWidgets);

    final startFinder = find.text('Start').first;
    await tester.ensureVisible(startFinder);
    await tester.tap(startFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(WomenExerciseDetailScreen), findsOneWidget);
    expect(find.text('Stop if you feel pain or dizziness.'), findsOneWidget);
    expect(find.text('04:00'), findsOneWidget);
  });

  test('ReportLearnPlanContent builds Mon-Sun schedule from Move with your cycle', () async {
    final catalog = await WomenExerciseRepository().loadCatalog();
    final schedule = ReportLearnPlanContent.buildWeeklyExerciseSchedule(
      availableExercises: catalog.exercises,
      cyclePhase: CyclePhase.follicular,
      abnormalHormones: const ['TSH'],
      gentleOnly: false,
    );

    expect(schedule.length, 7);
    expect(schedule.any((d) => d.isRestDay), isTrue);
    final activeExercises = schedule.where((d) => !d.isRestDay).expand((d) => d.exercises);
    expect(activeExercises, isNotEmpty);
    expect(activeExercises.every((e) => e.hasLottie), isTrue);
  });
}
