import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/backend.dart';
import '../../../models/app_user.dart';
import '../../../models/user_profile.dart';

/// Clean authentication result object encapsulating success status, user data, profile, and errors.
class AuthResult {
  final bool isSuccess;
  final AppUser? user;
  final UserProfile? profile;
  final String? errorMessage;
  final bool isRealAuthPending;

  const AuthResult({
    required this.isSuccess,
    this.user,
    this.profile,
    this.errorMessage,
    this.isRealAuthPending = false,
  });

  factory AuthResult.success({
    AppUser? user,
    UserProfile? profile,
  }) {
    return AuthResult(
      isSuccess: true,
      user: user,
      profile: profile,
    );
  }

  factory AuthResult.failure(String errorMessage) {
    return AuthResult(
      isSuccess: false,
      errorMessage: errorMessage,
    );
  }

  factory AuthResult.pendingService(String message) {
    return AuthResult(
      isSuccess: false,
      errorMessage: message,
      isRealAuthPending: true,
    );
  }
}

/// Service layer providing Firebase Authentication.
class AuthService {
  fb.FirebaseAuth? get _firebaseAuth => Backend.auth;

  /// Current authenticated user.
  AppUser? get currentUser {
    final user = _firebaseAuth?.currentUser;
    return user != null ? AppUser.fromFirebase(user) : null;
  }

  /// Stream of authenticated user changes.
  Stream<AppUser?> get authStateChanges {
    final auth = _firebaseAuth;
    if (auth == null) return const Stream.empty();
    return auth.authStateChanges().map(
          (user) => user != null ? AppUser.fromFirebase(user) : null,
        );
  }

  // -------------------------------------------------------------------------
  // GOOGLE SIGN-IN
  // -------------------------------------------------------------------------

