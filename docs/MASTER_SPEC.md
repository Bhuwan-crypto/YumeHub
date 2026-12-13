# YumeHub — Master Development Specification

## 1. Project Overview

Continue developing my existing YumeHub Flutter application located at:

`C:\CODE\YumeHub`

The application has already been successfully built as an Android APK, installed on my physical Android phone and tested.

Do not rebuild the application from scratch.

First, inspect the existing codebase, understand its architecture and preserve all existing working features.

YumeHub is primarily an all-in-one entertainment tracking platform. Tracking must always remain the central purpose of the application.

Anime streaming, Manga and Manhwa reading, music playback, artificial intelligence and gamification are complementary features that enhance the core tracking experience.

The long-term goal is to create a professional, unique and comprehensive entertainment platform with an Android application and a separate, more feature-rich website.

## 2. Brand Identity

- Application name: YumeHub
- Tagline: Watch Read Track
- Developer: Bhuwan Bhatt
- Role: Founder & Developer
- Bottom brand statement: All tracking in one place

Preserve the existing:
- Premium dark anime-inspired interface.
- Purple accent colors.
- Kitsune branding.
- Existing visual identity.
- Working features.
- Existing tracking functionality.

Improve:
- Typography.
- Animations.
- Page transitions.
- Visual consistency.
- Responsive layouts.
- Loading states.
- Navigation.
- Overall user experience.

The tagline must be exactly "Watch Read Track" without periods.

Do not use "Made with love in Nepal" or "Born in Nepal. Built for the world."

Do not unnecessarily redesign the entire existing application.

## 3. About Section

Create a professional About section accessible from Profile and Settings.

Display the information in the following order:

**YumeHub**

Watch Read Track

Current application version

---

CREATED & DEVELOPED BY

**Bhuwan Bhatt**

Founder & Developer

---

Include:
- Contact developer.
- GitHub.
- Send feedback.
- Report a bug.
- What's new.
- Changelog.
- Privacy policy.
- Terms of service.
- Open-source licenses.

Use actual contact information and links. Do not invent them.

At the very bottom display:

© 2026 YumeHub

**All tracking in one place**

The brand statement must always appear at the bottom of the About section.

## 4. Entertainment Categories

Support the following entertainment categories:

1. Anime
2. Manga
3. Manhwa
4. Movies
5. TV Series
6. K-Drama
7. Games
8. Music

Preserve and improve the existing categories.

Add Music as a new category.

Do not add Manhua or Webtoons as separate categories.

Use reliable and authorized metadata providers for each entertainment category.

Reuse existing working API integrations wherever possible.

## 5. Core Entertainment Tracking System — Highest Priority

Tracking is the most important functionality of YumeHub.

Improve the existing tracking system before implementing additional streaming or AI features.

Users must be able to track entertainment even when streaming, reading or music playback providers are unavailable.

### Anime, Movies, TV Series and K-Drama Tracking

Implement or improve:
- Planning to watch.
- Currently watching.
- Completed.
- On hold.
- Dropped.
- Rewatching.
- Episode progress.
- Season progress.
- Watch history.
- Start date.
- Completion date.
- Personal ratings.
- Reviews.
- Personal notes.
- Favorites.
- Total watch time when reliable data is available.

### Manga and Manhwa Tracking

Implement or improve:
- Planning to read.
- Currently reading.
- Completed.
- On hold.
- Dropped.
- Rereading.
- Chapter progress.
- Volume progress.
- Reading history.
- Start date.
- Completion date.
- Ratings.
- Reviews.
- Personal notes.
- Favorites.

### Games Tracking

Implement or improve:
- Planning to play.
- Currently playing.
- Completed.
- On hold.
- Dropped.
- Replaying.
- Game completion percentage.
- Playtime.
- Gaming history.
- Gaming platform.
- Ratings.
- Reviews.
- Personal notes.
- Favorite games.

### Music Tracking

Implement:
- Favorite songs.
- Favorite albums.
- Favorite artists.
- Favorite playlists.
- Custom playlists.
- Listening history.
- Listening time.
- Most-played songs.
- Most-played artists.
- Music statistics.
- Recently played songs.
- Annual listening summaries.

### Personal Entertainment Library

