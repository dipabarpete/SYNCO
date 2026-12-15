import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/cycle_data.dart';
import '../../providers/app_providers.dart';
import '../auth/providers/auth_provider.dart';
import '../kyra/lab_report_screen.dart';
import '../onboarding/providers/onboarding_provider.dart';
import '../wellness/wellness_shared_widgets.dart';
import '../wellness/women_exercise_detail_screen.dart';
import '../wellness/women_exercise_model.dart';
import 'data/report_learn_plan_content.dart';

class ReportLearnPlanScreen extends ConsumerStatefulWidget {
  final WomenExerciseRepository? exerciseRepository;

  const ReportLearnPlanScreen({super.key, this.exerciseRepository});

  @override
  ConsumerState<ReportLearnPlanScreen> createState() =>
      _ReportLearnPlanScreenState();
}

class _ReportLearnPlanScreenState extends ConsumerState<ReportLearnPlanScreen> {
  late final WomenExerciseRepository _exerciseRepository;
  WomenExerciseCatalog? _exerciseCatalog;

  @override
  void initState() {
    super.initState();
    _exerciseRepository =
        widget.exerciseRepository ?? WomenExerciseRepository();
    _loadExercises();
  }

  Future<void> _loadExercises() async {
    final catalog = await _exerciseRepository.loadCatalog();
    if (!mounted) return;
    setState(() => _exerciseCatalog = catalog);
  }

  bool get _isUnder18 {
    final profile = ref.read(authNotifierProvider).userProfile;
    if (profile != null && profile.age < 18) return true;
    final ageRange = ref.read(onboardingProvider).ageRange ?? '';
    return ageRange.toLowerCase().contains('under 18');
  }

