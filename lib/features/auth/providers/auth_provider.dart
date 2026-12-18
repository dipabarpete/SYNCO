import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../models/app_user.dart';
import '../../../models/user_profile.dart';
import '../services/auth_service.dart';

enum AuthStatus {
  initial,
  unauthenticated,
  authenticating,
  authenticated,
  error,
}

class AuthState {
  final AuthStatus status;
  final AppUser? user;
  final UserProfile? userProfile;
  final String? errorMessage;
  final String? infoNoticeMessage;

  const AuthState({
    required this.status,
    this.user,
    this.userProfile,
    this.errorMessage,
    this.infoNoticeMessage,
  });

  factory AuthState.initial() {
    return const AuthState(
      status: AuthStatus.initial,
    );
  }

  factory AuthState.unauthenticated() {
    return const AuthState(
      status: AuthStatus.unauthenticated,
    );
  }

  factory AuthState.authenticating() {
    return const AuthState(
      status: AuthStatus.authenticating,
    );
  }

  factory AuthState.authenticated({
    AppUser? user,
    UserProfile? userProfile,
  }) {
    return AuthState(
      status: AuthStatus.authenticated,
      user: user,
      userProfile: userProfile,
    );
  }

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    UserProfile? userProfile,
    String? errorMessage,
    String? infoNoticeMessage,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      userProfile: userProfile ?? this.userProfile,
      errorMessage: errorMessage,
      infoNoticeMessage: infoNoticeMessage,
    );
  }

  bool get isOnboardingCompleted =>
      userProfile?.onboardingCompleted ?? true;
}


// -----------------------------------------------------------------------------
// PROVIDERS
// -----------------------------------------------------------------------------

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);

  return AuthNotifier(authService);
});


