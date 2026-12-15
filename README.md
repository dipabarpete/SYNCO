<div align="center">
  <img src="assets/images/app_logo.png" alt="SYNCO App Logo" width="110" />
  <h1>SYNCO</h1>
  <p><strong>A Flutter and Firebase women's health, cycle tracking, and PCOS wellness companion.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-%5E3.12.2-0175C2?style=flat-square&logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20Storage-FFCA28?style=flat-square&logo=firebase&logoColor=black" alt="Firebase" />
    <img src="https://img.shields.io/badge/State-Riverpod-00A8E8?style=flat-square" alt="Riverpod" />
    <img src="https://img.shields.io/badge/AI-Gemini%203.5%20Flash%20Lite-4285F4?style=flat-square" alt="Gemini API" />
    <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20Web-555555?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/License-Proprietary-lightgrey?style=flat-square" alt="License" />
  </p>
</div>

---

## Table of Contents

- [Overview](#overview)
- [Key Features](#key-features)
- [App Screenshots](#app-screenshots)
- [Project Document (PDF)](#project-document-pdf)
- [Workflows](#workflows)
- [Tech Stack](#tech-stack)
- [System Architecture](#system-architecture)
- [Firestore Data Model](#firestore-data-model)
- [Getting Started](#getting-started)
- [Environment and Configuration](#environment-and-configuration)
- [Security and Privacy](#security-and-privacy)
- [Testing](#testing)
- [Roadmap and Developer](#roadmap-and-developer)
- [Contributing, License, and Contact](#contributing-license-and-contact)

---

## Overview

**SYNCO** (package name `hersync`) is a cross-platform mobile application built with Flutter and Firebase to support women's menstrual health, PCOS awareness, daily symptom logging, and clinical care coordination.

- **Problem Solved**: Women managing menstrual irregularities or PCOS often rely on disconnected tools for cycle logs, lab reports, diet/exercise guidance, anonymous peer support, and doctor consultations. SYNCO brings these workflows into one cohesive, privacy-conscious application.
- **Target Users**:
  - **Patients / Everyday Users**: Track cycles, log symptoms, interpret lab reports with safety guardrails, scan meals, practice cycle-synced yoga, chat with Kyra AI, and book gynecologists or clinics.
  - **Doctors / Clinicians**: Access a dedicated Doctor Portal to manage appointment requests, availability slots, active consultation sessions, and shared patient health summaries.

---

## Key Features

### Authentication and Onboarding
- Email/password, Google Sign-In, and phone OTP authentication backed by Firebase Auth.
- Role-aware routing (`UserRole.user` and `UserRole.doctor`) via `AuthNotifier` and `UserProfile`.
- Multi-step onboarding questionnaire with skip/skip-all support and early PCOS risk assessment.

### Home Dashboard and Kyra Wearable Prototype
- Personalized greeting, cycle overview card, and quick-access cards for Food Scanner, Lab Report Interpreter, and Symptom Analysis.
- **Connect Kyra**: Simulated 6-second Bluetooth pairing and disconnection flow displaying prototype metrics (Average Sleep, Steps, Oxygen Level, Heart Rate) clearly labeled as simulated demo data.

### Cycle and Fertility Tracking
- Interactive week strip and full calendar (`table_calendar`) highlighting period days, fertile window, and ovulation estimates.
- Four-phase breakdown (Menstrual, Follicular, Ovulation, Luteal) with phase-specific insights and Cycle Analysis Report.

### Symptom Logging and Early PCOS Risk Assessment
- Daily symptom and mood logging (`DailySymptomLog`) with persistent history in Firestore.
- Guided 10-step early risk assessment flow including a pregnancy-aware safety gate.

### Learn Hub and Guided Yoga / Exercise
- Cycle-synced movement hub ("Move with your cycle") powered by Lottie animations (`assets/lottie/`) and structured exercise metadata (`assets/data/women_exercises.json`).
- Built-in guided session timer with step-by-step instructions and safety stop controls.
- Topic-based educational articles and personalized diet/exercise report plans from fixed content (`fixed_wellness_plans.dart`).

### Kyra AI Companion, Food Scanner, and Lab Report Interpreter
- **Kyra AI Companion**: Streaming chat powered by Gemini REST (`gemini-3.5-flash-lite`), grounded to the user's cycle phase, health score, and confirmed lab reports, with English (`en_IN`) and Hindi (`hi_IN`) voice-to-text input (`speech_to_text`).
- **Food Scanner**: Camera and gallery food/label capture with AI nutritional feedback.
- **Lab Report Interpreter**: Consent-gated PDF/photo upload, structured value extraction (`AiAnalysisService`), deterministic in-code range comparison (`RangeStatus`: low, normal, high, very abnormal, cannot assess), user verification, and strict safety holds (under 18, pregnancy, eating disorder history, injury/heart clearance).

### Whisper Room Community
- Anonymous community feed (`whisper_posts`) with category filters, comments, likes, and optional compressed image uploads (EXIF metadata stripped).

### Find a Doctor, Hospitals, and Booking
- Unified 3-tab interface (**Doctors**, **Hospitals**, **Bookings**) with search, specialty chips, consultation mode filter (Online / Clinic Visit), and sorting (Suggested, Nearby, Top Rated, Lowest Fee).
- Detailed `DoctorProfileScreen` with qualifications, experience, clinic details, availability slots, and appointment booking (`bookings` collection).

### Doctor Portal
- Dedicated `DoctorDashboardScreen` for verified doctors featuring Home overview, Appointments management, Consultation Room (`consultations` and `chats`), New Requests (accept/decline), Patient Health Summaries, and Profile/Availability settings.

### Notifications, Reminders, Partner, and Pink Corner
- Custom local reminders (`flutter_local_notifications`) and in-app notifications feed.
- Partner sharing (`features/partner/`) and curated wellness space (`features/pink_corner/`).

---

## App Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center" width="25%">
        <img src="docs/screenshots/01-home-dashboard.jpg" alt="SYNCO Home Dashboard" width="210" /><br />
        <sub><strong>Home Dashboard</strong><br />Cycle overview and quick tools</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/02-cycle-and-fertility.jpg" alt="My Cycle and Fertility Screen" width="210" /><br />
        <sub><strong>Cycle &amp; Fertility</strong><br />Calendar strip and phase insights</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/03-learn-hub.jpg" alt="Learn Hub Screen" width="210" /><br />
        <sub><strong>Learn Hub</strong><br />Movement stats and report plans</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/04-guided-yoga-timer.jpg" alt="Guided Yoga Timer Screen" width="210" /><br />
        <sub><strong>Guided Yoga Timer</strong><br />Countdown ring and form steps</sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="25%">
        <img src="docs/screenshots/05-move-with-your-cycle.jpg" alt="Move With Your Cycle Screen" width="210" /><br />
        <sub><strong>Move With Your Cycle</strong><br />Lottie-guided cycle exercises</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/06-learn-topic-articles.jpg" alt="Learn Topic Articles Screen" width="210" /><br />
        <sub><strong>Topic Articles</strong><br />Curated reproductive health guides</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/07-kyra-ai-companion.jpg" alt="Kyra AI Companion Chat Screen" width="210" /><br />
        <sub><strong>Kyra AI Companion</strong><br />Report-grounded chat &amp; voice input</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/08-kyra-wearable-pairing.jpg" alt="Kyra Wearable Pairing Modal" width="210" /><br />
        <sub><strong>Kyra Pairing Prototype</strong><br />Simulated Bluetooth connection flow</sub>
      </td>
    </tr>
    <tr>
      <td colspan="2" align="center" width="50%">
        <img src="docs/screenshots/09-home-kyra-connected.jpg" alt="Home Dashboard with Kyra Connected" width="210" /><br />
        <sub><strong>Kyra Connected State</strong><br />Simulated sleep, steps, SpO2, and HR cards</sub>
      </td>
      <td colspan="2" align="center" width="50%">
        <img src="docs/screenshots/10-home-health-overview.jpg" alt="Home Health Overview" width="210" /><br />
        <sub><strong>Health Status Overview</strong><br />Connected dashboard layout</sub>
      </td>
    </tr>
  </table>
</div>

---

## Project Document (PDF)

<p align="center">
  <a href="docs/pdf/synco-project-document.pdf">
    <img src="docs/pdf/preview.png" alt="SYNCO Project Document First Page Preview" width="640" />
  </a>
</p>

<p align="center">
  <a href="docs/pdf/synco-project-document.pdf">Download / view the PDF document</a>
</p>

The attached project presentation (7 pages, Team **Pixel Pioneer's**, LNCT University Bhopal) outlines the problem statement around delayed PCOS diagnosis, the SYNCO solution architecture, proof-of-concept survey findings, and the planned freemium model. Note that the broader concept deck includes future/cloud architecture ideas, whereas the sections below document what is implemented in this Flutter and Firebase repository.

---

## Workflows

### 1. User Application Flow

```mermaid
flowchart TD
    A[App Launch] --> B{Firebase Auth User?}
    B -- No --> C[Welcome / Login / Sign Up]
    C --> D[Role Selection: User or Doctor]
    B -- Yes --> E{User Role?}
    E -- Doctor --> F[Doctor Portal Shell]
    E -- User --> G{Onboarding Completed or Skipped?}
    G -- No --> H[Onboarding & Risk Assessment]
    H --> I[Main User Shell]
    G -- Yes --> I[Main User Shell]
    I --> I1[Home Dashboard]
    I --> I2[Whisper Room]
    I --> I3[Consult: Doctors / Hospitals / Bookings]
    I --> I4[Learn & Cycle Movement]
    I --> I5[Health & Cycle Tracking]
```

### 2. Doctor Consultation and Booking Flow

```mermaid
sequenceDiagram
    participant U as Patient (User)
    participant FS as Cloud Firestore
    participant D as Doctor Portal

    U->>FS: Browse verified doctors & hospitals
    U->>FS: Create booking (status: requested)
    FS-->>D: Real-time new request notification
    D->>FS: Update booking (confirmed / declined)
    FS-->>U: Booking status updated
    U->>FS: Join Consultation Room / Chat
    D->>FS: Send messages & complete session
    U->>FS: Submit consultation review
```

### 3. Data Flow

```mermaid
flowchart LR
    UI[Flutter UI Screens] --> RP[Riverpod Providers]
    RP --> FB[Firebase Auth / Firestore / Storage]
    RP --> SP[SharedPreferences & Local Notifications]
    RP --> GS[GeminiService REST Client]
    GS --> GM[Gemini 3.5 Flash Lite API]
    FB --> UI
    SP --> UI
```

### 4. Lab Report Analysis Flow

```mermaid
flowchart TD
    U1[Upload PDF or Photo with Consent] --> AI[Gemini Extraction via AiAnalysisService]
    AI --> V1[User Verifies Extracted Values & Ranges]
    V1 --> CMP[In-Code Range Comparison: Low / Normal / High / Very Abnormal / Cannot Assess]
    CMP --> SQ[Safety Screening: Age, Pregnancy, Heart/Injury, Eating Disorder]
    SQ --> GATE{Safety Hold Triggered?}
    GATE -- Yes --> DOC[Show Doctor Consultation Warning Only]
    GATE -- No --> ADV{Doctor Advised Diet & Exercise?}
    ADV -- No / Not Sure --> DOC
    ADV -- Yes --> PLAN[Show Filtered Fixed Diet Plan & Cycle Exercise Plan]
```

### 5. Doctor and Hospital Side Flow

```mermaid
flowchart TD
    D1[Doctor Login] --> DV[DoctorDashboardScreen]
    DV --> DH[Home: Today's Schedule & Metrics]
    DV --> DR[Requests: Accept or Decline Bookings]
    DV --> DA[Appointments & Availability Slots]
    DV --> DC[Consultation Room & Patient Summary]
    H1[Hospitals Collection in Firestore] --> HF[Surfaced in Consult -> Hospitals Tab]
```

---

## Tech Stack

| Category | Technology | Purpose |
| :--- | :--- | :--- |
| Framework | Flutter (`sdk: ^3.12.2`) | Cross-platform UI for Android, iOS, and Web |
| State Management | `flutter_riverpod` (`^2.6.1`) | Reactive providers for auth, cycle, health, doctor, and AI state |
| Navigation | `go_router`, `IndexedStack`, `Navigator` | Role-based routing and persistent bottom-tab navigation |
| Backend & Auth | `firebase_core`, `firebase_auth`, `google_sign_in` | User authentication and session restoration |
| Database & Storage | `cloud_firestore`, `firebase_storage` | Real-time user data, bookings, chats, and media uploads |
| AI Integration | `http` + Gemini REST (`gemini-3.5-flash-lite`) | Streaming chat, food analysis, and structured lab report extraction |
| Voice & Media | `speech_to_text`, `image_picker`, `file_picker`, `image` | EN/HI voice input, camera/gallery capture, EXIF stripping |
| Charts & Calendar | `fl_chart`, `table_calendar`, `percent_indicator` | Cycle charts, fertility calendar, and progress indicators |
| Animations & UI | `lottie`, `google_fonts`, `shimmer` | Guided yoga animations, typography, and loading skeletons |
| Notifications & PDF | `flutter_local_notifications`, `pdf`, `printing`, `share_plus` | Local reminders and shareable/printable summaries |

---

## System Architecture

SYNCO follows a feature-first modular structure under `lib/` backed by Riverpod state providers and Firebase services:

```text
lib/
├── core/
│   ├── backend.dart              # Firebase/backend service wiring
│   ├── gemini_service.dart       # Direct Gemini REST client with streaming & cache
│   ├── models/                   # Shared core models
│   ├── navigation/               # AppNavigator and route helpers
│   ├── providers/                # Global & notification providers
│   ├── services/                 # Notification controller & core services
│   ├── theme/                    # AppColors, AppTheme, typography tokens
│   └── widgets/                  # Shared UI widgets (SyncoFloralBackground, buttons)
├── features/
│   ├── auth/                     # Login, phone OTP, splash, AuthNotifier
│   ├── cycle/                    # Cycle & fertility calendar, phase insights, reports
│   ├── doctor/                   # Find a Doctor, Hospitals, Bookings, DoctorProfile
│   ├── doctor_dashboard/         # Doctor Portal shell, requests, consultation room
│   ├── health/                   # Health tracking, symptom & vitals logs
│   ├── home/                     # Home dashboard, Kyra wearable UI prototype
│   ├── kyra/                     # Kyra AI chat, Food Scanner, Lab Report Interpreter
│   ├── onboarding/               # Role selection and onboarding screens
│   ├── partner/                  # Partner sharing features
│   ├── pink_corner/              # Wellness articles and guides
│   ├── symptoms_assessment/      # 10-step early PCOS risk assessment
│   ├── wellness/                 # Learn hub, Move with your cycle, yoga timer
│   └── whisper_room/             # Anonymous community feed, posts, notifications
├── models/                       # UserProfile, AppUser, CycleData
├── providers/                    # Top-level Riverpod providers
├── app.dart                      # Root MaterialApp and HerSyncMainLayout
├── firebase_options.dart         # Generated Firebase configuration (gitignored)
└── main.dart                     # Entry point and startup initialization
```

---

## Firestore Data Model

Defined and enforced in `firestore.rules`:

| Collection / Path | Purpose | Key Fields |
| :--- | :--- | :--- |
| `users/{userId}` | Patient and doctor profiles | `uid`, `name`, `email`, `phone`, `role`, `onboardingCompleted`, `pcosDiagnosisStatus` |
| `users/{userId}/period_logs` | Logged menstrual periods | `startDate`, `endDate`, `flowIntensity`, `createdAt` |
| `users/{userId}/symptom_logs` | Daily physical & mood symptoms | `date`, `symptoms`, `mood`, `notes` |
| `users/{userId}/lab_reports` | Verified lab report summaries | `reportDate`, `items`, `summary`, `confirmedAt` |
| `users/{userId}/kyra_chats` | Saved Kyra AI conversation history | `role`, `text`, `timestamp`, `attachedReportId` |
| `users/{userId}/notifications` | User-specific notification records | `title`, `body`, `type`, `isRead`, `createdAt` |
| `doctors/{doctorId}` | Verified doctor directory profiles | `name`, `specialization`, `qualifications`, `experience`, `rating`, `consultationFee`, `mode`, `clinicName`, `isVerified` |
| `doctors/{doctorId}/reviews` | Patient reviews per consultation | `rating`, `comment`, `patientId`, `createdAt` |
| `hospitals/{hospitalId}` | Hospital and clinic directory | `name`, `address`, `specialties`, `phone`, `rating` |
| `doctor_verifications/{doctorId}` | Doctor verification submissions | `doctorId`, `licenseNumber`, `status`, `submittedAt` |
| `bookings/{bookingId}` | Patient-doctor appointment bookings | `patientId`, `doctorId`, `status`, `mode`, `scheduledAt`, `notes` |
| `consultations/{appointmentId}` | Active consultation session records | `bookingId`, `patientId`, `doctorId`, `summary`, `status` |
| `chats/{chatId}/messages` | Consultation chat messages | `senderId`, `text`, `timestamp` |
| `whisper_posts/{postId}` | Anonymous community posts | `authorId`, `category`, `content`, `imageUrl`, `likesCount`, `createdAt` |

---

## Getting Started

### Prerequisites
- Flutter SDK (compatible with Dart SDK `^3.12.2`)
- Android Studio / Xcode (for mobile builds)
- Firebase CLI and FlutterFire CLI (`flutterfire`)

### Setup and Run

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd SYNCO
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure Firebase**
   ```bash
   flutterfire configure
   ```
   This generates `lib/firebase_options.dart` (excluded from git).

4. **Create `secrets.json` in the project root** (excluded from git)
   ```json
   {
     "GEMINI_API_KEY": "your_gemini_api_key_here"
   }
   ```

5. **Run the app**
   ```bash
   flutter run --dart-define-from-file=secrets.json
   ```

6. **Build release APK**
   ```bash
   flutter build apk --release --dart-define-from-file=secrets.json
   ```

---

## Environment and Configuration

- `secrets.json`: Stores `GEMINI_API_KEY` locally and is passed via `--dart-define-from-file=secrets.json` (also configured in `.vscode/launch.json`). Never commit this file.
- `lib/firebase_options.dart`: Generated by FlutterFire CLI for the `synco-a1613` Firebase project and excluded via `.gitignore`.
- `firestore.rules` & `storage.rules`: Enforce per-user ownership, role-based access for doctors/patients, and image type/size limits on uploads.
- `supabase_flutter` is present in `pubspec.yaml` alongside Firebase dependencies; Firebase is the active primary backend across auth, Firestore, and Storage.

---

## Security and Privacy

- **Access Control**: Firestore security rules restrict `users/{userId}` and its subcollections (`lab_reports`, `kyra_chats`, `period_logs`, `symptom_logs`) strictly to the owning authenticated user.
- **Anonymous Media Hygiene**: Images uploaded to Whisper Room are compressed and stripped of EXIF/location metadata before upload.
- **Clinical & AI Safety Guardrails**: Lab report analysis requires explicit user consent, compares values deterministically in code against printed reference ranges, and enforces safety holds (under 18, pregnancy, eating disorder history, or un-cleared injury/heart conditions).
- **Medical Disclaimer**: SYNCO provides informational wellness tracking and decision-support tools only. Cycle predictions, AI responses, and wellness plans are not intended for contraception, medical diagnosis, or treatment. Always consult a qualified healthcare professional.

---

## Testing

Run static analysis and the test suite:

```bash
flutter analyze
flutter test
```

The `test/` directory covers unit and widget tests for onboarding validation, lab report range evaluation and safety holds, diet/exercise plan filtering, cycle calculations, and UI components.

---

## Roadmap and Developer

### Planned / Next Milestones
- Replace the 6-second simulated Kyra wearable connection prototype with live BLE/Wi-Fi telemetry once hardware GATT UUIDs and packet formats are finalized.
- Expand verified Lottie animation coverage in `assets/lottie/` for additional cycle-synced exercises.
- Complete full end-to-end integration tests across patient and doctor booking flows.

**Developer**: DIPA BARPETE

---

## Contributing, License, and Contact

- **Contributing**: Fork the repository, create a feature branch, ensure `flutter analyze` and `flutter test` pass without regressions, and open a pull request.
- **License**: Proprietary / Private (`publish_to: 'none'` in `pubspec.yaml`).
- **Contact**: For project inquiries or collaboration, contact **DIPA BARPETE** via the repository issue tracker.
