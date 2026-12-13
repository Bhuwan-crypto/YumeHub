# YumeHub changelog

## Unreleased · Phase 1
- Verified production profile policies, signup trigger and backfill. Applied the Android callback with no outstanding configuration updates.
- Applied the private profile migration on Supabase. The built-in sender rejected custom email templates. Android now handles standard confirmation and recovery links with device-bound PKCE. Numeric codes remain optional for custom email providers.
- Added project documentation and recorded recovery and test requirements.
- Updated Watch Read Track branding and added Settings and About with installed version, email, GitHub, draft policies and licenses.
- Added opt-in Supabase sign-in, secure session persistence, email confirmation and password recovery codes, an owner-only profile migration and email templates.
- Preserved local demo and Firebase library keys. No automatic data migration or breaking storage changes.

## 1.0.0+1 · inspected baseline
- Seven entertainment formats, discovery, local tracking, ratings, favorites, profile totals, practice and optional Firebase authentication. Earlier release history unavailable.

## Unreleased · Private profiles and offline tracking
- Added a Supabase launch option in VS Code. Added private username and biography editing with duplicate name handling and retry.
- Added repeat states, season and volume fields, game platform and completion, start and finish dates, reviews, private notes, per-title progress history and collections.
- Added collection filtering, library sorting and Android JSON export with a system document picker.
- Old entries remain readable. Editing and quick increments preserve tracking metadata. No library upload, account merge or automatic import.

## Guest mode and library sync
- Added Continue as guest with a separate local shelf and no cloud profile. Updated the tagline to “Watch. Read. Track.” and renamed About Developer in Profile and Settings.
- Added an explicit private Supabase library preview, title conflict resolution, revision checks and an account-scoped local checkpoint. Added SQL access tests and a separate migration launcher.
