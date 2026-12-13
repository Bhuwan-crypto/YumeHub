# YumeHub

**Watch. Read. Track.**

## Download for Android

[**Download YumeHub APK**](https://github.com/Bhuwan-crypto/YumeHub/raw/refs/heads/main/downloads/YumeHub.apk)

Android preview · v1.0.0 · 56.5 MB · Debug-signed for testing

Open the APK on Android and choose **Continue as guest** to try YumeHub without an account. Guests share one local library on the device. Supabase users can review changes under **Profile → Cloud sync** before syncing.

<details>
<summary>Verify the download with SHA-256</summary>

`A4C247A980F13C78BDC9916D885381ED496BE037169BF5D34583ED8047D1DD1C`

</details>

Flutter Android tracker by Bhuwan Bhatt. Start with AGENTS.md, YUMEHUB_ROADMAP.md and docs/MASTER_SPEC.md. The existing app supports seven formats and offline library edits. Manual library sync is in testing. The separate website follows Android stabilization.

## Windows development

Use Flutter on PATH, the Android SDK, Java 17-compatible tooling and an emulator or USB debugging device. Run these commands from C:\CODE\YumeHub. Do not regenerate the Android project using the old Setup.cmd.

```powershell
flutter doctor -v
flutter pub get
flutter analyze
flutter test
flutter run
```

The default build uses local practice accounts. Use disposable credentials. Local preferences contain unencrypted libraries. Never uninstall, clear app data or change application ID to switch accounts. A source backup does not contain phone data.

## Cloud builds

Use one backend per build. For Supabase, provide SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in an ignored yumehub.local.json file. Only public client values belong in builds. For the existing Firebase option see FIREBASE.md. Optional Android Google sign-in requires GOOGLE_WEB_CLIENT_ID and matching provider and Android registration. See .env.example for About overrides. Omit unused fields.

```powershell
flutter run --dart-define-from-file=yumehub.local.json
flutter build apk --debug --dart-define-from-file=yumehub.local.json
```

Use the default Supabase confirmation and reset emails. Open the latest email link on the same Android phone that requested it. After confirmation, sign in. For recovery, choose a new password in the app and sign in again. The PKCE proof is stored securely on that device. A recovery session stays in memory and cannot open the library. Enable SUPABASE_EMAIL_CODES=true only with custom templates and a configured sender. Tokens use flutter_secure_storage. Supabase libraries use project host and user UUID. Firebase and demo data stay in their original namespaces. Do not import by email.

## Database and email deployment

Use Node and Supabase CLI 3.6.0. Authenticate interactively. Keep access tokens, database passwords and admin keys outside source and Dart defines.

```powershell
npx.cmd --yes supabase@3.6.0 login
npx.cmd --yes supabase@3.6.0 link --project-ref dvokasvpjihptiwgkrvu
npx.cmd --yes supabase@3.6.0 config validate
npx.cmd --yes supabase@3.6.0 db push --remote --dry-run --skip-vault
```

Check the project and pending migrations first. Apply only reviewed files with db push --remote --skip-vault. The migration creates private profiles, provisions existing and future accounts, and limits client changes to username and biography. Run supabase/tests/profile_isolation.sql only against a disposable test database with Supabase auth roles. It rolls back all fixtures.

The hosted profile migration succeeded. Use tools\Configure-Email.cmd from the authenticated Command Prompt to verify policies and preview the Android callback only. Check that the existing redirect list is empty or already matches yumehub://auth/callback before applying. Preserve any other redirects. Remote-only settings are expected. The final diff should show no updates. Never push the full development config to production. The default sender restricts recipients to project team members. See [Supabase SMTP](https://supabase.com/docs/guides/auth/auth-smtp). Test links on a fresh Android build, including expired links, restart, logout, password change, old-password denial and account isolation.

## Release and operating limits

No public deployment authorized. Review signing, permanent package ID, export, privacy drafts and content rights first. Current release Gradle configuration uses debug signing. Never distribute that build publicly.

[Supabase Free](https://supabase.com/pricing) includes 500 MB of database storage, 1 GB file storage, 5 GB egress and 50,000 monthly active users. Inactive projects can pause. The [built-in email quota](https://supabase.com/docs/guides/auth/rate-limits) is two emails per hour per project. Plan an SMTP provider before broader testing. [TVmaze](https://www.tvmaze.com/api) allows at least 20 requests per 10 seconds per IP. Review Kitsu, Cinemeta and Steam permissions and limits before release. Larger hosting plans, mail delivery, AI and licensed media may incur costs. Obtain approval first.

## Scoped deployment helper

Run .\tools\Deploy-Phase1.ps1 -PreviewOnly in an authenticated PowerShell session to validate the migration checksum, review the remote dry run and compare only the email settings in tools/email-only.jsonc. Run without -PreviewOnly to apply the reviewed diff and check the database policies and trigger. Stop if the diff would remove a working hosted flow or alter unrelated settings. This helper targets dvokasvpjihptiwgkrvu directly and does not require global CLI installation.

From Windows Command Prompt in C:\CODE\YumeHub, use tools\Deploy-Phase1.cmd preview or tools\Deploy-Phase1.cmd to apply after review. Use the same Windows account that completed CLI login. This option stages only the checksum-verified migration and email settings, skips vault updates and checks for remaining email differences. The final query reads only policy metadata and checks profile coverage without returning any personal data. Expect two named policies and all boolean values true. No script policy changes or credentials in chat are needed.

## Android development in VS Code

Use Run and Debug → YumeHub Android (Supabase) with an Android device selected. The configuration reads yumehub.local.json from the project directory. The existing local practice and Edge launch entries remain available. Personal libraries are separate by backend and user. The signed-in profile editor updates username and biography only. An offline profile request cannot prevent local tracking.

## Library and export

Open a title and expand Tracking details to add collections separated by commas, private notes, a review, dates and format-specific information. Use the repeat status for a new run. Progress history starts with the first recorded change. Existing titles without history keep their progress and ratings. My List supports collection filters and sorting by most recent edit, title or score.

On Android use Profile → Export library and select a secure location. The resulting plain JSON file includes only the current library, including private text, progress history and collections. It omits passwords, session tokens and profile data. Each entry retains its existing library.v1 key namespace and adds optional details. Removing a title removes its associated notes and history. Sync and import are pending. Export before switching identities or clearing data.

## Guest access and manual cloud sync
Use **Continue as guest** without an account. Guests on the device share one local list. Sign out to return to login. The list remains available when guest mode is opened again. Guest data is never imported automatically.

Supabase accounts can use **Profile → Cloud sync** after deploying the private library migration. Each preview compares device and cloud entries with the last successful sync. Review any removals and pick one complete version for conflicting titles. Applying changes sends the full list including notes and history. Export a backup before resolving conflicts. Repeat sync after offline edits or edits on another device. Guest, demo and Firebase libraries remain local.

For the linked production project, tools\Deploy-Sync.cmd preview checks pending migrations with Supabase CLI 3.6.0. Run tools\Deploy-Sync.cmd from the signed-in YumeHub command prompt to apply after verifying that only 202612130002_private_libraries.sql is pending. It does not modify email settings. Run supabase/tests/library_isolation.sql only in a disposable fixture database.