  Future<AuthResult> signInWithGoogle() async {
    final auth = _firebaseAuth;
    if (auth == null) {
      return AuthResult.failure('Firebase client is not initialized.');
    }

    try {
      // Android uses the native GoogleSignIn plugin for best UX.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return _signInWithGoogleNative(auth);
      }

      // Web (and all other platforms) — use signInWithPopup.
      // signInWithProvider() is not implemented on Flutter Web;
      // signInWithPopup() is the correct web method.
      final provider = fb.GoogleAuthProvider();
      provider.setCustomParameters({'prompt': 'select_account'});

      debugPrint('[DIAGNOSTIC] signInWithGoogle (Web popup) launching...');
      final cred = await auth.signInWithPopup(provider);

      debugPrint('[DIAGNOSTIC] Firebase Google sign-in user: ${cred.user?.uid ?? "NONE"}');

      if (cred.user != null) {
        return AuthResult.success(user: AppUser.fromFirebase(cred.user!));
      }
      return AuthResult.failure('Google sign-in did not return a user.');
    } on fb.FirebaseAuthException catch (e) {
      // popup-closed-by-user is not a real error — just a cancellation
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') {
        return AuthResult.failure('Google sign-in was cancelled.');
      }
      return AuthResult.failure(_formatFirebaseAuthError(e));
    } catch (e) {
      return AuthResult.failure('Google Sign-In failed: ${e.toString()}');
    }
  }

  Future<AuthResult> _signInWithGoogleNative(fb.FirebaseAuth auth) async {
    debugPrint('[DIAGNOSTIC] signInWithGoogle (Firebase native, Android) launching...');

    try {
      final gsi.GoogleSignIn googleSignIn = gsi.GoogleSignIn();
      final gsi.GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        return AuthResult.failure('Google sign-in was cancelled.');
      }

      final gsi.GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      if (googleAuth.idToken == null) {
        return AuthResult.failure(
          'Google ID token is missing. The local google-services.json is '
          'outdated - re-download it from the Firebase console '
          '(Project settings → Your apps → Android app) and rebuild.',
        );
      }

      final fb.AuthCredential credential = fb.GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
        accessToken: googleAuth.accessToken,
      );

      final cred = await auth.signInWithCredential(credential);

      debugPrint('[DIAGNOSTIC] Firebase native Google sign-in user: ${cred.user?.uid ?? "NONE"}');

      if (cred.user != null) {
        return AuthResult.success(user: AppUser.fromFirebase(cred.user!));
      }
      return AuthResult.failure('Google sign-in did not return a user.');
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_formatFirebaseAuthError(e));
    } catch (e) {
      return AuthResult.failure('Google Sign-In failed: ${e.toString()}');
    }
  }

  // -------------------------------------------------------------------------
  // PHONE OTP
  // -------------------------------------------------------------------------

  String? _pendingVerificationId;

  Future<AuthResult> sendOtp({
    required String countryCode,
    required String phoneNumber,
  }) async {
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (cleanNumber.length < 7) {
      return AuthResult.failure('Please enter a valid phone number.');
    }

    final formattedCountry = countryCode.startsWith('+') ? countryCode : '+$countryCode';
    final fullE164Number = '$formattedCountry$cleanNumber';

    final auth = _firebaseAuth;
    if (auth == null) {
      return AuthResult.failure('Firebase client is not initialized.');
    }

    final completer = Completer<AuthResult>();

    auth.verifyPhoneNumber(
      phoneNumber: fullE164Number,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (phoneAuthCredential) async {
        if (completer.isCompleted) return;
        try {
          final cred = await auth.signInWithCredential(phoneAuthCredential);
          if (cred.user != null) {
            final profile = await createOrGetProfile(AppUser.fromFirebase(cred.user!));
            completer.complete(AuthResult.success(
              user: AppUser.fromFirebase(cred.user!),
              profile: profile,
            ));
          } else {
            completer.complete(AuthResult.failure('Phone verification failed. Please try again.'));
          }
        } catch (e) {
          completer.complete(AuthResult.failure('Phone verification failed: ${e.toString()}'));
        }
      },
      verificationFailed: (error) {
        if (completer.isCompleted) return;
        completer.complete(AuthResult.failure(_formatFirebaseAuthError(error)));
      },
      codeSent: (verificationId, resendToken) {
        if (completer.isCompleted) return;
        _pendingVerificationId = verificationId;
        completer.complete(AuthResult.success());
      },
      codeAutoRetrievalTimeout: (verificationId) {},
    );

    return completer.future;
  }

  Future<AuthResult> verifyOtp({
    required String phoneNumber,
    required String otpCode,
  }) async {
    if (otpCode.length != 6) {
      return AuthResult.failure('Please enter all 6 digits of the OTP code.');
    }

    final auth = _firebaseAuth;
    final verificationId = _pendingVerificationId;
    if (auth == null) {
      return AuthResult.failure('Firebase client is not initialized.');
    }
    if (verificationId == null) {
      return AuthResult.failure('No OTP was requested. Please request a new code.');
    }

    try {
      final credential = fb.PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otpCode.trim(),
      );

      final response = await auth.signInWithCredential(credential);

      if (response.user != null) {
        _pendingVerificationId = null;
        final profile = await createOrGetProfile(AppUser.fromFirebase(response.user!));
        return AuthResult.success(
          user: AppUser.fromFirebase(response.user!),
          profile: profile,
        );
      } else {
        return AuthResult.failure('OTP verification failed. Please try again.');
      }
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_formatFirebaseAuthError(e));
    } catch (e) {
      return AuthResult.failure('Verification failed: ${e.toString()}');
    }
  }

  // -------------------------------------------------------------------------
  // EMAIL & PASSWORD
  // -------------------------------------------------------------------------

  Future<String?> _validateEmailPassword(String email, String password) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      return 'Email address is required.';
    }

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(cleanEmail)) {
      return 'Please enter a valid email address.';
    }

    if (password.isEmpty) {
      return 'Password cannot be empty.';
    }
    return null;
  }

  Future<AuthResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final validationError = await _validateEmailPassword(email, password);
    if (validationError != null) {
      return AuthResult.failure(validationError);
    }
    final cleanEmail = email.trim();

    final auth = _firebaseAuth;
    if (auth == null) {
      return AuthResult.failure('Firebase client is not initialized.');
    }

    try {
      final response = await auth.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );

      if (response.user != null) {
        final profile = await createOrGetProfile(AppUser.fromFirebase(response.user!));
        return AuthResult.success(
          user: AppUser.fromFirebase(response.user!),
          profile: profile,
        );
      } else {
        return AuthResult.failure('Invalid email or password.');
      }
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_formatFirebaseAuthError(e));
    } catch (e) {
      return AuthResult.failure('Sign in failed: ${e.toString()}');
    }
  }

  Future<AuthResult> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final validationError = await _validateEmailPassword(email, password);
    if (validationError != null) {
      return AuthResult.failure(validationError);
    }
    final cleanEmail = email.trim();

    if (password.length < 6) {
      return AuthResult.failure('Password must be at least 6 characters long.');
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      return AuthResult.failure('Firebase client is not initialized.');
    }

    try {
      final response = await auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );

      if (response.user != null) {
        final profile = await createOrGetProfile(AppUser.fromFirebase(response.user!));
        return AuthResult.success(
          user: AppUser.fromFirebase(response.user!),
          profile: profile,
        );
      } else {
        return AuthResult.failure('Sign up failed. Please try again.');
      }
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_formatFirebaseAuthError(e));
    } catch (e) {
      return AuthResult.failure('Account creation failed: ${e.toString()}');
    }
  }

  // -------------------------------------------------------------------------
  // PASSWORD RESET
  // -------------------------------------------------------------------------

  Future<AuthResult> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.trim();
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(cleanEmail)) {
      return AuthResult.failure('Please enter a valid email address.');
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      return AuthResult.failure('Firebase client is not initialized.');
    }

    try {
      await auth.sendPasswordResetEmail(email: cleanEmail);
      return AuthResult.success();
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_formatFirebaseAuthError(e));
    } catch (e) {
      return AuthResult.failure('Password reset failed: ${e.toString()}');
    }
  }

  // -------------------------------------------------------------------------
  // PROFILE MANAGEMENT
  // -------------------------------------------------------------------------

  static const String _profileCachePrefix = 'synco_cached_profile_';

  /// Reads the last cached profile from Firestore's local cache or
  /// SharedPreferences (storing only non-sensitive display/routing fields)
  /// so startup never blocks on the network.
  Future<UserProfile?> getCachedProfile(String uid) async {
    final firestore = Backend.firestore;
    if (firestore != null) {
      try {
        final cachedDoc = await firestore
            .collection('users')
            .doc(uid)
            .get(const GetOptions(source: Source.cache));
        if (cachedDoc.exists && cachedDoc.data() != null) {
          return UserProfile.fromMap(
            Map<String, dynamic>.from(cachedDoc.data()!),
          );
        }
      } catch (_) {
        // Cache miss is expected on first launch; fall back to SharedPreferences.
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_profileCachePrefix$uid');
      if (raw == null || raw.isEmpty) return null;
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return UserProfile.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  /// Persists non-sensitive display/routing profile fields for instant launch.
  Future<void> cacheProfileLocally(UserProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final safeMap = <String, dynamic>{
        'id': profile.id,
        'name': profile.username,
        'email': profile.email,
        'avatar_url': profile.avatarUrl,
        'role': profile.role.name,
        'onboarding_completed': profile.onboardingCompleted,
      };
      await prefs.setString(
        '$_profileCachePrefix${profile.id}',
        jsonEncode(safeMap),
      );
    } catch (_) {}
  }

  Future<void> clearCachedProfile(String? uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (uid != null && uid.isNotEmpty) {
        await prefs.remove('$_profileCachePrefix$uid');
      }
    } catch (_) {}
  }

  Future<UserProfile> createOrGetProfile(AppUser user) async {
    final firestore = Backend.firestore;
    if (firestore == null) {
      throw StateError('Firebase Firestore is not initialized.');
    }

    final docRef = firestore.collection('users').doc(user.id);
    final doc = await docRef.get();

    if (doc.exists && doc.data() != null) {
      final profile = UserProfile.fromMap(
        Map<String, dynamic>.from(doc.data()!),
      );
      unawaited(cacheProfileLocally(profile));
      return profile;
    }

    final String fallbackName = user.displayName ??
        (user.email != null && user.email!.contains('@')
            ? user.email!.split('@').first
            : 'SYNCO User');

    final newProfileMap = <String, dynamic>{
      'id': user.id,
      'name': fallbackName,
      'email': user.email,
      'phone': user.phone,
      'avatar_url': user.photoUrl ?? '',
      'role': 'user',
      'onboarding_completed': false,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    };

    await docRef.set(newProfileMap);
    final profile = UserProfile.fromMap(newProfileMap);
    unawaited(cacheProfileLocally(profile));
    return profile;
  }

  Future<void> updateProfile(UserProfile profile) async {
    final firestore = Backend.firestore;
    if (firestore == null) {
      throw StateError('Firebase client is not initialized.');
    }
    try {
      await firestore
          .collection('users')
          .doc(profile.id)
          .set(profile.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Note: Profile upsert to Firestore users/${profile.id}: $e');
      rethrow;
    }
  }

  Future<void> patchProfileFields(
    String uid,
    Map<String, dynamic> changedFields,
  ) async {
    final firestore = Backend.firestore;
    if (firestore == null) {
      throw StateError('Firebase client is not initialized.');
    }
    if (changedFields.isEmpty) return;
    final payload = <String, dynamic>{
      ...changedFields,
      'updated_at': DateTime.now().toIso8601String(),
    };
    await firestore
        .collection('users')
        .doc(uid)
        .set(payload, SetOptions(merge: true));
  }

  String formatProfileError(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Permission denied while accessing your profile. Please sign out and sign in again.';
        case 'unavailable':
        case 'network-request-failed':
          return 'Unable to connect to the server. Please check your internet connection and retry.';
        default:
          return error.message ?? 'Failed to sync your profile (${error.code}).';
      }
    }
    return 'Unable to load your profile. Please try again.';
  }

  // -------------------------------------------------------------------------
  // SIGN OUT
  // -------------------------------------------------------------------------

  Future<void> signOut() async {
    debugPrint('[DIAGNOSTIC] signOut() WAS CALLED in AuthService!');
    final auth = _firebaseAuth;
    final uid = auth?.currentUser?.uid;
    unawaited(clearCachedProfile(uid));
    if (auth != null) {
      try {
        await auth.signOut();
      } catch (e) {
        debugPrint('Firebase sign out exception: $e');
      }
    }
  }

  // -------------------------------------------------------------------------
  // DELETE ACCOUNT
  // -------------------------------------------------------------------------

  static const List<String> _userSubcollections = [
    'daily_logs',
    'lab_reports',
    'kyra_chats',
    'blocked_users',
    'exercise_sessions',
    'exercise_achievements',
    'stress_journals',
    'stress_checkins',
    'health_summaries',
    'notifications',
    'screening_results',
  ];

  Future<void> _deleteQueryDocs(
    FirebaseFirestore firestore,
    Query<Map<String, dynamic>> query,
  ) async {
    final snap = await query.get();
    if (snap.docs.isEmpty) return;
    const chunkSize = 400;
    for (var i = 0; i < snap.docs.length; i += chunkSize) {
      final batch = firestore.batch();
      final end = (i + chunkSize < snap.docs.length)
          ? i + chunkSize
          : snap.docs.length;
      for (var j = i; j < end; j++) {
        batch.delete(snap.docs[j].reference);
      }
      await batch.commit();
    }
  }

  Future<void> _deleteUserData(
    FirebaseFirestore firestore,
    String uid,
  ) async {
    final userDoc = firestore.collection('users').doc(uid);
    for (final subcollection in _userSubcollections) {
      await _deleteQueryDocs(firestore, userDoc.collection(subcollection));
    }
    await _deleteQueryDocs(
      firestore,
      firestore.collection('whisper_posts').where('authorId', isEqualTo: uid),
    );
    await userDoc.delete();
    await firestore.collection('doctors').doc(uid).delete();
  }

  Future<void> deleteAccount() async {
    final auth = _firebaseAuth;
    final firestore = Backend.firestore;
    final user = auth?.currentUser;

    if (user == null) {
      throw Exception('No active account session found. Please sign in again.');
    }

    try {
      if (firestore != null) {
        await _deleteUserData(firestore, user.uid);
      }
      await user.delete();
      await clearCachedProfile(user.uid);
      try {
        if (kIsWeb || defaultTargetPlatform == TargetPlatform.android) {
          await gsi.GoogleSignIn().signOut();
        }
      } catch (_) {}
    } on fb.FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw Exception('Please log out and log back in to delete your account.');
      }
      throw Exception(_formatFirebaseAuthError(e));
    } catch (e) {
      throw Exception('Failed to delete account: $e');
    }
  }

  // -------------------------------------------------------------------------
  // ERROR MAPPING
  // -------------------------------------------------------------------------

  String _formatFirebaseAuthError(fb.FirebaseAuthException exception) {
    final code = exception.code;
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'invalid-login-credentials':
      case 'user-not-found':
        return 'Incorrect email or password. Please try again.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'email-already-in-use':
      case 'account-exists-with-different-credential':
        return 'An account with this email already exists. Please log in.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      case 'invalid-verification-code':
      case 'invalid-verification-id':
      case 'session-expired':
        return 'Invalid or expired OTP code. Please request a new code.';
      case 'invalid-phone-number':
        return 'Invalid phone number format. Please check international format.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your connection.';
      case 'operation-not-allowed':
      case 'admin-restricted-operation':
        return 'This sign-in method is currently unavailable.';
      case 'provider-already-linked':
        return 'This account is already linked to this sign-in method.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      default:
        return exception.message ?? 'Authentication failed. Please try again.';
    }
  }
}