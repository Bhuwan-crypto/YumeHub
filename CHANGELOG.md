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

## Phase 2 • Personalization and progress
- Discover now opens Profile from the left avatar, display name and handle. The right side keeps the manual add button without a logo. Guests use a generic avatar.
- Added a progress bar for known totals and a quick increment on the active title.
- Supabase signup can prepare a private profile draft with a display name, username, photo, gender and birthday. Review it on the same device after verification from Profile → Edit private profile. The Android picker creates a cropped JPEG thumbnail. No full-resolution photo is uploaded.

## Midnight Express • Android interface
- Home focuses on the active library, weekly tracking history and suggestions by preferred format. Explore provides combined search, individual formats and anime genre shortcuts. My List includes progress sorting and filters. The profile uses the night station illustration, statistics ticket and favorites.
- Library data stays in library.v1. Pin selection is stored separately per account on this device. Manual sync still requires review. The activity summary covers history for saved entries.
- Owner requested manual testing. No automated suite run for this interface. Check compact screens, library progress and sync on the emulator. Navigation labels and layout expectations in existing tests need review before release.

## Home • Watching List
- Home now presents Watching and Rewatching entries in a horizontal poster shelf. Tap a poster to edit, use + to advance progress, or open See all for the filtered library. Shortened the Home banner and recommendation art.
- Owner will test the screen manually. Check an empty list, four or more shows, final episode completion and titles with unknown totals. No automated tests run for this change.

## Yume Station • Initial navigation
- Home has Watch, Read, Music and AI shortcuts. Watch and Read browse official links in browser tabs with an external app fallback. Content, pricing and availability depend on provider and region. Opening a link never marks an episode or chapter complete.
- Music, AI and the Everest Journey card on Profile are preview routes. No audio playback, AI calls or XP changes yet.
- Owner will test manually. Review regional availability, return navigation and provider error handling before release. Native playback and reading remain future work.

## Episode alerts
- Home bell and per-account device inbox. History remains under My List and Profile. The bell offers a manual refresh and an opt-in Android background job with a three-hour interval. Android can defer checks. Allow notifications for system alerts.
- Catalog anime use AniList airing schedules matched by normalized name and available start year. TV and K-drama use TVmaze IDs. Missing schedules or title variations may cause missed matches. Manually entered titles have no verified provider ID. No server push.
- Track new airings only after following, with seven days of catch-up. Owner requested manual QA. Real episode delivery, offline recovery, account switching and permission settings still need device testing.

## Profile customization and XML import
- Android Profile offers gallery selection with a preview, local per-owner banner storage and reset. The Settings row remains below the profile actions. Themes are device-wide and persist across restarts. Yume Station uses a custom fox mark for YumeAI.
- Import XML list accepts uncompressed UTF-8 MyAnimeList anime and manga exports up to 8 MB and 10,000 entries. Review counts and titles before adding. Duplicate IDs or matching names in the same format are skipped. Only the current device library is updated unless the user separately chooses Cloud sync. Imported entries do not have catalog artwork or release alert mappings.
- Owner will test gallery cancellation, theme changes and XML merge on Android. No automated tests run for this update.

## Profile • XML and JSON library transfer
- Import library opens Android's file picker for YumeHub XML or JSON v2 and earlier supported MyAnimeList XML. Review new titles, unsupported rows and duplicates before confirming. Existing progress stays intact. Cloud upload is separate.
- Export library offers XML and JSON backups with title metadata, collections, favorites, private notes and history. YumeHub XML uses its own nested schema and is not a MyAnimeList upload file. UTF-8 file limit 8 MiB and 10,000 entries.
- Manual verification left to the owner. Try both formats on the emulator, including cancellation and duplicate detection.

## Scenery · 14 December 2026
Six railway themes, transparent fox artwork, airing titles and detail pages, five profile favourites, character search, banner editing and revised Settings and About. Character selections and pins are device-local per account. Home uses current Kitsu titles and US TVmaze listings. Character search uses Jikan.
Flutter analysis of lib and test passed. Android release Flutter assets and all three ABIs were packaged with the previous unchanged Android host. Installed and launched on Pixel 7. Owner to check layouts, theme switching, live catalogs and profile interactions.

## Classic · 14 December 2026
Restored the original Home, Explore, Watching List and railway Profile. Home retains Airing & ongoing and its detail pages. Settings keeps the theme previews, library tools, sync and About Developer. Tap the account row to edit a private profile. The banner control is back on Profile.
Flutter analysis passed. Owner to review the updated navigation on Pixel 7.
