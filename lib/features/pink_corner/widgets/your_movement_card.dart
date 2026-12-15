import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../providers/exercise_provider.dart';
import 'learn_ui_widgets.dart';

/// Reusable "Your Movement" card widget powered by [exerciseProgressProvider].
class YourMovementCard extends ConsumerWidget {
  final VoidCallback? onLogActivity;

  const YourMovementCard({super.key, this.onLogActivity});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(exerciseProgressProvider);
    final streak = progress.streak;
    final hasAnyData = streak.current > 0 || progress.sessionCount > 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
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
              const Icon(
                Icons.insights_rounded,
                size: 18,
                color: AppColors.accentPink,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your movement',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              if (onLogActivity != null)
                GestureDetector(
                  onTap: onLogActivity,
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.babyPink,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+ Log',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.creamWhite,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'This week',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  icon: Icons.local_fire_department_rounded,
                  label: 'Streak',
                  value: '${streak.current}',
                  backgroundColor: const Color(0xFFFFF4E8),
                  iconColor: AppColors.accentOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.self_improvement_rounded,
                  label: 'Sessions',
                  value: '${progress.sessionCount}',
                  backgroundColor: const Color(0xFFF4EFFB),
                  iconColor: AppColors.accentPink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.timer_outlined,
                  label: 'Minutes',
                  value: '${progress.totalMinutes}',
                  backgroundColor: AppColors.paleGreenCard,
                  iconColor: AppColors.darkGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          WeeklyBarChart(sessions: progress.sessions),
          const SizedBox(height: 12),
          Text(
            hasAnyData
                ? 'Nice work, consistency matters more than perfection 🌷'
                : 'Start your first session today',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.4,
              fontWeight: FontWeight.w500,
              color: AppColors.textMedium,
            ),
          ),
        ],
      ),
    );
  }
}
