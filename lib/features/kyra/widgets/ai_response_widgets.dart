import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import '../../../core/theme/app_colors.dart';
import '../../pink_corner/data/report_learn_plan_content.dart';
import '../../wellness/women_exercise_model.dart';
import '../models/food_analysis_result.dart';

/// Soft rounded container (radius 24) used for structured AI response sections.
class AiResponseCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final Color backgroundColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;

  const AiResponseCard({
    super.key,
    this.title,
    required this.child,
    this.backgroundColor = AppColors.pureWhite,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor ?? AppColors.borderGrey),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null && title!.isNotEmpty) ...[
            Text(
              title!,
              style: GoogleFonts.playfairDisplay(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

/// Large pill badge indicating personalized food suitability:
/// green = good, amber = okay, soft red = avoid.
class VerdictPill extends StatelessWidget {
  final FoodVerdict verdict;

  const VerdictPill({super.key, required this.verdict});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (verdict) {
      FoodVerdict.good => (
          const Color(0xFFEAF5EA),
          const Color(0xFF2D6A35),
          Icons.check_circle_rounded,
        ),
      FoodVerdict.okay => (
          const Color(0xFFFFF4E0),
          const Color(0xFFA66B00),
          Icons.info_rounded,
        ),
      FoodVerdict.avoid => (
          const Color(0xFFFFECEA),
          const Color(0xFFC94433),
          Icons.warning_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              verdict.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact pastel tile showing a single macro or nutrient value.
class NutritionTile extends StatelessWidget {
  final String label;
  final String value;
  final Color backgroundColor;

  const NutritionTile({
    super.key,
    required this.label,
    required this.value,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chat message bubble: user messages in soft pink, Kyra messages in white
/// with a gentle shadow and clean sanitized text (no raw `**`).
class ChatBubble extends StatelessWidget {
  final bool isUser;
  final String text;
  final Widget? avatar;
  final Widget? footer;
  final double bottomSpacing;

  const ChatBubble({
    super.key,
    required this.isUser,
    required this.text,
    this.avatar,
    this.footer,
    this.bottomSpacing = 14,
  });

  @override
  Widget build(BuildContext context) {
    final cleanText = sanitizeAiText(text);

    return Container(
      margin: EdgeInsets.only(bottom: bottomSpacing),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser && avatar != null) ...[
            avatar!,
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? AppColors.babyPink : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(22).copyWith(
                      bottomLeft:
                          isUser ? const Radius.circular(22) : const Radius.circular(6),
                      bottomRight:
                          isUser ? const Radius.circular(6) : const Radius.circular(22),
                    ),
                    border: Border.all(
                      color: isUser
                          ? AppColors.blushPinkLight
                          : AppColors.borderGrey.withValues(alpha: 0.8),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadowColor,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    cleanText,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: AppColors.textDark,
                      height: 1.5,
                    ).copyWith(
                      fontFamilyFallback: const [
                        'Noto Sans Devanagari',
                        'sans-serif',
                      ],
                    ),
                  ),
                ),
                if (footer != null) footer!,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated 3-dot typing indicator for Kyra AI responses.
class TypingIndicator extends StatefulWidget {
  final Color dotColor;

  const TypingIndicator({
    super.key,
    this.dotColor = AppColors.accentPink,
  });

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final phase = (_controller.value - i * 0.2) % 1.0;
              final bounce = phase < 0.5 ? phase * 2 : (1.0 - phase) * 2;
              return Padding(
                padding: EdgeInsets.only(right: i < 2 ? 5 : 0),
                child: Transform.translate(
                  offset: Offset(0, -3.5 * bounce),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: widget.dotColor
                          .withValues(alpha: 0.45 + 0.55 * bounce),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// Horizontal scrollable suggestion chips used above the Kyra chat input bar.
class SuggestionChips extends StatelessWidget {
  final List<String> suggestions;
  final bool enabled;
  final ValueChanged<String> onSelected;

  const SuggestionChips({
    super.key,
    required this.suggestions,
    required this.onSelected,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: suggestions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final label = suggestions[index];
          return GestureDetector(
            onTap: enabled ? () => onSelected(label) : null,
            child: Container(
              height: 38,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.pureWhite.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.borderGrey.withValues(alpha: 0.75),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.shadowColor,
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: enabled ? AppColors.textDark : AppColors.textLight,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Tappable exercise recommendation card inside Kyra chat.
class ExerciseChatCard extends StatelessWidget {
  final WomenExercise exercise;
  final VoidCallback onStart;

  const ExerciseChatCard({
    super.key,
    required this.exercise,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final lottiePath = exercise.lottieFile != null && exercise.lottieFile!.isNotEmpty
        ? 'assets/lottie/${exercise.lottieFile}'
        : null;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.85)),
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
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.babyPink.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: lottiePath != null
                  ? Lottie.asset(
                      lottiePath,
                      fit: BoxFit.contain,
                      animate: false,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.self_improvement_rounded,
                        color: AppColors.accentPink,
                        size: 26,
                      ),
                    )
                  : const Icon(
                      Icons.self_improvement_rounded,
                      color: AppColors.accentPink,
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _MiniTag('${exercise.durationMinutes} min'),
                    _MiniTag(exercise.level),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onStart,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPink,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              'Start',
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

class _MiniTag extends StatelessWidget {
  final String text;
  const _MiniTag(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.creamWhite,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.7)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.darkGreen,
        ),
      ),
    );
  }
}

/// Today's meals card sourced from the user's Report Plan inside Kyra chat.
class MealChatCard extends StatelessWidget {
  final DayMealPlan? mealPlan;
  final String? holdReason;
  final bool showFullPlanButton;
  final VoidCallback? onOpenFullPlan;

  const MealChatCard({
    super.key,
    this.mealPlan,
    this.holdReason,
    this.showFullPlanButton = true,
    this.onOpenFullPlan,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.85)),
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
        children: [
          if (holdReason != null && holdReason!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                holdReason!,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: AppColors.accentCoral,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else if (mealPlan != null) ...[
            Row(
              children: [
                Text(
                  "Today's Meals",
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(width: 8),
                _MiniTag(mealPlan!.day),
              ],
            ),
            const SizedBox(height: 10),
            _MealRow(label: 'Breakfast', value: mealPlan!.breakfast),
            _MealRow(label: 'Lunch', value: mealPlan!.lunch),
            _MealRow(label: 'Snack', value: mealPlan!.snack),
            _MealRow(label: 'Dinner', value: mealPlan!.dinner),
          ],
          if (showFullPlanButton && onOpenFullPlan != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onOpenFullPlan,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.darkGreen,
                  side: const BorderSide(color: AppColors.borderGrey),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  'View full weekly plan',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final String label;
  final String value;

  const _MealRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textDark,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
