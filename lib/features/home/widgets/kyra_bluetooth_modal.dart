import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

/// Simulated 6-second Bluetooth connection modal for the Kyra wearable prototype.
///
/// Phases:
/// - 0-1s: Cute Kyra device illustration + pulsing Bluetooth icon + "Connecting to Kyra..."
/// - 1-3s: Radiating Bluetooth signal waves + circular progress + "Searching for device..."
/// - 3-5s: Inward connection waves + progressive indicator + "Establishing secure connection..."
/// - 5-6s: Green checkmark + "Kyra Connected Successfully!" + "Your wellness dashboard is ready."
/// Automatically closes at 6s and returns `true`.
class KyraBluetoothModal extends StatefulWidget {
  const KyraBluetoothModal({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => const KyraBluetoothModal(),
    );
  }

  @override
  State<KyraBluetoothModal> createState() => _KyraBluetoothModalState();
}

class _KyraBluetoothModalState extends State<KyraBluetoothModal>
    with TickerProviderStateMixin {
  late final AnimationController _timelineController;
  late final AnimationController _pulseController;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _timelineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_closed && mounted) {
          _closed = true;
          Navigator.of(context).pop(true);
        }
      });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _timelineController.forward();
  }

  @override
  void dispose() {
    _timelineController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  int _phaseFor(double t) {
    if (t < 1.0 / 6.0) return 0; // 0-1s
    if (t < 3.0 / 6.0) return 1; // 1-3s
    if (t < 5.0 / 6.0) return 2; // 3-5s
    return 3; // 5-6s
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: AnimatedBuilder(
        animation: Listenable.merge([_timelineController, _pulseController]),
        builder: (context, _) {
          final t = _timelineController.value;
          final pulse = _pulseController.value;
          final phase = _phaseFor(t);
          final isSuccess = phase == 3;

          final String title;
          final String subtitle;
          switch (phase) {
            case 0:
              title = 'Connecting to Kyra...';
              subtitle = 'Waking up your wellness companion';
            case 1:
              title = 'Searching for device...';
              subtitle = 'Looking for nearby Kyra wearable';
            case 2:
              title = 'Establishing secure connection...';
              subtitle = 'Syncing encrypted wellness channel';
            default:
              title = 'Kyra Connected Successfully!';
              subtitle = 'Your wellness dashboard is ready.';
          }

          return Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            decoration: BoxDecoration(
              color: AppColors.creamWhite,
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.7),
                radius: 1.1,
                colors: [
                  AppColors.babyPink,
                  AppColors.creamWhite,
                ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.borderGrey),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadowColor,
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Center Animated Emblem
                SizedBox(
                  width: 148,
                  height: 148,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Signal waves (outward in phase 1, inward in phase 2)
                      if (phase == 1 || phase == 2)
                        CustomPaint(
                          size: const Size(148, 148),
                          painter: _SignalWavePainter(
                            progress: pulse,
                            inward: phase == 2,
                            color: phase == 2
                                ? AppColors.darkGreen
                                : AppColors.accentPink,
                          ),
                        ),

                      // Progressive Circular Indicator (phases 1-3)
                      if (phase >= 1)
                        SizedBox(
                          width: 108,
                          height: 108,
                          child: CircularProgressIndicator(
                            value: isSuccess ? 1.0 : ((t - 1 / 6) / (4 / 6)).clamp(0.05, 0.98),
                            strokeWidth: 3.5,
                            backgroundColor:
                                AppColors.borderGrey.withValues(alpha: 0.45),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isSuccess
                                  ? const Color(0xFF2E7D32)
                                  : AppColors.accentPink,
                            ),
                          ),
                        ),

                      // Device Circle / Success Checkmark
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutBack,
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: isSuccess
                              ? AppColors.paleGreenCard
                              : AppColors.pureWhite,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSuccess
                                ? const Color(0xFF2E7D32)
                                : AppColors.blushPinkLight,
                            width: isSuccess ? 2.0 : 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (isSuccess
                                      ? AppColors.darkGreen
                                      : AppColors.accentPink)
                                  .withValues(alpha: 0.16),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: isSuccess
                            ? TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0.4, end: 1.0),
                                duration: const Duration(milliseconds: 360),
                                curve: Curves.elasticOut,
                                builder: (_, scale, child) =>
                                    Transform.scale(scale: scale, child: child),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 40,
                                  color: Color(0xFF2E7D32),
                                ),
                              )
                            : Stack(
                                alignment: Alignment.center,
                                children: [
                                  Transform.scale(
                                    scale: phase == 0
                                        ? 1.0 + 0.08 * math.sin(pulse * math.pi * 2)
                                        : 1.0,
                                    child: Icon(
                                      phase == 0
                                          ? Icons.bluetooth_rounded
                                          : Icons.watch_rounded,
                                      size: 34,
                                      color: AppColors.accentPink,
                                    ),
                                  ),
                                  Positioned(
                                    top: 10,
                                    right: 10,
                                    child: Image.asset(
                                      'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                                      width: 20,
                                      height: 20,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Phase Title & Subtitle
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: Column(
                    key: ValueKey(phase),
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: isSuccess
                              ? const Color(0xFF2E7D32)
                              : AppColors.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Subtle Prototype Pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.borderGrey),
                  ),
                  child: Text(
                    isSuccess ? 'Demo telemetry ready' : 'Simulated Bluetooth pairing',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMedium,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SignalWavePainter extends CustomPainter {
  final double progress;
  final bool inward;
  final Color color;

  _SignalWavePainter({
    required this.progress,
    required this.inward,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const minRadius = 44.0;
    const maxRadius = 72.0;

    for (int i = 0; i < 2; i++) {
      final raw = (progress + i * 0.5) % 1.0;
      final t = inward ? (1.0 - raw) : raw;
      final radius = minRadius + (maxRadius - minRadius) * t;
      final opacity = (1.0 - raw) * 0.35;

      final paint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignalWavePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.inward != inward ||
        oldDelegate.color != color;
  }
}

/// Simulated 3-second Bluetooth disconnection modal for the Kyra prototype.
///
/// Stages:
/// - 0-1s: Disconnect Initiated — Kyra device illustration, pulsing Bluetooth,
///   "Disconnecting Kyra..."
/// - 1-2s: Signal Separation — Shrinking waves, phone-to-device connection line
///   breaking apart, subtle fade
/// - 2-3s: Device Disconnected — Bluetooth indicator fades out, idle device
///   state with subtle disconnected checkmark, "Kyra Disconnected" /
///   "Your device has been safely disconnected."
class KyraDisconnectModal extends StatefulWidget {
  const KyraDisconnectModal({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => const KyraDisconnectModal(),
    );
  }

  @override
  State<KyraDisconnectModal> createState() => _KyraDisconnectModalState();
}

class _KyraDisconnectModalState extends State<KyraDisconnectModal>
    with TickerProviderStateMixin {
  late final AnimationController _timelineController;
  late final AnimationController _pulseController;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _timelineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_closed && mounted) {
          _closed = true;
          Navigator.of(context).pop(true);
        }
      });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();

    _timelineController.forward();
  }

  @override
  void dispose() {
    _timelineController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  int _stageFor(double t) {
    if (t < 1.0 / 3.0) return 0; // 0-1s
    if (t < 2.0 / 3.0) return 1; // 1-2s
    return 2; // 2-3s
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: AnimatedBuilder(
        animation: Listenable.merge([_timelineController, _pulseController]),
        builder: (context, _) {
          final t = _timelineController.value;
          final pulse = _pulseController.value;
          final stage = _stageFor(t);
          final isDone = stage == 2;
          final stage2Progress = ((t - 1.0 / 3.0) * 3.0).clamp(0.0, 1.0);

          final String title;
          final String subtitle;
          switch (stage) {
            case 0:
              title = 'Disconnecting Kyra...';
              subtitle = 'Closing active wellness link';
            case 1:
              title = 'Disconnecting Kyra...';
              subtitle = 'Separating Bluetooth signal';
            default:
              title = 'Kyra Disconnected';
              subtitle = 'Your device has been safely disconnected.';
          }

          return Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            decoration: BoxDecoration(
              color: AppColors.creamWhite,
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.7),
                radius: 1.1,
                colors: [
                  AppColors.paleGreenCard,
                  AppColors.creamWhite,
                ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.borderGrey),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadowColor,
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 196,
                  height: 128,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Stage 1: Shrinking waves + breaking connection line
                      if (stage == 1)
                        CustomPaint(
                          size: const Size(196, 128),
                          painter: _DisconnectBridgePainter(
                            shrinkProgress: stage2Progress,
                            color: AppColors.accentCoral,
                          ),
                        ),

                      // Phone <-> Kyra device row during stages 0 & 1
                      if (!isDone)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Phone node
                            Opacity(
                              opacity: stage == 1
                                  ? (1.0 - stage2Progress * 0.45)
                                  : 1.0,
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: AppColors.pureWhite,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.borderGrey,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.smartphone_rounded,
                                  size: 24,
                                  color: AppColors.textMedium,
                                ),
                              ),
                            ),

                            // Center pulsing Bluetooth indicator (fades in stage 1)
                            Opacity(
                              opacity: stage == 1
                                  ? (1.0 - stage2Progress * 0.85)
                                  : 1.0,
                              child: Transform.scale(
                                scale: stage == 0
                                    ? 1.0 + 0.14 * math.sin(pulse * math.pi * 2)
                                    : 1.0 - stage2Progress * 0.25,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppColors.babyPink,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.accentCoral
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.bluetooth_rounded,
                                    size: 18,
                                    color: AppColors.accentCoral,
                                  ),
                                ),
                              ),
                            ),

                            // Kyra wearable node
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.blushPinkLight,
                                  width: 1.4,
                                ),
                              ),
                              child: const Icon(
                                Icons.watch_rounded,
                                size: 26,
                                color: AppColors.accentPink,
                              ),
                            ),
                          ],
                        ),

                      // Stage 2: Idle Kyra device + subtle disconnected checkmark
                      if (isDone)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.75, end: 1.0),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutBack,
                          builder: (_, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 82,
                                height: 82,
                                decoration: BoxDecoration(
                                  color: AppColors.pureWhite,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.borderGrey,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.watch_off_outlined,
                                  size: 34,
                                  color: AppColors.textMedium,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: -2,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: AppColors.paleGreenCard,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.darkGreen,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: AppColors.darkGreen,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Column(
                    key: ValueKey(stage),
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: isDone
                              ? AppColors.darkGreen
                              : AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DisconnectBridgePainter extends CustomPainter {
  final double shrinkProgress;
  final Color color;

  _DisconnectBridgePainter({
    required this.shrinkProgress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final leftStart = 56.0;
    final rightEnd = size.width - 60.0;
    final mid = (leftStart + rightEnd) / 2;

    // Breaking gap grows from 0 to 26 px as signal separates
    final halfGap = 6.0 + shrinkProgress * 22.0;
    final lineAlpha = (1.0 - shrinkProgress * 0.85).clamp(0.0, 1.0);

    final linePaint = Paint()
      ..color = color.withValues(alpha: lineAlpha * 0.65)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    if (mid - halfGap > leftStart) {
      canvas.drawLine(
        Offset(leftStart, cy),
        Offset(mid - halfGap, cy),
        linePaint,
      );
    }
    if (rightEnd > mid + halfGap) {
      canvas.drawLine(
        Offset(mid + halfGap, cy),
        Offset(rightEnd, cy),
        linePaint,
      );
    }

    // Shrinking wave ring around center
    final waveRadius = (36.0 * (1.0 - shrinkProgress)).clamp(6.0, 36.0);
    final wavePaint = Paint()
      ..color = color.withValues(alpha: lineAlpha * 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawCircle(Offset(mid, cy), waveRadius, wavePaint);
  }

  @override
  bool shouldRepaint(covariant _DisconnectBridgePainter oldDelegate) {
    return oldDelegate.shrinkProgress != shrinkProgress ||
        oldDelegate.color != color;
  }
}
