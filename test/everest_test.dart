import 'package:first_app/screens/themes.dart';
import 'package:first_app/screens/yume_ai.dart';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/screens/everest.dart';
import 'package:first_app/services/everest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('All six camps and summit cap', () {
    for (final (index, l) in milestones.indexed) {
      final a = Ascent(const Ascent(0, 150).threshold(l), 150);
      expect(a.camp, index);
      expect(a.location, index.toDouble());
      if (l > 1) expect(Ascent(a.xp - 1, 150).camp, index - 1);
    }
    expect(const Ascent(999999, 100).level, 100);
    expect(const Ascent(75, 150).fraction, .5);
    expect(const Ascent(150, 150).remaining, 155);
    expect(const Ascent(0, 150).threshold(100), 39105);
    expect(const Ascent(39104, 150).level, 99);
  });
  for (final width in [320.0, 800.0]) {
    testWidgets('Journey route and tracking $width', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 760);
      addTearDown(t.view.reset);
      final model = Everest('guest.local')
        ..track([
          const Entry(
              TitleInfo('a', 'Sky', 'Anime', 12), 'Watching', 3, 0, false)
        ]);
      final palette = width == 320 ? StationTheme.petal : StationTheme.forest;
      await t.pumpWidget(MaterialApp(
          theme: ThemeData(
              colorScheme: palette.scheme,
              scaffoldBackgroundColor: palette.background),
          home: Scaffold(body: EverestCard(model, compact: true))));
      await t.tap(find.text('Everest Journey'));
      await t.pumpAndSettle();
      final routeTheme = Theme.of(t.element(find.text('Everest Journey').last));
      expect(routeTheme.colorScheme.primary, palette.accent);
      expect(
          t
              .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator).last)
              .color,
          palette.accent);
      expect(find.byTooltip('Achievements'), findsNothing);
      expect(find.byIcon(Icons.emoji_events_outlined), findsNothing);
      await t.tap(find.text('Summit').first);
      await t.pumpAndSettle();
      expect(find.text('Everest Legend'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(model.climb.xp, 30);
      await t.scrollUntilVisible(find.text('Achievements'), 120);
      expect(find.text('Achievements'), findsOneWidget);
      expect(find.text('1 / 6'), findsOneWidget);
      expect(find.textContaining('120 XP to level 2'), findsOneWidget);
      final badge = find.text('Camp I').last;
      await t.ensureVisible(badge);
      await t.pumpAndSettle();
      await t.tap(badge);
      await t.pumpAndSettle();
      expect(find.textContaining('1500 more XP'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      final earned = find.text('Base Camp').last;
      await t.ensureVisible(earned);
      await t.tap(earned);
      await t.pumpAndSettle();
      expect(find.textContaining('Reached on this device'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('How to climb'), 100);
      await t.tap(find.text('How to climb'));
      await t.pumpAndSettle();
      expect(find.textContaining('Repeats count once'), findsOneWidget);
    });
  }
  test('Episode, chapter and completion estimates do not stack on saves', () {
    final m = Everest('guest.local');
    const a =
        Entry(TitleInfo('a', 'Sky', 'Anime', 12), 'Completed', 12, 9, true);
    const b =
        Entry(TitleInfo('b', 'Rain', 'Manhwa', null), 'Reading', 4, 0, false);
    m.track([a, b, a]);
    expect(m.climb.xp, 240);
    m.track([b, a]);
    expect(m.climb.xp, 240);
    expect(m.confirmed, 0);
    expect(
        projectedXp(const Entry(
            TitleInfo('c', 'F', 'Movies', 1), 'Completed', 1, 0, false)),
        50);
    expect(
        projectedXp(const Entry(
            TitleInfo('d', 'G', 'Games', null), 'Completed', 6, 0, false)),
        100);
    expect(
        projectedXp(const Entry(
            TitleInfo('e', 'T', 'K-Drama', 16), 'Watching', 4, 0, false)),
        40);
    expect(libraryAnswer('my top rated', [b, a]).titles.first.id, 'a');
    expect(
        libraryAnswer('my progress for rain', [b, a]).text, contains('Ch 4'));
    expect(libraryAnswer('my stats', [b, a]).text, contains('12 episodes'));
  });
  test('Parse questions by title and format', () {
    expect(topicFor('How many episodes in Naruto?'), 'naruto');
    expect(topicFor('Tell me about the movie Interstellar'), 'interstellar');
    expect(requestedKind('a romance k-drama'), 'K-Drama');
    expect(topicFor('Characters'), '');
  });
}
