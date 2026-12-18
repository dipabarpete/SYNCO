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

## 4. Daily Steps Baseline & Watch Reset Handling
- The watch's `steps` counter resets whenever the device restarts, so the raw `steps` value in `kyra_watch/live` is not guaranteed to be a full daily total.
- Before release, track a per-user, per-date daily baseline at `users/{uid}/watchDaily/{yyyy-MM-dd}` with:
  - `steps` (int): accumulated daily step total for that date.
  - `lastRawSteps` (int): the last raw counter value observed from the watch.
  - `updatedAt` (Timestamp): last update time.
- **Delta & reset detection**:
  - If `rawSteps >= lastRawSteps`: `delta = rawSteps - lastRawSteps`; increment `steps` by `delta` and set `lastRawSteps = rawSteps`.
  - If `rawSteps < lastRawSteps` (watch restarted/reset): treat `rawSteps` as a fresh segment, increment `steps` by `rawSteps`, and set `lastRawSteps = rawSteps`.
  - On a new calendar day (`yyyy-MM-dd`), initialize a new document with `steps = 0` and `lastRawSteps = rawSteps` so yesterday's counter isn't carried into today.
- **Per-user path requirement**: `kyra_watch/live` is a prototype shared path and must be migrated to a per-user path (e.g., `users/{uid}/watch/live`) before release, with owner-only Firestore security rules.

