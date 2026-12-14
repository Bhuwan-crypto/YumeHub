import 'dart:async';
import 'dart:typed_data' show BytesBuilder;
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'themes.dart';
import '../services/watch_catalog.dart';
import '../services/catalog.dart' show Entry, TitleInfo, lookup;
import 'title_editor.dart' show Poster;

const _gap = SizedBox(height: 16);
const _small = SizedBox(height: 8);
const _bold =
    TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.55);
const _light = TextStyle(color: Colors.white70, fontSize: 13);
const _hero = 'assets/images/watch_line.png';
const _music = 'assets/images/window_seat.png';

// The third-party Gogoanime adapter uses AniNeko's published episode markup.
// Read only player links. Never render the discovery page or evaluate its scripts.
const _gogoSlugs = <int, List<String>>{
  21087: ['one-punch-man', 'one-punch-man-1'],
  166794: ['yubisaki-to-renren', 'a-sign-of-affection'],
  139095: ['fairy-tail-100-nen-quest', 'fairy-tail-100-years-quest'],
  110547: ['arte'],
  107651: ['a3-season-spring-summer'],
};
List<Uri> gogoEmbeds(String html) {
  final urls = <Uri>{};
  final attr =
      RegExp(r'''\bdata-video\s*=\s*["']([^"']+)["']''', caseSensitive: false);
  for (final m
      in RegExp(r'<button\b[^>]*>', caseSensitive: false).allMatches(html)) {
    final tag = m.group(0)!;
    if (!tag.contains('nv-server-btn')) continue;
    final raw = attr.firstMatch(tag)?.group(1)?.trim().replaceAll('&amp;', '&');
    if (raw == null || raw.length > 2048 || raw.contains('\\')) continue;
    final uri = Uri.tryParse(raw.startsWith('//') ? 'https:$raw' : raw);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        !RegExp(r'^(?:[a-z0-9-]+\.)+[a-z]{2,24}$').hasMatch(uri.host) ||
        RegExp(r'\.(local|localhost|internal|lan|home|test|invalid)$')
            .hasMatch(uri.host) ||
        uri.path.length < 2 ||
        uri.path.startsWith('/watch/') ||
        uri.path.endsWith('.m3u8')) continue;
    urls.add(uri);
    if (urls.length == 6) break;
  }
  return urls.toList();
}

Future<List<Uri>> _gogoServers(int anime, int ep) async {
  final client = http.Client();
  Future<List<Uri>> fetch(String slug) async {
    try {
      var url = Uri.https('anineko.to', '/watch/$slug/ep-$ep');
      for (int i = 0; i < 2; i++) {
        final req = http.Request('GET', url)..followRedirects = false;
        req.headers['User-Agent'] = 'YumeHub/1.0 (Android)';
        final res = await client.send(req);
        if (res.isRedirect && res.headers['location'] != null) {
          final next = url.resolve(res.headers['location']!);
          if (next.origin != url.origin ||
              !next.path.startsWith('/watch/') ||
              !next.path.endsWith('/ep-$ep')) return [];
          url = next;
          continue;
        }
        if (res.statusCode != 200) return [];
        final bytes = BytesBuilder(copy: false);
        await for (final data in res.stream) {
          if (bytes.length + data.length > 2000000) return [];
          bytes.add(data);
        }
        return gogoEmbeds(utf8.decode(bytes.takeBytes(), allowMalformed: true));
      }
    } catch (_) {}
    return [];
  }

  try {
    final choices = _gogoSlugs[anime] ?? const <String>[];
    final result = <Uri>{};
    await Future.wait(choices.map((slug) async {
      final items = await fetch(slug)
          .timeout(const Duration(seconds: 10), onTimeout: () => <Uri>[]);
      result.addAll(items);
    }));
    return result.take(6).toList();
  } finally {
    client.close();
  }
}

class ClipItem {
  final String id, name, author, group, cover, kitsu;
  final (int, int)? anime;
  const ClipItem(this.id, this.name, this.author,
      {this.group = '', this.cover = '', this.kitsu = '', this.anime});
  List<String> get ids => anime == null
      ? [id]
      : List.generate(anime!.$2, (i) => 'ani:${anime!.$1}:${i + 1}:sub',
          growable: false);
  Map<String, String> toMap() =>
      {'id': id, 'name': name, 'author': author, 'group': group};
  factory ClipItem.read(Map m) =>
      ClipItem(m['id'], m['name'], m['author'], group: m['group'] ?? '');
}

final _shows = <ClipItem>[
  for (final row in jsonDecode(watchCatalog) as List)
    ClipItem('series:${row[0]}', row[2], '${row[3]} · ${row[1]} episodes',
        cover: row[4],
        kitsu: 'Anime:${row[5]}',
        group: row[6],
        anime: (row[0] as int, row[1] as int))
];
const _oldSeries = {
  'VvK6UZWNU2Q': 21087,
  'Ib9CRlFnVhw': 166794,
  'ubXtZ9r6W-4': 139095,
  'B1nDigzGDAg': 110547,
  '7kvMsFCPYyk': 107651
};
const _oldEpisodes = {
  'VvK6UZWNU2Q': ['VvK6UZWNU2Q', '2Zk1-G8k66w', 'r6cxwSmwe4A'],
  'Ib9CRlFnVhw': ['Ib9CRlFnVhw', 'CzISecBTmjo', 'tv3henoRDWw'],
  'ubXtZ9r6W-4': ['ubXtZ9r6W-4', 'qGPoEBk7QRc'],
  'B1nDigzGDAg': ['B1nDigzGDAg'],
  '7kvMsFCPYyk': ['7kvMsFCPYyk']
};

