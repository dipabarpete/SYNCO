import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../home/providers/dashboard_provider.dart';
import 'models/ai_insight.dart';
import 'models/health_entries.dart';
import 'providers/health_data_provider.dart';
import 'screens/ai_insights_screen.dart';
import 'screens/health_history_screen.dart';
import 'services/ai_pattern_service.dart';
import 'services/health_analytics.dart';
import 'widgets/food_tracker_sheet.dart';
import 'widgets/health_dashboard_widgets.dart';
import 'widgets/health_redesign_widgets.dart';
import 'widgets/sleep_tracker_sheet.dart';
import 'widgets/steps_tracker_sheet.dart';
import 'widgets/sugar_tracker_sheet.dart';
import 'widgets/supplement_tracker_sheet.dart';
import 'widgets/water_tracker_sheet.dart';
import 'widgets/weight_tracker_sheet.dart';
import 'widgets/wellness_tracker_sheet.dart';

/// SYNCO Health module dashboard.
class HealthTrackingScreen extends ConsumerStatefulWidget {
  const HealthTrackingScreen({super.key});

  @override
  ConsumerState<HealthTrackingScreen> createState() =>
      _HealthTrackingScreenState();
}

class _HealthTrackingScreenState extends ConsumerState<HealthTrackingScreen> {
  PatternRange _range = PatternRange.week;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(healthDataProvider.notifier).loadAll();
    });
  }

  Future<void> _refresh() async {
    await ref.read(healthDataProvider.notifier).loadAll();
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const HealthHistoryScreen()),
    );
  }

  void _openAllInsights() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const AiInsightsScreen()),
    );
  }

  void _showInsightDetails(AiInsight insight) {
    showAiInsightDetails(context, insight);
  }

  Future<void> _openTracker(HealthTrackerType type) async {
    final data = ref.read(healthDataProvider);
    final today = DateTime.now();

    switch (type) {
      case HealthTrackerType.sleep:
        final existing = data.sleepOn(today).firstOrNull;
        await SleepSheet.show(context, entry: existing);
      case HealthTrackerType.water:
        await WaterSheet.show(context);
      case HealthTrackerType.steps:
        final existing = data.steps
            .where((e) => HealthDataState.sameDay(e.date, today))
            .firstOrNull;
        await StepsSheet.show(context, entry: existing);
      case HealthTrackerType.sugarCravings:
        await SugarCravingSheet.show(context);
      case HealthTrackerType.supplements:
        await SupplementSheet.show(context);
      case HealthTrackerType.mentalWellness:
        final existing = data.wellness
            .where((e) => HealthDataState.sameDay(e.date, today))
            .firstOrNull;
        await WellnessSheet.show(context, entry: existing);
      case HealthTrackerType.food:
        await FoodSheet.show(context);
      case HealthTrackerType.weight:
        await WeightSheet.show(context);
    }
  }

  List<HealthTrackerModel> _buildTrackerModels(
    DailySnapshot today,
    HealthDataState data,
  ) {
    final sleepMins = today.sleep?.durationMinutes;
    final waterCups = today.totalWaterCups;
    final stepsCount = today.steps?.count;

    return [
      HealthTrackerModel(
        id: 'sleep',
        type: HealthTrackerType.sleep,
        title: 'Sleep',
        icon: Icons.bedtime_rounded,
        color: AppColors.darkGreen,
        pastelTint: AppColors.paleGreenCard,
        value: sleepMins == null ? null : formatDurationMinutes(sleepMins),
        status: today.sleep == null ? 'Goal: 8h' : today.sleep!.quality,
        goal: 480,
        progress: sleepMins == null ? null : sleepMins / 480.0,
      ),
      HealthTrackerModel(
        id: 'water',
        type: HealthTrackerType.water,
        title: 'Water Intake',
        icon: Icons.water_drop_rounded,
        color: AppColors.accentPink,
        pastelTint: AppColors.babyPink,
        value: today.water.isEmpty ? null : '${_cupsLabel(waterCups)} cups',
        status: today.water.isEmpty
            ? 'Goal: 8 glasses'
            : (today.water.last.hydrationLevel.isEmpty
                  ? 'Logged'
                  : today.water.last.hydrationLevel),
        goal: 8,
        progress: today.water.isEmpty ? null : waterCups / 8.0,
      ),
      HealthTrackerModel(
        id: 'steps',
        type: HealthTrackerType.steps,
        title: 'Step Count',
        icon: Icons.directions_walk_rounded,
        color: AppColors.accentOlive,
        pastelTint: AppColors.paleGreenCard,
        value: stepsCount == null ? null : _thousands(stepsCount),
        status: stepsCount == null ? 'Goal: 8,000 steps' : 'Steps today',
        goal: 8000,
        progress: stepsCount == null ? null : stepsCount / 8000.0,
      ),
      HealthTrackerModel(
        id: 'cravings',
        type: HealthTrackerType.sugarCravings,
        title: 'Sugar Cravings',
        icon: Icons.cake_rounded,
        color: AppColors.accentCoral,
        pastelTint: AppColors.creamWhite,
        value: today.cravings.isEmpty ? null : today.cravings.last.craving,
        status: today.cravings.isEmpty
            ? 'Goal: Mindful'
            : '${today.cravings.last.level} · ${today.cravings.length} today',
      ),
      HealthTrackerModel(
        id: 'supplements',
        type: HealthTrackerType.supplements,
        title: 'Supplements',
        icon: Icons.medication_rounded,
        color: AppColors.accentOrange,
        pastelTint: AppColors.creamWhite,
        value: today.supplements.isEmpty ? null : today.supplements.first.name,
        status: today.supplements.isEmpty
            ? 'Daily dose'
            : today.supplements.length > 1
            ? '+${today.supplements.length - 1} more'
            : '1 today',
      ),
      HealthTrackerModel(
        id: 'wellness',
        type: HealthTrackerType.mentalWellness,
        title: 'Mental Wellness',
        icon: Icons.self_improvement_rounded,
        color: AppColors.darkGreen,
        pastelTint: AppColors.paleGreenCard,
        value: today.wellness?.mood,
        status: today.wellness == null
            ? 'Stress & energy'
            : 'Stress ${today.wellness!.stressLevel}/5 · Energy ${today.wellness!.energyLevel}/5',
      ),
      HealthTrackerModel(
        id: 'food',
        type: HealthTrackerType.food,
        title: 'Meals',
        icon: Icons.restaurant_rounded,
        color: AppColors.accentOrange,
        pastelTint: AppColors.creamWhite,
        value: today.mealCount == 0
            ? null
            : '${today.mealCount} ${today.mealCount == 1 ? 'meal' : 'meals'}',
        status: today.mealCount == 0
            ? 'Goal: 3 balanced'
            : (today.meals.last.mealType.isNotEmpty
                  ? today.meals.last.mealType
                  : 'Logged today'),
      ),
      HealthTrackerModel(
        id: 'weight',
        type: HealthTrackerType.weight,
        title: 'Weight',
        icon: Icons.monitor_weight_rounded,
        color: AppColors.accentPink,
        pastelTint: AppColors.babyPink,
        value: data.weight.firstOrNull == null
            ? null
            : _weightLabel(data.weight.first.weight, data.weight.first.unit),
        status: data.weight.firstOrNull == null
            ? 'Optional check-in'
            : 'Latest · ${data.weight.first.date.day} ${_monthName(data.weight.first.date)}',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(healthDataProvider);
    final cycle = ref.watch(cycleProvider);
    final weeklyInsights = ref.watch(aiWeeklyInsightsProvider);
    final monthlyInsights = ref.watch(aiMonthlyInsightsProvider);
    final insights = _range == PatternRange.week
        ? weeklyInsights
        : monthlyInsights;
    final now = DateTime.now();
    final today = HealthAnalytics.daily(all: data.allEntries, date: now);
    final dataDays = HealthAnalytics.dataDaysLastDays(
      data.allEntries,
      now,
      days: 30,
    );
    final trackers = _buildTrackerModels(today, data);
    final loggedCount = trackers
        .where((t) => t.value != null && t.value!.trim().isNotEmpty)
        .length;
    final dateChipText = DateFormat('d MMM, y').format(now);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: SyncoFloralBackground(
        customFlowers: const [
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
            bottom: 120,
            left: -26,
            size: 74,
            opacity: 0.42,
          ),
        ],
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: data.isLoading && data.allEntries.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accentPink,
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _refresh,
                    color: AppColors.accentPink,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(bottom: 120 + bottomPadding),
                      children: [
                        // 1. Header
                        HealthAppHeader(
                          title: 'Health',
                          subtitle:
                              'Gentle daily tracking for your cycle & wellbeing',
                          onHistoryTap: _openHistory,
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),

                              // 2. Cycle Overview
                              _HealthSectionFade(
                                delayMs: 0,
                                child: CycleOverviewCard(cycle: cycle),
                              ),
                              const SizedBox(height: 24),

                              // 3. Unified Today Section (Header + Progress + 2-col Grid)
                              Row(
                                children: [
                                  Text(
                                    'Today',
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkGreen,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.pureWhite,
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: AppColors.shadowColor,
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      dateChipText,
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: trackers.isEmpty
                                            ? 0
                                            : loggedCount / trackers.length,
                                        minHeight: 6,
                                        backgroundColor: AppColors.pureWhite
                                            .withValues(alpha: 0.8),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                              AppColors.accentPink,
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$loggedCount of ${trackers.length} logged',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textMedium,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildTrackerGrid(trackers),
                              const SizedBox(height: 24),

                              // 4. Kyra Insights Strip
                              _HealthSectionFade(
                                delayMs: 80,
                                child: KyraInsightCard(
                                  patternCount: insights.length,
                                  onTap: _openAllInsights,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // 5. Patterns (Weekly/Monthly + Chart or Compact Empty State)
                              Text(
                                'Patterns',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SegmentedToggle(
                                range: _range,
                                onChanged: (r) => setState(() => _range = r),
                              ),
                              const SizedBox(height: 12),
                              if (data.errorMessage != null) ...[
                                _buildErrorBanner(data.errorMessage!),
                                const SizedBox(height: 12),
                              ],
                              _HealthSectionFade(
                                delayMs: 140,
                                child: PatternsCard(
                                  hasAnyData: dataDays > 0,
                                  insights: insights,
                                  onViewAll: _openAllInsights,
                                  onInsightTap: _showInsightDetails,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Privacy Note
                              const PrivacyNote(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentCoral.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: AppColors.accentCoral,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerGrid(List<HealthTrackerModel> trackers) {
    const spacing = 12.0;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final itemHeight = (116.0 * textScale.clamp(1.0, 1.25)).toDouble();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
        mainAxisExtent: itemHeight,
      ),
      itemCount: trackers.length,
      itemBuilder: (context, index) {
        final t = trackers[index];
        return _HealthSectionFade(
          delayMs: 30 * index,
          child: TrackerCard(tracker: t, onTap: () => _openTracker(t.type)),
        );
      },
    );
  }

  static String _cupsLabel(double cups) =>
      cups % 1 == 0 ? cups.toInt().toString() : cups.toStringAsFixed(1);

  static String _weightLabel(double weight, String unit) =>
      '${weight % 1 == 0 ? weight.toInt() : weight} $unit';

  static String _thousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String _monthName(DateTime d) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][d.month - 1];
}

class _HealthSectionFade extends StatelessWidget {
  final int delayMs;
  final Widget child;

  const _HealthSectionFade({required this.delayMs, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 8),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
