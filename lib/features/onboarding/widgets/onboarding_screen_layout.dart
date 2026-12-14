import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/onboarding_provider.dart';

/// Shared helper to skip all remaining onboarding questions, persist completion
/// to Firestore, and route to Home.
Future<void> handleSkipAllOnboarding(
  BuildContext context,
  WidgetRef ref,
) async {
  final ok = await ref.read(onboardingProvider.notifier).skipAllOnboarding();
  if (!context.mounted) return;
  if (!ok) {
    final msg = ref.read(onboardingProvider).errorMessage ??
        'Failed to save onboarding state. Please try again.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.deepRose,
      ),
    );
    return;
  }
  if (AppNavigator.navigatorKey.currentState != null &&
      ref.read(authNotifierProvider).status == AuthStatus.authenticated) {
    AppNavigator.popToRoot();
  } else {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const HerSyncMainLayout()),
      (route) => false,
    );
  }
}

class OnboardingScreenLayout extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final VoidCallback? onBackTap;
  final VoidCallback? onSkipTap;
  final VoidCallback? onSkipAllTap;
  final Widget child;
  final Widget? bottomButton;

  const OnboardingScreenLayout({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.onBackTap,
    this.onSkipTap,
    this.onSkipAllTap,
    required this.child,
    this.bottomButton,
  });

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalSteps <= 0 ? 1 : totalSteps;
    final double progress = (currentStep / safeTotal).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: AppColors.creamWhite,
      body: SyncoFloralBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
                child: Row(
                  children: [
                    if (onBackTap != null)
                      SyncoBackButton(onTap: onBackTap)
                    else
                      const SizedBox(width: 42),
                    const Spacer(),
                    Text(
                      'Step $currentStep of $safeTotal',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.softPurple,
                      ),
                    ),
                    const Spacer(),
                    if (onSkipAllTap != null)
                      TextButton(
                        onPressed: onSkipAllTap,
                        child: Text(
                          'Skip all',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMedium,
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 42),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: SyncoCard(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            backgroundColor:
                                AppColors.softLavender.withValues(alpha: 0.6),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.softPurple,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: child,
                          ),
                        ),
                        if (bottomButton != null) ...[
                          const SizedBox(height: 12),
                          bottomButton!,
                        ],
                        if (onSkipTap != null) ...[
                          const SizedBox(height: 10),
                          SyncoSecondaryPillButton(
                            label: 'Skip',
                            onPressed: onSkipTap,
                          ),
                        ],
                      ],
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
}
