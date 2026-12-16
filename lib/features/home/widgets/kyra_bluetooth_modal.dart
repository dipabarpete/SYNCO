import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../services/kyra_watch_service.dart';

/// Pink bottom sheet shown when Bluetooth is OFF, denied, or unavailable.
/// Turning Bluetooth on does NOT auto-connect; the user must tap Connect again.
class KyraBluetoothGateSheet extends StatefulWidget {
  final BluetoothGateStatus initialStatus;
  final Future<BluetoothGateStatus> Function() onTurnOnPressed;

  const KyraBluetoothGateSheet({
    super.key,
    required this.initialStatus,
    required this.onTurnOnPressed,
  });

  static Future<void> show(
    BuildContext context, {
    required BluetoothGateStatus initialStatus,
    required Future<BluetoothGateStatus> Function() onTurnOnPressed,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => KyraBluetoothGateSheet(
        initialStatus: initialStatus,
        onTurnOnPressed: onTurnOnPressed,
      ),
    );
  }

  @override
  State<KyraBluetoothGateSheet> createState() => _KyraBluetoothGateSheetState();
}

class _KyraBluetoothGateSheetState extends State<KyraBluetoothGateSheet> {
  bool _busy = false;
  bool _btTurnedOn = false;

  Future<void> _handleTurnOn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!kIsWeb && Platform.isIOS) {
        await launchUrl(Uri.parse('app-settings:'));
      } else {
        final next = await widget.onTurnOnPressed();
        if (mounted && next == BluetoothGateStatus.ready) {
          setState(() => _btTurnedOn = true);
        } else if (mounted && next == BluetoothGateStatus.permissionDenied) {
          await launchUrl(Uri.parse('app-settings:'));
        }
      }
    } catch (_) {
      // User can close and tap Connect Kyra again.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDenied = widget.initialStatus == BluetoothGateStatus.permissionDenied;
    final isUnavailable = widget.initialStatus == BluetoothGateStatus.unavailable;

    final String bodyText;
    if (_btTurnedOn) {
      bodyText = 'Bluetooth is now on. Tap Close, then tap Connect Kyra.';
    } else if (isDenied) {
      bodyText =
          'Bluetooth permission is needed. Allow it in Settings, then tap Connect Kyra again.';
    } else if (isUnavailable) {
      bodyText = 'Bluetooth is unavailable on this device.';
    } else {
      bodyText =
          'Bluetooth is off. Turn on Bluetooth on your phone to connect Kyra.';
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.creamWhite,
        gradient: RadialGradient(
          center: Alignment(0, -0.8),
          radius: 1.2,
          colors: [AppColors.babyPink, AppColors.creamWhite],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        14,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.borderGrey,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.blushPinkLight, width: 1.5),
            ),
            child: Icon(
              _btTurnedOn
                  ? Icons.bluetooth_connected_rounded
                  : Icons.bluetooth_disabled_rounded,
              size: 30,
              color: _btTurnedOn ? AppColors.darkGreen : AppColors.accentPink,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _btTurnedOn
                ? 'Bluetooth is ready'
                : 'Turn on Bluetooth to connect Kyra',
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            bodyText,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: AppColors.textMedium,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          if (!_btTurnedOn && !isUnavailable) ...[
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _busy ? null : _handleTurnOn,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        isDenied ? 'Open Settings' : 'Turn on Bluetooth',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textDark,
                side: const BorderSide(color: AppColors.borderGrey),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(
                'Close',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Connect animation modal with "Connecting..." label and a Cancel button.
/// Returns `true` when completed, or `false` if cancelled by the user.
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
      duration: const Duration(milliseconds: 2800),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_closed && mounted) {
          _closed = true;
          Navigator.of(context).pop(true);
        }
      });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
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
    if (t < 0.3) return 0;
    if (t < 0.7) return 1;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: AnimatedBuilder(
        animation: Listenable.merge([_timelineController, _pulseController]),
        builder: (context, _) {
          final t = _timelineController.value;
          final pulse = reducedMotion ? 0.5 : _pulseController.value;
          final phase = _phaseFor(t);

          final (String title, String subtitle) = switch (phase) {
            0 => ('Connecting...', 'Checking nearby Kyra band'),
            1 => ('Found Kyra...', 'Establishing simulated link'),
            _ => ('Pairing...', 'Preparing live health stream'),
          };

          return Container(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
            decoration: BoxDecoration(
              color: AppColors.creamWhite,
              gradient: const RadialGradient(
                center: Alignment(0.0, -0.7),
                radius: 1.1,
                colors: [AppColors.babyPink, AppColors.creamWhite],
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
                  width: 136,
                  height: 136,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!reducedMotion)
                        CustomPaint(
                          size: const Size(136, 136),
                          painter: _SignalWavePainter(
                            progress: pulse,
                            inward: phase == 2,
                            color: phase == 2
                                ? AppColors.darkGreen
                                : AppColors.accentPink,
                          ),
                        ),
                      SizedBox(
                        width: 100,
                        height: 100,
                        child: CircularProgressIndicator(
                          value: (0.15 + t * 0.85).clamp(0.15, 1.0),
                          strokeWidth: 3.5,
                          backgroundColor:
                              AppColors.borderGrey.withValues(alpha: 0.45),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.accentPink,
                          ),
                        ),
                      ),
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.blushPinkLight,
                            width: 1.8,
                          ),
                        ),
                        child: Icon(
                          phase == 0
                              ? Icons.bluetooth_rounded
                              : Icons.watch_rounded,
                          size: 34,
                          color: AppColors.accentPink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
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
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    if (!_closed) {
                      _closed = true;
                      Navigator.of(context).pop(false);
                    }
                  },
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMedium,
                    ),
                  ),
                ),
                if (kDebugMode && kSimulateWatchConnection)
                  Text(
                    'SIM: simulated connection',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: AppColors.textLight,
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
    const minRadius = 40.0;
    const maxRadius = 66.0;

    for (int i = 0; i < 2; i++) {
      final raw = (progress + i * 0.5) % 1.0;
      final t = inward ? (1.0 - raw) : raw;
      final radius = minRadius + (maxRadius - minRadius) * t;
      final opacity = (1.0 - t).clamp(0.0, 1.0) * 0.45;
      final paint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignalWavePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.inward != inward ||
      oldDelegate.color != color;
}

/// 900 ms disconnect animation where the pulse line between phone and watch
/// breaks into small dots that drift apart and fade.
class KyraDisconnectModal extends StatefulWidget {
  final KyraDisconnectReason reason;

  const KyraDisconnectModal({
    super.key,
    this.reason = KyraDisconnectReason.user,
  });

  static Future<void> show(
    BuildContext context, {
    KyraDisconnectReason reason = KyraDisconnectReason.user,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.30),
      builder: (_) => KyraDisconnectModal(reason: reason),
    );
  }

  @override
  State<KyraDisconnectModal> createState() => _KyraDisconnectModalState();
}

