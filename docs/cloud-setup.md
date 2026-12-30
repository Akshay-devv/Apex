# APEX cloud beta setup

This branch needs a dedicated Supabase project with Google enabled. Use test accounts and dummy fitness records until real-device checks pass. The public V.0 release remains a local-only app.

## 1. Database

The APEX beta database already has this migration. Only for a separate, empty Supabase project, run [the migration](../supabase/migrations/20261227134121_apex.sql) once in the SQL editor. The schema links each journal to an Auth user. Row-level security restricts reads to its owner. The only client write endpoint checks the authenticated user and expected revision. No client gets an admin key.

The SQL in `supabase/tests/check.sql` is for a disposable CI database only. It creates mock Auth roles and must never be run on the hosted project.

## 2. Google sign-in

1. In Supabase **Authentication > Providers > Google**, copy the project's OAuth callback URL. It normally ends in `/auth/v1/callback`.
2. In [Google Auth Platform](https://console.cloud.google.com/auth/clients), configure branding, audience and test users. Create a **Web application** client for the browser-based OAuth flow. Set the authorized redirect URI to the exact HTTPS callback from step 1. Use basic identity scopes only.
3. Enable Google in Supabase and save the web client ID and secret **there only**. Disable unused auth providers on the dedicated project. Do not paste the secret into ChatGPT, GitHub, an APK or a configuration file.
4. In Supabase **Authentication > URL Configuration**, add this exact redirect, including the final slash, to the allowlist.

   `dev.akshay.apex://login-callback/`

5. Copy the project URL and its **publishable** key. The mobile client uses browser OAuth with PKCE. It does not need a Google client secret or Gmail access.

Official references: [Google provider](https://supabase.com/docs/guides/auth/social-sign-in/auth-google), [mobile redirects](https://supabase.com/docs/guides/auth/native-mobile-deep-linking), [publishable keys](https://supabase.com/docs/guides/api/api-keys), [row-level security](https://supabase.com/docs/guides/database/postgres/row-level-security).

## 3. Configure an APK

The original APEX repository uses the hosted beta project’s public client configuration in `mobile/config/apex-beta.json` for debug builds. This contains only the project URL and a publishable key. Google must still be configured in the dashboard. For a fork, a signed release or to override the beta project, add these two **repository variables** under [Settings > Secrets and variables > Actions > Variables](https://github.com/Akshay-devv/Apex/settings/variables/actions). These are intentionally public client settings.

| Variable | Value |
| --- | --- |
| SUPABASE_URL | Project URL, e.g. https://PROJECT_REF.supabase.co |
| SUPABASE_PUBLISHABLE_KEY | Public key starting with sb_publishable_ |

Run **APEX Android Build** manually on `feature/cloud-onboarding`. Use the newly generated APK artifact. The signed release workflow requires configuration.

For local beta testing in the mobile directory use `flutter run --dart-define-from-file=config/apex-beta.json`. For a separate backend in PowerShell, set those two environment variables to the same public values, then run from the repository root:

```powershell
Set-Location mobile
flutter pub get
flutter analyze
flutter test
flutter run --dart-define="SUPABASE_URL=$env:SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$env:SUPABASE_PUBLISHABLE_KEY"
```

## 4. Protect the V.0 journal

Before changing installations, create an encrypted .apex export from Profile > Backup & restore and retain the password separately. Different debug signing keys can make in-place updates impossible. Do not remove a working preview with unsaved data.

- An in-place upgrade offers a one-time import on an empty Google-linked account. Confirm the displayed account. The original row is removed only inside the transaction that stores the pending copy.
- On a fresh install sign in first, then use **Restore existing backup** on the profile form. Confirm the replacement. A previously synced account opens its existing journal. Restore from Profile only if you intend to replace it.
- Automatic sleep and step imports must be enabled again on a new device. Permissions remain device-specific.

## 5. Device acceptance checks

Beta 2: Verify the Settings page, edit personal details, switch theme, expand each permission section, and open backup without re-entering onboarding. In Fuel, expand each meal for individual records; test food edit, delete, saved meals, optional targets and quick water. In Health, switch between Sleep, Recovery and Activity and expand histories and automatic tracking settings. Verify both themes on a narrow phone.

1. Use test account A to cancel sign-in, retry, complete the required profile and save. Check Profile for sync status. Sign in on a second device and verify that setup is skipped.
2. On the first device enable airplane mode, log and edit sets, close and reopen APEX, and check the active session. Reconnect, keep APEX open for at least 30 seconds, and verify the set count and history on both phones. Check **Sync now** if needed.
3. Edit the same journal independently on two phones. Verify that a conflict is surfaced and neither copy is silently replaced. Export each copy before choosing a winner. The beta resolves the entire journal, not individual fields.
4. Try signing out while offline with pending writes. Confirm that sign-out stays disabled. After synchronisation sign out, then use account B and verify it cannot see A's history. Check revocation, expired sessions and a cancelled Google callback.
5. Test both V.0 migration paths with dummy logs, and check recovery after an interrupted network response. Confirm signing continuity before public distribution.

## Data boundaries and limitations

The app stores one working journal snapshot for the signed-in account inside Android's private SQLite storage, plus an in-flight snapshot while needed. Cached records are cleared on explicit sign-out. The database has no independent encryption layer. Session credentials use secure storage. Exports use the existing password-protected backup format. Uninstalling can lose pending changes and does not delete cloud data.

Sync runs on saves, opening/resuming the app, manual refresh and periodic retries in the foreground. APEX sends a versioned JSON document, including fitness logs and daily imported totals, to Supabase. It excludes local sensor permission flags. No raw usage events or Google mailbox data are requested. A server administrator can access the stored journal. The app does not provide end-to-end encryption for cloud records.

The server rejects JSON documents above 16 MiB. Long histories should be tested against API and device limits before wider use. The current snapshot model trades network volume for a simpler beta migration. Future deployment should review per-record sync, authenticated app links, privacy disclosures, retention, account deletion, and Health Connect policy. Do not use this beta for public distribution yet.

For beta 5 also apply [feedback and self-deletion](../supabase/migrations/20261230103619_apex_feedback_and_self_deletion.sql) after the journal migration on new projects only. Both are already applied to the hosted beta. See [access review and device checklist](beta5-checks.md).
