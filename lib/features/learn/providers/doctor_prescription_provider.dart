import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../wellness/women_exercise_model.dart';
import '../models/doctor_prescription.dart';
import '../services/doctor_prescription_repository.dart';

final doctorPrescriptionRepositoryProvider =
    Provider<DoctorPrescriptionRepository>((ref) {
  return DoctorPrescriptionRepository();
});

/// Real-time stream of issued prescriptions for the currently signed-in patient.
/// Automatically reacts to authentication changes.
final doctorPrescriptionsProvider =
    StreamProvider<List<DoctorPrescription>>((ref) {
  final authState = ref.watch(authNotifierProvider);
  final uid = authState.user?.id ?? '';
  if (uid.isEmpty) {
    return Stream.value(const <DoctorPrescription>[]);
  }
  final repo = ref.watch(doctorPrescriptionRepositoryProvider);
  return repo.streamIssuedPrescriptions(uid);
});

/// Newest issued prescription containing actual diet plan data.
final latestDoctorDietPrescriptionProvider =
    Provider<DoctorPrescription?>((ref) {
  final list =
      ref.watch(doctorPrescriptionsProvider).valueOrNull ?? const [];
  for (final p in list) {
    if (p.hasDietPlan) return p;
  }
  return null;
});

/// Newest issued prescription containing actual exercise plan data.
final latestDoctorExercisePrescriptionProvider =
    Provider<DoctorPrescription?>((ref) {
  final list =
      ref.watch(doctorPrescriptionsProvider).valueOrNull ?? const [];
  for (final p in list) {
    if (p.hasExercisePlan) return p;
  }
  return null;
});

/// Real-time stream of issued prescriptions for a specific [bookingId]
/// belonging to the currently signed-in patient.
final bookingPrescriptionsProvider =
    StreamProvider.family<List<DoctorPrescription>, String>((ref, bookingId) {
  final authState = ref.watch(authNotifierProvider);
  final uid = authState.user?.id ?? '';
  if (uid.isEmpty || bookingId.trim().isEmpty) {
    return Stream.value(const <DoctorPrescription>[]);
  }
  final repo = ref.watch(doctorPrescriptionRepositoryProvider);
  return repo.streamBookingPrescriptions(
    patientUid: uid,
    bookingId: bookingId,
  );
});

/// Loads the bundled `women_exercises.json` catalog once for Lottie resolution.
final womenExerciseCatalogProvider =
    FutureProvider<WomenExerciseCatalog>((ref) {
  return WomenExerciseRepository().loadCatalog();
});