const _songs = [
  ClipItem('jfKfPfyJRdk', 'Lofi hip hop radio', 'Lofi Girl', group: 'Quiet'),
  ClipItem('Jn09UdSb3aA', 'The Best of Chopin', 'HALIDONMUSIC', group: 'Focus'),
  ClipItem('Y4nEEZwckuU', 'Blue', 'YOASOBI', group: 'Dream'),
  ClipItem('ZRtdQ81jPUQ', 'Idol', 'YOASOBI', group: 'Energy'),
  ClipItem('4xDzrJKXOOY', 'Synthwave radio', 'Lofi Girl', group: 'Focus'),
  ClipItem('t7MBzMP4OzY', 'Hitchcock', 'Yorushika', group: 'Dream'),
  ClipItem('dy90tA3TT1c', 'Monster', 'YOASOBI', group: 'Energy'),
  ClipItem('x8VYWazR5mE', 'Racing into the Night', 'YOASOBI', group: 'Dream'),
  ClipItem('KId6eunoiWk', 'Crossing Field', 'LiSA', group: 'Energy'),
  ClipItem('sAuEeM_6zpk', 'Tracing That Dream', 'YOASOBI', group: 'Dream'),
  ClipItem('2Vv-BfVoq4g', 'Perfect', 'Ed Sheeran', group: 'Quiet'),
  ClipItem('H08YWE4CIFQ', 'Overdose', 'natori', group: 'Focus'),
];
const _moods = ['Quiet', 'Focus', 'Dream', 'Energy'];
const _channels = [
  'UCGbshtvS9t-8CW11W7TooQg',
  'UC0wNSTMWIL3qaorLx0jie6A',
  'UCvpredjG93ifbCP1Y77JyFA',
  'UCSJ4gkVC6NrvII8umztf0Ow'
];
final _videoId = RegExp(r'^[a-zA-Z0-9_-]{11}$');

Future<List<ClipItem>> _feed(String channel, bool music) async {
  final response = await http
      .get(Uri.https(
          'www.youtube.com', '/feeds/videos.xml', {'channel_id': channel}))
      .timeout(const Duration(seconds: 9));
  if (response.statusCode != 200) return [];
  final xml = utf8.decode(response.bodyBytes);
  String field(String row, String key) =>
      (RegExp('<$key>(.*?)</$key>', dotAll: true).firstMatch(row)?.group(1) ??
              '')
          .replaceAll('&amp;', '&')
          .replaceAll('&#39;', "'")
          .replaceAll('&quot;', '"')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .trim();
  final list = <ClipItem>[];
  for (final row in xml.split('<entry>').skip(1)) {
    final id = field(row, 'yt:videoId'), name = field(row, 'title');
    if (!_videoId.hasMatch(id) || name.isEmpty || row.contains('/shorts/'))
      continue;
    if (!music &&
        !RegExp(r'Episode|Complete Series|#\d+|第\d+', caseSensitive: false)
            .hasMatch(name)) continue;
    list.add(ClipItem(id, name, field(row, 'name'), group: 'Latest'));
  }
  return list;
}

// Only public video metadata and per-account player state are stored here.
class _Library extends ChangeNotifier {
  final bool music;
  final String owner;
  final WatchTracking? tracking;
  final links = <String, String>{};
  late final ready = load();
  _Library(this.owner, this.music, this.tracking);
  String get key => 'station.v1.${music ? "music" : "watch"}.$owner';
  final Map<String, ClipItem> clips = {};
  final List<String> saved = [], recent = [], queue = [];
  final Map<String, List<String>> playlists = {};
  final Map<String, int> progress = {}, lengths = {}, indices = {};
  final Set<String> watched = {};
  bool closed = false;
  late final SharedPreferences prefs;
  @override
  void dispose() {
    closed = true;
    super.dispose();
  }

  Future<void> load() async {
    for (final t in music ? _songs : _shows) {
      clips[t.id] = t;
    }
    prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw != null) {
      final m = jsonDecode(raw);
      if (m["links"] != null)
        links.addAll(Map<String, String>.from(m["links"]));
      for (final v in m['clips']) {
        if (!music) continue;
        final t = ClipItem.read(v);
        clips.putIfAbsent(t.id, () => t);
      }
      saved.addAll(List<String>.from(m['saved']));
      recent.addAll(List<String>.from(m['recent']));
      queue.addAll(List<String>.from(m['queue']));
      watched.addAll(List<String>.from(m['watched']));
      progress.addAll(Map<String, int>.from(m['progress']));
      lengths.addAll(Map<String, int>.from(m['lengths']));
      indices.addAll(Map<String, int>.from(m['indices']));
      if (!music) {
        for (final e in _oldSeries.entries) {
          final updated = 'series:${e.value}';
          for (final ids in [recent, saved]) {
            final at = ids.indexOf(e.key);
            if (at >= 0) ids[at] = updated;
          }
          if (indices.containsKey(e.key))
            indices.putIfAbsent(updated, () => indices[e.key]!);
          if (links.containsKey(e.key))
            links.putIfAbsent(updated, () => links[e.key]!);
          for (final (i, old) in _oldEpisodes[e.key]!.indexed) {
            final now = 'ani:${e.value}:${i + 1}:sub';
            for (final map in [progress, lengths]) {
              if (map.containsKey(old)) map.putIfAbsent(now, () => map[old]!);
            }
            if (watched.contains(old)) watched.add(now);
          }
        }
        recent.removeWhere((v) => !clips.containsKey(v));
        saved.removeWhere((v) => !clips.containsKey(v));
      }
      for (final e in (m['lists'] as Map).entries) {
        playlists[e.key] = List<String>.from(e.value);
      }
    } else if (music) {
      playlists.addAll({
        'Last train': [_songs[0].id, _songs[5].id, _songs[9].id],
        'Sea glass': [_songs[2].id, _songs[7].id],
        'Slow days': [_songs[1].id, _songs[4].id]
      });
    }
    unawaited(refresh());
  }

  Future<void> refresh() async {
    if (!music) return;
    await Future.wait(_channels.skip(2).map((channel) async {
      try {
        final rows = await _feed(channel, music);
        if (closed) return;
        for (final t in rows) {
          clips.putIfAbsent(t.id, () => t);
        }
        notifyListeners();
      } catch (_) {}
    }));
  }

  void commit({bool rebuild = true}) {
    if (closed) return;
    final needed = {
      ...saved,
      ...recent,
      ...queue,
      ...playlists.values.expand((v) => v),
      ...watched
    };
    final state = {
      'episodeLayout': 2,
      'links': links,
      'clips': [
        for (final id in needed)
          if (clips.containsKey(id)) clips[id]!.toMap()
      ],
      'saved': saved,
      'recent': recent,
      'queue': queue,
      'lists': playlists,
      'progress': progress,
      'indices': indices,
      'lengths': lengths,
      'watched': watched.toList()
    };
    unawaited(prefs.setString(key, jsonEncode(state)));
    if (rebuild) notifyListeners();
  }

  List<ClipItem> from(Iterable<String> ids) =>
      ids.map((id) => clips[id]).whereType<ClipItem>().toList();
  void toggle(String id) {
    if (!saved.remove(id)) saved.insert(0, id);
    commit();
  }

  void remember(ClipItem t, int n) {
    clips[t.id] = t;
    indices[t.id] = n;
    recent.remove(t.id);
    recent.insert(0, t.id);
    if (recent.length > 50) recent.removeLast();
    commit();
  }

  int index(ClipItem t) => (indices[t.id] ?? 0).clamp(0, t.ids.length - 1);
}

