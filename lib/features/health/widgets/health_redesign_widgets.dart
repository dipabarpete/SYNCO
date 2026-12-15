import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../home/providers/dashboard_provider.dart';
import '../models/ai_insight.dart';
import '../models/health_entries.dart';
import '../services/ai_pattern_service.dart';
import '../services/health_analytics.dart';
import 'health_dashboard_widgets.dart';

/// Data-driven model for a Health Tracker card.
class HealthTrackerModel {
  final String id;
  final HealthTrackerType type;
  final String title;
  final IconData icon;
  final Color color;
  final Color pastelTint;
  final String? value;
  final String status;
  final double? goal;
  final double? progress;

  const HealthTrackerModel({
    required this.id,
    required this.type,
    required this.title,
    required this.icon,
    required this.color,
    required this.pastelTint,
    this.value,
    required this.status,
    this.goal,
    this.progress,
  });
}

/// Scrollable header for the Health screen.
class HealthAppHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onHistoryTap;

  const HealthAppHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onHistoryTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: AppColors.textMedium,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(999),
            elevation: 3,
            shadowColor: AppColors.shadowColor,
            child: InkWell(
              onTap: onHistoryTap,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      size: 16,
                      color: AppColors.darkGreen,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'History',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft pink-to-peach Cycle Overview card with 3 equal-width white mini tiles.
class CycleOverviewCard extends StatelessWidget {
  final CycleState cycle;

  const CycleOverviewCard({super.key, required this.cycle});

  @override
  Widget build(BuildContext context) {
    final nextText = !cycle.hasHistory
        ? '--'
        : cycle.isOverdue
            ? '${cycle.overdueDays}d overdue'
            : cycle.predictedNextPeriod != null
                ? DateFormat('MMM d').format(cycle.predictedNextPeriod!)
                : (cycle.estimatedRangeStart != null &&
                        cycle.estimatedRangeEnd != null)
                    ? '${DateFormat('MMM d').format(cycle.estimatedRangeStart!)}-${DateFormat('MMM d').format(cycle.estimatedRangeEnd!)}'
                    : '--';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFEAF2), Color(0xFFFFF1E2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.water_drop_rounded,
                  size: 17,
                  color: AppColors.accentPink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Cycle Overview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              if (cycle.hasHistory && cycle.currentPhase.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        cycle.currentPhase,
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accentPink,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _CycleMiniTile(
                  label: 'Current Day',
                  value: cycle.hasHistory && cycle.currentDay > 0
                      ? 'Day ${cycle.currentDay}'
                      : '--',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CycleMiniTile(
                  label: 'Cycle Length',
                  value: cycle.hasHistory &&
                          cycle.isCycleLengthKnown &&
                          cycle.totalDays > 0
                      ? '${cycle.totalDays} d'
                      : '--',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CycleMiniTile(
                  label: cycle.isRegular ? 'Next Period' : 'Est. Period',
                  value: nextText,
                ),
              ),
            ],
          ),
          if (!cycle.hasHistory) ...[
            const SizedBox(height: 10),
            Text(
              'Log your period on the Home screen to see cycle predictions.',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CycleMiniTile extends StatelessWidget {
  final String label;
  final String value;

  const _CycleMiniTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: GoogleFonts.playfairDisplay(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact Today Summary card with a 4x2 grid of pastel MiniStatTiles.
class TodaySummaryCardView extends StatelessWidget {
  final DailySnapshot snapshot;
  final double? latestWeight;
  final String weightUnit;
  final ValueChanged<HealthTrackerType> onTileTap;

  const TodaySummaryCardView({
    super.key,
    required this.snapshot,
    this.latestWeight,
    this.weightUnit = 'kg',
    required this.onTileTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('d MMM, y').format(snapshot.date);
    final hasAnyLogged = snapshot.sleep != null ||
        snapshot.water.isNotEmpty ||
        snapshot.steps != null ||
        snapshot.cravings.isNotEmpty ||
        snapshot.wellness != null ||
        snapshot.mealCount > 0 ||
        latestWeight != null;

    final tiles = <({
      HealthTrackerType type,
      IconData icon,
      String value,
      String label,
      Color tint,
      Color iconColor,
    })>[
      (
        type: HealthTrackerType.sleep,
        icon: Icons.bedtime_rounded,
        value: snapshot.sleep == null
            ? '--'
            : '${(snapshot.sleep!.durationMinutes / 60).toStringAsFixed(1)}h',
        label: 'Sleep',
        tint: AppColors.paleGreenCard,
        iconColor: AppColors.darkGreen,
      ),
      (
        type: HealthTrackerType.water,
        icon: Icons.water_drop_rounded,
        value: snapshot.water.isEmpty
            ? '--'
            : '${snapshot.totalWaterCups % 1 == 0 ? snapshot.totalWaterCups.toInt() : snapshot.totalWaterCups.toStringAsFixed(1)}',
        label: 'Water',
        tint: const Color(0xFFEAF3FF),
        iconColor: AppColors.waterColor,
      ),
      (
        type: HealthTrackerType.steps,
        icon: Icons.directions_walk_rounded,
        value: snapshot.steps == null ? '--' : '${snapshot.steps!.count}',
        label: 'Steps',
        tint: const Color(0xFFEAF7EE),
        iconColor: const Color(0xFF3E7D5F),
      ),
      (
        type: HealthTrackerType.sugarCravings,
        icon: Icons.cake_rounded,
        value: snapshot.cravings.isEmpty ? '--' : '${snapshot.cravings.length}',
        label: 'Cravings',
        tint: const Color(0xFFFFEDE9),
        iconColor: AppColors.accentCoral,
      ),
      (
        type: HealthTrackerType.mentalWellness,
        icon: Icons.self_improvement_rounded,
        value: snapshot.wellness == null
            ? '--'
            : '${snapshot.wellness!.stressLevel}/5',
        label: 'Stress',
        tint: const Color(0xFFF3ECFC),
        iconColor: AppColors.softPurple,
      ),
      (
        type: HealthTrackerType.mentalWellness,
        icon: Icons.bolt_rounded,
        value: snapshot.wellness == null
            ? '--'
            : '${snapshot.wellness!.energyLevel}/5',
        label: 'Energy',
        tint: const Color(0xFFFFF8E1),
        iconColor: AppColors.accentOrange,
      ),
      (
        type: HealthTrackerType.food,
        icon: Icons.restaurant_rounded,
        value: snapshot.mealCount == 0 ? '--' : '${snapshot.mealCount}',
        label: 'Meals',
        tint: const Color(0xFFFFF2E6),
        iconColor: AppColors.accentOrange,
      ),
      (
        type: HealthTrackerType.weight,
        icon: Icons.monitor_weight_rounded,
        value: latestWeight == null
            ? '--'
            : '${latestWeight! % 1 == 0 ? latestWeight!.toInt() : latestWeight!.toStringAsFixed(1)}',
        label: 'Weight',
        tint: const Color(0xFFFDEBF1),
        iconColor: AppColors.accentPink,
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                size: 14,
                color: AppColors.darkGreen,
              ),
              const SizedBox(width: 6),
              Text(
                'TODAY',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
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
                  color: AppColors.creamWhite,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  dateStr,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              mainAxisExtent: 82,
            ),
            itemBuilder: (context, index) {
              final t = tiles[index];
              return MiniStatTile(
                icon: t.icon,
                value: t.value,
                label: t.label,
                pastelTint: t.tint,
                iconColor: t.iconColor,
                onTap: () => onTileTap(t.type),
              );
            },
          ),
          if (!hasAnyLogged) ...[
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Nothing logged yet. Tap a tile to start 🌸',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMedium,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact mini stat tile inside TodaySummaryCardView.
class MiniStatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color pastelTint;
  final Color iconColor;
  final VoidCallback onTap;

  const MiniStatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.pastelTint,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          color: pastelTint,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: AppColors.pureWhite,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 14, color: iconColor),
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: AppColors.textMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lavender-pink gradient Kyra AI Insight card with press scale (0.98).
class KyraInsightCard extends StatefulWidget {
  final int patternCount;
  final VoidCallback onTap;

  const KyraInsightCard({
    super.key,
    required this.patternCount,
    required this.onTap,
  });

  @override
  State<KyraInsightCard> createState() => _KyraInsightCardState();
}

class _KyraInsightCardState extends State<KyraInsightCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final statusText = widget.patternCount > 0
        ? 'AI found ${widget.patternCount} important pattern${widget.patternCount == 1 ? '' : 's'}'
        : 'AI found no important patterns yet';

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              colors: [Color(0xFFF3ECFC), Color(0xFFFCE6F0)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 20,
                  color: AppColors.accentPink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kyra AI',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppColors.accentPink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White pill segmented toggle with smooth sliding pink indicator.
class SegmentedToggle extends StatelessWidget {
  final PatternRange range;
  final ValueChanged<PatternRange> onChanged;

  const SegmentedToggle({
    super.key,
    required this.range,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isWeek = range == PatternRange.week;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final halfWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment:
                    isWeek ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  width: halfWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.accentPink,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(PatternRange.week),
                      child: Center(
                        child: Text(
                          'Weekly',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isWeek ? Colors.white : AppColors.textDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(PatternRange.month),
                      child: Center(
                        child: Text(
                          'Monthly',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: !isWeek ? Colors.white : AppColors.textDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Patterns card: compact centered empty state or gentle rounded bar summary.
class PatternsCard extends StatelessWidget {
  final bool hasAnyData;
  final List<AiInsight> insights;
  final VoidCallback onViewAll;
  final ValueChanged<AiInsight> onInsightTap;

  const PatternsCard({
    super.key,
    required this.hasAnyData,
    required this.insights,
    required this.onViewAll,
    required this.onInsightTap,
  });

  @override
  Widget build(BuildContext context) {
    if (insights.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadowColor,
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: AppColors.babyPink,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 22,
                color: AppColors.accentPink,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Your patterns will appear here',
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasAnyData
                  ? 'Keep logging a few more days so Kyra can spot trends.'
                  : 'Log sleep, water, or mood to unlock gentle pattern insights.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textMedium,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < insights.take(2).length; i++) ...[
            AiInsightCard(
              insight: insights[i],
              onViewDetails: () => onInsightTap(insights[i]),
            ),
            if (i < insights.take(2).length - 1) const SizedBox(height: 10),
          ],
          if (insights.length > 2) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: onViewAll,
                child: Text(
                  'View all insights (${insights.length})',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 2-column grid tracker card driven by [HealthTrackerModel].
class TrackerCard extends StatefulWidget {
  final HealthTrackerModel tracker;
  final VoidCallback onTap;

  const TrackerCard({
    super.key,
    required this.tracker,
    required this.onTap,
  });

  @override
  State<TrackerCard> createState() => _TrackerCardState();
}

class _TrackerCardState extends State<TrackerCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.tracker;
    final hasValue = t.value != null && t.value!.trim().isNotEmpty;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.pureWhite,
                t.pastelTint,
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: t.color.withValues(alpha: 0.2),
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: t.pastelTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(t.icon, size: 19, color: t.color),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: t.color.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      '+ Log',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                t.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  hasValue ? t.value! : 'Not logged',
                  maxLines: 1,
                  style: hasValue
                      ? GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGreen,
                        )
                      : GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMedium,
                        ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                t.status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textMedium,
                ),
              ),
              if (t.progress != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: t.progress!.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: AppColors.pureWhite,
                    valueColor: AlwaysStoppedAnimation<Color>(t.color),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Serif section header with subtitle for Health sections.
class HealthSectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const HealthSectionTitle({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.playfairDisplay(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            color: AppColors.textMedium,
          ),
        ),
      ],
    );
  }
}

/// Calm privacy note card at the bottom of Health.
class PrivacyNote extends StatelessWidget {
  const PrivacyNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.shield_outlined,
            size: 18,
            color: AppColors.darkGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your health data stays private to you. Patterns are educational only — never a medical diagnosis.',
              style: GoogleFonts.inter(
                fontSize: 12,
                height: 1.45,
                color: AppColors.textMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
