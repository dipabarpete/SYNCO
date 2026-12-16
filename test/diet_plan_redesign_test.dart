import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hersync/features/kyra/models/lab_report_models.dart';
import 'package:hersync/features/learn/models/doctor_diet_plan.dart';
import 'package:hersync/features/learn/models/doctor_prescription.dart';
import 'package:hersync/features/learn/providers/doctor_prescription_provider.dart';
import 'package:hersync/features/learn/screens/doctor_prescribed_plans_screen.dart';
import 'package:hersync/features/learn/widgets/diet_plan_shared_widgets.dart';
import 'package:hersync/features/pink_corner/data/report_learn_plan_content.dart';

void main() {
  group('formatDietDisplayDate', () {
    test('formats DateTime and ISO string into d MMM y', () {
      expect(formatDietDisplayDate(DateTime(2026, 12, 16)), '16 Dec 2026');
      expect(formatDietDisplayDate('2026-12-16'), '16 Dec 2026');
      expect(formatDietDisplayDate('2026-12-16T09:30:00Z'), '16 Dec 2026');
    });

    test('returns fallback for null or empty values', () {
      expect(formatDietDisplayDate(null), 'Not specified');
      expect(formatDietDisplayDate('   ', fallback: ''), '');
    });
  });

  group('DoctorDietPlanScreen redesign', () {
    testWidgets('renders single-meal & multi-food items at 360px width',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final prescription = DoctorPrescription(
        id: 'rx-1',
        patientId: 'u-1',
        doctorName: 'Dr. Ananya Sharma',
        prescriptionDate: DateTime(2026, 12, 16),
        diagnosis: 'Mild Iron Deficiency',
        status: 'issued',
        dietPlan: DoctorDietPlan(
          startDate: '2026-12-16',
          endDate: '2026-12-30',
          restrictions: const ['Low refined sugar', 'Gluten-light'],
          foodsToAvoid: const ['Deep fried snacks'],
          hydrationGuidance: 'Drink 2.5L water daily.',
          generalAdvice: 'Take iron-rich foods with vitamin C.',
          meals: const [
            DoctorDietMealSection(
              mealSection: 'Breakfast',
              items: [
                DoctorDietMealItem(
                  foodName:
                      'Ragi Malt with Roasted Almonds and Pumpkin Seeds Bowl',
                  quantity: '1 large bowl (250ml)',
                  instructions: 'Have warm before 9:00 AM',
                  alternatives: 'Moong dal chilla with mint chutney',
                ),
                DoctorDietMealItem(
                  foodName: 'Amla & Ginger Shot',
                  quantity: '30 ml',
                ),
              ],
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: DoctorDietPlanScreen(initialPrescription: prescription),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Doctor's Diet Plan"), findsOneWidget);
      expect(find.text('Doctor Prescribed'), findsOneWidget);
      expect(find.text('Dr. Ananya Sharma'), findsOneWidget);
      expect(find.text('Issued 16 Dec 2026'), findsOneWidget);
      expect(find.text('16 Dec 2026 – 30 Dec 2026'), findsOneWidget);
      expect(find.text('Mild Iron Deficiency'), findsOneWidget);
      expect(find.text('Breakfast'), findsOneWidget);
      expect(
        find.text('Ragi Malt with Roasted Almonds and Pumpkin Seeds Bowl'),
        findsOneWidget,
      );
      expect(find.text('Amla & Ginger Shot'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('handles missing optional fields and empty diet plan state',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            doctorPrescriptionsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: const MaterialApp(
            home: DoctorDietPlanScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No Doctor Diet Plan Yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Shared diet widgets & WeeklyDaySelector', () {
    testWidgets('WeeklyDaySelector switches across 7 days without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int selected = 0;
      const days = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const DietPlanHeader(
                        title: 'Your Report Plan',
                        sourceLabel: 'Based on Your Health Report',
                      ),
                      const ReportWarningCard(
                        title: 'See your doctor soon',
                        message: 'Very abnormal values were found.',
                        isCritical: true,
                      ),
                      const SizedBox(height: 12),
                      WeeklyDaySelector(
                        days: days,
                        selectedIndex: selected,
                        onSelect: (i) => setState(() => selected = i),
                      ),
                      const SizedBox(height: 12),
                      Text('Selected: ${days[selected]}'),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('Selected: Monday'), findsOneWidget);
      await tester.tap(find.text('Tue'));
      await tester.pump();
      expect(find.text('Selected: Tuesday'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('ReportLearnPlanContent safety & report logic', () {
    test('under-18 sets diet and exercise holds', () {
      final result = ReportLearnPlanContent.build(
        report: null,
        isUnder18: true,
      );
      expect(result.hasReport, isFalse);
      expect(result.dietHoldReason, isNotNull);
      expect(result.exerciseHoldReason, isNotNull);
    });

    test('very abnormal report sets showSeeDoctorSoon flag', () {
      final report = ConfirmedLabReport(
        id: 'rep-1',
        userId: 'u-1',
        fileName: 'cbc.pdf',
        consentGiven: true,
        createdAt: DateTime(2026, 12, 16),
        items: const [
          LabTestItem(
            testName: 'Haemoglobin',
            value: 6.0,
            rawValue: '6.0',
            unit: 'g/dL',
            minRange: 12.0,
            maxRange: 15.5,
            isNutrient: true,
          ),
        ],
        safetyAnswers: const LabSafetyAnswers(),
      );

      final result = ReportLearnPlanContent.build(
        report: report,
        isUnder18: false,
      );
      expect(result.hasReport, isTrue);
      expect(result.showSeeDoctorSoon, isTrue);
      expect(result.weeklyMeals.length, 7);
    });
  });
}
