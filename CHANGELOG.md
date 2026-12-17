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

## YumeMusic tab playback - 15 December 2026

The Tabs button returns to navigation and keeps one visible YouTube player mounted. A movable video sits above a slim control bar. Explicit hide pauses playback. Flutter analysis passed. Nine focused checks passed including the dock at widths 360 and 800. The combined run had 39 passes and four existing login and offline library failures. Installed the signed build on Pixel 7. Next check live continuity and regional video availability.

## Everest Journey - 15 December 2026
Home and Profile now open a six-stop map. The first milestone includes offline practice and a Supabase daily quiz with a three-win weekly challenge. Defaults are 100 XP per level, 25 per correct answer and 150 for the weekly bonus. Only server results count.
Flutter analysis passed. Three route and level tests passed at 320 and 800 logical pixels. Local PostgreSQL tests covered permissions, answer validation, one attempt per day, account isolation and weekly idempotence. Verified the practice view on Pixel 7.
Pending production migration 202612150001_everest.sql and authenticated verification. Next add trusted library activity events and equipable cosmetics. Never award XP from client edits alone.

## Reader and discovery update - 15 December 2026
Everest Journey now lives only in Profile. Login has a smaller banner and grouped actions. Explore combines search with the theme banner. My List has count shortcuts, visible filters and higher contrast increments.
YumeRead adds MangaDex and MangaKatana, chapter selection, account-scoped local bookmarks, page resume, vertical and bidirectional reading, and manual tracking. External catalog availability varies. Only use content you have rights to access.
YumeAI ranks catalog titles on the device with TF-IDF, mood suggestions, local chat history and opt-in library context. It uses structured recommendations. General-purpose generative chat remains pending.
Analysis passed. Forty tests passed including all seven new tests. Four earlier login and library flow failures remain. Live provider samples passed parser checks and first-page image probes. Next verify chapter continuity across source changes and revisit existing end-to-end fixture assumptions.

## Everest tracking and YumeAI knowledge
Replaced quizzes with library progress. Saved device progress projects XP immediately. Only the private everest_tracking RPC can confirm awards from the authenticated user's synced library. Each title ID has separate high-water marks for units and completion. Episodes count up to 1,000 and chapters up to 2,000 per title. Server credit is limited to 3,000 XP per UTC day. Refresh on later days for remaining eligible XP. The library is self-reported, so these checks cannot prove playback.
YumeAI now supports title and character searches, contextual questions, local release-year ordering and opt-in list statistics. It does not send library records to a language model.
Analysis passed. 42 tests passed. Four older library and login flows still fail. Local PostgreSQL tests passed for owner isolation, grants, quiz retirement and repeat submissions. Production deployment still needs authenticated CLI access and live verification.

## Watch browsing, Home, reading shortcuts and Everest achievements
Home uses a themed poster banner with a separate edit action. Watch opens to search and the catalog with runtime filters by episode count, sorting, list/grid layouts, resume cards and bookmarks. YumeRead retains its layout. Long press a series for tracking and server lookup, tap Resume to reopen a page, tap chapter count to search, and filter the Library from its search field.
Everest levels cost 150 XP initially and 5 more per level, reaching the Summit at 39,105 XP. Six shields show local milestones and permanent server awards. The badge migration preserves prior confirmed checkpoints. Live deployment still requires authenticated access. No production migration was applied.
Verified 19 focused tests, Flutter analysis, local database migration checks and Android emulator installation. Next verify badge sync against a signed-in Supabase deployment.

## Everest Journey visual refresh
The map and lower Achievements section share a single badge detail view. Removed the duplicate trophy shortcut, combined level and XP progress, and made rules and history expandable. Reached checkpoints use gold medals with a short, reduced-motion-aware shine. Other camps use muted metal previews. Progression and sync logic are unchanged.
Flutter analysis and five focused tests passed, including the 320 and 800 pixel layouts, camp details and expanded guidance. Cloud verification still depends on the existing badge migration.

## Home scenery
Home now uses uninterrupted theme scenery without a separate poster or floating edit button. Tap the progress row or long press the banner to edit. Title and empty-state actions remain available. All six focused widget tests passed and Flutter analysis found no issues.

## YumeAI station guide
Added themed chat prompts, local recommendations with reasons and episode limits, multi-turn title selection and an opt-in finishing suggestion. Only catalog lookups need the network. Analysis clean, 16 focused tests passed. Full suite 52 passed with four existing failures in login and library flow to investigate separately.

## YumeAI and YumeMusic · 2026-12-16
Optional Gemini 3.1 Flash-Lite streaming uses a user-owned key in secure device storage. Local mode remains available. Sharing up to 40 entries requires consent. Spotify search links open externally, with YouTube and phone playback still available separately.
Analysis clean. 27 focused tests passed. Full run had 57 passes and the four previous login and library flow failures. Gradle setup failed so the signed test APK uses fresh Flutter AOT output and assets with the earlier native release. Verified signed-in Home, Music and AI settings on emulator. Live Gemini needs a personal key and native Spotify playback needs Spotify installed. Verify both on a configured device before release.