class _KyraDisconnectModalState extends State<KyraDisconnectModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_closed && mounted) {
          _closed = true;
          Navigator.of(context).pop();
        }
      });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final subtitle = switch (widget.reason) {
      KyraDisconnectReason.bluetoothOff => 'Bluetooth turned off, Kyra disconnected',
      KyraDisconnectReason.user => 'Disconnected by you',
    };

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 34),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final fade = reducedMotion ? (1.0 - t * 0.4) : 1.0;

          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              decoration: BoxDecoration(
                color: AppColors.creamWhite,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: AppColors.borderGrey),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.shadowColor,
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 56,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Transform.translate(
                          offset: Offset(reducedMotion ? 0 : -t * 10, 0),
                          child: const Icon(
                            Icons.smartphone_rounded,
                            size: 30,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 96,
                          height: 24,
                          child: CustomPaint(
                            painter: _BreakingPulseLinePainter(
                              progress: reducedMotion ? 1.0 : t,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Transform.translate(
                          offset: Offset(reducedMotion ? 0 : t * 10, 0),
                          child: const Icon(
                            Icons.watch_rounded,
                            size: 30,
                            color: AppColors.accentPink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Disconnecting Kyra...',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BreakingPulseLinePainter extends CustomPainter {
  final double progress;

  _BreakingPulseLinePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    if (progress < 0.25) {
      final lineOpacity = (1.0 - progress / 0.25).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = AppColors.accentPink.withValues(alpha: lineOpacity)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(0, cy), Offset(size.width, cy), paint);
      return;
    }

    final dotT = ((progress - 0.25) / 0.75).clamp(0.0, 1.0);
    final opacity = (1.0 - dotT).clamp(0.0, 1.0);
    final paint = Paint()..color = AppColors.accentPink.withValues(alpha: opacity);
    const dotCount = 6;
    for (int i = 0; i < dotCount; i++) {
      final baseX = (i + 0.5) * (size.width / dotCount);
      final driftX = (i < dotCount / 2 ? -1 : 1) * dotT * 8.0;
      final driftY = math.sin(i * 1.4 + dotT * 3) * dotT * 6.0;
      canvas.drawCircle(
        Offset(baseX + driftX, cy + driftY),
        2.5 * (1.0 - dotT * 0.4),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BreakingPulseLinePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
