import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/backend.dart';
import '../../../models/cycle_log.dart';
import '../../../models/cycle_data.dart';
import '../../../models/symptom_log.dart';
import '../../../models/period_record.dart';
import '../../auth/providers/auth_provider.dart';
import '../../cycle/services/cycle_calculation_service.dart';
import '../../cycle/services/period_repository.dart';

// -----------------------------------------------------------------------------
// CYCLE STATE
// -----------------------------------------------------------------------------

class CycleState {
  final bool isLoading;
  final bool hasHistory;
  final bool isCycleLengthKnown;
  final bool isRegular;
  final bool isOverdue;
  final int overdueDays;
  final DateTime? predictedNextPeriod;
  final DateTime? estimatedRangeStart;
  final DateTime? estimatedRangeEnd;
  final CycleLog? activeCycle;
  final int currentDay;
  final int totalDays;
  final int daysUntilNextPeriod;
  final String currentPhase;
  final String fertilityWindow;
  final int daysUntilOvulation;

  const CycleState({
    this.isLoading = false,
    this.hasHistory = false,
    this.isCycleLengthKnown = false,
    this.isRegular = true,
    this.isOverdue = false,
    this.overdueDays = 0,
    this.predictedNextPeriod,
    this.estimatedRangeStart,
    this.estimatedRangeEnd,
    this.activeCycle,
    this.currentDay = 0,
    this.totalDays = 0,
    this.daysUntilNextPeriod = 0,
    this.currentPhase = '',
    this.fertilityWindow = '',
    this.daysUntilOvulation = 0,
  });

  CycleState copyWith({
    bool? isLoading,
    bool? hasHistory,
    bool? isCycleLengthKnown,
    bool? isRegular,
    bool? isOverdue,
    int? overdueDays,
    DateTime? predictedNextPeriod,
    bool clearPredictedNextPeriod = false,
    DateTime? estimatedRangeStart,
    bool clearEstimatedRangeStart = false,
    DateTime? estimatedRangeEnd,
    bool clearEstimatedRangeEnd = false,
    CycleLog? activeCycle,
    int? currentDay,
    int? totalDays,
    int? daysUntilNextPeriod,
    String? currentPhase,
    String? fertilityWindow,
    int? daysUntilOvulation,
  }) {
    return CycleState(
      isLoading: isLoading ?? this.isLoading,
      hasHistory: hasHistory ?? this.hasHistory,
      isCycleLengthKnown: isCycleLengthKnown ?? this.isCycleLengthKnown,
      isRegular: isRegular ?? this.isRegular,
      isOverdue: isOverdue ?? this.isOverdue,
      overdueDays: overdueDays ?? this.overdueDays,
      predictedNextPeriod: clearPredictedNextPeriod
          ? null
          : (predictedNextPeriod ?? this.predictedNextPeriod),
      estimatedRangeStart: clearEstimatedRangeStart
          ? null
          : (estimatedRangeStart ?? this.estimatedRangeStart),
      estimatedRangeEnd: clearEstimatedRangeEnd
          ? null
          : (estimatedRangeEnd ?? this.estimatedRangeEnd),
      activeCycle: activeCycle ?? this.activeCycle,
      currentDay: currentDay ?? this.currentDay,
      totalDays: totalDays ?? this.totalDays,
      daysUntilNextPeriod: daysUntilNextPeriod ?? this.daysUntilNextPeriod,
      currentPhase: currentPhase ?? this.currentPhase,
      fertilityWindow: fertilityWindow ?? this.fertilityWindow,
      daysUntilOvulation: daysUntilOvulation ?? this.daysUntilOvulation,
    );
  }
}

class CycleStateNotifier extends StateNotifier<CycleState> {
  final Ref ref;
  StreamSubscription? _subscription;
  final CycleCalculationService _calculationService = CycleCalculationService();
  int? _usualCycleLength;
  bool? _isRegular;
  List<PeriodRecord> _latestRecords = const [];

