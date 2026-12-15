import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/backend.dart';
import '../core/gemini_service.dart';
import '../core/services/notification_service.dart';
import '../features/pink_corner/services/pink_corner_service.dart';
import '../features/doctor/models/doctor.dart';
import '../features/doctor/models/appointment.dart';
import '../features/doctor/models/doctor_review.dart';
import '../features/doctor/services/doctor_service.dart';
import '../features/kyra/data/fixed_wellness_plans.dart';
import '../features/kyra/models/food_analysis_result.dart';
import '../features/kyra/models/lab_report_models.dart';
import '../features/kyra/services/kyra_api_service.dart';
import '../features/kyra/services/lab_report_repository.dart';
import '../features/health/providers/health_data_provider.dart';
import '../features/pink_corner/data/report_learn_plan_content.dart';
import '../features/wellness/women_exercise_model.dart';
import '../features/onboarding/providers/onboarding_provider.dart';
import '../models/user_profile.dart';
import '../models/health_metrics.dart';
import '../models/cycle_data.dart';
import '../models/community_post.dart';
import '../models/kyra_message.dart';
import '../models/reminder_item.dart';
import '../models/period_record.dart';
import '../models/period_day_log.dart';
import '../features/cycle/services/period_repository.dart';
import '../features/cycle/services/cycle_calculation_service.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/whisper_room/services/whisper_service.dart';

// User Profile Provider
final userProfileProvider = StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
  return UserProfileNotifier();
});

class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier()
      : super(UserProfile(
          id: 'usr_101',
          username: 'Sonali',
          avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
          isPartnerLinked: false,
          partnerCode: 'HS-8942',
        ));

  void updateUsername(String newName) {
    state = state.copyWith(username: newName);
  }

  void linkPartner(String code, String partnerName) {
    state = state.copyWith(
      isPartnerLinked: true,
      partnerCode: code,
      partnerName: partnerName,
    );
  }

  void unlinkPartner() {
    state = state.copyWith(
      isPartnerLinked: false,
      partnerName: null,
    );
  }
}

// Health Metrics Provider
final healthMetricsProvider = StateNotifierProvider<HealthMetricsNotifier, HealthMetrics>((ref) {
  return HealthMetricsNotifier();
});

class HealthMetricsNotifier extends StateNotifier<HealthMetrics> {
  HealthMetricsNotifier() : super(const HealthMetrics());

  void updateWaterIntake(double deltaLiters) {
    final newWater = (state.waterIntakeLiters + deltaLiters).clamp(0.0, 5.0);
    state = state.copyWith(waterIntakeLiters: double.parse(newWater.toStringAsFixed(1)));
  }

  void updateWeight(double newWeight) {
    state = state.copyWith(weightKg: newWeight);
  }

  void updateSleep(double newSleep) {
    state = state.copyWith(sleepHours: newSleep);
  }

  void updateStress(int stressPercent) {
    state = state.copyWith(stressScorePercent: stressPercent);
  }

  void updateSteps(int steps) {
    state = state.copyWith(stepsCount: steps);
  }

  void toggleSupplements(bool taken) {
    state = state.copyWith(supplementsTaken: taken);
  }

  void updateAcne(String status) {
    state = state.copyWith(acneStatus: status);
  }
}

// Period Cycle Provider
//
// Computed from the user's persisted period records via the centralized
// [CycleCalculationService]. Estimates are recalculated automatically after
// every add/edit/delete because this provider watches [periodLogsProvider].
final cycleInsightsProvider = Provider<CycleInsights>((ref) {
  final records = ref.watch(periodLogsProvider).records;
  return CycleCalculationService().computeInsights(records);
});

final cycleDataProvider = Provider<CycleData>((ref) {
  final insights = ref.watch(cycleInsightsProvider);

  final now = DateTime.now();
  final lastStart =
      insights.lastPeriodStartDate ?? now.subtract(const Duration(days: 11));
  final ovulation =
      insights.estimatedOvulation ?? lastStart.add(const Duration(days: 14));
  final fertileWindow = <DateTime>[];
  if (insights.fertileWindowStart != null) {
    var day = insights.fertileWindowStart!;
    final end = insights.fertileWindowEnd ?? day;
    while (!day.isAfter(end)) {
      fertileWindow.add(day);
      day = day.add(const Duration(days: 1));
    }
  }

  return CycleData(
    lastPeriodStartDate: lastStart,
    cycleLengthDays: insights.averageCycleLength,
    periodDurationDays: insights.averagePeriodDuration,
    currentDayOfCycle: insights.currentDayOfCycle,
    currentPhase: insights.currentPhase,
    daysUntilNextPeriod: (insights.daysUntilNextPeriod ?? 0).clamp(0, 999),
    ovulationDate: ovulation,
    fertilityWindow: fertileWindow,
    symptomLogs: insights.dailySymptomLogs,
  );
});

// Period Logs Provider
final periodRepositoryProvider = Provider<PeriodRepository>((ref) {
  return PeriodRepository();
});

class PeriodLogsState {
  final bool isLoading;
  final List<PeriodRecord> records;
  final String? errorMessage;

  const PeriodLogsState({
    this.isLoading = false,
    this.records = const [],
    this.errorMessage,
  });
}

final periodLogsProvider =
    StateNotifierProvider<PeriodLogsNotifier, PeriodLogsState>((ref) {
  return PeriodLogsNotifier(ref);
});

class PeriodLogsNotifier extends StateNotifier<PeriodLogsState> {
  final Ref ref;
  StreamSubscription<List<PeriodRecord>>? _subscription;

  PeriodLogsNotifier(this.ref) : super(const PeriodLogsState()) {
    subscribe();
  }

