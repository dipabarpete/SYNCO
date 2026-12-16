import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/features/doctor/models/appointment.dart';
import 'package:hersync/features/doctor/models/doctor.dart';
import 'package:hersync/features/doctor/widgets/consult_appointments_view.dart';

class _FakeTimestamp {
  final DateTime value;
  const _FakeTimestamp(this.value);
  DateTime toDate() => value;
}

Doctor _sampleDoctor() => const Doctor(
      id: 'doc_1',
      name: 'Dr. Akanksha Tiwari',
      specialization: 'Gynecologist / PCOS Specialist',
      experience: '8 years',
      rating: 4.8,
      consultationFee: 500,
      availability: 'Mon-Sat',
      mode: ConsultationMode.online,
      about: 'PCOS care',
      availableDays: ['Mon'],
      timeSlots: ['04:00 PM'],
      licenseId: 'MCI-44102',
    );

void main() {
  test('parseFlexibleDateTime handles Timestamp, ISO microseconds, and invalid',
      () {
    final dt = DateTime(2026, 12, 16, 16, 0);
    expect(parseFlexibleDateTime(_FakeTimestamp(dt)), dt);
    expect(
      parseFlexibleDateTime('2026-12-16T16:00:00.123456')?.year,
      2026,
    );
    expect(parseFlexibleDateTime('not-a-date'), isNull);
    expect(parseFlexibleDateTime(null), isNull);
  });

  test('Appointment.fromMap handles missing date and Meet window timing', () {
    final doc = _sampleDoctor();
    final missingDateAppt = Appointment.fromMap('b1', {'status': 'confirmed'}, doc);
    expect(missingDateAppt.formattedScheduleLabel, 'Time to be confirmed');

    final scheduled = Appointment.fromMap('b2', {
      'date': '2026-12-16',
      'time': '04:00 PM',
      'status': 'confirmed',
      'meetLink': 'https://meet.google.com/abc-defg-hij',
      'patientNote': 'Drink water and recheck TSH in 6 weeks.',
      'patientNoteShared': true,
    }, doc);

    expect(scheduled.patientNoteShared, isTrue);
    expect(
      scheduled.canJoinMeetAt(DateTime(2026, 12, 16, 15, 49)),
      isFalse,
    );
    expect(
      scheduled.canJoinMeetAt(DateTime(2026, 12, 16, 15, 50)),
      isTrue,
    );
    expect(
      scheduled.canJoinMeetAt(DateTime(2026, 12, 16, 16, 31)),
      isFalse,
    );
  });

  testWidgets('AppointmentDetailSheet hides note unless patientNoteShared=true',
      (tester) async {
    final doc = _sampleDoctor();
    final unshared = Appointment.fromMap('b3', {
      'date': '2026-12-16',
      'time': '04:00 PM',
      'status': 'confirmed',
      'patientNote': 'Secret draft note',
      'patientNoteShared': false,
    }, doc);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppointmentDetailSheet(
            appointment: unshared,
            onJoinMeet: () {},
            onCancelAppointment: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Secret draft note'), findsNothing);
    expect(find.text('No note shared yet'), findsOneWidget);
    expect(find.text('Reg No: MCI-44102'), findsOneWidget);
  });
}
