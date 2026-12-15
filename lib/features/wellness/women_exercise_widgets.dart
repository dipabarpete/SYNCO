import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';

import '../../core/theme/app_colors.dart';
import 'women_exercise_model.dart';

class WomenExerciseLottieBadge extends StatefulWidget {
  final String? assetPath;
  final double size;
  final double borderRadius;
  final double playbackSpeed;
  final bool isPlaying;
  final bool showLeafPlaceholder;

  const WomenExerciseLottieBadge({
    super.key,
    required this.assetPath,
    this.size = 96,
    this.borderRadius = 20,
    this.playbackSpeed = 1.0,
    this.isPlaying = true,
    this.showLeafPlaceholder = false,
  });

  @override
  State<WomenExerciseLottieBadge> createState() =>
      _WomenExerciseLottieBadgeState();
}

class _WomenExerciseLottieBadgeState extends State<WomenExerciseLottieBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hasComposition = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant WomenExerciseLottieBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.assetPath != widget.assetPath ||
        oldWidget.playbackSpeed != widget.playbackSpeed) {
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    if (!_hasComposition || !mounted) return;
    final disabled = MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    if (disabled || !widget.isPlaying) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.assetPath;
    final usePlaceholder =
        widget.showLeafPlaceholder || path == null || path.trim().isEmpty;

    return Container(
      width: widget.size,
      height: widget.size,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: usePlaceholder
            ? AppColors.paleGreenCard
            : AppColors.creamWhite,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: usePlaceholder
              ? AppColors.darkGreen.withValues(alpha: 0.14)
              : AppColors.borderGrey.withValues(alpha: 0.7),
        ),
      ),
      child: usePlaceholder
          ? _LeafPlaceholder(size: widget.size * 0.36)
          : RepaintBoundary(
              child: Lottie.asset(
                path,
                controller: _controller,
                fit: BoxFit.contain,
                repeat: true,
                onLoaded: (composition) {
                  final speed = widget.playbackSpeed <= 0
                      ? 1.0
                      : widget.playbackSpeed;
                  final ms = (composition.duration.inMilliseconds / speed)
                      .round()
                      .clamp(400, 60000);
                  _controller.duration = Duration(milliseconds: ms);
                  _hasComposition = true;
                  _syncPlayback();
                },
                errorBuilder: (_, _, _) =>
                    _LeafPlaceholder(size: widget.size * 0.36),
              ),
            ),
    );
  }
}

class _LeafPlaceholder extends StatelessWidget {
  final double size;

  const _LeafPlaceholder({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Icon(
          Icons.eco_outlined,
          size: size.clamp(22.0, 44.0),
          color: AppColors.darkGreen,
        ),
      ),
    );
  }
}

class WomenExerciseDetailSheet extends StatefulWidget {
  final WomenExercise exercise;
  final String? decorationAssetPath;

  const WomenExerciseDetailSheet({
    super.key,
    required this.exercise,
    this.decorationAssetPath,
  });

  @override
  State<WomenExerciseDetailSheet> createState() =>
      _WomenExerciseDetailSheetState();
}

class _WomenExerciseDetailSheetState extends State<WomenExerciseDetailSheet> {
  Timer? _timer;
  late int _totalSeconds;
  late int _remainingSeconds;
  bool _isRunning = false;
  bool _hasStarted = false;
  bool _isCompleted = false;

  @override
  void initState() {
    super.initState();
    _totalSeconds = (widget.exercise.durationMinutes * 60).clamp(30, 3600);
    _remainingSeconds = _totalSeconds;
  }

  @override
  void dispose() {
    _timer?.cancel();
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
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
          _isCompleted = true;
        });
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
    });
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = _totalSeconds;
      _isRunning = false;
      _hasStarted = false;
      _isCompleted = false;
    });
  }

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    final progress = _totalSeconds > 0
        ? 1.0 - (_remainingSeconds / _totalSeconds)
        : 0.0;
    final lottieShouldPlay = _isRunning || (!_hasStarted && !_isCompleted);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.creamWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.94,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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

                  // Large looping Lottie in cream rounded area
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.shadowColor,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: WomenExerciseLottieBadge(
                        assetPath: ex.lottieAssetPath,
                        size: 168,
                        borderRadius: 24,
                        playbackSpeed: ex.playbackSpeed,
                        isPlaying: lottieShouldPlay,
                        showLeafPlaceholder: ex.textOnly,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Serif title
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

                  // Chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DetailChip(
                        icon: Icons.schedule_rounded,
                        label: '${ex.durationMinutes} min',
                        bgColor: AppColors.babyPink,
                        iconColor: AppColors.accentPink,
                      ),
                      _DetailChip(
                        icon: Icons.spa_outlined,
                        label: ex.level,
                        bgColor: AppColors.paleGreenCard,
                        iconColor: AppColors.darkGreen,
                      ),
                      _DetailChip(
                        icon: Icons.category_outlined,
                        label: ex.category.label,
                        bgColor: const Color(0xFFFFF4E8),
                        iconColor: AppColors.accentOrange,
                      ),
                      if (ex.textOnly)
                        const _DetailChip(
                          icon: Icons.eco_outlined,
                          label: 'Text only',
                          bgColor: AppColors.paleGreenCard,
                          iconColor: AppColors.darkGreen,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Timer card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.paleGreenCard,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.shadowColor,
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        if (_isCompleted) ...[
                          if (widget.decorationAssetPath != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: WomenExerciseLottieBadge(
                                assetPath: widget.decorationAssetPath,
                                size: 84,
                                borderRadius: 20,
                                isPlaying: true,
                              ),
                            ),
                          Text(
                            'Well done. Take a slow breath.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ] else ...[
                          SizedBox(
                            width: 124,
                            height: 124,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 124,
                                  height: 124,
                                  child: CircularProgressIndicator(
                                    value: progress.clamp(0.0, 1.0),
                                    strokeWidth: 8,
                                    backgroundColor: AppColors.babyPink,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      AppColors.accentPink,
                                    ),
                                    strokeCap: StrokeCap.round,
                                  ),
                                ),
                                Text(
                                  _formatTime(_remainingSeconds),
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: _isRunning
                                      ? _pauseTimer
                                      : _startOrResume,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentPink,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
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
                                    borderRadius: BorderRadius.circular(999),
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
                  const SizedBox(height: 16),

                  // Numbered Steps
                  Text(
                    'How to do it',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int i = 0; i < ex.steps.length; i++) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                            const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Benefits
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

                  // Soft coral-tinted caution box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.accentCoral.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.accentCoral.withValues(alpha: 0.3),
                      ),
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
            );
          },
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;

  const _DetailChip({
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
