part of 'catalog.dart';

String providerName(String kind) => switch (kind) {
  'Movies' => 'Cinemeta',
  'TV Series' || 'K-Drama' => 'TVmaze • CC BY-SA',
  'Games' => 'Steam',
  _ => 'Kitsu',
};

Future<dynamic> _json(http.Client client, Uri uri) async {
  final response = await client.get(uri).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) throw StateError('Catalog unavailable');
  return jsonDecode(utf8.decode(response.bodyBytes));
}

String _year(dynamic value) =>
    RegExp(r'\d{4}').firstMatch('$value')?.group(0) ?? '';
String _plain(String? s) => (s ?? '')
    .replaceAll(RegExp('<[^>]+>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Future<List<TitleInfo>> _movies(Search s, http.Client client) async {
  final extra = s.query.isNotEmpty
      ? '/search=${Uri.encodeComponent(s.query)}'
      : s.page == 0
      ? ''
      : '/skip=${s.page * 50}';
  final data = await _json(
    client,
    Uri.parse('https://v3-cinemeta.strem.io/catalog/movie/top$extra.json'),
  );
  return [
    for (final m in data['metas'])
      if (m['id'] != null && m['name'] != null)
        TitleInfo(
          'film:${m['id']}',
          m['name'],
          s.kind,
          1,
          cover: m['poster'] ?? '',
          summary: _plain(m['description']),
          year: _year(m['releaseInfo'] ?? m['year']),
        ),
  ];
}

// Only ask for a whole episode list when someone opens a finished show.
Future<TitleInfo> details(TitleInfo t, http.Client client) async {
  if (t.ended && t.id.startsWith('tv:') && t.total == null) {
    final episodes = await _json(
      client,
      Uri.https('api.tvmaze.com', '/shows/${t.id.split(':').last}/episodes'),
    );
    if (episodes is List && episodes.isNotEmpty)
      return TitleInfo(
        t.id,
        t.name,
        t.kind,
        episodes.length,
        cover: t.cover,
        summary: t.summary,
        year: t.year,
      );
  }
  return t;
}

Future<List<TitleInfo>> _shows(Search s, http.Client client) async {
  final korean = s.kind == 'K-Drama';
  Future<List> matches(String text) async {
    final rows = await _json(
      client,
      Uri.https('api.tvmaze.com', '/search/shows', {'q': text}),
    );
    return [for (final r in rows) r['show']];
  }

  final shows = <dynamic>[];
  if (s.query.isNotEmpty) {
    shows.addAll(await matches(s.query));
  } else {
    // A small set of picks keeps the opening screen useful without a paid key.
    final picks = korean
        ? [
            'Crash Landing on You',
            'Squid Game',
            'Queen of Tears',
            'Moving',
            'The Glory',
            'Vincenzo',
          ]
        : [
            'Breaking Bad',
            'Stranger Things',
            'The Last of Us',
            'Severance',
            'The Bear',
            'Sherlock',
          ];
    final results = await Future.wait(
      picks.map((q) async {
        try {
          return (await matches(q))
              .where((m) => !korean || m['language'] == 'Korean')
              .firstOrNull;
        } catch (_) {
          return null;
        }
      }),
    );
    shows.addAll(results.whereType<Map>());
    if (shows.isEmpty) throw StateError('No shows available');
  }
  return [
    for (final m in shows)
      if (!korean || m['language'] == 'Korean')
        TitleInfo(
          'tv:${m['id']}',
          m['name'],
          m['language'] == 'Korean' ? 'K-Drama' : 'TV Series',
          null,
          cover: m['image']?['medium'] ?? '',
          year: _year(m['premiered']),
          summary: _plain(m['summary']),
          ended: m['status'] == 'Ended',
        ),
  ];
}

Future<List<TitleInfo>> _games(Search s, http.Client client) async {
  // Steam promotions may include hardware and subscriptions. Use a small
  // hand-picked set of games for browsing and Steam search for other titles.
  if (s.query.isEmpty) {
    const picks = {
      620: 'Portal 2',
      413150: 'Stardew Valley',
      1245620: 'Elden Ring',
      367520: 'Hollow Knight',
      1145360: 'Hades',
      105600: 'Terraria',
      646570: 'Slay the Spire',
      1086940: "Baldur's Gate 3",
      1091500: 'Cyberpunk 2077',
      292030: 'The Witcher 3',
      1174180: 'Red Dead Redemption 2',
      504230: 'Celeste',
    };
    return [
      for (final p in picks.entries)
        TitleInfo(
          'steam:${p.key}',
          p.value,
          s.kind,
          null,
          cover:
              'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/${p.key}/header.jpg',
        ),
    ];
  }
  final data = await _json(
    client,
    Uri.https('store.steampowered.com', '/api/storesearch/', {
      'cc': 'us',
      'l': 'english',
      'term': s.query,
    }),
  );
  final rows = data['items'] as List;
  final games = <String, TitleInfo>{};
  for (final m in rows) {
    final name = m['name'] as String?;
    if (name == null ||
        m['id'] == null ||
        !['app', 0].contains(m['type']) ||
        RegExp(
          r'^(Steam Machine|Steam Deck|Steam Controller|Steam Frame|Valve Index)|\b(DLC|Soundtrack)\b',
          caseSensitive: false,
        ).hasMatch(name))
      continue;
    final id = 'steam:${m['id']}';
    games[id] = TitleInfo(
      id,
      name,
      s.kind,
      null,
      cover: m['header_image'] ?? m['tiny_image'] ?? '',
    );
  }
  return games.values.toList();
}