// -----------------------------------------------------------------------------
// AUTH NOTIFIER
// -----------------------------------------------------------------------------

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;

  StreamSubscription<AppUser?>? _authSubscription;
  String? _loadingProfileUserId;

  AuthNotifier(this._authService)
      : super(AuthState.initial()) {
    debugPrint(
      '[AUTH] AuthNotifier created.',
    );

    _initialize();
  }


  // ---------------------------------------------------------------------------
  // INITIAL AUTHENTICATION
  // ---------------------------------------------------------------------------

  Future<void> _initialize() async {
    debugPrint(
      '[AUTH] Starting authentication initialization...',
    );

    try {
      // ---------------------------------------------------------
      // STEP 1:
      // Check the session that was persisted on device.
      // ---------------------------------------------------------

      final user = _authService.currentUser;

      debugPrint(
        '[AUTH] Persisted session: '
        '${user != null ? "EXISTS" : "NULL"}',
      );

      if (user != null) {
        debugPrint(
          '[AUTH] Restored user ID: ${user.id}',
        );

        // We have a valid persisted session.
        // Immediately mark the user as authenticated without blocking on network,
        // then load cached + fresh profile in the background.
        state = AuthState.authenticated(user: user);
        unawaited(_setAuthenticatedState(user));
      } else {
        // No previous login exists.
        state = AuthState.unauthenticated();

        debugPrint(
          '[AUTH] No persisted session. User is unauthenticated.',
        );
      }

      // ---------------------------------------------------------
      // STEP 2:
      // Listen for future authentication changes.
      // ---------------------------------------------------------

      _authSubscription =
          _authService.authStateChanges.listen((user) {
        debugPrint(
          '[AUTH] Auth event user: '
          '${user?.id ?? "NONE"}',
        );

        _handleAuthStateChange(user);
      });

      debugPrint(
        '[AUTH] Authentication initialization completed.',
      );
    } catch (e, stackTrace) {
      debugPrint(
        '[AUTH] Authentication initialization ERROR: $e',
      );

      debugPrint(
        '[AUTH] Stack trace: $stackTrace',
      );

      if (mounted) {
        state = AuthState.unauthenticated().copyWith(
          errorMessage: 'Unable to restore authentication session.',
        );
      }
    }
  }


  // ---------------------------------------------------------------------------
  // HANDLE AUTH EVENTS
  // ---------------------------------------------------------------------------

  void _handleAuthStateChange(
    AppUser? user,
  ) {
    debugPrint(
      '[AUTH] Handling auth state change.',
    );

    if (user != null) {
      // Avoid resetting an already-loaded or currently-loading session for the same user.
      if ((state.status == AuthStatus.authenticated &&
              state.user?.id == user.id) ||
          _loadingProfileUserId == user.id) {
        return;
      }

      debugPrint(
        '[AUTH] Valid session detected for user: '
        '${user.id}',
      );

      _setAuthenticatedState(user);

      return;
    }

    debugPrint(
      '[AUTH] User signed out or session is null.',
    );

    if (mounted && state.status != AuthStatus.unauthenticated) {
      state = AuthState.unauthenticated();
    }
  }


  // ---------------------------------------------------------------------------
  // SET AUTHENTICATED STATE (INSTANT ROUTE + BACKGROUND PROFILE SYNC)
  // ---------------------------------------------------------------------------

  Future<void> _setAuthenticatedState(
    AppUser user,
  ) async {
    if (_loadingProfileUserId == user.id) return;
    _loadingProfileUserId = user.id;

    debugPrint(
      '[AUTH] Background profile sync started for user: ${user.id}',
    );

    // Ensure the user is immediately authenticated so the UI never blocks on
    // a full-screen loading gate while the profile loads.
    if (mounted && state.status != AuthStatus.authenticated) {
      state = AuthState.authenticated(
        user: user,
        userProfile: state.user?.id == user.id ? state.userProfile : null,
      );
    }

    try {
      // 1. Apply locally cached profile in parallel if it resolves first.
      unawaited(
        _authService.getCachedProfile(user.id).then((cached) {
          if (!mounted || cached == null) return;
          if (state.user?.id == user.id && state.userProfile == null) {
            state = AuthState.authenticated(
              user: user,
              userProfile: cached,
            );
          }
        }).catchError((_) {}),
      );

      // 2. Refresh from Firestore in the background immediately.
      final dbProfile = await _authService.createOrGetProfile(user);

      if (!mounted) return;
      final current = _authService.currentUser;
      if (current != null && current.id != user.id) return;

      state = AuthState.authenticated(
        user: user,
        userProfile: dbProfile,
      );

      debugPrint(
        '[AUTH] Database profile loaded successfully (role=${dbProfile.role.name}, onboardingCompleted=${dbProfile.onboardingCompleted}).',
      );
    } catch (e) {
      debugPrint(
        '[AUTH] Background profile refresh error (keeping app usable): $e',
      );

      // Never block or sign out the user when offline or if Firestore is slow.
      // Keep them authenticated with cached profile (or null if first-time).
      if (mounted && state.user?.id == user.id) {
        state = AuthState.authenticated(
          user: user,
          userProfile: state.userProfile,
        );
      }
    } finally {
      if (_loadingProfileUserId == user.id) {
        _loadingProfileUserId = null;
      }
    }
  }

  Future<void> retryProfileLoad() async {
    final user = state.user ?? _authService.currentUser;
    if (user == null) {
      state = AuthState.unauthenticated();
      return;
    }
    await _setAuthenticatedState(user);
  }


  // ---------------------------------------------------------------------------
  // GOOGLE AUTHENTICATION
  // ---------------------------------------------------------------------------

  Future<void> startGoogleAuth() async {
    state = AuthState.authenticating();

    final result =
        await _authService.signInWithGoogle();

    if (!result.isSuccess) {
      state = AuthState.unauthenticated().copyWith(
        errorMessage:
            result.errorMessage ??
            'Google Sign-In failed.',
      );
    }
  }


  // ---------------------------------------------------------------------------
  // PHONE OTP
  // ---------------------------------------------------------------------------

  Future<AuthResult> sendPhoneOtp({
    required String countryCode,
    required String phoneNumber,
  }) async {
    return await _authService.sendOtp(
      countryCode: countryCode,
      phoneNumber: phoneNumber,
    );
  }


  // ---------------------------------------------------------------------------
  // VERIFY PHONE OTP
  // ---------------------------------------------------------------------------

  Future<bool> verifyPhoneOtp({
    required String phoneNumber,
    required String otpCode,
  }) async {
    state = AuthState.authenticating();

    final result =
        await _authService.verifyOtp(
      phoneNumber: phoneNumber,
      otpCode: otpCode,
    );

    if (result.isSuccess &&
        result.user != null) {
      await _setAuthenticatedState(
        result.user!,
      );

      return true;
    }

    state = AuthState.unauthenticated().copyWith(
      errorMessage:
          result.errorMessage ??
          'Invalid verification code.',
    );

    return false;
  }


  // ---------------------------------------------------------------------------
  // EMAIL LOGIN
  // ---------------------------------------------------------------------------

  Future<bool> loginWithEmail({
    required String email,
    required String password,
  }) async {
    state = AuthState.authenticating();

    final result =
        await _authService.signInWithEmail(
      email: email,
      password: password,
    );

    if (result.isSuccess &&
        result.user != null) {
      await _setAuthenticatedState(
        result.user!,
      );

      return true;
    }

    state = AuthState.unauthenticated().copyWith(
      errorMessage:
          result.errorMessage ??
          'Login failed. Please check details.',
    );

    return false;
  }


  // ---------------------------------------------------------------------------
  // EMAIL SIGN UP
  // ---------------------------------------------------------------------------

  Future<bool> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    state = AuthState.authenticating();

    final result =
        await _authService.signUpWithEmail(
      email: email,
      password: password,
    );

    if (result.isSuccess &&
        result.user != null) {
      await _setAuthenticatedState(
        result.user!,
      );

      return true;
    }

    state = AuthState.unauthenticated().copyWith(
      errorMessage:
          result.errorMessage ??
          'Sign up failed. Please try again.',
    );

    return false;
  }


  // ---------------------------------------------------------------------------
  // PASSWORD RESET
  // ---------------------------------------------------------------------------

  Future<AuthResult> sendPasswordReset(
    String email,
  ) async {
    return await _authService.sendPasswordResetEmail(
      email,
    );
  }


  // ---------------------------------------------------------------------------
  // LOGOUT
  // ---------------------------------------------------------------------------

  Future<void> logout() async {
    debugPrint(
      '[AUTH] Logging out...',
    );

    await _authService.signOut();

    if (mounted) {
      state = AuthState.unauthenticated();
    }
    AppNavigator.popToRoot();

    debugPrint(
      '[AUTH] Logout completed.',
    );
  }


  // ---------------------------------------------------------------------------
  // DELETE ACCOUNT
  // ---------------------------------------------------------------------------

  Future<void> deleteAccount() async {
    debugPrint(
      '[AUTH] Deleting account...',
    );

    await _authService.deleteAccount();

    if (mounted) {
      state = AuthState.unauthenticated();
    }
    AppNavigator.popToRoot();

    debugPrint(
      '[AUTH] Account deletion completed.',
    );
  }


  // ---------------------------------------------------------------------------
  // UPDATE PROFILE
  // ---------------------------------------------------------------------------

  Future<bool> updateLocalProfile(
    UserProfile newProfile,
  ) async {
    if (Backend.firestore == null) {
      // Allow local-only completion in unit/widget tests without Firebase.
      state = state.copyWith(
        userProfile: newProfile,
        status: AuthStatus.authenticated,
        errorMessage: null,
      );
      return true;
    }

    try {
      await _authService.updateProfile(
        newProfile,
      );

      if (mounted) {
        state = state.copyWith(
          userProfile: newProfile,
          status: AuthStatus.authenticated,
          errorMessage: null,
        );
      }

      debugPrint(
        '[AUTH] Profile updated in backend.',
      );

      return true;
    } catch (e) {
      debugPrint(
        '[AUTH] Error syncing profile to backend: $e',
      );

      if (mounted) {
        state = state.copyWith(
          errorMessage: _authService.formatProfileError(e),
        );
      }

      return false;
    }
  }

  Future<void> patchProfileFields(
    Map<String, dynamic> changedFields,
    UserProfile updatedLocalProfile,
  ) async {
    if (Backend.firestore != null && changedFields.isNotEmpty) {
      try {
        await _authService.patchProfileFields(
          updatedLocalProfile.id,
          changedFields,
        );
      } catch (e) {
        final message = _authService.formatProfileError(e);
        if (mounted) {
          state = state.copyWith(errorMessage: message);
        }
        throw Exception(message);
      }
    }

    if (mounted) {
      state = state.copyWith(
        userProfile: updatedLocalProfile,
        status: AuthStatus.authenticated,
        errorMessage: null,
      );
    }
    await _authService.cacheProfileLocally(updatedLocalProfile);
  }


  // ---------------------------------------------------------------------------
  // CLEAR MESSAGES
  // ---------------------------------------------------------------------------

  void clearMessages() {
    state = state.copyWith(
      errorMessage: null,
      infoNoticeMessage: null,
    );
  }


  // ---------------------------------------------------------------------------
  // DISPOSE
  // ---------------------------------------------------------------------------

  @override
  void dispose() {
    debugPrint(
      '[AUTH] AuthNotifier disposed.',
    );

    _authSubscription?.cancel();

    super.dispose();
  }
}