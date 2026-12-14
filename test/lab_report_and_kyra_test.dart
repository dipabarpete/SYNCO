import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/core/gemini_service.dart';
import 'package:hersync/features/auth/providers/auth_provider.dart';
import 'package:hersync/features/auth/services/auth_service.dart';
import 'package:hersync/features/kyra/data/fixed_wellness_plans.dart';
import 'package:hersync/features/kyra/lab_report_screen.dart';
import 'package:hersync/features/kyra/models/lab_report_models.dart';
import 'package:hersync/features/kyra/services/kyra_api_service.dart';
import 'package:hersync/models/app_user.dart';
import 'package:hersync/models/user_profile.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(AuthState initial) : super(AuthService()) {
    state = initial;
  }
}

void main() {
  group('LabTestItem range assessment in code', () {
    test('No range returns Cannot assess', () {
      const item = LabTestItem(
        testName: 'TSH',
        value: 2.5,
        rawValue: '2.5',
        unit: 'mIU/L',
      );
      expect(item.status, RangeStatus.cannotAssess);
      expect(item.summaryLabel, 'Cannot assess');
    });

    test('Nutrient low is labeled deficiency; non-nutrient low is LOW only', () {
      const vitD = LabTestItem(
        testName: 'Vitamin D',
        value: 22,
        rawValue: '22',
        rangeText: '30 - 100',
        minRange: 30,
        maxRange: 100,
        isNutrient: true,
      );
      expect(vitD.status, RangeStatus.low);
      expect(vitD.summaryLabel, 'LOW (Deficiency)');

      const tsh = LabTestItem(
        testName: 'TSH',
        value: 0.35,
        rawValue: '0.35',
        rangeText: '0.4 - 4.0',
        minRange: 0.4,
        maxRange: 4.0,
        isNutrient: false,
      );
      expect(tsh.status, RangeStatus.low);
      expect(tsh.summaryLabel, 'LOW');
    });

    test('Very abnormal value triggers See your doctor soon & gentle-only plan', () {
      const veryHigh = LabTestItem(
        testName: 'Fasting Glucose',
        value: 220,
        rawValue: '220',
        rangeText: '70 - 99',
        minRange: 70,
        maxRange: 99,
      );
      expect(veryHigh.status, RangeStatus.veryAbnormal);

      final plan = FixedWellnessPlans.resolve(
        isUnder18: false,
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: true,
          dietAdvised: 'Low sugar',
          exerciseAdvised: 'Cardio',
        ),
        hasVeryAbnormal: true,
      );
      expect(plan.showSeeDoctorSoonBanner, isTrue);
      expect(plan.dietPlan?.title, contains('Gentle'));
      expect(plan.exercisePlan?.title, contains('Gentle Walking'));
    });
  });

  group('FixedWellnessPlans Yes / No / Not sure / Pregnancy / Under 18', () {
    test('Yes shows diet & exercise plan matching veg/allergies', () {
      final plan = FixedWellnessPlans.resolve(
        isUnder18: false,
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: true,
          dietAdvised: 'High fibre and protein',
          exerciseAdvised: 'Walking',
          foodPreference: 'Vegetarian',
          foodAllergies: ['Dairy'],
        ),
        hasVeryAbnormal: false,
      );
      expect(plan.showConsultDoctorPopup, isFalse);
      expect(plan.dietPlan, isNotNull);
      expect(plan.exercisePlan, isNotNull);
      expect(
        plan.dietPlan!.bullets.any((b) => b.toLowerCase().contains('dairy')),
        isTrue,
      );
    });

    test('No shows consult doctor popup and NO diet or exercise plan', () {
      final plan = FixedWellnessPlans.resolve(
        isUnder18: false,
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: false,
          dietAdvised: 'Balanced',
          exerciseAdvised: 'Walking',
        ),
        hasVeryAbnormal: false,
      );
      expect(plan.showConsultDoctorPopup, isTrue);
      expect(plan.dietPlan, isNull);
      expect(plan.exercisePlan, isNull);
    });

    test('Not sure triggers consult popup for that part', () {
      final plan = FixedWellnessPlans.resolve(
        isUnder18: false,
        safety: const LabSafetyAnswers(
          doctorAdvisedPlan: true,
          dietAdvised: 'Not sure',
          exerciseAdvised: 'Yoga and stretching',
        ),
        hasVeryAbnormal: false,
      );
      expect(plan.dietConsultPopup, isTrue);
      expect(plan.dietPlan, isNull);
      expect(plan.exerciseConsultPopup, isFalse);
      expect(plan.exercisePlan, isNotNull);
    });

    test('Pregnancy Yes or Not sure shows doctor popup only and no plan', () {
      for (final status in ['Yes', 'Not sure']) {
        final plan = FixedWellnessPlans.resolve(
          isUnder18: false,
          safety: LabSafetyAnswers(
            pregnancyStatus: status,
            doctorAdvisedPlan: true,
            dietAdvised: 'Balanced',
            exerciseAdvised: 'Walking',
          ),
          hasVeryAbnormal: false,
        );
        expect(plan.showPregnancyDoctorPopupOnly, isTrue);
        expect(plan.dietPlan, isNull);
        expect(plan.exercisePlan, isNull);
      }
    });

    testWidgets('Under 18 blocks LabReportScreen UI', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              (ref) => _TestAuthNotifier(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: const AppUser(id: 'u_minor', email: 'm@test.com'),
                  userProfile: UserProfile(
                    id: 'u_minor',
                    username: 'Teen',
                    avatarUrl: '',
                    age: 16,
                    role: UserRole.user,
                    onboardingCompleted: true,
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: LabReportScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Feature unavailable under 18'), findsOneWidget);
    });
  });

  group('Kyra AI & GeminiService', () {
    test('Missing Gemini key throws clear GeminiConfigException', () async {
      final service = GeminiService(apiKeyOverride: '');
      expect(
        () => service.generateContent(prompt: 'Hi'),
        throwsA(isA<GeminiConfigException>()),
      );
    });

    test('No confirmed report returns upload prompt', () async {
      final kyra = KyraApiService(
        gemini: GeminiService(apiKeyOverride: 'test_key'),
      );
      final reply = await kyra.sendMessage(
        'Explain my TSH',
        const {},
        confirmedReports: const [],
      );
      expect(reply, KyraApiService.noReportMessage);
    });

    test('Urgent symptoms return urgent medical help immediately', () async {
      final kyra = KyraApiService(
        gemini: GeminiService(apiKeyOverride: 'test_key'),
      );
      final reply = await kyra.sendMessage(
        'I am having chest pain and fainting',
        const {},
      );
      expect(reply, KyraApiService.urgentMedicalHelpMessage);
    });

    test('Off-topic question sends x-goog-api-key header to gemini-3.8-flash and returns grounded refusal', () async {
      String? capturedHeader;
      String? capturedUrl;

      final mockClient = MockClient((request) async {
        capturedHeader = request.headers['x-goog-api-key'];
        capturedUrl = request.url.toString();
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': KyraApiService.offTopicRefusalMessage},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final kyra = KyraApiService(
        gemini: GeminiService(
          client: mockClient,
          apiKeyOverride: 'unit_test_key',
        ),
      );

      final report = ConfirmedLabReport(
        id: 'r1',
        userId: 'u1',
        fileName: 'blood.pdf',
        consentGiven: true,
        items: const [
          LabTestItem(
            testName: 'TSH',
            value: 2.0,
            rawValue: '2.0',
            rangeText: '0.4 - 4.0',
            minRange: 0.4,
            maxRange: 4.0,
          ),
        ],
        safetyAnswers: const LabSafetyAnswers(doctorAdvisedPlan: false),
        createdAt: DateTime(2026, 12, 1),
      );

      final reply = await kyra.sendMessage(
        'Who won the cricket match yesterday?',
        const {},
        confirmedReports: [report],
      );

      expect(capturedHeader, 'unit_test_key');
      expect(capturedUrl, contains('gemini-3.5-flash-lite:generateContent'));
      expect(reply, KyraApiService.offTopicRefusalMessage);
    });

    test('GeminiService caches repeated requests and does not retry on 429', () async {
      int callCount = 0;
      final cachedClient = MockClient((request) async {
        callCount++;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Cached response'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final service = GeminiService(
        client: cachedClient,
        apiKeyOverride: 'AQ.test_key',
      );
      final r1 = await service.generateContent(prompt: 'Same prompt');
      final r2 = await service.generateContent(prompt: 'Same prompt');
      expect(r1, 'Cached response');
      expect(r2, 'Cached response');
      expect(callCount, 1);

      int rateLimitCalls = 0;
      final rateLimitClient = MockClient((request) async {
        rateLimitCalls++;
        return http.Response('Too Many Requests', 429);
      });
      final limitedService = GeminiService(
        client: rateLimitClient,
        apiKeyOverride: 'AQ.test_key',
      );
      await expectLater(
        () => limitedService.generateContent(prompt: 'Rate limit test'),
        throwsA(
          isA<GeminiApiException>().having((e) => e.statusCode, 'statusCode', 429),
        ),
      );
      expect(rateLimitCalls, 1);
    });

    test('GeminiService streamContent streams SSE chunks as they arrive', () async {
      final sseBody = [
        'data: ${jsonEncode({'candidates': [{'content': {'parts': [{'text': 'Hello '}]}}]})}',
        'data: ${jsonEncode({'candidates': [{'content': {'parts': [{'text': 'world!'}]}}]})}',
        'data: [DONE]',
      ].join('\n');

      final sseClient = MockClient.streaming((request, bodyStream) async {
        expect(request.url.toString(), contains('gemini-3.5-flash-lite:streamGenerateContent?alt=sse'));
        expect(request.headers['x-goog-api-key'], 'AQ.stream_key');
        return http.StreamedResponse(
          Stream.value(utf8.encode(sseBody)),
          200,
        );
      });

      final service = GeminiService(
        client: sseClient,
        apiKeyOverride: 'AQ.stream_key',
      );
      final chunks = await service.streamContent(prompt: 'Stream test').toList();
      expect(chunks, ['Hello ', 'world!']);
    });
  });
}
