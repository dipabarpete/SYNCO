import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../core/providers/notification_providers.dart';
import '../../core/models/app_notification.dart';
import '../auth/providers/auth_provider.dart';
import '../doctor/screens/consultation_chat_screen.dart';
import '../doctor/screens/patient_consultation_screen.dart';
import '../doctor_dashboard/screens/consultation_room_screen.dart';
import '../home/widgets/upcoming_reminders_card.dart';
import '../../models/user_profile.dart';

/// Maps known notification icon codepoints to const [Icons] values so that
/// the Flutter Web release tree-shaker can include them correctly.
IconData _iconFromCode(int code) {
  switch (code) {
    case 0xe0b0: return Icons.calendar_today;
    case 0xe86c: return Icons.check_circle;
    case 0xe14c: return Icons.cancel;
    case 0xe88e: return Icons.info;
    case 0xe7fc: return Icons.person;
    case 0xe0be: return Icons.chat_bubble;
    case 0xe62a: return Icons.favorite;
    default:     return Icons.notifications;
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  /// Routes a tapped notification to its destination. Consultation reminders
  /// carry a `consultation:<appointmentId>` payload and open the same room
  /// from either the doctor or the patient side.
  void _handleTap(BuildContext context, WidgetRef ref, AppNotification item) {
    final payload = item.payload;
    if (payload == null) return;

    if (payload.startsWith('chat:')) {
      final chatId = payload.split(':')[1];
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ConsultationChatScreen(
            chatId: chatId,
            patientName: 'Doctor', // The chat screen will load data anyway
          ),
        ),
      );
      return;
    }

    if (payload.startsWith('consultation:')) {
      final appointmentId = payload.split(':').last;
      if (appointmentId.isEmpty) return;
      final role = ref.read(authNotifierProvider).userProfile?.role ??
          UserRole.user;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => role == UserRole.doctor
              ? DoctorConsultationRoomScreen(appointmentId: appointmentId)
              : PatientConsultationScreen(appointmentId: appointmentId),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(userNotificationsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          customFlowers: const [
            SyncoFlowerPlacement(
              assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
              top: 52,
              right: -24,
              size: 80,
              opacity: 0.55,
            ),
          ],
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      Material(
                        color: AppColors.pureWhite.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.pop(context),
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Notifications',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final user = ref.read(authNotifierProvider).user;
                          if (user != null) {
                            final batch = FirebaseFirestore.instance.batch();
                            final unreadDocs = await FirebaseFirestore.instance
                                .collection('users')
                                .doc(user.id)
                                .collection('notifications')
                                .where('isUnread', isEqualTo: true)
                                .get();

                            for (var doc in unreadDocs.docs) {
                              batch.update(doc.reference, {'isUnread': false});
                            }
                            await batch.commit();

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'All notifications marked as read.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: Text(
                          'Mark all read',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Upcoming reminders',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const UpcomingRemindersCard(),
                        const SizedBox(height: 24),
                        Text(
                          'Activity & Alerts',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 10),
            notificationsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(color: AppColors.accentPink),
                ),
              ),
              error: (e, st) => Center(
                child: Text('Error loading notifications: $e'),
              ),
              data: (notifications) {
                if (notifications.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.paleGreenCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderGrey),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.notifications_none_rounded,
                          size: 32,
                          color: AppColors.darkGreen,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No new notifications',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Alerts about your consultations and community activity will appear here.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: notifications.length,
                  separatorBuilder: (ctx, i) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final item = notifications[i];
                    final isUnread = item.isUnread;

                    return GestureDetector(
                      onTap: () => _handleTap(context, ref, item),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isUnread
                              ? AppColors.babyPink
                              : AppColors.paleGreenCard,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isUnread
                                ? AppColors.accentPink
                                : AppColors.borderGrey,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.shadowColor,
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                          color: Color(int.parse(item.iconColorHex, radix: 16)).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _iconFromCode(item.iconCode),
                          color: Color(int.parse(item.iconColorHex, radix: 16)),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ),
                                Text(
                                  timeago.format(item.createdAt, locale: 'en_short'),
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.textLight,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.subtitle,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.textMedium,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                    );
                  },
                );
              },
            ),
          ],
        ),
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
