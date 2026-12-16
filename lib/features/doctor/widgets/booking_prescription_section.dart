import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/theme/app_colors.dart';
import '../../learn/models/doctor_diet_plan.dart';
import '../../learn/models/doctor_exercise_plan.dart';
import '../../learn/models/doctor_prescription.dart';
import '../../learn/providers/doctor_prescription_provider.dart';
import '../../learn/services/prescription_pdf_service.dart';
import '../../wellness/women_exercise_model.dart';
import '../models/appointment.dart';

/// Displays **Doctor's Prescription & Plans** inside [AppointmentDetailSheet],
/// strictly scoped to `patientId == currentUser.uid`, `bookingId == appointment.id`,
/// and `status == 'issued'`.
class BookingPrescriptionSection extends ConsumerStatefulWidget {
  final Appointment appointment;
  final PrescriptionPdfService pdfService;

  const BookingPrescriptionSection({
    super.key,
    required this.appointment,
    this.pdfService = const PrescriptionPdfService(),
  });

  @override
  ConsumerState<BookingPrescriptionSection> createState() =>
      _BookingPrescriptionSectionState();
}

class _BookingPrescriptionSectionState
    extends ConsumerState<BookingPrescriptionSection> {
  int _selectedIndex = 0;
  bool _pdfBusy = false;

  Future<void> _runPdfAction(Future<void> Function() action) async {
    if (_pdfBusy) return;
    setState(() => _pdfBusy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open prescription PDF. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncRx =
        ref.watch(bookingPrescriptionsProvider(widget.appointment.id));
    final catalog = ref.watch(womenExerciseCatalogProvider).valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Doctor's Prescription & Plans",
          style: GoogleFonts.playfairDisplay(
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 10),
        asyncRx.when(
          loading: () => Shimmer.fromColors(
            baseColor: AppColors.babyPink.withValues(alpha: 0.35),
            highlightColor: AppColors.pureWhite,
            child: Container(
              height: 110,
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          error: (_, _) => _ExpandableCardShell(
            icon: Icons.error_outline_rounded,
            title: 'Could not load prescription',
            subtitle: 'Tap retry to check again',
            initiallyExpanded: true,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton(
                onPressed: () => ref.invalidate(
                  bookingPrescriptionsProvider(widget.appointment.id),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: const Text('Retry'),
              ),
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return Column(
                children: [
                  _ExpandableCardShell(
                    icon: Icons.description_outlined,
                    title: 'Prescription PDF',
                    subtitle: 'No prescription available yet.',
                    initiallyExpanded: true,
                    child: Text(
                      'No prescription available yet.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ExpandableCardShell(
                    icon: Icons.restaurant_menu_rounded,
                    title: "Doctor's Diet Plan",
                    subtitle: 'No diet plan prescribed.',
                    child: Text(
                      'No diet plan prescribed.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ExpandableCardShell(
                    icon: Icons.self_improvement_rounded,
                    title: "Doctor's Exercise Plan",
                    subtitle: 'No exercise plan prescribed.',
                    child: Text(
                      'No exercise plan prescribed.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ),
                ],
              );
            }

            final safeIdx = _selectedIndex.clamp(0, list.length - 1);
            final rx = list[safeIdx];
            final rxDate = rx.prescriptionDate ?? rx.createdAt;
            final rxDateStr = rxDate != null
                ? DateFormat('d MMM y').format(rxDate)
                : 'Date not specified';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (list.length > 1) ...[
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final item = list[i];
                        final d = item.prescriptionDate ?? item.createdAt;
                        final label = d != null
                            ? DateFormat('d MMM').format(d)
                            : 'Rx #${i + 1}';
                        final selected = i == safeIdx;
                        return ChoiceChip(
                          label: Text(label),
                          selected: selected,
                          selectedColor: AppColors.accentPink,
                          labelStyle: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected ? Colors.white : AppColors.textDark,
                          ),
                          onSelected: (_) => setState(() => _selectedIndex = i),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // A. Prescription PDF Card
                _ExpandableCardShell(
                  icon: Icons.description_outlined,
                  title: 'Prescription PDF',
                  subtitle: '${rx.doctorDisplayName} · $rxDateStr',
                  initiallyExpanded: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Issued by ${rx.doctorDisplayName} on $rxDateStr',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      if (rx.diagnosis.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Diagnosis: ${rx.diagnosis}',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _pdfBusy
                                ? null
                                : () => _runPdfAction(
                                      () => widget.pdfService.viewPdf(
                                        context: context,
                                        prescription: rx,
                                        appointment: widget.appointment,
                                      ),
                                    ),
                            icon: const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('View PDF'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentPink,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pdfBusy
                                ? null
                                : () => _runPdfAction(() async {
                                      await widget.pdfService.downloadPdf(
                                        prescription: rx,
                                        appointment: widget.appointment,
                                      );
                                    }),
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: const Text('Download PDF'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.darkGreen,
                              side: const BorderSide(color: AppColors.borderGrey),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pdfBusy
                                ? null
                                : () => _runPdfAction(
                                      () => widget.pdfService.sharePdf(
                                        prescription: rx,
                                        appointment: widget.appointment,
                                      ),
                                    ),
                            icon: const Icon(Icons.share_outlined, size: 16),
                            label: const Text('Share'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.darkGreen,
                              side: const BorderSide(color: AppColors.borderGrey),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // B. Doctor's Diet Plan Card
                _ExpandableCardShell(
                  icon: Icons.restaurant_menu_rounded,
                  title: "Doctor's Diet Plan",
                  subtitle: rx.hasDietPlan
                      ? '${rx.dietPlan.orderedNonEmptyMeals.length} meal sections'
                      : 'No diet plan prescribed.',
                  child: !rx.hasDietPlan
                      ? Text(
                          'No diet plan prescribed.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textMedium,
                          ),
                        )
                      : _DietPlanBody(dietPlan: rx.dietPlan),
                ),
                const SizedBox(height: 10),

                // C. Doctor's Exercise Plan Card
                _ExpandableCardShell(
                  icon: Icons.self_improvement_rounded,
                  title: "Doctor's Exercise Plan",
                  subtitle: rx.hasExercisePlan
                      ? '${rx.exercisePlan.exercises.length} prescribed exercises'
                      : 'No exercise plan prescribed.',
                  child: !rx.hasExercisePlan
                      ? Text(
                          'No exercise plan prescribed.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textMedium,
                          ),
                        )
                      : _ExercisePlanBody(
                          exercisePlan: rx.exercisePlan,
                          catalog: catalog,
                        ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ExpandableCardShell extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final bool initiallyExpanded;

  const _ExpandableCardShell({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.babyPink,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: AppColors.darkGreen),
          ),
          title: Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.textMedium,
            ),
          ),
          children: [child],
        ),
      ),
    );
  }
}

class _DietPlanBody extends StatelessWidget {
  final DoctorDietPlan dietPlan;

  const _DietPlanBody({required this.dietPlan});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (dietPlan.startDate != null || dietPlan.endDate != null) ...[
          Text(
            'Plan: ${dietPlan.startDate ?? '-'} to ${dietPlan.endDate ?? '-'}',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final sec in dietPlan.orderedNonEmptyMeals) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.creamWhite,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sec.mealSection,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 6),
                for (final item in sec.items) ...[
                  Text(
                    item.quantity.isNotEmpty
                        ? '${item.foodName} (${item.quantity})'
                        : item.foodName,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                  if (item.instructions.isNotEmpty)
                    Text(
                      item.instructions,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textMedium,
                      ),
                    ),
                  if (item.alternatives.isNotEmpty)
                    Text(
                      'Alternatives: ${item.alternatives}',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
        ],
        if (dietPlan.restrictions.isNotEmpty) ...[
          Text(
            'Restrictions: ${dietPlan.restrictions.join(', ')}',
            style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textDark),
          ),
          const SizedBox(height: 4),
        ],
        if (dietPlan.foodsToAvoid.isNotEmpty) ...[
          Text(
            'Avoid: ${dietPlan.foodsToAvoid.join(', ')}',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.accentCoral,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (dietPlan.hydrationGuidance.isNotEmpty) ...[
          Text(
            'Hydration: ${dietPlan.hydrationGuidance}',
            style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textDark),
          ),
          const SizedBox(height: 4),
        ],
        if (dietPlan.generalAdvice.isNotEmpty)
          Text(
            'Advice: ${dietPlan.generalAdvice}',
            style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textDark),
          ),
      ],
    );
  }
}

class _ExercisePlanBody extends StatelessWidget {
  final DoctorExercisePlan exercisePlan;
  final WomenExerciseCatalog? catalog;

  const _ExercisePlanBody({
    required this.exercisePlan,
    required this.catalog,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (exercisePlan.startDate != null || exercisePlan.endDate != null) ...[
          Text(
            'Plan: ${exercisePlan.startDate ?? '-'} to ${exercisePlan.endDate ?? '-'}',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final item in exercisePlan.exercises) ...[
          Builder(
            builder: (context) {
              final resolved = ExerciseKeyResolver.resolve(
                item.exerciseKey,
                catalog: catalog,
              );
              final meta = <String>[
                if (item.duration.isNotEmpty) item.duration,
                if (item.sets != null) '${item.sets} sets',
                if (item.repetitions != null) '${item.repetitions} reps',
                if (item.frequency.isNotEmpty) item.frequency,
                if (item.daysPerWeek != null) '${item.daysPerWeek} days/wk',
                if (item.restDays.isNotEmpty)
                  'Rest: ${item.restDays.join(', ')}',
              ];
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.creamWhite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: resolved.hasLottie
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Lottie.asset(
                                resolved.lottieAssetPath!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.self_improvement_rounded,
                                  color: AppColors.accentPink,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.self_improvement_rounded,
                              color: AppColors.accentPink,
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          if (meta.isNotEmpty)
                            Text(
                              meta.join(' · '),
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: AppColors.darkGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (item.instructions.isNotEmpty)
                            Text(
                              item.instructions,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.textMedium,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
        if (exercisePlan.notes.isNotEmpty)
          Text(
            'Notes: ${exercisePlan.notes}',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.textDark,
            ),
          ),
      ],
    );
  }
}