Allow users to:
- Add and remove entertainment.
- Update progress manually.
- Automatically update progress through integrated players where supported.
- Create custom collections.
- Search their personal library.
- Filter and sort entries.
- Organize favorites.
- Manage watchlists.
- Manage reading lists.
- Manage gaming collections.
- Manage music playlists.
- View complete entertainment history.
- Export personal tracking data.

Keep tracking independent from media playback providers.

## 6. Authentication and Cloud Database

Use Supabase and PostgreSQL as the preferred shared backend.

Inspect the existing authentication and database architecture before replacing anything.

Implement:
- Email and password registration.
- Login and logout.
- Google authentication.
- Email verification.
- Forgot password.
- Password reset.
- Persistent login sessions.
- Unique usernames.
- Profile creation.
- Profile pictures.
- Profile banners.
- Biography.
- Account deletion.
- Personal data export.
- Privacy controls.

Every registered user must have their own securely stored data.

Store and synchronize:
- Personal entertainment libraries.
- Watchlists.
- Reading lists.
- Gaming collections.
- Music libraries.
- Favorites.
- Custom collections.
- Watch history.
- Reading history.
- Gaming history.
- Listening history.
- Episode progress.
- Chapter progress.
- Ratings.
- Reviews.
- Personal notes.
- Music playlists.
- Favorite artists.
- Achievements.
- Everest Journey XP.
- Everest Journey levels.
- Application preferences.

Use Row Level Security to protect private user data.

Users must never be able to access or modify another user's private information without authorization.

Use proper database migrations, relationships, indexes and constraints.

Support synchronization between the Android application and future website.

Preserve and migrate existing local tracking data safely.

Never expose database service-role keys, administrative credentials or private API keys in frontend code.

## 7. YumeMusic — Music Player and Tracking Platform

Create a premium integrated music experience within YumeHub.

Music should primarily focus on anime and Korean music.

### Music Categories

- Anime openings.
- Anime endings.
- Anime OSTs.
- Japanese anime music.
- K-Pop.
- Korean music.
- K-Drama OSTs.
- Anime instrumental music.
- Anime lo-fi music.

### Music Discovery

Implement:
- Song search.
- Artist search.
- Album search.
- Trending songs.
- Trending artists.
- Featured playlists.
- Genre discovery.
- Anime soundtrack discovery.
- Korean soundtrack discovery.
- Personalized music recommendations.

### Music Player

Implement:
- Premium now-playing screen.
- Album artwork.
- Persistent mini-player.
- Play and pause.
- Next and previous track.
- Seek bar.
- Shuffle.
- Repeat.
- Playback queue.
- Volume controls where supported.
- Background playback for authorized audio.
- Lock-screen media controls.
- Notification media controls.
- Lyrics where licensed.

Use Flutter packages such as just_audio and audio_service where appropriate.

### Personal Music Library

Allow users to:
- Like and favorite individual songs.
- Favorite albums.
- Follow favorite artists.
- Favorite existing playlists.
- Save playlists to their library.
- Create custom playlists.
- Rename playlists.
- Edit playlists.
- Delete playlists.
- Add and remove songs.
- Reorder playlist tracks.
- Customize playlist covers.
- Create private playlists.
- Create public playlists.
- Share public playlists through links.
- Search within personal music collections.
- View recently played songs.
- View complete listening history.

### Music Statistics

Track:
- Total listening time.
- Total songs played.
- Most-played songs.
- Most-played artists.
- Favorite albums.
- Favorite genres.
- Daily listening statistics.
- Weekly listening statistics.
- Monthly listening statistics.
- Annual listening summaries.

Create a visually appealing annual music summary similar in concept to an annual listening recap, but with original YumeHub branding and design.

Integrate music statistics into the main user profile.

Add balanced music-related achievements to Everest Journey.

Synchronize all music data between the Android application and website.

### Music Source Requirements

Use legally authorized music sources.

YouTube may be integrated through its official supported video player.

Do not extract YouTube videos into MP3, bypass playback restrictions or distribute copyrighted music without permission.

Keep the music provider architecture modular so additional authorized providers can be integrated later.

Music tracking, favorites, playlist management and personal libraries must remain functional even when direct music playback is unavailable.

