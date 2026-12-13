import 'package:first_app/services/catalog.dart';
import 'package:first_app/services/library_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = Entry(TitleInfo('a', 'A', 'Anime', 10), 'Watching', 1, 7, false);
  const b = Entry(TitleInfo('b', 'B', 'Manga', 10), 'Reading', 3, 8, true);
  test('first sync preserves unique entries from each side', () {
    expect(LibraryMerge([], [a], [b]).result(), [a, b]);
  });
  test('offline edits and remote deletion merge independently', () {
    final changed = a.next();
    expect(LibraryMerge([a, b], [changed, b], [a]).result(), [changed]);
    expect(LibraryMerge([a, b], [a], [changed, b]).result(), [changed]);
  });
  test('delete versus progress requires an explicit choice', () {
    final plan = LibraryMerge([a], [], [a.next()]);
    expect(plan.result, throwsStateError);
    plan.choices['a'] = false;
    expect(plan.result().single.progress, 2);
    plan.choices['a'] = true;
    expect(plan.result(), isEmpty);
  });
  test('simultaneous edits conflict but matching records converge', () {
    expect(LibraryMerge([a], [a.next()], [a.next().next()]).conflicts, {'a'});
    expect(LibraryMerge([a], [a.next()], [a.next()]).changes, isEmpty);
    expect(() => LibraryMerge([], [a, a], []), throwsFormatException);
  });
}