  void subscribe() {
    _subscription?.cancel();
    _subscription = _repository.streamPeriods().listen((records) {
      if (!mounted) return;
      state = PeriodLogsState(records: records);
    }, onError: (e) {
      debugPrint('[period_logs] stream error: $e');
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  PeriodRepository get _repository => ref.read(periodRepositoryProvider);

  String _formatError(Object e) {
    if (e is FirebaseException) {
      final fe = e;
      return 'Database Error [${fe.code}]: ${fe.message}';
    }
    if (e is StateError) {
      return e.message;
    }
    return 'Error: ${e.toString()}';
  }

  /// Loads the signed-in user's periods from Supabase.
  /// On failure the error is exposed through [PeriodLogsState.errorMessage].
  Future<void> loadPeriods() async {
    state = const PeriodLogsState(isLoading: true);
    try {
      final records = await _repository.getPeriods();
      if (mounted) {
        state = PeriodLogsState(records: records);
      }
    } catch (e) {
      debugPrint('Error in PeriodLogsNotifier.loadPeriods: $e');
      if (mounted) {
        state = PeriodLogsState(
          errorMessage: _formatError(e),
        );
      }
    }
  }

  /// Saves a new period to Firebase.
  /// Returns null on success, or a user-facing error message on failure.
  Future<String?> addPeriod({
    required DateTime startDate,
    DateTime? endDate,
    String? flowLevel,
    int? painLevel,
    List<String>? moods,
    List<String>? symptoms,
    String? discharge,
    List<String>? digestion,
    List<String>? otherFactors,
    Map<String, PeriodDayLog>? dailyLogs,
    String? notes,
  }) async {
    try {
      final record = await _repository.createPeriod(
        startDate: startDate,
        endDate: endDate,
        flowLevel: flowLevel,
        painLevel: painLevel,
        moods: moods,
        symptoms: symptoms,
        discharge: discharge,
        digestion: digestion,
        otherFactors: otherFactors,
        dailyLogs: dailyLogs,
        notes: notes,
      );
      if (mounted) {
        state = PeriodLogsState(records: _sorted([record, ...state.records]));
      }
      return null;
    } catch (e) {
      debugPrint('Error in PeriodLogsNotifier.addPeriod: $e');
      return _formatError(e);
    }
  }

  /// Updates an existing period in Firebase.
  /// Returns null on success, or a user-facing error message on failure.
  Future<String?> updatePeriod(
    String id, {
    required DateTime startDate,
    DateTime? endDate,
    String? flowLevel,
    int? painLevel,
    List<String>? moods,
    List<String>? symptoms,
    String? discharge,
    List<String>? digestion,
    List<String>? otherFactors,
    Map<String, PeriodDayLog>? dailyLogs,
    String? notes,
  }) async {
    try {
      final updated = await _repository.updatePeriod(
        id,
        startDate: startDate,
        endDate: endDate,
        flowLevel: flowLevel,
        painLevel: painLevel,
        moods: moods,
        symptoms: symptoms,
        discharge: discharge,
        digestion: digestion,
        otherFactors: otherFactors,
        dailyLogs: dailyLogs,
        notes: notes,
      );
      if (mounted) {
        state = PeriodLogsState(
          records: _sorted([
            for (final r in state.records)
              if (r.id == id) updated else r
          ]),
        );
      }
      return null;
    } catch (e) {
      debugPrint('Error in PeriodLogsNotifier.updatePeriod: $e');
      return _formatError(e);
    }
  }

  /// Deletes a period from Supabase.
  /// Returns null on success, or a user-facing error message on failure.
  Future<String?> deletePeriod(String id) async {
    try {
      await _repository.deletePeriod(id);
      if (mounted) {
        state = PeriodLogsState(
          records: state.records.where((r) => r.id != id).toList(),
        );
      }
      return null;
    } catch (e) {
      debugPrint('Error in PeriodLogsNotifier.deletePeriod: $e');
      return _formatError(e);
    }
  }

  List<PeriodRecord> _sorted(List<PeriodRecord> records) {
    final sorted = [...records];
    sorted.sort((a, b) => b.startDate.compareTo(a.startDate));
    return sorted;
  }
}

// Reminders Provider
final remindersProvider = StateNotifierProvider<RemindersNotifier, List<ReminderItem>>((ref) {
  return RemindersNotifier();
});

/// Manages the user's reminders.
///
/// Reminders are persisted per-user in Firestore under
/// `users/{userId}/reminders/{id}` and mirrored to real device
/// notifications through [NotificationService].
class RemindersNotifier extends StateNotifier<List<ReminderItem>> {
  RemindersNotifier()
      : _userId = Backend.auth?.currentUser?.uid,
        super(const []) {
    // Deferred so `state` is never modified while the provider is first
    // created during the widget build phase.
    Future.microtask(_initialize);

    // Reload when the signed-in user changes so one user's reminders are
    // never shown to (or scheduled for) another user.
    _authSubscription = Backend.auth?.authStateChanges().listen((fbUser) {
      final newUserId = fbUser?.uid;
      if (newUserId == _userId) return;
      _clearAllScheduled();
      _notificationIds.clear();
      _userId = newUserId;
      if (_userId == null) {
        state = [];
      } else {
        _loadFromBackend();
      }
    });
  }

  String? _userId;
  StreamSubscription<fb.User?>? _authSubscription;

  Future<void> _initialize() async {
    if (_userId == null) {
      state = [];
    } else {
      await _loadFromBackend();
    }
  }

  /// Tracks the notification IDs scheduled for each reminder id so that
  /// edits/toggles/deletes can cancel exactly the right notifications.
  final Map<String, List<int>> _notificationIds = {};

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // DATA LOADING & PERSISTENCE
  // -------------------------------------------------------------------------

  Future<void> _loadFromBackend() async {
    final uid = _userId;
    final firestore = Backend.firestore;
    if (uid == null || firestore == null) {
      state = [];
      return;
    }

    try {
      final snapshot = await firestore
          .collection('users')
          .doc(uid)
          .collection('reminders')
          .get();

      final items = <ReminderItem>[];
      for (final doc in snapshot.docs) {
        items.add(_fromFirestoreMap(doc.data()));
      }

      if (!mounted) return;
      state = items;

      // Reschedule enabled reminders. Scheduling with the same notification
      // IDs replaces existing entries, so this never creates duplicates.
      for (final r in items) {
        if (r.isEnabled) {
          await _scheduleReminder(r);
        }
      }
    } catch (e) {
      debugPrint('[Reminders] Failed to load reminders: $e');
    }
  }

  Future<void> _persistReminder(ReminderItem reminder) async {
    final uid = _userId;
    final firestore = Backend.firestore;
    if (uid == null || firestore == null) return;
    try {
      await firestore
          .collection('users')
          .doc(uid)
          .collection('reminders')
          .doc(reminder.id)
          .set(_toFirestoreMap(reminder));
    } catch (e) {
      debugPrint('[Reminders] Failed to persist reminder ${reminder.id}: $e');
    }
  }

  Future<void> _deleteFromBackend(String id) async {
    final uid = _userId;
    final firestore = Backend.firestore;
    if (uid == null || firestore == null) return;
    try {
      await firestore
          .collection('users')
          .doc(uid)
          .collection('reminders')
          .doc(id)
          .delete();
    } catch (e) {
      debugPrint('[Reminders] Failed to delete reminder $id: $e');
    }
  }

  Map<String, dynamic> _toFirestoreMap(ReminderItem r) => {
        'id': r.id,
        'user_id': _userId ?? '',
        'title': r.title,
        'category': r.category,
        'subtitle': r.subtitle,
        'notes': r.notes,
        'color_key': r.colorKey,
        'repeat_schedule': r.repeatSchedule,
        'custom_days': r.customDays,
        'selected_dates':
            r.selectedDates.map((d) => d.toIso8601String()).toList(),
        'reminder_times': r.reminderTimes
            .map((t) => {'hour': t.hour, 'minute': t.minute})
            .toList(),
        'is_enabled': r.isEnabled,
        'notification_ids': _notificationIds[r.id] ?? const <int>[],
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };

  ReminderItem _fromFirestoreMap(Map<String, dynamic> data) {
    var dates = const <DateTime>[];
    var days = const <String>[];
    var times = const <TimeOfDay>[];
    var ids = const <int>[];

    try {
      dates = (data['selected_dates'] as List)
          .map((e) => DateTime.parse(e.toString()))
          .toList();
    } catch (_) {}
    try {
      days = (data['custom_days'] as List).map((e) => e.toString()).toList();
    } catch (_) {}
    try {
      times = (data['reminder_times'] as List)
          .map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return TimeOfDay(
              hour: (m['hour'] as num).toInt(),
              minute: (m['minute'] as num).toInt(),
            );
          })
          .toList();
    } catch (_) {}
    try {
      ids = (data['notification_ids'] as List)
          .map((e) => (e as num).toInt())
          .toList();
    } catch (_) {}

    final id = data['id']?.toString() ?? '';
    if (id.isNotEmpty) {
      _notificationIds[id] = ids;
    }

    return ReminderItem(
      id: id,
      title: data['title']?.toString() ?? 'Reminder',
      category: data['category']?.toString() ?? 'Custom',
      subtitle: data['subtitle']?.toString() ?? '',
      selectedDates: dates,
      repeatSchedule: data['repeat_schedule']?.toString() ?? 'Daily',
      customDays: days,
      reminderTimes: times,
      colorKey: data['color_key']?.toString() ?? 'Pink',
      notes: data['notes']?.toString() ?? '',
      isEnabled: data['is_enabled'] == true,
    );
  }

  // -------------------------------------------------------------------------
  // NOTIFICATION SCHEDULING
  // -------------------------------------------------------------------------

  /// Schedules all notifications for [reminder], cancelling any previously
  /// scheduled notifications for it first. Returns false when the user has
  /// denied notification permission (the reminder is still saved, but no
  /// device notification can fire).
  ///
  /// [promptForExactAlarm] should be true only when the user is actively
  /// saving/toggling a reminder so the Android exact-alarm settings screen is
  /// not shown on every app launch.
  Future<bool> _scheduleReminder(
    ReminderItem reminder, {
    bool promptForExactAlarm = false,
  }) async {
    if (reminder.reminderTimes.isEmpty) return true;

    final service = NotificationService();
    if (!await service.canScheduleNotifications()) return false;
    if (promptForExactAlarm) {
      await service.requestExactAlarmsPermissionIfNeeded();
    }

    await _cancelReminder(reminder.id);

    final times = reminder.reminderTimes;
    final repeat = reminder.repeatSchedule;
    const dayNumbers = {
      'Mon': 1, 'Tue': 2, 'Wed': 3, 'Thu': 4,
      'Fri': 5, 'Sat': 6, 'Sun': 7,
    };
    final ids = <int>[];

    for (var timeIndex = 0; timeIndex < times.length; timeIndex++) {
      final time = times[timeIndex];

      Future<int> scheduleOne({
        required int weekday,
        required int dayOfMonth,
        required DateTimeComponents? match,
      }) async {
        final id = _notificationId(reminder.id, timeIndex, weekday, dayOfMonth);
        final when = service.nextDateTime(
          hour: time.hour,
          minute: time.minute,
          weekday: weekday,
          dayOfMonth: dayOfMonth,
        );
        await service.schedule(
          id: id,
          title: 'SYNCO Reminder 💜',
          body: _notificationBody(reminder),
          scheduledDate: when,
          matchDateTimeComponents: match,
        );
        return id;
      }

      switch (repeat) {
        case 'Never':
          ids.add(await scheduleOne(
            weekday: 0, dayOfMonth: 0, match: null,
          ));
          break;
        case 'Every Weekday':
          for (var weekday = 1; weekday <= 5; weekday++) {
            ids.add(await scheduleOne(
              weekday: weekday, dayOfMonth: 0,
              match: DateTimeComponents.dayOfWeekAndTime,
            ));
          }
          break;
        case 'Weekends':
          ids.add(await scheduleOne(
            weekday: 6, dayOfMonth: 0,
            match: DateTimeComponents.dayOfWeekAndTime,
          ));
          ids.add(await scheduleOne(
            weekday: 7, dayOfMonth: 0,
            match: DateTimeComponents.dayOfWeekAndTime,
          ));
          break;
        case 'Weekly':
          final weekday = reminder.selectedDates.isNotEmpty
              ? reminder.selectedDates.first.weekday
              : DateTime.now().weekday;
          ids.add(await scheduleOne(
            weekday: weekday, dayOfMonth: 0,
            match: DateTimeComponents.dayOfWeekAndTime,
          ));
          break;
        case 'Monthly':
          final dayOfMonth = reminder.selectedDates.isNotEmpty
              ? reminder.selectedDates.first.day
              : DateTime.now().day;
          ids.add(await scheduleOne(
            weekday: 0, dayOfMonth: dayOfMonth,
            match: DateTimeComponents.dayOfMonthAndTime,
          ));
          break;
        case 'Custom Days':
          if (reminder.customDays.isEmpty) {
            ids.add(await scheduleOne(
              weekday: 0, dayOfMonth: 0,
              match: DateTimeComponents.time,
            ));
            break;
          }
          for (final day in reminder.customDays) {
            final weekday = dayNumbers[day];
            if (weekday != null) {
              ids.add(await scheduleOne(
                weekday: weekday, dayOfMonth: 0,
                match: DateTimeComponents.dayOfWeekAndTime,
              ));
            }
          }
          break;
        case 'Daily':
        default:
          ids.add(await scheduleOne(
            weekday: 0, dayOfMonth: 0,
            match: DateTimeComponents.time,
          ));
          break;
      }
    }

    _notificationIds[reminder.id] = ids;
    return true;
  }

  /// Cancels every notification currently scheduled for [id].
  Future<void> _cancelReminder(String id) async {
    final ids = _notificationIds.remove(id);
    if (ids != null && ids.isNotEmpty) {
      await NotificationService().cancelAll(ids);
    }
  }

  void _clearAllScheduled() {
    for (final ids in _notificationIds.values) {
      unawaited(NotificationService().cancelAll(ids));
    }
  }

  /// Stable, positive, collision-resistant notification ID derived from the
  /// reminder id and schedule slot so each scheduled notification is unique
  /// and survives app restarts.
  int _notificationId(String reminderId, int timeIndex, int weekday, int dayOfMonth) {
    const seed = 0x811C9DC5; // FNV-1a 32-bit offset basis
    const prime = 0x01000193;
    final text = '$reminderId|$timeIndex|$weekday|$dayOfMonth';
    var hash = seed;
    for (final unit in text.codeUnits) {
      hash ^= unit;
      hash = (hash * prime) & 0x7FFFFFFF;
    }
    return hash;
  }

  /// Neutral, title-driven notification body.
  String _notificationBody(ReminderItem reminder) {
    return "It's time for your scheduled reminder: ${reminder.title}";
  }

  // -------------------------------------------------------------------------
  // USER ACTIONS
  // -------------------------------------------------------------------------

  /// Adds a reminder, persists it and schedules its notifications.
  /// Returns false when notifications are disabled on the device.
  Future<bool> addReminder(ReminderItem reminder) async {
    state = [...state, reminder];
    var notificationOk = true;
    if (reminder.isEnabled && reminder.reminderTimes.isNotEmpty) {
      notificationOk =
          await _scheduleReminder(reminder, promptForExactAlarm: true);
    }
    await _persistReminder(reminder);
    return notificationOk;
  }

  /// Toggles a reminder ON/OFF. ON reschedules notifications, OFF cancels
  /// them. Returns false when turning ON failed because notifications are
  /// disabled on the device.
  Future<bool> toggleReminder(String id) async {
    var notificationOk = true;
    var toggled = const <ReminderItem>[];
    final newState = <ReminderItem>[];

    for (final reminder in state) {
      if (reminder.id == id) {
        final updated = reminder.copyWith(isEnabled: !reminder.isEnabled);
        if (updated.isEnabled) {
          if (updated.reminderTimes.isNotEmpty) {
            notificationOk =
                await _scheduleReminder(updated, promptForExactAlarm: true);
          }
        } else {
          await _cancelReminder(id);
        }
        toggled = [updated];
        newState.add(updated);
      } else {
        newState.add(reminder);
      }
    }

    state = newState;
    if (toggled.isNotEmpty) {
      await _persistReminder(toggled.first);
    }
    return notificationOk;
  }

  /// Updates a reminder: cancels the old notifications, saves the changes
  /// and schedules the new notifications. Returns false when the updated
  /// reminder is enabled but notifications are disabled on the device.
  Future<bool> updateReminder(ReminderItem updated) async {
    var notificationOk = true;
    final newState = <ReminderItem>[];
    for (final reminder in state) {
      if (reminder.id == updated.id) {
        if (updated.isEnabled && updated.reminderTimes.isNotEmpty) {
          notificationOk =
              await _scheduleReminder(updated, promptForExactAlarm: true);
        } else {
          await _cancelReminder(updated.id);
        }
        newState.add(updated);
      } else {
        newState.add(reminder);
      }
    }
    state = newState;
    await _persistReminder(updated);
    return notificationOk;
  }

  /// Deletes a reminder and cancels its scheduled notifications.
  Future<void> deleteReminder(String id) async {
    await _cancelReminder(id);
    state = state.where((r) => r.id != id).toList();
    await _deleteFromBackend(id);
  }
}


// Whisper Service Provider
final whisperServiceProvider = Provider<WhisperService>((ref) {
  return WhisperService();
});

/// The profile of the currently authenticated user.
///
/// Falls back to [userProfileProvider] during the brief window before the
/// database profile finishes loading, so the Whisper Room never authors posts
/// or comments as another user's identity.
final effectiveUserProfileProvider = Provider<UserProfile>((ref) {
  return ref.watch(authNotifierProvider).userProfile ??
      ref.watch(userProfileProvider);
});

// Whisper Room Posts Provider
final whisperRoomProvider = StateNotifierProvider<WhisperRoomNotifier, List<CommunityPost>>((ref) {
  return WhisperRoomNotifier(ref.read(whisperServiceProvider), ref);
});

class WhisperRoomNotifier extends StateNotifier<List<CommunityPost>> {
  final WhisperService _service;
  final Ref ref;
  DocumentSnapshot? _lastDoc;
  List<String> _blockedUsers = [];
  bool _hasMore = true;
  bool _isLoading = false;

