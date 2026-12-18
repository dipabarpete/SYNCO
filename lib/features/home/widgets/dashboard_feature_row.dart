import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../kyra/food_scanner_screen.dart';
import '../../kyra/lab_report_screen.dart';
import '../../symptoms_assessment/screens/symptoms_assessment_screen.dart';

class DashboardFeatureRow extends StatelessWidget {
  final VoidCallback? onFoodScannerTap;
  final VoidCallback? onLabReportTap;
  final VoidCallback? onSymptomAnalysisTap;

  const DashboardFeatureRow({
    super.key,
    this.onFoodScannerTap,
    this.onLabReportTap,
    this.onSymptomAnalysisTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Body condition & mood',
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _CuteFeatureCard(
                  title: 'Food Scanner',
                  imagePath: 'assets/ICONS/food_scanner.png',
                  fallbackIcon: Icons.restaurant_rounded,
                  fillColor: const Color(0xFFFDF0F4),
                  onTap:
                      onFoodScannerTap ??
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const FoodScannerScreen(),
                          ),
                        );
                      },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CuteFeatureCard(
                  title: 'Lab Report',
                  imagePath: 'assets/ICONS/lab_report.png',
                  fallbackIcon: Icons.description_rounded,
                  fillColor: const Color(0xFFFFF4E8),
                  visualScale: 1.12,
                  onTap:
                      onLabReportTap ??
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LabReportScreen(),
                          ),
                        );
                      },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CuteFeatureCard(
                  title: 'Symptom Analysis',
                  imagePath: 'assets/ICONS/symptom_analysis.png',
                  fallbackIcon: Icons.health_and_safety_rounded,
                  fillColor: const Color(0xFFF3F7EC),
                  onTap:
                      onSymptomAnalysisTap ??
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SymptomsAssessmentScreen(),
                          ),
                        );
                      },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CuteFeatureCard extends StatefulWidget {
  final String title;
  final String imagePath;
  final IconData fallbackIcon;
  final Color fillColor;
  final double visualScale;
  final VoidCallback onTap;

  const _CuteFeatureCard({
    required this.title,
    required this.imagePath,
    required this.fallbackIcon,
    required this.fillColor,
    this.visualScale = 1.0,
    required this.onTap,
  });

  @override
  State<_CuteFeatureCard> createState() => _CuteFeatureCardState();
}

class _CuteFeatureCardState extends State<_CuteFeatureCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 124),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            decoration: BoxDecoration(
              color: widget.fillColor,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D222222),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 58,
                  height: 58,
                  child: Transform.scale(
                    scale: widget.visualScale,
                    child: Image.asset(
                      widget.imagePath,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(
                        widget.fallbackIcon,
                        color: AppColors.darkGreen,
                        size: 32,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textDark,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