  void _openExerciseDetail(WomenExercise exercise, String heroTag) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WomenExerciseDetailScreen(
          exercise: exercise,
          heroTag: heroTag,
          decorationAssetPath: _exerciseCatalog?.decorationAssetPath,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reportsAsync = ref.watch(confirmedReportsProvider);
    final periodRecords = ref.watch(periodLogsProvider).records;
    final currentPhase = periodRecords.isNotEmpty
        ? ref.watch(cycleDataProvider).currentPhase
        : null;
    final bottomSafePadding = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Consistent 64 px Header
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppColors.creamWhite.withValues(alpha: 0.9),
                    border: Border(
                      bottom: BorderSide(
                        color: AppColors.borderGrey.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 20,
                          color: AppColors.textDark,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Your Report Plan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.w700,
                            fontSize: 21,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Content
                Expanded(
                  child: reportsAsync.when(
                    loading: () => const SyncoStateView(
                      isLoading: true,
                      title: 'Loading your plan',
                      subtitle: 'Checking your confirmed report...',
                    ),
                    error: (_, _) => const SyncoStateView(
                      icon: Icons.error_outline_rounded,
                      title: 'Could not load report',
                      subtitle:
                          'Unable to load your confirmed report right now.',
                    ),
                    data: (reports) {
                      final latest = reports.isNotEmpty ? reports.first : null;
                      final plan = ReportLearnPlanContent.build(
                        report: latest,
                        isUnder18: _isUnder18,
                      );

                      if (!plan.hasReport && !plan.isUnder18) {
                        return _buildNoReportState(context);
                      }

                      if (plan.isUnder18) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _buildHoldBanner(
                            title: 'Consult your doctor',
                            reason: plan.dietHoldReason ??
                                'Report plans are unavailable under 18.',
                          ),
                        );
                      }

                      final weeklySchedule = plan.exerciseHoldReason != null
                          ? const <DayExerciseSchedule>[]
                          : ReportLearnPlanContent.buildWeeklyExerciseSchedule(
                              availableExercises:
                                  _exerciseCatalog?.exercises ?? const [],
                              cyclePhase: currentPhase,
                              abnormalHormones: plan.abnormalHormones,
                              gentleOnly: plan.showSeeDoctorSoon,
                            );

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          24 + bottomSafePadding,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (plan.showSeeDoctorSoon) ...[
                              const AlertBanner(
                                message:
                                    'See your doctor soon — very abnormal values were found in your report.',
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (plan.abnormalHormones.isNotEmpty) ...[
                              _buildHormoneConsultCard(plan.abnormalHormones),
                              const SizedBox(height: 16),
                            ],
                            if (plan.lowNutrientHighlights.isNotEmpty) ...[
                              _buildLowNutrientHighlights(
                                plan.lowNutrientHighlights,
                              ),
                              const SizedBox(height: 24),
                            ],

                            // Weekly Diet Table
                            SectionHeader(
                              title: 'Weekly Diet Table (Mon–Sun)',
                              subtitle: plan.dietHoldReason == null
                                  ? ReportLearnPlanContent.foodSupportDisclaimer
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            if (plan.dietHoldReason != null)
                              _buildHoldBanner(
                                title: 'Consult your doctor',
                                reason: plan.dietHoldReason!,
                              )
                            else
                              ...plan.weeklyMeals.map(_buildMealDayCard),

                            const SizedBox(height: 24),

                            // Weekly Movement Plan (from "Move with your cycle")
                            SectionHeader(
                              title: 'Weekly Movement Plan',
                              subtitle: currentPhase != null
                                  ? 'Tailored from Move with your cycle for your ${currentPhase.displayName.toLowerCase()}.'
                                  : 'Gentle routines from Move with your cycle aligned with your report.',
                            ),
                            const SizedBox(height: 12),
                            if (plan.exerciseHoldReason != null)
                              _buildHoldBanner(
                                title: 'Consult your doctor',
                                reason: plan.exerciseHoldReason!,
                              )
                            else if (weeklySchedule.isEmpty)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: CircularProgressIndicator(
                                    color: AppColors.accentPink,
                                  ),
                                ),
                              )
                            else
                              ...weeklySchedule.map(_buildExerciseDayCard),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoReportState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.description_outlined,
                size: 48,
                color: AppColors.accentPink,
              ),
              const SizedBox(height: 12),
              Text(
                'No confirmed report yet',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Upload and confirm a lab report to see a personalized Indian diet and movement schedule.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: AppColors.textMedium,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LabReportScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Text(
                    'Upload Lab Report',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHoldBanner({required String title, required String reason}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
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
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              color: AppColors.accentPink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            reason,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: AppColors.textMedium,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHormoneConsultCard(List<String> hormones) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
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
          Text(
            'Hormone Values: Consult your doctor',
            style: GoogleFonts.playfairDisplay(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.accentPink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${hormones.join(', ')}: Food does not fix hormone values. Please consult your doctor for medical guidance.',
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: AppColors.textMedium,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLowNutrientHighlights(List<NutrientFoodHighlight> items) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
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
          Text(
            'Supportive Foods for Low Nutrients',
            style: GoogleFonts.playfairDisplay(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < items.length; i++) ...[
            Text(
              '${items[i].nutrientName}: ${items[i].foods} — ${items[i].reason}',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textMedium,
                height: 1.45,
              ),
            ),
            if (i < items.length - 1) const Divider(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _buildMealDayCard(DayMealPlan meal) {
    return DayPlanCard(
      day: meal.day,
      children: [
        MealRow(
          icon: Icons.wb_sunny_outlined,
          label: 'Breakfast',
          value: meal.breakfast,
          iconColor: AppColors.accentOrange,
        ),
        Divider(
          height: 8,
          color: AppColors.borderGrey.withValues(alpha: 0.45),
        ),
        MealRow(
          icon: Icons.restaurant_outlined,
          label: 'Lunch',
          value: meal.lunch,
          iconColor: AppColors.darkGreen,
        ),
        Divider(
          height: 8,
          color: AppColors.borderGrey.withValues(alpha: 0.45),
        ),
        MealRow(
          icon: Icons.local_cafe_outlined,
          label: 'Snack',
          value: meal.snack,
          iconColor: AppColors.accentPink,
        ),
        Divider(
          height: 8,
          color: AppColors.borderGrey.withValues(alpha: 0.45),
        ),
        MealRow(
          icon: Icons.nights_stay_outlined,
          label: 'Dinner',
          value: meal.dinner,
          iconColor: AppColors.accentOlive,
        ),
      ],
    );
  }

  Widget _buildExerciseDayCard(DayExerciseSchedule day) {
    return DayPlanCard(
      day: day.day,
      title: day.title,
      children: day.isRestDay
          ? [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.paleGreenCard,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.spa_outlined,
                      size: 20,
                      color: AppColors.darkGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Rest & Recovery — gentle hydration and unhurried rest.',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textDark,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ]
          : [
              for (int i = 0; i < day.exercises.length; i++) ...[
                ExerciseCard(
                  exercise: day.exercises[i],
                  heroTag: 'report_ex_${day.day}_${day.exercises[i].id}',
                  onStart: () => _openExerciseDetail(
                    day.exercises[i],
                    'report_ex_${day.day}_${day.exercises[i].id}',
                  ),
                ),
                if (i < day.exercises.length - 1) const SizedBox(height: 12),
              ],
            ],
    );
  }
}