## 8. Everest Journey — Unique Signature Feature

Everest Journey will be YumeHub's main Nepali-inspired signature feature.

Create a beautiful interactive Mount Everest progression system where users earn XP through entertainment-related activities and gradually climb from Base Camp to the Summit.

### Visual Design

Use:
- Premium anime-inspired Himalayan mountain artwork.
- Dark atmospheric backgrounds.
- Purple and blue highlights.
- Glowing mountain checkpoints.
- Interactive climbing route.
- Smooth progression animations.
- Achievement unlock animations.
- Summit celebration animation.

Maintain the existing YumeHub visual identity.

### Progression System

- Level 1: Everest Base Camp.
- Level 10: Camp I.
- Level 25: Camp II.
- Level 50: Camp III.
- Level 75: Camp IV.
- Level 100: Everest Summit.

### Initial XP Rewards

- Complete an anime episode: +10 XP.
- Complete a Manga or Manhwa chapter: +5 XP.
- Complete an anime series: +100 XP.
- Complete a movie: +50 XP.
- Complete a game: +100 XP.
- Write a meaningful review: +20 XP.
- Complete an entertainment quiz: +25 XP.
- Discover a new genre: +15 XP.
- Complete a weekly challenge: +150 XP.

Add appropriate rewards for TV Series, K-Drama and Music activities.

Make XP values configurable and balance the progression system.

Do not reward excessive screen time, repeated music playback or artificial activity.

### XP Security

Implement:
- Server-side XP validation.
- Duplicate reward prevention.
- Anti-abuse protection.
- XP transaction history.
- Achievement validation.
- Configurable level progression.
- Protection against XP farming.

### Rewards

Allow users to unlock:
- Base Camp badge.
- Mountain checkpoint badges.
- Himalayan profile frames.
- Exclusive profile banners.
- Animated avatar frames.
- Special username decorations.
- Achievement badges.
- Exclusive profile titles.
- Everest Legend title at Level 100.

### Everest Journey Dashboard

Display:
- Current level.
- Total XP.
- Progress toward the next level.
- Current mountain checkpoint.
- Interactive mountain route.
- Unlocked achievements.
- Upcoming rewards.
- Journey history.
- Weekly challenges.

Add a compact Everest Journey progress indicator to the home screen.

Create a dedicated Everest Journey page accessible from the profile.

Store progression securely in Supabase.

Everest Journey should remain the main Nepali-inspired feature.

Do not add fantasy kingdoms, festival themes or unnecessary cultural decorations.

## 9. YumeWatch — Anime Streaming

Create an integrated anime watching experience as a complementary feature to anime tracking.

Implement:
- Anime discovery.
- Anime search.
- Anime information.
- Episode selection.
- Built-in video player.
- Full-screen playback.
- Subtitle support.
- Subbed and dubbed options where available.
- Video quality selection.
- Playback speed.
- Skip opening and ending where supported.
- Automatic next episode.
- Continue watching.
- Resume playback position.
- Automatic episode tracking.
- Watch history.
- Picture-in-picture where supported.

Use legally authorized free streaming providers.

Do not use unauthorized streaming sources, bypass provider restrictions or distribute copyrighted content without permission.

If suitable providers are unavailable, implement a modular provider architecture and test using authorized sample content.

Allow users to continue tracking anime manually regardless of streaming availability.

## 10. YumeRead — Manga and Manhwa Reader

Create a professional integrated reading experience.

Implement:
- Manga and Manhwa discovery.
- Chapter selection.
- Horizontal page-by-page reading.
- Vertical scrolling.
- Right-to-left reading.
- Left-to-right reading.
- Full-screen reader.
- Image zoom.
- Bookmarks.
- Automatic chapter tracking.
- Continue reading.
- Reading history.
- Image preloading.
- Image caching.
- Low-data mode.
- Offline reading where licensing permits.
- Reader customization.

Use authorized free reading providers.

Respect content licensing and copyright.

Keep the tracking system independent of reading providers.

## 11. YumeAI — Entertainment AI Assistant

Create an integrated AI assistant named YumeAI.

YumeAI should specialize in:
- Anime.
- Manga.
- Manhwa.
- Movies.
- TV Series.
- K-Drama.
- Games.
- Anime music.
- Korean music.

