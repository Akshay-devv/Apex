# APEX · 0.5 Activity development preview

Android Flutter project. APEX is an offline personal fitness log; no workout, nutrition, recovery or activity records are sent to a server.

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

## Health features

- Local sleep schedule (default example 23:00–08:00), editable bedtime and wake time. Overnight entries belong to the wake date. A manual sleep duration can be logged, edited or removed independently of any permission.
- Optional phone-based estimate on Android 9+: APEX requests Android Usage access only after user enables the feature and opens Settings. Android retains usage events for a few days; the app imports up to the most recent three completed windows after opt-in/current schedule change, on launch, resume or refresh. No always-running service. Uses [UsageStatsManager](https://developer.android.com/reference/android/app/usage/UsageStatsManager) and [screen state events](https://developer.android.com/reference/android/app/usage/UsageEvents.Event) (on or off/ambient). No app names, messages, location, screenshots or raw events are stored or transferred. Only nightly aggregate minutes and the window timestamps are persisted.
- Estimate equals the summed non-interactive time within the scheduled window. Missing initial state and recorded shutdown/startup gaps prevent an estimate. Unobserved OEM event loss, abrupt shutdown, other devices, or inaccurate clock/time-zone changes may still affect estimates. Phone inactivity does not measure actual sleep, stages or wakefulness. Manual duration takes priority, and deleted estimates are not re-imported. The current device time zone is used to calculate recent scheduled windows.
- Optional daily self-ratings for energy, muscle soreness and feeling rested. No medical/recovery readiness score. Date navigation and a seven-day sleep history. Home shows actual logged sleep or labeled estimate and check-in energy.
- Profile remains accessible from the top-right icon. The Home, Train, Fuel, Health and History tabs are development navigation. A full progress dashboard and user backup/restore are later milestones.

## Activity features

- In Health, tap Activity to jump to daily steps, preferences, and activity history. Home shows the selected day's current step total for today. Optional step target and measured step length; distance estimate is steps × step length and is blank until both are provided.
- Optional read-only Android Health Connect step sync on Android 14+ through the platform manager. Per [Android documentation](https://developer.android.com/health-and-fitness/health-connect/features/steps), on-device collection requires Android 14 and U SDK Extension 20 or newer plus Steps permission. On devices without native collection, Health Connect can supply steps if another connected source has recorded them. APEX requests only READ_STEPS, not GPS, medical data, or background read permission.
- Import seven local calendar days (including today) on launch/resume or refresh. Each day's Health Connect aggregate replaces the previous cached total, never adds to it; Android aggregates across sources. No raw step records are read. Null counts are shown as missing, not zero. A manual daily total overrides but does not add to imported steps. If sync fails, cached totals remain with their last sync timestamp. Android counting may omit steps without the phone and update with a delay.
- Walk, run, cycle, sport, swim, yoga and other manually logged sessions, with duration and optional distance; separate from steps to avoid double counting. Edit/delete entries and review steps by date. No automatic calorie-burn or GPS estimates.
- Turn off sync or disconnect and clear imported totals, preserving manual records. To prevent Android access outside APEX, separately revoke Steps permission in Health Connect. Local permission rationale provided from the OS permission screen.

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

Create a dummy profile and try the themes. Open Train and edit Monday; rename the workout, add a custom exercise, reorder and save. Start the workout, log and edit a set, check the rest timer, switch exercise, go Home and resume. Close and reopen to verify session and timer recovery. Finish and check History and exercise progress. Verify that incorrect history can be deleted only after confirmation. In Fuel, search for an egg, log a portion, edit it, add water, create a custom food and save/reuse a meal. Change the date and check that totals are separate, then return to today and check Home. Restart the app to verify persistence. In Health, manually log sleep and recovery; check dates and Home. Enable automatic estimates, grant APEX Usage access in Android Settings, and return. After the next completed scheduled window, reopen APEX and compare the estimate with actual sleep. Revoke access and verify manual logging still works. Open Health → Activity. Log a manual total, set optional step length and target, add/edit/delete a session, and verify the date and Home total. Enable sync and grant Steps access on a compatible physical device. Walk with the phone, refresh after Health Connect has recorded steps, and compare the imported total in Health Connect. Refresh again; the count should replace, not accumulate. Revoke permission and confirm manual logging works.

Android stores a JSON snapshot in one SQLite row via a serial Kotlin channel. Data remains local without additional database encryption. Saving errors are shown with a retry control. Unfinished numeric input is not persisted. Release signing is not configured.

Anton is distributed under the SIL Open Font License in assets/OFL.txt. The grip photo is an original generated asset. Android scaffolding comes from Flutter SDK templates. See FLUTTER-LICENSE.
