import 'dart:convert';
import 'catalog.dart';
import 'watch_catalog.dart';

// Editorial notes refer to individual releases in the bundled catalog.
const notes = <int, (String, String)>{
  98444: (
    'Slice of Life Comedy',
    'Quiet campsites, warm meals and a group of friends learning to camp. My pick for winding down.'
  ),
  140960: (
    'Comedy Action Slice of Life',
    'A spy builds a pretend family. The fun is watching everyone try to hide a different secret.'
  ),
  21087: (
    'Action Comedy',
    'A hero wins every fight in one punch. The real problem is boredom.'
  ),
  101921: (
    'Romance Comedy',
    'Two students turn a simple confession into a battle of wits.'
  ),
  20596: (
    'Romance Drama',
    'Old feelings resurface when two classmates meet again after years apart.'
  ),
  21827: (
    'Drama Slice of Life',
    'A former soldier learns to express feelings by writing letters for strangers. Bring tissues.'
  ),
  154587: (
    'Fantasy Drama Adventure',
    'An elf retraces a journey with her old party. A gentle fantasy about how differently we experience time.'
  ),
  457: (
    'Fantasy Slice of Life Mystery',
    'A wandering healer investigates strange spirits. The self-contained stories make it easy to watch one at a time.'
  ),
  101922: (
    'Action Fantasy Adventure',
    'A brother sets out to save his sister. Try it for the sword fights and the family bond.'
  ),
  113415: (
    'Action Fantasy',
    'Students train to fight curses. A good fit if you like supernatural battles and team rivalries.'
  ),
  21459: (
    'Action Adventure',
    'A boy without powers aims for hero school in a world where powers are ordinary.'
  ),
  20: (
    'Action Adventure Fantasy',
    'An outcast ninja wants his village to acknowledge him. Expect a long journey with fierce rivalries.'
  ),
  5114: (
    'Fantasy Adventure Action Drama',
    'Two brothers search for a way to restore what alchemy cost them.'
  ),
  1535: (
    'Mystery Thriller',
    'A student with a deadly notebook faces a detective. Choose this for the mind games.'
  ),
  21234: (
    'Mystery Thriller Drama',
    'A trip back to childhood offers a chance to prevent a disappearance.'
  ),
  12189: (
    'Mystery Slice of Life',
    'A school club treats everyday puzzles like detective cases. Gentle pacing with a curious streak.'
  ),
  9253: (
    'Mystery Thriller Drama',
    'A group of friends discover they can send messages into the past. The slow start pays off in suspense.'
  ),
  21202: (
    'Comedy Fantasy',
    'A mismatched adventuring party turns fantasy quests into comic disasters.'
  ),
  16498: (
    'Action Mystery Thriller',
    'A walled city faces enormous enemies. The mystery behind the walls matters as much as the battles.'
  ),
  11061: (
    'Adventure Action Fantasy',
    'A search for a missing father leads to an unusual exam, new friendships and tactical battles.'
  ),
};
final _shelf = <String, (TitleInfo, String, String)>{
  for (final r in jsonDecode(watchCatalog) as List)
    if (notes.containsKey(r[0]))
      'Anime:${r[5]}': (
        TitleInfo('Anime:${r[5]}', r[2], 'Anime', r[1],
            year: r[3].toString(), cover: r[4]),
        notes[r[0]]!.$1,
        notes[r[0]]!.$2
      )
};
String? noteFor(TitleInfo title) => _shelf[title.id]?.$3;
int? episodeLimit(String q) {
  final m = RegExp(
          r'\b(under|less than|up to|at most|no more than)?\s*(\d{1,4})\s*(?:eps?\b|episodes?\b)')
      .firstMatch(q);
  if (m != null)
    return int.parse(m[2]!) - (['under', 'less than'].contains(m[1]) ? 1 : 0);
  return RegExp(r'\b(short|weekend|one night)\b').hasMatch(q) ? 13 : null;
}

List<TitleInfo> stationPicks(String? mood, int? cap, Set<String> skip,
    {TitleInfo? seed}) {
  final ref = _shelf[seed?.id];
  int score((TitleInfo, String, String) item) => ref == null
      ? 0
      : item.$2
          .split(' ')
          .where((tag) => ref.$2.split(' ').contains(tag))
          .length;
  final pool = _shelf.values
      .where((v) =>
          !skip.contains(v.$1.id) &&
          v.$1.id != seed?.id &&
          (cap == null || (v.$1.total ?? 99999) <= cap) &&
          (mood == null || v.$2.contains(mood)) &&
          (ref == null || score(v) > 0))
      .toList();
  pool.sort((a, b) => score(b).compareTo(score(a)) != 0
      ? score(b).compareTo(score(a))
      : (a.$1.total ?? 0).compareTo(b.$1.total ?? 0));
  return pool.take(3).map((e) => e.$1).toList();
}

String nextStep(List<Entry> entries) {
  final active = entries
      .where((e) =>
          e.inProgress &&
          !e.title.film &&
          !e.title.game &&
          e.title.total != null &&
          e.title.total! > e.progress)
      .toList();
  int left(Entry e) => e.title.total! - e.progress;
  active.sort((a, b) => left(a).compareTo(left(b)));
  if (active.isEmpty)
    return 'I couldn’t find an in-progress title with a known total. Try “My progress”.';
  final e = active.first;
  final unit = e.title.book ? 'chapter' : 'episode';
  return 'You’re closest to finishing ${e.title.name}. Pick up at $unit ${e.progress + 1} with ${left(e)} ${left(e) == 1 ? unit : "${unit}s"} left.';
}