Widget _art(String id,
    {double width = double.infinity, double height = double.infinity}) {
  Widget fallback() =>
      Image.asset(_hero, width: width, height: height, fit: BoxFit.cover);
  return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: id.startsWith('https://cdn.myanimelist.net/')
          ? Image.network(id,
              width: width,
              height: height,
              fit: BoxFit.cover,
              cacheWidth: 320,
              errorBuilder: (_, __, ___) => fallback())
          : !_videoId.hasMatch(id)
              ? fallback()
              : Image.network('https://i.ytimg.com/vi/$id/hqdefault.jpg',
                  width: width,
                  height: height,
                  fit: BoxFit.cover,
                  cacheWidth: 480,
                  errorBuilder: (_, __, ___) => fallback()));
}

Widget _title(String label, {Widget? action}) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 12),
    child: Row(children: [
      Expanded(child: Text(label, style: _bold)),
      if (action != null) action
    ]));
Future<String?> _prompt(BuildContext context, String label) async {
  String text = '';
  return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: Text(label),
              content: TextField(
                  autofocus: true,
                  maxLength: 46,
                  onChanged: (v) => text = v.trim(),
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
                  }),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () {
                      if (text.isNotEmpty) Navigator.pop(ctx, text);
                    },
                    child: const Text('Create'))
              ]));
}

void _message(BuildContext c, String s) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(
      SnackBar(content: Text(s), duration: const Duration(seconds: 2)));
Future<void> _addTo(BuildContext c, _Library lib, ClipItem t) async {
  final name = await showModalBottomSheet<String>(
      context: c,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
            ListTile(
                leading: const Icon(Icons.add),
                title: const Text('New playlist'),
                onTap: () => Navigator.pop(ctx, '')),
            for (final e in lib.playlists.entries)
              ListTile(
                  leading: Icon(e.value.contains(t.id)
                      ? Icons.check_circle
                      : Icons.queue_music),
                  title: Text(e.key),
                  onTap: () => Navigator.pop(ctx, e.key))
          ])));
  if (name == null || !c.mounted) return;
  final selected = name.isEmpty ? await _prompt(c, 'New playlist') : name;
  if (selected == null || !c.mounted) return;
  final list = lib.playlists.putIfAbsent(selected, () => []);
  if (!list.contains(t.id)) list.add(t.id);
  lib.commit();
  _message(c, 'Saved to $selected');
}

void _open(BuildContext c, _Library db, ClipItem t, {List<String>? mix}) {
  if (mix != null) {
    db.queue
      ..clear()
      ..addAll(mix.where((v) => v != t.id));
    db.commit();
  }
  if (db.music) {
    _playMusic(c, db, t);
    return;
  }
  _stopPlayer();
  Navigator.push(c, MaterialPageRoute(builder: (_) => _Now(db, t)));
}

class WatchTracking {
  final List<Entry> Function() entries;
  final Future<void> Function(TitleInfo) edit;
  const WatchTracking(this.entries, this.edit);
}

String _clean(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
String _seriesName(ClipItem t) {
  final name = t.name
      .split(RegExp(
          r'\s*(?:\bepisode\s*\d+|\bcomplete series|#\d+|\bep\.?\s*\d+|· Trailer)',
          caseSensitive: false))
      .first
      .replaceFirst(RegExp(r'[\s|–:-]+$'), '')
      .trim();
  return name.isEmpty ? t.name : name;
}

extension Tracking on _Library {
  Entry? tracked(ClipItem t) {
    final items = tracking?.entries() ?? [];
    final linked = links[t.id];
    return items.where((e) => e.title.id == (linked ?? t.kitsu)).firstOrNull ??
        items
            .where((e) =>
                e.title.kind == 'Anime' &&
                _clean(e.title.name) == _clean(_seriesName(t)))
            .firstOrNull;
  }

  Future<void> manage(BuildContext c, ClipItem t) async {
    final api = tracking;
    if (api == null) return;
    final name = _seriesName(t);
    final existing = tracked(t);
    final manual =
        TitleInfo(t.kitsu, name, 'Anime', t.anime?.$2, cover: t.cover);
    final chosen = existing?.title ??
        await showModalBottomSheet<TitleInfo>(
            context: c,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => _ChooseTitle(manual, api.entries()));
    if (!c.mounted || chosen == null) return;
    await api.edit(chosen);
    if (closed) return;
    if (api.entries().any((e) => e.title.id == chosen.id)) {
      links[t.id] = chosen.id;
    } else {
      links.remove(t.id);
    }
    commit();
  }
}

class _ChooseTitle extends StatefulWidget {
  final TitleInfo title;
  final List<Entry> entries;
  const _ChooseTitle(this.title, this.entries);
  @override
  State<_ChooseTitle> createState() => _ChooseTitleState();
}

class _ChooseTitleState extends State<_ChooseTitle> {
  final client = http.Client();
  late String name = widget.title.name;
  late Future<List<TitleInfo>> results = find();
  Future<List<TitleInfo>> find() =>
      lookup((kind: widget.title.kind, query: name, page: 0), client);
  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final local = widget.entries
        .where((e) => e.title.kind == widget.title.kind)
        .map((e) => e.title);
    final manual = TitleInfo(
        widget.title.id, name, widget.title.kind, widget.title.total,
        cover: widget.title.cover);
    return Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: FractionallySizedBox(
            heightFactor: .85,
            child: ListView(padding: const EdgeInsets.all(18), children: [
              _title('Add to My List'),
              TextFormField(
                  initialValue: name,
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search), hintText: 'Series name'),
                  onChanged: (v) => setState(() {
                        name = v.trim();
                      }),
                  onFieldSubmitted: (_) => setState(() {
                        results = find();
                      })),
              _small,
              for (final e
                  in local.where((e) => _clean(e.name).contains(_clean(name))))
                ListTile(
                    leading: const Icon(Icons.check_circle),
                    title: Text(e.name),
                    subtitle: const Text('Already in My List'),
                    onTap: () => Navigator.pop(context, e)),
              ListTile(
                  enabled: name.isNotEmpty,
                  leading: const Icon(Icons.edit_outlined),
                  title: Text('Track “$name” manually'),
                  subtitle: const Text('Available offline'),
                  onTap: () => Navigator.pop(context, manual)),
              _title('Match from catalog',
                  action: TextButton(
                      onPressed: () => setState(() {
                            results = find();
                          }),
                      child: const Text('Search'))),
              FutureBuilder<List<TitleInfo>>(
                  future: results,
                  builder: (_, s) {
                    if (s.connectionState != ConnectionState.done)
                      return const LinearProgressIndicator();
                    if (s.hasError)
                      return const Text(
                          'Catalog unavailable. You can still track manually.');
                    if (s.data!.isEmpty)
                      return const Text('No matches. Try the series name.');
                    return Column(children: [
                      for (final e in s.data!)
                        ListTile(
                            leading: SizedBox(width: 40, child: Poster(e)),
                            title: Text(e.name),
                            subtitle: Text(local.any((v) => v.id == e.id)
                                ? 'Already in My List'
                                : e.metadata),
                            onTap: () => Navigator.pop(context, e))
                    ]);
                  })
            ])));
  }
}