  WhisperRoomNotifier(this._service, this.ref) : super([]) {
    _init();

    // Rebuild the feed from the database whenever the authenticated user
    // changes (login, logout, account switch) so one user's data is never
    // shown to another user from a stale in-memory state.
    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      final prevUid = previous?.user?.id;
      final nextUid = next.user?.id;
      if (prevUid == nextUid) return;

      if (nextUid == null || nextUid.isEmpty) {
        // Signed out: clear all in-memory Whisper Room data.
        state = [];
        _blockedUsers = [];
        _lastDoc = null;
        _hasMore = true;
        return;
      }

      // New user signed in (including re-login of the same account):
      // refetch their data from the database.
      _blockedUsers = [];
      _lastDoc = null;
      _hasMore = true;
      loadMorePosts(refresh: true);
    });
  }

  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;

  Future<void> _init() async {
    _blockedUsers = await _service.getBlockedUsers();
    await loadMorePosts(refresh: true);
  }

  Future<void> loadMorePosts({bool refresh = false}) async {
    if (_isLoading) return;
    if (refresh) {
      _lastDoc = null;
      _hasMore = true;
    }
    if (!_hasMore) return;

    _isLoading = true;
    final (newPosts, lastDoc) = await _service.getPosts(
      limit: 10,
      startAfter: _lastDoc,
      blockedUserNames: _blockedUsers,
    );

    _lastDoc = lastDoc;
    if (newPosts.length < 10 || lastDoc == null) {
      _hasMore = false;
    }

    if (refresh) {
      state = newPosts;
    } else {
      // Avoid duplicates when paginating after a refresh raced with a load.
      final existingIds = state.map((p) => p.id).toSet();
      state = [
        ...state,
        ...newPosts.where((p) => !existingIds.contains(p.id)),
      ];
    }
    _isLoading = false;
  }

  Future<void> toggleLike(String postId) async {
    final post = state.firstWhere((p) => p.id == postId);
    final isLiked = post.isLiked;
    final currentLikes = post.likesCount;

    // Optimistic update
    state = [
      for (final p in state)
        if (p.id == postId)
          p.copyWith(
            isLiked: !isLiked,
            likesCount: isLiked ? currentLikes - 1 : currentLikes + 1,
          )
        else
          p
    ];

    try {
      await _service.toggleLike(postId, isLiked);
    } catch (e) {
      // Rollback on failure so the UI never shows a like that was not
      // persisted to the database.
      debugPrint('Failed to toggle like: $e');
      state = [
        for (final p in state)
          if (p.id == postId)
            p.copyWith(isLiked: isLiked, likesCount: currentLikes)
          else
            p
      ];
    }
  }

  /// Saves or unsaves a post for the current user.
  ///
  /// Returns `true` only when the change was successfully persisted to the
  /// database. On failure the optimistic state is rolled back.
  Future<bool> toggleSave(String postId) async {
    CommunityPost? post;
    for (final p in state) {
      if (p.id == postId) {
        post = p;
        break;
      }
    }
    // When the post is not in the in-memory feed (e.g. it was opened from the
    // Saved section which is fetched from the database directly), assume it is
    // currently saved — it was loaded through `savedBy` containing this user.
    final isSaved = post?.isSaved ?? true;

    if (post != null) {
      state = [
        for (final p in state)
          if (p.id == postId) p.copyWith(isSaved: !isSaved) else p
      ];
    }

    try {
      await _service.toggleSave(postId, isSaved);
      return true;
    } catch (e) {
      debugPrint('Failed to toggle save: $e');
      if (post != null) {
        state = [
          for (final p in state)
            if (p.id == postId) p.copyWith(isSaved: isSaved) else p
        ];
      }
      return false;
    }
  }

  Future<void> votePoll(String postId, String optionId) async {
final previous = state.firstWhere(
      (post) => post.id == postId,
      orElse: () => CommunityPost(
        id: postId,
        authorName: '',
        authorAvatar: '',
        category: '',
        title: '',
        content: '',
        createdAt: DateTime.now(),
      ),
    );
    if (previous.userVotedPollOptionId != null) return; // Prevent multiple votes
    final prevVotedId = previous.userVotedPollOptionId;
    final prevOptions = previous.pollOptions;

    state = [
      for (final p in state)
        if (p.id == postId && p.pollOptions != null)
          p.copyWith(
            userVotedPollOptionId: optionId,
            pollOptions: [
              for (final opt in p.pollOptions!)
                if (opt.id == optionId) opt.copyWith(votes: opt.votes + 1) else opt
            ],
          )
        else
          p
    ];

    try {
      await _service.votePoll(postId, optionId);
    } catch (e) {
      // Rollback on failure so the UI never shows a vote that was not
      // persisted to the database.
      debugPrint('Failed to vote poll: $e');
      state = [
        for (final post in state)
          if (post.id == postId)
            post.copyWith(
              userVotedPollOptionId: prevVotedId,
              pollOptions: prevOptions,
            )
          else
            post
      ];
    }
  }

  /// Creates a post in the database.
  ///
  /// Returns `true` only when the post was successfully persisted (and the
  /// optimistic placeholder replaced by the real document). On failure the
  /// optimistic post is removed from the feed.
  Future<bool> addPost(CommunityPost post, {Uint8List? imageBytes}) async {
    // Optimistic Update
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final tempPost = post.copyWith(id: tempId);
    state = [tempPost, ...state];

    try {
      final updatedPost = await _service.createPost(
        tempPost,
        imageBytes: imageBytes,
      );
      if (updatedPost != null) {
        state = [
          for (final p in state)
            if (p.id == tempId) updatedPost else p
        ];
        return true;
      }
      state = state.where((p) => p.id != tempId).toList();
      return false;
    } catch (e) {
      // Revert optimistic update on failure
      state = state.where((p) => p.id != tempId).toList();
      debugPrint('Failed to add post: $e');
      return false;
    }
  }

  /// Deletes the current user's own post from the database.
  ///
  /// The post is only removed from the feed after the database deletion
  /// succeeded, so a failed delete never falsely looks completed.
  Future<bool> deletePost(String postId) async {
    final post = state.firstWhere(
      (p) => p.id == postId,
      orElse: () => CommunityPost(
        id: postId,
        authorName: '',
        authorAvatar: '',
        category: '',
        title: '',
        content: '',
        createdAt: DateTime.now(),
      ),
    );

    final currentUid = ref
        .read(authNotifierProvider)
        .user
        ?.id;
    if (currentUid == null || currentUid.isEmpty) return false;
    if (!post.isMine && post.authorId != currentUid) return false;

    try {
      await _service.deletePost(postId);
    } catch (e) {
      debugPrint('Failed to delete post: $e');
      return false;
    }

    state = state.where((post) => post.id != postId).toList();
    return true;
  }

  Future<void> editPost(String postId, String newTitle, String newContent) async {
    final previous = state.firstWhere((p) => p.id == postId);
    final prevTitle = previous.title;
    final prevContent = previous.content;

    state = [
      for (final post in state)
        if (post.id == postId)
          post.copyWith(title: newTitle, content: newContent, updatedAt: DateTime.now())
        else
          post
    ];

    try {
      await _service.editPost(postId, newTitle, newContent);
    } catch (e) {
      // Rollback on failure so the UI never shows an edit that was not
      // persisted to the database.
      debugPrint('Failed to edit post: $e');
      state = [
        for (final post in state)
          if (post.id == postId)
            post.copyWith(title: prevTitle, content: prevContent)
          else
            post
      ];
    }
  }

  Future<void> reportPost(String postId) async {
    // Hide reported post from local feed
    state = state.where((post) => post.id != postId).toList();
    await _service.reportPost(postId);
  }

  Future<void> blockUser(String authorName) async {
    // Hide all posts from this user
    _blockedUsers.add(authorName);
    state = state.where((post) => post.authorName != authorName).toList();
    await _service.blockUser(authorName);
  }

  /// Adds a comment written by the authenticated user to a post.
  ///
  /// The comment is persisted to the database; on failure the optimistic
  /// comment is rolled back and the error is rethrown so callers can inform
  /// the user that the comment was not saved.
  Future<void> addComment(String postId, String commentText, {bool isAnonymous = false}) async {
    final userProfile = ref.read(effectiveUserProfileProvider);
    final currentUserId = ref.read(authNotifierProvider).user?.id;
    final newComment = CommentItem(
      id: 'c_${DateTime.now().millisecondsSinceEpoch}',
      authorId: currentUserId ?? userProfile.id,
      authorName: isAnonymous ? 'Anonymous' : userProfile.username,
      authorAvatar: isAnonymous ? '' : userProfile.avatarUrl,
      isAnonymous: isAnonymous,
      text: commentText,
      createdAt: DateTime.now(),
      likesCount: 0,
    );

    // Optimistic update
    state = [
      for (final post in state)
        if (post.id == postId)
          post.copyWith(
            commentsCount: post.commentsCount + 1,
            comments: [...post.comments, newComment],
          )
        else
          post
    ];

    try {
      await _service.addComment(postId, newComment);
    } catch (e) {
      // Rollback on failure so the UI never shows a comment that was not
      // persisted to the database.
      debugPrint('Failed to add comment: $e');
      state = [
        for (final post in state)
          if (post.id == postId)
            post.copyWith(
              commentsCount:
                  post.commentsCount > 0 ? post.commentsCount - 1 : 0,
              comments: post.comments.where((c) => c.id != newComment.id).toList(),
            )
          else
            post
      ];
      rethrow;
    }
  }
}

