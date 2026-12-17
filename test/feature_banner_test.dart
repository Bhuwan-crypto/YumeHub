import 'package:first_app/screens/feature_banner.dart';
import 'package:first_app/screens/station_media.dart';
import 'package:first_app/services/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final w in [320.0, 390.0, 820.0]) {
    testWidgets('Home banner actions at $w', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 720);
      addTearDown(t.view.reset);
      int opens = 0, edits = 0;
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: JourneyBanner(
                  backdrop: const SizedBox.expand(),
                  title: 'An unusually long series title for small screens',
                  caption: '5 / 20 episodes',
                  progress: .25,
                  open: () => opens++,
                  edit: () => edits++))));
      await t.pumpAndSettle();
      expect(find.text('25%'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      await t.tap(find.text('5 / 20 episodes'));
      expect(edits, 1);
      expect(opens, 0);
      await t.tap(find.text('Continue your journey'));
      expect(opens, 1);
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: JourneyBanner(
                  backdrop: const SizedBox.expand(), open: () => opens++))));
      await t.tap(find.text('Explore titles'));
      expect(opens, 2);
    });
    testWidgets('Watch filters, layouts and bookmarks at $w', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 800);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          home: StationMedia(
              owner: 'test',
              music: false,
              tracking: WatchTracking(() => <Entry>[], (_) async {}))));
      await t.pumpAndSettle();
      expect(find.text('Anime library'), findsOneWidget);
      expect(find.text('Continue watching'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.byTooltip('Search anime'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'One-Punch Man');
      await t.pump(const Duration(milliseconds: 200));
      await t.pumpAndSettle();
      expect(
          find.descendant(
              of: find.byType(GridView), matching: find.text('One-Punch Man')),
          findsOneWidget);
      await t.tap(find.byTooltip('List view'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Save for later').first);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Close search'));
      await t.pumpAndSettle();
      await t.tap(find.text('Saved'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Remove bookmark'), findsOneWidget);
      await t.tap(find.text('Tracking'));
      await t.pumpAndSettle();
      expect(find.text('Browse all anime'), findsOneWidget);
      await t.tap(find.text('Browse all anime'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Grid view'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Sort anime'));
      await t.pumpAndSettle();
      await t.tap(find.text('Shortest'));
      await t.pumpAndSettle();
      expect(find.textContaining('titles  ·  Shortest'), findsOneWidget);
    });
  }
}
