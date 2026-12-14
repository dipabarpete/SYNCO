import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../../models/user_profile.dart';
import '../providers/onboarding_provider.dart';
import '../widgets/role_selection_card.dart';
import '../../auth/screens/email_login_screen.dart';
import '../../doctor/screens/doctor_auth_screen.dart';

class RoleSelectionScreen extends ConsumerWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingState = ref.watch(onboardingProvider);
    final onboardingNotifier = ref.read(onboardingProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.creamWhite,
      body: SyncoFloralBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 32.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (Navigator.canPop(context)) ...[
                      const SyncoBackButton(),
                      const SizedBox(height: 14),
                    ],
                    SyncoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome to SYNCO',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.softPurple,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'How would you like to continue?',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Select your role to access your personalized SYNCO portal.',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: AppColors.textMedium,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 24),
                          RoleSelectionCard(
                            role: UserRole.user,
                            title: 'Continue as a User',
                            description:
                                'Track your health, learn, and connect with care.',
                            icon: Icons.person_outline_rounded,
                            isSelected:
                                onboardingState.selectedRole == UserRole.user,
                            onTap: () {
                              onboardingNotifier.setRole(UserRole.user);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const EmailLoginScreen(
                                    initialSignUpMode: true,
                                  ),
                                ),
                              );
                            },
                          ),
                          RoleSelectionCard(
                            role: UserRole.doctor,
                            title: 'Continue as a Doctor / Consultant',
                            description:
                                'Manage patients, appointments, and consultations.',
                            icon: Icons.medical_services_outlined,
                            isSelected:
                                onboardingState.selectedRole == UserRole.doctor,
                            onTap: () {
                              onboardingNotifier.setRole(UserRole.doctor);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const DoctorAuthScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SyncoPillButton(
                            label: 'Continue',
                            trailingIcon: Icons.arrow_forward_rounded,
                            onPressed: () {
                              if (onboardingState.selectedRole ==
                                  UserRole.user) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const EmailLoginScreen(
                                      initialSignUpMode: true,
                                    ),
                                  ),
                                );
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const DoctorAuthScreen(),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
