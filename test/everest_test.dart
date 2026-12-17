import 'package:first_app/screens/themes.dart';
import 'package:first_app/screens/yume_ai.dart';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/screens/everest.dart';
import 'package:first_app/services/everest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('All six camps and summit cap', () {
    expect(campXp, [500, 3000, 12000, 32000, 62000, 100000]);
    for (final (index, l) in milestones.indexed) {
      final a = Ascent(campXp[index]);
      expect(a.threshold(l), a.xp);
      expect(a.level, l);
      expect(a.camp, index);
      expect(a.location, index.toDouble());
      expect(Ascent(a.xp - 1).level, l - 1);
    }
    for (int l = 1; l < 100; l++) {
      final start = const Ascent(0).threshold(l);
      final next = const Ascent(0).threshold(l + 1);
      expect(Ascent(start).fraction, 0);
      expect(Ascent(next - 1).remaining, 1);
      expect(Ascent(next - 1).level, l);
      expect(Ascent(next - 1).fraction, inExclusiveRange(0, 1));
    }
    expect(const Ascent(999999).level, 100);
    expect(const Ascent(100000).remaining, 0);
    expect(const Ascent(99999).level, 99);
  });
  test(
      'Old servers cannot unlock early and upgraded servers retain earned badges',
      () {
    final m = Everest('guest.local')
      ..data = {
        'xp': 3000,
        'badges': [0, 1, 2, 3, 4, 5],
        'step': 150
      };
    expect(m.badges, {0, 1});
    m.data!['curve_version'] = 2;
    expect(m.badges, {0, 1, 2, 3, 4, 5});
    expect(m.climb.xp, 3000);
    expect(m.climb.level, 10);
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
      expect(find.text('0 / 6'), findsOneWidget);
      expect(find.textContaining('220 XP to level 2'), findsOneWidget);
      final badge = find.text('Camp I').last;
      await t.ensureVisible(badge);
      await t.pumpAndSettle();
      await t.tap(badge);
      await t.pumpAndSettle();
      expect(find.textContaining('2970 more XP'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      final earned = find.text('Base Camp').last;
      await t.ensureVisible(earned);
      await t.tap(earned);
      await t.pumpAndSettle();
      expect(find.textContaining('470 more XP'), findsOneWidget);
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
