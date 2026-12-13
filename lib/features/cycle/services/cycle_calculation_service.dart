import 'package:intl/intl.dart';

import '../../../models/cycle_data.dart';
import '../../../models/period_day_log.dart';
import '../../../models/period_record.dart';

/// Result of running the cycle prediction over the user's logged periods.
///
/// All dates here are ESTIMATES derived from the user's logged history.
/// They are predictions, not guaranteed biological dates.
class CycleInsights {
  /// True when the user has at least one logged period to base estimates on.
  final bool hasHistory;

  /// True when cycle length is known (from 3+ logged starts or user's usual cycle length).
  final bool isCycleLengthKnown;

  /// Whether the user's cycles are regular.
  final bool isRegular;

  /// True when [predictedNextPeriod] is before today.
  final bool isOverdue;

  /// Number of days overdue when [isOverdue] is true.
  final int overdueDays;

  final int averageCycleLength;
  final int averagePeriodDuration;

  final DateTime? lastPeriodStartDate;
  final int currentDayOfCycle;
  final CyclePhase currentPhase;

  /// Predicted next period start (may be in the past when overdue).
  final DateTime? predictedNextPeriod;
  final int? daysUntilNextPeriod;

  /// Estimated range for irregular cycles.
  final DateTime? estimatedRangeStart;
  final DateTime? estimatedRangeEnd;

  /// Estimated ovulation for the current cycle.
  final DateTime? estimatedOvulation;

  /// Estimated fertile window (inclusive).
  final DateTime? fertileWindowStart;
  final DateTime? fertileWindowEnd;

  /// Calendar marker date sets.
  final Set<DateTime> periodDays;
  final Set<DateTime> fertileDays;
  final DateTime? ovulationDay;

  /// Next few predicted period starts after the current cycle.
  final List<DateTime> predictedPeriodStarts;

  /// Sequential number of the current cycle (from the oldest logged cycle).
  final int cycleNumber;

  /// Flattened per-day logs from all records, newest first.
  final List<DailySymptomLog> dailySymptomLogs;

  const CycleInsights({
    required this.hasHistory,
    this.isCycleLengthKnown = true,
    this.isRegular = true,
    this.isOverdue = false,
    this.overdueDays = 0,
    required this.averageCycleLength,
    required this.averagePeriodDuration,
    required this.lastPeriodStartDate,
    required this.currentDayOfCycle,
    required this.currentPhase,
    required this.predictedNextPeriod,
    required this.daysUntilNextPeriod,
    this.estimatedRangeStart,
    this.estimatedRangeEnd,
    required this.estimatedOvulation,
    required this.fertileWindowStart,
    required this.fertileWindowEnd,
    required this.periodDays,
    required this.fertileDays,
    required this.ovulationDay,
    required this.predictedPeriodStarts,
    required this.cycleNumber,
    required this.dailySymptomLogs,
  });
}

/// Centralized cycle prediction logic.
///
/// Single source of truth for cycle calculations: the UI never duplicates
/// this logic. Pass the user's [PeriodRecord]s and get back [CycleInsights].
class CycleCalculationService {
  static const int defaultCycleLength = 28;
  static const int defaultPeriodDuration = 5;

  /// Number of days before ovulation considered part of the fertile window.
  static const int fertileWindowLeadDays = 5;

  /// Standard luteal phase length used for the ovulation estimate.
  static const int lutealPhaseDays = 14;

