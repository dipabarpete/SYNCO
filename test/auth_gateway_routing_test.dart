import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/app.dart';
import 'package:hersync/features/auth/providers/auth_provider.dart';
import 'package:hersync/features/auth/screens/welcome_entry_screen.dart';
import 'package:hersync/features/auth/screens/welcome_login_screen.dart';
import 'package:hersync/features/auth/services/auth_service.dart';
import 'package:hersync/features/doctor/screens/doctor_auth_screen.dart';
import 'package:hersync/features/doctor/screens/verification/professional_step_screen.dart';
import 'package:hersync/features/doctor_dashboard/providers/doctor_provider.dart';
import 'package:hersync/features/doctor_dashboard/screens/doctor_dashboard_screen.dart';
import 'package:hersync/features/onboarding/screens/onboarding_name_screen.dart';
import 'package:hersync/features/onboarding/screens/role_selection_screen.dart';
import 'package:hersync/models/app_user.dart';
import 'package:hersync/models/user_profile.dart';

class _FakeAuthService extends AuthService {
  final AppUser? initialUser;
  final Future<UserProfile> Function(AppUser user)? onGetProfile;
  final StreamController<AppUser?> _controller =
      StreamController<AppUser?>.broadcast();

  _FakeAuthService({this.initialUser, this.onGetProfile});

  @override
  AppUser? get currentUser => initialUser;

  @override
  Stream<AppUser?> get authStateChanges => _controller.stream;

  @override
  Future<UserProfile> createOrGetProfile(AppUser user) async {
    if (onGetProfile != null) return onGetProfile!(user);
    return UserProfile(
      id: user.id,
      username: 'Test User',
      avatarUrl: '',
      onboardingCompleted: true,
    );
  }

  @override
  Future<void> signOut() async {
    _controller.add(null);
  }
}

Widget _pumpGateway(
  _FakeAuthService service, {
  List<Override> extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: [
      authServiceProvider.overrideWithValue(service),
      ...extraOverrides,
    ],
    child: const HerSyncApp(),
  );
}

void main() {
  testWidgets('Unauthenticated: Welcome -> Get Started -> Role Selection -> User / Doctor',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeAuthService();
    await tester.pumpWidget(_pumpGateway(service));

    // Wait past SplashScreen (1800ms)
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeEntryScreen), findsOneWidget);

    // Get Started -> RoleSelectionScreen
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.byType(RoleSelectionScreen), findsOneWidget);

    // Doctor -> DoctorAuthScreen
    await tester.tap(find.text('Continue as a Doctor / Consultant'));
    await tester.pumpAndSettle();
    expect(find.byType(DoctorAuthScreen), findsOneWidget);

    // Back to RoleSelection -> User -> WelcomeLoginScreen
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue as a User'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeLoginScreen), findsOneWidget);
  });

  testWidgets('Unauthenticated: "I already have an account" -> WelcomeLoginScreen',
      (tester) async {
    final service = _FakeAuthService();
    await tester.pumpWidget(_pumpGateway(service));

    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();

    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeLoginScreen), findsOneWidget);
  });

  testWidgets('Loading profile shows loading indicator, never flashes RoleSelection',
      (tester) async {
    final completer = Completer<UserProfile>();
    final service = _FakeAuthService(
      initialUser: const AppUser(id: 'u1', email: 'u1@example.com'),
      onGetProfile: (_) => completer.future,
    );

    await tester.pumpWidget(_pumpGateway(service));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(RoleSelectionScreen), findsNothing);
    expect(find.byType(WelcomeLoginScreen), findsNothing);

    completer.complete(
      UserProfile(
        id: 'u1',
        username: 'Aarohi',
        avatarUrl: '',
        onboardingCompleted: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HerSyncMainLayout), findsOneWidget);
  });

  testWidgets('Profile error shows readable message with Retry & Log Out, never loops',
      (tester) async {
    bool shouldFail = true;
    final service = _FakeAuthService(
      initialUser: const AppUser(id: 'u1', email: 'u1@example.com'),
      onGetProfile: (u) async {
        if (shouldFail) throw Exception('network down');
        return UserProfile(
          id: u.id,
          username: 'Aarohi',
          avatarUrl: '',
          onboardingCompleted: true,
        );
      },
    );

    await tester.pumpWidget(_pumpGateway(service));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);
    expect(find.byType(WelcomeLoginScreen), findsNothing);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(HerSyncMainLayout), findsOneWidget);
  });

  testWidgets('Logged in user with incomplete onboarding resumes OnboardingNameScreen',
      (tester) async {
    final service = _FakeAuthService(
      initialUser: const AppUser(id: 'u2', email: 'u2@example.com'),
      onGetProfile: (u) async => UserProfile(
        id: u.id,
        username: 'New User',
        avatarUrl: '',
        role: UserRole.user,
        onboardingCompleted: false,
      ),
    );

    await tester.pumpWidget(_pumpGateway(service));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingNameScreen), findsOneWidget);
    expect(find.byType(WelcomeLoginScreen), findsNothing);
  });

  testWidgets('Logged in doctor with incomplete onboarding routes to ProfessionalStepScreen',
      (tester) async {
    final incompleteDoc = _FakeAuthService(
      initialUser: const AppUser(id: 'd1', email: 'd1@example.com'),
      onGetProfile: (u) async => UserProfile(
        id: u.id,
        username: 'Dr. Roy',
        avatarUrl: '',
        role: UserRole.doctor,
        onboardingCompleted: false,
      ),
    );

    await tester.pumpWidget(_pumpGateway(incompleteDoc));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
    expect(find.byType(ProfessionalStepScreen), findsOneWidget);
  });

  testWidgets('Logged in verified doctor routes to DoctorDashboardScreen',
      (tester) async {
    final verifiedDoc = _FakeAuthService(
      initialUser: const AppUser(id: 'd2', email: 'd2@example.com'),
      onGetProfile: (u) async => UserProfile(
        id: u.id,
        username: 'Dr. Sen',
        avatarUrl: '',
        role: UserRole.doctor,
        onboardingCompleted: true,
      ),
    );

    await tester.pumpWidget(
      _pumpGateway(
        verifiedDoc,
        extraOverrides: [
          currentDoctorProvider.overrideWith((ref) => Future.value(null)),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
    expect(find.byType(DoctorDashboardScreen), findsOneWidget);
  });

  testWidgets('Logout returns to WelcomeEntryScreen', (tester) async {
    final service = _FakeAuthService(
      initialUser: const AppUser(id: 'u3', email: 'u3@example.com'),
      onGetProfile: (u) async => UserProfile(
        id: u.id,
        username: 'Aarohi',
        avatarUrl: '',
        role: UserRole.user,
        onboardingCompleted: true,
      ),
    );

    await tester.pumpWidget(_pumpGateway(service));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
    expect(find.byType(HerSyncMainLayout), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(HerSyncMainLayout)),
    );
    await container.read(authNotifierProvider.notifier).logout();
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeEntryScreen), findsOneWidget);
  });
}
