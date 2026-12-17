# YumeHub roadmap · 13 December 2026

[Complete specification and acceptance criteria](docs/MASTER_SPEC.md) • [Setup and configuration](README.md)

## Baseline 1.0.0+1
Flutter / Riverpod with Material UI, HTTP, shared_preferences, cryptography, optional Firebase Core/Auth and Google Sign-In. Existing Android APK reported tested by owner. Discover uses Kitsu (Anime, Manga, Manhwa), Cinemeta (Movies), TVmaze (TV Series and K-Drama), curated Steam picks and Steam search (Games). My List supports manual entries, edits and removal, plan/active/paused/dropped/completed states, quick progress, filters, favorites and ratings. Profile summarizes counts and average score. No database sync. Local demo uses salted PBKDF2 and a persisted session. Firebase options come from build defines. No Git repository or supplied cloud configuration found.

## Implementation order
1. **Active • Foundation**. Verify backup and baseline, persist docs, correct branding, add Profile and Settings navigation and About, isolate authentication and storage ownership, add opt-in Supabase Auth and private profiles with migration and tests. Require device and two-user backend checks before closing.
2. **In progress • Tracking**. Add repeat states, season/volume progress, dates, notes, reviews, history, game platform and completion, reliable durations, sort, collections, export and richer profile stats. Add usernames, avatars, banners, privacy controls and deletion. Design explicit import with preview, backup and rollback. Sync offline edits with revisions, tombstones and conflict tests. Never auto-link identities.
3. **Pending • YumeMusic**. Eighth format, discovery, music favorites, playlists, history, statistics, annual recap, sync, licensed playback and media controls.
4. **Pending • Everest Journey**. Animated Base Camp to Summit route, server-validated XP ledger, duplicate prevention, rate limits, milestones, challenges and rewards.
5. **Pending • YumeWatch and YumeRead**. Authorized modular providers, player, reader, subtitles, bookmarks, offline rights and resume sync.
6. **Pending • YumeAI**. Opt-in context, spoiler controls, multilingual chat, quizzes and recommendations behind a metered server endpoint.
7. **Pending • Polish**. Tracking dashboard, global search, release calendar and reminders, caching, low data mode, accessibility, security review, performance and Android APK regression tests.
8. **Pending • Website**. Separate Next.js / TypeScript website with shared backend, community, desktop analytics, sharing, audited role-based administration and download page.
9. **Pending • Release**. Review rights, terms, privacy, backups, permanent package and signing, Android verification, screenshots and private beta preparation. GitHub Releases and deployment require explicit approval.

## Risks and open decisions
- No version history. Verified source and APK snapshot YumeHub-before-phase1.zip excludes generated caches and phone data. Keep private. Establish private version control before large changes.
- Placeholder application ID and debug signing in release configuration. Changing ID separates Android storage. Changing certificate can prevent upgrade. Preserve the installed version and export first.
- Preferences contain unencrypted title data. Demo is for practice. Whole-list writes and rapid edits require stronger transaction handling before sync. Provider outages, rights, quotas and catalog completeness require review.
- Missing public links and cloud setup are listed in .env.example. No verified production credentials, server deployment, media license or release policy assumed.

## Phase 1 verification · 13 December 2026
- Completed in source: corrected tagline, Profile and Settings routes, installed version, developer links, draft policies, optional Supabase Auth with secure storage, confirmation and recovery forms. Existing library keys remain unchanged. Public client configuration verified via Auth settings. Hosted email confirmation enabled, Google disabled. No Google web client ID supplied.
- The owner applied 202612130001_private_profiles.sql using the signed-in CLI. Hosted anonymous access now returns HTTP 401 / 42501. The profile table used to return PGRST205. Local PGlite tests passed with two simulated signups, an existing account, denied cross-account writes and a successful backfill.
- The default sender rejected custom templates with entitlement_required. No billing changes. Use built-in email links for project team members and a scoped Android callback. Keep optional numeric templates for future custom SMTP. No live delivery test yet.
- All 22 Flutter tests passed including mocked PKCE confirmation, recovery, malformed callback rejection, optional codes and responsive tracking. Supabase CLI validated the scoped and full configurations.
- Production confirmed by the owner’s signed-in CLI output. The private profile table has RLS enabled, both expected policies, anonymous reads denied, correct column update privileges, an active signup trigger and complete profile backfill. The Android redirect yumehub://auth/callback was applied. The final diff reported 0 updates and 9 undeclared remote-only properties left unchanged. No further migration or config push is needed.
- Remaining Phase 1 checks require a new Android build with --dart-define-from-file=yumehub.local.json. The existing APKs predate link support. Test team email delivery, same-device confirmation and reset links with the app closed and open, old password rejection, session restoration, logout and account isolation. Google authentication still needs provider setup. Preserve the existing package and signing identity. Live sync waits for account testing.