_Library? _audio;
OverlayEntry? _floating;
void _stopPlayer() {
  final old = _floating;
  _floating = null;
  old?.remove();
  old?.dispose();
}

void closeStationMusic(String owner) {
  if (_audio?.owner != owner) return;
  _stopPlayer();
  final old = _audio;
  _audio = null;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    old?.dispose();
  });
}

void _playMusic(BuildContext c, _Library db, ClipItem t) {
  _stopPlayer();
  final overlay = Overlay.of(c, rootOverlay: true);
  final key = UniqueKey();
  final entry =
      OverlayEntry(maintainState: true, builder: (_) => _Now(db, t, key: key));
  _floating = entry;
  overlay.insert(entry);
}

class StationMedia extends StatefulWidget {
  final String owner;
  final bool music;
  final WatchTracking? tracking;
  const StationMedia(
      {this.tracking, required this.owner, required this.music, super.key});
  @override
  State<StationMedia> createState() => _StationMediaState();
}

class _StationMediaState extends State<StationMedia> {
  bool get music => widget.music;
  late final db = music
      ? (_audio ??= _Library(widget.owner, true, null))
      : _Library(widget.owner, false, widget.tracking);
  late final ready = db.ready;
  int mood = 2, tab = 0, shown = 24;
  @override
  void dispose() {
    if (!music) db.dispose();
    super.dispose();
  }

  Future<void> newList() async {
    final name = await _prompt(context, 'New playlist');
    if (!mounted || name == null) return;
    if (db.playlists.containsKey(name)) {
      _message(context, 'That playlist already exists.');
      return;
    }
    db.playlists[name] = [];
    db.commit();
    openList(name);
  }

