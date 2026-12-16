import 'doctor.dart';

/// Lifecycle of a user's consultation appointment.
///
/// Immediately after booking an appointment becomes [AppointmentStatus.requested].
/// Only after the doctor accepts does it move to [AppointmentStatus.confirmed].
enum AppointmentStatus {
  requested,
  confirmed,
  declined,
  cancelled,
  completed,
  missed,
}

/// Parses Firestore `Timestamp`, `DateTime`, or ISO-8601 strings (including
/// microseconds) into a local [DateTime], or `null` when missing/invalid.
DateTime? parseFlexibleDateTime(dynamic raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw;
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return DateTime.tryParse(trimmed);
  }
  try {
    final dynamic toDate = (raw as dynamic).toDate();
    if (toDate is DateTime) return toDate;
  } catch (_) {
    // Not a Timestamp-like object.
  }
  return null;
}

class Appointment {
  final String id;
  final Doctor doctor;
  final ConsultationMode mode;
  final DateTime date;
  final String slot;
  final int fee;
  final String patientName;
  final String userId;
  final DateTime createdAt;
  final AppointmentStatus status;

  /// Reason for consultation / health issue, when the booking provides one.
  final String issue;

  /// Patient age, when the booking provides one.
  final int? age;

  /// The communication mode selected by the patient for this consultation:
  /// 'video' | 'call' | 'chat'. Empty for legacy bookings that only stored
  /// `online`/`offline` (the room then derives the kind from [mode]).
  final String consultationType;

  /// Optional Google Meet link added by the doctor for online consultations.
  final String? meetLink;

  /// Timestamp when the patient accepted first-time Meet consultation consent.
  final DateTime? consentAcceptedAt;

  /// Patient-facing note explicitly shared by the doctor.
  final String? patientNote;
  final DateTime? patientNoteUpdatedAt;
  final bool patientNoteShared;

  /// Whether a valid scheduled date was parsed from Firestore.
  final bool hasValidDate;

  /// Optional explicit startAt timestamp/ISO override if stored separately.
  final DateTime? startAtOverride;

  const Appointment({
    required this.id,
    required this.doctor,
    required this.mode,
    required this.date,
    required this.slot,
    required this.fee,
    required this.patientName,
    required this.userId,
    required this.createdAt,
    this.status = AppointmentStatus.requested,
    this.issue = '',
    this.age,
    this.consultationType = '',
    this.meetLink,
    this.consentAcceptedAt,
    this.patientNote,
    this.patientNoteUpdatedAt,
    this.patientNoteShared = false,
    this.hasValidDate = true,
    this.startAtOverride,
  });

  factory Appointment.fromMap(String id, Map<String, dynamic> data, Doctor doctor) {
    AppointmentStatus parsedStatus = AppointmentStatus.requested;
    switch (data['status']) {
      case 'confirmed':
        parsedStatus = AppointmentStatus.confirmed;
        break;
      case 'declined':
        parsedStatus = AppointmentStatus.declined;
        break;
      case 'cancelled':
        parsedStatus = AppointmentStatus.cancelled;
        break;
      case 'completed':
        parsedStatus = AppointmentStatus.completed;
        break;
      case 'missed':
        parsedStatus = AppointmentStatus.missed;
        break;
      case 'requested':
      default:
        parsedStatus = AppointmentStatus.requested;
        break;
    }

    ConsultationMode parsedMode = data['mode'] == 'offline'
        ? ConsultationMode.offline
        : ConsultationMode.online;

    final startOverride = parseFlexibleDateTime(data['startAt']);
    final parsedDate = parseFlexibleDateTime(data['date']) ?? startOverride;
    final parsedCreated = parseFlexibleDateTime(data['createdAt']) ?? DateTime.now();

    return Appointment(
      id: id,
      doctor: doctor,
      mode: parsedMode,
      date: parsedDate ?? DateTime.now(),
      hasValidDate: parsedDate != null,
      startAtOverride: startOverride,
      slot: (data['time'] ?? data['slot'] ?? '').toString(),
      fee: data['fee'] is num
          ? (data['fee'] as num).toInt()
          : doctor.consultationFee,
      patientName: (data['patientName'] ?? 'Unknown Patient').toString(),
      userId: (data['userId'] ?? '').toString(),
      createdAt: parsedCreated,
      status: parsedStatus,
      issue: data['issue']?.toString() ??
          data['reason']?.toString() ??
          data['reasonForConsultation']?.toString() ??
          '',
      age: _parseAge(data['age']),
      consultationType:
          data['consultationType']?.toString() ?? data['type']?.toString() ?? '',
      meetLink: (data['meetLink'] ?? data['meet_link'])?.toString().trim(),
      consentAcceptedAt: parseFlexibleDateTime(
        data['consentAcceptedAt'] ?? data['meetConsentAt'],
      ),
      patientNote: data['patientNote']?.toString(),
      patientNoteUpdatedAt: parseFlexibleDateTime(data['patientNoteUpdatedAt']),
      patientNoteShared: data['patientNoteShared'] == true,
    );
  }

