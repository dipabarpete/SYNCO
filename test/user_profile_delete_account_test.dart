import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/core/navigation/app_navigator.dart';
import 'package:hersync/features/auth/providers/auth_provider.dart';
import 'package:hersync/features/auth/screens/welcome_entry_screen.dart';
import 'package:hersync/features/auth/services/auth_service.dart';
import 'package:hersync/features/home/user_profile_screen.dart';
import 'package:hersync/models/app_user.dart';
import 'package:hersync/models/user_profile.dart';

class _FakeDeleteAuthService extends AuthService {
  final AppUser _initialUser =
      const AppUser(id: 'u1', email: 'test@synco.app');
  final UserProfile _initialProfile = UserProfile(
    id: 'u1',
    username: 'Test User',
    email: 'test@synco.app',
    avatarUrl: '',
    onboardingCompleted: true,
  );
  final bool shouldFailDelete;
  final StreamController<AppUser?> _controller =
      StreamController<AppUser?>.broadcast();

  int deleteCallCount = 0;
  int signOutCallCount = 0;

  _FakeDeleteAuthService({this.shouldFailDelete = false});

  @override
  AppUser? get currentUser => _initialUser;

  @override
  Stream<AppUser?> get authStateChanges => _controller.stream;

  @override
  Future<UserProfile?> getCachedProfile(String uid) async => _initialProfile;

  @override
  Future<UserProfile> createOrGetProfile(AppUser user) async => _initialProfile;

  @override
  Future<void> signOut() async {
    signOutCallCount++;
    _controller.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    deleteCallCount++;
    if (shouldFailDelete) {
      throw Exception('Please log out and log back in to delete your account.');
    }
    _controller.add(null);
  }
}

class _TestAuthRoot extends ConsumerWidget {
  const _TestAuthRoot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    if (authState.status == AuthStatus.authenticated) {
      return const Scaffold(body: Center(child: Text('Authenticated Home')));
    }
    return const WelcomeEntryScreen();
  }
}

Future<ProviderContainer> _openProfileOnGateway(
  WidgetTester tester,
  _FakeDeleteAuthService service,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(service),
      ],
      child: MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        home: const _TestAuthRoot(),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final nav = AppNavigator.navigatorKey.currentState!;
  nav.push(
    MaterialPageRoute(builder: (_) => const UserProfileScreen()),
  );
  await tester.pumpAndSettle();

  return ProviderScope.containerOf(
    tester.element(find.byType(UserProfileScreen)),
  );
}

void main() {
  testWidgets(
    'Delete My Account button appears directly above Sign Out and Cancel makes no changes',
    (tester) async {
      final service = _FakeDeleteAuthService();
      final container = await _openProfileOnGateway(tester, service);

      final deleteBtn = find.widgetWithText(OutlinedButton, 'Delete My Account');
      final signOutBtn = find.widgetWithText(OutlinedButton, 'Sign Out');

      await tester.ensureVisible(signOutBtn);
      await tester.pumpAndSettle();

      expect(deleteBtn, findsOneWidget);
      expect(signOutBtn, findsOneWidget);
      expect(
        tester.getTopLeft(deleteBtn).dy,
        lessThan(tester.getTopLeft(signOutBtn).dy),
      );

      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.text('Delete Account?'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to permanently delete your account? This action cannot be undone.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete Account'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Account?'), findsNothing);
      expect(service.deleteCallCount, 0);
      expect(service.signOutCallCount, 0);
      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(
        container.read(authNotifierProvider).status,
        AuthStatus.authenticated,
      );
    },
  );

  testWidgets(
    'Confirming Delete Account deletes account, clears session, and redirects to WelcomeEntryScreen',
    (tester) async {
      final service = _FakeDeleteAuthService();
      final container = await _openProfileOnGateway(tester, service);

      final deleteBtn = find.widgetWithText(OutlinedButton, 'Delete My Account');
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Account'));
      await tester.pumpAndSettle();

      expect(service.deleteCallCount, 1);
      expect(service.signOutCallCount, 0);
      expect(
        container.read(authNotifierProvider).status,
        AuthStatus.unauthenticated,
      );
      expect(find.byType(UserProfileScreen), findsNothing);
      expect(find.byType(WelcomeEntryScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Failed account deletion shows error SnackBar and keeps user signed in',
    (tester) async {
      final service = _FakeDeleteAuthService(shouldFailDelete: true);
      final container = await _openProfileOnGateway(tester, service);

      final deleteBtn = find.widgetWithText(OutlinedButton, 'Delete My Account');
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Account'));
      await tester.pumpAndSettle();

      expect(service.deleteCallCount, 1);
      expect(
        find.text('Please log out and log back in to delete your account.'),
        findsOneWidget,
      );
      expect(
        container.read(authNotifierProvider).status,
        AuthStatus.authenticated,
      );
      expect(find.byType(UserProfileScreen), findsOneWidget);
    },
  );
}
