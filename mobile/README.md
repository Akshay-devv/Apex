# APEX · 0.3 Fuel development preview

Android Flutter project. APEX is an offline personal fitness log; no workout or nutrition records are sent to a server.

## Current training features

- Editable seven-day programme, including rest days; default is the six-day PPL split. Edit each day via its pencil button.
- Searchable offline exercise library plus custom exercise names and units (kg, kg per hand, bodyweight reps, assistance kg, seconds). Reorder and remove exercises before saving.
- One active workout at a time, with session snapshots, quick repeat-set entry using last-session values, edit/remove set, and exercise switching.
- Automatic rest countdown after each logged set; choose 60/90/120/180 seconds, add 30 seconds, or skip. The countdown uses a persisted wall-clock deadline, not background alarms or notifications. Session duration is elapsed wall-clock time.
- History, deletion with confirmation, recent exercise performance, and best logged set. Assistance is ranked by lowest logged assistance, then reps. Logged volume is kg × reps as entered (per-hand loads are not doubled); bodyweight, assisted and timed sets are excluded.
- Existing preview profiles, workout history and active default-programme sessions remain readable.

## Fuel features

- Offline date-based diary with breakfast, lunch, dinner and snack logs. Search reference foods or create custom foods from package/recipe values. Log amounts in g, mL or defined servings, edit and delete entries.
- Daily energy, protein, carbohydrates and fat totals. Optional manual targets for these values and water; no recommended targets or calorie-deficit calculations.
- Save a group of logged foods as a reusable meal and add it to any meal category. Saved meals and diary entries preserve nutrition snapshots.
- Water quick-add (250 or 500 mL), custom amounts and undo. Home shows today’s actual logged energy, protein and water. Previous dates accessible from Fuel.
- Eleven starter reference foods. USDA [Nutritive Value of Foods, Table 9](https://www.ars.usda.gov/is/np/NutritiveValueofFoods/NutritiveValueofFoods.pdf) uses rounded household portion values from Standard Reference Release 13, with trace fat represented as zero. The [Australian Food Composition Database](https://www.foodstandards.gov.au/science-data/food-nutrient-databases/afcd/search) provides dry soy granules (F009147) and egg white (F003705), with energy converted from kJ to kcal and available carbohydrate plus fibre used for soy. These are approximate reference values, not exact values for Indian recipes or products. Add custom foods for recipes, cooking oils and brands.

The Home, Train, Fuel, History and Profile tabs are development navigation. Sleep, recovery, step tracking, a full progress dashboard and user backup/restore are later milestones.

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

Create a dummy profile and try the themes. Open Train and edit Monday; rename the workout, add a custom exercise, reorder and save. Start the workout, log and edit a set, check the rest timer, switch exercise, go Home and resume. Close and reopen to verify session and timer recovery. Finish and check History and exercise progress. Verify that incorrect history can be deleted only after confirmation. In Fuel, search for an egg, log a portion, edit it, add water, create a custom food and save/reuse a meal. Change the date and check that totals are separate, then return to today and check Home. Restart the app to verify persistence.

Android stores a JSON snapshot in one SQLite row via a serial Kotlin channel. Data remains local without additional database encryption. Saving errors are shown with a retry control. Unfinished numeric input is not persisted. Release signing is not configured.

Anton is distributed under the SIL Open Font License in assets/OFL.txt. The grip photo is an original generated asset. Android scaffolding comes from Flutter SDK templates. See FLUTTER-LICENSE.
