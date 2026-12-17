import 'expanding_search.dart';
import 'search_delay.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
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
import 'music_bar.dart';
import '../services/music_catalog.dart';
import '../services/watch_catalog.dart';
import '../services/catalog.dart' show Entry, TitleInfo, lookup;
import 'title_editor.dart' show Poster;

const _gap = SizedBox(height: 16);
const _small = SizedBox(height: 8);
const _bold =
    TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.55);
const _light = TextStyle(fontSize: 13);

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
  final String id, name, author, group, cover, kitsu, detail;
  final (int, int)? anime;
  const ClipItem(this.id, this.name, this.author,
      {this.detail = '',
      this.group = '',
      this.cover = '',
      this.kitsu = '',
      this.anime});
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

final _catalogTracks = [
  for (final row in jsonDecode(musicCatalogJson) as List)
    ClipItem(
        row[0],
        row[0] == 'ZRtdQ81jPUQ' ? 'Idol (\u30a2\u30a4\u30c9\u30eb)' : row[1],
        row[2],
        group: row[3],
        detail: row[4])
];
final _genreCounts = {
  for (final genre in ['Anime', 'K-pop'])
    genre: _catalogTracks.where((t) => t.group == genre).length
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
  bool spotify = true;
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
    if (music) {
      for (final t in _catalogTracks) {
        clips[t.id] = t;
      }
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
    if (music) spotify = prefs.getBool('$key.spotify') ?? true;
    if (!spotify) unawaited(refresh());
  }

  Future<void> refresh() async {
    if (!music || spotify) return;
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
  Widget fallback() => SizedBox(
      width: width,
      height: height,
      child: const ColoredBox(
          color: Color(0xff252840),
          child: Center(
              child: Icon(Icons.movie_outlined, color: Colors.white54))));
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
  musicDeck.stop();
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
  late final series = TextEditingController(text: name);
  late Future<List<TitleInfo>> results = find();
  Future<List<TitleInfo>> find() =>
      lookup((kind: widget.title.kind, query: name, page: 0), client);
  @override
  void dispose() {
    series.dispose();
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
              ExpandingSearch(
                  controller: series,
                  hint: 'Series name',
                  restoreQuery: false,
                  onClose: () {
                    series.text = widget.title.name;
                    setState(() {
                      name = series.text;
                      results = find();
                    });
                  },
                  leading: _title('Add to My List'),
                  onChanged: (v) => setState(() => name = v.trim()),
                  onSubmit: () => setState(() {
                        results = find();
                      }),
                  onClear: () => setState(() {
                        name = '';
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
ModalRoute<dynamic>? _stationRoute;
OverlayEntry? _floating;
GlobalKey<_NowState>? _musicKey;
void stationTabChanged() {
  final state = _musicKey?.currentState;
  if (state != null && state.mounted) unawaited(state.onTabLeave());
}

void _stopPlayer() {
  final old = _floating;
  _floating = null;
  _musicKey = null;
  old?.remove();
  old?.dispose();
}

void closeStationMusic(String owner) {
  musicDeck.stop(clear: true);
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
  final key = GlobalKey<_NowState>();
  _musicKey = key;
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
  final watchDelay = SearchDelay();
  final watchSearch = TextEditingController();
  final songSearch = TextEditingController();
  Future<void> spotifySearch(String text) async {
    final term = text.trim();
    if (term.isEmpty) return;
    final link = Uri(
        scheme: 'https',
        host: 'open.spotify.com',
        pathSegments: ['search', term]);
    try {
      final opened =
          await launchUrl(link, mode: LaunchMode.externalApplication);
      if (opened) return;
    } catch (_) {}
    if (mounted)
      _message(context, 'Unable to open Spotify. Check your app or browser.');
  }

  int lengthFilter = 0;
  String watchOrder = 'Default';
  bool watchRows = false;
  @override
  void dispose() {
    songSearch.dispose();
    watchDelay.cancel();
    watchSearch.dispose();
    if (!music) {
      db.dispose();
    } else {
      _stationRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        stationTabChanged();
      });
    }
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
    if (music) _stationRoute = ModalRoute.of(context);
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
              Flexible(
                  child: Text(music ? 'YumeMusic' : 'YumeWatch',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _bold))
            ]),
            actions: [
              if (music && !db.spotify)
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
        bottomNavigationBar:
            music ? const SafeArea(top: false, child: MusicBar()) : null,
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
    final c = Theme.of(context).colorScheme;
    final query = watchSearch.text.trim().toLowerCase();
    final resume = db
        .from(db.recent)
        .where((t) => !db.watched.contains(t.ids[db.index(t)]))
        .toList();
    final source = tab == 2 ? db.from(db.saved) : db.clips.values;
    final list = source.where((t) {
      if (tab == 1 && db.tracked(t) == null) return false;
      if (query.isNotEmpty &&
          !('${t.name} ${t.group} ${t.author}'.toLowerCase().contains(query)))
        return false;
      final episodes = t.anime?.$2 ?? 0;
      return lengthFilter == 0 ||
          (lengthFilter == 1
              ? episodes <= 13
              : lengthFilter == 2
                  ? episodes > 13 && episodes <= 26
                  : episodes > 26);
    }).toList();
    if (watchOrder == 'A–Z')
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (watchOrder == 'Newest')
      list.sort((a, b) => b.author.compareTo(a.author));
    if (watchOrder == 'Shortest')
      list.sort((a, b) => (a.anime?.$2 ?? 0).compareTo(b.anime?.$2 ?? 0));
    void reset() {
      shown = 24;
    }

    Widget saveButton(ClipItem t) {
      final saved = db.saved.contains(t.id);
      return IconButton(
          tooltip: saved ? 'Remove bookmark' : 'Save for later',
          onPressed: () => db.toggle(t.id),
          icon: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded));
    }

    Widget trackButton(ClipItem t) {
      final added = db.tracked(t) != null;
      return IconButton.filled(
          tooltip: added ? 'Edit progress' : 'Add to My List',
          style: IconButton.styleFrom(
              backgroundColor: const Color(0xd9101422),
              foregroundColor: Colors.white,
              minimumSize: const Size(32, 32),
              padding: const EdgeInsets.all(6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: () => db.manage(context, t),
          icon:
              Icon(added ? Icons.check_rounded : Icons.add_rounded, size: 20));
    }

    void play(ClipItem t) {
      FocusScope.of(context).unfocus();
      _open(context, db, t);
    }

    return [
      ExpandingSearch(
        controller: watchSearch,
        hint: 'Search anime',
        onChanged: (_) => watchDelay.schedule(() => setState(reset)),
        onClear: () {
          watchDelay.cancel();
          setState(reset);
        },
        onSubmit: () {
          watchDelay.cancel();
          setState(reset);
        },
        leading: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: c.surfaceContainerHighest.withAlpha(165),
                borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              for (final (i, label)
                  in ['Discover', 'Tracking', 'Saved'].indexed)
                Expanded(
                    child: Semantics(
                        selected: i == tab,
                        button: true,
                        child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => setState(() {
                                  tab = i;
                                  watchDelay.cancel();
                                  watchSearch.clear();
                                  lengthFilter = 0;
                                  reset();
                                  FocusScope.of(context).unfocus();
                                }),
                            child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 11, horizontal: 3),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                    color: tab == i
                                        ? c.surface
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(13),
                                    boxShadow: tab == i
                                        ? const [
                                            BoxShadow(
                                                color: Color(0x11000000),
                                                blurRadius: 6,
                                                offset: Offset(0, 2))
                                          ]
                                        : null),
                                child: FittedBox(
                                    child: Text(label,
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: tab == i
                                                ? c.primary
                                                : c.onSurfaceVariant)))))))
            ])),
      ),
      if (tab == 0 && resume.isNotEmpty && query.isEmpty) ...[
        _title('Continue watching'),
        SizedBox(
            height: 112,
            child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: resume.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final t = resume[i], id = t.ids[db.index(t)];
                  final duration = db.lengths[id] ?? 0;
                  return SizedBox(
                      width:
                          math.min(MediaQuery.sizeOf(context).width - 46, 330),
                      child: Material(
                          color: c.surfaceContainer,
                          borderRadius: BorderRadius.circular(18),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                              onTap: () => play(t),
                              child: Row(children: [
                                Padding(
                                    padding: const EdgeInsets.all(8),
                                    child:
                                        _art(t.cover, width: 68, height: 96)),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                      Text(t.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15)),
                                      const SizedBox(height: 5),
                                      Text(episodeLabel(t, db.index(t)),
                                          style: _light,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      if (duration > 0) ...[
                                        _small,
                                        LinearProgressIndicator(
                                            value: ((db.progress[id] ?? 0) /
                                                    duration)
                                                .clamp(0.0, 1.0),
                                            borderRadius:
                                                BorderRadius.circular(5))
                                      ]
                                    ])),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                    child: Icon(Icons.play_circle_fill_rounded,
                                        size: 36, color: c.primary))
                              ]))));
                }))
      ],
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
            child: Text(
                query.isNotEmpty
                    ? 'Results'
                    : ['Anime library', 'In My List', 'Saved anime'][tab],
                style: _bold)),
        PopupMenuButton<String>(
            tooltip: 'Sort anime',
            initialValue: watchOrder,
            onSelected: (v) => setState(() {
                  watchOrder = v;
                  reset();
                }),
            icon: const Icon(Icons.sort_rounded),
            itemBuilder: (_) => [
                  for (final s in ['Default', 'Newest', 'A–Z', 'Shortest'])
                    PopupMenuItem(value: s, child: Text(s))
                ]),
        IconButton(
            tooltip: watchRows ? 'Grid view' : 'List view',
            icon: Icon(
                watchRows ? Icons.grid_view_rounded : Icons.view_list_rounded),
            onPressed: () => setState(() => watchRows = !watchRows))
      ]),
      SizedBox(
          height: 42,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final (i, name)
                in ['All', '1–13 eps', '14–26 eps', '27+ eps'].indexed)
              Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      showCheckmark: false,
                      selected: lengthFilter == i,
                      onSelected: (_) => setState(() {
                            lengthFilter = i;
                            reset();
                          }),
                      label: Text(name, style: const TextStyle(fontSize: 12))))
          ])),
      const SizedBox(height: 9),
      Text(
          '${list.length} titles${watchOrder == "Default" ? "" : "  ·  $watchOrder"}',
          style: TextStyle(color: c.onSurfaceVariant, fontSize: 12)),
      const SizedBox(height: 12),
      if (list.isEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 18),
            child: Column(children: [
              Icon(Icons.video_library_outlined, size: 36, color: c.primary),
              _small,
              Text(
                  query.isNotEmpty || lengthFilter != 0
                      ? 'No matching titles.'
                      : tab == 1
                          ? 'Use + on any anime to track it here.'
                          : 'Hold a poster to save it here.',
                  textAlign: TextAlign.center),
              TextButton(
                  onPressed: () => setState(() {
                        watchDelay.cancel();
                        watchSearch.clear();
                        lengthFilter = 0;
                        tab = 0;
                        reset();
                      }),
                  child: const Text('Browse all anime'))
            ]))
      else if (watchRows) ...[
        for (final t in list.take(shown))
          ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 5),
              onTap: () => play(t),
              leading: _art(t.cover, width: 46, height: 62),
              title: Text(t.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
              subtitle: Text(t.author, style: const TextStyle(fontSize: 11)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                saveButton(t),
                if (db.tracking != null) trackButton(t)
              ]))
      ] else
        LayoutBuilder(builder: (_, box) {
          final columns = (box.maxWidth / 108).floor().clamp(2, 5);
          final width = (box.maxWidth - (columns - 1) * 11) / columns;
          return GridView.builder(
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: math.min(shown, list.length),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 11,
                  mainAxisSpacing: 14,
                  mainAxisExtent: width * 1.39 + 66),
              itemBuilder: (_, i) {
                final t = list[i];
                final saved = db.saved.contains(t.id);
                return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => play(t),
                    onLongPress: () {
                      db.toggle(t.id);
                      _message(context,
                          saved ? 'Bookmark removed' : 'Saved for later');
                    },
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                              height: width * 1.39,
                              child: Stack(fit: StackFit.expand, children: [
                                _art(t.cover),
                                if (db.tracking != null)
                                  Positioned(
                                      right: 5, top: 5, child: trackButton(t)),
                                if (saved)
                                  const Positioned(
                                      left: 6,
                                      top: 6,
                                      child: Icon(Icons.bookmark_rounded,
                                          color: Colors.white,
                                          shadows: [Shadow(blurRadius: 6)])),
                                Positioned(
                                    bottom: 6,
                                    left: 6,
                                    child: DecoratedBox(
                                        decoration: BoxDecoration(
                                            color: const Color(0xd6101422),
                                            borderRadius:
                                                BorderRadius.circular(7)),
                                        child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 3),
                                            child: Text(
                                                '${t.anime?.$2 ?? 1} EP',
                                                style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white)))))
                              ])),
                          const SizedBox(height: 7),
                          Flexible(
                              child: Text(t.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                      fontSize: 13))),
                          Text(t.author.split(' · ').first,
                              style: TextStyle(
                                  color: c.onSurfaceVariant, fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis)
                        ]));
              });
        }),
      if (list.length > shown)
        OutlinedButton(
            onPressed: () => setState(() => shown += 24),
            child: const Text('Show more anime')),
      _gap,
      const Text(
          'Catalog · Anime Offline Database by manami-project · ODbL 1.0 / DbCL 1.0',
          style: _light),
    ];
  }

  List<Widget> musicBody() {
    final c = Theme.of(context).colorScheme;
    final ink = c.primary;
    final player = Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Container(
            decoration: BoxDecoration(
                color: c.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18)),
            padding: const EdgeInsets.all(4),
            child: Row(children: [
              for (final source in ['Spotify', 'YouTube'])
                Expanded(child: Builder(builder: (context) {
                  final selected = db.spotify == (source == 'Spotify');
                  return Semantics(
                      selected: selected,
                      button: true,
                      child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (selected) return;
                            setState(() => db.spotify = source == 'Spotify');
                            db.prefs.setBool('${db.key}.spotify', db.spotify);
                            if (!db.spotify) unawaited(db.refresh());
                          },
                          child: AnimatedContainer(
                              duration: const Duration(milliseconds: 210),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                  color:
                                      selected ? c.surface : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: selected
                                      ? [
                                          BoxShadow(
                                              color: Colors.black.withAlpha(12),
                                              blurRadius: 7,
                                              offset: const Offset(0, 2))
                                        ]
                                      : null),
                              child: Text(source,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? ink
                                          : c.onSurfaceVariant)))));
                }))
            ])));
    final phone = Material(
        color: c.surfaceContainerHigh,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
            leading: Icon(Icons.library_music_outlined, color: ink),
            title: const Text('Play from phone'),
            subtitle: const Text('Keep listening across tabs'),
            trailing: const Icon(Icons.add),
            onTap: () => musicDeck.pick(context, _stopPlayer)));
    if (db.spotify)
      return [
        player,
        ExpandingSearch(
            controller: songSearch,
            hint: 'Search on Spotify',
            maxLength: 160,
            leading: _title('Spotify'),
            onSubmit: () => spotifySearch(songSearch.text),
            onClear: () {}),
        const SizedBox(height: 14),
        Material(
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(24),
            color: const Color(0xff161626),
            child: InkWell(
                onTap: () => spotifySearch('anime night drive playlist'),
                child: Stack(children: [
                  Positioned.fill(
                      child: Image.asset(_music, fit: BoxFit.cover)),
                  const Positioned.fill(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                    Color(0xed0d1121),
                    Color(0x230d1121)
                  ])))),
                  const Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Icon(Icons.graphic_eq_rounded,
                                  color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Expanded(
                                  child: Text('YUME STATION',
                                      style: TextStyle(
                                          fontSize: 11,
                                          letterSpacing: 2,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700)))
                            ]),
                            SizedBox(height: 32),
                            Text('Night drive',
                                style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -.8,
                                    color: Colors.white)),
                            SizedBox(height: 4),
                            Row(children: [
                              Expanded(
                                  child: Text('Find anime mixes on Spotify',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 13))),
                              Icon(Icons.north_east,
                                  color: Colors.white, size: 20)
                            ])
                          ]))
                ]))),
        _title('Quick searches'),
        for (final pick in [
          (Icons.bolt_rounded, 'Anime openings', 'Anime opening songs'),
          (Icons.favorite_outline, 'K-pop hits', 'K-pop hits'),
          (Icons.piano_outlined, 'Piano & soundtracks', 'Anime piano OST'),
          (Icons.nightlight_outlined, 'Late night', 'Korean R&B chill')
        ])
          Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Material(
                  clipBehavior: Clip.antiAlias,
                  color: c.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                      leading: Icon(pick.$1, color: ink),
                      title: Text(pick.$2,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: const Icon(Icons.north_east, size: 17),
                      onTap: () => spotifySearch(pick.$3)))),
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 5),
            child: Text(
                'Choose a song in Spotify, then return here. Spotify handles playback and lock-screen controls. Links may open in your browser.',
                style: TextStyle(
                    fontSize: 12, height: 1.45, color: c.onSurfaceVariant))),
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) phone
      ];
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
      player,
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
      _gap,
      Row(children: [
        for (final entry in _genreCounts.entries) ...[
          if (entry.key == 'K-pop') const SizedBox(width: 12),
          Expanded(
              child: Material(
                  color: entry.key == 'Anime'
                      ? Theme.of(context).colorScheme.primaryContainer
                      : Theme.of(context).colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => _Search(db, genre: entry.key))),
                      child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: DefaultTextStyle(
                              style: TextStyle(
                                  color: entry.key == 'Anime'
                                      ? Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer
                                      : Theme.of(context)
                                          .colorScheme
                                          .onTertiaryContainer),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text(entry.key, style: _bold)),
                                      const Text('\u2197', style: _bold)
                                    ]),
                                    _small,
                                    Text('${entry.value} videos', style: _light)
                                  ]))))))
        ]
      ]),
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) phone,
      _title('Pick a mood'),
      Wrap(spacing: 7, runSpacing: 5, children: [
        for (final (i, s) in _moods.indexed)
          ChoiceChip(
              label: Text(s),
              showCheckmark: false,
              selected: mood == i,
              onSelected: (_) => setState(() => mood = i))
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
      for (final t in db.clips.values.where((v) => !mix.contains(v)).take(10))
        _Track(db, t)
    ];
  }
}

