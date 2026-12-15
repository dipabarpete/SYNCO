import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/backend.dart';
import 'core/services/notification_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  final startupStopwatch = Stopwatch()..start();

  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  // Run independent pre-runApp initializations in parallel.
  // Firebase must be initialized so FirebaseAuth.currentUser is available
  // synchronously on the first frame; non-critical work is deferred below.
  await Future.wait([
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
    Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).then((_) {
      debugPrint(
        '[PERF] Firebase initialized in ${startupStopwatch.elapsedMilliseconds} ms',
      );
    }).catchError((Object e) {
      debugPrint('[DIAGNOSTIC] Firebase initialization FAILED: $e');
    }),
  ]);

  debugPrint('[DIAGNOSTIC] Backend state: ${Backend.backends}');

  runApp(
    const ProviderScope(
      child: HerSyncApp(),
    ),
  );

  // Defer non-critical startup work until after the first frame is painted.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    debugPrint(
      '[PERF] First frame rendered in ${startupStopwatch.elapsedMilliseconds} ms',
    );
    try {
      await NotificationService().init();
      await NotificationService().requestPermissions();
      debugPrint(
        '[PERF] Deferred NotificationService ready at ${startupStopwatch.elapsedMilliseconds} ms',
      );
    } catch (e) {
      debugPrint('[DIAGNOSTIC] Deferred notification init error: $e');
    }
  });
}