### AI Capabilities

- Personalized entertainment recommendations.
- Mood-based recommendations.
- Spoiler-free summaries.
- Anime watch-order guidance.
- Character information.
- Identify anime from descriptions.
- Recommend similar anime.
- Recommend Manga and Manhwa.
- Recommend movies and TV Series.
- Recommend K-Dramas.
- Recommend games.
- Recommend music.
- Generate personalized watchlists.
- Generate reading lists.
- Suggest music playlists.
- Entertainment quizzes.
- Upcoming release information from reliable sources.
- Analyze personal entertainment statistics.
- Recommend what to watch, read, play or listen to next.

### Language Support

Support:
- English.
- Nepali.
- Romanized Nepali.

### AI Interface

Include:
- Premium chat interface.
- Conversation history.
- New conversation.
- Delete conversation.
- Suggested prompts.
- Spoiler protection.
- Clear AI-generated content indicators.

Allow YumeAI to use the user's entertainment preferences and personal library with appropriate permission.

Prefer a suitable free-tier AI API initially.

Use secure server-side integration.

Implement rate limits and usage limits to control costs.

Never expose AI API keys inside the Android application or website.

Do not present unverified AI-generated information as confirmed facts.

## 12. User Profile and Entertainment Statistics

Create a premium personalized profile dashboard.

Include:
- Profile avatar.
- Profile banner.
- Username.
- Biography.
- Everest Journey level.
- Achievement showcase.
- Favorite entertainment.
- Recent activity.
- Personal collections.
- Public and private profile options.

### Entertainment Statistics

Display:
- Anime completed.
- Anime episodes watched.
- Manga completed.
- Manga chapters read.
- Manhwa completed.
- Manhwa chapters read.
- Movies watched.
- TV Series completed.
- K-Dramas completed.
- Games completed.
- Gaming hours.
- Music listening time.
- Most-played songs.
- Favorite artists.
- Favorite genres.
- Total entertainment statistics.

Use visually appealing charts, graphs and progress indicators.

Include daily, weekly, monthly and yearly statistics where meaningful.

Do not invent missing activity data.

Allow users to control which profile information is publicly visible.

## 13. Home Screen and Discovery

Improve the existing home screen while keeping tracking as its main focus.

Prioritize:
- Personal tracking dashboard.
- Currently watching.
- Currently reading.
- Currently playing.
- Recently played music.
- Quick progress updates.
- Personal library shortcuts.
- Upcoming releases.
- Everest Journey progress.
- Recent achievements.

Also include:
- Trending anime.
- Trending Manga and Manhwa.
- Trending movies.
- Trending TV Series.
- Trending K-Dramas.
- Trending games.
- Anime music recommendations.
- Korean music recommendations.
- Personalized recommendations.
- Quick access to YumeAI.

Keep the interface clean, responsive and organized.

Avoid overcrowding the home screen.

## 14. Additional Features and Improvements

Implement or improve:
- Global search.
- Advanced filters.
- Personalized recommendations.
- Upcoming release calendar.
- Push notifications.
- Release reminders.
- Custom collections.
- Spoiler protection.
- Offline library access.
- Low-data mode.
- Local caching.
- Offline progress updates with safe synchronization.
- Image caching.
- Loading skeletons.
- Error handling.
- Empty states.
- Accessibility.
- Responsive layouts.
- Smooth animations.
- Application performance.
- Secure account management.

Prioritize features that improve the core tracking experience.

## 15. Separate YumeHub Website

Create a separate, more feature-rich YumeHub website after the Android application's foundation becomes stable.

Preferred technology stack:
- Next.js.
- React.
- TypeScript.
- Tailwind CSS.
- Supabase.
- PostgreSQL.

Keep the existing Flutter Android application separate from the website.

Use the same branding and shared backend.

### Shared Data

Both platforms must synchronize:
- User accounts.
- Personal libraries.
- Favorites.
- Watchlists.
- Reading lists.
- Gaming collections.
- Entertainment progress.
- Watch history.
- Reading history.
- Gaming history.
- Music playlists.
- Favorite artists.
- Listening history.
- Music statistics.
- Everest Journey progression.
- Achievements.
- User profiles.
- Application preferences.

### Website Features

