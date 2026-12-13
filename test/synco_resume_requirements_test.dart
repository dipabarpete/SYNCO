import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/app.dart';
import 'package:hersync/features/auth/providers/auth_provider.dart';
import 'package:hersync/features/auth/screens/email_login_screen.dart';
import 'package:hersync/features/auth/screens/welcome_entry_screen.dart';
import 'package:hersync/features/auth/screens/welcome_login_screen.dart';
import 'package:hersync/features/auth/services/auth_service.dart';
import 'package:hersync/features/cycle/services/cycle_calculation_service.dart';
import 'package:hersync/features/onboarding/providers/onboarding_provider.dart';
import 'package:hersync/features/onboarding/screens/early_risk_assessment_screens.dart';
import 'package:hersync/features/onboarding/screens/role_selection_screen.dart';
import 'package:hersync/features/onboarding/screens/user_registration_screen.dart';
import 'package:hersync/models/app_user.dart';
import 'package:hersync/models/early_risk_assessment.dart';
import 'package:hersync/models/period_record.dart';
import 'package:hersync/models/user_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(AuthState initial) : super(AuthService()) {
    state = initial;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Auth flow routing', () {
    testWidgets('Unauthenticated gateway shows WelcomeEntryScreen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              (ref) => _TestAuthNotifier(
                const AuthState(status: AuthStatus.unauthenticated),
              ),
            ),
          ],
          child: const MaterialApp(home: HerSyncAuthGateway()),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(WelcomeEntryScreen), findsOneWidget);
    });

    testWidgets('WelcomeEntryScreen Get Started -> RoleSelectionScreen -> Create account', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              (ref) => _TestAuthNotifier(
                const AuthState(status: AuthStatus.unauthenticated),
              ),
            ),
          ],
          child: const MaterialApp(home: WelcomeEntryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      expect(find.byType(RoleSelectionScreen), findsOneWidget);

      await tester.tap(find.text('Continue as a User'));
      await tester.pumpAndSettle();
      expect(find.byType(EmailLoginScreen), findsOneWidget);
      final emailScreen =
          tester.widget<EmailLoginScreen>(find.byType(EmailLoginScreen));
      expect(emailScreen.initialSignUpMode, isTrue);
    });

    testWidgets('WelcomeEntryScreen I already have an account -> WelcomeLoginScreen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(
              (ref) => _TestAuthNotifier(
                const AuthState(status: AuthStatus.unauthenticated),
              ),
            ),
          ],
          child: const MaterialApp(home: WelcomeEntryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeLoginScreen), findsOneWidget);
    });

    testWidgets('Authenticated user with incomplete onboarding -> UserRegistrationScreen', (tester) async {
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
                    username: 'Tester',
                    avatarUrl: '',
                    role: UserRole.user,
                    onboardingCompleted: false,
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: HerSyncAuthGateway()),
        ),
      );
      await tester.pump();
      expect(find.byType(UserRegistrationScreen), findsOneWidget);
    });
  });

  group('Skip & Skip All behavior', () {
    test('hasEnoughInformation is false when < 4 questions answered and true when >= 4', () {
      const empty = EarlyRiskAssessment();
      expect(empty.hasEnoughInformation, isFalse);

      const partial = EarlyRiskAssessment(
        periodRegularity: 'Regular',
        typicalCycleLength: '25–30 days',
        periodGap90Days: 'No',
        facialBodyHairGrowth: 'No',
      );
      expect(partial.hasEnoughInformation, isTrue);
    });

    test('clear methods clear selected answers without filling defaults', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(onboardingProvider.notifier);

      notifier.setPeriodRegularityRisk('Regular');
      expect(container.read(onboardingProvider).periodRegularityRisk, 'Regular');
      notifier.clearPeriodRegularityRisk();
      expect(container.read(onboardingProvider).periodRegularityRisk, isNull);
    });

    testWidgets('Skipping pregnancy question routes to PregnancyAwareResultScreen and leaves status null', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(onboardingProvider.notifier).setPregnancyStatus('No');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: EarlyRiskPregnancyScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(container.read(onboardingProvider).pregnancyStatus, isNull);
      expect(find.byType(PregnancyAwareResultScreen), findsOneWidget);
    });

    testWidgets('Skip all keeps existing answers and leaves skipped ones null', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(onboardingProvider.notifier).setPeriodRegularityRisk('Irregular');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: EarlyRiskCycleLengthScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip all'));
      await tester.pumpAndSettle();

      final state = container.read(onboardingProvider);
      expect(state.periodRegularityRisk, 'Irregular');
      expect(state.typicalCycleLength, isNull);
    });

    testWidgets('EarlyRiskResultScreen shows Not enough information when insufficient answers', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: EarlyRiskResultScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Not enough information'), findsOneWidget);
      expect(find.text('Answer questions'), findsOneWidget);
    });
  });

  group('Period Cycle calculations', () {
    final service = CycleCalculationService();

    test('Empty records do not assume 28 days or fake day 12', () {
      final insights = service.computeInsights(
        const [],
        today: DateTime(2026, 6, 15),
      );
      expect(insights.hasHistory, isFalse);
      expect(insights.isCycleLengthKnown, isFalse);
      expect(insights.currentDayOfCycle, 0);
      expect(insights.predictedNextPeriod, isNull);
    });

    test('1 period + unknown cycle length does not assume 28 days', () {
      final insights = service.computeInsights(
        [
          PeriodRecord(
            id: '1',
            userId: 'u1',
            startDate: DateTime(2026, 6, 1),
          ),
        ],
        today: DateTime(2026, 6, 10),
        usualCycleLength: null,
      );
      expect(insights.hasHistory, isTrue);
      expect(insights.isCycleLengthKnown, isFalse);
      expect(insights.predictedNextPeriod, isNull);
      expect(insights.averageCycleLength, 0);
    });

    test('1 period + usual cycle length computes lastStart + cycleLength', () {
      final insights = service.computeInsights(
        [
          PeriodRecord(
            id: '1',
            userId: 'u1',
            startDate: DateTime(2026, 6, 1),
          ),
        ],
        today: DateTime(2026, 6, 10),
        usualCycleLength: 30,
      );
      expect(insights.isCycleLengthKnown, isTrue);
      expect(insights.predictedNextPeriod, DateTime(2026, 7, 1));
      expect(insights.daysUntilNextPeriod, 21);
      expect(insights.isOverdue, isFalse);
    });

    test('3+ logged period starts use average cycle length from starts', () {
      final insights = service.computeInsights(
        [
          PeriodRecord(id: '1', userId: 'u1', startDate: DateTime(2026, 4, 1)),
          PeriodRecord(id: '2', userId: 'u1', startDate: DateTime(2026, 5, 1)),
          PeriodRecord(id: '3', userId: 'u1', startDate: DateTime(2026, 6, 2)),
        ],
        today: DateTime(2026, 6, 10),
        usualCycleLength: 26,
      );
      expect(insights.averageCycleLength, 31);
      expect(insights.predictedNextPeriod, DateTime(2026, 7, 3));
    });

    test('Irregular cycle provides an estimated range and handles overdue dates', () {
      final insights = service.computeInsights(
        [
          PeriodRecord(
            id: '1',
            userId: 'u1',
            startDate: DateTime(2026, 5, 1),
          ),
        ],
        today: DateTime(2026, 6, 5),
        usualCycleLength: 30,
        isRegular: false,
      );
      expect(insights.isRegular, isFalse);
      expect(insights.estimatedRangeStart, DateTime(2026, 5, 28));
      expect(insights.estimatedRangeEnd, DateTime(2026, 6, 5));
      expect(insights.isOverdue, isTrue);
      expect(insights.overdueDays, 5);
    });
  });
}