  void openList(String name) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => _Playlist(db, name)));
  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.primary;
    return Scaffold(
        appBar: AppBar(
            titleSpacing: 0,
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            title: Row(children: [
              Icon(
                  music
                      ? Icons.queue_music_rounded
                      : Icons.local_movies_outlined,
                  size: 30,
                  color: ink),
              const SizedBox(width: 8),
              Text(music ? 'YumeMusic' : 'YumeWatch', style: _bold)
            ]),
            actions: [
              IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search),
                  onPressed: () async {
                    await ready;
                    if (context.mounted)
                      Navigator.push(context,
                          MaterialPageRoute(builder: (_) => _Search(db)));
                  })
            ]),
        body: SafeArea(
            child: FutureBuilder<void>(
                future: ready,
                builder: (_, snap) {
                  if (snap.hasError)
                    return const Center(
                        child: Text('Could not load media preferences.'));
                  if (snap.connectionState != ConnectionState.done)
                    return const Center(child: CircularProgressIndicator());
                  return AnimatedBuilder(
                      animation: db,
                      builder: (_, __) => Center(
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: RefreshIndicator(
                                  onRefresh: db.refresh,
                                  child: ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.fromLTRB(
                                          14, 4, 14, 30),
                                      children: music
                                          ? musicBody()
                                          : watchBody())))));
                })));
  }

  List<Widget> watchBody() {
    final ink = Theme.of(context).colorScheme.primary;
    final available = db.clips.values.toList();
    final resume = db
        .from(db.recent)
        .where((t) => !db.watched.contains(t.ids[db.index(t)]))
        .toList();
    final featured = resume.firstOrNull ?? available.first;
    final list = tab == 2
        ? db.from(db.saved)
        : tab == 1
            ? available.where((v) => db.tracked(v) != null).toList()
            : available;
    return [
      Row(children: [
        for (final (i, s) in ['Discover', 'Tracking', 'Saved'].indexed)
          Expanded(
              child: InkWell(
                  onTap: () => setState(() => tab = i),
                  child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          border: Border(
                              bottom: BorderSide(
                                  color: i == tab ? ink : Colors.white12,
                                  width: i == tab ? 3 : 1))),
                      child: Text(s,
                          style: TextStyle(
                              fontWeight: i == tab
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: i == tab ? ink : Colors.white70)))))
      ]),
      _gap,
      if (tab == 0) ...[
        _Cover(
            art: _hero,
            title: featured.name,
            caption: episodeLabel(featured, db.index(featured)),
            resume: resume.isNotEmpty,
            play: () => _open(context, db, featured)),
        if (db.tracking != null)
          OutlinedButton.icon(
              onPressed: () => db.manage(context, featured),
              icon: const Icon(Icons.playlist_add),
              label: Text(db.tracked(featured) == null
                  ? 'Add to My List'
                  : 'Edit progress')),
        _title('Continue watching'),
        if (resume.isEmpty)
          const Text('Start an episode to pick up where you left off.',
              style: _light)
        else
          SizedBox(
              height: 164,
              child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: resume.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final t = resume[i], id = t.ids[db.index(t)];
                    final duration = db.lengths[id] ?? 0;
                    return InkWell(
                        onTap: () => _open(context, db, t),
                        child: SizedBox(
                            width: 175,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _art(t.cover, height: 94),
                                  LinearProgressIndicator(
                                      value: duration == 0
                                          ? 0
                                          : ((db.progress[id] ?? 0) / duration)
                                              .clamp(0, 1)),
                                  _small,
                                  Text(t.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  Text(episodeLabel(t, db.index(t)),
                                      style: _light,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)
                                ])));
                  })),
        _gap
      ],
      _title(
          tab == 2
              ? 'Saved'
              : tab == 1
                  ? 'In My List'
                  : 'Anime library',
          action: Text('${list.length} titles',
              style: TextStyle(fontSize: 11, color: Colors.white60))),
      if (list.isEmpty)
        Text(tab == 1
            ? 'Tap Add to My List on a title to track it here.'
            : 'Bookmark a show in the player to save it here.'),
      GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: math.min(shown, list.length),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              crossAxisSpacing: 10,
              mainAxisSpacing: 14,
              childAspectRatio: .59),
          itemBuilder: (_, i) {
            final t = list[i];
            return InkWell(
                onTap: () => _open(context, db, t),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          child: Stack(fit: StackFit.expand, children: [
                        _art(t.cover.isEmpty ? t.id : t.cover),
                        if (db.tracking != null)
                          Positioned(
                              right: 3,
                              top: 3,
                              child: IconButton.filled(
                                  tooltip: db.tracked(t) == null
                                      ? 'Add to My List'
                                      : 'Edit progress',
                                  onPressed: () => db.manage(context, t),
                                  icon: Icon(db.tracked(t) == null
                                      ? Icons.add
                                      : Icons.check)))
                      ])),
                      const SizedBox(height: 4),
                      Text(t.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(t.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white60))
                    ]));
          }),
      if (list.length > shown)
        OutlinedButton(
            onPressed: () => setState(() => shown += 24),
            child: const Text('Show more anime')),
      const Text(
          'Catalog · Anime Offline Database by manami-project · ODbL 1.0 / DbCL 1.0',
          style: _light),
    ];
  }

  List<Widget> musicBody() {
    final ink = Theme.of(context).colorScheme.primary;
    final mix = _songs.where((t) => t.group == _moods[mood]).toList();
    final covers = [
      StationTheme.sakura,
      StationTheme.ocean,
      StationTheme.forest,
      StationTheme.amber,
      StationTheme.midnight,
      StationTheme.snow
    ];
    return [
      _Cover(
          art: _music,
          title: [
            'Still Waters',
            'Deep Focus',
            'Window Seat',
            'Fast Line'
          ][mood],
          caption: ['Quiet', 'Focus', 'Evening', 'Energy'][mood] + ' mix',
          play: () => _open(context, db, mix.first,
              mix: mix.map((s) => s.id).toList())),
      _title('Pick a mood'),
      Stack(children: [
        Positioned(
            left: 0,
            right: 0,
            top: 14,
            child: FractionallySizedBox(
                widthFactor: .75, child: Container(height: 2, color: ink))),
        Row(children: [
          for (final (i, s) in _moods.indexed)
            Expanded(
                child: InkWell(
                    onTap: () => setState(() => mood = i),
                    child: Column(children: [
                      SizedBox(
                          height: 30,
                          child: Center(
                              child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: i == mood ? 24 : 14,
                                  height: i == mood ? 24 : 14,
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Theme.of(context)
                                          .scaffoldBackgroundColor,
                                      border: Border.all(color: ink, width: 2)),
                                  child: i == mood
                                      ? Center(
                                          child: CircleAvatar(
                                              radius: 6, backgroundColor: ink))
                                      : null))),
                      Text(s,
                          style:
                              TextStyle(color: i == mood ? ink : Colors.white))
                    ])))
        ])
      ]),
      _title('Your playlists',
          action: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
                tooltip: 'Favourites',
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => _Playlist(db, null))),
                icon: const Icon(Icons.favorite_border)),
            IconButton(
                tooltip: 'New playlist',
                onPressed: newList,
                icon: const Icon(Icons.add_box_outlined))
          ])),
      SizedBox(
          height: 148,
          child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: db.playlists.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final title = db.playlists.keys.elementAt(i);
                return InkWell(
                    onTap: () => openList(title),
                    child: SizedBox(
                        width: 112,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox.square(
                                  dimension: 112,
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Scenery(
                                          choice: covers[i % covers.length]))),
                              _small,
                              Text(title,
                                  maxLines: 1, overflow: TextOverflow.ellipsis)
                            ])));
              })),
      if (db.recent.isNotEmpty) ...[
        _title('Recently played',
            action: const Text('via YouTube', style: _light)),
        for (final t in db.from(db.recent.take(5))) _Track(db, t)
      ],
      _title(_moods[mood] + ' mix',
          action: const Text('via YouTube', style: _light)),
      for (final t in mix) _Track(db, t),
      _title('More music', action: const Text('via YouTube', style: _light)),
      for (final t in db.clips.values.where((v) => !mix.contains(v)))
        _Track(db, t)
    ];
  }
}

class _Cover extends StatelessWidget {
  final String art, title, caption;
  final bool resume;
  final VoidCallback play;
  const _Cover(
      {required this.art,
      required this.title,
      required this.caption,
      required this.play,
      this.resume = false});
  @override
  Widget build(BuildContext context) {
    final music = art == _music;
    return InkWell(
        onTap: play,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
                aspectRatio: 1.66,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset(art, fit: BoxFit.cover),
                  DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: music
                                  ? Alignment.centerRight
                                  : Alignment.topCenter,
                              end: music
                                  ? Alignment.centerLeft
                                  : Alignment.bottomCenter,
                              colors: const [
                        Colors.transparent,
                        Colors.black87
                      ]))),
                  Positioned(
                      left: 16,
                      right: 12,
                      bottom: 16,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (music) Text(caption),
                            Text(title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontFamily: music ? 'serif' : null,
                                    fontSize: music ? 32 : 26,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                            _small,
                            if (music)
                              IconButton.filled(
                                  tooltip: 'Play mix',
                                  onPressed: play,
                                  icon: const Icon(Icons.play_arrow),
                                  iconSize: 30)
                            else
                              Row(children: [
                                Expanded(
                                    child: Text(caption,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis)),
                                FilledButton.icon(
                                    onPressed: play,
                                    icon: const Icon(Icons.play_arrow),
                                    label: Text(resume ? 'Resume' : 'Play'))
                              ])
                          ]))
                ]))));
  }
}

String episodeLabel(ClipItem t, int n) =>
    'Episode ${n + 1} of ${t.anime?.$2 ?? 1}';

