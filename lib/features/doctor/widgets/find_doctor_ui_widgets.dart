import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/theme/app_colors.dart';
import '../models/doctor.dart';

/// Lightweight hospital model reading from `hospitals/{uid}`.
class HospitalDirectoryItem {
  final String id;
  final String name;
  final String city;
  final String address;
  final List<String> specialties;
  final double rating;
  final String timings;
  final double? distanceKm;

  const HospitalDirectoryItem({
    required this.id,
    required this.name,
    required this.city,
    required this.address,
    required this.specialties,
    required this.rating,
    required this.timings,
    this.distanceKm,
  });

  factory HospitalDirectoryItem.fromMap(String id, Map<String, dynamic> data) {
    final specs = data['specialties'] is List
        ? (data['specialties'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    return HospitalDirectoryItem(
      id: id,
      name: (data['name'] ?? '').toString(),
      city: (data['city'] ?? 'Indore').toString(),
      address: (data['address'] ?? '').toString(),
      specialties: specs,
      rating: (data['rating'] is num) ? (data['rating'] as num).toDouble() : 4.5,
      timings: (data['timings'] ?? '').toString(),
      distanceKm: (data['distanceKm'] is num)
          ? (data['distanceKm'] as num).toDouble()
          : null,
    );
  }
}

/// Header for "Find a Doctor": serif title on left, white circular calendar
/// and bell buttons with soft shadows on right (bell keeps notification dot).
class FindDoctorAppHeader extends StatelessWidget {
  final String title;
  final VoidCallback onCalendarTap;
  final VoidCallback onBellTap;
  final bool hasUnreadNotification;

  const FindDoctorAppHeader({
    super.key,
    required this.title,
    required this.onCalendarTap,
    required this.onBellTap,
    this.hasUnreadNotification = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.playfairDisplay(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _WhiteCircleIconButton(
            icon: Icons.calendar_month_rounded,
            tooltip: 'My appointments',
            onTap: onCalendarTap,
          ),
          const SizedBox(width: 10),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _WhiteCircleIconButton(
                icon: Icons.notifications_none_rounded,
                tooltip: 'Notifications',
                onTap: onBellTap,
              ),
              if (hasUnreadNotification)
                Positioned(
                  right: 3,
                  top: 3,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.accentPink,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.8),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhiteCircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _WhiteCircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.pureWhite,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: AppColors.shadowColor,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 21, color: AppColors.darkGreen),
          ),
        ),
      ),
    );
  }
}

/// White pill search bar with search icon and filter button on the right.
class FindDoctorSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilterTap;
  final bool hasActiveFilters;

  const FindDoctorSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onFilterTap,
    this.hasActiveFilters = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.darkGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textDark,
              ),
              decoration: InputDecoration(
                hintText: 'Search doctors, specialties...',
                hintStyle: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textLight,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          Material(
            color: hasActiveFilters
                ? AppColors.accentPink
                : AppColors.paleGreenCard,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onFilterTap,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.tune_rounded,
                  size: 19,
                  color: hasActiveFilters ? Colors.white : AppColors.darkGreen,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontally scrollable specialty chips row.
class SpecialtyChips extends StatelessWidget {
  final List<String> specialties;
  final String selected;
  final ValueChanged<String> onSelected;

  const SpecialtyChips({
    super.key,
    required this.specialties,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: specialties.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = specialties[index];
          final isSelected = item == selected;
          return GestureDetector(
            onTap: () => onSelected(item),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 40,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.accentPink
                    : AppColors.paleGreenCard,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                item,
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.textDark,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Two equal-height cards for Online / Clinic consultation mode.
class ConsultModeSelector extends StatelessWidget {
  final ConsultationMode? selectedMode;
  final ValueChanged<ConsultationMode?> onChanged;

  const ConsultModeSelector({
    super.key,
    required this.selectedMode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ModeTile(
            title: 'Online',
            subtitle: 'Video consult',
            icon: Icons.videocam_rounded,
            isSelected: selectedMode == ConsultationMode.online,
            onTap: () => onChanged(
              selectedMode == ConsultationMode.online
                  ? null
                  : ConsultationMode.online,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ModeTile(
            title: 'Clinic Visit',
            subtitle: 'In-person care',
            icon: Icons.local_hospital_rounded,
            isSelected: selectedMode == ConsultationMode.offline,
            onTap: () => onChanged(
              selectedMode == ConsultationMode.offline
                  ? null
                  : ConsultationMode.offline,
            ),
          ),
        ),
      ],
    );
  }
}

class _ModeTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 74,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.babyPink.withValues(alpha: 0.55)
              : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? AppColors.accentPink
                : AppColors.borderGrey.withValues(alpha: 0.6),
            width: isSelected ? 1.6 : 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadowColor,
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.accentPink
                    : AppColors.paleGreenCard,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.darkGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: AppColors.accentPink,
              ),
          ],
        ),
      ),
    );
  }
}

