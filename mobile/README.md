# APEX · Cloud beta

Set up the [cloud beta](../docs/cloud-setup.md) first. Google sign-in and a configured Supabase backend are required. Fitness records sync to the signed-in account. V.0 was offline-only.

## Beta 2 interface refresh

- Profile opens Settings after onboarding. Personal details use a separate editor; theme, account sync, sign-out, permission controls and backup are accessible from Settings.
- Fuel puts energy, macros and quick water logging first. Expand a meal to add, edit, delete, save or reuse its entries. Progress bars appear only for explicitly set targets.
- Health separates Sleep, Recovery and Activity. Optional phone estimates, Health Connect permissions and seven-day histories are expandable. Manual logging remains available without device permissions.
- No journal schema, database migration or new permissions are required for this update.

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
- Settings remains accessible from the top-right profile icon. The Home, Train, Fuel, Health and Progress tabs are the V1 navigation; workout history is within Progress.

## Activity features

- In Health, tap Activity to jump to daily steps, preferences, and activity history. Home shows the selected day's current step total for today. Optional step target and measured step length; distance estimate is steps × step length and is blank until both are provided.
- Optional read-only Android Health Connect step sync on Android 14+ through the platform manager. Per [Android documentation](https://developer.android.com/health-and-fitness/health-connect/features/steps), on-device collection requires Android 14 and U SDK Extension 20 or newer plus Steps permission. On devices without native collection, Health Connect can supply steps if another connected source has recorded them. APEX requests only READ_STEPS, not GPS, medical data, or background read permission.
- Import seven local calendar days (including today) on launch/resume or refresh. Each day's Health Connect aggregate replaces the previous cached total, never adds to it; Android aggregates across sources. No raw step records are read. Null counts are shown as missing, not zero. A manual daily total overrides but does not add to imported steps. If sync fails, cached totals remain with their last sync timestamp. Android counting may omit steps without the phone and update with a delay.
- Walk, run, cycle, sport, swim, yoga and other manually logged sessions, with duration and optional distance; separate from steps to avoid double counting. Edit/delete entries and review steps by date. No automatic calorie-burn or GPS estimates.
- Turn off sync or disconnect and clear imported totals, preserving manual records. To prevent Android access outside APEX, separately revoke Steps permission in Health Connect. Local permission rationale provided from the OS permission screen.

## Progress dashboard

- 7-, 30- and 90-day views, with a selectable trend chart and exact daily values. Workouts, sets, load volume, logged energy/macros/water, sleep (manual or estimated), recovery self-ratings, step totals and logged activity minutes.
- Dated body-weight readings, editable/deletable in Progress. The latest recorded weight appears on Home; the original profile value is the fallback, not a fabricated historical reading. Weight changes compare the first and last recorded readings in the selected range.
- Averages for nutrition, hydration, sleep, recovery and steps use only recorded days, including explicit zero values. Missing data stays blank; logged workout counts are zero when no workouts were saved. Nutrition logs may be partial days. The dashboard is descriptive, not a medical, diet or readiness recommendation.
- Workout history and exercise best sets remain available from the Progress tab. Saving a workout opens its history directly.

## Encrypted local backup

- Open Profile (top-right icon) → Backup & restore, or choose Restore existing backup on initial setup.
- Password-protected .apex file contains the whole profile, programmes, active workout, workout history, foods/meals, diaries, weights, and preferences. Android Storage Access Framework prompts for the destination or input file; the backup file is separate from cloud sync.
- Backup format 1: header ASCII APEXBK01, 16-byte random salt, 12-byte random nonce, AES-256-GCM ciphertext and authentication tag. PBKDF2-HMAC-SHA256 with 600,000 iterations derives the key from the user's password. Header authenticated as additional data. Limits 16 MiB plaintext; requires Android 8+ for the platform algorithms. Password is not persisted; keep it and your file safely. File provider may be local or user-selected cloud storage.
- Restore authenticates and validates the version and data before showing a replacement confirmation. The SQLite snapshot is saved before UI state is replaced; failed restores retain existing data. Re-enable optional sensor imports after restore. Existing logs are retained. JVM cipher test checks randomization, roundtrip, wrong password and tampering, while Flutter tests cover backup schema validation and restore flow.
- **Create backups regularly.** An old preview without the export feature may not update in place due to its temporary debug signing key. Do not uninstall a preview containing real data; migrate/export it first. V1 debug preview can export its records before transitioning to the permanently signed release.

## Build and test

The GitHub Actions APEX Android Build workflow runs analysis, Flutter tests and the JVM cipher test, then uploads a debug release-candidate APK. This is not the permanently signed production APK. Use test data until transition to the owner's signing key. A different debug signing key may prevent in-place upgrades; uninstalling or clearing app data can delete local records.

### Permanent V1 signing (one-time owner setup)

1. On your Windows PC, install GitHub CLI if necessary: `winget install --id GitHub.cli -e`. Open a new PowerShell and run `gh auth login` as the repository owner.
2. In your local clone: `git pull --ff-only` then `cd mobile` and run `.\setup-release.ps1` (from an approved PowerShell session). The script creates or reuses a private PKCS12 keystore under your user profile, verifies it, and uploads its base64 and password directly to GitHub Actions secrets APEX_KEYSTORE_B64 and APEX_SIGNING_PASSWORD. No key or password appears in the repo. Do not share them in chat. Back up the keystore and password separately; do not regenerate them.
3. In GitHub Actions, choose **APEX Signed Release → Run workflow** on main. It runs checks, builds the optimized release APK and verifies its signing certificate matches the owner's key before uploading an artifact. Download and retain your signed APK. The beta requires the cloud configuration linked above. GitHub-hosted Actions limits/quotas still apply.
4. Android updates require the same signing certificate and package ID, and nondecreasing version code. A debug preview can be incompatible. Export records before uninstalling any preview. Import the backup from first launch after installing the signed build. If an older preview has real records and cannot be updated, stop and recover its local data before uninstalling.

See [Android app signing](https://developer.android.com/studio/publish/app-signing) and [GitHub Actions secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets). The signed workflow is manual; no release signing secrets are exposed to pull request builds.

Local Windows setup: install Git, Android Studio with the Android SDK and Flutter 3.50.4 stable, connect your phone if required, and run from mobile:

~~~powershell
flutter doctor -v
flutter pub get
dart tool/check.dart
flutter analyze
flutter test
flutter devices
flutter run --dart-define="SUPABASE_URL=$env:SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$env:SUPABASE_PUBLISHABLE_KEY"
~~~

Use the Linux CI runner if local Windows application control blocks the compiler. The initial build requires internet to fetch dependencies; the first sign-in and cloud synchronisation require connectivity.

## Device check

Create a dummy profile and try the themes. Open Train and edit Monday; rename the workout, add a custom exercise, reorder and save. Start the workout, log and edit a set, check the rest timer, switch exercise, go Home and resume. Close and reopen to verify session and timer recovery. Finish and check History and exercise progress. Verify that incorrect history can be deleted only after confirmation. In Fuel, search for an egg, log a portion, edit it, add water, create a custom food and save/reuse a meal. Change the date and check that totals are separate, then return to today and check Home. Restart the app to verify persistence. In Health, manually log sleep and recovery; check dates and Home. Enable automatic estimates, grant APEX Usage access in Android Settings, and return. After the next completed scheduled window, reopen APEX and compare the estimate with actual sleep. Revoke access and verify manual logging still works. Open Health → Activity. Log a manual total, set optional step length and target, add/edit/delete a session, and verify the date and Home total. Enable sync and grant Steps access on a compatible physical device. Walk with the phone, refresh after Health Connect has recorded steps, and compare the imported total in Health Connect. Refresh again; the count should replace, not accumulate. Revoke permission and confirm manual logging works. In Progress, select 7/30/90 days, log two dated weights, change trend metrics, check missing-data labels, and open history. In Profile, create an encrypted backup with test data, attempt a wrong password, cancel a restore, then restore successfully and verify records after restart. First-launch restore should work without creating a new profile. Test the actual signed APK on a physical phone before calling the release stable.

Android caches the working copy and pending sync state in SQLite via a serial Kotlin channel. The local database has no additional encryption layer. Saving errors are shown with a retry control. Unfinished numeric input is not persisted. An owner-signed release is available after one-time key setup; no private keys are checked in.

Anton is distributed under the SIL Open Font License in assets/OFL.txt. The grip photo is an original generated asset. Android scaffolding comes from Flutter SDK templates. See FLUTTER-LICENSE.
