# APEX beta 5 · build 14

## Security review

The hosted project uses owner-scoped reads with row security on journals and feedback. Journal saves require an authenticated owner and a matching revision. Authenticated feedback inserts can set only category, area, message and optional app build. Account ID comes from the session. Reporters can review their own status but cannot change it. The exposed functions run with caller rights and the privileged implementations have fixed empty search paths in a private schema.

Deletion requires a current session created within five minutes, the matching user, typed confirmation and the current journal revision. It removes auth sessions and the user in a single transaction. Foreign keys remove the journal and feedback. It does not erase independently exported files, provider backups or remote devices' offline caches. An owner can sign out on a synced device to clear that copy.

Supabase security advisor flagged leaked password protection disabled. Google sign-in is the app's only login UI. Review before supporting password login. Local SQLite is app-private and has no separate encryption layer. Review abuse limits for feedback and publish an external deletion request channel before store distribution. The scope was access control. It excluded penetration testing.

## Reproducing checks

For a fresh Supabase project apply both migrations in version order. Run supabase/tests/check.sql only in an empty disposable PostgreSQL instance. CI mocks Auth there and checks tenant isolation, replay, stale writes, direct grants, session presence, targeted deletion and cascades. No user data is needed.

## Device acceptance

1. Use the existing owner key with sign-update.ps1 and compare the certificate with APEX-13.apk. Install APEX-14.apk over it without uninstalling. Confirm the programme, history, account and notification preferences are preserved.
2. On a separate clean installation use a disposable Google test account. Save a profile, preview a programme and accept or skip. Allow notifications once. Check a live workout and rest completion with the screen locked. Repeat on a fresh install declining permission. Check that the prompt stays dismissed.
3. Try home quick logs and Undo, copy a meal from a prior day, repeat a set and compare the next session. Turn off coaching, haptics and motion in Settings. Check a pull-up goal with reps and an assisted pull-up logged separately.
4. Resize APEX Today, test all shortcuts, enable widget numbers on just one device and sign out. Confirm the numbers disappear. Test offline and on reconnect.
5. Send a non-sensitive sample report and confirm another account cannot see it. With a disposable account only, export an encrypted backup. Check that stale sessions cannot delete. Sign in again, type DELETE and confirm. Verify removal of only the test account and dependent rows, then check that the app returns to login.
