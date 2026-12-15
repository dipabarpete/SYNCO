<div align="center">
  <img src="assets/images/app_logo.png" alt="SYNCO App Logo" width="100" />
  <h1>SYNCO</h1>
  <p><strong>A Flutter and Firebase women's health, cycle tracking, and PCOS wellness companion.</strong></p>
  <p><strong>Developed by DIPA BARPETE</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-%5E3.12.2-0175C2?style=flat-square&logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20Storage-FFCA28?style=flat-square&logo=firebase&logoColor=black" alt="Firebase" />
    <img src="https://img.shields.io/badge/State-Riverpod-00A8E8?style=flat-square" alt="Riverpod" />
    <img src="https://img.shields.io/badge/AI-Gemini%203.5%20Flash%20Lite-4285F4?style=flat-square" alt="Gemini API" />
    <img src="https://img.shields.io/badge/Developer-DIPA%20BARPETE-F780AC?style=flat-square" alt="Developer DIPA BARPETE" />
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
- [Project Structure](#project-structure)
- [Firestore Collections](#firestore-collections)
- [Getting Started](#getting-started)
- [Security and Privacy](#security-and-privacy)
- [Developer](#developer)

---

## Overview

**SYNCO** (`hersync`) is a Flutter and Firebase mobile application for menstrual cycle tracking, PCOS risk awareness, symptom logging, AI-assisted wellness guidance, and doctor consultations.

- **For Users**: Track cycles and fertility windows, log daily symptoms, scan meals, interpret lab reports with built-in safety holds, practice cycle-synced yoga, chat with Kyra AI, and book doctors or clinics.
- **For Doctors**: Use the dedicated Doctor Portal to manage appointment requests, schedules, consultation rooms, and patient summaries.

---

## Key Features

- **Auth & Onboarding**: Email, Google Sign-In, and phone OTP auth with role-based routing (`UserRole.user` / `UserRole.doctor`) and a 10-step early PCOS risk assessment.
- **Home & Kyra Wearable Prototype**: Cycle overview, quick tool cards, and a 6-second simulated Bluetooth pairing demo for sleep, steps, SpO2, and heart rate.
- **Cycle & Fertility Tracking**: Interactive week strip and full calendar (`table_calendar`) with period, fertile window, ovulation estimates, and cycle analysis reports.
- **Learn Hub & Guided Yoga**: Cycle-synced Lottie exercises (`assets/lottie/`), countdown session timer, topic articles, and fixed report-based diet plans.
- **Kyra AI, Food Scanner & Lab Report Interpreter**:
  - **Kyra AI**: Streaming assistant grounded to cycle, trackers, and confirmed lab reports, with English (`en_IN`) and Hindi (`hi_IN`) voice input.
  - **Food Scanner**: Structured, report-personalized meal analysis with nutrition breakdown and alternatives.
  - **Lab Report Interpreter**: Consent-gated PDF/photo extraction with deterministic range checks and medical safety holds.
- **Consult (Doctors, Hospitals & Bookings)**: Searchable 3-tab directory with specialty filters, online/clinic mode, sorting, and appointment booking.
- **Whisper Room**: Anonymous community feed with category filters and EXIF-stripped image uploads.

---

## App Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center" width="25%">
        <img src="docs/screenshots/01-home-dashboard.jpg" alt="SYNCO Home Dashboard" width="200" /><br />
        <sub><strong>Home Dashboard</strong><br />Cycle overview and quick tools</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/02-cycle-and-fertility.jpg" alt="My Cycle and Fertility" width="200" /><br />
        <sub><strong>Cycle &amp; Fertility</strong><br />Calendar strip and phase insights</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/03-learn-hub.jpg" alt="Learn Hub" width="200" /><br />
        <sub><strong>Learn Hub</strong><br />Movement stats and report plans</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/04-guided-yoga-timer.jpg" alt="Guided Yoga Timer" width="200" /><br />
        <sub><strong>Guided Yoga Timer</strong><br />Countdown ring and form steps</sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="25%">
        <img src="docs/screenshots/05-move-with-your-cycle.jpg" alt="Move With Your Cycle" width="200" /><br />
        <sub><strong>Move With Your Cycle</strong><br />Lottie-guided cycle exercises</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/06-learn-topic-articles.jpg" alt="Learn Topic Articles" width="200" /><br />
        <sub><strong>Topic Articles</strong><br />Reproductive health guides</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/07-kyra-ai-companion.jpg" alt="Kyra AI Companion" width="200" /><br />
        <sub><strong>Kyra AI Companion</strong><br />Report-grounded chat &amp; voice</sub>
      </td>
      <td align="center" width="25%">
        <img src="docs/screenshots/08-kyra-wearable-pairing.jpg" alt="Kyra Wearable Pairing" width="200" /><br />
        <sub><strong>Kyra Pairing</strong><br />Simulated Bluetooth flow</sub>
      </td>
    </tr>
    <tr>
      <td colspan="2" align="center" width="50%">
        <img src="docs/screenshots/09-home-kyra-connected.jpg" alt="Home with Kyra Connected" width="200" /><br />
        <sub><strong>Kyra Connected</strong><br />Simulated sleep, steps, SpO2 &amp; HR</sub>
      </td>
      <td colspan="2" align="center" width="50%">
        <img src="docs/screenshots/10-find-a-doctor.jpg" alt="Find a Doctor Screen" width="200" /><br />
        <sub><strong>Find a Doctor</strong><br />Doctors, hospitals &amp; bookings</sub>
      </td>
    </tr>
  </table>
</div>

---

## Project Document (PDF)

<p align="center">
  <a href="docs/pdf/synco-project-document.pdf">
    <img src="docs/pdf/preview.png" alt="SYNCO Project Document Page 2 Preview" width="640" />
  </a>
</p>

<p align="center">
  <a href="docs/pdf/synco-project-document.pdf">Download / view the full PDF document</a>
</p>

The presentation covers the PCOS problem statement, SYNCO solution architecture, proof-of-concept survey insights, and impact model.

---

## Workflows

### App & Role Routing

```mermaid
flowchart TD
    A[App Launch] --> B{Signed In?}
    B -- No --> C[Welcome / Login / Sign Up]
    C --> D[Role Selection]
    B -- Yes --> E{Role?}
    E -- Doctor --> F[Doctor Portal]
    E -- User --> G[Home / Whisper / Consult / Learn / Health]
```

### Doctor Consultation & Booking

```mermaid
sequenceDiagram
    participant U as Patient
    participant FS as Firestore
    participant D as Doctor Portal

    U->>FS: Browse doctors & hospitals, create booking
    FS-->>D: Real-time booking request
    D->>FS: Confirm or decline booking
    U->>FS: Join Consultation Room / Chat
    D->>FS: Complete session & notes
```

### Lab Report Analysis

```mermaid
flowchart LR
    U[Upload PDF/Photo with Consent] --> EX[Gemini Extraction]
    EX --> V[User Verifies Values]
    V --> CMP[In-Code Range Check]
    CMP --> SG{Safety Hold?}
    SG -- Yes --> DOC[Consult Doctor Notice]
    SG -- No --> PLN[Filtered Diet & Exercise Plan]
```

---

## Tech Stack

| Category | Technology | Purpose |
| :--- | :--- | :--- |
| Framework | Flutter (`Dart ^3.12.2`) | Cross-platform UI |
| State & Routing | `flutter_riverpod`, `go_router` | State management and navigation |
| Backend | `firebase_auth`, `cloud_firestore`, `firebase_storage` | Auth, real-time DB, media storage |
| AI | Gemini REST (`gemini-3.5-flash-lite`) | Streaming chat, food scan, report extraction |
| Voice & Media | `speech_to_text`, `image_picker`, `file_picker`, `image` | EN/HI voice input, camera/gallery, EXIF strip |
| UI & Charts | `lottie`, `table_calendar`, `fl_chart`, `google_fonts`, `shimmer` | Animations, calendars, charts, typography |

---

## Project Structure

```text
lib/
├── core/          # GeminiService, theme tokens, shared widgets, backend wiring
├── features/
│   ├── auth/                  # Login, OTP, splash, AuthNotifier
│   ├── cycle/                 # Cycle & fertility calendar, insights
│   ├── doctor/                # Find a Doctor, Hospitals, Bookings, Profile
│   ├── doctor_dashboard/      # Doctor Portal, requests, consultation room
│   ├── health/                # Trackers (sleep, water, steps, food, weight)
│   ├── home/                  # Home dashboard, Kyra wearable UI prototype
│   ├── kyra/                  # Kyra AI chat, Food Scanner, Lab Report Interpreter
│   ├── onboarding/            # Role selection & onboarding
│   ├── symptoms_assessment/   # 10-step early PCOS risk assessment
│   ├── wellness/              # Learn hub, Move with your cycle, yoga timer
│   └── whisper_room/          # Anonymous community feed & notifications
├── models/        # UserProfile, CycleData, KyraMessage
├── providers/     # Riverpod providers
├── app.dart       # Root MaterialApp & bottom navigation shell
└── main.dart      # App entry point
```

---

## Firestore Collections

- `users/{userId}` (subcollections: `period_logs`, `symptom_logs`, `lab_reports`, `kyra_chats`, `notifications`)
- `doctors/{doctorId}` (subcollection: `reviews`) and `doctor_verifications/{doctorId}`
- `hospitals/{hospitalId}`
- `bookings/{bookingId}`, `consultations/{appointmentId}`, and `chats/{chatId}/messages`
- `whisper_posts/{postId}`

---

## Getting Started

1. **Install dependencies**
   ```bash
   flutter pub get
   ```
2. **Configure Firebase**
   ```bash
   flutterfire configure
   ```
3. **Add `secrets.json` in the project root** (gitignored)
   ```json
   {
     "GEMINI_API_KEY": "your_gemini_api_key_here"
   }
   ```
4. **Run the app**
   ```bash
   flutter run --dart-define-from-file=secrets.json
   ```
5. **Run checks**
   ```bash
   flutter analyze
   flutter test
   ```

---

## Security and Privacy

- **Firestore Rules**: Strict per-user ownership on `users/{userId}` and private health subcollections (`firestore.rules`).
- **Media Privacy**: Community uploads are compressed and stripped of EXIF location metadata.
- **Medical Disclaimer**: SYNCO provides informational wellness tracking only and is not a substitute for professional medical diagnosis, contraception, or treatment.

---

## Developer

> **Developed by DIPA BARPETE**
>
> Designed and engineered the SYNCO Flutter + Firebase women's health platform, AI integrations, and clinical consultation workflows.

- **License**: Proprietary (`publish_to: 'none'`)
