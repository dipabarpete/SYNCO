import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../onboarding/screens/role_selection_screen.dart';
import 'welcome_login_screen.dart';

/// Entry Welcome screen shown to unauthenticated users.
///
/// Offers two explicit paths:
/// - "Get Started" -> [RoleSelectionScreen]
/// - "I already have an account" -> [WelcomeLoginScreen]
class WelcomeEntryScreen extends StatelessWidget {
  const WelcomeEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamWhite,
      body: SyncoFloralBackground(
        customFlowers: const [
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
            top: -18,
            left: -24,
            size: 132,
          ),
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Crayon-Style Peach Blossom Sticker.png',
            top: 22,
            right: -24,
            size: 120,
          ),
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Crayon Lime Flower Doodle.png',
            top: 120,
            left: -24,
            size: 86,
            opacity: 0.72,
          ),
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
            bottom: -16,
            left: -18,
            size: 112,
          ),
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Woman Embracing a Giant Flower.png',
            bottom: -6,
            right: -8,
            size: 145,
            opacity: 0.9,
          ),
        ],
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 20.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 40.0,
                ),
                child: Center(
                  child: SyncoCard(
                    padding: const EdgeInsets.fromLTRB(24, 34, 24, 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.softLavender,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.softPurple.withValues(alpha: 0.16),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(48),
                            child: Image.asset(
                              'assets/images/synco.png',
                              width: 82,
                              height: 82,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.spa_rounded,
                                size: 54,
                                color: AppColors.softPurple,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'SYNCO',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your body was always telling you.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMedium,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 30),
                        SyncoPillButton(
                          label: 'Get Started',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RoleSelectionScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SyncoSecondaryPillButton(
                          label: 'I already have an account',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const WelcomeLoginScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
