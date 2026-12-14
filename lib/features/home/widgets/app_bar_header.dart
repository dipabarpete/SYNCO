import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

class AppBarHeader extends StatelessWidget {
  final String userName;
  final String avatarUrl;
  final bool isPartnerLinked;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onPartnerTap;
  final VoidCallback? onNotificationTap;
  final bool showNotificationBadge;

  const AppBarHeader({
    super.key,
    this.userName = 'User',
    this.avatarUrl = '',
    this.isPartnerLinked = false,
    this.onAvatarTap,
    this.onPartnerTap,
    this.onNotificationTap,
    this.showNotificationBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Circular Profile Avatar (>=48px touch target)
        Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onAvatarTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.primaryGradient,
              ),
              child: ClipOval(
                child: Container(
                  color: AppColors.creamWhite,
                  child: avatarUrl.isNotEmpty
                      ? Image.network(
                          avatarUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _buildFallbackAvatar(),
                        )
                      : _buildFallbackAvatar(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // SYNCO Brand Name
        Text(
          'SYNCO',
          style: GoogleFonts.playfairDisplay(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
            letterSpacing: 1.4,
          ),
        ),

        const Spacer(),

        // Compact Notification Bell
        Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onNotificationTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.paleGreenCard,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderGrey),
                      ),
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        color: AppColors.darkGreen,
                        size: 20,
                      ),
                    ),
                    if (showNotificationBadge)
                      Positioned(
                        right: 1,
                        top: 1,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: AppColors.accentCoral,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.creamWhite,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackAvatar() {
    return const Center(
      child: Icon(
        Icons.person_rounded,
        color: AppColors.darkGreen,
        size: 22,
      ),
    );
  }
}