- Supabase-enabled Phase 1 release APK built in an isolated copy with the original debug certificate and package ID. Verified signature, callback and client configuration for three ABIs. Device testing remains pending.

## Current development
- Phase 1 source and backend foundation implemented. Added a VS Code Supabase launch profile, private username and biography editor with retry, and 24 passing tests. Android Studio 2026.2.3 matches the stable release checked today. Physical device unavailable. Isolated Pixel 7 emulator boot failed. Real email delivery, device persistence and Google provider setup remain release blockers.
- Phase 2 local tracking work can be tested independently. Keep live sync and existing-library import gated on account validation. No production data migration or provider changes.

### Phase 2 local tracking
- Implemented repeat states, per-title change history, automatically recorded and manually editable start/completion dates, volume/season, platform/percentage, private notes, reviews, comma-separated collections, filters, score/title sorting and local Android JSON export. Keep the existing library.v1 namespace with optional details fields. Removing an entry also removes its attached history. Older sessions cannot be reconstructed.
- All 28 tests passed, including offline editing with a failing catalog, quick increment retaining metadata, history, export with a mocked Android channel, compact layouts, account separation and profile error handling. flutter analyze --no-pub lib test was clean. The Android document picker and live profile writes still require device testing.
- Continue with safe import and export preview, concurrency controls for offline changes, aggregate history, reliable duration metadata and audited per-owner synchronization. Keep legacy data intact and never silently combine accounts. Do not enable playback, music or AI before tracking is stable.
- Phase 2 preview built with Supabase (56.4 MiB). Signing certificate matched the previous APK. Android callback and all three ABI client configurations verified. SHA-256 D9987960EEE42624DDE5A9964ACC7E06D5EA10D74AB3E8D57CF1AC851338EE50. Debug signing only. No public release.

## Guest and cloud sync checkpoint
- Guest entry, logout and separate device storage are implemented. Guest access is shared by anyone using the device. Never use guest mode as proof of cloud authentication.
- Manual sync uses a per-user JSON snapshot and three-way comparisons against a saved checkpoint. Deletions are inferred from the checkpoint. No background sync or automatic linking. Test extended offline use and multi-device edits before release.
- Local SQL tests passed for profiles and libraries, including anonymous denial, cross-account isolation, owner checks and stale revision updates. Flutter tests covered three login layouts and offline merges. Production sync still needs the second migration, real accounts and device verification. Phase 1 still needs live email signup, recovery and session persistence checks. The default Supabase provider uses email links.
- Guest build verified with 33 passing Flutter tests, clean analysis, matching signing certificate and a successful Pixel 7 cold start. The tracker was visible on the emulator. Live email recovery and authenticated cross-device sync remain unverified.
- Update after migration retry. Production REST recognizes both yume_libraries and yume_profiles and rejects anonymous SELECT with 42501. No further deployment is required for those tables.

## Phase 2 • Profile identity
The Android identity fields require supabase/migrations/202612140001_profile_identity.sql. Apply only after reviewing the pending migrations for the intended project. Existing schema reads and username/bio edits remain usable without the migration. New fields stay in the encrypted device draft until confirmed. Live migration, photo picker device QA and authenticated multi-device library sync still need verification. Library sync remains manual.

The native picker compiled against the Android and Flutter libraries. The disposable database passed profile, identity and library isolation tests with two accounts.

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
