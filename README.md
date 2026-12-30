<div align="center">

<img src="docs/images/apex-logo.png" width="108" alt="APEX Summit launcher icon" />

# APEX

**Train. Fuel. Recover. Progress.**

An Android fitness companion with offline workout logging that brings workouts, nutrition, hydration, sleep, activity and physical progress into one private daily journal.

[![Platform](https://img.shields.io/badge/Platform-Android-FF501D?style=flat-square)](https://www.android.com/)
[![Flutter](https://img.shields.io/badge/Built%20with-Flutter-0B0B0B?style=flat-square&logo=flutter)](https://flutter.dev/)
[![Release](https://img.shields.io/badge/Release-V.0%20Preview-FF501D?style=flat-square)](https://github.com/Akshay-devv/Apex/releases)
[![Offline](https://img.shields.io/badge/Cloud%20beta-Google%20sign%20in-0B0B0B?style=flat-square)](#privacy-and-data)
[![Android CI](https://github.com/Akshay-devv/Apex/actions/workflows/android-build.yml/badge.svg)](https://github.com/Akshay-devv/Apex/actions/workflows/android-build.yml)

[Releases](https://github.com/Akshay-devv/Apex/releases) · [Features](#features) · [Design](#design) · [Getting started](#getting-started) · [Roadmap](#roadmap)

<br/>

<img src="docs/images/apex-home-concept.jpg" width="660" alt="APEX original Home design concept in light and dark themes" />

*Original APEX design concept in light and dark mode. Illustrative sample data; not a captured screenshot of the current build.*

</div>

---

> **Cloud beta 2** · [Configure Supabase and Google](docs/cloud-setup.md) before running this branch. The published V.0 APK remains offline-only.

## Why APEX?

Fitness tracking often means juggling a gym notebook, a calorie counter, a step tracker and a sleep app. That fragments the story of how you train, eat and recover. APEX brings the essentials together, without making logging itself another workout.

- **One daily view:** see today's workout and the health metrics you've recorded.
- **Less repetitive entry:** reuse workout programmes, previous set values and saved meals.
- **Progress you can understand:** compare your own history rather than relying on arbitrary scores.
- **Your journal across devices:** sign in with Google and log workouts offline after setup. Changes sync when the app reconnects.
- **Built for the gym:** a bold, readable interface with metric units (kg, cm, km, g and mL).

The project's first public milestone is **V.0 — Foundation Preview**. Its underlying Android app version is **1.0.1 (build 8)**. This is an early test release, not a production-certified or Play Store release.

## Features

| Area | What's available in V.0 |
| --- | --- |
| **Home** | Today's planned workout, quick start/resume, recorded nutrition, hydration, sleep and steps. |
| **Train** | Editable seven-day programme, default Push/Pull/Legs split, searchable offline exercise library, custom exercises, set logging, previous-performance values, persistent rest timer, session history and best sets. |
| **Fuel** | Daily meal diary, energy and macro totals, starter food catalogue, custom foods, reusable meals, optional manual targets and water logging. |
| **Health** | Sleep schedule, manual sleep records, optional phone inactivity estimates, and self-reported recovery ratings. |
| **Activity** | Manual steps, optional Health Connect step import on compatible Android devices, optional step-length distance estimates and separate activity logs. |
| **Progress** | 7-, 30- and 90-day views, training and nutrition trends, sleep and recovery records, steps, activity minutes, dated body weight and exercise performance. |
| **Profile** | Local profile setup, editable goals, light/dark/system appearance, and backup tools. |
| **Backup & restore** | Password-protected encrypted portable backups via Android's file picker. |

### Training that remembers your work

Start a saved routine or edit it to match your gym. Record your sets with the appropriate units (including per-hand load, bodyweight reps, assistance and timed sets), see past performance, and use the countdown between sets. Finish the session to add it to your history.

### Food and hydration

Build a diary around breakfast, lunch, dinner and snacks. Use reference foods, enter values from food packaging or recipes, save frequently eaten meals and quickly add water. All targets are optional and user-defined; the app does not prescribe a calorie deficit or diet.

### Sleep and recovery

Choose a bedtime and wake-time window. On supported Android devices, you can optionally grant Usage access so APEX estimates the amount of non-interactive phone time in a completed window. Review the estimate or enter the actual duration manually.

**Phone inactivity is not measured sleep.** It does not distinguish sleep stages, wakefulness or time spent away from the phone. No medical readiness score is calculated.

### Steps and activity

Health Connect integration is optional and read-only for steps. Manual logging remains available, and a manual total overrides the imported count rather than adding to it. Other activities are logged separately; APEX does not calculate calorie burn or use GPS routes.

## Design

APEX combines a minimal athletic editorial aesthetic with a practical, high-contrast interface.

| Design element | Direction |
| --- | --- |
| **Identity** | Summit mark — an ascending, angular peak |
| **Accent** | Vermilion orange, `#FF501D` |
| **Dark mode** | Near-black surfaces and off-white type |
| **Light mode** | Warm ivory surfaces and black type |
| **Typography** | Anton for display headings and prominent metrics |
| **Imagery** | Monochrome, high-contrast gym photography |
| **Navigation** | Home · Train · Fuel · Health · Progress |

Original concept art is illustrative. The implemented UI prioritises fast, reliable logging over decorative screens. Body measurements beyond weight, physique photographs and automated coaching are not included in this preview.

## Architecture

```mermaid
flowchart TD
    UI["Flutter / Dart UI"] --> S["Feature stores and validation"]
    S --> N["Android Kotlin method channels"]
    N --> DB[("Account cache and pending writes")]
    S --> C["Google via Supabase Auth"]
    S --> R["Supabase Postgres with revision checks"]
    N --> U["Optional UsageStatsManager"]
    N --> H["Optional Health Connect steps"]
    N --> B["Encrypted backup / restore"]
    B --> F["Android system file picker"]
```

| Layer | Technology |
| --- | --- |
| Mobile UI and app logic | Flutter, Dart, Material UI |
| Native Android integration | Kotlin, Android APIs, Gradle |
| Local persistence | SQLite (versioned JSON snapshot) |
| Sleep estimate | Android UsageStatsManager |
| Steps | Android Health Connect platform integration |
| Backup encryption | AES-256-GCM, PBKDF2-HMAC-SHA256 |
| Continuous integration | GitHub Actions — analysis, tests and Android APK build |

### Repository structure

```text
Apex/
├── README.md
├── docs/
│   ├── images/
│   └── releases/
├── .github/workflows/
│   ├── android-build.yml
│   └── android-release.yml
└── mobile/
    ├── lib/       # UI, feature stores, data validation
    ├── android/   # Android integration and build configuration
    ├── assets/    # Font and original grip photograph
    ├── test/      # Flutter automated tests
    ├── tool/      # Validation and JVM cipher check
    ├── pubspec.yaml
    └── README.md  # Detailed build, implementation and testing guide
```

## Privacy and data

This beta requires a Google-linked APEX account. Your profile, workouts, nutrition, recovery, activity, daily step totals and other journal data sync to Supabase. The device retains a working copy for offline use. The published V.0 app remains local-only.

- Local data is stored in the Android app sandbox; the SQLite database itself has no additional application-level encryption.
- Optional Usage access and Health Connect permissions are enabled by the user. Only the computed aggregates used by APEX are retained, not application names, raw usage events or raw step records.
- Encrypted backups are password-protected. The chosen file provider may be local or a cloud provider selected by the user. APEX does not retain the backup password.
- Uninstalling the app or clearing its data can delete your local records. Export an encrypted backup before switching builds.

APEX is a personal fitness journal, not a medical device or diagnostic tool. Food values, steps and phone-based sleep estimates have limitations.

## Getting started

### Install a preview

Visit [GitHub Releases](https://github.com/Akshay-devv/Apex/releases) for published release packages. The source build is also available from [the successful Android CI run](https://github.com/Akshay-devv/Apex/actions/runs/51961477001) while its artifact remains retained by GitHub.

The preview is debug-signed and intended for testing. Android may reject in-place updates if a new build uses a different signing certificate. **Export your existing records before uninstalling or changing signing keys.** Only install APKs from a source you trust.

### Build from source

Prerequisites: Git, Flutter 3.50.4 stable (Dart SDK compatible with `^3.13.0`), Android Studio / Android SDK and a configured Android toolchain.

```bash
git clone https://github.com/Akshay-devv/Apex.git
cd Apex/mobile
flutter doctor -v
flutter pub get
dart tool/check.dart
flutter analyze
flutter test
flutter run --dart-define="SUPABASE_URL=$SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY"
```

To build a debug APK:

```bash
flutter build apk --debug --dart-define="SUPABASE_URL=$SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY"
```

The output is at `build/app/outputs/flutter-apk/app-debug.apk` under `mobile/`. See the [technical README](mobile/README.md) for setup, permission details, debugging and the owner-signed release workflow.

### Verification

The [V.0 app build](https://github.com/Akshay-devv/Apex/actions/runs/51961477001) passed 35 Flutter tests, static analysis and the JVM backup cipher check, and produced a debug APK. Real-device validation, permanent signing and production distribution remain pending.

## Roadmap

| Milestone | Focus | Status |
| --- | --- | --- |
| **V.0 — Foundation Preview** | Local fitness diary, core modules and Summit brand | Preview |
| **Next — Stabilisation** | Real-world testing, usability improvements, reliability and permanent release signing | Planned |
| **Cloud beta** | Google sign-in, cloud journal, offline workout sync, and simplified Settings, Fuel and Health | In testing |
| **Smart nutrition** | Expanded food catalogue, barcode scanning and faster meal logging | Proposed |
| **Intelligence** | Personalised trends and progression insights | Proposed |
| **Connect & community** | Compatible wearable integrations, shared routines and private challenges | Future exploration |

Future work is exploratory, not a promise that all listed features will ship. The intention is to keep the core experience offline-capable, lightweight and free of mandatory subscriptions.

## Project and feedback

Created by **[C. Akshay Balaji](https://github.com/Akshay-devv)** as an independent personal fitness project.

Found a bug or have an idea? [Open an issue](https://github.com/Akshay-devv/Apex/issues/new) with your Android version, app version and steps to reproduce. Avoid including identifiable health data, credentials or private backups.

### Acknowledgements and licensing

The Anton font is distributed under the [SIL Open Font License](mobile/assets/OFL.txt). Flutter template notices are in [FLUTTER-LICENSE](mobile/FLUTTER-LICENSE). Source code and original APEX artwork do not currently have a separately declared repository-wide license; do not assume redistribution rights.

---

<div align="center">

**APEX — Build your own peak.**

</div>