class _Track extends StatelessWidget {
  final _Library db;
  final ClipItem t;
  final Widget? trailing;
  final VoidCallback? play;
  const _Track(this.db, this.t, {this.trailing, this.play});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
          onTap: play ?? () => _open(context, db, t),
          child: Row(children: [
            _art(t.cover.isEmpty ? t.id : t.cover, width: 96, height: 60),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(t.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(t.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _light)
                ])),
            trailing ??
                PopupMenuButton<String>(
                    onSelected: (choice) {
                      if (choice == 'playlist') {
                        _addTo(context, db, t);
                      }
                      if (choice == 'queue') {
                        db.queue
                          ..remove(t.id)
                          ..add(t.id);
                        db.commit();
                        _message(context, 'Added to queue');
                      }
                      if (choice == 'heart') db.toggle(t.id);
                    },
                    itemBuilder: (_) => [
                          PopupMenuItem(
                              value: 'heart',
                              child: Text(db.saved.contains(t.id)
                                  ? 'Remove favourite'
                                  : 'Favourite')),
                          if (db.music) ...[
                            const PopupMenuItem(
                                value: 'playlist',
                                child: Text('Add to playlist')),
                            const PopupMenuItem(
                                value: 'queue', child: Text('Add to queue'))
                          ]
                        ])
          ])));
}

class _Playlist extends StatelessWidget {
  final _Library db;
  final String? name;
  const _Playlist(this.db, this.name);
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: db,
      builder: (_, __) {
        final ids = name == null ? db.saved : db.playlists[name] ?? [];
        return Scaffold(
            appBar: AppBar(title: Text(name ?? 'Favourites'), actions: [
              if (name != null)
                IconButton(
                    tooltip: 'Add music',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => _Search(db, playlist: name))),
                    icon: const Icon(Icons.add))
            ]),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              if (ids.isEmpty)
                Text(name == null
                    ? 'Tap the heart on a track to save it.'
                    : 'Tap + to add tracks.'),
              for (final t in db.from(ids))
                _Track(db, t,
                    play: () => _open(context, db, t,
                        mix: ids.skip(ids.indexOf(t.id)).toList()),
                    trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () {
                          ids.remove(t.id);
                          db.commit();
                        }))
            ]));
      });
}

class _Search extends StatefulWidget {
  final _Library db;
  final String? playlist;
  const _Search(this.db, {this.playlist});
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  String query = '';
  bool busy = false;
  _Library get db => widget.db;
  void pick(ClipItem t) {
    if (widget.playlist == null) {
      _open(context, db, t);
      return;
    }
    final ids = db.playlists[widget.playlist]!;
    if (!ids.contains(t.id)) ids.add(t.id);
    db.commit();
    _message(context, 'Added to ${widget.playlist}');
  }

  Future<void> lookup() async {
    if (!db.music) {
      FocusScope.of(context).unfocus();
      return;
    }
    final uri = Uri.tryParse(query);
    if (uri == null || !uri.hasScheme || busy) return;
    final id = uri.host == 'youtu.be'
        ? uri.pathSegments.firstOrNull
        : [
            'youtube.com',
            'www.youtube.com',
            'm.youtube.com',
            'music.youtube.com'
          ].contains(uri.host)
            ? uri.queryParameters['v']
            : null;
    if (id == null || !_videoId.hasMatch(id)) {
      _message(context, 'Paste a YouTube video link.');
      return;
    }
    setState(() => busy = true);
    try {
      final res = await http
          .get(Uri.https('www.youtube.com', '/oembed',
              {'url': 'https://www.youtube.com/watch?v=$id', 'format': 'json'}))
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      final m = jsonDecode(utf8.decode(res.bodyBytes));
      final t = db.clips
          .putIfAbsent(id, () => ClipItem(id, m['title'], m['author_name']));
      pick(t);
    } catch (_) {
      if (mounted) _message(context, 'Could not open this video.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => query = v.trim()),
              onSubmitted: (_) => lookup(),
              decoration: InputDecoration(
                  hintText: db.music
                      ? 'Search or paste YouTube link'
                      : 'Search anime',
                  border: InputBorder.none))),
      body: AnimatedBuilder(
          animation: db,
          builder: (_, __) {
            final rows = db.clips.values
                .where((t) => '${t.name} ${t.author} ${t.group} ${t.id}'
                    .toLowerCase()
                    .contains(query.toLowerCase()))
                .toList();
            return ListView(padding: const EdgeInsets.all(16), children: [
              if (busy)
                const LinearProgressIndicator()
              else if (db.music && query.startsWith('http'))
                FilledButton(
                    onPressed: lookup, child: const Text('Open YouTube link')),
              _title(widget.playlist ?? 'Station catalog'),
              if (rows.isEmpty) const Text('No matches in this catalog.'),
              for (final t in rows.take(db.music ? rows.length : 60))
                _Track(db, t,
                    play: () => pick(t),
                    trailing: widget.playlist == null
                        ? null
                        : IconButton(
                            onPressed: () => pick(t),
                            icon: Icon(
                                db.playlists[widget.playlist]!.contains(t.id)
                                    ? Icons.check
                                    : Icons.add)))
            ]);
          }));
}

Widget _screen(String source, int start, int generation,
    ValueChanged<MethodChannel> created,
    {bool music = false}) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android)
    return const Center(child: Text('Playback is available on Android.'));
  return AndroidView(
      key: ValueKey(generation),
      viewType: 'yumehub/player',
      creationParamsCodec: const StandardMessageCodec(),
      creationParams: {'source': source, 'start': start, 'music': music},
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())
      },
      onPlatformViewCreated: (id) =>
          created(MethodChannel('yumehub/player/$id')));
}

mixin _Playback<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  MethodChannel? channel;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool> exit() async {
    try {
      return await channel?.invokeMethod<bool>('back') != true;
    } catch (_) {
      return true;
    }
  }

  Future<void> signal(String name) async {
    try {
      await channel?.invokeMethod(name);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(signal(state == AppLifecycleState.resumed ? 'resume' : 'pause'));
  }

  Widget page(Widget body) {
    // ignore: deprecated_member_use
    return WillPopScope(onWillPop: exit, child: body);
  }
}

class _Now extends StatefulWidget {
  final _Library db;
  final ClipItem item;
  const _Now(this.db, this.item, {super.key});
  @override
  State<_Now> createState() => _NowState();
}

class _NowState extends State<_Now> with WidgetsBindingObserver, _Playback {
  _Library get db => widget.db;
  late ClipItem t = widget.item;
  late int n = db.index(t);
  String get id => t.ids[n];
  late String source = episodeKey == null ? id : 'ani:$episodeKey:sub';
  bool failed = false, recorded = false, ended = false;
  Timer? timer;
  final tried = <String>{};
  int lookupId = 0;
  int? episodePage;
  List<Uri> gogo = [];
  @override
  void initState() {
    super.initState();
    discoverPlayers();
  }

