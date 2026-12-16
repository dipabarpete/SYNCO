import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/theme/app_colors.dart';
import '../providers/doctor_prescription_provider.dart';
import '../screens/doctor_prescribed_plans_screen.dart';

/// Separate, independent Learn section displaying Doctor Prescribed Plans
/// (`Doctor's Diet Plan` & `Doctor's Exercise Plan`) from top-level Firestore
/// `prescriptions` without modifying existing Kyra AI / Report-based plans.
class DoctorPrescribedSection extends ConsumerWidget {
  const DoctorPrescribedSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncRx = ref.watch(doctorPrescriptionsProvider);
    final dietRx = ref.watch(latestDoctorDietPrescriptionProvider);
    final exerciseRx = ref.watch(latestDoctorExercisePrescriptionProvider);

    return Container(
      width: double.infinity,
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
                  'Doctor Prescribed Plans',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              if ((asyncRx.valueOrNull ?? const []).isNotEmpty)
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const PrescriptionHistoryScreen(),
                    ),
                  ),
                  child: Text(
                    'History',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentPink,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Issued directly by your doctor from SYNCO Portal',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 12),
          asyncRx.when(
            loading: () => Shimmer.fromColors(
              baseColor: AppColors.babyPink.withValues(alpha: 0.35),
              highlightColor: AppColors.pureWhite,
              child: Container(
                height: 92,
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            error: (_, _) => Row(
              children: [
                Expanded(
                  child: Text(
                    'Could not load doctor prescriptions.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.accentCoral,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(doctorPrescriptionsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
            data: (list) {
              if (list.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.creamWhite,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    'No doctor prescriptions issued yet. Your report-based Kyra plan above remains available anytime.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textMedium,
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  _PlanEntryRow(
                    icon: Icons.restaurant_menu_rounded,
                    title: "Doctor's Diet Plan",
                    subtitle: dietRx != null
                        ? 'Prescribed by ${dietRx.doctorDisplayName}'
                        : 'No diet plan in latest prescription',
                    tint: AppColors.paleGreenCard,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            DoctorDietPlanScreen(initialPrescription: dietRx),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _PlanEntryRow(
                    icon: Icons.self_improvement_rounded,
                    title: "Doctor's Exercise Plan",
                    subtitle: exerciseRx != null
                        ? 'Prescribed by ${exerciseRx.doctorDisplayName}'
                        : 'No exercise plan in latest prescription',
                    tint: const Color(0xFFFFF4E8),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => DoctorExercisePlanScreen(
                          initialPrescription: exerciseRx,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PlanEntryRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final VoidCallback onTap;

  const _PlanEntryRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tint,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: AppColors.darkGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.darkGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.darkGreen,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
