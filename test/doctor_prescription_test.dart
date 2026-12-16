import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/features/learn/models/doctor_diet_plan.dart';
import 'package:hersync/features/learn/models/doctor_exercise_plan.dart';
import 'package:hersync/features/learn/models/doctor_prescription.dart';
import 'package:hersync/features/learn/providers/doctor_prescription_provider.dart';
import 'package:hersync/features/learn/screens/doctor_prescribed_plans_screen.dart';
import 'package:hersync/features/learn/widgets/doctor_prescribed_section.dart';
import 'package:hersync/features/wellness/women_exercise_model.dart';

class _FakeTimestamp {
  final DateTime dt;
  const _FakeTimestamp(this.dt);
  DateTime toDate() => dt;
}

void main() {
  test('DoctorPrescription.fromMap parses full Web schema, Timestamp, and legacy fields', () {
    final rx = DoctorPrescription.fromMap('rx_1', {
      'patientId': 'pat_1',
      'doctorId': 'doc_1',
      'bookingId': 'book_1',
      'patientName': 'Mansii',
      'patientAge': 25,
      'patientGender': 'Female',
      'doctorName': 'Akanksha Tiwari',
      'prescriptionDate': _FakeTimestamp(DateTime(2026, 12, 16)),
      'diagnosis': 'PCOS',
      'clinicalNotes': 'Private note',
      'medications': [
        {
          'name': 'Myo-Inositol',
          'dosage': '2000 mg',
          'route': 'Oral',
          'frequency': 'Twice daily',
          'duration': '30 days',
          'quantity': '60 sachets',
          'foodTiming': 'After meals',
          'instructions': 'Mix in water',
        },
      ],
      'investigations': [
        {
          'testName': 'Fasting Insulin',
          'category': 'Endocrinology',
          'specimen': 'Serum',
          'priority': 'Routine',
          'fastingRequired': true,
          'clinicalIndication': 'IR screen',
          'instructions': '8-10h fast',
        },
      ],
      'dietPlan': {
        'meals': [
          {
            'mealSection': 'Dinner',
            'items': [
              {
                'foodName': 'Dal & Roti',
                'quantity': '1 bowl + 2 rotis',
                'instructions': 'Light dinner',
                'alternatives': 'Khichdi',
              },
            ],
          },
          {
            'mealSection': 'Breakfast',
            'items': [
              {
                'foodName': 'Moong dal chilla',
                'quantity': '2 pieces',
                'instructions': 'With mint chutney',
                'alternatives': 'Besan chilla',
              },
            ],
          },
          {
            'mealSection': 'Lunch',
            'items': [],
          },
        ],
        'restrictions': ['Low GI'],
        'foodsToAvoid': ['Refined sugar'],
        'hydrationGuidance': '2.5-3 L water daily',
        'generalAdvice': 'Eat balanced meals',
        'startDate': '2026-12-16',
        'endDate': '2027-01-16',
      },
      'exercisePlan': {
        'exercises': [
          {
            'exerciseKey': 'bhujangasana',
            'name': 'Bhujangasana',
            'duration': '15 minutes',
            'sets': 2,
            'repetitions': 10,
            'frequency': 'Daily',
            'daysPerWeek': 5,
            'instructions': 'Perform slowly',
            'restDays': ['Sun'],
          },
        ],
        'startDate': '2026-12-16',
        'endDate': '2027-01-16',
        'notes': 'Avoid straining lower back',
      },
      'status': 'issued',
      'createdAt': _FakeTimestamp(DateTime(2026, 12, 16, 10, 0)),
    });

    expect(rx.isIssued, isTrue);
    expect(rx.doctorDisplayName, 'Dr. Akanksha Tiwari');
    expect(rx.medications.single.name, 'Myo-Inositol');
    expect(rx.investigations.single.fastingRequired, isTrue);

    // Canonical order puts Breakfast before Dinner and filters empty Lunch.
    final sections = rx.dietPlan.orderedNonEmptyMeals;
    expect(sections.length, 2);
    expect(sections[0].mealSection, 'Breakfast');
    expect(sections[1].mealSection, 'Dinner');
  });

  test('Missing fields and legacy documents do not crash', () {
    final legacy = DoctorPrescription.fromMap('rx_legacy', <String, dynamic>{
      'patientId': 'pat_1',
      'status': 'draft',
    });
    expect(legacy.isIssued, isFalse);
    expect(legacy.hasDietPlan, isFalse);
    expect(legacy.hasExercisePlan, isFalse);
    expect(legacy.doctorDisplayName, 'Your Doctor');
  });

  test('ExerciseKeyResolver maps all 10 Web keys and handles unknown keys safely', () {
    const catalog = WomenExerciseCatalog(
      decorationLottieFile: null,
      exercises: [
        WomenExercise(
          id: 'cobra_pose',
          name: 'Cobra Pose',
          description: 'Backbend',
          category: WomenExerciseCategory.crampRelief,
          cyclePhases: ['menstrual'],
          level: 'Gentle',
          durationMinutes: 3,
          playbackSpeed: 1.0,
          steps: [],
          benefits: '',
          caution: '',
          lottieFile: 'Bhujangasana.json',
        ),
        WomenExercise(
          id: 'tree_pose',
          name: 'Tree Pose',
          description: 'Balance',
          category: WomenExerciseCategory.toning,
          cyclePhases: ['follicular'],
          level: 'Beginner',
          durationMinutes: 3,
          playbackSpeed: 1.0,
          steps: [],
          benefits: '',
          caution: '',
          lottieFile: 'Tree pose yoga.json',
        ),
      ],
    );

    for (final key in ExerciseKeyResolver.webKeyToLottieAsset.keys) {
      final resolved = ExerciseKeyResolver.resolve(key, catalog: catalog);
      expect(resolved.hasLottie, isTrue, reason: 'Missing Lottie for $key');
    }

    final cobra = ExerciseKeyResolver.resolve('bhujangasana', catalog: catalog);
    expect(cobra.catalogExercise?.id, 'cobra_pose');
    expect(cobra.lottieAssetPath, 'assets/lottie/Bhujangasana.json');

    final unknown = ExerciseKeyResolver.resolve('unknown_pose_xyz', catalog: catalog);
    expect(unknown.hasLottie, isFalse);
    expect(unknown.catalogExercise, isNull);
  });

  testWidgets('DoctorPrescribedSection renders issued diet & exercise plans', (tester) async {
    final issuedRx = DoctorPrescription.fromMap('rx_1', {
      'patientId': 'pat_1',
      'doctorName': 'Akanksha Tiwari',
      'status': 'issued',
      'dietPlan': {
        'meals': [
          {
            'mealSection': 'Breakfast',
            'items': [
              {'foodName': 'Moong dal chilla', 'quantity': '2 pieces'},
            ],
          },
        ],
      },
      'exercisePlan': {
        'exercises': [
          {'exerciseKey': 'bhujangasana', 'name': 'Bhujangasana'},
        ],
      },
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          doctorPrescriptionsProvider.overrideWith(
            (ref) => Stream.value([issuedRx]),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: DoctorPrescribedSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Doctor Prescribed Plans'), findsOneWidget);
    expect(find.text("Doctor's Diet Plan"), findsOneWidget);
    expect(find.text("Doctor's Exercise Plan"), findsOneWidget);
    expect(find.text('Prescribed by Dr. Akanksha Tiwari'), findsNWidgets(2));
  });

  testWidgets('DoctorExercisePlanScreen gracefully handles unknown exerciseKey', (tester) async {
    final rx = DoctorPrescription.fromMap('rx_unknown', {
      'patientId': 'pat_1',
      'doctorName': 'Dr. Meera',
      'status': 'issued',
      'exercisePlan': {
        'exercises': [
          {
            'exerciseKey': 'custom_unmapped_stretch',
            'name': 'Custom Neck Stretch',
            'duration': '5 minutes',
            'instructions': 'Move gently',
          },
        ],
      },
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DoctorExercisePlanScreen(initialPrescription: rx),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Custom Neck Stretch'), findsOneWidget);
    expect(find.text('Guided routine'), findsOneWidget);
    expect(find.text('5 minutes'), findsOneWidget);
  });
}