/// Serif section header with a readable pink "View All" pill.
class FindDoctorSectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onViewAll;

  const FindDoctorSectionHeader({
    super.key,
    required this.title,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.playfairDisplay(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onViewAll,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.babyPink,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'View All',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Soft rounded DoctorCard (radius 24, soft shadow, scale 0.98 on press).
class FindDoctorCard extends StatefulWidget {
  final Doctor doctor;
  final VoidCallback onTap;
  final VoidCallback onBook;
  final double? width;

  const FindDoctorCard({
    super.key,
    required this.doctor,
    required this.onTap,
    required this.onBook,
    this.width,
  });

  @override
  State<FindDoctorCard> createState() => _FindDoctorCardState();
}

class _FindDoctorCardState extends State<FindDoctorCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final doc = widget.doctor;
    final qualText = doc.qualifications.isNotEmpty
        ? doc.qualifications.join(', ')
        : 'MD';
    final isOnline = doc.mode == ConsultationMode.online;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          width: widget.width,
          padding: const EdgeInsets.all(14),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.babyPink,
                    backgroundImage:
                        (doc.photoUrl != null && doc.photoUrl!.isNotEmpty)
                            ? NetworkImage(doc.photoUrl!)
                            : null,
                    child: (doc.photoUrl == null || doc.photoUrl!.isEmpty)
                        ? Text(
                            doc.initials,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                doc.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                            if (doc.isVerified)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: AppColors.accentPink,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          doc.specialization,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          qualText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (doc.experience.isNotEmpty)
                    _SmallMetaChip(
                      label: doc.experience,
                      bgColor: AppColors.paleGreenCard,
                    ),
                  _SmallMetaChip(
                    icon: Icons.star_rounded,
                    iconColor: AppColors.accentOrange,
                    label: doc.rating > 0
                        ? doc.rating.toStringAsFixed(1)
                        : 'New',
                    bgColor: const Color(0xFFFFF4E8),
                  ),
                  _SmallMetaChip(
                    label: isOnline ? 'Online' : 'Clinic',
                    bgColor: AppColors.babyPink,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '₹${doc.consultationFee} · consult',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: ElevatedButton(
                      onPressed: widget.onBook,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        'Book',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallMetaChip extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String label;
  final Color bgColor;

  const _SmallMetaChip({
    this.icon,
    this.iconColor,
    required this.label,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: iconColor ?? AppColors.textDark),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hospital card in the same soft rounded style.
class HospitalCard extends StatelessWidget {
  final HospitalDirectoryItem hospital;

  const HospitalCard({super.key, required this.hospital});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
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
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.paleGreenCard,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.local_hospital_rounded,
              size: 24,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hospital.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hospital.specialties.isNotEmpty
                      ? '${hospital.city} · ${hospital.specialties.take(2).join(', ')}'
                      : hospital.city,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
          ),
          if (hospital.distanceKm != null)
            _SmallMetaChip(
              label: '${hospital.distanceKm!.toStringAsFixed(1)} km',
              bgColor: AppColors.babyPink,
            ),
        ],
      ),
    );
  }
}

/// Compact cute EmptyState card.
class DoctorEmptyState extends StatelessWidget {
  final VoidCallback onClearFilters;

  const DoctorEmptyState({super.key, required this.onClearFilters});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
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
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.babyPink,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.medical_services_outlined,
              size: 22,
              color: AppColors.accentPink,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No doctors found yet',
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Try clearing your search or filters to see available doctors.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onClearFilters,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPink,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              'Clear filters',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmer skeleton loader card while doctors load.
class DoctorSkeletonCard extends StatelessWidget {
  const DoctorSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFEDE4D8),
      highlightColor: Colors.white,
      child: Container(
        height: 132,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
      ),
    );
  }
}
