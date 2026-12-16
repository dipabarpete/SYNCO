# SYNCO Next Steps (Pre-Release)

## 1. Per-User Watch Telemetry Path
- Currently, the Kyra hardware watch prototype writes live readings to a single shared Firestore document: `kyra_watch/live`.
- Before production release, migrate the firmware/cloud ingestion and the app's `WatchConnection` reader to a per-user path such as `users/{uid}/watch/live`, and enforce `allow read: if isOwner(userId); allow write: if false;` (or device-authenticated write) in `firestore.rules`.

## 2. Replace Simulated Watch Connection with Real BLE
- `kSimulateWatchConnection` in `lib/features/home/services/kyra_watch_service.dart` is currently `true` and routes through `SimulatedWatchConnection`.
- Before release:
  1. Set `kSimulateWatchConnection = false`.
  2. Implement `BleWatchConnection` (implementing `WatchConnection`) using the real Kyra Watch GATT service/characteristic UUIDs and packet decoder.
  3. Deploy the updated `firestore.rules` (see `docs/firestore_rules_kyra_watch.diff` for the temporary prototype rule).

## 3. Push Notification When Doctor Confirms Appointment
- Local 15-minute pre-appointment reminders are scheduled on-device via `NotificationService`.
- Sending a remote push notification (FCM) to the patient's device immediately when the doctor confirms an appointment requires a Firebase Cloud Function listening to `bookings/{bookingId}` `onUpdate`.