final labReportRepositoryProvider = Provider<LabReportRepository>((ref) {
  return LabReportRepository();
});

final confirmedReportsProvider = StreamProvider<List<ConfirmedLabReport>>((ref) {
  final uid = ref.watch(authNotifierProvider).user?.id;
  if (uid == null || uid.isEmpty) {
    return Stream.value(const []);
  }
  return ref.read(labReportRepositoryProvider).streamConfirmedReports(uid);
});

// Kyra API Service Provider
final kyraApiServiceProvider = Provider<KyraApiService>((ref) {
  return KyraApiService();
});

// Kyra Generating Response Loading Provider
final kyraIsGeneratingProvider = StateProvider<bool>((ref) => false);

// Kyra AI Companion Provider
final kyraMessagesProvider = StateNotifierProvider<KyraNotifier, List<KyraMessage>>((ref) {
  return KyraNotifier(ref);
});

class KyraNotifier extends StateNotifier<List<KyraMessage>> {
  final Ref ref;

  KyraNotifier(this.ref) : super([_initialGreeting()]) {
    _loadSavedChats();
  }

  static KyraMessage _initialGreeting() => KyraMessage(
        id: 'k_welcome',
        sender: KyraSender.kyra,
        text:
            'Hi! I am Kyra, your women\'s health assistant. Ask me anything about your cycle, symptoms, nutrition, or lab reports. Upload a lab report anytime for personalized insights.',
        timestamp: DateTime.now(),
        actionButtons: const [
          'Is my report normal?',
          'What should I eat today?',
          'Create my plan',
        ],
      );

