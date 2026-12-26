# APEX · 0.2 training development preview

Android Flutter project. APEX is an offline personal fitness log; no workout records are sent to a server.

## Current training features

- Editable seven-day programme, including rest days; default is the six-day PPL split. Edit each day via its pencil button.
- Searchable offline exercise library plus custom exercise names and units (kg, kg per hand, bodyweight reps, assistance kg, seconds). Reorder and remove exercises before saving.
- One active workout at a time, with session snapshots, quick repeat-set entry using last-session values, edit/remove set, and exercise switching.
- Automatic rest countdown after each logged set; choose 60/90/120/180 seconds, add 30 seconds, or skip. The countdown uses a persisted wall-clock deadline, not background alarms or notifications. Session duration is elapsed wall-clock time.
- History, deletion with confirmation, recent exercise performance, and best logged set. Assistance is ranked by lowest logged assistance, then reps. Logged volume is kg × reps as entered (per-hand loads are not doubled); bodyweight, assisted and timed sets are excluded.
- Existing preview profiles, workout history and active default-programme sessions remain readable.

The Home, Train, History and Profile tabs are development navigation. Nutrition, sleep, recovery, step tracking, a full progress dashboard and user backup/restore are later milestones.

## Build and test

The GitHub Actions APEX Android Build workflow runs analysis and tests, then uploads a debug APK. Download the artifact from a successful run. Use test data until a permanent private signing key and backup/restore are in place. A different debug signing key may prevent in-place upgrades; uninstalling or clearing app data can delete local records.

Local Windows setup: install Git, Android Studio with the Android SDK and Flutter 3.50.4 stable, connect your phone if required, and run from mobile:

~~~powershell
flutter doctor -v
flutter pub get
dart tool/check.dart
flutter analyze
flutter test
flutter devices
flutter run
~~~

Use the Linux CI runner if local Windows application control blocks the compiler. The initial build requires internet to fetch dependencies; the running application does not.

## Device check

Create a dummy profile and try the themes. Open Train and edit Monday; rename the workout, add a custom exercise, reorder and save. Start the workout, log and edit a set, check the rest timer, switch exercise, go Home and resume. Close and reopen to verify session and timer recovery. Finish and check History and exercise progress. Verify that incorrect history can be deleted only after confirmation.

Android stores a JSON snapshot in one SQLite row via a serial Kotlin channel. Data remains local without additional database encryption. Saving errors are shown with a retry control. Unfinished numeric input is not persisted. Release signing is not configured.

Anton is distributed under the SIL Open Font License in assets/OFL.txt. The grip photo is an original generated asset. Android scaffolding comes from Flutter SDK templates. See FLUTTER-LICENSE.
