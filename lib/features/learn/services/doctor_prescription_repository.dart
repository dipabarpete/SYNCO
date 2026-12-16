import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend.dart';
import '../models/doctor_prescription.dart';

/// Reads issued doctor prescriptions from the top-level Firestore
/// `prescriptions/{prescriptionId}` collection for the authenticated patient.
class DoctorPrescriptionRepository {
  final FirebaseFirestore? _firestore;

  DoctorPrescriptionRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? Backend.firestore;

  /// Fetches issued prescriptions for [patientUid], sorted newest first.
  Future<List<DoctorPrescription>> fetchIssuedPrescriptions(
    String patientUid,
  ) async {
    final db = _firestore;
    final uid = patientUid.trim();
    if (db == null || uid.isEmpty) return const [];

    final snap = await db
        .collection('prescriptions')
        .where('patientId', isEqualTo: uid)
        .where('status', isEqualTo: 'issued')
        .get();

    return _parseAndSort(snap.docs, uid);
  }

  /// Streams issued prescriptions for [patientUid] in real time, sorted newest first.
  Stream<List<DoctorPrescription>> streamIssuedPrescriptions(
    String patientUid,
  ) {
    final db = _firestore;
    final uid = patientUid.trim();
    if (db == null || uid.isEmpty) {
      return Stream.value(const []);
    }

    return db
        .collection('prescriptions')
        .where('patientId', isEqualTo: uid)
        .where('status', isEqualTo: 'issued')
        .snapshots()
        .map((snap) => _parseAndSort(snap.docs, uid));
  }

  /// Streams issued prescriptions for a specific [bookingId] belonging to [patientUid].
  Stream<List<DoctorPrescription>> streamBookingPrescriptions({
    required String patientUid,
    required String bookingId,
  }) {
    final db = _firestore;
    final uid = patientUid.trim();
    final bid = bookingId.trim();
    if (db == null || uid.isEmpty || bid.isEmpty) {
      return Stream.value(const []);
    }

    return db
        .collection('prescriptions')
        .where('patientId', isEqualTo: uid)
        .where('bookingId', isEqualTo: bid)
        .where('status', isEqualTo: 'issued')
        .snapshots()
        .map(
          (snap) => _parseAndSort(snap.docs, uid)
              .where((p) => p.bookingId == bid)
              .toList(),
        );
  }

  static List<DoctorPrescription> _parseAndSort(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    String expectedPatientUid,
  ) {
    final list = <DoctorPrescription>[];
    for (final doc in docs) {
      final parsed = DoctorPrescription.fromMap(doc.id, doc.data());
      // Defensive guard: never expose drafts or another patient's documents.
      if (parsed.isIssued && parsed.patientId == expectedPatientUid) {
        list.add(parsed);
      }
    }
    list.sort((a, b) {
      final da = a.prescriptionDate ??
          a.createdAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.prescriptionDate ??
          b.createdAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return list;
  }
}
