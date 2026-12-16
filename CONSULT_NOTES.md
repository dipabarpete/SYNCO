# Consult & Doctor Portal Schema Analysis (`CONSULT_NOTES.md`)

> **Scope Note**: The external `"Doctor's Portal"` folder outside the workspace could not be inspected because sandbox permissions restrict reading paths outside `c:\Users\adity\Downloads\SYNCO`. This analysis is based on the in-repo Doctor Portal (`lib/features/doctor_dashboard/`), patient Consult module (`lib/features/doctor/`), and `firestore.rules`.

## 1. Real Firestore Schema

### `bookings/{bookingId}`
- **Identifiers**: `userId` (`String`, patient UID), `doctorId` (`String`, doctor UID), `patientName` (`String`)
- **Schedule**:
  - `date`: Firestore `Timestamp` or ISO-8601 `String` (including microseconds) or `YYYY-MM-DD`
  - `time` / `slot`: `String` (e.g., `"04:00 PM"`)
  - `startAt`: optional `Timestamp` or ISO `String`
  - Missing or unparseable dates/times fall back gracefully to `"Time to be confirmed"` without crashing.
- **Mode & Reason**: `mode` (`'online'` | `'offline'`), `consultationType` / `type` (`'video'` | `'call'` | `'chat'`), `issue` / `reason` / `reasonForConsultation` (`String`)
- **Lifecycle `status`**: `'requested'` | `'confirmed'` | `'declined'` | `'cancelled'` | `'completed'` | `'missed'`
- **Meet & Consent**: `meetLink` / `meet_link` (`String?`), `consentAcceptedAt` / `meetConsentAt` (`Timestamp` / ISO `String?`)
- **Timestamps**: `createdAt`, `updatedAt`, `requestedAt`, `acceptedAt`, `declinedAt`, `cancelledAt`, `completedAt`
- **Patient-Facing Shared Note (Added)**:
  - `patientNote` (`String?`)
  - `patientNoteUpdatedAt` (`Timestamp` / ISO `String?`)
  - `patientNoteShared` (`bool`, default `false`)

### `doctors/{doctorId}`
- `name` (`String`), `specialization` (`String`), `specializations` (`List<String>`), `qualifications` (`List<String>`), `licenseId` (`String?`, registration number), `photoUrl` (`String?`), `consultationFee` (`int`), `clinicName` (`String?`), `clinicLocation` (`String?`)

### Private Doctor Consultation Notes (Never Exposed to Patient)
- `consultations/{appointmentId}`: clinical session state and doctor-only notes.
- `users/{userId}/health_summaries/{appointmentId}`: clinical summary records.
- Patient-facing notes use ONLY `bookings/{bookingId}.patientNote` when `patientNoteShared == true`.

## 2. Implementation Plan
1. Extend `Appointment` (`lib/features/doctor/models/appointment.dart`) with null-safe parsing for `Timestamp`, ISO strings (including microseconds), and separate `date` + `time`/`slot` strings, plus `AppointmentStatus.missed`, `meetLink`, `consentAcceptedAt`, `patientNote`, `patientNoteUpdatedAt`, and `patientNoteShared`.
2. Add a minimal **"Note for patient"** box with **"Share with patient"** in the in-repo Doctor Portal (`lib/features/doctor_dashboard/screens/consultation_session_screen.dart`), with helper text: `"This note is visible to the patient. Your private notes stay private."`
3. Redesign the Bookings / Consult appointments experience in `FindDoctorScreen` (`Bookings` tab) and `MyAppointmentsScreen` + `AppointmentDetailSheet`:
   - Next appointment hero card with live countdown and 10-minute-prior `"Join Google Meet"` button (with first-time consent sheet).
   - Upcoming / Past segmented control grouped by date.
   - Appointment detail bottom sheet with status timeline, registration number, copyable Meet link, `"Cancel appointment"` (only before start), and `"Note from your doctor"`.
   - 15-minute local notification reminder for confirmed appointments (`NotificationService`).
4. Provide `firestore.rules.proposed` (merged with existing `firestore.rules`, not deployed).
