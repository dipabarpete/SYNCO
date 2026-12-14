import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/navigation/app_navigator.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/custom_bottom_nav_bar.dart';
import 'core/widgets/synco_ui.dart';
import 'models/user_profile.dart';

import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/auth/screens/welcome_entry_screen.dart';

import 'features/doctor/screens/verification/professional_step_screen.dart';
import 'features/onboarding/screens/user_registration_screen.dart';

import 'features/doctor_dashboard/screens/doctor_dashboard_screen.dart';
import 'features/home/home_dashboard_screen.dart';

import 'features/doctor/screens/find_doctor_screen.dart';
import 'features/whisper_room/whisper_room_screen.dart';
import 'features/pink_corner/pink_corner_screen.dart';
import 'features/health/health_tracking_screen.dart';
import 'core/services/notification_controller.dart';


// =============================================================================
// HERSYNC APP
// =============================================================================

class HerSyncApp extends ConsumerWidget {
  const HerSyncApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'SYNCO',
      debugShowCheckedModeBanner: false,

      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,

      navigatorKey: AppNavigator.navigatorKey,

      builder: (context, child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },

      home: const HerSyncAuthGateway(),
    );
  }
}


// =============================================================================
// AUTHENTICATION GATEWAY
// =============================================================================
//
// This widget decides which screen the user should see:
//
// 1. AuthStatus.initial
//       ↓
//    Splash screen while session is restored
//
// 2. AuthStatus.authenticated
//       ↓
//    Dashboard / Doctor Dashboard / Onboarding
//
// 3. AuthStatus.unauthenticated
//       ↓
//    Login screen
//
// =============================================================================

class HerSyncAuthGateway extends ConsumerStatefulWidget {
  const HerSyncAuthGateway({super.key});

  @override
  ConsumerState<HerSyncAuthGateway> createState() =>
      _HerSyncAuthGatewayState();
}

class _HerSyncAuthGatewayState
    extends ConsumerState<HerSyncAuthGateway> {

  bool _isSplashDone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Deep-link handler for notification taps: opens the Consultation Room
    // of the appointment carried in the payload.
    NotificationService().onPayloadTap = _handleNotificationPayload;
  }

  void _handleNotificationPayload(String payload) {
    if (!payload.startsWith('consultation:')) return;
    final appointmentId = payload.split(':').last;
    if (appointmentId.isEmpty) return;
    final role = ref.read(authNotifierProvider).userProfile?.role ??
        UserRole.user;
    AppNavigator.openConsultationRoom(appointmentId, role);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    debugPrint(
      '[DIAGNOSTIC] HerSyncAuthGateway build: '
      'status=${authState.status}, '
      'splashDone=$_isSplashDone',
    );


    // -------------------------------------------------------------------------
    // STEP 1: AUTHENTICATION IS STILL BEING INITIALIZED
    // -------------------------------------------------------------------------
    //
    // AuthNotifier starts with AuthStatus.initial.
    //
    // During this period it checks:
    //
    //     Firebase Auth session
    //
    // If a previous session exists, AuthNotifier changes the state to:
    //
    //     AuthStatus.authenticated
    //
    // If there is no session, it changes to:
    //
    //     AuthStatus.unauthenticated
    //
    // We MUST NOT show LoginScreen while status is still "initial".
    // -------------------------------------------------------------------------

    if (authState.status == AuthStatus.initial || !_isSplashDone) {
      return SplashScreen(
        onSplashComplete: () {
          if (!mounted) return;
          setState(() {
            _isSplashDone = true;
          });
        },
      );
    }

    // -------------------------------------------------------------------------
    // STEP 2: AUTH OR PROFILE IS LOADING
    // -------------------------------------------------------------------------

    if (authState.status == AuthStatus.authenticating) {
      return const _AuthLoadingScreen();
    }

    // -------------------------------------------------------------------------
    // STEP 3: PROFILE / AUTH ERROR (NEVER SILENTLY REDIRECT TO LOGIN)
    // -------------------------------------------------------------------------

    if (authState.status == AuthStatus.error) {
      return _AuthErrorScreen(
        message: authState.errorMessage ??
            'Unable to load your profile. Please try again.',
        onRetry: () =>
            ref.read(authNotifierProvider.notifier).retryProfileLoad(),
        onLogout: () => ref.read(authNotifierProvider.notifier).logout(),
      );
    }

    // -------------------------------------------------------------------------
    // STEP 4: USER IS AUTHENTICATED
    // -------------------------------------------------------------------------

    if (authState.status == AuthStatus.authenticated) {
      final profile = authState.userProfile;
      if (profile == null) {
        return const _AuthLoadingScreen();
      }

      if (profile.role == UserRole.doctor) {
        if (!profile.onboardingCompleted) {
          debugPrint('[DIAGNOSTIC] ROUTING TO DOCTOR ONBOARDING');
          return const ProfessionalStepScreen();
        }
        debugPrint('[DIAGNOSTIC] ROUTING TO DOCTOR DASHBOARD');
        return const DoctorDashboardScreen();
      }

      if (!profile.onboardingCompleted) {
        debugPrint('[DIAGNOSTIC] RESUMING USER ONBOARDING');
        return const UserRegistrationScreen();
      }

      debugPrint('[DIAGNOSTIC] ROUTING TO USER DASHBOARD');
      return const HerSyncMainLayout();
    }

    // -------------------------------------------------------------------------
    // STEP 5: USER IS NOT AUTHENTICATED
    // -------------------------------------------------------------------------

    debugPrint(
      '[DIAGNOSTIC] ROUTING TO WELCOME ENTRY. Status=${authState.status}',
    );

    return const WelcomeEntryScreen();
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SyncoFloralBackground(
        child: SyncoStateView(
          isLoading: true,
          title: 'Preparing your space',
          subtitle: 'Syncing your SYNCO profile...',
        ),
      ),
    );
  }
}