  /// Computes cycle insights from the user's saved period history.
  CycleInsights computeInsights(
    List<PeriodRecord> records, {
    DateTime? today,
    int? usualCycleLength,
    bool? isRegular,
  }) {
    final now = _dateOnly(today ?? DateTime.now());
    final sorted = _normalize(records);
    final regular = isRegular ?? true;

    if (sorted.isEmpty) {
      return _emptyInsights(
        now,
        usualCycleLength: usualCycleLength,
        isRegular: regular,
      );
    }

    // With 3+ logged period starts, use the average cycle length from them.
    // Otherwise use the user-provided usualCycleLength if known; never assume 28.
    final int? effectiveCycle = sorted.length >= 3
        ? _averageCycleLength(sorted)
        : (usualCycleLength != null && usualCycleLength > 0
            ? usualCycleLength
            : null);

    final averagePeriod = _averagePeriodDuration(sorted);
    final lastStart = _dateOnly(sorted.last.startDate);
    final elapsedDays = now.difference(lastStart).inDays;
    final dayOfCycle = elapsedDays >= 0 ? elapsedDays + 1 : 1;

    final periodDays = <DateTime>{};
    for (final record in sorted) {
      periodDays.addAll(record.periodDates);
    }

    if (effectiveCycle == null) {
      return CycleInsights(
        hasHistory: true,
        isCycleLengthKnown: false,
        isRegular: regular,
        isOverdue: false,
        overdueDays: 0,
        averageCycleLength: 0,
        averagePeriodDuration: averagePeriod,
        lastPeriodStartDate: lastStart,
        currentDayOfCycle: dayOfCycle,
        currentPhase: dayOfCycle <= averagePeriod
            ? CyclePhase.menstrual
            : CyclePhase.follicular,
        predictedNextPeriod: null,
        daysUntilNextPeriod: null,
        estimatedRangeStart: null,
        estimatedRangeEnd: null,
        estimatedOvulation: null,
        fertileWindowStart: null,
        fertileWindowEnd: null,
        periodDays: periodDays,
        fertileDays: const {},
        ovulationDay: null,
        predictedPeriodStarts: const [],
        cycleNumber: sorted.length,
        dailySymptomLogs: _flattenDailyLogs(sorted),
      );
    }

    final predictedNext = lastStart.add(Duration(days: effectiveCycle));
    final daysUntilNext = predictedNext.difference(now).inDays;
    final isOverdue = predictedNext.isBefore(now);
    final overdueDays = isOverdue ? now.difference(predictedNext).inDays : 0;

    final DateTime? rangeStart =
        !regular ? predictedNext.subtract(const Duration(days: 3)) : null;
    final DateTime? rangeEnd =
        !regular ? predictedNext.add(const Duration(days: 5)) : null;

    final ovulation =
        lastStart.add(Duration(days: effectiveCycle - lutealPhaseDays));
    final fertileStart =
        ovulation.subtract(Duration(days: fertileWindowLeadDays));
    final fertileEnd = ovulation;

    final fertileDays = <DateTime>{};
    var fertileDay = fertileStart;
    while (!fertileDay.isAfter(fertileEnd)) {
      fertileDays.add(_dateOnly(fertileDay));
      fertileDay = fertileDay.add(const Duration(days: 1));
    }
    final ovulationDay = _dateOnly(ovulation);

    final predictedStarts = <DateTime>[];
    for (var i = 1; i <= 3; i++) {
      predictedStarts.add(lastStart.add(Duration(days: effectiveCycle * i)));
    }

    final phase = _phaseForDay(
      dayOfCycle: dayOfCycle,
      averagePeriod: averagePeriod,
      ovulationDay: effectiveCycle - lutealPhaseDays,
      averageCycle: effectiveCycle,
    );

    return CycleInsights(
      hasHistory: true,
      isCycleLengthKnown: true,
      isRegular: regular,
      isOverdue: isOverdue,
      overdueDays: overdueDays,
      averageCycleLength: effectiveCycle,
      averagePeriodDuration: averagePeriod,
      lastPeriodStartDate: lastStart,
      currentDayOfCycle: dayOfCycle,
      currentPhase: phase,
      predictedNextPeriod: predictedNext,
      daysUntilNextPeriod: daysUntilNext,
      estimatedRangeStart: rangeStart,
      estimatedRangeEnd: rangeEnd,
      estimatedOvulation: _dateOnly(ovulation),
      fertileWindowStart: _dateOnly(fertileStart),
      fertileWindowEnd: _dateOnly(fertileEnd),
      periodDays: periodDays,
      fertileDays: fertileDays,
      ovulationDay: ovulationDay,
      predictedPeriodStarts: predictedStarts,
      cycleNumber: sorted.length,
      dailySymptomLogs: _flattenDailyLogs(sorted),
    );
  }