  CycleStateNotifier(this.ref) : super(const CycleState()) {
    init();
  }

  Future<void> init() async {
    _subscription?.cancel();
    final user = ref.read(authNotifierProvider).user;
    if (user == null || Backend.firestore == null) {
      state = state.copyWith(
        isLoading: false,
        hasHistory: false,
        isCycleLengthKnown: false,
        isRegular: true,
        isOverdue: false,
        overdueDays: 0,
        clearPredictedNextPeriod: true,
        clearEstimatedRangeStart: true,
        clearEstimatedRangeEnd: true,
        currentDay: 0,
        totalDays: 0,
        daysUntilNextPeriod: 0,
        currentPhase: '',
        fertilityWindow: '',
        daysUntilOvulation: 0,
      );
      return;
    }

    state = state.copyWith(isLoading: true);

    try {
      final userDoc =
          await Backend.firestore!.collection('users').doc(user.id).get();
      final data = userDoc.data();
      if (data != null) {
        final rawLen = data['usual_cycle_length'];
        _usualCycleLength = rawLen is int ? rawLen : int.tryParse('$rawLen');
        final rawReg = data['is_cycle_regular'];
        _isRegular = rawReg is bool ? rawReg : null;
      }

      final repository = PeriodRepository();
      _subscription = repository.streamPeriods().listen((records) {
        if (!mounted) return;
        _latestRecords = records;
        _updateWithRecords(records);
      }, onError: (e) {
        debugPrint('[dashboard_provider] period stream error: $e');
        if (mounted) {
          state = state.copyWith(isLoading: false);
        }
      });
    } catch (e) {
      debugPrint('[dashboard_provider] init exception: $e');
      if (mounted) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  Future<void> saveMissingCycleInfo({
    required DateTime lastPeriodStart,
    required int periodDurationDays,
    int? usualCycleLength,
    required bool isRegular,
  }) async {
    final user = ref.read(authNotifierProvider).user;
    final db = Backend.firestore;
    if (user == null || db == null) return;

    state = state.copyWith(isLoading: true);
    _usualCycleLength = usualCycleLength;
    _isRegular = isRegular;

    final endDate = lastPeriodStart.add(Duration(days: periodDurationDays - 1));
    final repo = PeriodRepository();
    final created = await repo.createPeriod(
      startDate: lastPeriodStart,
      endDate: endDate,
    );

    await db.collection('users').doc(user.id).set({
      'usual_cycle_length': usualCycleLength,
      'is_cycle_regular': isRegular,
      'last_period_start': lastPeriodStart.toIso8601String(),
      'last_period_duration_days': periodDurationDays,
    }, SetOptions(merge: true));

    if (!mounted) return;
    final updated = [..._latestRecords, created];
    _latestRecords = updated;
    _updateWithRecords(updated);
  }

  void _updateWithRecords(List<PeriodRecord> records) {
    if (records.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        hasHistory: false,
        isCycleLengthKnown: false,
        isRegular: _isRegular ?? true,
        isOverdue: false,
        overdueDays: 0,
        clearPredictedNextPeriod: true,
        clearEstimatedRangeStart: true,
        clearEstimatedRangeEnd: true,
        currentDay: 0,
        totalDays: 0,
        daysUntilNextPeriod: 0,
        currentPhase: '',
        fertilityWindow: '',
        daysUntilOvulation: 0,
      );
      return;
    }

    final insights = _calculationService.computeInsights(
      records,
      usualCycleLength: _usualCycleLength,
      isRegular: _isRegular,
    );
    final now = DateTime.now();

    int daysUntilOvulation = 0;
    if (insights.estimatedOvulation != null) {
      final diff = insights.estimatedOvulation!.difference(now).inDays;
      daysUntilOvulation = diff > 0 ? diff : 0;
    }

    String fertilityWindowStr = '';
    if (insights.fertileWindowStart != null &&
        insights.fertileWindowEnd != null) {
      fertilityWindowStr =
          'Days ${insights.fertileWindowStart!.day}–${insights.fertileWindowEnd!.day}';
    }

    final activeCycle = CycleLog(
      id: records.first.id,
      startDate: insights.lastPeriodStartDate ?? now,
      cycleLength: insights.averageCycleLength,
      periodLength: insights.averagePeriodDuration,
    );

    state = state.copyWith(
      isLoading: false,
      hasHistory: insights.hasHistory,
      isCycleLengthKnown: insights.isCycleLengthKnown,
      isRegular: insights.isRegular,
      isOverdue: insights.isOverdue,
      overdueDays: insights.overdueDays,
      predictedNextPeriod: insights.predictedNextPeriod,
      clearPredictedNextPeriod: insights.predictedNextPeriod == null,
      estimatedRangeStart: insights.estimatedRangeStart,
      clearEstimatedRangeStart: insights.estimatedRangeStart == null,
      estimatedRangeEnd: insights.estimatedRangeEnd,
      clearEstimatedRangeEnd: insights.estimatedRangeEnd == null,
      activeCycle: activeCycle,
      currentDay: insights.currentDayOfCycle,
      totalDays: insights.averageCycleLength,
      daysUntilNextPeriod: insights.daysUntilNextPeriod ?? 0,
      currentPhase: insights.currentPhase.displayName,
      fertilityWindow: fertilityWindowStr,
      daysUntilOvulation: daysUntilOvulation,
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final cycleProvider =
    StateNotifierProvider<CycleStateNotifier, CycleState>((ref) {
  return CycleStateNotifier(ref);
});

// -----------------------------------------------------------------------------
// HEALTH SCORE STATE
// -----------------------------------------------------------------------------

class HealthScoreState {
  final bool isLoading;
  final bool hasEnoughData;
  final int score;
  final int percentile;

  const HealthScoreState({
    this.isLoading = false,
    this.hasEnoughData = false,
    this.score = 0,
    this.percentile = 0,
  });

  HealthScoreState copyWith({
    bool? isLoading,
    bool? hasEnoughData,
    int? score,
    int? percentile,
  }) {
    return HealthScoreState(
      isLoading: isLoading ?? this.isLoading,
      hasEnoughData: hasEnoughData ?? this.hasEnoughData,
      score: score ?? this.score,
      percentile: percentile ?? this.percentile,
    );
  }
}

class HealthScoreNotifier extends StateNotifier<HealthScoreState> {
  final Ref ref;
  StreamSubscription? _symptomSub;
  StreamSubscription? _dailyLogsSub;

  HealthScoreNotifier(this.ref) : super(const HealthScoreState()) {
    init();
  }

  void init() {
    _symptomSub?.cancel();
    _dailyLogsSub?.cancel();

    final user = ref.read(authNotifierProvider).user;
    if (user == null || Backend.firestore == null) {
      state = state.copyWith(isLoading: false);
      return;
    }

    state = state.copyWith(isLoading: true);

    final db = Backend.firestore!;
    final fourteenDaysAgo = DateTime.now().subtract(const Duration(days: 14));
    final fourteenDaysAgoTimestamp = Timestamp.fromDate(fourteenDaysAgo);

    // Stream general symptom_logs
    _symptomSub = db
        .collection('users')
        .doc(user.id)
        .collection('symptom_logs')
        .where('date', isGreaterThanOrEqualTo: fourteenDaysAgoTimestamp)
        .snapshots()
        .listen((symptomSnap) {
      _recalculateScore(user.id, symptomSnap.docs);
    }, onError: (e) {
      debugPrint('[dashboard_provider] symptom_logs score error: $e');
      if (mounted) state = state.copyWith(isLoading: false);
    });

    // Also listen to daily_logs for real-time cycle/pain tracker additions
    _dailyLogsSub = db
        .collection('users')
        .doc(user.id)
        .collection('daily_logs')
        .snapshots()
        .listen((_) {
      // Re-trigger calculation on daily log updates
      final currentSymptomSnapDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      _recalculateScore(user.id, currentSymptomSnapDocs);
    }, onError: (_) {});
  }

  Future<void> _recalculateScore(
    String userId,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> symptomDocs,
  ) async {
    try {
      int baseScore = 85;
      bool hasActiveTracking = symptomDocs.isNotEmpty;

      // 1. Symptom log deductions
      for (var doc in symptomDocs) {
        final data = doc.data();
        final log = SymptomLog.fromMap(doc.id, data);
        log.symptoms.forEach((key, value) {
          final v = value.toString().toLowerCase();
          if (v == 'severe' || v == 'high') {
            baseScore -= 2;
          } else if (v == 'moderate') {
            baseScore -= 1;
          }
        });
      }

      // 2. Daily logs tracking bonus & pain deductions
      final db = Backend.firestore;
      if (db != null) {
        final dailyLogsSnap = await db
            .collection('users')
            .doc(userId)
            .collection('daily_logs')
            .limit(14)
            .get();

        if (dailyLogsSnap.docs.isNotEmpty) {
          hasActiveTracking = true;
          for (var doc in dailyLogsSnap.docs) {
            final data = doc.data();
            final periodMap = data['period_logs'];
            if (periodMap is Map) {
              for (var val in periodMap.values) {
                if (val is Map) {
                  final pain = val['pain_level'] as num?;
                  if (pain != null && pain >= 7) {
                    baseScore -= 2;
                  } else if (pain != null && pain >= 4) {
                    baseScore -= 1;
                  }
                }
              }
            }
          }
        }

        // 3. Health Entries check (Sleep, Water, Stress)
        final healthEntriesSnap = await db
            .collection('users')
            .doc(userId)
            .collection('health_entries')
            .get();

        for (var doc in healthEntriesSnap.docs) {
          hasActiveTracking = true;
          final cat = doc.id.toLowerCase();
          final data = doc.data();
          if (cat == 'sleep') {
            final hours = (data['val'] ?? data['hours'] ?? data['value']) as num?;
            if (hours != null) {
              if (hours >= 7.0) baseScore += 2;
              if (hours < 5.0) baseScore -= 2;
            }
          } else if (cat == 'water') {
            final liters = (data['val'] ?? data['liters'] ?? data['value']) as num?;
            if (liters != null && liters >= 2.0) {
              baseScore += 2;
            }
          } else if (cat == 'stress') {
            final level = (data['val'] ?? data['level'] ?? data['value']) as num?;
            if (level != null) {
              if (level <= 30) baseScore += 2;
              if (level >= 70) baseScore -= 2;
            }
          }
        }
      }

      if (!hasActiveTracking) {
        if (mounted) {
          state = state.copyWith(
            isLoading: false,
            hasEnoughData: false,
            score: 0,
            percentile: 0,
          );
        }
        return;
      }

      // Active logging bonus
      baseScore += 3;

      final score = baseScore.clamp(0, 100);
      final percentile = (score * 0.9).round();

      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          hasEnoughData: true,
          score: score,
          percentile: percentile,
        );
      }
    } catch (e) {
      debugPrint('[dashboard_provider] score recalculation error: $e');
      if (mounted) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  @override
  void dispose() {
    _symptomSub?.cancel();
    _dailyLogsSub?.cancel();
    super.dispose();
  }
}

final healthScoreProvider =
    StateNotifierProvider<HealthScoreStateNotifier, HealthScoreState>((ref) {
  return HealthScoreStateNotifier(ref);
});

typedef HealthScoreStateNotifier = HealthScoreNotifier;

// -----------------------------------------------------------------------------
// KYRA BLUETOOTH CONNECTION STATE (SIMULATED PROTOTYPE)
// -----------------------------------------------------------------------------

enum KyraConnectionStatus {
  disconnected,
  connecting,
  connected,
  disconnecting,
}

final kyraConnectionProvider = StateProvider<KyraConnectionStatus>(
  (ref) => KyraConnectionStatus.disconnected,
);
