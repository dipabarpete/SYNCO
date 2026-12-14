import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/theme/app_colors.dart';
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
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.creamWhite,
              Color(0xFFFFF0F5),
              Color(0xFFFAF8F5),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar: Back Button, Step Counter & Skip all
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: Row(
                  children: [
                    if (onBackTap != null)
                      IconButton(
                        onPressed: onBackTap,
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppColors.textDark,
                          size: 20,
                        ),
                      )
                    else
                      const SizedBox(width: 48),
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
                      const SizedBox(width: 48),
                  ],
                ),
              ),

              // Progress Bar Line
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor:
                        AppColors.softLavender.withValues(alpha: 0.5),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.softPurple),
                  ),
                ),
              ),

              // Content Area
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 16.0,
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: child,
                  ),
                ),
              ),

              // Bottom Buttons Container
              if (bottomButton != null || onSkipTap != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (bottomButton != null) bottomButton!,
                      if (onSkipTap != null) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: onSkipTap,
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: AppColors.softPurple.withValues(alpha: 0.35),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: Text(
                              'Skip',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMedium,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
