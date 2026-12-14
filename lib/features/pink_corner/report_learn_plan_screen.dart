import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../providers/app_providers.dart';
import '../auth/providers/auth_provider.dart';
import '../kyra/lab_report_screen.dart';
import '../onboarding/providers/onboarding_provider.dart';
import 'data/report_learn_plan_content.dart';

class ReportLearnPlanScreen extends ConsumerStatefulWidget {
  const ReportLearnPlanScreen({super.key});

  @override
  ConsumerState<ReportLearnPlanScreen> createState() =>
      _ReportLearnPlanScreenState();
}

class _ReportLearnPlanScreenState extends ConsumerState<ReportLearnPlanScreen> {
  Timer? _timer;
  String? _activeExerciseName;
  int _secondsRemaining = 0;
  bool _stoppedForSymptoms = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(BeginnerExerciseItem item) {
    _timer?.cancel();
    setState(() {
      _stoppedForSymptoms = false;
      _activeExerciseName = item.name;
      _secondsRemaining = item.timerSeconds;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        t.cancel();
        setState(() {
          _secondsRemaining = 0;
          _activeExerciseName = null;
        });
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  void _stopForPainOrDizziness() {
    _timer?.cancel();
    setState(() {
      _activeExerciseName = null;
      _secondsRemaining = 0;
      _stoppedForSymptoms = true;
    });
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Stop and Rest',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            color: AppColors.deepRose,
          ),
        ),
        content: Text(
          'You stopped the session for pain or dizziness. Please rest, hydrate, and consult your doctor before resuming exercise.',
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  bool get _isUnder18 {
    final profile = ref.read(authNotifierProvider).userProfile;
    if (profile != null && profile.age < 18) return true;
    final ageRange = ref.read(onboardingProvider).ageRange ?? '';
    return ageRange.toLowerCase().contains('under 18');
  }

  @override
  Widget build(BuildContext context) {
    final reportsAsync = ref.watch(confirmedReportsProvider);

    return SyncoFloralBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: const Padding(
            padding: EdgeInsets.only(left: 12),
            child: Center(child: SyncoBackButton()),
          ),
          title: Text(
            'Your Report Plan',
            style: GoogleFonts.playfairDisplay(
              fontWeight: FontWeight.bold,
              fontSize: 21,
              color: AppColors.textDark,
            ),
          ),
        ),
        body: reportsAsync.when(
          loading: () => const SyncoStateView(
            isLoading: true,
            title: 'Loading your plan',
            subtitle: 'Checking your confirmed report...',
          ),
          error: (_, _) => const SyncoStateView(
            icon: Icons.error_outline_rounded,
            title: 'Could not load report',
            subtitle: 'Unable to load your confirmed report right now.',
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
            return _buildHoldBanner(
              title: 'Consult your doctor',
              reason: plan.dietHoldReason ??
                  'AI report plans are unavailable under 18.',
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (plan.showSeeDoctorSoon) ...[
                  _buildAlertCard(
                    'See your doctor soon — very abnormal values were found in your report.',
                  ),
                  const SizedBox(height: 12),
                ],
                if (plan.abnormalHormones.isNotEmpty) ...[
                  _buildHormoneConsultCard(plan.abnormalHormones),
                  const SizedBox(height: 14),
                ],
                if (plan.lowNutrientHighlights.isNotEmpty) ...[
                  _buildLowNutrientHighlights(plan.lowNutrientHighlights),
                  const SizedBox(height: 14),
                ],
                Text(
                  'Weekly Diet Table (Mon–Sun)',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                if (plan.dietHoldReason != null)
                  _buildHoldBanner(
                    title: 'Consult your doctor',
                    reason: plan.dietHoldReason!,
                  )
                else ...[
                  Text(
                    ReportLearnPlanContent.foodSupportDisclaimer,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...plan.weeklyMeals.map(_buildMealDayCard),
                ],
                const SizedBox(height: 24),
                Text(
                  'Beginner Weekly Exercise Plan',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                if (plan.exerciseHoldReason != null)
                  _buildHoldBanner(
                    title: 'Consult your doctor',
                    reason: plan.exerciseHoldReason!,
                  )
                else ...[
                  if (_stoppedForSymptoms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildAlertCard(
                        'Session stopped. Rest and consult your doctor if pain or dizziness continues.',
                      ),
                    ),
                  ...plan.weeklyExercises.map(_buildExerciseDayCard),
                ],
              ],
            ),
          );
        },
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
            border: Border.all(color: AppColors.borderGrey),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.description_outlined,
                size: 48,
                color: AppColors.softPurple,
              ),
              const SizedBox(height: 12),
              Text(
                'No confirmed report yet',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Upload and confirm a lab report to see a personalized Indian diet and beginner exercise schedule.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LabReportScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.softPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text('Upload Lab Report'),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.softLavender.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.softPurple.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.softPurple,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            reason,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.deepRose.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.deepRose),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: AppColors.deepRose,
        ),
      ),
    );
  }

  Widget _buildHormoneConsultCard(List<String> hormones) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.softPurple.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hormone Values: Consult your doctor',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.softPurple,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${hormones.join(', ')}: Food does not fix hormone values. Please consult your doctor.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLowNutrientHighlights(List<NutrientFoodHighlight> items) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Supportive Foods for Low Nutrients',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          ...items.map(
            (n) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${n.nutrientName}: ${n.foods} — ${n.reason}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textDark,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMealDayCard(DayMealPlan meal) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            meal.day,
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.softPurple,
            ),
          ),
          const SizedBox(height: 6),
          _mealRow('Breakfast', meal.breakfast),
          _mealRow('Lunch', meal.lunch),
          _mealRow('Snack', meal.snack),
          _mealRow('Dinner', meal.dinner),
        ],
      ),
    );
  }

  Widget _mealRow(String slot, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '$slot: $text',
        style: GoogleFonts.inter(
          fontSize: 13,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _buildExerciseDayCard(DayExerciseSchedule day) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${day.day} • ${day.title}',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.softPurple,
            ),
          ),
          if (day.isRestDay)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Rest day for gentle recovery and hydration.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMedium,
                ),
              ),
            )
          else
            ...day.exercises.map(_buildExerciseTile),
        ],
      ),
    );
  }

  Widget _buildExerciseTile(BeginnerExerciseItem ex) {
    final isRunning = _activeExerciseName == ex.name;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 64,
                  height: 64,
                  color: AppColors.softLavender.withValues(alpha: 0.4),
                  child: Lottie.asset(
                    ex.lottieAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.fitness_center_rounded,
                      color: AppColors.softPurple,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      ex.repsOrTime,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.softPurple,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () => _startTimer(ex),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.softPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(isRunning ? '${_secondsRemaining}s' : 'Start Timer'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Form tip: ${ex.formTips}',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _stopForPainOrDizziness,
            icon: const Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: AppColors.deepRose,
            ),
            label: Text(
              'Pain or dizziness, stop',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.deepRose,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
