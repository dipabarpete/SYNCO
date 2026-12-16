import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/app_providers.dart';
import '../models/appointment.dart';
import '../models/doctor.dart';
import 'booking_prescription_section.dart';

const String _kMeetConsentPrefKey = 'synco_meet_consent_accepted_at';

/// Redesigned patient-facing appointments view used in the Consult Bookings tab
/// and `MyAppointmentsScreen`.
class ConsultAppointmentsView extends ConsumerStatefulWidget {
  final VoidCallback onFindDoctorTap;

  const ConsultAppointmentsView({super.key, required this.onFindDoctorTap});

  @override
  ConsumerState<ConsultAppointmentsView> createState() =>
      _ConsultAppointmentsViewState();
}

class _ConsultAppointmentsViewState
    extends ConsumerState<ConsultAppointmentsView>
    with SingleTickerProviderStateMixin {
  int _segment = 0; // 0: Upcoming, 1: Past
  Timer? _countdownTicker;
  Map<String, AppointmentStatus> _lastStatuses = {};
  List<Appointment>? _cachedAppointments;
  bool _showFlowerPop = false;
  late final AnimationController _popController;

  @override
  void initState() {
    super.initState();
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _countdownTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    _popController.dispose();
    super.dispose();
  }

  void _syncRemindersAndConfirmation(List<Appointment> list) {
    final nextMap = <String, AppointmentStatus>{};
    var newlyConfirmed = false;

    for (final a in list) {
      nextMap[a.id] = a.status;
      final prev = _lastStatuses[a.id];
      if (prev == AppointmentStatus.requested &&
          a.status == AppointmentStatus.confirmed) {
        newlyConfirmed = true;
      }
      if (a.status == AppointmentStatus.confirmed) {
        unawaited(NotificationService().scheduleAppointmentReminders(a));
      } else if (a.status == AppointmentStatus.cancelled ||
          a.status == AppointmentStatus.declined) {
        unawaited(NotificationService().cancelAppointmentReminders(a.id));
      }
    }
    _lastStatuses = nextMap;

    if (newlyConfirmed && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _showFlowerPop = true);
        _popController.forward(from: 0).then((_) {
          if (mounted) setState(() => _showFlowerPop = false);
        });
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Appointment confirmed! Your doctor accepted your booking.',
              ),
              duration: Duration(seconds: 3),
            ),
          );
      });
    }
  }

  Future<bool> _ensureMeetConsent(Appointment appt) async {
    if (appt.consentAcceptedAt != null) return true;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_kMeetConsentPrefKey) != null) {
      unawaited(ref.read(doctorServiceProvider).recordMeetConsent(appt.id));
      return true;
    }

    if (!mounted) return false;
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.creamWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          24 + MediaQuery.paddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderGrey,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Teleconsultation Consent',
              style: GoogleFonts.playfairDisplay(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'By joining this Google Meet consultation, you consent to sharing your booking details with your assigned doctor for medical guidance. This is not for emergency care.',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textMedium,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  'I Agree & Join',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMedium,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (accepted == true) {
      await prefs.setString(
        _kMeetConsentPrefKey,
        DateTime.now().toIso8601String(),
      );
      unawaited(ref.read(doctorServiceProvider).recordMeetConsent(appt.id));
      return true;
    }
    return false;
  }

  Future<void> _joinMeet(Appointment appt) async {
    final link = appt.meetLink?.trim() ?? '';
    if (link.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your doctor will add the link soon')),
      );
      return;
    }

    final ok = await _ensureMeetConsent(appt);
    if (!ok || !mounted) return;

    final uri = Uri.tryParse(link);
    if (uri == null || !await canLaunchUrl(uri)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Meet link. Try copying it.'),
        ),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final appointmentsAsync = ref.watch(appointmentsProvider);

    return appointmentsAsync.when(
      loading: () => _cachedAppointments != null
          ? _buildContent(_cachedAppointments!, isOfflineNotice: false)
          : const _ConsultLoadingSkeleton(),
      error: (_, _) {
        if (_cachedAppointments != null) {
          return _buildContent(_cachedAppointments!, isOfflineNotice: true);
        }
        return _ConsultErrorState(
          onRetry: () => ref.invalidate(appointmentsProvider),
        );
      },
      data: (list) {
        _cachedAppointments = list;
        _syncRemindersAndConfirmation(list);
        return _buildContent(list, isOfflineNotice: false);
      },
    );
  }

  Widget _buildContent(List<Appointment> all, {required bool isOfflineNotice}) {
    final now = DateTime.now();
    final upcoming =
        all
            .where(
              (a) =>
                  a.status == AppointmentStatus.requested ||
                  a.status == AppointmentStatus.confirmed,
            )
            .toList()
          ..sort(
            (a, b) => (a.startDateTime ?? a.date).compareTo(
              b.startDateTime ?? b.date,
            ),
          );

    final past =
        all
            .where(
              (a) =>
                  a.status == AppointmentStatus.completed ||
                  a.status == AppointmentStatus.cancelled ||
                  a.status == AppointmentStatus.declined ||
                  a.status == AppointmentStatus.missed,
            )
            .toList()
          ..sort(
            (a, b) => (b.startDateTime ?? b.date).compareTo(
              a.startDateTime ?? a.date,
            ),
          );

    final confirmedUpcoming = upcoming
        .where((a) => a.status == AppointmentStatus.confirmed)
        .toList();
    final nextConfirmed = confirmedUpcoming.isNotEmpty
        ? confirmedUpcoming.first
        : null;

    final shown = _segment == 0 ? upcoming : past;
    final grouped = _groupByDate(shown);

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            if (isOfflineNotice) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.paleGreenCard,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 16,
                      color: AppColors.darkGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Showing saved appointments while offline.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (nextConfirmed != null) ...[
              _NextAppointmentHeroCard(
                appointment: nextConfirmed,
                now: now,
                onJoinMeet: () => _joinMeet(nextConfirmed),
                onTap: () => _openDetails(nextConfirmed),
              ),
              const SizedBox(height: 16),
            ],
            _UpcomingPastToggle(
              selectedIndex: _segment,
              onChanged: (idx) => setState(() => _segment = idx),
            ),
            const SizedBox(height: 14),
            if (shown.isEmpty)
              _ConsultEmptyState(
                isPast: _segment == 1,
                onFindDoctorTap: widget.onFindDoctorTap,
              )
            else
              for (final entry in grouped.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 6),
                  child: Text(
                    entry.key,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
                for (final appt in entry.value)
                  _AppointmentSummaryCard(
                    appointment: appt,
                    onTap: () => _openDetails(appt),
                  ),
              ],
          ],
        ),
        if (_showFlowerPop)
          Positioned(
            top: 12,
            right: 24,
            child: IgnorePointer(
              child: ScaleTransition(
                scale: CurvedAnimation(
                  parent: _popController,
                  curve: Curves.elasticOut,
                ),
                child: Image.asset(
                  'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                  width: 52,
                  height: 52,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Map<String, List<Appointment>> _groupByDate(List<Appointment> list) {
    final map = <String, List<Appointment>>{};
    for (final a in list) {
      final key = a.hasValidDate
          ? DateFormat('EEE, d MMM y').format(a.date)
          : 'Time to be confirmed';
      map.putIfAbsent(key, () => []).add(a);
    }
    return map;
  }

  void _openDetails(Appointment appt) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppointmentDetailSheet(
        appointment: appt,
        onJoinMeet: () => _joinMeet(appt),
        onCancelAppointment: () async {
          await ref
              .read(doctorServiceProvider)
              .updateAppointmentStatus(appt.id, 'cancelled');
          await NotificationService().cancelAppointmentReminders(appt.id);
        },
      ),
    );
  }
}

class _NextAppointmentHeroCard extends StatelessWidget {
  final Appointment appointment;
  final DateTime now;
  final VoidCallback onJoinMeet;
  final VoidCallback onTap;

  const _NextAppointmentHeroCard({
    required this.appointment,
    required this.now,
    required this.onJoinMeet,
    required this.onTap,
  });

  String _countdownText() {
    final start = appointment.startDateTime;
    if (start == null || !appointment.hasValidDate) {
      return 'Time to be confirmed';
    }
    final diff = start.difference(now);
    if (diff.inMinutes <= 0 && !appointment.isAfterWindow) {
      return 'Starting now';
    }
    if (diff.inDays >= 2) return 'in ${diff.inDays} days';
    if (diff.inHours >= 2) return 'in ${diff.inHours} hours';
    if (diff.inMinutes >= 1) return 'in ${diff.inMinutes} minutes';
    return 'Starting now';
  }

  @override
  Widget build(BuildContext context) {
    final canJoin = appointment.canJoinMeetAt(now);
    final hasMeetLink = (appointment.meetLink ?? '').trim().isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFEAF2), Color(0xFFFFF1E2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadowColor,
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Next appointment',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _countdownText(),
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentPink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _DoctorAvatar(doctor: appointment.doctor, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.doctor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      Text(
                        [
                          appointment.doctor.specialization,
                          if ((appointment.doctor.licenseId ?? '').isNotEmpty)
                            'Reg: ${appointment.doctor.licenseId}',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _InfoPill(
                  icon: Icons.calendar_today_rounded,
                  label: appointment.formattedScheduleLabel,
                ),
                _InfoPill(
                  icon: appointment.mode == ConsultationMode.online
                      ? Icons.videocam_outlined
                      : Icons.local_hospital_outlined,
                  label: appointment.modeName,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!hasMeetLink && appointment.mode == ConsultationMode.online)
              Text(
                'Your doctor will add the link soon',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkGreen,
                ),
              )
            else if (appointment.mode == ConsultationMode.online)
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: canJoin ? onJoinMeet : null,
                  icon: const Icon(Icons.video_call_rounded, size: 19),
                  label: Text(
                    canJoin
                        ? 'Join Google Meet'
                        : 'Link available 10 minutes before',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPink,
                    disabledBackgroundColor: AppColors.pureWhite.withValues(
                      alpha: 0.75,
                    ),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: AppColors.textMedium,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingPastToggle extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const _UpcomingPastToggle({
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(999),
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
          for (int i = 0; i < 2; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selectedIndex == i
                        ? AppColors.accentPink
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    i == 0 ? 'Upcoming' : 'Past',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selectedIndex == i
                          ? Colors.white
                          : AppColors.textDark,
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

class _AppointmentSummaryCard extends StatelessWidget {
  final Appointment appointment;
  final VoidCallback onTap;

  const _AppointmentSummaryCard({
    required this.appointment,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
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
                _DoctorAvatar(doctor: appointment.doctor, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.doctor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${appointment.formattedScheduleLabel} · ${appointment.modeName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textMedium,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _StatusBadge(status: appointment.status),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final AppointmentStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, String text) = switch (status) {
      AppointmentStatus.requested => (
        const Color(0xFFFFF4E0),
        AppColors.accentOrange,
        'Waiting for the doctor to confirm',
      ),
      AppointmentStatus.confirmed => (
        AppColors.paleGreenCard,
        AppColors.darkGreen,
        'Appointment confirmed',
      ),
      AppointmentStatus.completed => (
        AppColors.paleGreenCard,
        AppColors.accentOlive,
        'Completed',
      ),
      AppointmentStatus.cancelled => (
        const Color(0xFFFFECEA),
        AppColors.accentCoral,
        'Cancelled',
      ),
      AppointmentStatus.declined => (
        const Color(0xFFFFECEA),
        AppColors.accentCoral,
        'Declined',
      ),
      AppointmentStatus.missed => (
        Colors.red.shade100,
        Colors.red.shade800,
        'Missed',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class AppointmentDetailSheet extends StatelessWidget {
  final Appointment appointment;
  final VoidCallback onJoinMeet;
  final Future<void> Function() onCancelAppointment;

  const AppointmentDetailSheet({
    super.key,
    required this.appointment,
    required this.onJoinMeet,
    required this.onCancelAppointment,
  });

  @override
  Widget build(BuildContext context) {
    final canCancel =
        (appointment.status == AppointmentStatus.requested ||
            appointment.status == AppointmentStatus.confirmed) &&
        !appointment.isAfterWindow;
    final hasSharedNote =
        appointment.patientNoteShared &&
        (appointment.patientNote ?? '').trim().isNotEmpty;
    final meetLink = (appointment.meetLink ?? '').trim();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: AppColors.creamWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _DoctorAvatar(doctor: appointment.doctor, radius: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appointment.doctor.name,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        Text(
                          appointment.doctor.specialization,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textMedium,
                          ),
                        ),
                        if ((appointment.doctor.licenseId ?? '').isNotEmpty)
                          Text(
                            'Reg No: ${appointment.doctor.licenseId}',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: AppColors.textLight,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _StatusBadge(status: appointment.status),
              const SizedBox(height: 16),

              // Status timeline
              _SectionCard(
                title: 'Status timeline',
                child: _StatusTimeline(status: appointment.status),
              ),
              const SizedBox(height: 12),

              // Schedule, Reason & Consent
              _SectionCard(
                title: 'Appointment details',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DetailLine(
                      label: 'Schedule',
                      value: appointment.formattedScheduleLabel,
                    ),
                    _DetailLine(label: 'Mode', value: appointment.modeName),
                    if (appointment.issue.trim().isNotEmpty)
                      _DetailLine(label: 'Reason', value: appointment.issue),
                    _DetailLine(
                      label: 'Consent',
                      value: appointment.consentAcceptedAt != null
                          ? 'Accepted on ${DateFormat('d MMM y').format(appointment.consentAcceptedAt!)}'
                          : 'Accepted upon first Meet join',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Meet Link
              if (appointment.mode == ConsultationMode.online) ...[
                _SectionCard(
                  title: 'Google Meet link',
                  child: meetLink.isEmpty
                      ? Text(
                          'Your doctor will add the link soon',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textMedium,
                          ),
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Text(
                                meetLink,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.darkGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copy Meet link',
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: meetLink),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Meet link copied'),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.copy_rounded,
                                size: 18,
                                color: AppColors.accentPink,
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
              ],

              // Note from your doctor (ONLY when patientNoteShared == true)
              _SectionCard(
                title: 'Note from your doctor',
                backgroundColor: AppColors.paleGreenCard,
                child: hasSharedNote
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appointment.patientNote!,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: AppColors.textDark,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            [
                              appointment.doctor.name,
                              if (appointment.patientNoteUpdatedAt != null)
                                DateFormat(
                                  'd MMM y',
                                ).format(appointment.patientNoteUpdatedAt!),
                            ].join(' · '),
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: AppColors.textMedium,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        'No note shared yet',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textMedium,
                        ),
                      ),
              ),
              const SizedBox(height: 16),

              // Doctor's Prescription & Plans (PDF, Diet Plan, Exercise Plan)
              BookingPrescriptionSection(appointment: appointment),

              if (canCancel) ...[
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () async {
                      final confirm = await showModalBottomSheet<bool>(
                        context: context,
                        backgroundColor: AppColors.creamWhite,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        builder: (ctx) => Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Cancel appointment?',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'This will notify your doctor and cancel reminders.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.textMedium,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Keep'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.accentCoral,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Cancel booking'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                      if (confirm == true) {
                        await onCancelAppointment();
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accentCoral,
                      side: const BorderSide(color: AppColors.accentCoral),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text('Cancel appointment'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusTimeline extends StatelessWidget {
  final AppointmentStatus status;

  const _StatusTimeline({required this.status});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (label: 'Requested', done: true),
      (
        label: 'Confirmed',
        done:
            status == AppointmentStatus.confirmed ||
            status == AppointmentStatus.completed,
      ),
      (
        label: status == AppointmentStatus.cancelled
            ? 'Cancelled'
            : (status == AppointmentStatus.missed ? 'Missed' : 'Completed'),
        done:
            status == AppointmentStatus.completed ||
            status == AppointmentStatus.cancelled ||
            status == AppointmentStatus.missed,
      ),
    ];

    return Row(
      children: [
        for (int i = 0; i < steps.length; i++) ...[
          Icon(
            steps[i].done
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 18,
            color: steps[i].done ? AppColors.darkGreen : AppColors.textLight,
          ),
          const SizedBox(width: 4),
          Text(
            steps[i].label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: steps[i].done ? FontWeight.w700 : FontWeight.w500,
              color: steps[i].done ? AppColors.textDark : AppColors.textLight,
            ),
          ),
          if (i < steps.length - 1)
            Expanded(
              child: Container(
                height: 1.5,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: steps[i + 1].done
                    ? AppColors.darkGreen
                    : AppColors.borderGrey,
              ),
            ),
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Color backgroundColor;

  const _SectionCard({
    required this.title,
    required this.child,
    this.backgroundColor = AppColors.pureWhite,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(24),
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
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final String label;
  final String value;

  const _DetailLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMedium,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textDark),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.darkGreen),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorAvatar extends StatelessWidget {
  final Doctor doctor;
  final double radius;

  const _DoctorAvatar({required this.doctor, required this.radius});

  @override
  Widget build(BuildContext context) {
    final photo = doctor.photoUrl?.trim() ?? '';
    final initials = doctor.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.babyPink,
      backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
      child: photo.isEmpty
          ? Text(
              initials.isEmpty ? 'DR' : initials,
              style: GoogleFonts.inter(
                fontSize: radius * 0.65,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            )
          : null,
    );
  }
}

class _ConsultEmptyState extends StatelessWidget {
  final bool isPast;
  final VoidCallback onFindDoctorTap;

  const _ConsultEmptyState({
    required this.isPast,
    required this.onFindDoctorTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
            width: 56,
            height: 56,
            errorBuilder: (_, _, _) => const Icon(
              Icons.local_florist_rounded,
              size: 42,
              color: AppColors.accentPink,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isPast ? 'No past appointments yet' : 'No upcoming appointments',
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isPast
                ? 'Completed or cancelled consultations will appear here.'
                : 'Book a video or clinic consultation with a trusted specialist.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMedium),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onFindDoctorTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPink,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            child: Text(
              'Find a doctor',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsultLoadingSkeleton extends StatelessWidget {
  const _ConsultLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.babyPink.withValues(alpha: 0.4),
      highlightColor: AppColors.pureWhite,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 170,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 92,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsultErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _ConsultErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: AppColors.accentCoral,
            ),
            const SizedBox(height: 10),
            Text(
              'Could not load appointments',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentPink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
