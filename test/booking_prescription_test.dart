import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/features/doctor/models/appointment.dart';
import 'package:hersync/features/doctor/models/doctor.dart';
import 'package:hersync/features/doctor/widgets/booking_prescription_section.dart';
import 'package:hersync/features/doctor/widgets/consult_appointments_view.dart';
import 'package:hersync/features/learn/models/doctor_prescription.dart';
import 'package:hersync/features/learn/providers/doctor_prescription_provider.dart';
import 'package:hersync/features/learn/services/prescription_pdf_service.dart';

Appointment _sampleBooking(String id) {
  const doc = Doctor(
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
  return Appointment.fromMap(id, {
    'userId': 'pat_A',
    'date': '2026-12-16',
    'time': '04:00 PM',
    'status': 'confirmed',
    'patientName': 'Mansii',
  }, doc);
}

void main() {
  test('PrescriptionPdfService generates PDF for issued and rejects draft', () async {
    const service = PrescriptionPdfService();
    final booking = _sampleBooking('book_A');

    final draft = DoctorPrescription.fromMap('rx_draft', {
      'patientId': 'pat_A',
      'bookingId': 'book_A',
      'doctorName': 'Akanksha Tiwari',
      'status': 'draft',
    });
    expect(
      () => service.buildPdfBytes(prescription: draft, appointment: booking),
      throwsStateError,
    );

    final issued = DoctorPrescription.fromMap('rx_issued', {
      'patientId': 'pat_A',
      'bookingId': 'book_A',
      'doctorName': 'Akanksha Tiwari',
      'patientName': 'Mansii',
      'diagnosis': 'PCOS',
      'clinicalNotes': 'Follow low-GI nutrition',
      'advice': 'Walk 20 min daily',
      'status': 'issued',
      'prescriptionDate': '2026-12-16T10:00:00Z',
    });

    final bytes = await service.buildPdfBytes(
      prescription: issued,
      appointment: booking,
    );
    expect(bytes.length, greaterThan(100));
    expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
  });

  test('PrescriptionPdfService handles multi-page rich prescription cleanly', () async {
    const service = PrescriptionPdfService();
    final booking = _sampleBooking('book_rich');
    final longNotes = List.filled(
      25,
      'Patient reports irregular cycles (40-48 days) with mild fatigue and sugar cravings.',
    ).join(' ');
    final longExerciseInstr = List.filled(
      12,
      'Inhale slowly for 4 counts, lift gently without straining your lower back, and exhale.',
    ).join(' ');

    final rich = DoctorPrescription.fromMap('rx_rich', {
      'patientId': 'pat_A',
      'bookingId': 'book_rich',
      'doctorName': 'Akanksha Tiwari',
      'patientName': 'Mansii',
      'patientAge': 25,
      'patientGender': 'Female',
      'diagnosis': 'PCOS with mild Vitamin D insufficiency',
      'clinicalNotes': longNotes,
      'medications': [
        {
          'name': 'Myo-Inositol + D-Chiro Inositol',
          'dosage': '2000 mg',
          'route': 'Oral',
          'frequency': 'Twice daily',
          'duration': '60 days',
          'foodTiming': 'After meals',
          'instructions': 'Mix in a glass of water',
        },
        {
          'name': 'Vitamin D3',
          'dosage': '60,000 IU',
          'route': 'Oral',
          'frequency': 'Once weekly',
          'duration': '8 weeks',
          'foodTiming': 'After lunch',
          'instructions': 'Take with a meal containing healthy fats',
        },
      ],
      'investigations': [
        {
          'testName': 'Fasting Insulin & Glucose',
          'category': 'Metabolic',
          'priority': 'Routine',
          'fastingRequired': true,
          'instructions': '8-10 hours overnight fast',
        },
        {
          'testName': '25-OH Vitamin D',
          'category': 'Nutrition',
          'priority': 'Routine',
          'fastingRequired': false,
          'instructions': 'Recheck after 8 weeks',
        },
      ],
      'dietPlan': {
        'meals': [
          {
            'mealSection': 'Early Morning',
            'items': [
              {'foodName': 'Warm water with soaked methi seeds', 'quantity': '1 glass'},
            ],
          },
          {
            'mealSection': 'Breakfast',
            'items': [
              {
                'foodName': 'Moong dal chilla',
                'quantity': '2 pieces',
                'instructions': 'With mint chutney',
                'alternatives': 'Besan chilla',
              },
            ],
          },
          {
            'mealSection': 'Lunch',
            'items': [
              {'foodName': '2 multigrain rotis + dal + salad', 'quantity': '1 plate'},
            ],
          },
          {
            'mealSection': 'Evening Snack',
            'items': [
              {'foodName': 'Roasted makhana', 'quantity': '1 bowl'},
            ],
          },
          {
            'mealSection': 'Dinner',
            'items': [
              {'foodName': 'Vegetable khichdi with curd', 'quantity': '1 bowl'},
            ],
          },
        ],
        'restrictions': ['Low GI', 'Balanced protein'],
        'foodsToAvoid': ['Refined sugar', 'Sugary drinks'],
        'hydrationGuidance': '2.5 - 3 L water daily',
        'generalAdvice': 'Keep dinner light at least 2 hours before sleep.',
        'startDate': '2026-12-16',
        'endDate': '2027-01-16',
      },
      'exercisePlan': {
        'exercises': [
          {
            'exerciseKey': 'bhujangasana',
            'name': 'Bhujangasana',
            'duration': '10 minutes',
            'sets': 2,
            'repetitions': 8,
            'frequency': 'Daily',
            'daysPerWeek': 5,
            'instructions': longExerciseInstr,
            'restDays': ['Sun'],
          },
          {
            'exerciseKey': 'treadmill_walk',
            'name': 'Brisk Walk',
            'duration': '25 minutes',
            'frequency': 'Daily',
            'daysPerWeek': 6,
            'instructions': 'Conversational pace after dinner',
            'restDays': ['Sun'],
          },
        ],
        'startDate': '2026-12-16',
        'endDate': '2027-01-16',
        'notes': 'Stop immediately if dizzy.',
      },
      'advice': 'Maintain consistent sleep schedule (7-8 hours).',
      'followUpDate': '2027-01-16T10:00:00Z',
      'followUpNotes': 'Bring repeat Vitamin D & cycle log.',
      'status': 'issued',
      'prescriptionDate': '2026-12-16T10:00:00Z',
    });

    final bytes = await service.buildPdfBytes(
      prescription: rich,
      appointment: booking,
    );
    expect(bytes.length, greaterThan(500));
    expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
  });

  testWidgets('BookingPrescriptionSection shows empty states when no issued Rx', (tester) async {
    final booking = _sampleBooking('book_B');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingPrescriptionsProvider('book_B').overrideWith(
            (ref) => Stream.value(const <DoctorPrescription>[]),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BookingPrescriptionSection(appointment: booking),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Doctor's Prescription & Plans"), findsOneWidget);
    expect(find.text('No prescription available yet.'), findsWidgets);
    expect(find.text('No diet plan prescribed.'), findsOneWidget);
    expect(find.text('No exercise plan prescribed.'), findsOneWidget);
  });

  testWidgets('AppointmentDetailSheet renders PDF, Diet, and Exercise cards cleanly', (tester) async {
    final booking = _sampleBooking('book_A');
    final rx = DoctorPrescription.fromMap('rx_1', {
      'patientId': 'pat_A',
      'bookingId': 'book_A',
      'doctorName': 'Akanksha Tiwari',
      'diagnosis': 'PCOS',
      'status': 'issued',
      'prescriptionDate': '2026-12-16T10:00:00Z',
      'dietPlan': {
        'meals': [
          {
            'mealSection': 'Breakfast',
            'items': [
              {
                'foodName': 'Moong dal chilla',
                'quantity': '2 pieces',
                'instructions': 'With mint chutney',
                'alternatives': 'Besan chilla',
              },
            ],
          },
        ],
        'restrictions': ['Low GI'],
        'foodsToAvoid': ['Refined sugar'],
      },
      'exercisePlan': {
        'exercises': [
          {
            'exerciseKey': 'unknown_pose_xyz',
            'name': 'Gentle Shoulder Roll',
            'duration': '5 minutes',
            'sets': 2,
            'repetitions': 10,
            'instructions': 'Move slowly',
          },
        ],
      },
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingPrescriptionsProvider('book_A').overrideWith(
            (ref) => Stream.value([rx]),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AppointmentDetailSheet(
              appointment: booking,
              onJoinMeet: () {},
              onCancelAppointment: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Doctor's Prescription & Plans"), findsOneWidget);
    expect(find.text('View PDF'), findsOneWidget);
    expect(find.text('Download PDF'), findsOneWidget);
    expect(find.text("Doctor's Diet Plan"), findsOneWidget);
    expect(find.text("Doctor's Exercise Plan"), findsOneWidget);

    // Expand Diet & Exercise cards and verify contents + unknown key fallback.
    await tester.ensureVisible(find.text("Doctor's Diet Plan"));
    await tester.tap(find.text("Doctor's Diet Plan"));
    await tester.pumpAndSettle();
    expect(find.text('Moong dal chilla (2 pieces)'), findsOneWidget);

    await tester.ensureVisible(find.text("Doctor's Exercise Plan"));
    await tester.tap(find.text("Doctor's Exercise Plan"));
    await tester.pumpAndSettle();
    expect(find.text('Gentle Shoulder Roll'), findsOneWidget);
  });
}