class _Cover extends StatelessWidget {
  final String art, title, caption;

  final VoidCallback play;
  const _Cover(
      {required this.art,
      required this.title,
      required this.caption,
      required this.play});
  @override
  Widget build(BuildContext context) {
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
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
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
                            Text(caption,
                                style: const TextStyle(color: Colors.white)),
                            Text(title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                            _small,
                            IconButton.filled(
                                tooltip: 'Play mix',
                                onPressed: play,
                                icon: const Icon(Icons.play_arrow),
                                iconSize: 30)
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
            _art(t.cover.isEmpty ? t.id : t.cover,
                width: db.music ? 60 : 96, height: 60),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(t.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                      t.detail.isEmpty
                          ? t.author
                          : '${t.author} \u00b7 ${t.detail}',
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
  final String? genre;
  const _Search(this.db, {this.playlist, this.genre});
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final input = TextEditingController();
  final delay = SearchDelay();
  @override
  void dispose() {
    input.dispose();
    delay.cancel();
    super.dispose();
  }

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
          title: ExpandingSearch(
              controller: input,
              openOnArrival: widget.genre == null,
              leading: Text(widget.genre ?? (db.music ? 'Music' : 'Anime'),
                  overflow: TextOverflow.ellipsis),
              hint: widget.genre != null
                  ? 'Search ${widget.genre}'
                  : db.music
                      ? 'Search or paste YouTube link'
                      : 'Search anime',
              onChanged: (v) =>
                  delay.schedule(() => setState(() => query = v.trim())),
              onClear: () {
                delay.cancel();
                setState(() => query = '');
              },
              onSubmit: () {
                delay.cancel();
                setState(() => query = input.text.trim());
                lookup();
              })),
      body: AnimatedBuilder(
          animation: db,
          builder: (_, __) {
            final genre = widget.genre;
            final words = query.toLowerCase().split(RegExp(r'\s+'));
            final rows = db.clips.values.where((t) {
              if (genre != null && genre != t.group) return false;
              if (query.isEmpty) return true;
              final text =
                  '${t.name} ${t.author} ${t.group} ${t.detail} ${t.id}'
                      .toLowerCase()
                      .replaceAll('k-pop', 'kpop');
              return words.every(
                  (word) => text.contains(word.replaceAll('k-pop', 'kpop')));
            }).toList();
            return ListView.builder(
                key: ValueKey(query),
                padding: const EdgeInsets.all(16),
                itemCount:
                    1 + (db.music ? rows.length : math.min(rows.length, 60)),
                itemBuilder: (context, index) {
                  if (index == 0)
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (busy)
                            const LinearProgressIndicator()
                          else if (db.music && query.startsWith('http'))
                            FilledButton(
                                onPressed: lookup,
                                child: const Text('Open YouTube link')),
                          _title(widget.playlist ?? genre ?? 'Station catalog',
                              action: db.music
                                  ? IconButton(
                                      tooltip: 'Catalog credits',
                                      icon: const Icon(Icons.info_outline),
                                      onPressed: () => showDialog<void>(
                                          context: context,
                                          builder: (context) => const AlertDialog(
                                              title: Text('Catalog credits'),
                                              content: SingleChildScrollView(
                                                  child: SelectableText(
                                                      'YouTube playback varies by region and channel.\n\nAnime themes adapted from nonlooped (titles and artist names edited)\nhttps://github.com/nonlooped/anime-op-ed-dataset\nCC BY 4.0\nhttps://creativecommons.org/licenses/by/4.0/\n\nK-pop release data\nhttps://github.com/mjgarciamoran/kpop_release_database')))))
                                  : null),
                          if (db.music)
                            Row(children: [
                              Expanded(
                                  child: Text(
                                      '${rows.length} videos \u00b7 YouTube',
                                      style: _light)),
                              if (genre != null && rows.isNotEmpty)
                                TextButton.icon(
                                    onPressed: () {
                                      final mix = rows.toList()..shuffle();
                                      _open(context, db, mix.first,
                                          mix: mix
                                              .take(20)
                                              .map((t) => t.id)
                                              .toList());
                                    },
                                    icon: const Icon(Icons.shuffle),
                                    label: const Text('Shuffle'))
                            ]),
                          if (rows.isEmpty)
                            const Text('No matches in this catalog.')
                        ]);
                  final t = rows[index - 1];
                  return _Track(db, t,
                      play: () => pick(t),
                      trailing: widget.playlist == null
                          ? null
                          : IconButton(
                              onPressed: () => pick(t),
                              icon: const Icon(Icons.add)));
                });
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
      playing = false;
      progress = 0;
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
      if (db.music) {
        final nextProgress = len > 0 ? (pos / len).clamp(0.0, 1.0) : 0.0;
        final active = state == 1 || state == 3;
        if (playing != active || progress != nextProgress)
          setState(() {
            playing = active;
            progress = nextProgress;
          });
      }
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

  bool mini = false, tucked = false;
  bool playing = false;
  double progress = 0;
  // Keep the platform view mounted. A tab transition never sends a media command.
  Future<void> onTabLeave() async {
    if (mounted && db.music && !mini) setState(() => mini = true);
  }

  void browse() {
    setState(() => mini = true);
    final route = _stationRoute;
    final nav = route?.navigator;
    if (route == null || nav == null || !route.isActive) return;
    nav.popUntil((r) => r == route || r.isFirst);
    if (route.isCurrent && nav.canPop()) nav.pop();
  }

  Future<void> toggleMusic() async {
    if (tucked) {
      await reveal();
    }
    if (!mounted) return;
    if (failed) {
      change(t, 0);
      return;
    }
    await signal('toggleMusic');
    final c = channel;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (mounted && c != null && channel == c) await poll(c);
  }

  Future<void> tuck() async {
    await signal('pause');
    if (mounted)
      setState(() {
        mini = true;
        tucked = true;
      });
  }

  Future<void> reveal() async {
    setState(() => tucked = false);
    await signal('resume');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!tucked) super.didChangeAppLifecycleState(state);
  }

  Offset? offset;
  Widget floating(Widget player) {
    final padding = MediaQuery.paddingOf(context);
    final bounds = MediaQuery.sizeOf(context);
    final small = mini || bounds.height < 450;
    final dockBottom = padding.bottom + 74;
    final room = bounds.height - padding.top - dockBottom - 60;
    final width = small ? math.min(200.0, bounds.width) : bounds.width;
    final height = small ? 236.0 : bounds.height - padding.vertical;
    final pos = offset ??
        Offset(bounds.width - width - 10,
            bounds.height - height - dockBottom - 62);
    final x = small ? pos.dx.clamp(0.0, bounds.width - width).toDouble() : 0.0;
    final y = small
        ? pos.dy
            .clamp(
                padding.top,
                math.max(
                    padding.top,
                    bounds.height -
                        height -
                        (room >= height ? dockBottom + 60 : padding.bottom)))
            .toDouble()
        : padding.top;
    return Stack(children: [
      Positioned(
          left: x,
          top: y,
          width: width,
          height: height,
          child: Offstage(
              offstage: tucked,
              child: Material(
                  elevation: 9,
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(small ? 16 : 0),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanUpdate: (d) {
                          if (small)
                            setState(() => offset = Offset(x, y) + d.delta);
                        },
                        child: SizedBox(
                            height: small ? 36 : 48,
                            child: Row(children: [
                              IconButton(
                                  tooltip: small ? 'Expand' : 'Minimize',
                                  onPressed: () => setState(() => mini = !mini),
                                  icon: Icon(small
                                      ? Icons.open_in_full
                                      : Icons.keyboard_arrow_down)),
                              if (small)
                                const Expanded(
                                    child: Icon(Icons.drag_indicator, size: 18))
                              else
                                Expanded(
                                    child: Text('Now playing',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold))),
                              if (!small)
                                TextButton.icon(
                                    onPressed: browse,
                                    icon: const Icon(Icons.home_outlined,
                                        size: 18),
                                    label: const Text('Tabs')),
                              IconButton(
                                  tooltip: 'Pause and hide',
                                  icon: const Icon(
                                      Icons.visibility_off_outlined,
                                      size: 18),
                                  onPressed: tuck),
                              IconButton(
                                  tooltip: 'Stop music',
                                  onPressed: _stopPlayer,
                                  icon: const Icon(Icons.close))
                            ]))),
                    SizedBox(
                        height: small
                            ? 200
                            : math.max(
                                200.0, math.min(height * .38, width * 9 / 16)),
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
                                          Expanded(
                                              child:
                                                  Text(t.name, style: _bold)),
                                          IconButton(
                                              onPressed: () => db.toggle(t.id),
                                              icon: Icon(db.saved.contains(t.id)
                                                  ? Icons.favorite
                                                  : Icons.favorite_border))
                                        ]),
                                        Text('${t.author} · YouTube',
                                            style: _light),
                                        _gap,
                                        if (failed)
                                          TextButton(
                                              onPressed: () => change(t, 0),
                                              child: const Text(
                                                  'Playback unavailable · Retry')),
                                        ...musicPanel()
                                      ])))
                  ])))),
      if (small && (room >= height || tucked))
        Positioned(
            left: 8,
            right: 8,
            bottom: dockBottom,
            child: Material(
                elevation: 4,
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    IconButton(
                        tooltip: tucked ? 'Show music player' : 'Open player',
                        onPressed: tucked
                            ? reveal
                            : () => setState(() => mini = false),
                        icon: Icon(tucked
                            ? Icons.headphones_rounded
                            : Icons.keyboard_arrow_up)),
                    Expanded(
                        child: InkWell(
                            onTap: tucked
                                ? reveal
                                : () => setState(() => mini = false),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14)),
                                  Text(
                                      tucked
                                          ? 'Paused'
                                          : failed
                                              ? 'Unavailable'
                                              : t.author,
                                      style: const TextStyle(fontSize: 12),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)
                                ]))),
                    IconButton(
                        tooltip:
                            playing && !tucked ? 'Pause song' : 'Play song',
                        onPressed: toggleMusic,
                        icon: Icon(playing && !tucked
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded)),
                    if (!tucked && db.queue.isNotEmpty)
                      IconButton(
                          tooltip: 'Next song',
                          onPressed: () {
                            if (db.queue.isNotEmpty)
                              change(db.clips[db.queue.first]!, 0);
                          },
                          icon: const Icon(Icons.skip_next_rounded)),
                    IconButton(
                        tooltip: 'Close bar',
                        onPressed: _stopPlayer,
                        icon: const Icon(Icons.close, size: 19))
                  ]),
                  LinearProgressIndicator(value: progress, minHeight: 2)
                ])))
    ]);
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
