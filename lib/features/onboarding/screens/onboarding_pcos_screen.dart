import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/user_profile.dart';
import '../providers/onboarding_provider.dart';
import '../widgets/diagnosis_option_card.dart';
import '../widgets/onboarding_screen_layout.dart';
import 'early_risk_assessment_screens.dart';
import 'management_profile_screens.dart';

class OnboardingPcosScreen extends ConsumerWidget {
  const OnboardingPcosScreen({super.key});

  void _openEarlyRisk(BuildContext context) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const EarlyRiskPeriodRegularityScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.1, 0.0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                ),
              ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingState = ref.watch(onboardingProvider);
    final onboardingNotifier = ref.read(onboardingProvider.notifier);

    final isOptionSelected = onboardingState.diagnosisStatus != null;

    Future<void> onContinuePressed() async {
      if (!isOptionSelected) return;

      if (onboardingState.diagnosisStatus == PcosDiagnosisStatus.diagnosed) {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const DiagnosedByScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.1, 0.0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  child: child,
                ),
              );
            },
            transitionDuration: const Duration(milliseconds: 300),
          ),
        );
        return;
      }

      _openEarlyRisk(context);
    }

    return OnboardingScreenLayout(
      currentStep: 3,
      totalSteps: 12,
      onBackTap: () => Navigator.pop(context),
      onSkipTap: () {
        onboardingNotifier.clearDiagnosisStatus();
        _openEarlyRisk(context);
      },
      onSkipAllTap: () => handleSkipAllOnboarding(context, ref),
      bottomButton: SizedBox(
        width: double.infinity,
        height: 54,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: isOptionSelected ? AppColors.primaryGradient : null,
            color: isOptionSelected ? null : AppColors.softLavender,
          ),
          child: ElevatedButton(
            onPressed: isOptionSelected ? onContinuePressed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: onboardingState.isSubmitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Continue',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color:
                          isOptionSelected ? Colors.white : AppColors.textLight,
                    ),
                  ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Have you been diagnosed with PCOS, PCOD, or PMOS?',
            style: GoogleFonts.outfit(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
              height: 1.25,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 22),

          DiagnosisOptionCard(
            label: 'Yes, I have PCOS, PCOD, or PMOS',
            isSelected: onboardingState.diagnosisStatus ==
                PcosDiagnosisStatus.diagnosed,
            onTap: () {
              onboardingNotifier.setDiagnosisStatus(
                PcosDiagnosisStatus.diagnosed,
              );
            },
          ),
          DiagnosisOptionCard(
            label: 'No',
            isSelected: onboardingState.diagnosisStatus ==
                PcosDiagnosisStatus.notDiagnosed,
            onTap: () {
              onboardingNotifier.setDiagnosisStatus(
                PcosDiagnosisStatus.notDiagnosed,
              );
            },
          ),
          DiagnosisOptionCard(
            label: 'Prefer not to say',
            isSelected: onboardingState.diagnosisStatus ==
                PcosDiagnosisStatus.preferNotToSay,
            onTap: () {
              onboardingNotifier.setDiagnosisStatus(
                PcosDiagnosisStatus.preferNotToSay,
              );
            },
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.softLavender.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.softPurple.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.softPurple,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'SYNCO works for every woman — this just personalizes your experience.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textDark,
                      height: 1.4,
                    ),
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