Include:
- Advanced desktop interface.
- Complete entertainment tracking dashboard.
- Detailed entertainment statistics.
- Advanced library management.
- Community forums.
- Public profiles.
- Entertainment discussions.
- Community recommendations.
- Shareable collections.
- Shareable music playlists.
- Advanced search.
- YumeAI.
- Everest Journey.
- Authorized watching, reading and music playback.
- Administrator dashboard.

Make the website responsive for desktop and mobile browsers.

Do not introduce native iOS development or PWA implementation requirements.

Focus on the Android application and standard website only.

## 16. Administrator Dashboard

Create secure administrative functionality for:
- User management.
- Authorized content management.
- Music metadata management.
- Announcements.
- Featured content.
- Reported content.
- Community moderation.
- Application analytics.
- User feedback.
- Bug reports.
- XP configuration.
- Achievement configuration.
- Application version management.

Use server-side authorization and role-based access control.

Regular users must never have access to administrative functions.

Administrators should only access private user information when necessary, authorized and appropriately audited.

## 17. Free Hosting and Distribution

Prioritize free-tier services during initial development and release.

Preferred services:
- GitHub private repository for source code.
- Separate GitHub Releases repository for Android APK distribution.
- Supabase free tier for database and authentication.
- Vercel or Cloudflare for website hosting, subject to their usage terms.
- Suitable free-tier AI API for YumeAI.
- Free authorized entertainment metadata APIs.

Do not introduce paid services without asking me first.

Document free-tier limits, API quotas, hosting restrictions and potential future costs.

### Official YumeHub Download Page

Create an official landing page containing:
- YumeHub logo.
- Watch Read Track tagline.
- Application screenshots.
- Feature overview.
- Android APK download.
- Current application version.
- Release notes.
- Installation instructions.
- Privacy policy.
- Terms of service.
- Developer credits.

At the very bottom display:

**All tracking in one place**

### Android Release Preparation

Prepare the application for:
- Secure release signing.
- Permanent application package identity.
- Version management.
- APK distribution.
- Android developer verification requirements.
- Future Google Play Store publication.

Use GitHub Releases for initial free APK distribution, subject to applicable Android distribution requirements.

Do not publish anything publicly without my approval.

## 18. Security and Privacy

Implement:
- Row Level Security.
- Secure authentication.
- Server-side authorization.
- Secure API integrations.
- Input validation.
- Rate limiting.
- Secure file uploads.
- Database backups.
- Account deletion.
- Personal data export.
- Privacy settings.
- Abuse prevention.
- Secure session management.
- Secure XP validation.

Never expose:
- Database service-role keys.
- AI API secrets.
- Administrative credentials.
- Private user information.
- Android signing credentials.

Respect copyright, media licensing and third-party API terms.

Ensure users retain access to their personal tracking data even if external content providers change or become unavailable.

## 19. Project Backup and Persistent Documentation

Before modifying the application:

1. Inspect the existing source code.
2. Identify all existing working features.
3. Check the current architecture.
4. Check existing dependencies.
5. Inspect Git status.
6. Back up the current working application.
7. Preserve uncommitted user changes.
8. Identify missing API credentials.
9. Identify potential technical problems.
10. Create a clear implementation plan.

Create or update the following files.

### AGENTS.md

Include:
- Project overview.
- Core tracking-first philosophy.
- Branding requirements.
- Architecture.
- Coding conventions.
- Development rules.
- Security requirements.
- Platform requirements.
- Features that must be preserved.

### YUMEHUB_ROADMAP.md

Include:
- All planned features.
- Completed features.
- Features in progress.
- Pending features.
- Known bugs.
- Dependencies.
- Required credentials.
- Implementation phases.
- Technical decisions.
- Next development tasks.

### CHANGELOG.md

Record:
- Application versions.
- New features.
- Improvements.
- Bug fixes.
- Breaking changes.

### README.md

Include:
- Project overview.
- Installation instructions.
- Development setup.
- Environment variables.
- Database setup.
- Build instructions.
- Deployment instructions.

### .env.example

Include required environment variable names without actual secrets.

Update these files throughout development.

Future Codex sessions must be able to understand the project and continue development without relying on previous ChatGPT conversations.