  void discoverPlayers() {
    final request = ++lookupId;
    gogo = [];
    if (episodeKey == null || db.music) return;
    unawaited(_gogoServers(t.anime!.$1, n + 1).then((links) {
      if (mounted && request == lookupId && links.isNotEmpty)
        setState(() => gogo = links);
    }).catchError((Object _) {
      // An unavailable optional mirror must never interrupt the main player.
    }));
  }

  String? nextSource() {
    tried.add(source);
    final key = episodeKey;
    final choices = key == null
        ? options.keys.toList()
        : [
            for (final host in ['ani', 'nika'])
              '$host:$key:${source.endsWith(':dub') ? 'dub' : 'sub'}',
            if (source.endsWith(':dub')) ...['ani:$key:sub', 'nika:$key:sub'],
          ];
    return choices.where((v) => !tried.contains(v)).firstOrNull;
  }

  String? get episodeKey {
    final a = t.anime;
    if (a == null || n >= a.$2) return null;
    return '${a.$1}:${n + 1}';
  }

  Map<String, String> get options => {
        if (episodeKey != null) ...{
          'ani:$episodeKey:sub': 'AniLink · Sub',
          'nika:$episodeKey:sub': 'NikaStream · Sub',
          'ani:$episodeKey:dub': 'AniLink · Dub',
          'nika:$episodeKey:dub': 'NikaStream · Dub',
          for (final (i, u) in gogo.indexed)
            'gogo:$u': 'Gogoanime ${i + 1} · ${u.host}',
        },
        if (db.music) id: 'YouTube',
      };
  void change(ClipItem next, int episode,
      {String? server, bool fallback = false}) {
    timer?.cancel();
    channel = null;
    setState(() {
      final old = source.startsWith('gogo:') ? <String>[] : source.split(':');
      final changed = t.id != next.id || episode != n;
      final same = t.id == next.id;
      t = next;
      n = episode;
      source = server ??
          (episodeKey == null
              ? id
              : same && old.length == 4
                  ? '${old.first}:$episodeKey:${old.last}'
                  : same && _videoId.hasMatch(id)
                      ? id
                      : 'ani:$episodeKey:sub');
      generation++;
      recorded = false;
      failed = false;
      ended = false;
      if (!fallback) tried.clear();
      if (changed) {
        episodePage = null;
        discoverPlayers();
      }
    });
    if (db.music && db.queue.remove(t.id)) db.commit();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> poll(MethodChannel c) async {
    try {
      final data = jsonDecode(await c.invokeMethod<String>('status') ?? '[]');
      if (!mounted || channel != c) return;
      final pos = (data[0] as num).toInt(),
          len = (data[1] as num).toInt(),
          state = data[2];
      if (state == -2) {
        final next = nextSource();
        if (next != null) {
          change(t, n, server: next, fallback: true);
          return;
        }
        if (!failed) setState(() => failed = true);
      }
      if (state == 1) {
        if (failed) setState(() => failed = false);
        ended = false;
        if (!recorded) {
          recorded = true;
          db.remember(t, n);
        }
        if (!db.music && len > 0 && pos > 0 && db.progress[id] != pos) {
          db.progress[id] = pos;
          db.lengths[id] = len;
          db.commit(rebuild: false);
        }
      }
      if (state == 4 && !ended) {
        ended = true;
        if (!db.music) {
          db.progress.remove(id);
          db.watched.add(id);
          db.commit();
        } else if (db.queue.isNotEmpty) {
          change(db.clips[db.queue.first]!, 0);
        }
      }
    } catch (_) {
      if (mounted && channel == c && !failed) setState(() => failed = true);
    }
  }

  bool mini = false;
  Offset? offset;
  Widget floating(Widget player) {
    final mq = MediaQuery.of(context);
    final bounds = mq.size;
    final small = mini || bounds.height < 450;
    final width = small ? math.min(232.0, bounds.width) : bounds.width;
    final height = small ? 248.0 : bounds.height - mq.padding.vertical;
    final pos = offset ??
        Offset(bounds.width - width - 10,
            bounds.height - height - mq.padding.bottom - 88);
    final x = small ? pos.dx.clamp(0.0, bounds.width - width).toDouble() : 0.0;
    final y = small
        ? pos.dy
            .clamp(
                mq.padding.top,
                math.max(
                    mq.padding.top, bounds.height - height - mq.padding.bottom))
            .toDouble()
        : mq.padding.top;
    return Positioned(
        left: x,
        top: y,
        width: width,
        height: height,
        child: Material(
            elevation: 12,
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(small ? 16 : 0),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) {
                    if (small) setState(() => offset = Offset(x, y) + d.delta);
                  },
                  child: Row(children: [
                    IconButton(
                        tooltip: small ? 'Expand' : 'Minimize',
                        onPressed: () => setState(() => mini = !mini),
                        icon: Icon(small
                            ? Icons.open_in_full
                            : Icons.keyboard_arrow_down)),
                    Expanded(
                        child: Text(small ? t.name : 'Now playing',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold))),
                    IconButton(
                        tooltip: 'Stop music',
                        onPressed: _stopPlayer,
                        icon: const Icon(Icons.close))
                  ])),
              SizedBox(
                  height: small
                      ? 200
                      : math.max(200.0, math.min(height * .38, width * 9 / 16)),
                  width: width,
                  child: player),
              if (!small)
                Expanded(
                    child: AnimatedBuilder(
                        animation: db,
                        builder: (_, __) => ListView(
                                padding: const EdgeInsets.all(18),
                                children: [
                                  Row(children: [
                                    Expanded(child: Text(t.name, style: _bold)),
                                    IconButton(
                                        onPressed: () => db.toggle(t.id),
                                        icon: Icon(db.saved.contains(t.id)
                                            ? Icons.favorite
                                            : Icons.favorite_border))
                                  ]),
                                  Text('${t.author} · YouTube', style: _light),
                                  _gap,
                                  if (failed)
                                    TextButton(
                                        onPressed: () => change(t, 0),
                                        child: const Text(
                                            'Playback unavailable · Retry')),
                                  ...musicPanel()
                                ])))
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final gen = generation;
    final compact = MediaQuery.sizeOf(context).height < 460;
    final player = _screen(source, db.progress[id] ?? 0, gen, (c) {
      if (!mounted || generation != gen) return;
      channel = c;
      timer = Timer.periodic(const Duration(seconds: 2), (_) => poll(c));
    }, music: db.music);
    if (db.music) return floating(player);
    return page(Scaffold(
        appBar: compact
            ? null
            : AppBar(
                title: Text(db.music ? 'Now playing' : 'YumeWatch'),
                centerTitle: true,
                actions: [
                    IconButton(
                        tooltip: 'Reload player',
                        icon: const Icon(Icons.refresh),
                        onPressed: () => change(t, n, server: source))
                  ]),
        body: SafeArea(
            child: compact
                ? player
                : Column(children: [
                    Container(
                        height: math.max(
                            200.0,
                            math.min(MediaQuery.sizeOf(context).height * .36,
                                MediaQuery.sizeOf(context).width * 9 / 16)),
                        color: Colors.black,
                        child: player),
                    Expanded(
                        child: AnimatedBuilder(
                            animation: db,
                            builder: (_, __) => ListView(
                                    key: ValueKey(id),
                                    padding: const EdgeInsets.fromLTRB(
                                        18, 18, 18, 36),
                                    children: [
                                      if (failed)
                                        ListTile(
                                            title: const Text(
                                                'Playback unavailable'),
                                            subtitle: const Text(
                                                'Availability varies by region and provider.'),
                                            trailing: TextButton(
                                                onPressed: () => change(t, n,
                                                    server: source),
                                                child: const Text('Retry'))),
                                      Row(children: [
                                        Expanded(
                                            child: Text(t.name, style: _bold)),
                                        IconButton(
                                            tooltip: 'Save',
                                            onPressed: () => db.toggle(t.id),
                                            icon: Icon(
                                                db.music
                                                    ? (db.saved.contains(t.id)
                                                        ? Icons.favorite
                                                        : Icons.favorite_border)
                                                    : (db.saved.contains(t.id)
                                                        ? Icons.bookmark
                                                        : Icons
                                                            .bookmark_border),
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary))
                                      ]),
                                      Text(
                                          '${options[source]} · Episode ${n + 1}',
                                          style: _light),
                                      _gap,
                                      ...episodes()
                                    ])))
                  ]))));
  }

