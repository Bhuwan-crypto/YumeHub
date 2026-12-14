# YumeHub development guide

Read YUMEHUB_ROADMAP.md and docs/MASTER_SPEC.md before coding. Continue the Flutter Android app in place. The separate standard website waits for a stable Android foundation. No native iOS or PWA work.

## Preserve
- Watch Read Track • purple dark theme, sky and Kitsune artwork. Bhuwan Bhatt, Founder & Developer. Keep “All tracking in one place” last in About.
- Tracking comes first. Preserve manual offline editing, all seven formats, search, filters, favorite flags, scores, quick increments, totals, statistics, and local demo and Firebase modes. Playback, catalog and AI outages must never block local edits.
- lib/main.dart owns Riverpod startup and theme. screens/login.dart gates Tracker. screens/title_editor.dart edits entries. services/catalog.dart owns TitleInfo, Entry, Shelf and catalogProvider. sources.dart is a part of catalog.dart. Preserve provider IDs, TVmaze attribution, legacy Video Games decoding and library.v1 keys. Keep services separate from widgets.

## Workflow
Inspect status and back up uncommitted files before edits. No Git metadata at initial audit. Never run Setup.cmd to regenerate this project. Use small Dart widgets, const constructors, mounted checks after awaits and scoped Riverpod overrides in tests. Format touched code, run flutter analyze and flutter test, check compact and wide layouts. Record test evidence, blockers and next tasks in roadmap and changelog.

Require explicit approval for destructive changes, paid services and publication. Never ship private keys, personal data, or fake content. YumeWatch may use third-party player embeds, including sources without a verified media license, for local testing. Keep the provider visible, isolate the player from account data, and block popups and external navigation. Keep demo clearly marked. Scope records by authenticated ID, enforce RLS and test with two accounts. Never merge by email, award XP on client, or silently overwrite local data. Keep signing identity stable until a migration is approved.