## 20. Development Rules

- Do not rebuild the existing application from scratch.
- Tracking must remain the primary functionality.
- Preserve existing working features.
- Do not remove features without permission.
- Do not overwrite unrelated user changes.
- Use clean, modular and maintainable code.
- Reuse existing components where appropriate.
- Avoid unnecessary dependencies.
- Do not hardcode secrets.
- Do not invent working API integrations.
- Do not use fake data in production features.
- Clearly label demonstration content.
- Use proper database migrations.
- Test each feature before moving forward.
- Run Flutter analyze.
- Run relevant automated tests.
- Test responsive layouts.
- Fix errors without breaking existing functionality.
- Keep the application functional after each phase.
- Update the roadmap after each development session.
- Ask before destructive changes.
- Ask before introducing paid services.
- Ask when essential credentials or decisions are required.
- Keep native iOS and PWA implementation outside the current project scope.

## 21. Implementation Phases

### Phase 1 — Project Foundation

- Inspect existing codebase.
- Back up the project.
- Create persistent documentation.
- Update branding.
- Add About section.
- Inspect and improve the existing architecture.
- Configure Supabase.
- Implement authentication.
- Secure private user data.

### Phase 2 — Core Entertainment Tracking

- Improve existing entertainment categories.
- Improve personal libraries.
- Improve progress tracking.
- Add tracking history.
- Add favorites and custom collections.
- Improve user profiles.
- Add entertainment statistics.
- Implement secure cloud synchronization.
- Preserve existing local user data.

### Phase 3 — YumeMusic

- Add Music category.
- Implement music tracking.
- Add music discovery.
- Add favorite songs.
- Add favorite artists.
- Add favorite albums.
- Add favorite playlists.
- Add custom playlists.
- Add listening history.
- Add music statistics.
- Add authorized music playback.
- Add cloud synchronization.

### Phase 4 — Everest Journey

- Implement mountain progression screen.
- Implement XP and levels.
- Implement achievements.
- Implement rewards.
- Add profile decorations.
- Add weekly challenges.
- Implement anti-abuse protection.

### Phase 5 — Watching and Reading

- Implement YumeWatch.
- Implement YumeRead.
- Add authorized provider integrations.
- Implement continue watching.
- Implement continue reading.
- Synchronize playback and chapter progress.

### Phase 6 — Artificial Intelligence

- Implement YumeAI.
- Add personalized recommendations.
- Add entertainment-focused AI capabilities.
- Add English, Nepali and Romanized Nepali support.
- Implement secure AI integration.
- Implement usage limits.

### Phase 7 — Application Polish

- Improve UI and animations.
- Optimize performance.
- Improve security.
- Add notifications.
- Improve offline library functionality.
- Test all features.
- Fix bugs.
- Build and test an updated Android APK.

### Phase 8 — Separate Website

- Build the YumeHub website.
- Connect the shared backend.
- Implement desktop-specific features.
- Add detailed statistics.
- Add community features.
- Add public profiles.
- Add shareable collections and playlists.
- Implement administrator dashboard.
- Create official download page.

### Phase 9 — Public Release

- Complete security testing.
- Verify media licensing.
- Create privacy policy and terms of service.
- Prepare promotional screenshots.
- Configure secure release signing.
- Prepare GitHub APK release.
- Deploy official website.
- Launch initial beta release after my approval.
- Collect user feedback.
- Fix reported bugs.
- Prepare future Google Play Store publication.

## 22. Final Instructions

Start by inspecting my current YumeHub project.

Explain:
- What is already implemented.
- What is working correctly.
- What needs improvement.
- What features are missing.
- What dependencies are required.
- What credentials are required.
- What can be implemented for free.
- What may require payment in the future.
- What technical risks exist.

Then create the persistent project documentation and begin Phase 1.

Do not attempt to implement every phase simultaneously.

Complete each phase carefully, test it and update the project roadmap before moving forward.

Preserve the existing application and gradually transform it into a professional tracking-first entertainment platform.

The core tracking system must remain functional independently of anime streaming, reading providers, music playback and AI services.

---

**YumeHub**

Watch Read Track

Created & Developed by Bhuwan Bhatt

Founder & Developer

© 2026 YumeHub

**All tracking in one place**