  List<Widget> musicPanel() {
    final accent = Theme.of(context).colorScheme.primary;
    return [
      SizedBox(
          height: 40,
          child: Row(children: [
            for (int i = 0; i < 64; i++)
              Expanded(
                  child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      height: 4 +
                          30 * (math.cos(i * .42) * math.sin(i * 1.8)).abs(),
                      decoration: BoxDecoration(
                          color: accent.withValues(alpha: .7),
                          borderRadius: BorderRadius.circular(4))))
          ])),
      _gap,
      Wrap(spacing: 10, children: [
        OutlinedButton.icon(
            onPressed: () {
              setState(() {
                mini = true;
                offset = const Offset(20, 60);
              });
              _addTo(context, db, t);
            },
            icon: const Icon(Icons.playlist_add),
            label: const Text('Playlist')),
        FilledButton.tonalIcon(
            onPressed: db.queue.isEmpty
                ? null
                : () => change(db.clips[db.queue.first]!, 0),
            icon: const Icon(Icons.skip_next),
            label: const Text('Next'))
      ]),
      _title('Playing next',
          action: db.queue.isEmpty
              ? null
              : TextButton(
                  onPressed: () {
                    db.queue.clear();
                    db.commit();
                  },
                  child: const Text('Clear'))),
      if (db.queue.isEmpty)
        const Text('Add tracks from the suggestions below.', style: _light),
      for (final song in db.from(db.queue))
        _Track(db, song,
            play: () => change(song, 0),
            trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close),
                onPressed: () {
                  db.queue.remove(song.id);
                  db.commit();
                })),
      _title('More to explore'),
      for (final song in db.clips.values
          .where((v) => v.id != t.id && !db.queue.contains(v.id))
          .take(8))
        _Track(db, song,
            play: () => change(song, 0),
            trailing: IconButton(
                tooltip: 'Add to queue',
                icon: const Icon(Icons.add),
                onPressed: () {
                  db.queue.add(song.id);
                  db.commit();
                }))
    ];
  }

  List<Widget> episodes() {
    final accent = Theme.of(context).colorScheme.primary;
    final entry = db.tracked(t);
    return [
      if (db.tracking != null)
        FilledButton.icon(
            onPressed: () => db.manage(context, t),
            icon:
                Icon(entry == null ? Icons.playlist_add : Icons.edit_outlined),
            label: Text(entry == null
                ? 'Add to My List'
                : 'Edit progress · ${entry.title.progressText(entry.progress)}')),
      if (entry != null) Center(child: Text(entry.status, style: _light)),
      _title('Playback source',
          action:
              Text(options.length > 1 ? 'Auto fallback' : '', style: _light)),
      if (episodeKey != null)
        const Text('Sub and dub availability varies by episode.',
            style: _light),
      Wrap(spacing: 8, children: [
        for (final e in options.entries)
          ChoiceChip(
              label: Text(e.value),
              selected: source == e.key,
              onSelected: (_) => change(t, n, server: e.key)),
      ]),
      if (source.startsWith('gogo:'))
        const Text('AniNeko mirror · Mark watched manually.', style: _light),
      _title(t.ids.length > 1 ? 'Episodes' : 'Video',
          action: n + 1 < t.ids.length
              ? TextButton.icon(
                  onPressed: () => change(t, n + 1),
                  icon: const Icon(Icons.skip_next),
                  label: const Text('Next'))
              : null),
      if (t.ids.length > 24)
        DropdownButton<int>(
            value: episodePage ?? n ~/ 24,
            isExpanded: true,
            items: [
              for (int j = 0; j * 24 < t.ids.length; j++)
                DropdownMenuItem(
                    value: j,
                    child: Text(
                        'Episodes ${j * 24 + 1} – ${math.min(t.ids.length, (j + 1) * 24)}'))
            ],
            onChanged: (v) => setState(() => episodePage = v)),
      for (final (i, v)
          in t.ids.indexed.skip((episodePage ?? n ~/ 24) * 24).take(24))
        ListTile(
            contentPadding: EdgeInsets.zero,
            selected: i == n,
            selectedColor: accent,
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(episodeLabel(t, i)),
            subtitle: i == n ? const Text('Selected') : null,
            onTap: () => change(t, i),
            trailing: IconButton(
                tooltip: 'Toggle watched',
                onPressed: () {
                  if (!db.watched.remove(v)) db.watched.add(v);
                  db.commit();
                },
                icon: Icon(db.watched.contains(v)
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked))),
      _title('More to watch'),
      for (final show in db.clips.values.where((v) => v != t).take(5))
        _Track(db, show, play: () => change(show, db.index(show)))
    ];
  }
}
