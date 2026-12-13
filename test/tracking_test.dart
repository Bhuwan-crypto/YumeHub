import 'dart:convert';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/screens/tracking_fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const show = TitleInfo('id', 'Show', 'Anime', 2);
  const planned = Entry(show, 'Plan to watch', 0, 8, true);
  final day = DateTime(2026, 12, 12);
  test('Legacy shelf metadata defaults and private export', () async {
    final old = planned.toMap()..remove('details');
    SharedPreferences.setMockInitialValues({
      'library.v1.demo.a': jsonEncode([old]),
      'demo.session': 'private-address'
    });
    final shelf = Shelf('demo.a');
    final before = (await shelf.read()).single;
    expect(before.details.history, isEmpty);
    final next = before.next().recorded(before, now: day);
    await shelf.write([next]);
    final restored = (await shelf.read()).single;
    expect(restored.details.started, '2026-12-12');
    expect(restored.details.history.single.progress, 1);
    expect(await Shelf('demo.b').read(), isEmpty);
    expect(libraryExport([restored]), isNot(contains('private-address')));
  });
  test('Repeat preserves past completions, review, notes and collections', () {
    const metadata = TrackingDetails(
        review: 'My review', notes: 'A note', section: 1, collections: ['Top']);
    final completed =
        const Entry(show, 'Completed', 2, 9, true, details: metadata)
            .recorded(null, now: day);
    final again = const Entry(show, 'Rewatching', 0, 9, true, details: metadata)
        .recorded(completed, now: day);
    final first = again.next().recorded(again, now: day);
    expect(first.status, 'Rewatching');
    expect(first.details.finished, isNull);
    final last = first.next().recorded(first, now: day);
    final restored = Entry.fromMap(jsonDecode(jsonEncode(last.toMap())));
    expect(restored.details.history.length, 4);
    expect(restored.details.finished, '2026-12-12');
    expect(restored.details.review, 'My review');
    expect(restored.details.notes, 'A note');
    expect(restored.details.collections, ['Top']);
    expect(restored.recorded(restored).details.history.length, 4);
  });
  test('Game percentage, dates, volumes and collection names validate', () {
    final draft = TrackingDraft(const TrackingDetails());
    addTearDown(draft.dispose);
    const game = TitleInfo('game', 'Title', 'Games', null);
    draft.percent.text = '101';
    expect(() => draft.value(game, false), throwsFormatException);
    draft.percent.text = '85';
    draft.platform.text = 'PC';
    final entry =
        Entry(game, 'Playing', 7, 0, false, details: draft.value(game, false));
    expect(entry.next().details.platform, 'PC');
    expect(entry.next().details.percent, 85);
    draft.section.text = '0';
    expect(() => draft.value(show, false), throwsFormatException);
    draft.started = '2026-10-01';
    draft.finished = '2026-01-01';
    expect(() => draft.value(game, true), throwsFormatException);
    expect(collectionNames(' Top,top, ,Lofi '), ['Top', 'Lofi']);
  });
}