## Fox launch and YumeAI
Animated the Android launcher fox, changed tab motion to fade and lift, and moved personal API controls into Settings under YumeAI. Kept the account-scoped key and provider disclosure in setup. Analysis clean, 27 focused tests passed. Verified launch, tab navigation and online mode on emulator using rebuilt Flutter assets with the existing native Android release. Live replies were not retested.

## YumeAI interface
Removed the API configuration dialog and Settings entry. Kept existing per-account storage reads and chat API integration. No new keys can be entered through the app. Analysis clean and 27 focused tests passed. Installed rebuilt Flutter package over the previous Android release. Emulator showed Local mode, so online replies remain unverified.

## White launch background
Both native splash variants and Flutter startup use the current launcher fox on white. Removed the shadow. Flutter analysis passed. Verified cold launch and signed-in Home after restarting the emulator. The test APK combines new Flutter outputs with updated splash resources in the previous native build.

## YumeAI server integration
Signed-in clients probe the authenticated yume-ai Edge Function. The provider key stays in Supabase secrets. Guests and unavailable connections retain catalog mode. No local key is read. Local server checks and 28 focused tests passed, analysis clean. Full suite had 58 passes and four previous failures in login and library flow. The rebuilt APK runs on the emulator. Live deployment remains unverified because the project returned 404. Use tools/Deploy-YumeAI.cmd in a signed-in terminal, then check the refresh action in YumeAI.

## Reader zoom
Added zoom controls from 100% to 400%, pinch, double-tap and drag. Tap the percentage to restore normal scrolling. Analysis clean and three gesture tests passed. Full suite 61 passed with four prior login and library flow failures. Installed the signed test package on the emulator. YumeAI deployment still needs verification.

## YumeAI chat header
Moved online data-sharing details into the privacy policy. Retained opt-in My List confirmation. Verified Online state and clean header on emulator. Analysis clean, 61 tests passed with the four prior login and library flow failures.

## YumeAI list switch
Removed the extra confirmation dialog. Online Share My List is off by default and shares the limited snapshot with subsequent messages only when enabled. Verified toggle behavior in compact and wide widget tests. Analysis clean, 61 tests passed with four previous login and library flow failures. Installed on emulator.

## Everest Journey themes
The profile card, map, XP, camp badges and detail sheets follow the active palette. Earned medals retain their gold finish. Rose Quartz and Cedar Valley widget tests pass.

## YumeAI response style
The app requests direct replies without routine greetings, short recommendation lists and numbered instructions. Offline help now shows three examples. The request test covers list sharing on and off.

## Keyboard and library management
Live search waits 180 ms after typing. Hidden tabs stop building after transitions, cover decoding is bounded, and only the current YumeAI answer updates as text streams. Settings supports reviewed, per-profile local removal by format. Manual cloud sync remains separate. Analysis clean. 65 tests passed, including compact and wide filtering, cancellation and profile isolation. Four existing login and library flow failures remain. Next, measure keyboard performance on an affected phone. No Android device connected for profiling.

## Station sign-in
Added a themed ticket form with railway artwork and a sleeping fox. Tested keyboard layout, validation and mode changes at widths 320, 412 and 1200. Analysis clean. 68 tests passed. Four existing library and login flow tests still need attention. Verified the sign-in screen on emulator-5554 using the cloud-enabled build.

## Expandable search
Explore, My List, Watch, Read and Music now share an animated search field with keyboard focus, clear and collapse controls and reduced motion support. Verified opening and closing Explore on emulator-5554. Analysis clean. 70 tests passed, with four existing login and library flow failures remaining.

## Everest Journey 100,000 XP
Badge XP targets are 500, 3,000, 12,000, 32,000, 62,000 and 100,000. XP earning is unchanged. Checked all level boundaries and tested the SQL migration locally with PGlite. Analysis clean, 71 tests passed, four pre-existing login and library tests failed. Installed on emulator. Production migration 202612170001_everest_100k.sql is pending Supabase CLI authentication.

## Theme picker cleanup
Removed the media preview and slider. Theme selection, saving and restoration passed at widths 320 and 800. Targeted analysis clean. Installed the cloud-enabled APK on the emulator. The four earlier login and library-flow failures remain outside this change.

## Android performance and stability
Fixed a collision between Profile scroll position and the Library statistics expansion state. Refreshed the login, Explore, title editing, JSON export and About navigation tests. Added checks for indexing and music lifecycle behavior. Reused normalized library fields and successful Explore landing results, batched streamed chat text per frame, bounded small avatar decoding and paused music UI polling in the background. Kept the same animation timing for the launch artwork and removed its extra wait.

Flutter analysis clean. All 79 project tests passed. A separate mock stream delivered 2,000 Unicode fragments in order. Emulated Android release APK installed and hash verified. Median cold Activity launch across three samples went from 1,155 to 950 ms. PSS after 12 tab changes was 109,470 versus 108,604 KiB. Warm 5,000-entry lookup benchmark median went from 3,095 to 1,715 microseconds, p95 from 4,521 to 3,334. SurfaceFlinger interval p95 during 12 tab changes went from 33.55 to 39.19 ms and 37.32 ms on repeat. Intervals include idle gaps. No confirmed improvement in tab smoothness. Next, use Flutter DevTools on a physical Android phone in profile mode for UI and raster timings. Battery and 120 Hz performance are unverified.
