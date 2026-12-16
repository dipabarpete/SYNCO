import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../wellness/women_exercise_detail_screen.dart';
import '../../wellness/women_exercise_model.dart';
import '../models/doctor_diet_plan.dart';
import '../models/doctor_exercise_plan.dart';
import '../models/doctor_prescription.dart';
import '../providers/doctor_prescription_provider.dart';
import '../widgets/diet_plan_shared_widgets.dart';

/// Displays a doctor-prescribed diet plan (`prescription.dietPlan`).
class DoctorDietPlanScreen extends ConsumerWidget {
  final DoctorPrescription? initialPrescription;

  const DoctorDietPlanScreen({super.key, this.initialPrescription});

  IconData _mealIcon(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('breakfast')) return Icons.wb_sunny_outlined;
    if (lower.contains('lunch')) return Icons.restaurant_outlined;
    if (lower.contains('snack')) return Icons.local_cafe_outlined;
    if (lower.contains('dinner')) return Icons.nights_stay_outlined;
    return Icons.dining_outlined;
  }

  Color _mealAccent(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('breakfast')) return AppColors.accentOrange;
    if (lower.contains('lunch')) return AppColors.darkGreen;
    if (lower.contains('snack')) return AppColors.accentPink;
    if (lower.contains('dinner')) return AppColors.accentOlive;
    return AppColors.accentPink;
  }

  String? _buildDurationText(String? startDate, String? endDate) {
    final s = formatDietDisplayDate(startDate, fallback: '');
    final e = formatDietDisplayDate(endDate, fallback: '');
    if (s.isNotEmpty && e.isNotEmpty) return '$s – $e';
    if (s.isNotEmpty) return 'Starts $s';
    if (e.isNotEmpty) return 'Until $e';
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescription =
        initialPrescription ?? ref.watch(latestDoctorDietPrescriptionProvider);

    return SyncoFloralBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              DietPlanHeader(
                title: "Doctor's Diet Plan",
                sourceLabel: 'Doctor Prescribed',
                isDoctorSource: true,
                onRefresh: initialPrescription == null
                    ? () => ref.invalidate(doctorPrescriptionsProvider)
                    : null,
              ),
              Expanded(
                child: prescription == null || !prescription.hasDietPlan
                    ? const _EmptyPrescriptionView(
                        title: 'No Doctor Diet Plan Yet',
                        subtitle:
                            'When your doctor issues a personalized diet plan, it will appear here.',
                      )
                    : RefreshIndicator(
                        onRefresh: () async =>
                            ref.refresh(doctorPrescriptionsProvider.future),
                        color: AppColors.accentPink,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          children: [
                            PrescriptionSummaryCard(
                              doctorName: prescription.doctorDisplayName,
                              diagnosis: prescription.diagnosis,
                              issuedDateText: formatDietDisplayDate(
                                prescription.prescriptionDate ??
                                    prescription.createdAt,
                              ),
                              durationText: _buildDurationText(
                                prescription.dietPlan.startDate,
                                prescription.dietPlan.endDate,
                              ),
                            ),
                            const SizedBox(height: 16),
                            for (final section
                                in prescription.dietPlan.orderedNonEmptyMeals)
                              MealSectionCard(
                                title: section.mealSection,
                                icon: _mealIcon(section.mealSection),
                                accentColor: _mealAccent(section.mealSection),
                                children: [
                                  for (int i = 0;
                                      i < section.items.length;
                                      i++)
                                    FoodItemRow(
                                      foodName: section.items[i].foodName,
                                      quantity: section.items[i].quantity,
                                      instructions:
                                          section.items[i].instructions,
                                      alternatives:
                                          section.items[i].alternatives,
                                      showDivider:
                                          i < section.items.length - 1,
                                    ),
                                ],
                              ),
                            if (prescription.dietPlan.restrictions.isNotEmpty)
                              DietaryInformationCard(
                                title: 'Dietary Restrictions',
                                icon: Icons.verified_outlined,
                                accentColor: AppColors.darkGreen,
                                tags: prescription.dietPlan.restrictions,
                              ),
                            if (prescription.dietPlan.foodsToAvoid.isNotEmpty)
                              DietaryInformationCard(
                                title: 'Foods to Avoid',
                                icon: Icons.no_food_outlined,
                                accentColor: AppColors.accentCoral,
                                tags: prescription.dietPlan.foodsToAvoid,
                              ),
                            if (prescription
                                .dietPlan.hydrationGuidance.isNotEmpty)
                              DietaryInformationCard(
                                title: 'Hydration Guidance',
                                icon: Icons.water_drop_outlined,
                                accentColor: AppColors.accentOrange,
                                bodyText:
                                    prescription.dietPlan.hydrationGuidance,
                              ),
                            if (prescription.dietPlan.generalAdvice.isNotEmpty)
                              DietaryInformationCard(
                                title: 'General Advice',
                                icon: Icons.medical_information_outlined,
                                accentColor: AppColors.accentPink,
                                bodyText: prescription.dietPlan.generalAdvice,
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Displays a doctor-prescribed exercise plan (`prescription.exercisePlan`)
/// with mapped local Lottie animations and graceful fallback.
class DoctorExercisePlanScreen extends ConsumerWidget {
  final DoctorPrescription? initialPrescription;

  const DoctorExercisePlanScreen({super.key, this.initialPrescription});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescription = initialPrescription ??
        ref.watch(latestDoctorExercisePrescriptionProvider);
    final catalog = ref.watch(womenExerciseCatalogProvider).valueOrNull;

    return SyncoFloralBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(
            "Doctor's Exercise Plan",
            style: GoogleFonts.playfairDisplay(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => ref.invalidate(doctorPrescriptionsProvider),
              icon: const Icon(Icons.refresh_rounded, color: AppColors.darkGreen),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: prescription == null || !prescription.hasExercisePlan
              ? const _EmptyPrescriptionView(
                  title: 'No Doctor Exercise Plan Yet',
                  subtitle:
                      'When your doctor issues a movement plan, your exercises and animations will appear here.',
                )
              : RefreshIndicator(
                  onRefresh: () async =>
                      ref.refresh(doctorPrescriptionsProvider.future),
                  color: AppColors.accentPink,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      _PrescriptionHeaderBanner(
                        prescription: prescription,
                        startDate: prescription.exercisePlan.startDate,
                        endDate: prescription.exercisePlan.endDate,
                      ),
                      const SizedBox(height: 16),
                      if (prescription.exercisePlan.notes.isNotEmpty) ...[
                        _AdviceBoxCard(
                          title: "Doctor's Notes",
                          icon: Icons.notes_rounded,
                          body: prescription.exercisePlan.notes,
                        ),
                        const SizedBox(height: 14),
                      ],
                      for (final item
                          in prescription.exercisePlan.exercises) ...[
                        _PrescribedExerciseCard(
                          item: item,
                          catalog: catalog,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Lists all issued prescriptions sorted newest first.
class PrescriptionHistoryScreen extends ConsumerWidget {
  const PrescriptionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(doctorPrescriptionsProvider);

    return SyncoFloralBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(
            'Prescription History',
            style: GoogleFonts.playfairDisplay(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: asyncList.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.accentPink),
            ),
            error: (_, _) => Center(
              child: ElevatedButton(
                onPressed: () => ref.invalidate(doctorPrescriptionsProvider),
                child: const Text('Retry'),
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return const _EmptyPrescriptionView(
                  title: 'No Issued Prescriptions',
                  subtitle:
                      'Issued prescriptions from your doctor consultations will appear here.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final p = list[index];
                  final date = p.prescriptionDate ?? p.createdAt;
                  final dateLabel = date != null
                      ? DateFormat('d MMM y').format(date)
                      : 'Date not specified';

                  return Container(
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
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.doctorDisplayName,
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                            ),
                            Text(
                              dateLabel,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMedium,
                              ),
                            ),
                          ],
                        ),
                        if (p.diagnosis.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            p.diagnosis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (p.hasDietPlan)
                              OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => DoctorDietPlanScreen(
                                      initialPrescription: p,
                                    ),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.restaurant_menu_rounded,
                                  size: 16,
                                ),
                                label: const Text('Diet Plan'),
                              ),
                            if (p.hasExercisePlan)
                              OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => DoctorExercisePlanScreen(
                                      initialPrescription: p,
                                    ),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.self_improvement_rounded,
                                  size: 16,
                                ),
                                label: const Text('Exercise Plan'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PrescriptionHeaderBanner extends StatelessWidget {
  final DoctorPrescription prescription;
  final String? startDate;
  final String? endDate;

  const _PrescriptionHeaderBanner({
    required this.prescription,
    this.startDate,
    this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    final rxDate = prescription.prescriptionDate ?? prescription.createdAt;
    final rxDateStr = rxDate != null ? DateFormat('d MMM y').format(rxDate) : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFEAF2), Color(0xFFFFF1E2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Prescribed by ${prescription.doctorDisplayName}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          if (prescription.diagnosis.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Diagnosis: ${prescription.diagnosis}',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              if (rxDateStr != null) _MetaChip('Issued: $rxDateStr'),
              if (startDate != null) _MetaChip('Start: $startDate'),
              if (endDate != null) _MetaChip('End: $endDate'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final String text;
  const _MetaChip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textMedium,
        ),
      ),
    );
  }
}

class _MealSectionCard extends StatelessWidget {
  final DoctorDietMealSection section;

  const _MealSectionCard({required this.section});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.babyPink,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              section.mealSection,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < section.items.length; i++) ...[
            if (i > 0) const Divider(height: 16),
            _MealItemTile(item: section.items[i]),
          ],
        ],
      ),
    );
  }
}

class _MealItemTile extends StatelessWidget {
  final DoctorDietMealItem item;
  const _MealItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.foodName,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
            ),
            if (item.quantity.isNotEmpty)
              Text(
                item.quantity,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accentPink,
                ),
              ),
          ],
        ),
        if (item.instructions.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            item.instructions,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.textMedium,
            ),
          ),
        ],
        if (item.alternatives.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            'Alternative: ${item.alternatives}',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.darkGreen,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _TagGroupCard extends StatelessWidget {
  final String title;
  final List<String> tags;
  final Color chipBg;
  final Color chipFg;

  const _TagGroupCard({
    required this.title,
    required this.tags,
    required this.chipBg,
    required this.chipFg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags
                .map(
                  (t) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      t,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: chipFg,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _AdviceBoxCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String body;

  const _AdviceBoxCard({
    required this.title,
    required this.icon,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.darkGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textDark,
                    height: 1.4,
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

class _PrescribedExerciseCard extends StatelessWidget {
  final DoctorExerciseItem item;
  final WomenExerciseCatalog? catalog;

  const _PrescribedExerciseCard({
    required this.item,
    required this.catalog,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = ExerciseKeyResolver.resolve(
      item.exerciseKey,
      catalog: catalog,
    );

    final chips = <String>[
      if (item.duration.isNotEmpty) item.duration,
      if (item.sets != null) '${item.sets} sets',
      if (item.repetitions != null) '${item.repetitions} reps',
      if (item.frequency.isNotEmpty) item.frequency,
      if (item.daysPerWeek != null) '${item.daysPerWeek} days/wk',
      if (item.restDays.isNotEmpty) 'Rest: ${item.restDays.join(', ')}',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.babyPink.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: resolved.hasLottie
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Lottie.asset(
                          resolved.lottieAssetPath!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.self_improvement_rounded,
                            color: AppColors.accentPink,
                            size: 28,
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.self_improvement_rounded,
                        color: AppColors.accentPink,
                        size: 28,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    if (!resolved.hasLottie)
                      Text(
                        'Guided routine',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: AppColors.textLight,
                        ),
                      ),
                  ],
                ),
              ),
              if (resolved.catalogExercise != null)
                IconButton(
                  tooltip: 'Open guided timer',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => WomenExerciseDetailScreen(
                          exercise: resolved.catalogExercise!,
                          heroTag: 'rx_ex_${item.exerciseKey}',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: AppColors.accentPink,
                    size: 30,
                  ),
                ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: chips.map(_MetaChip.new).toList(),
            ),
          ],
          if (item.instructions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              item.instructions,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textDark,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyPrescriptionView extends StatelessWidget {
  final String title;
  final String subtitle;

  const _EmptyPrescriptionView({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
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
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.medical_services_outlined,
                size: 40,
                color: AppColors.accentPink,
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
