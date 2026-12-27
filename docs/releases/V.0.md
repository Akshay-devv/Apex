# APEX V.0 — Foundation Preview

The first numbered public preview of APEX: a private, offline-first Android fitness journal. This release captures the implemented app at **1.0.1 (build 8)** while keeping V.0 as the product milestone.

## Included
- Home dashboard, local profile, light/dark/system themes and Summit launcher icon.
- Editable workout programmes, custom exercise library, set/repetition tracking, persistent rest timer, history and best sets.
- Nutrition diary, energy/macros, reusable meals, custom foods and hydration.
- Manual sleep and recovery logs, optional scheduled phone inactivity estimates.
- Manual steps, optional read-only Health Connect step sync, activity logs and estimated distance with a user-entered step length.
- 7/30/90-day progress trends and dated weight records.
- Password-protected local backup and restore.

## Build verification
The app at commit `a0d03dc8830f554608575790194a5a3599558f2d` passed Flutter analysis, 35 Flutter tests and the native JVM cipher check. [View successful Android CI build](https://github.com/Akshay-devv/Apex/actions/runs/51961477001).

## Preview and installation
The available Android APK is debug-signed and intended for early testing, not a permanently signed production release. Export a password-protected backup before switching builds or uninstalling; Android signing differences can prevent an in-place update.

The core app works offline without an account or required server. Phone inactivity is an estimate, not measured sleep; imported steps require a compatible device and permission. APEX is a personal journal, not a medical device.

## What's next
Real-device testing and usability fixes; permanent signing; future exploration of optional cloud sync, larger food catalogues and intelligent analytics. See the [project README](https://github.com/Akshay-devv/Apex#readme) and [technical guide](https://github.com/Akshay-devv/Apex/blob/main/mobile/README.md).
