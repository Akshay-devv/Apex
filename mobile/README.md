# APEX · 0.1 development preview

Android Flutter project. Use a new mobile folder in your Apex clone. Keep any existing mobile folder separate. This preview does not push commits or send workout records anywhere.

## Windows setup

1. Install Git, Android Studio with Android SDK, command-line tools and platform tools, and Flutter 3.50.4 stable with its bundled Dart. Add Flutter's bin folder to PATH. Open a fresh PowerShell window. Install guidance is at https://docs.flutter.dev/platform-integration/android/setup.
2. Connect your Android phone over USB, enable USB debugging in Developer options and accept the computer prompt. Use flutter doctor -v to identify missing components. If prompted for SDK licences, review them via flutter doctor --android-licenses.
3. From mobile run .\\setup.ps1 or run these commands manually if local policy restricts scripts.

~~~powershell
flutter doctor -v
flutter pub get
dart tool/check.dart
flutter analyze
flutter test
flutter devices
flutter run
~~~

The first build needs internet to download dependencies. If several devices appear, use flutter run -d DEVICE_ID with your phone's ID. For a test APK run flutter build apk --debug. The expected path is build/app/outputs/flutter-apk/app-debug.apk. Use debug builds only for development. Release signing is not configured.

## Device check

Use dummy profile details first. Switch through System, Light and Dark. Open Train, pick Pull A and enter 30 kg of assistance for 6 reps. Log the set, close the app and reopen to verify recovery. Undo and re-enter the set, then finish, save and check History. Start Pull A again and verify the previous values appear. For Legs B check the timer unit on Plank by entering seconds manually.

## Scope and storage

Six preset routines start on Monday. Sunday is a rest day. The initial Home screen shows only available measurements and workout counts. History and Profile have their own temporary tabs. Fuel, sleep, sensors, timer, editable programmes and backup are future work. Android stores a JSON snapshot in one SQLite row via a serial Kotlin channel. Data is local without additional database encryption. Uninstalling or clearing app storage can delete it. A save failure displays a retry control. Only completed sets persist, not unfinished numeric edits.

Anton is distributed under the SIL Open Font License in assets/OFL.txt. The grip photo is an original generated asset. Android scaffolding comes from Flutter SDK templates. See FLUTTER-LICENSE.