  /// Empty state used when the user has not logged any period yet.
  CycleInsights _emptyInsights(
    DateTime now, {
    int? usualCycleLength,
    bool isRegular = true,
  }) {
    return CycleInsights(
      hasHistory: false,
      isCycleLengthKnown: usualCycleLength != null && usualCycleLength > 0,
      isRegular: isRegular,
      isOverdue: false,
      overdueDays: 0,
      averageCycleLength: usualCycleLength ?? 0,
      averagePeriodDuration: 0,
      lastPeriodStartDate: null,
      currentDayOfCycle: 0,
      currentPhase: CyclePhase.follicular,
      predictedNextPeriod: null,
      daysUntilNextPeriod: null,
      estimatedRangeStart: null,
      estimatedRangeEnd: null,
      estimatedOvulation: null,
      fertileWindowStart: null,
      fertileWindowEnd: null,
      periodDays: const {},
      fertileDays: const {},
      ovulationDay: null,
      predictedPeriodStarts: const [],
      cycleNumber: 0,
      dailySymptomLogs: const [],
    );
  }

  /// Phase estimate for a given day of the cycle.
  CyclePhase _phaseForDay({
    required int dayOfCycle,
    required int averagePeriod,
    required int ovulationDay,
    required int averageCycle,
  }) {
    if (dayOfCycle <= averagePeriod) return CyclePhase.menstrual;
    if (dayOfCycle < ovulationDay) return CyclePhase.follicular;
    if (dayOfCycle == ovulationDay) return CyclePhase.ovulation;
    return CyclePhase.luteal;
  }

  int _averageCycleLength(List<PeriodRecord> sorted) {
    final gaps = <int>[];
    for (var i = 1; i < sorted.length; i++) {
      final gap = _dateOnly(sorted[i].startDate)
          .difference(_dateOnly(sorted[i - 1].startDate))
          .inDays;
      if (gap > 0) gaps.add(gap);
    }
    if (gaps.isEmpty) return defaultCycleLength;
    final avg = gaps.reduce((a, b) => a + b) / gaps.length;
    return (avg.round()).clamp(21, 45);
  }

  int _averagePeriodDuration(List<PeriodRecord> sorted) {
    final lengths = <int>[];
    for (final record in sorted) {
      final end = record.endDate;
      if (end != null && !end.isBefore(record.startDate)) {
        lengths.add(
          _dateOnly(end).difference(_dateOnly(record.startDate)).inDays + 1,
        );
      }
    }
    if (lengths.isEmpty) return defaultPeriodDuration;
    final avg = lengths.reduce((a, b) => a + b) / lengths.length;
    return avg.round().clamp(2, 10);
  }

  /// Removes duplicate start dates and sorts chronologically.
  List<PeriodRecord> _normalize(List<PeriodRecord> records) {
    final byStart = <String, PeriodRecord>{};
    for (final record in records) {
      final key = PeriodDayLog.formatDateKey(record.startDate);
      final existing = byStart[key];
      if (existing == null ||
          (record.endDate != null && existing.endDate == null)) {
        byStart[key] = record;
      }
    }
    final sorted = byStart.values.toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    return sorted;
  }

  List<DailySymptomLog> _flattenDailyLogs(List<PeriodRecord> sorted) {
    final logs = <DailySymptomLog>[];
    final byDate = <DateTime, List<PeriodRecord>>{};
    for (final record in sorted) {
      for (final date in record.periodDates) {
        byDate.putIfAbsent(date, () => []).add(record);
      }
    }

    for (final record in sorted) {
      for (final date in record.periodDates) {
        final dayLog = record.logForDate(date);
        logs.add(DailySymptomLog(
          date: date,
          symptoms: dayLog?.symptoms.isNotEmpty == true
              ? dayLog!.symptoms
              : record.symptoms,
          flowLevel: dayLog?.flowLevel ?? record.flowLevel ?? 'None',
          painScale: dayLog?.painLevel ?? record.painLevel ?? 0,
          mood: dayLog?.moods.isNotEmpty == true
              ? dayLog!.moods.first
              : record.mood ?? 'Neutral',
          moods: dayLog?.moods.isNotEmpty == true
              ? dayLog!.moods
              : record.moods,
          discharge: dayLog?.discharge ?? record.discharge,
          digestion: dayLog?.digestion.isNotEmpty == true
              ? dayLog!.digestion
              : record.digestion,
          otherFactors: dayLog?.otherFactors.isNotEmpty == true
              ? dayLog!.otherFactors
              : record.otherFactors,
        ));
      }
    }

    logs.sort((a, b) => b.date.compareTo(a.date));
    return logs;
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Formats a date as `12 Aug` for compact UI labels.
  static String shortDate(DateTime date) =>
      DateFormat('d MMM').format(date);
}
