import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'catalog.dart';

final exploreFeed = FutureProvider.autoDispose
    .family<List<TitleInfo>, ({Search search, String? genre})>(
        (ref, request) async {
  final s = request.search;
  final client = http.Client();
  ref.onDispose(client.close);
  if (s.kind != 'All') return lookup(s, client, genre: request.genre);
  final batches = await Future.wait([
    for (final k in kinds)
      lookup((kind: k, query: s.query, page: 0), client)
          .then<List<TitleInfo>?>((v) => v, onError: (_, __) => null)
  ]);
  if (batches.every((list) => list == null)) throw StateError('Offline');
  final found = <String, TitleInfo>{};
  for (int i = 0; i < 18; i++) {
    for (final batch in batches) {
      if (batch != null && batch.length > i) found[batch[i].id] = batch[i];
    }
  }
  return found.values.toList();
});

String preferredKind(List<Entry> entries) {
  final rank = <String, int>{};
  for (final e in entries) {
    final k = e.title.kind;
    rank[k] = (rank[k] ?? 0) + (e.favorite ? 3 : 1);
  }
  return rank.keys.fold(
      'Anime', (best, k) => (rank[k] ?? 0) > (rank[best] ?? 0) ? k : best);
}
