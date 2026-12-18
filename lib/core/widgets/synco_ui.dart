import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

/// Decorative flower placement spec using assets from `assets/flowers/`.
class SyncoFlowerPlacement {
  final String assetPath;
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final double opacity;

  const SyncoFlowerPlacement({
    required this.assetPath,
    this.top,
    this.bottom,
    this.left,
    this.right,
    this.size = 96,
    this.opacity = 0.85,
  });
}

/// Soft airy background with a gentle radial glow in SYNCO's existing palette
/// and non-interactive hand-drawn flowers at edges/corners.
class SyncoFloralBackground extends StatelessWidget {
  final Widget child;
  final bool showFlowers;
  final List<SyncoFlowerPlacement>? customFlowers;

  const SyncoFloralBackground({
    super.key,
    required this.child,
    this.showFlowers = true,
    this.customFlowers,
  });

  // At most 2 flowers in empty corners, safely below the status bar.
  static const List<SyncoFlowerPlacement> defaultFlowers = [
    SyncoFlowerPlacement(
      assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
      top: 56,
      right: -34,
      size: 100,
      opacity: 0.65,
    ),
    SyncoFlowerPlacement(
      assetPath: 'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
      bottom: -22,
      left: -24,
      size: 98,
      opacity: 0.65,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final flowers = (customFlowers ?? defaultFlowers).take(2).toList();

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.creamWhite,
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.5),
          radius: 1.15,
          colors: [
            AppColors.blushPinkLight.withValues(alpha: 0.65),
            AppColors.creamWhite,
          ],
          stops: const [0.0, 0.85],
        ),
      ),
      child: Stack(
        children: [
          if (showFlowers)
            ...flowers.map(
              (f) => Positioned(
                top: f.top,
                bottom: f.bottom,
                left: f.left,
                right: f.right,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: f.opacity,
                    child: Image.asset(
                      f.assetPath,
                      width: f.size,
                      height: f.size,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

/// Large rounded card matching the airy editorial style using SYNCO's palette.
class SyncoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Color? borderColor;

  const SyncoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.radius = 24,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: (color ?? AppColors.paleGreenCard).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? AppColors.borderGrey,
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Primary pill-shaped CTA button in SYNCO's existing gradient.
class SyncoPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? trailingIcon;

  const SyncoPillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.trailingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: enabled ? AppColors.primaryGradient : null,
          color: enabled ? null : AppColors.borderGrey,
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: AppColors.accentPink.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: ElevatedButton(
          onPressed: enabled ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          child: isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.textDark,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: enabled ? AppColors.textDark : AppColors.textLight,
                        ),
                      ),
                    ),
                    if (trailingIcon != null) ...[
                      const SizedBox(width: 8),
                      Icon(
                        trailingIcon,
                        size: 20,
                        color: enabled ? AppColors.textDark : AppColors.textLight,
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Secondary pill-shaped button with soft outline.
class SyncoSecondaryPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;

  const SyncoSecondaryPillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.creamWhite,
          side: const BorderSide(
            color: AppColors.darkGreen,
            width: 1.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular airy back button for top-left navigation.
class SyncoBackButton extends StatelessWidget {
  final VoidCallback? onTap;

  const SyncoBackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pureWhite.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: AppColors.shadowColor,
      child: InkWell(
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.softPurple.withValues(alpha: 0.18),
            ),
          ),
          child: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: AppColors.textDark,
          ),
        ),
      ),
    );
  }
}

/// Consistent loading, empty, and error state card.
class SyncoStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isLoading;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SyncoStateView({
    super.key,
    this.icon = Icons.spa_rounded,
    required this.title,
    required this.subtitle,
    this.isLoading = false,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SyncoCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLoading)
                const CircularProgressIndicator(color: AppColors.accentPink)
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: const BoxDecoration(
                    color: AppColors.babyPink,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 32, color: AppColors.accentPink),
                ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: AppColors.textMedium,
                  height: 1.4,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                SyncoPillButton(label: actionLabel!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Consistent section header with serif title and optional muted subtitle.
class SyncoSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SyncoSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle!,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.sm),
          trailing!,
        ],
      ],
    );
  }
}

/// Compact palette status pill for badges across screens.
class SyncoStatusBadge extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const SyncoStatusBadge({
    super.key,
    required this.label,
    this.backgroundColor = AppColors.successBg,
    this.foregroundColor = AppColors.success,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: foregroundColor,
        ),
      ),
    );
  }
}

/// Standard SYNCO snackbar helper.
void showSyncoSnackBar(
  BuildContext context, {
  required String message,
  bool isError = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppColors.pureWhite,
        ),
      ),
      backgroundColor: isError ? AppColors.error : AppColors.darkGreen,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
    ),
  );
}
