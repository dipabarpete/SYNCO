import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../health/providers/health_data_provider.dart';
import '../providers/dashboard_provider.dart';

class HealthStatusRow extends ConsumerWidget {
  final VoidCallback? onConnectKyraTap;
  final VoidCallback? onDisconnectKyraTap;
  final KyraConnectionStatus connectionStatus;

  const HealthStatusRow({
    super.key,
    this.onConnectKyraTap,
    this.onDisconnectKyraTap,
    this.connectionStatus = KyraConnectionStatus.disconnected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKyraConnected = connectionStatus == KyraConnectionStatus.connected;
    final healthState = ref.watch(healthDataProvider);
    final now = DateTime.now();

    final sleepList = healthState.sleepOn(now);
    final stepsList = healthState.stepsOn(now);

    final String sleepVal = sleepList.isNotEmpty
        ? (sleepList.last.durationMinutes / 60.0).toStringAsFixed(1)
        : '--';
    final String sleepUnit = sleepList.isNotEmpty ? 'HR' : 'No data';

    final String stepsVal = stepsList.isNotEmpty
        ? '${stepsList.fold<int>(0, (sum, e) => sum + e.count)}'
        : '--';
    final String stepsUnit = stepsList.isNotEmpty ? 'STEPS' : 'No data';

    const String oxygenVal = '--';
    const String oxygenUnit = 'No data';

    const String hrVal = '--';
    const String hrUnit = 'No data';

    final cards = [
      (
        label: 'Avg Sleep',
        value: sleepVal,
        unit: sleepUnit,
        color: AppColors.accentOrange,
        textColor: AppColors.textDark,
      ),
      (
        label: 'Steps',
        value: stepsVal,
        unit: stepsUnit,
        color: AppColors.accentCoral,
        textColor: AppColors.pureWhite,
      ),
      (
        label: 'Oxygen Level',
        value: oxygenVal,
        unit: oxygenUnit,
        color: const Color(0xFFDCEEFF),
        textColor: AppColors.textDark,
      ),
      (
        label: 'Heart Rate',
        value: hrVal,
        unit: hrUnit,
        color: AppColors.accentPink,
        textColor: AppColors.textDark,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Health status',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            const Spacer(),
            if (onConnectKyraTap != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      onTap: onConnectKyraTap,
                      borderRadius: BorderRadius.circular(999),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isKyraConnected
                              ? AppColors.paleGreenCard
                              : AppColors.babyPink,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isKyraConnected
                                ? const Color(0xFF2E7D32)
                                    .withValues(alpha: 0.45)
                                : AppColors.accentPink.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isKyraConnected) ...[
                              const Icon(
                                Icons.bluetooth_connected_rounded,
                                size: 14,
                                color: Color(0xFF2E7D32),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF2E7D32),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ] else
                              Image.asset(
                                'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                                width: 16,
                                height: 16,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.local_florist_rounded,
                                  size: 14,
                                  color: AppColors.accentPink,
                                ),
                              ),
                            const SizedBox(width: 6),
                            Text(
                              isKyraConnected
                                  ? 'Kyra Connected'
                                  : 'Connect Kyra',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isKyraConnected
                                    ? AppColors.darkGreen
                                    : AppColors.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isKyraConnected && onDisconnectKyraTap != null) ...[
                    const SizedBox(width: 6),
                    Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        onTap: onDisconnectKyraTap,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.borderGrey,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.link_off_rounded,
                                size: 13,
                                color: AppColors.textMedium,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Disconnect',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Existing 4 overlapping cards when not connected, or 2x2 pastel demo grid when connected
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          child: isKyraConnected
              ? const _KyraConnectedGrid(key: ValueKey('kyra_connected_grid'))
              : LayoutBuilder(
                  key: const ValueKey('health_status_overlap'),
                  builder: (context, constraints) {
                    final totalW = constraints.maxWidth;
                    const overlap = 10.0;
                    final cardW = (totalW + overlap * 3) / 4;
                    const cardH = 88.0;

                    return SizedBox(
                      width: totalW,
                      height: cardH,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: List.generate(4, (i) {
                          final c = cards[i];
                          return Positioned(
                            left: i * (cardW - overlap),
                            top: 0,
                            width: cardW,
                            height: cardH,
                            child: Container(
                              padding:
                                  const EdgeInsets.fromLTRB(10, 10, 8, 10),
                              decoration: BoxDecoration(
                                color: c.color,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: const [
                                  BoxShadow(
                                    color: AppColors.shadowColor,
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    c.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color:
                                          c.textColor.withValues(alpha: 0.9),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.bottomLeft,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          c.value,
                                          style: GoogleFonts.inter(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w600,
                                            color: c.textColor,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          c.unit,
                                          style: GoogleFonts.inter(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w500,
                                            color: c.textColor
                                                .withValues(alpha: 0.85),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _KyraConnectedGrid extends StatefulWidget {
  const _KyraConnectedGrid({super.key});

  @override
  State<_KyraConnectedGrid> createState() => _KyraConnectedGridState();
}

class _KyraConnectedGridState extends State<_KyraConnectedGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _items = [
    (
      title: 'Average Sleep',
      value: '7h 45m',
      subtitle: "Last night's sleep",
      icon: Icons.bedtime_rounded,
      bg: Color(0xFFF0EBF8), // Soft lavender
      accent: Color(0xFF7C5CBF),
    ),
    (
      title: "Today's Steps",
      value: '6,842',
      subtitle: 'Daily activity',
      icon: Icons.directions_walk_rounded,
      bg: AppColors.paleGreenCard, // Soft sage/mint
      accent: AppColors.darkGreen,
    ),
    (
      title: 'Oxygen Level',
      value: '98%',
      subtitle: 'Blood oxygen (SpO\u2082)',
      icon: Icons.air_rounded,
      bg: Color(0xFFEAF4FF), // Pale blue medical tint
      accent: AppColors.waterColor,
    ),
    (
      title: 'Heart Rate',
      value: '76 BPM',
      subtitle: 'Demo reading',
      icon: Icons.monitor_heart_rounded,
      bg: AppColors.babyPink, // Soft blush pink
      accent: AppColors.accentPink,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _animatedCard(int index) {
    final start = index * 0.14;
    final end = (start + 0.55).clamp(0.0, 1.0);
    final anim = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    final item = _items[index];

    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.14),
          end: Offset.zero,
        ).animate(anim),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: item.bg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: item.accent.withValues(alpha: 0.22),
            ),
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
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: AppColors.pureWhite,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item.icon,
                      size: 16,
                      color: item.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  item.value,
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.subtitle,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _animatedCard(0)),
            const SizedBox(width: 10),
            Expanded(child: _animatedCard(1)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _animatedCard(2)),
            const SizedBox(width: 10),
            Expanded(child: _animatedCard(3)),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Simulated demo data · not a medical measurement',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              color: AppColors.textLight,
            ),
          ),
        ),
      ],
    );
  }
}
