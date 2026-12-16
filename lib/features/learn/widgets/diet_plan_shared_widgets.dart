import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';

/// Formats a [DateTime] or ISO/string date into `16 Dec 2026` format.
String formatDietDisplayDate(dynamic raw, {String fallback = 'Not specified'}) {
  if (raw == null) return fallback;
  if (raw is DateTime) {
    return DateFormat('d MMM y').format(raw);
  }
  final text = raw.toString().trim();
  if (text.isEmpty) return fallback;
  final parsed = DateTime.tryParse(text);
  if (parsed != null) {
    return DateFormat('d MMM y').format(parsed);
  }
  return text;
}

/// Top header for both Doctor's Diet Plan and Your Report Plan screens.
class DietPlanHeader extends StatelessWidget {
  final String title;
  final String sourceLabel;
  final bool isDoctorSource;
  final VoidCallback? onBack;
  final VoidCallback? onRefresh;

  const DietPlanHeader({
    super.key,
    required this.title,
    required this.sourceLabel,
    this.isDoctorSource = false,
    this.onBack,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final badgeBg = isDoctorSource
        ? AppColors.babyPink.withValues(alpha: 0.72)
        : AppColors.paleGreenCard;
    final badgeFg =
        isDoctorSource ? AppColors.accentPink : AppColors.darkGreen;
    final badgeBorder = isDoctorSource
        ? AppColors.accentPink.withValues(alpha: 0.35)
        : AppColors.darkGreen.withValues(alpha: 0.20);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _CircleIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                tooltip: 'Back',
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSerifDisplay(
                    fontSize: 23,
                    color: AppColors.darkGreen,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                  ),
                ),
              ),
              if (onRefresh != null) ...[
                const SizedBox(width: 8),
                _CircleIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onTap: onRefresh!,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 52),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: badgeBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isDoctorSource
                        ? Icons.verified_user_rounded
                        : Icons.assignment_turned_in_rounded,
                    size: 14,
                    color: badgeFg,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      sourceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pureWhite,
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.borderGrey.withValues(alpha: 0.5),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowColor.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 18,
            color: AppColors.darkGreen,
            semanticLabel: tooltip,
          ),
        ),
      ),
    );
  }
}

/// Summary card for Doctor's Diet Plan showing doctor name, diagnosis,
/// formatted issue date, and optional active date range.
class PrescriptionSummaryCard extends StatelessWidget {
  final String doctorName;
  final String diagnosis;
  final String issuedDateText;
  final String? durationText;
  final String statusLabel;

  const PrescriptionSummaryCard({
    super.key,
    required this.doctorName,
    required this.diagnosis,
    required this.issuedDateText,
    this.durationText,
    this.statusLabel = 'Issued',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.accentPink.withValues(alpha: 0.24),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowColor.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.babyPink.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.medical_services_rounded,
                  color: AppColors.accentPink,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctorName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.dmSerifDisplay(
                        fontSize: 19,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Issued $issuedDateText',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.paleGreenCard,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  statusLabel,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          if (diagnosis.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.creamWhite.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Diagnosis',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMedium,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    diagnosis,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (durationText != null && durationText!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.date_range_rounded,
                  size: 15,
                  color: AppColors.textMedium,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    durationText!,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textMedium,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Calm, clean alert card for report warnings, holds, or doctor follow-up notices.
class ReportWarningCard extends StatelessWidget {
  final String title;
  final String message;
  final bool isCritical;
  final IconData icon;

  const ReportWarningCard({
    super.key,
    required this.title,
    required this.message,
    this.isCritical = false,
    this.icon = Icons.info_outline_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isCritical ? AppColors.accentCoral : AppColors.accentOrange;
    final bg = accent.withValues(alpha: 0.10);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: GoogleFonts.inter(
                    fontSize: 12.8,
                    color: AppColors.textDark.withValues(alpha: 0.85),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Meal section card grouping a meal title (e.g. Breakfast, Lunch) and its items.
class MealSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final List<Widget> children;

  const MealSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.accentColor = AppColors.accentPink,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.borderGrey.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowColor.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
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
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.dmSerifDisplay(
                    fontSize: 17,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

/// Clean food item row with optional quantity pill, instructions, and alternatives.
class FoodItemRow extends StatelessWidget {
  final String foodName;
  final String? quantity;
  final String? instructions;
  final String? alternatives;
  final bool showDivider;

  const FoodItemRow({
    super.key,
    required this.foodName,
    this.quantity,
    this.instructions,
    this.alternatives,
    this.showDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasQuantity = quantity != null && quantity!.trim().isNotEmpty;
    final hasInstructions =
        instructions != null && instructions!.trim().isNotEmpty;
    final hasAlternatives =
        alternatives != null && alternatives!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: AppColors.accentPink,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                foodName,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                  height: 1.35,
                ),
              ),
            ),
            if (hasQuantity) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.creamWhite.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    quantity!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (hasInstructions) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 17),
            child: Text(
              instructions!.trim(),
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textMedium,
                height: 1.4,
              ),
            ),
          ),
        ],
        if (hasAlternatives) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 17),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.paleGreenCard,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Alt: ${alternatives!.trim()}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.darkGreen,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
        if (showDivider) ...[
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: AppColors.borderGrey.withValues(alpha: 0.35),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// Card for dietary restrictions, foods to avoid, hydration, or general advice.
class DietaryInformationCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final List<String> tags;
  final String? bodyText;

  const DietaryInformationCard({
    super.key,
    required this.title,
    required this.icon,
    this.accentColor = AppColors.darkGreen,
    this.tags = const [],
    this.bodyText,
  });

  @override
  Widget build(BuildContext context) {
    final cleanTags = tags.where((t) => t.trim().isNotEmpty).toList();
    final hasBody = bodyText != null && bodyText!.trim().isNotEmpty;
    if (cleanTags.isEmpty && !hasBody) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.18),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowColor.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.dmSerifDisplay(
                    fontSize: 16.5,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          if (cleanTags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: cleanTags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        tag.trim(),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (hasBody) ...[
            const SizedBox(height: 10),
            Text(
              bodyText!.trim(),
              style: GoogleFonts.inter(
                fontSize: 13.2,
                color: AppColors.textDark.withValues(alpha: 0.88),
                height: 1.48,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Interactive horizontal Mon–Sun pill selector for weekly diet plans.
class WeeklyDaySelector extends StatelessWidget {
  final List<String> days;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const WeeklyDaySelector({
    super.key,
    required this.days,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final isSelected = index == selectedIndex;
          final rawLabel = days[index].trim();
          final shortLabel =
              rawLabel.length > 3 ? rawLabel.substring(0, 3) : rawLabel;

          return InkWell(
            onTap: () => onSelect(index),
            borderRadius: BorderRadius.circular(22),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.accentPink : AppColors.pureWhite,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isSelected
                      ? AppColors.accentPink
                      : AppColors.borderGrey.withValues(alpha: 0.45),
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.accentPink.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Text(
                  shortLabel,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color:
                        isSelected ? AppColors.pureWhite : AppColors.darkGreen,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
