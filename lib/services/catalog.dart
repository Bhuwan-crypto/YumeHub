import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

part 'sources.dart';
part 'tracking.dart';

const kinds = [
  'Anime',
  'Manga',
  'Manhwa',
  'Movies',
  'TV Series',
  'K-Drama',
  'Games',
];

class TitleInfo {
  final String id, name, kind, cover, summary, year;
  final int? total;
  final bool ended;
  const TitleInfo(
    this.id,
    this.name,
    this.kind,
    this.total, {
    this.ended = false,
    this.cover = '',
    this.summary = '',
    this.year = '',
  });
  bool get film => kind == 'Movies';
  bool get game => kind == 'Games';
  bool get book => kind == 'Manga' || kind == 'Manhwa';
  String get unit => film
      ? 'Film'
      : game
          ? 'h'
          : book
              ? 'Ch'
              : 'Ep';
  String get active => game
      ? 'Playing'
      : book
          ? 'Reading'
          : 'Watching';
  String get plan => game
      ? 'Plan to play'
      : book
          ? 'Plan to read'
          : 'Plan to watch';
  String get label => game
      ? 'Hours played'
      : film
          ? 'Movies watched'
          : book
              ? 'Chapters read'
              : 'Episodes watched';
  String get metadata => [
        if (year != '') year,
        if (!game && !film)
          '${total ?? '–'} $unit'
        else if (year == '')
          game ? 'Game' : 'Movie',
      ].join('  •  ');
  String progressText(int value) => film
      ? (value == 1 ? 'Watched' : 'Not finished')
      : game
          ? '$value h played'
          : '$unit $value / ${total ?? '?'}';
  factory TitleInfo.fromMap(Map m) => TitleInfo(
        m['id'],
        m['name'],
        m['kind'] == 'Video Games' ? 'Games' : m['kind'],
        m['total'],
        ended: m['ended'] ?? false,
        cover: m['cover'],
        summary: m['summary'],
        year: m['year'],
      );
  Map toMap() => {
        'id': id,
        'name': name,
        'kind': kind,
        'total': total,
        'ended': ended,
        'cover': cover,
        'summary': summary,
        'year': year,
      };
}

class Entry {
  final TitleInfo title;
  final String status;
  final int progress, score;
  final bool favorite;
  final TrackingDetails details;
  const Entry(this.title, this.status, this.progress, this.score, this.favorite,
      {this.details = const TrackingDetails()});
  Map toMap() => {
        'title': title.toMap(),
        'status': status,
        'progress': progress,
        'score': score,
        'favorite': favorite,
        'details': details.toMap(),
      };
  factory Entry.fromMap(Map m) => Entry(
        TitleInfo.fromMap(m['title']),
        m['status'],
        m['progress'],
        m['score'],
        m['favorite'],
        details: TrackingDetails.fromMap(m['details'] ?? const {}),
      );
  Entry next() {
    final n = progress + 1;
    if (status == 'Completed' || (title.total != null && n > title.total!))
      return this;
    return Entry(
      title,
      n == title.total
          ? 'Completed'
          : status == title.repeat
              ? status
              : title.active,
      n,
      score,
      favorite,
      details: details,
    );
  }
}

// Store only titles the user actually adds, grouped by account.
class Shelf {
  final String owner;
  Shelf(this.owner);
  String get key => 'library.v1.$owner';
  Future<List<Entry>> read() async {
    final prefs = await SharedPreferences.getInstance();
    return (jsonDecode(prefs.getString(key) ?? '[]') as List)
        .map((e) => Entry.fromMap(e))
        .toList();
  }

  Future<void> write(List<Entry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      key,
      jsonEncode(entries.map((e) => e.toMap()).toList()),
    )) throw StateError('Storage unavailable');
  }
}

typedef Search = ({String kind, String query, int page});
final catalogProvider = FutureProvider.autoDispose
    .family<List<TitleInfo>, Search>((ref, search) async {
  final client = http.Client();
  ref.onDispose(client.close);
  return lookup(search, client);
});

// Only the selected category and search terms go to the catalog services.
Future<List<TitleInfo>> lookup(Search search, http.Client client,
    {String? genre}) async {
  switch (search.kind) {
    case 'Movies':
      return _movies(search, client);
    case 'K-Drama':
    case 'TV Series':
      return _shows(search, client);
    case 'Games':
      return _games(search, client);
  }
  final manhwa = search.kind == 'Manhwa';
  final uri = Uri.https(
    'kitsu.app',
    '/api/edge/${search.kind == 'Anime' ? 'anime' : 'manga'}',
    {
      if (genre != null) 'filter[categories]': genre.toLowerCase(),
      if (manhwa) 'filter[subtype]': 'manhwa',
      'page[limit]': '18',
      'page[offset]': '${search.page * 18}',
      if (search.query.isNotEmpty)
        'filter[text]': search.query
      else
        'sort': 'popularityRank',
    },
  );
  final response = await client.get(uri, headers: {
    'Accept': 'application/vnd.api+json'
  }).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) throw StateError('Catalog unavailable');
  final rows = jsonDecode(utf8.decode(response.bodyBytes))['data'] as List;
  final items = <TitleInfo>[];
  for (final row in rows) {
    final a = row['attributes'];
    if (manhwa && a['subtype'] != 'manhwa') continue;
    if (a['nsfw'] == true || a['ageRating'] == 'R18') continue;
    final name = a['titles']?['en'] ?? a['canonicalTitle'];
    if (name == null) continue;
    final count = a[search.kind == 'Anime' ? 'episodeCount' : 'chapterCount'];
    items.add(
      TitleInfo(
        '${manhwa ? 'Manga' : search.kind}:${row['id']}',
        name,
        a['subtype'] == 'manhwa' ? 'Manhwa' : search.kind,
        count is int && count > 0 ? count : null,
        cover: a['posterImage']?['medium'] ?? '',
        year: (a['startDate'] ?? '').split('-').first,
        summary: a['synopsis'] ?? '',
      ),
    );
  }
  return items;
}
