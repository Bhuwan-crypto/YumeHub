import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'catalog.dart';

Future<dynamic> _get(Uri url) async {
  final r = await http.get(url, headers: {
    'Accept': url.host == 'kitsu.app'
        ? 'application/vnd.api+json'
        : 'application/json'
  }).timeout(const Duration(seconds: 9));
  if (r.statusCode != 200) throw StateError('Unavailable');
  return jsonDecode(utf8.decode(r.bodyBytes));
}

Future<List<TitleInfo>> _current(String kind) async {
  if (kind == 'TV Series') {
    final date = DateTime.now().toIso8601String().split('T').first;
    final rows = await _get(Uri.https(
        'api.tvmaze.com', '/schedule', {'date': date, 'country': 'US'}));
    return [
      for (final s in (rows as List).map((e) => e['show']).whereType<Map>())
        if (s['status'] == 'Running' &&
            s['image'] != null &&
            s['type'] != 'News')
          TitleInfo('tv:${s["id"]}', s['name'], kind, null,
              cover: s['image']['medium'] ?? '',
              summary: (s['summary'] ?? '')
                  .toString()
                  .replaceAll(RegExp('<[^>]*>'), '')
                  .replaceAll('&amp;', '&'),
              year: (s['premiered'] ?? '').toString().split('-').first)
    ];
  }
  final anime = kind == 'Anime';
  final res = await _get(
      Uri.https('kitsu.app', '/api/edge/${anime ? "anime" : "manga"}', {
    'filter[status]': 'current',
    if (!anime) 'filter[subtype]': 'manhwa',
    'sort': 'popularityRank',
    'page[limit]': '16'
  }));
  final titles = <TitleInfo>[];
  for (final row in res['data']) {
    final a = row['attributes'];
    if (a['status'] != 'current' ||
        a['nsfw'] == true ||
        a['ageRating'] == 'R18' ||
        (!anime && a['subtype'] != 'manhwa')) continue;
    final count = a[anime ? 'episodeCount' : 'chapterCount'];
    titles.add(TitleInfo(
        '${anime ? "Anime" : "Manga"}:${row["id"]}',
        a['titles']?['en'] ?? a['canonicalTitle'],
        kind,
        count is int && count > 0 ? count : null,
        cover: a['posterImage']?['medium'] ?? '',
        summary: a['synopsis'] ?? '',
        year: (a['startDate'] ?? '').split('-').first));
  }
  return titles;
}

final liveTitles = FutureProvider<List<TitleInfo>>((ref) async {
  final batches = await Future.wait([
    for (final k in ['Anime', 'Manhwa', 'TV Series'])
      _current(k).catchError((_) => <TitleInfo>[])
  ]);
  final mixed = <String, TitleInfo>{};
  for (int i = 0; i < 12; i++) {
    for (final batch in batches) {
      if (i < batch.length) mixed[batch[i].id] = batch[i];
    }
  }
  if (mixed.isEmpty) throw StateError('Offline');
  return mixed.values.toList();
}, retry: (_, __) => null);
typedef CastMember = ({String name, String image, String role});

class TitleExtras {
  final String status, rating, art;
  final List<String> genres;
  const TitleExtras(
      {this.status = '',
      this.rating = '',
      this.art = '',
      this.genres = const []});
}

Future<TitleExtras> fetchExtras(TitleInfo t) async {
  final id = t.id.split(':').last;
  if (!RegExp(r'^\d+$').hasMatch(id)) return const TitleExtras();
  if (t.id.startsWith('tv:')) {
    final m = await _get(Uri.https('api.tvmaze.com', '/shows/$id'));
    return TitleExtras(
        status: m['status'] ?? '',
        rating: m['rating']?['average']?.toString() ?? '',
        art: m['image']?['original'] ?? '',
        genres: List<String>.from(m['genres'] ?? []));
  }
  if (!t.id.startsWith('Anime:') && !t.id.startsWith('Manga:'))
    return const TitleExtras();
  final path = '/api/edge/${t.book ? "manga" : "anime"}/$id';
  final res =
      await _get(Uri.https('kitsu.app', path, {'include': 'categories'}));
  final a = res['data']['attributes'];
  final score = double.tryParse('${a["averageRating"]}');
  return TitleExtras(
      status: a['status'] == 'current'
          ? (t.book ? 'Publishing' : 'Airing')
          : '${a["status"] ?? ""}',
      art: a['coverImage']?['large'] ?? a['coverImage']?['original'] ?? '',
      rating: score == null ? '' : (score / 10).toStringAsFixed(1),
      genres: [
        for (final c in (res['included'] as List? ?? []).take(4))
          '${c["attributes"]["title"]}'
      ]);
}

