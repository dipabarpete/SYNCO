import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/theme/app_colors.dart';

/// Existing illustration assets usable as profile avatars.
const List<({String assetPath, String label})> kSyncoAvatarAssets = [
  (
    assetPath: 'assets/flowers/Woman Embracing a Giant Flower.png',
    label: 'Floral Embrace',
  ),
  (
    assetPath: 'assets/images/dashboard_hero_girl.png',
    label: 'Wellness Girl',
  ),
  (
    assetPath: 'assets/images/periods_hero.png',
    label: 'Cycle Bloom',
  ),
  (
    assetPath: 'assets/images/pcos_hero.png',
    label: 'Calm Care',
  ),
  (
    assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
    label: 'Pink Blossom',
  ),
  (
    assetPath: 'assets/flowers/Crayon Pink Flower with Golden Center.png',
    label: 'Golden Center',
  ),
  (
    assetPath: 'assets/flowers/Crayon-Style Peach Blossom Sticker.png',
    label: 'Peach Blossom',
  ),
  (
    assetPath: 'assets/flowers/Crayon Lime Flower Doodle.png',
    label: 'Sage Doodle',
  ),
];

const String kDefaultAvatarAsset =
    'assets/flowers/Woman Embracing a Giant Flower.png';

/// Renders either an app asset illustration or a network photo inside a circle.
class ProfileAvatarView extends StatelessWidget {
  final String? avatarUrl;
  final double size;

  const ProfileAvatarView({
    super.key,
    required this.avatarUrl,
    this.size = 84,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = avatarUrl?.trim() ?? '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        trimmed,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _assetImage(kDefaultAvatarAsset),
      );
    }
    if (trimmed.startsWith('assets/')) {
      return _assetImage(trimmed);
    }
    return _assetImage(kDefaultAvatarAsset);
  }

  Widget _assetImage(String path) {
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.person_rounded,
        size: size * 0.5,
        color: AppColors.darkGreen,
      ),
    );
  }
}

/// Computes profile completeness percentage and missing field hints.
class ProfileCompletenessResult {
  final int percent;
  final List<String> missingLabels;

  const ProfileCompletenessResult({
    required this.percent,
    required this.missingLabels,
  });

  bool get isComplete => percent >= 100;

  String get hintText {
    if (missingLabels.isEmpty) return '';
    if (missingLabels.length == 1) {
      return 'Add ${missingLabels.first} to complete your profile.';
    }
    final preview = missingLabels.take(2).join(' & ');
    final extra = missingLabels.length > 2
        ? ' (+${missingLabels.length - 2} more)'
        : '';
    return 'Add $preview$extra to complete your profile.';
  }

  static ProfileCompletenessResult compute({
    required String? name,
    required String? phone,
    required int? age,
    required String? pcosStatus,
    required int? cycleLength,
    required bool? isCycleRegular,
    required DateTime? lastPeriodStart,
    required int? lastPeriodDuration,
  }) {
    final checks = <(String, bool)>[
      ('name', name != null && name.trim().isNotEmpty && name != 'SYNCO User' && name != 'User'),
      ('phone', phone != null && phone.trim().isNotEmpty),
      ('age', age != null && age >= 10 && age <= 99),
      ('PCOS status', pcosStatus != null && pcosStatus.trim().isNotEmpty),
      ('cycle length', cycleLength != null && cycleLength >= 15),
      ('cycle regularity', isCycleRegular != null),
      ('last period start', lastPeriodStart != null),
      ('period duration', lastPeriodDuration != null && lastPeriodDuration >= 1),
    ];

    final completed = checks.where((c) => c.$2).length;
    final missing = checks.where((c) => !c.$2).map((c) => c.$1).toList();
    final percent = ((completed / checks.length) * 100).round();
    return ProfileCompletenessResult(percent: percent, missingLabels: missing);
  }
}

/// Formats a [DateTime] or ISO date string into `16 Dec 2026` or short `16 Dec`.
String formatProfileDate(DateTime? date, {bool short = false}) {
  if (date == null) return '--';
  return short ? DateFormat('d MMM').format(date) : DateFormat('d MMM y').format(date);
}

/// Human-readable label for stored PCOS diagnosis codes.
String humanizePcosStatus(String? raw) {
  switch (raw?.trim()) {
    case 'diagnosed':
      return 'Diagnosed';
    case 'not_diagnosed':
    case 'notDiagnosed':
      return 'Not diagnosed';
    case 'prefer_not_to_say':
    case 'preferNotToSay':
      return 'Prefer not to say';
    default:
      return '';
  }
}

/// Staggered fade + subtle upward slide played once on mount.
class StaggeredProfileEntrance extends StatefulWidget {
  final int index;
  final Widget child;

  const StaggeredProfileEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<StaggeredProfileEntrance> createState() =>
      _StaggeredProfileEntranceState();
}

class _StaggeredProfileEntranceState extends State<StaggeredProfileEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    Future<void>.delayed(
      Duration(milliseconds: (widget.index * 55).clamp(0, 260)),
      () {
        if (mounted) _controller.forward();
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: widget.child,
      ),
    );
  }
}

/// Rounded 24px card container for grouped profile sections.
class ProfileSectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const ProfileSectionCard({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.borderGrey.withValues(alpha: 0.55),
        ),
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
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

/// Row inside [ProfileSectionCard] using only palette icon tints.
class ProfileDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color circleBg;
  final Color iconColor;

  const ProfileDetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.circleBg,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: circleBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textMedium,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton loader shown while profile data is loading.
class ProfileSkeletonLoader extends StatelessWidget {
  const ProfileSkeletonLoader({super.key});

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _box(height: 196, radius: 24),
        const SizedBox(height: 16),
        _box(height: 68, radius: 24),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _box(height: 76, radius: 20)),
            const SizedBox(width: 10),
            Expanded(child: _box(height: 76, radius: 20)),
            const SizedBox(width: 10),
            Expanded(child: _box(height: 76, radius: 20)),
          ],
        ),
        const SizedBox(height: 16),
        _box(height: 170, radius: 24),
        const SizedBox(height: 16),
        _box(height: 210, radius: 24),
      ],
    );

    if (reducedMotion) return content;

    return Shimmer.fromColors(
      baseColor: AppColors.pureWhite.withValues(alpha: 0.72),
      highlightColor: AppColors.babyPink.withValues(alpha: 0.45),
      child: content,
    );
  }

  Widget _box({required double height, required double radius}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
