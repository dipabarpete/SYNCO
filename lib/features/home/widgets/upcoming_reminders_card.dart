import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/reminder_tile.dart';
import '../../../models/reminder_item.dart';
import '../../../providers/app_providers.dart';
import 'reminder_form_sheet.dart';

class UpcomingRemindersCard extends ConsumerWidget {
  const UpcomingRemindersCard({super.key});

  void _openReminderForm(
    BuildContext context,
    WidgetRef ref, {
    ReminderItem? item,
  }) async {
    final notifier = ref.read(remindersProvider.notifier);
    final notificationOk = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReminderFormSheet(
        initialItem: item,
        onSave: (savedItem) async {
          if (item == null) {
            return await notifier.addReminder(savedItem);
          }
          return await notifier.updateReminder(savedItem);
        },
        onDelete: (id) async => await notifier.deleteReminder(id),
      ),
    );

    if (notificationOk == false && context.mounted) {
      _showNotificationsDisabledMessage(context);
    }
  }

  void _showNotificationsDisabledMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Notifications are disabled. Allow SYNCO notifications in your '
          'device settings so we can remind you about your scheduled '
          'health reminders.',
        ),
        backgroundColor: AppColors.accentPink,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.borderGrey,
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Title Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: AppColors.babyPink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.alarm_rounded,
                  size: 16,
                  color: AppColors.accentPink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Upcoming Reminders',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 2. List of Pastel Reminder Cards
          if (reminders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Center(
                child: Text(
                  'No reminders scheduled yet.\nTap below to add your first reminder! 🌸',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textMedium,
                  ),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reminders.length,
              itemBuilder: (ctx, index) {
                final item = reminders[index];
                return ReminderTile(
                  item: item,
                  onToggle: (val) async {
                    final ok = await ref
                        .read(remindersProvider.notifier)
                        .toggleReminder(item.id);
                    if (!ok && context.mounted) {
                      _showNotificationsDisabledMessage(context);
                    }
                  },
                  onTap: () => _openReminderForm(context, ref, item: item),
                );
              },
            ),
          const SizedBox(height: 8),

          // 3. Full-Width Add Reminder Pill Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openReminderForm(context, ref),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.babyPink,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.accentPink.withValues(alpha: 0.6),
                      width: 1.1,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadowColor,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.add_rounded,
                        size: 20,
                        color: AppColors.textDark,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Add Reminder',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
