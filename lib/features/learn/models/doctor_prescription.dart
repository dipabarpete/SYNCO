import 'doctor_diet_plan.dart';
import 'doctor_exercise_plan.dart';

class PrescribedMedication {
  final String name;
  final String dosage;
  final String route;
  final String frequency;
  final String duration;
  final String quantity;
  final String foodTiming;
  final String instructions;

  const PrescribedMedication({
    required this.name,
    this.dosage = '',
    this.route = '',
    this.frequency = '',
    this.duration = '',
    this.quantity = '',
    this.foodTiming = '',
    this.instructions = '',
  });

  factory PrescribedMedication.fromMap(Map<String, dynamic> map) {
    return PrescribedMedication(
      name: (map['name'] ?? map['medicineName'] ?? '').toString().trim(),
      dosage: (map['dosage'] ?? map['dose'] ?? '').toString().trim(),
      route: (map['route'] ?? '').toString().trim(),
      frequency: (map['frequency'] ?? '').toString().trim(),
      duration: (map['duration'] ?? '').toString().trim(),
      quantity: (map['quantity'] ?? '').toString().trim(),
      foodTiming: (map['foodTiming'] ?? '').toString().trim(),
      instructions: (map['instructions'] ?? '').toString().trim(),
    );
  }
}

class PrescribedInvestigation {
  final String testName;
  final String category;
  final String specimen;
  final String priority;
  final bool fastingRequired;
  final String clinicalIndication;
  final String instructions;

  const PrescribedInvestigation({
    required this.testName,
    this.category = '',
    this.specimen = '',
    this.priority = '',
    this.fastingRequired = false,
    this.clinicalIndication = '',
    this.instructions = '',
  });

  factory PrescribedInvestigation.fromMap(Map<String, dynamic> map) {
    return PrescribedInvestigation(
      testName: (map['testName'] ?? map['name'] ?? '').toString().trim(),
      category: (map['category'] ?? '').toString().trim(),
      specimen: (map['specimen'] ?? '').toString().trim(),
      priority: (map['priority'] ?? '').toString().trim(),
      fastingRequired: map['fastingRequired'] == true,
      clinicalIndication: (map['clinicalIndication'] ?? '').toString().trim(),
      instructions: (map['instructions'] ?? '').toString().trim(),
    );
  }
}

/// Top-level `prescriptions/{prescriptionId}` document created by the SYNCO
/// Web Doctor Portal.
class DoctorPrescription {
  final String id;
  final String patientId;
  final String doctorId;
  final String bookingId;
  final String patientName;
  final int? patientAge;
  final String patientGender;
  final String doctorName;
  final DateTime? prescriptionDate;
  final String diagnosis;
  final String clinicalNotes;
  final List<PrescribedMedication> medications;
  final List<PrescribedInvestigation> investigations;
  final DoctorExercisePlan exercisePlan;
  final DoctorDietPlan dietPlan;
  final String advice;
  final DateTime? followUpDate;
  final String followUpNotes;
  final String? pdfUrl;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const DoctorPrescription({
    required this.id,
    required this.patientId,
    this.doctorId = '',
    this.bookingId = '',
    this.patientName = '',
    this.patientAge,
    this.patientGender = '',
    this.doctorName = '',
    this.prescriptionDate,
    this.diagnosis = '',
    this.clinicalNotes = '',
    this.medications = const [],
    this.investigations = const [],
    this.exercisePlan = const DoctorExercisePlan(),
    this.dietPlan = const DoctorDietPlan(),
    this.advice = '',
    this.followUpDate,
    this.followUpNotes = '',
    this.pdfUrl,
    this.status = 'draft',
    this.createdAt,
    this.updatedAt,
  });

  bool get isIssued => status.trim().toLowerCase() == 'issued';
  bool get hasDietPlan => dietPlan.hasData;
  bool get hasExercisePlan => exercisePlan.hasData;

  String get doctorDisplayName {
    final trimmed = doctorName.trim();
    if (trimmed.isEmpty) return 'Your Doctor';
    return trimmed.toLowerCase().startsWith('dr.') ? trimmed : 'Dr. $trimmed';
  }

  /// Safely parses Firestore `Timestamp`, `DateTime`, ISO-8601 strings, or
  /// epoch milliseconds without throwing on missing/legacy fields.
  static DateTime? parseTimestamp(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty) return null;
      return DateTime.tryParse(s);
    }
    try {
      final dynamic toDate = (raw as dynamic).toDate();
      if (toDate is DateTime) return toDate;
    } catch (_) {
      // Not a Firestore Timestamp.
    }
    return null;
  }

  factory DoctorPrescription.fromMap(String id, Map<String, dynamic> map) {
    int? toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v.trim());
      return null;
    }

    final meds = <PrescribedMedication>[];
    if (map['medications'] is List) {
      for (final m in map['medications'] as List) {
        if (m is Map) {
          meds.add(PrescribedMedication.fromMap(Map<String, dynamic>.from(m)));
        }
      }
    }

    final invs = <PrescribedInvestigation>[];
    if (map['investigations'] is List) {
      for (final inv in map['investigations'] as List) {
        if (inv is Map) {
          invs.add(
            PrescribedInvestigation.fromMap(Map<String, dynamic>.from(inv)),
          );
        }
      }
    }

    return DoctorPrescription(
      id: id,
      patientId: (map['patientId'] ?? '').toString().trim(),
      doctorId: (map['doctorId'] ?? '').toString().trim(),
      bookingId: (map['bookingId'] ?? '').toString().trim(),
      patientName: (map['patientName'] ?? '').toString().trim(),
      patientAge: toInt(map['patientAge']),
      patientGender: (map['patientGender'] ?? '').toString().trim(),
      doctorName: (map['doctorName'] ?? '').toString().trim(),
      prescriptionDate: parseTimestamp(map['prescriptionDate']),
      diagnosis: (map['diagnosis'] ?? '').toString().trim(),
      clinicalNotes: (map['clinicalNotes'] ?? '').toString().trim(),
      medications: meds,
      investigations: invs,
      exercisePlan: DoctorExercisePlan.fromDynamic(map['exercisePlan']),
      dietPlan: DoctorDietPlan.fromDynamic(map['dietPlan']),
      advice: (map['advice'] ?? map['doctorAdvice'] ?? '').toString().trim(),
      followUpDate: parseTimestamp(map['followUpDate']),
      followUpNotes: (map['followUpNotes'] ?? '').toString().trim(),
      pdfUrl: (map['pdfUrl'] ?? map['pdf_url'])?.toString().trim(),
      status: (map['status'] ?? 'draft').toString().trim(),
      createdAt: parseTimestamp(map['createdAt']),
      updatedAt: parseTimestamp(map['updatedAt']),
    );
  }
}
