import 'package:first_app/screens/yume_ai.dart';
import 'package:first_app/screens/yume_read.dart';
import 'package:first_app/screens/login.dart';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/services/reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Reject arbitrary hosts and preserve fractional chapters', () {
    expect(
        ReaderApi.katPages(
            "var thzq=['https://i1.mangakatana.com/pages/1.jpg','https://example.org/tracker']"),
        ['https://i1.mangakatana.com/pages/1.jpg']);
    expect(
        ReaderApi.katChapters(
                '<div class="chapters"><a href="https://mangakatana.com/manga/alpha.123/c2.5">Chapter 2.5</a></table>',
                'alpha.123')
            .single
            .id,
        'c2.5');
  });
  test('Rank unseen titles by mood', () {
    const a =
        TitleInfo('a', 'One', 'Manga', 12, summary: 'sports adventure battle');
    const b =
        TitleInfo('b', 'Two', 'Manga', 12, summary: 'cozy school healing');
    expect(rankTitles([a, b], 'cozy', []).first, b);
    expect(rankTitles([a, b], 'cozy', [const Entry(b, 'Reading', 0, 9, true)]),
        [a]);
  });
  testWidgets('YumeAI offline suggestions and privacy', (t) async {
    await t.pumpWidget(const MaterialApp(home: YumeAI('guest', null)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'my list stats');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    expect(find.textContaining('Turn on Use My List'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'K-pop playlist');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    expect(find.textContaining('Try these in YumeMusic'), findsOneWidget);
  });

  testWidgets(
      'Existing reading marks, quick actions and filters survive upgrade',
      (t) async {
    SharedPreferences.setMockInitialValues({
      'read.v1.reader':
          '{"shelf":[["MangaDex","series","Quiet Sky","Manga",""]],"marks":{"reader:MangaDex:series":["chapter",6]}}'
    });
    await t.pumpWidget(const MaterialApp(home: YumeRead('reader', null)));
    await t.pumpAndSettle();
    await t.tap(find.text('Library'));
    await t.pumpAndSettle();
    expect(find.textContaining('Resume'), findsOneWidget);
    await t.longPress(find.text('Quiet Sky'));
    await t.pumpAndSettle();
    expect(find.text('Continue reading'), findsOneWidget);
    expect(find.text('Find on MangaKatana'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Filter library'));
    await t.pumpAndSettle();
    await t.tap(find.text('Manhwa').last);
    await t.pumpAndSettle();
    expect(find.text('Quiet Sky'), findsNothing);
    await t.tap(find.byTooltip('Filter library'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue reading').last);
    await t.pumpAndSettle();
    expect(find.text('Quiet Sky'), findsOneWidget);
  });
  for (final w in [320.0, 900.0]) {
    testWidgets('Reader library at $w', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 680);
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(home: YumeRead('guest', null)));
      await t.pumpAndSettle();
      await t.tap(find.text('Library'));
      await t.pumpAndSettle();
      expect(find.text('Save a series to start your shelf.'), findsOneWidget);
    });
    testWidgets('Sign in layout at $w', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 680);
      addTearDown(t.view.reset);
      await t.pumpWidget(const ProviderScope(
          child: MaterialApp(home: Scaffold(body: Login()))));
      await t.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Continue as guest'), findsOneWidget);
    });
  }
}