  static int? _parseAge(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  Appointment copyWith({
    AppointmentStatus? status,
    String? patientNote,
    DateTime? patientNoteUpdatedAt,
    bool? patientNoteShared,
    DateTime? consentAcceptedAt,
  }) {
    return Appointment(
      id: id,
      doctor: doctor,
      mode: mode,
      date: date,
      slot: slot,
      fee: fee,
      patientName: patientName,
      userId: userId,
      createdAt: createdAt,
      status: status ?? this.status,
      issue: issue,
      age: age,
      consultationType: consultationType,
      meetLink: meetLink,
      consentAcceptedAt: consentAcceptedAt ?? this.consentAcceptedAt,
      patientNote: patientNote ?? this.patientNote,
      patientNoteUpdatedAt: patientNoteUpdatedAt ?? this.patientNoteUpdatedAt,
      patientNoteShared: patientNoteShared ?? this.patientNoteShared,
      hasValidDate: hasValidDate,
      startAtOverride: startAtOverride,
    );
  }

  static const _fullMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static const _shortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// e.g. "20 August"
  String get formattedDate =>
      '${date.day} ${_fullMonths[date.month - 1]}';

  /// e.g. "20 Aug"
  String get formattedDateShort =>
      '${date.day} ${_shortMonths[date.month - 1]}';

  /// e.g. "Video Consultation"
  String get modeName => mode == ConsultationMode.online
      ? 'Video Consultation'
      : 'Offline Consultation';

  /// User-facing status label.
  String get statusLabel {
    switch (status) {
      case AppointmentStatus.requested:
        return 'Waiting for the doctor to confirm';
      case AppointmentStatus.confirmed:
        return 'Appointment confirmed';
      case AppointmentStatus.declined:
        return 'Request Declined';
      case AppointmentStatus.cancelled:
        return 'Cancelled';
      case AppointmentStatus.completed:
        return 'Completed';
      case AppointmentStatus.missed:
        return 'Missed';
    }
  }

  static const _shortWeekdays = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  /// e.g. "Wed, 16 Dec - 4:00 PM" or "Time to be confirmed".
  String get formattedScheduleLabel {
    final start = startDateTime;
    if (start == null || !hasValidDate) {
      return 'Time to be confirmed';
    }
    final wd = _shortWeekdays[start.weekday - 1];
    final mon = _shortMonths[start.month - 1];
    final h12 = start.hour % 12 == 0 ? 12 : start.hour % 12;
    final min = start.minute.toString().padLeft(2, '0');
    final amPm = start.hour >= 12 ? 'PM' : 'AM';
    return '$wd, ${start.day} $mon - $h12:$min $amPm';
  }

  /// True from 10 minutes before scheduled start until scheduled end.
  bool canJoinMeetAt(DateTime now) {
    if (status != AppointmentStatus.confirmed) return false;
    final start = startDateTime;
    final end = endDateTime;
    if (start == null || end == null) return false;
    final openAt = start.subtract(const Duration(minutes: 10));
    return !now.isBefore(openAt) && !now.isAfter(end);
  }

  /// The exact scheduled start of the consultation, combining [date] with
  /// the [slot] time. `null` when the slot value is not a valid time.
  DateTime? get startDateTime {
    if (startAtOverride != null) return startAtOverride;
    if (!hasValidDate) return null;
    return consultationSlotDateTime(date, slot);
  }

  /// The scheduled end of the consultation (default 30-minute duration).
  DateTime? get endDateTime {
    final start = startDateTime;
    if (start == null) return null;
    return start.add(const Duration(minutes: 30));
  }

  /// Whether current time is before the scheduled start window.
  bool get isBeforeWindow {
    final start = startDateTime;
    if (start == null) return false;
    return DateTime.now().isBefore(start);
  }

  /// Whether current time falls within the active consultation window.
  bool get isWindowActive {
    if (status != AppointmentStatus.confirmed) return false;
    final start = startDateTime;
    final end = endDateTime;
    if (start == null || end == null) return false;
    final now = DateTime.now();
    return !now.isBefore(start) && !now.isAfter(end);
  }

  /// Whether current time is past the scheduled end window.
  bool get isAfterWindow {
    final end = endDateTime;
    if (end == null) return false;
    return DateTime.now().isAfter(end);
  }
}

/// Combines an appointment [date] with a slot like "04:00 PM" into the exact
/// scheduled start time, or `null` when the slot is not a valid time.
DateTime? consultationSlotDateTime(DateTime date, String slot) {
  final minutes = consultationSlotToMinutes(slot);
  if (minutes == null) return null;
  return DateTime(
    date.year,
    date.month,
    date.day,
    minutes ~/ 60,
    minutes % 60,
  );
}

/// Parses a slot like "04:00 PM" (or 24-hour "16:00") into minutes of the
/// day, or `null` when the value is not a valid time.
int? consultationSlotToMinutes(String slot) {
  final match = RegExp(
    r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
    caseSensitive: false,
  ).firstMatch(slot.trim());
  if (match == null) return null;
  var hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  final meridian = match.group(3)?.toUpperCase();
  if (hour > 23 || minute > 59) return null;
  if (meridian == 'PM' && hour < 12) hour += 12;
  if (meridian == 'AM' && hour == 12) hour = 0;
  return hour * 60 + minute;
}
