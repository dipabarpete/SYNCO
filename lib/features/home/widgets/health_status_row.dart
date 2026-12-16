import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/theme/app_colors.dart';
import '../services/kyra_watch_service.dart';

class HealthStatusRow extends ConsumerStatefulWidget {
  final VoidCallback? onConnectKyraTap;
  final VoidCallback? onConnectedPillTap;
  final VoidCallback? onRetryWatchTap;
  final WatchConnectionSnapshot watchState;

  const HealthStatusRow({
    super.key,
    this.onConnectKyraTap,
    this.onConnectedPillTap,
    this.onRetryWatchTap,
    this.watchState = const WatchConnectionSnapshot(),
  });

  @override
  ConsumerState<HealthStatusRow> createState() => _HealthStatusRowState();
}

class _HealthStatusRowState extends ConsumerState<HealthStatusRow>
    with TickerProviderStateMixin {
  late final AnimationController _disconnectAnim;
  late final AnimationController _mergeAnim;
  late final AnimationController _shakeAnim;
  late final AnimationController _bandPulseAnim;
  late final AnimationController _wordRevealAnim;

  bool get _shouldMerge =>
      widget.watchState.stage == KyraWatchStage.connected &&
      (widget.watchState.dataStatus == KyraWatchDataStatus.offline ||
          widget.watchState.dataStatus == KyraWatchDataStatus.notWorn);

  @override
  void initState() {
    super.initState();
    _disconnectAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _mergeAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
      value: _shouldMerge ? 1.0 : 0.0,
    );
    _shakeAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _bandPulseAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _wordRevealAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    if (_shouldMerge) {
      _bandPulseAnim.repeat();
      _wordRevealAnim.forward();
    }
  }

  @override
  void didUpdateWidget(covariant HealthStatusRow oldWidget) {
    super.didUpdateWidget(oldWidget);

    final wasDisconnecting =
        oldWidget.watchState.stage == KyraWatchStage.disconnecting;
    final isDisconnecting =
        widget.watchState.stage == KyraWatchStage.disconnecting;
    if (!wasDisconnecting && isDisconnecting) {
      _disconnectAnim
        ..reset()
        ..forward();
    } else if (wasDisconnecting && !isDisconnecting) {
      _disconnectAnim.reset();
    }

    if (oldWidget.watchState.stage != KyraWatchStage.failed &&
        widget.watchState.stage == KyraWatchStage.failed) {
      _shakeAnim
        ..reset()
        ..forward();
    }

    final wasMerged = oldWidget.watchState.stage == KyraWatchStage.connected &&
        (oldWidget.watchState.dataStatus == KyraWatchDataStatus.offline ||
            oldWidget.watchState.dataStatus == KyraWatchDataStatus.notWorn);
    final nowMerged = _shouldMerge;

    if (!wasMerged && nowMerged) {
      _mergeAnim.forward();
      _bandPulseAnim.repeat();
      _wordRevealAnim
        ..reset()
        ..forward();
    } else if (wasMerged && !nowMerged) {
      _mergeAnim.reverse();
      _bandPulseAnim.stop();
    }
  }

  @override
  void dispose() {
    _disconnectAnim.dispose();
    _mergeAnim.dispose();
    _shakeAnim.dispose();
    _bandPulseAnim.dispose();
    _wordRevealAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = widget.watchState.stage;
    final isConnected = stage == KyraWatchStage.connected;
    final isConnecting = stage == KyraWatchStage.connecting;
    final isFailed = stage == KyraWatchStage.failed;
    final isDisconnecting = stage == KyraWatchStage.disconnecting;
    final reading = widget.watchState.reading;
    final hasFirestoreError = widget.watchState.hasFirestoreError;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    final String sleepVal;
    final String sleepUnit;
    final String? sleepCaption;

    final String stepsVal;
    final String stepsUnit;
    final String? stepsCaption;

    final String oxygenVal;
    final String oxygenUnit;

    final String hrVal;
    final String hrUnit;
    final String? hrCaption;

    if (!isConnected && !isDisconnecting) {
      sleepVal = '--';
      sleepUnit = 'No data';
      sleepCaption = null;

      stepsVal = '--';
      stepsUnit = 'No data';
      stepsCaption = null;

      oxygenVal = '--';
      oxygenUnit = 'No data';

      hrVal = '--';
      hrUnit = 'No data';
      hrCaption = null;
    } else {
      sleepVal = '0';
      sleepUnit = 'h';
      sleepCaption = 'Not tracked by watch';

      stepsVal = '0';
      stepsUnit = '';
      stepsCaption = 'Not tracked by watch';

      final spo2Ok =
          reading != null && reading.spo2Valid && reading.spo2 != null;
      oxygenVal = spo2Ok ? '${reading.spo2}' : '--';
      oxygenUnit = spo2Ok ? '%' : 'Measuring...';

      final bpmOk = reading != null && reading.bpmValid && reading.bpm != null;
      hrVal = bpmOk ? '${reading.bpm}' : '--';
      hrUnit = bpmOk ? 'BPM' : 'Measuring...';
      hrCaption = bpmOk && (reading.motion?.trim().isNotEmpty ?? false)
          ? reading.motion!.trim()
          : null;
    }

    final cards = <({
      String label,
      String value,
      String unit,
      String? caption,
      Color color,
      Color textColor,
    })>[
      (
        label: 'Avg Sleep',
        value: sleepVal,
        unit: sleepUnit,
        caption: sleepCaption,
        color: AppColors.accentOrange,
        textColor: AppColors.textDark,
      ),
      (
        label: 'Steps',
        value: stepsVal,
        unit: stepsUnit,
        caption: stepsCaption,
        color: AppColors.accentCoral,
        textColor: AppColors.pureWhite,
      ),
      (
        label: 'Oxygen Level',
        value: oxygenVal,
        unit: oxygenUnit,
        caption: null,
        color: AppColors.paleGreenCard,
        textColor: AppColors.darkGreen,
      ),
      (
        label: 'Heart Rate',
        value: hrVal,
        unit: hrUnit,
        caption: hrCaption,
        color: AppColors.accentPink,
        textColor: AppColors.textDark,
      ),
    ];

    final subline = widget.watchState.dataStatus == KyraWatchDataStatus.notWorn
        ? "Kyra is on, but can't read your pulse"
        : "Kyra isn't sending data";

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
            if (kDebugMode && kSimulateWatchConnection && isConnected) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.borderGrey),
                ),
                child: Text(
                  'SIM',
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMedium,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (widget.onConnectKyraTap != null ||
                widget.onConnectedPillTap != null)
              AnimatedBuilder(
                animation: Listenable.merge([_disconnectAnim, _shakeAnim]),
                builder: (context, _) {
                  final t = reducedMotion ? 0.0 : _disconnectAnim.value;
                  final dotScale =
                      isDisconnecting ? (1.0 - t).clamp(0.0, 1.0) : 1.0;
                  final flowerAngle =
                      isDisconnecting ? -t * 1.2 * math.pi : 0.0;
                  final flowerScale = isDisconnecting
                      ? 1.0 - 0.35 * math.sin(t * math.pi)
                      : 1.0;
                  final shakeOffset = reducedMotion
                      ? 0.0
                      : math.sin(_shakeAnim.value * math.pi * 4) *
                          5.0 *
                          (1.0 - _shakeAnim.value);

                  final Color pillBg;
                  final Color pillBorder;
                  final String pillText;
                  final Color pillTextColor;

                  if (isDisconnecting) {
                    pillBg = Color.lerp(
                      AppColors.paleGreenCard,
                      AppColors.babyPink,
                      t,
                    )!;
                    pillBorder = AppColors.accentPink.withValues(alpha: 0.65);
                    pillText = 'Disconnecting...';
                    pillTextColor = AppColors.textDark;
                  } else if (isConnected) {
                    pillBg = AppColors.paleGreenCard;
                    pillBorder =
                        const Color(0xFF2E7D32).withValues(alpha: 0.45);
                    pillText = 'Connected';
                    pillTextColor = AppColors.darkGreen;
                  } else if (isConnecting) {
                    pillBg = AppColors.babyPink;
                    pillBorder = AppColors.accentPink.withValues(alpha: 0.65);
                    pillText = 'Connecting...';
                    pillTextColor = AppColors.textDark;
                  } else if (isFailed) {
                    pillBg = const Color(0xFFFFECEA);
                    pillBorder = AppColors.accentCoral.withValues(alpha: 0.65);
                    pillText = 'Connection failed';
                    pillTextColor = AppColors.accentCoral;
                  } else {
                    pillBg = AppColors.babyPink;
                    pillBorder = AppColors.accentPink.withValues(alpha: 0.65);
                    pillText = 'Connect Kyra';
                    pillTextColor = AppColors.textDark;
                  }

                  return Transform.translate(
                    offset: Offset(shakeOffset, 0),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        onTap: isConnected
                            ? widget.onConnectedPillTap
                            : widget.onConnectKyraTap,
                        borderRadius: BorderRadius.circular(999),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: pillBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: pillBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isConnected || isDisconnecting) ...[
                                Transform.scale(
                                  scale: dotScale,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF2E7D32),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Transform.rotate(
                                angle: flowerAngle,
                                child: Transform.scale(
                                  scale: flowerScale,
                                  child: Opacity(
                                    opacity: isDisconnecting
                                        ? (1.0 - 0.35 * math.sin(t * math.pi))
                                        : 1.0,
                                    child: Image.asset(
                                      'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                                      width: 16,
                                      height: 16,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => Icon(
                                        Icons.local_florist_rounded,
                                        size: 14,
                                        color: isFailed
                                            ? AppColors.accentCoral
                                            : AppColors.accentPink,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                pillText,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: pillTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        if (isFailed && widget.watchState.errorMessage != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.watchState.errorMessage!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.accentCoral,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (widget.onConnectKyraTap != null)
                GestureDetector(
                  onTap: widget.onConnectKyraTap,
                  child: Text(
                    'Try again',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),

        // 4 overlapping Health status cards OR 700ms easeInOut merged band card
        AnimatedBuilder(
          animation: Listenable.merge([
            _disconnectAnim,
            _mergeAnim,
            _bandPulseAnim,
            _wordRevealAnim,
          ]),
          builder: (context, _) {
            final discT = _disconnectAnim.value;
            final mergeT = Curves.easeInOut.transform(_mergeAnim.value);
            final labelsOpacity = (1.0 - mergeT * 2.4).clamp(0.0, 1.0);
            final mergedOverlayOpacity =
                ((mergeT - 0.35) / 0.65).clamp(0.0, 1.0);

            return LayoutBuilder(
              builder: (context, constraints) {
                final totalW = constraints.maxWidth;
                const overlap = 10.0;
                final cardW = (totalW + overlap * 3) / 4;
                const cardH = 92.0;

                return SizedBox(
                  width: totalW,
                  height: cardH,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // 1. The 4 sliding cards
                      for (int i = 0; i < 4; i++)
                        _buildSlidingCard(
                          index: i,
                          card: cards[i],
                          cardW: cardW,
                          cardH: cardH,
                          totalW: totalW,
                          overlap: overlap,
                          mergeT: mergeT,
                          labelsOpacity: labelsOpacity,
                          discT: discT,
                          isDisconnecting: isDisconnecting,
                          reducedMotion: reducedMotion,
                        ),

                      // 2. Smooth blended merged card when offline or notWorn
                      if (mergedOverlayOpacity > 0.01)
                        Positioned.fill(
                          child: Opacity(
                            opacity: mergedOverlayOpacity,
                            child: Semantics(
                              label:
                                  'Please turn on your smart band or wear it properly. $subline',
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.accentOrange,
                                      AppColors.accentCoral,
                                      AppColors.paleGreenCard,
                                      AppColors.accentPink,
                                    ],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: AppColors.shadowColor,
                                      blurRadius: 10,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.creamWhite
                                        .withValues(alpha: 0.86),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      _BandPulseIcon(
                                        pulse: _bandPulseAnim.value,
                                        reducedMotion: reducedMotion,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            _MergedPromptText(
                                              wordProgress:
                                                  _wordRevealAnim.value,
                                              breathProgress:
                                                  _bandPulseAnim.value,
                                              reducedMotion: reducedMotion,
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    subline,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 11,
                                                      color:
                                                          AppColors.textMedium,
                                                    ),
                                                  ),
                                                ),
                                                if (hasFirestoreError &&
                                                    widget.onRetryWatchTap !=
                                                        null)
                                                  GestureDetector(
                                                    onTap:
                                                        widget.onRetryWatchTap,
                                                    child: Text(
                                                      'Retry',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            AppColors.darkGreen,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildSlidingCard({
    required int index,
    required ({
      String label,
      String value,
      String unit,
      String? caption,
      Color color,
      Color textColor,
    }) card,
    required double cardW,
    required double cardH,
    required double totalW,
    required double overlap,
    required double mergeT,
    required double labelsOpacity,
    required double discT,
    required bool isDisconnecting,
    required bool reducedMotion,
  }) {
    final startLeft = index * (cardW - overlap);
    final left = reducedMotion ? startLeft : startLeft * (1.0 - mergeT);
    final width =
        reducedMotion ? cardW : cardW + (totalW - cardW) * mergeT;

    double cardOpacity = reducedMotion ? (1.0 - mergeT) : 1.0;
    double numOpacity = 1.0;
    if (isDisconnecting && !reducedMotion) {
      final localT = ((discT - index * 0.14) / 0.55).clamp(0.0, 1.0);
      cardOpacity *= 1.0 - 0.28 * math.sin(localT * math.pi);
      numOpacity = (1.0 - localT).clamp(0.25, 1.0);
    } else if (isDisconnecting && reducedMotion) {
      numOpacity = (1.0 - discT).clamp(0.3, 1.0);
    }

    final displayValue =
        isDisconnecting && discT > 0.65 ? '--' : card.value;

    return Positioned(
      left: left,
      top: 0,
      width: width,
      height: cardH,
      child: Opacity(
        opacity: cardOpacity.clamp(0.0, 1.0),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
          decoration: BoxDecoration(
            color: card.color,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Opacity(
            opacity: labelsOpacity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  card.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: card.textColor.withValues(alpha: 0.9),
                  ),
                ),
                Opacity(
                  opacity: numOpacity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: Duration(
                          milliseconds: reducedMotion ? 100 : 240,
                        ),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: child,
                        ),
                        child: FittedBox(
                          key: ValueKey(
                            '${card.label}_${displayValue}_${card.unit}',
                          ),
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                displayValue,
                                style: GoogleFonts.inter(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w600,
                                  color: card.textColor,
                                ),
                              ),
                              if (card.unit.isNotEmpty) ...[
                                const SizedBox(width: 3),
                                Text(
                                  card.unit,
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w500,
                                    color:
                                        card.textColor.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (card.caption != null && card.caption!.isNotEmpty)
                        Text(
                          card.caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w500,
                            color: card.textColor.withValues(alpha: 0.72),
                          ),
                        ),
                    ],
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

class _BandPulseIcon extends StatelessWidget {
  final double pulse;
  final bool reducedMotion;

  const _BandPulseIcon({
    required this.pulse,
    required this.reducedMotion,
  });

  @override
  Widget build(BuildContext context) {
    final scale = reducedMotion ? 1.0 : 1.0 + 0.08 * math.sin(pulse * 2 * math.pi);
    final jitterX =
        reducedMotion ? 0.0 : math.sin(pulse * 12 * math.pi) * 1.1;

    return Transform.translate(
      offset: Offset(jitterX, 0),
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.babyPink,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.accentPink.withValues(alpha: 0.45),
            ),
          ),
          child: const Icon(
            Icons.watch_rounded,
            size: 19,
            color: AppColors.darkGreen,
          ),
        ),
      ),
    );
  }
}

class _MergedPromptText extends StatelessWidget {
  final double wordProgress;
  final double breathProgress;
  final bool reducedMotion;

  static const String _message =
      'Please turn on your smart band or wear it properly';

  const _MergedPromptText({
    required this.wordProgress,
    required this.breathProgress,
    required this.reducedMotion,
  });

  @override
  Widget build(BuildContext context) {
    if (reducedMotion) {
      return Text(
        _message,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: AppColors.darkGreen,
          height: 1.2,
        ),
      );
    }

    final words = _message.split(' ');
    final breathingOpacity =
        0.78 + 0.22 * (0.5 + 0.5 * math.sin(breathProgress * 2 * math.pi));

    final richText = Opacity(
      opacity: breathingOpacity,
      child: RichText(
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        text: TextSpan(
          children: List.generate(words.length, (i) {
            final start = i / words.length;
            final end = ((i + 1.5) / words.length).clamp(0.0, 1.0);
            final t = ((wordProgress - start) / (end - start).clamp(0.05, 1.0))
                .clamp(0.0, 1.0);
            return TextSpan(
              text: i == words.length - 1 ? words[i] : '${words[i]} ',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen.withValues(alpha: t),
                height: 1.2,
              ),
            );
          }),
        ),
      ),
    );

    if (wordProgress < 0.99) {
      return richText;
    }

    return Shimmer.fromColors(
      baseColor: AppColors.darkGreen,
      highlightColor: AppColors.accentPink,
      period: const Duration(milliseconds: 2400),
      child: richText,
    );
  }
}
