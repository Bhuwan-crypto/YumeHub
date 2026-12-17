import 'package:first_app/screens/tracker.dart';
import 'package:first_app/screens/search_delay.dart';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/services/ongoing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Rapid typing filters only once and pending work cancels',
      (t) async {
    final delay = SearchDelay();
    var calls = 0;
    for (var i = 0; i < 10; i++) {
      delay.schedule(() => calls++);
      await t.pump(const Duration(milliseconds: 40));
    }
    expect(calls, 0);
    await t.pump(const Duration(milliseconds: 180));
    expect(calls, 1);
    delay.schedule(() => calls++);
    delay.cancel();
    await t.pump(const Duration(milliseconds: 200));
    expect(calls, 1);
  });
  for (final width in [320.0, 800.0]) {
    testWidgets('Review and remove only selected formats for guest $width',
        (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 740);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final shelf = Shelf('guest.local'), other = Shelf('other');
      const items = [
        Entry(TitleInfo('a', 'Sky', 'Anime', 12), 'Completed', 12, 8, true),
        Entry(TitleInfo('b', 'Tree', 'Manga', 5), 'Reading', 2, 9, true),
        Entry(TitleInfo('c', 'Rain', 'Movies', 1), 'Completed', 1, 8, false),
      ];
      await shelf.write(items);
      await other.write(items);
      await t.pumpWidget(ProviderScope(
          overrides: [
            liveTitles.overrideWith((_) async => []),
          ],
          child: MaterialApp(
              home: Tracker(email: 'Guest', onLogout: () async {}))));
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label).last;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('My List');
      await t.tap(find.byTooltip('Search my list'));
      await t.pumpAndSettle();
      final search = find.widgetWithText(TextField, 'Search my list');
      await t.enterText(search, 'Sk');
      await t.pump(const Duration(milliseconds: 60));
      await t.enterText(search, 'Sky');
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byWidgetPredicate((w) => w is Text && w.data == 'Sky'),
          findsOneWidget);
      expect(find.text('Tree'), findsNothing);
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      await tap('Profile');
      await tap('Settings');
      await tap('Remove from My List');
      await tap('All formats');
      await tap('Review (3)');
      await tap('Cancel');
      expect(await shelf.read(), hasLength(3));
      await tap('Remove from My List');
      await tap('Anime (1)');
      await tap('Movies (1)');
      await tap('Review (2)');
      await tap('Remove');
      expect((await shelf.read()).single.title.name, 'Tree');
      expect(await other.read(), hasLength(3));
    });
  }
}
