import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hersync/features/home/edit_profile_screen.dart';
import 'package:hersync/features/home/user_profile_screen.dart';
import 'package:hersync/features/home/widgets/profile_shared_widgets.dart';
import 'package:hersync/models/user_profile.dart';

void main() {
  group('ProfileCompletenessResult', () {
    test('computes percentage and hides hint at 100%', () {
      final partial = ProfileCompletenessResult.compute(
        name: 'Ananya',
        phone: null,
        age: 25,
        pcosStatus: 'diagnosed',
        cycleLength: null,
        isCycleRegular: true,
        lastPeriodStart: null,
        lastPeriodDuration: null,
      );
      expect(partial.percent, 50);
      expect(partial.isComplete, isFalse);
      expect(partial.hintText, contains('phone'));

      final full = ProfileCompletenessResult.compute(
        name: 'Ananya',
        phone: '9876543210',
        age: 25,
        pcosStatus: 'diagnosed',
        cycleLength: 28,
        isCycleRegular: true,
        lastPeriodStart: DateTime(2026, 12, 1),
        lastPeriodDuration: 5,
      );
      expect(full.percent, 100);
      expect(full.isComplete, isTrue);
    });
  });

  group('UserProfileScreen redesign', () {
    testWidgets('shows missing fields cleanly at 360px width without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                textScaler: TextScaler.linear(1.25),
                disableAnimations: true,
              ),
              child: UserProfileScreen(
                skipInitialFetch: true,
                initialFirestoreData: {
                  'name': 'Mansi',
                  'email': 'mansi@example.com',
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Mansi'), findsNWidgets(2)); // Hero + Account row
      expect(find.text('mansi@example.com'), findsOneWidget); // Hero only
      expect(find.text('--'), findsNWidgets(3)); // Age, Cycle length, Last period
      expect(find.textContaining('complete'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
      expect(find.text('Delete my account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides completeness bar at 100% and humanizes values',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: UserProfileScreen(
                skipInitialFetch: true,
                initialFirestoreData: {
                  'name': 'Mansi',
                  'email': 'mansi@example.com',
                  'phone': '9876543210',
                  'age': 24,
                  'diagnosis_status': 'prefer_not_to_say',
                  'usual_cycle_length': 28,
                  'is_cycle_regular': true,
                  'last_period_start': '2026-12-01T00:00:00.000',
                  'last_period_duration_days': 5,
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Profile 100% complete'), findsNothing);
      expect(find.text('Prefer not to say'), findsOneWidget);
      expect(find.text('Regular'), findsOneWidget);
      expect(find.text('1 Dec 2026'), findsOneWidget);
      expect(find.text('prefer_not_to_say'), findsNothing);
    });

    testWidgets('shows friendly error state with Retry', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: UserProfileScreen(
              skipInitialFetch: true,
              initialErrorMessage: 'Unable to load profile.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load profile'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('EditProfileScreen', () {
    EditableProfileData baseData() => EditableProfileData(
          uid: 'u-1',
          name: 'Mansi',
          email: 'mansi@example.com',
          phone: '9876543210',
          age: 24,
          avatarUrl: kDefaultAvatarAsset,
          pcosStatus: PcosDiagnosisStatus.notDiagnosed,
          usualCycleLength: 28,
          isCycleRegular: true,
          lastPeriodStart: DateTime(2026, 12, 1),
          lastPeriodDuration: 5,
        );

    testWidgets('validates fields, writes only changed fields, and normalizes phone',
        (tester) async {
      Map<String, dynamic>? savedPatch;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: EditProfileScreen(
              initialData: baseData(),
              onSaveOverride: (fields, _) async {
                savedPatch = fields;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially disabled because nothing changed
      final saveBtnFinder = find.widgetWithText(ElevatedButton, 'Save changes');
      expect(tester.widget<ElevatedButton>(saveBtnFinder).enabled, isFalse);

      // Invalid phone
      await tester.enterText(
        find.widgetWithText(TextField, '9876543210'),
        '123',
      );
      await tester.pump();
      expect(find.text('Enter a valid 10-digit phone number.'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(saveBtnFinder).enabled, isFalse);

      // Valid +91 phone with spaces -> normalized to 10 digits
      await tester.enterText(
        find.widgetWithText(TextField, '123'),
        '+91 98111 22233',
      );
      await tester.pump();
      expect(tester.widget<ElevatedButton>(saveBtnFinder).enabled, isTrue);

      await tester.tap(saveBtnFinder);
      await tester.pumpAndSettle();

      expect(savedPatch, isNotNull);
      expect(savedPatch!.keys.toList(), ['phone']);
      expect(savedPatch!['phone'], '9811122233');
    });

    testWidgets('shows error and keeps input on permission-denied failure',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: EditProfileScreen(
              initialData: baseData(),
              onSaveOverride: (_, _) async {
                throw Exception(
                  'Permission denied while accessing your profile.',
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Mansi'),
        'Mansi Sharma',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save changes'));
      await tester.pumpAndSettle();

      expect(
        find.text('Permission denied while accessing your profile.'),
        findsOneWidget,
      );
      // Still on EditProfileScreen with user's input preserved
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('Mansi Sharma'), findsOneWidget);
    });

    testWidgets('back button asks to discard unsaved changes', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: EditProfileScreen(initialData: baseData()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Mansi'),
        'Mansi Updated',
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      expect(find.text('Keep editing'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);
    });
  });
}
