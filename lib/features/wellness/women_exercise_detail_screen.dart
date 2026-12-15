import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';

import '../../core/theme/app_colors.dart';
import 'women_exercise_model.dart';

class WomenExerciseDetailScreen extends StatefulWidget {
  final WomenExercise exercise;
  final String heroTag;
  final String? decorationAssetPath;

  const WomenExerciseDetailScreen({
    super.key,
    required this.exercise,
    required this.heroTag,
    this.decorationAssetPath,
  });

  @override
  State<WomenExerciseDetailScreen> createState() =>
      _WomenExerciseDetailScreenState();
}

class _WomenExerciseDetailScreenState extends State<WomenExerciseDetailScreen>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late int _totalSeconds;
  late int _remainingSeconds;
  bool _isRunning = false;
  bool _hasStarted = false;
  bool _isCompleted = false;

  late final AnimationController _lottieController;
  bool _hasComposition = false;

  @override
  void initState() {
    super.initState();
    _totalSeconds = (widget.exercise.durationMinutes * 60).clamp(30, 3600);
    _remainingSeconds = _totalSeconds;
    _lottieController = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLottiePlayback();
  }

  void _syncLottiePlayback() {
    if (!_hasComposition || !mounted) return;
    final disabled = MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    final shouldPlay = _isRunning || (!_hasStarted && !_isCompleted);
    if (disabled || !shouldPlay) {
      _lottieController.stop();
    } else if (!_lottieController.isAnimating) {
      _lottieController.repeat();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lottieController.dispose();
    super.dispose();
  }

  void _startOrResume() {
    if (_isCompleted) {
      _resetTimer();
    }
    _timer?.cancel();
    setState(() {
      _isRunning = true;
      _hasStarted = true;
      _isCompleted = false;
    });
    _syncLottiePlayback();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        HapticFeedback.mediumImpact();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
          _isCompleted = true;
        });
        _syncLottiePlayback();
      } else {
        final next = _remainingSeconds - 1;
        if (next <= 5) {
          HapticFeedback.selectionClick();
        }
        setState(() => _remainingSeconds = next);
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _isRunning = false);
    _syncLottiePlayback();
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = _totalSeconds;
      _isRunning = false;
      _hasStarted = false;
      _isCompleted = false;
    });
    _syncLottiePlayback();
  }

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenHeight * 0.48).clamp(280.0, 440.0);
    final progress = _totalSeconds > 0
        ? (1.0 - (_remainingSeconds / _totalSeconds)).clamp(0.0, 1.0)
        : 0.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: Stack(
          children: [
            // 1. Edge-to-edge Top Hero Area (~48% height)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: heroHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.paleGreenCard,
                      AppColors.creamWhite,
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(32),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
                    child: Hero(
                      tag: widget.heroTag,
                      child: ex.hasLottie
                          ? RepaintBoundary(
                              child: Lottie.asset(
                                ex.lottieAssetPath!,
                                controller: _lottieController,
                                fit: BoxFit.contain,
                                repeat: true,
                                onLoaded: (composition) {
                                  final speed = ex.playbackSpeed <= 0
                                      ? 1.0
                                      : ex.playbackSpeed;
                                  final ms =
                                      (composition.duration.inMilliseconds /
                                              speed)
                                          .round()
                                          .clamp(400, 60000);
                                  _lottieController.duration =
                                      Duration(milliseconds: ms);
                                  _hasComposition = true;
                                  _syncLottiePlayback();
                                },
                                errorBuilder: (_, _, _) => const Center(
                                  child: Icon(
                                    Icons.eco_outlined,
                                    size: 72,
                                    color: AppColors.darkGreen,
                                  ),
                                ),
                              ),
                            )
                          : const Center(
                              child: Icon(
                                Icons.eco_outlined,
                                size: 72,
                                color: AppColors.darkGreen,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),

            // 2. Floating Back Button (white circle + soft shadow)
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16, top: 8),
                  child: Material(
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
                ),
              ),
            ),

            // 3. Draggable Bottom Sheet
            DraggableScrollableSheet(
              initialChildSize: 0.55,
              minChildSize: 0.50,
              maxChildSize: 0.92,
              builder: (context, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowColor,
                        blurRadius: 16,
                        offset: Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 44,
                              height: 4,
                              decoration: BoxDecoration(
                                color: AppColors.borderGrey,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Title
                          Text(
                            ex.name,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Chips (time, level, benefit)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _HeroDetailChip(
                                icon: Icons.schedule_rounded,
                                label: '${ex.durationMinutes} min',
                                bgColor: AppColors.babyPink,
                                iconColor: AppColors.accentPink,
                              ),
                              _HeroDetailChip(
                                icon: Icons.spa_outlined,
                                label: ex.level,
                                bgColor: AppColors.paleGreenCard,
                                iconColor: AppColors.darkGreen,
                              ),
                              _HeroDetailChip(
                                icon: Icons.favorite_border_rounded,
                                label: ex.category.label,
                                bgColor: const Color(0xFFFFF4E8),
                                iconColor: AppColors.accentOrange,
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Large Circular Timer + Controls
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.paleGreenCard,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Column(
                              children: [
                                if (_isCompleted) ...[
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 44,
                                    color: AppColors.accentPink,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Well done 🌸',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkGreen,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Take a slow breath and notice how your body feels.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      color: AppColors.textMedium,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ] else ...[
                                  SizedBox(
                                    width: 148,
                                    height: 148,
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween<double>(end: progress),
                                      duration:
                                          const Duration(milliseconds: 300),
                                      builder: (context, animatedValue, _) {
                                        return CustomPaint(
                                          painter: _TimerRingPainter(
                                            progress: animatedValue,
                                            trackColor: AppColors.babyPink,
                                            progressColor: AppColors.accentPink,
                                          ),
                                          child: Center(
                                            child: Text(
                                              _formatTime(_remainingSeconds),
                                              style:
                                                  GoogleFonts.playfairDisplay(
                                                fontSize: 30,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textDark,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 48,
                                        child: ElevatedButton.icon(
                                          onPressed: _isRunning
                                              ? _pauseTimer
                                              : _startOrResume,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                AppColors.accentPink,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                          icon: Icon(
                                            _isRunning
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                          ),
                                          label: Text(
                                            _isRunning
                                                ? 'Pause'
                                                : (_isCompleted
                                                    ? 'Start again'
                                                    : (_hasStarted
                                                        ? 'Resume'
                                                        : 'Start')),
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      height: 48,
                                      child: OutlinedButton.icon(
                                        onPressed: _resetTimer,
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.darkGreen,
                                          side: BorderSide(
                                            color: AppColors.darkGreen
                                                .withValues(alpha: 0.3),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.refresh_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          'Reset',
                                          style: GoogleFonts.inter(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // How to do it
                          Text(
                            'How to do it',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.creamWhite.withValues(
                                alpha: 0.75,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (int i = 0; i < ex.steps.length; i++) ...[
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        alignment: Alignment.center,
                                        decoration: const BoxDecoration(
                                          color: AppColors.babyPink,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${i + 1}',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          ex.steps[i],
                                          style: GoogleFonts.inter(
                                            fontSize: 13.5,
                                            height: 1.5,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (i < ex.steps.length - 1)
                                    const SizedBox(height: 12),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          if (ex.benefits.trim().isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.paleGreenCard,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.eco_outlined,
                                    size: 20,
                                    color: AppColors.darkGreen,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      ex.benefits,
                                      style: GoogleFonts.inter(
                                        fontSize: 13.5,
                                        height: 1.45,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.accentCoral.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                  color: AppColors.accentCoral,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    ex.caution,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textDark,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  _TimerRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 10) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}

class _HeroDetailChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;

  const _HeroDetailChip({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