Future<List<CastMember>> fetchCharacters(TitleInfo title) async {
  final id = title.id.split(':').last;
  if (title.id.startsWith('film:') && RegExp(r'^tt[0-9]+$').hasMatch(id)) {
    // Use the movie's exact IMDb identifier. Never send private library titles.
    final query = '''
 SELECT DISTINCT ?role ?actorName WHERE {
 ?film wdt:P345 "$id"; p:P161 ?credit.
 ?credit ps:P161 ?actor.
 OPTIONAL { ?credit pq:P4633 ?roleName }
 OPTIONAL { ?credit pq:P453 ?character. ?character rdfs:label ?characterLabel FILTER(LANG(?characterLabel)="en") }
 BIND(COALESCE(?roleName,?characterLabel) AS ?role)
 FILTER(BOUND(?role))
 OPTIONAL { ?actor rdfs:label ?actorName FILTER(LANG(?actorName)="en") }
 } LIMIT 24
 ''';
    final response = await http.get(
        Uri.https('query.wikidata.org', '/sparql',
            {'format': 'json', 'query': query}),
        headers: {
          'User-Agent':
              'YumeHub/1.0 (https://github.com/Bhuwan-crypto/YumeHub)',
          'Accept': 'application/sparql-results+json'
        }).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw StateError('Cast unavailable');
    final rows = jsonDecode(utf8.decode(response.bodyBytes))['results']
        ['bindings'] as List;
    return [
      for (final row in rows)
        if (row['role']?['value'] != null)
          (
            name: row['role']['value'].toString(),
            image: '',
            role: '${row["actorName"]?["value"] ?? ""}'
          )
    ];
  }
  if (!RegExp(r'^\d+$').hasMatch(id)) return [];
  if (title.id.startsWith('tv:')) {
    final rows =
        await _get(Uri.https('api.tvmaze.com', '/shows/$id/cast')) as List;
    return [
      for (final row in rows.take(24))
        if (row['character']?['name'] != null)
          (
            name: row['character']['name'].toString(),
            image:
                '${row["character"]["image"]?["medium"] ?? row["person"]?["image"]?["medium"] ?? ""}',
            role: '${row["person"]?["name"] ?? ""}'
          )
    ];
  }
  final kind = title.book ? 'manga' : 'anime';
  if (title.id.startsWith('mal:')) {
    final res =
        await _get(Uri.https('api.jikan.moe', '/v4/$kind/$id/characters'));
    return [
      for (final row in (res['data'] as List).take(20))
        if (row['character']?['name'] != null)
          (
            name: row['character']['name'].toString(),
            image: '${row["character"]["images"]?["jpg"]?["image_url"] ?? ""}',
            role: '${row["role"] ?? ""}'
          )
    ];
  }
  if (!title.id.startsWith('Anime:') && !title.id.startsWith('Manga:'))
    return [];
  final res = await _get(Uri.https(
      'kitsu.app',
      '/api/edge/$kind/$id/characters',
      {'include': 'character', 'sort': 'role', 'page[limit]': '20'}));
  final people = {
    for (final c in res['included'] ?? [])
      if (c['type'] == 'characters') c['id']: c['attributes']
  };
  final cast = <CastMember>[];
  for (final rel in res['data']) {
    final c = people[rel['relationships']?['character']?['data']?['id']];
    final name = c?['canonicalName'] ?? c?['name'];
    if (name == null) continue;
    cast.add((
      name: name.toString(),
      image: '${c["image"]?["small"] ?? c["image"]?["original"] ?? ""}',
      role: rel['attributes']?['role'] == 'main' ? 'Main' : 'Supporting'
    ));
  }
  return cast;
}