class _AuthErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  const _AuthErrorScreen({
    required this.message,
    required this.onRetry,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SyncoFloralBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: SyncoCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 48,
                      color: Color(0xFFC94A6E),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15),
                    ),
                    const SizedBox(height: 24),
                    SyncoPillButton(label: 'Retry', onPressed: onRetry),
                    const SizedBox(height: 12),
                    SyncoSecondaryPillButton(
                      label: 'Log Out',
                      onPressed: onLogout,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


// =============================================================================
// MAIN APPLICATION LAYOUT
// =============================================================================
//
// Bottom navigation:
//
// 0 → Home
// 1 → Whisper Room
// 2 → Find a Doctor / Consult
// 3 → Pink Corner
// 4 → Health Tracking
//
// =============================================================================

class HerSyncMainLayout extends ConsumerStatefulWidget {
  final int initialIndex;

  const HerSyncMainLayout({super.key, this.initialIndex = 0});

  @override
  ConsumerState<HerSyncMainLayout> createState() =>
      _HerSyncMainLayoutState();
}

class _HerSyncMainLayoutState
    extends ConsumerState<HerSyncMainLayout> {

  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }


  final List<Widget> _screens = const [
    HomeDashboardScreen(),
    WhisperRoomScreen(),
    FindDoctorScreen(),
    PinkCornerScreen(),
    HealthTrackingScreen(),
  ];


  @override
  Widget build(BuildContext context) {
    // Initialize notifications listener for the patient
    ref.read(notificationControllerProvider);

    return Scaffold(
      extendBody: true,

      // -----------------------------------------------------------------------
      // CURRENT SCREEN
      // -----------------------------------------------------------------------

      body: IndexedStack(
        index: _currentIndex,
        children: List.generate(
          _screens.length,
          (i) => TickerMode(
            enabled: i == _currentIndex,
            child: _screens[i],
          ),
        ),
      ),


      // -----------------------------------------------------------------------
      // BOTTOM NAVIGATION
      // -----------------------------------------------------------------------

      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _currentIndex,

        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }
}