  Future<void> _loadSavedChats() async {
    final uid = ref.read(authNotifierProvider).user?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      final saved =
          await ref.read(labReportRepositoryProvider).loadChatMessages(uid);
      if (mounted && saved.isNotEmpty) {
        state = saved;
      }
    } catch (_) {
      // Keep default greeting on read failure.
    }
  }

  Future<void> clearChatHistory() async {
    final uid = ref.read(authNotifierProvider).user?.id;
    state = [_initialGreeting()];
    if (uid != null && uid.isNotEmpty) {
      await ref.read(labReportRepositoryProvider).deleteAllChats(uid);
    }
  }

  bool _isUserUnder18() {
    final profile = ref.read(authNotifierProvider).userProfile;
    if (profile != null && profile.age < 18) return true;
    final ageRange = ref.read(onboardingProvider).ageRange ?? '';
    return ageRange.toLowerCase().contains('under 18');
  }

  Map<String, dynamic> _buildContextData() {
    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final insights = ref.read(cycleInsightsProvider);
    final periodRecords = ref.read(periodLogsProvider).records;
    final cycle = ref.read(cycleDataProvider);
    final metrics = ref.read(healthMetricsProvider);
    final health = ref.read(healthDataProvider);
    final profile = ref.read(authNotifierProvider).userProfile;
    final reports =
        ref.read(confirmedReportsProvider).valueOrNull ?? const <ConfirmedLabReport>[];
    final latestReport = reports.isNotEmpty ? reports.first : null;

    String fmtDate(DateTime? d) =>
        d == null ? 'Not enough data' : d.toIso8601String().split('T').first;

    bool isToday(DateTime d) =>
        d.year == now.year && d.month == now.month && d.day == now.day;
    bool inLast7Days(DateTime d) => !d.isBefore(sevenDaysAgo);

    final todaySleep = health.sleep.where((e) => isToday(e.date)).toList();
    final weekSleep = health.sleep.where((e) => inLast7Days(e.date)).toList();
    final todayWater = health.water.where((e) => isToday(e.date)).toList();
    final weekWater = health.water.where((e) => inLast7Days(e.date)).toList();
    final todaySteps = health.steps.where((e) => isToday(e.date)).toList();
    final weekSteps = health.steps.where((e) => inLast7Days(e.date)).toList();
    final todayWellness = health.wellness.where((e) => isToday(e.date)).toList();
    final weekWellness = health.wellness.where((e) => inLast7Days(e.date)).toList();
    final todayFood = health.food.where((e) => isToday(e.date)).toList();
    final todayCravings = health.sugarCravings.where((e) => isToday(e.date)).toList();
    final latestWeight = health.weight.isNotEmpty ? health.weight.first : null;

    double avg(Iterable<num> vals) =>
        vals.isEmpty ? 0 : vals.reduce((a, b) => a + b) / vals.length;

    final hasEnoughCycleData = periodRecords.isNotEmpty;
    final nextPeriodDate = hasEnoughCycleData
        ? now.add(Duration(days: cycle.daysUntilNextPeriod))
        : null;

    ResolvedWellnessPlan? activePlan;
    if (latestReport != null) {
      activePlan = FixedWellnessPlans.resolve(
        isUnder18: _isUserUnder18(),
        safety: latestReport.safetyAnswers,
        hasVeryAbnormal: latestReport.hasVeryAbnormal,
      );
    }

    return <String, dynamic>{
      'cycle': {
        'hasEnoughData': hasEnoughCycleData,
        'loggedPeriodCount': periodRecords.length,
        'lastPeriodDate': fmtDate(insights.lastPeriodStartDate),
        'averageCycleLengthDays': insights.averageCycleLength,
        'currentPhase': cycle.currentPhase.displayName,
        'currentDayOfCycle': cycle.currentDayOfCycle,
        'daysUntilNextPeriod':
            hasEnoughCycleData ? cycle.daysUntilNextPeriod : null,
        'predictedNextPeriodDate': fmtDate(nextPeriodDate),
        'fertileWindowStart': fmtDate(insights.fertileWindowStart),
        'fertileWindowEnd': fmtDate(insights.fertileWindowEnd),
        'ovulationDay': fmtDate(insights.estimatedOvulation),
      },
      'healthScore': metrics.calculatedScore,
      if (profile != null) 'pcosStatus': profile.diagnosisStatus.name,
      if (activePlan != null)
        'activePlan': {
          'consultDoctorFlag': activePlan.showConsultDoctorPopup ||
              activePlan.showPregnancyDoctorPopupOnly,
          'dietType': latestReport?.safetyAnswers.dietAdvised,
          'exerciseType': latestReport?.safetyAnswers.exerciseAdvised,
        },
      'todayTrackers': {
        'sleepHours': todaySleep.isNotEmpty
            ? (todaySleep.first.durationMinutes / 60.0).toStringAsFixed(1)
            : null,
        'waterTotal': todayWater.isNotEmpty
            ? '${todayWater.fold<double>(0, (s, e) => s + e.quantity).toStringAsFixed(1)} ${todayWater.first.unit}'
            : null,
        'steps': todaySteps.isNotEmpty
            ? todaySteps.fold<int>(0, (s, e) => s + e.count)
            : null,
        'sugarCraving': todayCravings.isNotEmpty
            ? '${todayCravings.first.craving} (${todayCravings.first.level})'
            : null,
        'stressLevel': todayWellness.isNotEmpty
            ? todayWellness.first.stressLevel
            : null,
        'energyLevel': todayWellness.isNotEmpty
            ? todayWellness.first.energyLevel
            : null,
        'mood': todayWellness.isNotEmpty ? todayWellness.first.mood : null,
        'mealsToday': todayFood.map((f) => '${f.mealType}: ${f.description}').toList(),
        'latestWeight': latestWeight != null
            ? '${latestWeight.weight} ${latestWeight.unit}'
            : null,
      },
      'sevenDayAverages': {
        'avgSleepHours': weekSleep.isNotEmpty
            ? (avg(weekSleep.map((e) => e.durationMinutes)) / 60.0)
                .toStringAsFixed(1)
            : null,
        'avgWaterPerEntry': weekWater.isNotEmpty
            ? avg(weekWater.map((e) => e.quantity)).toStringAsFixed(1)
            : null,
        'avgSteps': weekSteps.isNotEmpty
            ? avg(weekSteps.map((e) => e.count)).round()
            : null,
        'avgStress': weekWellness.isNotEmpty
            ? avg(weekWellness.map((e) => e.stressLevel)).toStringAsFixed(1)
            : null,
        'avgEnergy': weekWellness.isNotEmpty
            ? avg(weekWellness.map((e) => e.energyLevel)).toStringAsFixed(1)
            : null,
      },
      if (cycle.symptomLogs.isNotEmpty)
        'recentSymptomLogs': cycle.symptomLogs
            .take(3)
            .map((l) => {
                  'date': l.date.toIso8601String().split('T').first,
                  'mood': l.mood,
                  'symptoms': l.symptoms,
                })
            .toList(),
    };
  }

  List<Map<String, dynamic>> _buildConversationHistory(
    List<KyraMessage> previousMessages,
  ) {
    final filtered = previousMessages
        .where((m) =>
            m.id != 'k_welcome' &&
            !m.id.startsWith('k_cfg_') &&
            !m.id.startsWith('k_api_') &&
            !m.id.startsWith('k_error_') &&
            m.text.trim().isNotEmpty)
        .toList();
    final recent = filtered.length > 10
        ? filtered.sublist(filtered.length - 10)
        : filtered;
    return recent
        .map((m) => <String, dynamic>{
              'role': m.sender == KyraSender.user ? 'user' : 'model',
              'parts': [
                {'text': sanitizeAiText(m.text)},
              ],
            })
        .toList();
  }

  Future<KyraMessage?> _tryHandleLocalIntent(
    String userText,
    List<ConfirmedLabReport> reports,
  ) async {
    final intent = KyraApiService.classifyIntent(userText);
    if (intent == KyraIntent.exercise) {
      final cycle = ref.read(cycleDataProvider);
      final phaseKey = cycle.currentPhase.name.toLowerCase();
      final profile = ref.read(authNotifierProvider).userProfile;
      final hasPcos = profile?.diagnosisStatus == PcosDiagnosisStatus.diagnosed ||
          reports.any((r) => r.items.any((t) =>
              t.testName.toLowerCase().contains('testosterone') ||
              t.testName.toLowerCase().contains('tsh')));

      final catalog = await WomenExerciseRepository().loadCatalog();
      final phaseMatches = catalog.exercises
          .where((e) =>
              e.cyclePhases.map((p) => p.toLowerCase()).contains(phaseKey))
          .toList();
      final pool = phaseMatches.isNotEmpty ? phaseMatches : catalog.exercises;

      final prioritized = <WomenExercise>[
        if (hasPcos)
          ...pool.where((e) =>
              e.category == WomenExerciseCategory.pcos ||
              e.category == WomenExerciseCategory.stressRelief),
        ...pool,
      ];
      final picked = <WomenExercise>[];
      final seenIds = <String>{};
      for (final ex in prioritized) {
        if (seenIds.add(ex.id)) {
          picked.add(ex);
          if (picked.length == 3) break;
        }
      }

      return KyraMessage(
        id: 'k_ex_${DateTime.now().millisecondsSinceEpoch}',
        sender: KyraSender.kyra,
        text:
            'Here are ${cycle.currentPhase.displayName.toLowerCase()} phase exercises tailored to your current cycle and wellness profile:',
        timestamp: DateTime.now(),
        exercises: picked,
      );
    }

    if (intent == KyraIntent.diet) {
      final isUnder18 = _isUserUnder18();
      final latest = reports.isNotEmpty ? reports.first : null;
      if (latest == null) {
        return KyraMessage(
          id: 'k_diet_${DateTime.now().millisecondsSinceEpoch}',
          sender: KyraSender.kyra,
          text:
              'You have not uploaded a lab report yet. For general hormone-friendly meals, focus on protein + fiber at each meal (like dal-chawal with curd, paneer or sprouts salad, and nuts). Upload a lab report anytime to unlock your personalized weekly meal plan.',
          timestamp: DateTime.now(),
        );
      }

      final plan = ReportLearnPlanContent.build(
        report: latest,
        isUnder18: isUnder18,
      );

      if (plan.dietHoldReason != null) {
        return KyraMessage(
          id: 'k_diet_${DateTime.now().millisecondsSinceEpoch}',
          sender: KyraSender.kyra,
          text:
              'Your diet plan is currently on hold for safety. Please review the note below with your doctor.',
          timestamp: DateTime.now(),
          mealPlanHoldReason: plan.dietHoldReason,
          showReportPlanButton: true,
        );
      }

      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final todayShort = weekdays[DateTime.now().weekday - 1];
      final todayMeals = plan.weeklyMeals.firstWhere(
        (m) => m.day.toLowerCase().startsWith(todayShort.toLowerCase()),
        orElse: () => plan.weeklyMeals.first,
      );

      final tips = <String>[];
      if (plan.lowNutrientHighlights.isNotEmpty) {
        final h = plan.lowNutrientHighlights.first;
        tips.add('Low ${h.nutrientName}: ${h.foods} can help support levels.');
      }
      if (plan.abnormalHormones.isNotEmpty) {
        tips.add(
          'Hormone note (${plan.abnormalHormones.join(', ')}): keep meals steady and consult your doctor for clinical guidance.',
        );
      }
      if (tips.isEmpty) {
        tips.add('Here is today\'s balanced meal plan from your Report Plan.');
      }

      return KyraMessage(
        id: 'k_diet_${DateTime.now().millisecondsSinceEpoch}',
        sender: KyraSender.kyra,
        text: tips.join(' '),
        timestamp: DateTime.now(),
        todayMealPlan: todayMeals,
        showReportPlanButton: true,
      );
    }

    return null;
  }

  Future<void> sendMessage(String userText) async {
    if (ref.read(kyraIsGeneratingProvider)) return;

    ref.read(kyraIsGeneratingProvider.notifier).state = true;

    final uid = ref.read(authNotifierProvider).user?.id;
    final repo = ref.read(labReportRepositoryProvider);
    final history = _buildConversationHistory(state);
    final contextData = _buildContextData();

    final userMsg = KyraMessage(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      sender: KyraSender.user,
      text: userText,
      timestamp: DateTime.now(),
    );

    state = [...state, userMsg];
    if (uid != null && uid.isNotEmpty) {
      unawaited(repo.saveChatMessage(userMsg, uid));
    }

    final apiService = ref.read(kyraApiServiceProvider);
    final reports =
        ref.read(confirmedReportsProvider).valueOrNull ?? const <ConfirmedLabReport>[];

    final localReply = await _tryHandleLocalIntent(userText, reports);
    if (localReply != null) {
      if (mounted) {
        state = [...state, localReply];
        ref.read(kyraIsGeneratingProvider.notifier).state = false;
        if (uid != null && uid.isNotEmpty) {
          unawaited(repo.saveChatMessage(localReply, uid));
        }
      }
      return;
    }

    final replyId = 'k_${DateTime.now().millisecondsSinceEpoch}';
    final buffer = StringBuffer();
    var addedReplyBubble = false;

    try {
      await for (final chunk in apiService.streamMessage(
        userText,
        contextData,
        confirmedReports: reports,
        history: history,
        isUnder18: _isUserUnder18(),
      )) {
        buffer.write(chunk);
        final currentText = sanitizeAiText(buffer.toString());
        if (!mounted) return;
        final updatedMsg = KyraMessage(
          id: replyId,
          sender: KyraSender.kyra,
          text: currentText,
          timestamp: DateTime.now(),
        );
        if (!addedReplyBubble) {
          addedReplyBubble = true;
          state = [...state, updatedMsg];
          ref.read(kyraIsGeneratingProvider.notifier).state = false;
        } else {
          state = [
            for (final m in state)
              if (m.id == replyId) updatedMsg else m,
          ];
        }
      }

      if (mounted && addedReplyBubble && uid != null && uid.isNotEmpty) {
        unawaited(
          repo.saveChatMessage(
            KyraMessage(
              id: replyId,
              sender: KyraSender.kyra,
              text: sanitizeAiText(buffer.toString()),
              timestamp: DateTime.now(),
            ),
            uid,
          ),
        );
      }
    } on GeminiConfigException catch (e) {
      if (mounted) {
        state = [
          ...state,
          KyraMessage(
            id: 'k_cfg_${DateTime.now().millisecondsSinceEpoch}',
            sender: KyraSender.kyra,
            text: e.message,
            timestamp: DateTime.now(),
          ),
        ];
      }
    } on GeminiApiException catch (e) {
      if (mounted) {
        state = [
          ...state,
          KyraMessage(
            id: 'k_api_${DateTime.now().millisecondsSinceEpoch}',
            sender: KyraSender.kyra,
            text: e.message,
            timestamp: DateTime.now(),
          ),
        ];
      }
    } catch (_) {
      if (mounted) {
        state = [
          ...state,
          KyraMessage(
            id: 'k_error_${DateTime.now().millisecondsSinceEpoch}',
            sender: KyraSender.kyra,
            text:
                'I am having trouble connecting right now. Please try again later.',
            timestamp: DateTime.now(),
          ),
        ];
      }
    } finally {
      if (mounted) {
        ref.read(kyraIsGeneratingProvider.notifier).state = false;
      }
    }
  }
}

