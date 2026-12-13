import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/features/auth/providers/auth_provider.dart';
import 'package:hersync/features/auth/services/auth_service.dart';
import 'package:hersync/features/kyra/models/lab_report_models.dart';
import 'package:hersync/features/pink_corner/data/report_learn_plan_content.dart';
import 'package:hersync/features/pink_corner/report_learn_plan_screen.dart';
import 'package:hersync/models/app_user.dart';
import 'package:hersync/models/user_profile.dart';
import 'package:hersync/providers/app_providers.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(AuthState initial) : super(AuthService()) {
    state = initial;
  }
}

ConfirmedLabReport _makeReport({
  required List<LabTestItem> items,
  LabSafetyAnswers safety = const LabSafetyAnswers(
    doctorAdvisedPlan: true,
    dietAdvised: 'Balanced',
    exerciseAdvised: 'Walking',
    foodPreference: 'Vegetarian',
  ),
}) {
  return ConfirmedLabReport(
    id: 'rep_1',
    userId: 'u1',
    fileName: 'lab.pdf',
    consentGiven: true,
    items: items,
    safetyAnswers: safety,
    createdAt: DateTime(2026, 12, 1),
  );
}

void main() {
  group('ReportLearnPlanContent', () {
    test('Low nutrient highlights foods, reasons, 7-day Indian table, no doses/calories', () {
      final report = _makeReport(
        items: const [
          LabTestItem(
            testName: 'Haemoglobin',
            value: 9.8,
            rawValue: '9.8',
            unit: 'g/dL',
            rangeText: '12.0 - 15.5',
            minRange: 12.0,
            maxRange: 15.5,
            isNutrient: true,
          ),
          LabTestItem(
            testName: 'Vitamin D',
            value: 18,
            rawValue: '18',
            unit: 'ng/mL',
            rangeText: '30 - 100',
            minRange: 30,
            maxRange: 100,
            isNutrient: true,
          ),
        ],
      );

      final result = ReportLearnPlanContent.build(
        report: report,
        isUnder18: false,
      );

      expect(result.hasReport, isTrue);
      expect(result.dietHoldReason, isNull);
      expect(result.exerciseHoldReason, isNull);
      expect(result.lowNutrientHighlights.length, 2);
      expect(
        result.lowNutrientHighlights.first.nutrientName,
        'Low Iron / Haemoglobin',
      );
      expect(result.weeklyMeals.length, 7);
      expect(result.weeklyMeals.first.day, 'Mon');
      expect(result.weeklyMeals.last.day, 'Sun');
      expect(
        result.weeklyExercises.any((d) => d.isRestDay),
        isTrue,
      );

      // No calorie targets or supplement doses
      final allMealsText = result.weeklyMeals
          .map((m) => '${m.breakfast} ${m.lunch} ${m.snack} ${m.dinner}')
          .join(' ')
          .toLowerCase();
      expect(allMealsText.contains('kcal'), isFalse);
      expect(allMealsText.contains('calories'), isFalse);
      expect(allMealsText.contains('iu'), isFalse);
      expect(allMealsText.contains('mg tablet'), isFalse);
    });

    test('Hormone-only abnormal values flag Consult your doctor and show general balanced week', () {
      final report = _makeReport(
        items: const [
          LabTestItem(
            testName: 'TSH',
            value: 6.2,
            rawValue: '6.2',
            unit: 'mIU/L',
            rangeText: '0.4 - 4.0',
            minRange: 0.4,
            maxRange: 4.0,
          ),
          LabTestItem(
            testName: 'Testosterone',
            value: 72,
            rawValue: '72',
            unit: 'ng/dL',
            rangeText: '15 - 60',
            minRange: 15,
            maxRange: 60,
          ),
        ],
      );

      final result = ReportLearnPlanContent.build(
        report: report,
        isUnder18: false,
      );

      expect(result.abnormalHormones, ['TSH', 'Testosterone']);
      expect(result.lowNutrientHighlights, isEmpty);
      expect(result.weeklyMeals.length, 7);
    });

    test('Allergy & vegetarian filtering removes dairy, gluten, nuts, and meat', () {
      final report = _makeReport(
        items: const [],
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: true,
          dietAdvised: 'Balanced',
          exerciseAdvised: 'Walking',
          foodPreference: 'Vegetarian',
          foodAllergies: ['Dairy', 'Gluten', 'Nuts'],
        ),
      );

      final result = ReportLearnPlanContent.build(
        report: report,
        isUnder18: false,
      );

      final joined = result.weeklyMeals
          .map((m) => '${m.breakfast} ${m.lunch} ${m.snack} ${m.dinner}')
          .join(' ')
          .toLowerCase();
      expect(joined.contains('paneer'), isFalse);
      expect(joined.contains('curd'), isFalse);
      expect(joined.contains('almonds'), isFalse);
      expect(joined.contains('chicken'), isFalse);
      expect(joined.contains('fish'), isFalse);
    });

    test('Safety hold cases block diet and/or exercise with clear reasons', () {
      // Eating disorder history -> diet held, exercise allowed
      final edReport = _makeReport(
        items: const [],
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: true,
          dietAdvised: 'Balanced',
          exerciseAdvised: 'Walking',
          hasEatingDisorderHistory: true,
        ),
      );
      final edResult = ReportLearnPlanContent.build(
        report: edReport,
        isUnder18: false,
      );
      expect(edResult.dietHoldReason, isNotNull);
      expect(edResult.weeklyMeals, isEmpty);
      expect(edResult.exerciseHoldReason, isNull);
      expect(edResult.weeklyExercises.length, 7);

      // Un-cleared injury -> exercise held, diet allowed
      final injuryReport = _makeReport(
        items: const [],
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: true,
          dietAdvised: 'Balanced',
          exerciseAdvised: 'Walking',
          hasInjury: true,
          injuryClearedByDoctor: false,
        ),
      );
      final injuryResult = ReportLearnPlanContent.build(
        report: injuryReport,
        isUnder18: false,
      );
      expect(injuryResult.exerciseHoldReason, isNotNull);
      expect(injuryResult.weeklyExercises, isEmpty);
      expect(injuryResult.dietHoldReason, isNull);
      expect(injuryResult.weeklyMeals.length, 7);

      // Under 18 -> both held
      final minorResult = ReportLearnPlanContent.build(
        report: edReport,
        isUnder18: true,
      );
      expect(minorResult.isUnder18, isTrue);
      expect(minorResult.dietHoldReason, isNotNull);
      expect(minorResult.exerciseHoldReason, isNotNull);
    });

    testWidgets('ReportLearnPlanScreen renders hold Consult your doctor for pregnancy', (tester) async {
      final report = _makeReport(
        items: const [],
        safety: const LabSafetyAnswers(
          pregnancyStatus: 'Yes',
          doctorAdvisedPlan: true,
          dietAdvised: 'Balanced',
          exerciseAdvised: 'Walking',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              (ref) => _TestAuthNotifier(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: const AppUser(id: 'u1', email: 'a@b.com'),
                  userProfile: UserProfile(
                    id: 'u1',
                    username: 'User',
                    avatarUrl: '',
                    age: 26,
                    role: UserRole.user,
                    onboardingCompleted: true,
                  ),
                ),
              ),
            ),
            confirmedReportsProvider.overrideWith((ref) => Stream.value([report])),
          ],
          child: const MaterialApp(home: ReportLearnPlanScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Consult your doctor'), findsAtLeastNWidgets(1));
      expect(find.text('Pain or dizziness, stop'), findsNothing);
    });
  });
}
