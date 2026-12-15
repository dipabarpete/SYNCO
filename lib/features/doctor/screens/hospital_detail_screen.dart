import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../../providers/app_providers.dart';
import '../models/doctor.dart';
import '../widgets/find_doctor_ui_widgets.dart';
import 'booking_screen.dart';
import 'doctor_profile_screen.dart';

class HospitalDetailScreen extends ConsumerWidget {
  final HospitalDirectoryItem hospital;

  const HospitalDetailScreen({super.key, required this.hospital});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctorsAsync = ref.watch(doctorsProvider);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: SyncoFloralBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Material(
                        color: AppColors.pureWhite,
                        shape: const CircleBorder(),
                        elevation: 3,
                        shadowColor: AppColors.shadowColor,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(context).pop(),
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 18,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          hospital.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Hospital Header Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: AppColors.paleGreenCard,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.local_hospital_rounded,
                                size: 28,
                                color: AppColors.darkGreen,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hospital.name,
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkGreen,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    hospital.city,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.accentPink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF4E8),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 14,
                                    color: AppColors.accentOrange,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    hospital.rating.toStringAsFixed(1),
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (hospital.address.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _InfoLine(
                            icon: Icons.location_on_outlined,
                            text: hospital.address,
                          ),
                        ],
                        if (hospital.timings.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _InfoLine(
                            icon: Icons.schedule_rounded,
                            text: hospital.timings,
                          ),
                        ],
                        if (hospital.phone.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _InfoLine(
                            icon: Icons.phone_outlined,
                            text: hospital.phone,
                          ),
                        ],
                        if (hospital.facilities.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'Facilities',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: hospital.facilities
                                .map(
                                  (f) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.paleGreenCard,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      f,
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  Text(
                    'Doctors at ${hospital.name}',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 12),

                  doctorsAsync.when(
                    loading: () => const DoctorSkeletonCard(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (allDoctors) {
                      final linked = _matchDoctors(allDoctors);
                      if (linked.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            'No doctors linked to this hospital yet.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textMedium,
                            ),
                          ),
                        );
                      }
                      return Column(
                        children: linked
                            .map(
                              (doc) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: FindDoctorCard(
                                  doctor: doc,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          DoctorProfileScreen(doctor: doc),
                                    ),
                                  ),
                                  onBook: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => BookingScreen(doctor: doc),
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Doctor> _matchDoctors(List<Doctor> allDoctors) {
    final hospitalName = hospital.name.trim().toLowerCase();
    return allDoctors.where((doc) {
      if (hospital.doctorIds.contains(doc.id)) return true;
      final clinic = (doc.clinicName ?? '').trim().toLowerCase();
      return clinic.isNotEmpty && clinic == hospitalName;
    }).toList();
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.darkGreen),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textMedium,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