// Pink Corner Service Provider
final pinkCornerServiceProvider = Provider<PinkCornerService>((ref) {
  return PinkCornerService();
});

// Doctor Service Provider
final doctorServiceProvider = Provider<DoctorService>((ref) {
  return DoctorService();
});

// Doctors Stream Provider
final doctorsProvider = StreamProvider<List<Doctor>>((ref) {
  final service = ref.read(doctorServiceProvider);
  return service.streamDoctors();
});

// User Appointment Requests Provider (All appointments)
final appointmentsProvider = StreamProvider<List<Appointment>>((ref) {
  final service = ref.read(doctorServiceProvider);
  final user = ref.watch(authNotifierProvider).userProfile;
  if (user == null) return Stream.value([]);
  return service.streamUserAppointments(user.id);
});

// Doctor Reviews Provider
//
// Public reviews for a doctor's profile, newest first. The overall rating
// shown on the profile is computed from these actual reviews.
final doctorReviewsProvider =
    StreamProvider.family<List<DoctorReview>, String>((ref, doctorId) {
  return ref.read(doctorServiceProvider).streamDoctorReviews(doctorId);
});

/// Family key identifying a review lookup by doctor + consultation.
typedef DoctorReviewLookup = ({String doctorId, String consultationId});

/// The review (if any) the current user already submitted for a completed
/// consultation. Used to show "Review submitted" instead of a second form.
final doctorReviewForConsultationProvider =
    FutureProvider.family<DoctorReview?, DoctorReviewLookup>(
        (ref, lookup) {
  return ref
      .read(doctorServiceProvider)
      .getReviewForConsultation(lookup.doctorId, lookup.consultationId);
});

// User Active/Confirmed Appointments Provider
final patientActiveDoctorsProvider = StreamProvider<List<Appointment>>((ref) {
  final service = ref.read(doctorServiceProvider);
  final user = ref.watch(authNotifierProvider).userProfile;
  if (user == null) return Stream.value([]);
  
  return service.streamUserAppointments(user.id).map((appointments) {
    return appointments.where((apt) => apt.status == AppointmentStatus.confirmed || apt.status == AppointmentStatus.requested).toList();
  });
});

// Doctor Dashboard Appointments Provider
final doctorDashboardProvider = StreamProvider<List<Appointment>>((ref) {
  final service = ref.read(doctorServiceProvider);
  final user = ref.watch(authNotifierProvider).userProfile;
  if (user == null) return Stream.value([]);
  
  // FOR TESTING: We return the user's own appointments here so that you can 
  // go to the Doctor Dashboard and Accept/Decline your own bookings without 
  // needing to create a separate Doctor account and log in/out.
  return service.streamUserAppointments(user.id);
});
