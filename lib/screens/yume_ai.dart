import '../services/watch_catalog.dart';
import '../services/gemini_chat.dart';
import '../services/cloud_auth.dart';

import '../services/yume_answers.dart';

import '../services/ongoing.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/catalog.dart';
import '../services/music_catalog.dart';
import 'station_media.dart' show WatchTracking;
import 'title_editor.dart' show Poster;

const moods = {
  'Comedy': 'funny happy laugh comedy silly light comedy हासो रमाइलो ramailo',
  'Romance': 'love romance romantic dating sweet relationship maya माया',
  'Action': 'action fight battle intense adventure ninja war dark power',
  'Fantasy': 'fantasy magic world demon powers supernatural isekai',
  'Slice of Life':
      'comfort cozy cosy gentle school healing relaxing peaceful calm chill',
  'Mystery': 'thriller mystery detective crime murder secrets suspense',
  'Drama': 'emotional sad drama tears family grief दुख dukha',
};
Set<String> _words(String text) => text
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{M}\d]+', unicode: true))
    .where((w) =>
        w.length >= 3 &&
        !const {
          'the',
          'and',
          'that',
          'when',
          'with',
          'for',
          'from',
          'his',
          'her',
          'are',
          'who',
          'their',
          'this',
          'has',
          'but',
          'one',
          'new',
          'they',
          'you',
          'can',
          'into',
          'what',
          'watch',
          'some',
          'recommend',
          'anime',
          'manga',
          'manhwa',
          'like',
          'suggest'
        }.contains(w))
    .toSet();
String? moodFor(String q) {
  final tokens = _words(q);
  return moods.keys
      .where((m) => tokens.intersection(_words(moods[m]!)).isNotEmpty)
      .firstOrNull;
}

// Cosine similarity of TF-IDF features. Weights are fitted to the current catalog.
List<TitleInfo> rankTitles(
    List<TitleInfo> titles, String query, List<Entry> mine) {
  final docs = [for (final t in titles) _words('${t.name} ${t.summary}')];
  final target = <String, double>{};
  void add(String s, double weight) {
    for (final w in _words(s)) {
      target[w] = (target[w] ?? 0) + weight;
    }
  }

  add(query, 4);
  final mood = moodFor(query);
  if (mood != null) add(moods[mood]!, 2);
  for (final e in mine.where((e) => e.favorite || e.score >= 8).take(25)) {
    add(e.title.summary, 1);
  }
  final df = <String, int>{};
  for (final d in docs) {
    for (final w in d) {
      df[w] = (df[w] ?? 0) + 1;
    }
  }
  final scores = <int, double>{};
  final seen = mine.map((e) => e.title.id).toSet();
  for (int i = 0; i < docs.length; i++) {
    if (seen.contains(titles[i].id)) continue;
    double dot = 0, norm = 0;
    for (final w in docs[i]) {
      final weight = 1 + math.log((docs.length + 1) / (df[w]! + 1));
      norm += weight * weight;
      dot += (target[w] ?? 0) * weight * weight;
    }
    scores[i] = dot / math.sqrt(1 + norm) + .001 / (i + 1);
  }
  final order = scores.keys.toList()
    ..sort((i, j) => scores[j]!.compareTo(scores[i]!));
  return [for (final i in order.take(4)) titles[i]];
}

class YumeAI extends StatefulWidget {
  final String owner;
  final WatchTracking? tracking;
  const YumeAI(this.owner, this.tracking, {super.key});
  @override
  State<YumeAI> createState() => _AIState();
}

class _AIState extends State<YumeAI> {
  final input = TextEditingController();
  bool checking = false;
  YumeEndpoint? get endpoint {
    if (!CloudAuth.configured || !widget.owner.startsWith('supabase.'))
      return null;
    try {
      final auth = CloudAuth();
      final session = auth.auth.currentSession;
      if (session == null || session.isExpired || auth.owner != widget.owner)
        return null;
      return YumeEndpoint(CloudAuth.url, CloudAuth.key, session.accessToken);
    } catch (_) {
      return null;
    }
  }

  Future<void> connect() async {
    final target = endpoint;
    if (target == null || checking || busy) return;
    setState(() => checking = true);
    final ok = await target.ready(client);
    if (!mounted) return;
    setState(() {
      checking = false;
      if (!busy && ok && endpoint != null) {
        cloud = true;
        use = false;
      }
    });
  }

  bool cloud = false;
  http.Client? streamClient;

  Future<void> generate(String question, int ticket) async {
    final connection = http.Client();
    streamClient = connection;
    final reply = <String, dynamic>{
      'a': '',
      'cloud': true,
      'withList': use,
      'titles': []
    };
    messages.last['cloud'] = true;
    liveReply.value = "";
    messages.add(reply);
    try {
      final body = chatBody(question, messages.sublist(0, messages.length - 2),
          use ? widget.tracking?.entries() ?? <Entry>[] : null);
      final target = endpoint;
      if (target == null)
        throw const ChatFailure('Sign in again to use online chat.');
      final buffer = StringBuffer();
      bool scheduled = false;
      void flush() {
        scheduled = false;
        if (!mounted || serial != ticket || streamClient != connection) return;
        final follow = !scroll.hasClients || scroll.position.extentAfter < 90;
        reply['a'] = buffer.toString();
        liveReply.value = reply['a'];
        if (follow) bottom();
      }

      await for (final chunk in geminiChat(connection, target, body)) {
        if (!mounted || serial != ticket || streamClient != connection) return;
        buffer.write(chunk);
        if (!scheduled) {
          scheduled = true;
          WidgetsBinding.instance.scheduleFrameCallback((_) {
            if (scheduled) flush();
          });
        }
      }
      if (scheduled) flush();
    } catch (e) {
      if (!mounted || serial != ticket) return;
      reply['cloud'] = false;
      reply['a'] = streamClient == null
          ? 'Response stopped.'
          : e is ChatFailure
              ? e.message
              : 'Couldn’t reach the online assistant. Check your connection and try again.';
    } finally {
      connection.close();
      if (mounted && serial == ticket) {
        streamClient = null;
        setState(() {
          busy = false;
          if (messages.length > 40)
            messages.removeRange(0, messages.length - 40);
        });
        save();
      }
    }
  }

  final liveReply = ValueNotifier<String>('');
  final scroll = ScrollController();
  final client = http.Client();
  final messages = <Map>[];
  bool use = false, busy = false, loaded = false;
  int serial = 0;
  String get key => 'assistant.v1.${widget.owner}';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(key);
      if (mounted && raw != null)
        messages.addAll((jsonDecode(raw) as List).cast<Map>());
    } catch (_) {}
    if (mounted) {
      setState(() => loaded = true);
      connect();
      bottom();
    }
  }

  bool bottomPending = false;
  void bottom() {
    if (bottomPending) return;
    bottomPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bottomPending = false;
      if (mounted && scroll.hasClients)
        scroll.jumpTo(scroll.position.maxScrollExtent);
    });
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, jsonEncode(messages));
  }

  @override
  void dispose() {
    streamClient?.close();
    client.close();
    input.dispose();
    liveReply.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> ask(String value) async {
    final q = value.trim();
    if (q.isEmpty || !loaded || busy || checking) return;
    final ticket = ++serial;
    input.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      messages.add({'q': q});
    });
    bottom();
    if (cloud) {
      await generate(q, ticket);
      return;
    }
    var prompt = q
        .toLowerCase()
        .replaceFirst(RegExp(r'^(hi|hey|hello)[, !]+(?=\w)'), '')
        .replaceAll(RegExp(r'[?!.]+$'), '')
        .trim();
    final previous = messages.reversed.where((m) => m['a'] != null).firstOrNull;
    final priorTitles = <TitleInfo>[
      if (previous?['publicTitle'] == true)
        for (final row in previous?['titles'] ?? []) TitleInfo.fromMap(row)
    ];
    final ordinal =
        RegExp(r'\b(first|second|third|fourth)(?: one| pick| title)?\b')
            .firstMatch(prompt);
    final index = ordinal == null
        ? 0
        : ['first', 'second', 'third', 'fourth'].indexOf(ordinal[1]!);
    final subject = priorTitles.elementAtOrNull(index);
    final more = RegExp(
            r'^(more|more picks|something else|another|show me more|more like these)$')
        .hasMatch(prompt);
    final similar =
        RegExp(r'^(more like (it|this|that)|similar titles|similar anime)$')
            .hasMatch(prompt);
    if (more && previous?['request'] != null) prompt = previous!['request'];
    String? request;
    final seedName =
        RegExp(r'(?:like|similar to)\s+(.+)$').firstMatch(prompt)?[1];
    final reference = similar
        ? subject
        : seedName == null
            ? null
            : animeMatches(seedName)
                .where((v) => v.name.toLowerCase() == seedName)
                .firstOrNull;
    final knownSeed = reference != null && noteFor(reference) != null;
    if (similar && !knownSeed && subject != null)
      prompt = 'like ${subject.name.toLowerCase()}';
    final mine = use ? widget.tracking?.entries() ?? <Entry>[] : <Entry>[];
    String reply;
    bool publicTitle = false;
    List<TitleInfo> picks = [];
    try {
      if ((ordinal != null &&
              priorTitles.isNotEmpty &&
              RegExp(r'(one|pick|title|about|characters|episodes)')
                  .hasMatch(prompt)) ||
          RegExp(r'^(tell me more|more details|how many episodes|how many chapters|what is it about|what about it|what about the cast|is it good|why this one|plot|summary|characters|cast|episodes|chapters|rating|genres|status)$')
              .hasMatch(prompt)) {
        if (subject == null) {
          reply = 'Which title do you mean? Try “Tell me about Naruto”.';
        } else {
          final count = RegExp('episode|chapter').hasMatch(prompt);
          final note = noteFor(subject);
          if (count &&
              subject.total != null &&
              !subject.game &&
              !subject.film) {
            reply =
                '${subject.name} has ${subject.total} ${subject.book ? "chapters" : "episodes"} in this entry.';
            picks = [subject];
          } else if (note != null &&
              !RegExp('character|cast|rating|genre|status').hasMatch(prompt)) {
            reply = note;
            picks = [subject];
          } else {
            final answer = await facts(
                RegExp('character|cast').hasMatch(prompt)
                    ? 'characters'
                    : count
                        ? 'episodes'
                        : prompt == 'rating' ||
                                prompt == 'status' ||
                                prompt == 'genres'
                            ? prompt
                            : 'summary',
                client,
                subject);
            reply = answer.text;
            picks = answer.titles;
          }
          publicTitle = true;
        }
      } else if (RegExp(r"\b(my (?:list|stats|progress|favou?rites?|top|highest|library|backlog|watching|reading|ratings?|completed|paused|dropped|anime|manga|manhwa|games?|movies?)|mine|i have|have i|i watched|i read|myself|stats|statistics|continue|resume|unfinished|backlog|favou?rites?|highest rated|progress|completed|paused|dropped|closest to finishing|finish next|where did i leave off)\b")
              .hasMatch(prompt) &&
          !RegExp('recommend|suggest|similar').hasMatch(prompt)) {
        if (!use) {
          reply =
              'Turn on Use My List to see your progress. Library analysis runs on this device.';
        } else {
          final answer = libraryAnswer(prompt, mine);
          final finish =
              RegExp('closest to finishing|finish next').hasMatch(prompt);
          reply = finish ? nextStep(mine) : answer.text;
          picks = finish ? [] : answer.titles;
        }
      } else if (RegExp(r'^(hi|hey|hello|help|namaste|what can you do)\b')
          .hasMatch(prompt)) {
        reply = 'Try one of these\n\n'
            '- Tell me about Naruto\n'
            '- Rank my favorites\n'
            '- Suggest a K-pop playlist';
      } else if (prompt.startsWith('who is ') && !prompt.contains(' in ')) {
        reply = await characterBio(
            prompt.substring(7).replaceAll('?', '').trim(), client);
      } else if (prompt.contains('watch order') ||
          prompt.contains('release order')) {
        final topic = prompt
            .replaceAll(
                RegExp(
                    r'(?:what is the |show me |the )?(?:watch|release) order(?: for| of)?|\?'),
                '')
            .trim();
        final series = animeMatches(topic)
            .where((t) => t.name.toLowerCase().contains(topic))
            .take(15)
            .toList();
        reply = series.isEmpty
            ? 'Try a series name followed by \u201cwatch order\u201d.'
            : 'Matching anime by release year \u00b7 YumeWatch\n\n' +
                series.map((t) => '${t.year}  ${t.name}').join('\n') +
                '\n\nThis catalog may omit films and specials.';
        picks = series.take(3).toList();
        publicTitle = true;
      } else if ((more && previous?['request'] == null && !similar) ||
          similar && subject == null) {
        reply =
            'Give me a title or mood to start with. Try “Short mystery anime”.';
      } else if ((requestedKind(prompt) ?? 'Anime') == 'Anime' &&
          (knownSeed ||
              (RegExp(r'\b(anime|recommend|suggest|watch|picks|weekend)\b')
                      .hasMatch(prompt) &&
                  !RegExp(r'\b(like|similar|order|characters|cast|plot|who|tell me about|how many|playlist|music|songs|find|what is)\b')
                      .hasMatch(prompt) &&
                  (moodFor(prompt) != null ||
                      episodeLimit(prompt) != null ||
                      RegExp('recommend|suggest|what should i watch')
                          .hasMatch(prompt))))) {
        final cap = episodeLimit(prompt);
        final mood = knownSeed ? null : moodFor(prompt);
        request = knownSeed ? 'like ${reference.name.toLowerCase()}' : prompt;
        final skip = {
          for (final e in mine) e.title.id,
          if (more)
            for (final m in messages)
              if (m['request'] == request)
                for (final row in m['titles'] ?? []) TitleInfo.fromMap(row).id
        };
        picks = stationPicks(mood, cap, skip, seed: reference);
        publicTitle = true;
        reply = picks.isEmpty
            ? 'I’m out of matching station picks. Try another mood or a longer series.'
            : [
                if (knownSeed)
                  'If you liked ${reference.name}, start here.'
                else if (more)
                  'Here are a few more options.'
                else
                  'I’d start with ${picks.first.name}.',
                if (cap != null) 'I kept each pick to $cap episodes or fewer.',
                if (use && mine.isNotEmpty) 'I skipped titles in My List.'
              ].join(' ');
      } else if (RegExp(r'\b(characters?|cast|summary|summari[sz]e|episodes?|chapters?|release date|plot|details?|rating|status|genres?)\b|^(who (is|are)|what is|tell me about|when did|explain|when was|find )')
              .hasMatch(prompt) &&
          !RegExp('recommend|suggest|playlist|similar to|like ').hasMatch(prompt)) {
        final prior = messages.reversed
            .where((m) =>
                m['publicTitle'] == true && (m['titles'] as List).isNotEmpty)
            .firstOrNull;
        final answer = await facts(prompt, client,
            prior == null ? null : TitleInfo.fromMap(prior['titles'][0]));
        reply = answer.text;
        picks = answer.titles;
        publicTitle = true;
      } else if (RegExp('music|k-?pop|song|playlist|soundtrack').hasMatch(prompt)) {
        final k = RegExp('k-?pop|korean').hasMatch(prompt);
        final tokens = _words(prompt)
          ..removeAll({
            'music',
            'songs',
            'song',
            'playlist',
            'kpop',
            'pop',
            'korean',
            'soundtrack'
          });
        final rows = (jsonDecode(musicCatalogJson) as List)
            .where((v) => v[3] == (k ? 'K-pop' : 'Anime'))
            .toList();
        int score(dynamic row) =>
            _words(row.join(' ')).intersection(tokens).length;
        if (tokens.isNotEmpty)
          rows.sort((a, b) => score(b).compareTo(score(a)));
        reply = 'Try these in YumeMusic\n\n' +
            rows.take(5).map((v) => '${v[1]} — ${v[2]}').join('\n');
      } else {
        final localMatches = animeMatches(prompt);
        if (localMatches.any((t) => t.name.toLowerCase() == prompt)) {
          picks = localMatches
              .where((t) => t.name.toLowerCase() == prompt)
              .toList();
          reply = picks
                  .map((t) => '${t.name} · ${t.year} · ${t.total} episodes')
                  .join('\n') +
              '\nYumeWatch catalog';
          publicTitle = true;
        } else if (requestedKind(prompt) == null &&
            moodFor(prompt) == null &&
            !RegExp(r'\b(recommend|suggest|similar|like|read|watch|picks)\b|[\u0900-\u097f]')
                .hasMatch(prompt)) {
          reply = RegExp('yapping|wrong|confused|not what|understand|mean by')
                  .hasMatch(prompt)
              ? 'I missed what you meant. Which part should I explain? You can name a title or ask about a specific pick.'
              : 'I’m not sure what you mean. Are you looking for a title, a recommendation, or help with My List?';
        } else {
          final format = {
            'manhwa': 'Manhwa',
            'webtoon': 'Manhwa',
            'manga': 'Manga',
            'game': 'Games',
            'movie': 'Movies',
            'film': 'Movies',
            'k-drama': 'K-Drama',
            'kdrama': 'K-Drama',
            'tv': 'TV Series',
            'series': 'TV Series',
            'anime': 'Anime',
            'read': 'Manga'
          };
          final kind = requestedKind(prompt) ??
              format.entries
                  .where((e) => prompt.contains(e.key))
                  .firstOrNull
                  ?.value ??
              'Anime';
          final mood = moodFor(prompt);
          request = prompt;
          final seed =
              RegExp(r'(?:similar to|like|जस्तै)\s+(.+)', caseSensitive: false)
                  .firstMatch(prompt)?[1]
                  ?.trim();
          final canGenre = ['Manga', 'Manhwa', 'Anime'].contains(kind);
          Future<List<TitleInfo>> get(String text,
                  {String? genre, int page = 0}) =>
              lookup((kind: kind, query: text, page: page), client,
                  genre: genre);
          String extra = '';
          if (seed != null) {
            final match = await get(seed);
            if (match.isNotEmpty) extra = match.first.summary;
          }
          final list = <TitleInfo>[
            ...await get('', genre: canGenre ? mood : null)
          ];
          if (list.isEmpty && mood != null) list.addAll(await get(''));
          final candidates = list
              .where((t) =>
                  seed == null || t.name.toLowerCase() != seed.toLowerCase())
              .toList();
          publicTitle = true;
          picks = rankTitles(candidates, '$prompt $extra', mine)
              .where((t) =>
                  !more ||
                  !messages.any((m) =>
                      m['request'] == request &&
                      (m['titles'] as List).any((r) => r['id'] == t.id)))
              .take(3)
              .toList();
          reply = picks.isEmpty
              ? 'No fresh matches. Try another format.'
              : [
                  if (RegExp(r'[\u0900-\u097f]').hasMatch(q))
                    'तपाईंका लागि सुझाव'
                  else if (RegExp('ramailo|maya|dukha|malai').hasMatch(prompt))
                    'Tapai ko lagi'
                  else
                    'My picks',
                  kind,
                  if (mood != null) mood,
                  if (extra.isNotEmpty) 'similar to $seed',
                  if (mine.isNotEmpty) 'using My List'
                ].join(' · ');
        }
      }
    } catch (_) {
      reply =
          'The catalog is unavailable right now. My List stats and music suggestions still work offline.';
    }
    if (!mounted || ticket != serial) return;
    setState(() {
      busy = false;
      messages.add({
        'a': reply,
        'publicTitle': publicTitle,
        if (request != null) 'request': request,
        'titles': [for (final p in picks) p.toMap()]
      });
      if (messages.length > 40) messages.removeRange(0, messages.length - 40);
    });
    save();
    bottom();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final last = messages.lastOrNull;
    final hasPicks = last?['request'] != null;
    final titles =
        last?['publicTitle'] == true ? (last?['titles'] as List) : [];
    return Scaffold(
        appBar: AppBar(
            title: Row(children: [
              Image.asset('assets/images/sleeping_fox.png',
                  cacheWidth: 160, width: 40, height: 34),
              const SizedBox(width: 8),
              const Flexible(child: Text('YumeAI'))
            ]),
            actions: [
              IconButton(
                  tooltip: 'Clear chat',
                  onPressed: !loaded || messages.isEmpty
                      ? null
                      : () async {
                          final yes = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                      title: const Text('Clear this chat?'),
                                      actions: [
                                        TextButton(
                                            onPressed: () => Navigator.pop(c),
                                            child: const Text('Cancel')),
                                        FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(c, true),
                                            child: const Text('Clear'))
                                      ]));
                          if (yes == true && mounted) {
                            setState(() {
                              serial++;
                              streamClient?.close();
                              streamClient = null;
                              messages.clear();
                              busy = false;
                            });
                            save();
                          }
                        },
                  icon: const Icon(Icons.delete_outline))
            ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 690),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
                          child: Row(children: [
                            Icon(Icons.auto_awesome_outlined,
                                size: 16, color: c.primary),
                            const SizedBox(width: 7),
                            Expanded(
                                child: Text(
                                    checking
                                        ? 'Connecting…'
                                        : cloud
                                            ? 'Online'
                                            : 'Local',
                                    style: TextStyle(
                                        color: c.onSurfaceVariant,
                                        fontSize: 13))),
                            if (!checking && !cloud && endpoint != null)
                              IconButton(
                                  tooltip: 'Retry online chat',
                                  onPressed: busy ? null : connect,
                                  icon: const Icon(Icons.refresh, size: 18)),
                            Text(cloud ? 'Share My List' : 'Use My List',
                                style: const TextStyle(fontSize: 12)),
                            Switch(
                                value: use,
                                onChanged: busy || checking
                                    ? null
                                    : (value) => setState(() => use = value))
                          ])),
                      Expanded(
                          child: ListView(
                              controller: scroll,
                              padding: const EdgeInsets.all(16),
                              children: [
                            if (messages.isEmpty) ...[
                              const SizedBox(height: 16),
                              Center(
                                  child: Image.asset(
                                      'assets/images/sleeping_fox.png',
                                      cacheWidth: 360,
                                      height: 78)),
                              const SizedBox(height: 16),
                              Text(
                                  cloud
                                      ? 'What’s on your mind?'
                                      : 'What are you into?',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 25,
                                      letterSpacing: -.9)),
                              const SizedBox(height: 9),
                              Text(
                                  cloud
                                      ? 'Yume Station'
                                      : 'Local suggestions and catalog search',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: c.onSurfaceVariant)),
                              const SizedBox(height: 18),
                              for (final item in [
                                (
                                  Icons.nights_stay_outlined,
                                  'Cozy anime under 14 episodes'
                                ),
                                (Icons.route_outlined, 'Naruto watch order'),
                                (Icons.menu_book_outlined, 'Action manhwa'),
                                if (cloud)
                                  (
                                    Icons.landscape_outlined,
                                    'How does Everest Journey work?'
                                  )
                                else
                                  (Icons.headphones_outlined, 'K-pop playlist')
                              ])
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 9),
                                    child: Material(
                                        color: c.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(18),
                                        clipBehavior: Clip.antiAlias,
                                        child: ListTile(
                                            leading:
                                                Icon(item.$1, color: c.primary),
                                            title: Text(item.$2,
                                                style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                            trailing: const Icon(
                                                Icons.north_east,
                                                size: 16),
                                            onTap: () => ask(item.$2)))),
                            ],
                            for (final msg in messages)
                              Align(
                                  alignment: msg['q'] != null
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                      padding: const EdgeInsets.all(14),
                                      margin: const EdgeInsets.only(bottom: 12),
                                      decoration: BoxDecoration(
                                          color: msg['q'] != null
                                              ? c.primaryContainer
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(18)),
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (msg['a'] != null)
                                              Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 7),
                                                  child: Text('YumeAI',
                                                      style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: c.primary))),
                                            if (busy &&
                                                cloud &&
                                                identical(msg, last) &&
                                                msg['a'] != null)
                                              ValueListenableBuilder<String>(
                                                  valueListenable: liveReply,
                                                  builder: (_, text, __) =>
                                                      Text(text,
                                                          style: TextStyle(
                                                              color:
                                                                  c.onSurface)))
                                            else
                                              SelectableText(
                                                  msg['q'] ?? msg['a'],
                                                  style: TextStyle(
                                                      color: msg['q'] != null
                                                          ? c.onPrimaryContainer
                                                          : c.onSurface)),
                                            for (final row
                                                in msg['titles'] ?? [])
                                              suggest(TitleInfo.fromMap(row),
                                                  msg['request'] != null)
                                          ]))),
                            if (busy) const LinearProgressIndicator()
                          ])),
                      if (messages.isNotEmpty && !cloud)
                        SizedBox(
                            height: 48,
                            child: ListView(
                                scrollDirection: Axis.horizontal,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                children: [
                                  for (final text in [
                                    if (hasPicks) 'More picks',
                                    if (titles.isNotEmpty) ...[
                                      if (titles.length > 1)
                                        'Tell me about the second one',
                                      'Characters',
                                      'Summary',
                                      if (titles.first['kind'] == 'Anime')
                                        'More like this'
                                    ],
                                    if (use) 'What should I finish next?',
                                    'Short mystery anime',
                                    'Romance manga',
                                    'K-pop playlist',
                                    'My list stats'
                                  ])
                                    Padding(
                                        padding:
                                            const EdgeInsets.only(right: 7),
                                        child: ActionChip(
                                            label: Text(text),
                                            onPressed:
                                                busy ? null : () => ask(text)))
                                ])),
                      Padding(
                          padding: const EdgeInsets.all(12),
                          child: TextField(
                              controller: input,
                              enabled: !checking,
                              maxLength: cloud ? 3000 : 180,
                              maxLines: 4,
                              minLines: 1,
                              textInputAction: TextInputAction.send,
                              onSubmitted: ask,
                              decoration: InputDecoration(
                                  counterText: '',
                                  filled: true,
                                  fillColor: c.surfaceContainerHigh,
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(26),
                                      borderSide: BorderSide.none),
                                  hintText: cloud
                                      ? 'Message YumeAI'
                                      : 'Ask the catalog',
                                  suffixIcon: IconButton.filled(
                                      onPressed: busy
                                          ? (cloud
                                              ? () {
                                                  streamClient?.close();
                                                  streamClient = null;
                                                  serial++;
                                                  setState(() {
                                                    busy = false;
                                                    messages.last['cloud'] =
                                                        false;
                                                    if (messages.last['a'] ==
                                                        '')
                                                      messages.last['a'] =
                                                          'Response stopped.';
                                                  });
                                                  save();
                                                }
                                              : null)
                                          : () => ask(input.text),
                                      icon: Icon(busy && cloud
                                          ? Icons.stop_rounded
                                          : Icons.arrow_upward)))))
                    ])))));
  }

  Widget suggest(TitleInfo t, bool explain) => Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: SizedBox(width: 38, height: 54, child: Poster(t)),
          title: Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
              [
                t.kind,
                if (t.year.isNotEmpty) t.year,
                if (t.total != null && !t.game && !t.film)
                  '${t.total} ${t.book ? "ch" : "ep"}',
                if (explain && (noteFor(t) != null || t.summary.isNotEmpty))
                  '\n${noteFor(t) ?? t.summary.replaceAll(RegExp(r'<[^>]*>'), '').split(RegExp(r'(?<=[.!?])\s')).first}'
              ].join(' · ').replaceAll(' · \n', '\n'),
              maxLines: 6,
              overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.playlist_add),
          onTap: () => widget.tracking?.edit(t)));
}

String? requestedKind(String q) {
  for (final e in {
    'manhwa|webtoon': 'Manhwa',
    'manga': 'Manga',
    'games?|gaming': 'Games',
    'movies?|films?': 'Movies',
    'k-?dramas?|korean drama': 'K-Drama',
    'tv shows?|tv series|tv': 'TV Series',
    'anime': 'Anime'
  }.entries) {
    if (RegExp('\\b(?:${e.key})\\b', caseSensitive: false).hasMatch(q))
      return e.value;
  }
  return null;
}

typedef Answer = ({String text, List<TitleInfo> titles});
Answer libraryAnswer(String q, List<Entry> all) {
  final kind = requestedKind(q);
  final items = all.where((e) => kind == null || e.title.kind == kind).toList();
  final named = items
      .where((e) =>
          e.title.name.length > 2 && q.contains(e.title.name.toLowerCase()))
      .toList()
    ..sort((a, b) => b.title.name.length.compareTo(a.title.name.length));
  if (named.isNotEmpty) {
    final e = named.first;
    return (
      text: [
        e.title.name,
        e.status,
        e.title.progressText(e.progress),
        if (e.score > 0) 'Score ${e.score}/10',
        if (e.favorite) 'Favorite',
        if (e.details.finished != null) 'Finished ${e.details.finished}',
        if (e.details.collections.isNotEmpty) e.details.collections.join(' · ')
      ].join('\n'),
      titles: [e.title]
    );
  }
  final total = items.length;
  final finished = items.where((e) => e.status == 'Completed').length;
  final active = items.where((e) => e.inProgress).length;
  final chapters =
      items.where((e) => e.title.book).fold<int>(0, (s, e) => s + e.progress);
  final episodes = items
      .where((e) => !e.title.book && !e.title.film && !e.title.game)
      .fold<int>(0, (s, e) => s + e.progress);
  final hours =
      items.where((e) => e.title.game).fold<int>(0, (s, e) => s + e.progress);
  final favorites = items.where((e) => e.favorite).length;
  final stats = [
    '$total titles · $finished completed · $active in progress',
    if (episodes > 0) '$episodes episodes',
    if (chapters > 0) '$chapters chapters',
    if (hours > 0) '$hours game hours',
    '$favorites favorites'
  ].join('\n');
  final sorted = items.toList();
  String heading = 'Continue';
  if (RegExp('favou?rites?').hasMatch(q)) {
    sorted.removeWhere((e) => !e.favorite);
    heading = 'Favorites';
  } else if (RegExp('best|highest|top|ratings?|rated').hasMatch(q)) {
    sorted.removeWhere((e) => e.score == 0);
    sorted.sort((a, b) => b.score.compareTo(a.score));
    heading = 'Highest rated';
  } else if (RegExp('planned|backlog|plan to').hasMatch(q)) {
    sorted.removeWhere((e) => e.status != e.title.plan);
    heading = 'Backlog';
  } else if (RegExp('completed|finished').hasMatch(q)) {
    sorted.removeWhere((e) => e.status != 'Completed');
    heading = 'Completed';
  } else if (q.contains('paused')) {
    sorted.removeWhere((e) => e.status != 'Paused');
    heading = 'Paused';
  } else if (q.contains('dropped')) {
    sorted.removeWhere((e) => e.status != 'Dropped');
    heading = 'Dropped';
  } else {
    sorted.removeWhere((e) => !e.inProgress);
  }
  final top = sorted.take(5);
  return (
    text: total == 0
        ? 'No matching titles in My List.'
        : '$stats\n\n$heading\n' +
            (top.isEmpty
                ? 'No titles here yet.'
                : top
                    .map((e) =>
                        '${e.title.name} · ${heading == "Highest rated" ? "${e.score}/10" : e.title.progressText(e.progress)}')
                    .join('\n')),
    titles: top.map((e) => e.title).toList()
  );
}

String topicFor(String value) {
  var q = value.trim().toLowerCase().replaceAll(RegExp(r'[?!.]+$'), '');
  q = q.replaceFirst(
      RegExp(
          r'^(?:please )?(?:tell me about|what is|what’s|whats|what is the plot of|give me a summary of|how many (?:episodes|chapters)(?: are there)? (?:in|of|does)|who (?:is|are)(?: the)?|show me|find|summari[sz]e|when (?:was|did)|explain)\s+'),
      '');
  q = q.replaceFirst(
      RegExp(
          r'^(?:the )?(?:main )?(?:characters?|cast|plot|summary|story|episodes?|chapters?|details?|release date|rating|genres?|status)(?: of| for| in| from)?\s*'),
      '');
  q = q.replaceFirst(
      RegExp(
          r'\s+(?:have|about|summary|characters?|main characters?|cast|plot|rating|status|release date|released|come out|episodes?|chapters?|details?)$'),
      '');
  q = q.replaceFirst(
      RegExp(
          r'^(?:the )?(?:anime|manga|manhwa|webtoon|movie|film|game|k-?drama|tv series|tv show)\s+'),
      '');
  return q.trim();
}

Future<Answer> facts(String q, http.Client client, TitleInfo? last) async {
  final topic = topicFor(q);
  if (RegExp('episodes?').hasMatch(q) &&
      topic.isNotEmpty &&
      (requestedKind(q) ?? 'Anime') == 'Anime') {
    final exact = animeMatches(topic)
        .where((t) => t.name.toLowerCase() == topic)
        .firstOrNull;
    if (exact != null && exact.total != null)
      return (
        text:
            '${exact.name} has ${exact.total} episodes in the ${exact.year} entry.\nYumeWatch catalog',
        titles: [exact]
      );
  }
  final follow = RegExp(
          r'^(?:its?|this|that|this one|that one|the show|its main|more|the first one)?$')
      .hasMatch(topic);
  TitleInfo? t = follow ? last : null;
  if (t == null && !follow) {
    final kind =
        requestedKind(q) ?? (q.contains('chapter') ? 'Manga' : 'Anime');
    final results = await lookup((kind: kind, query: topic, page: 0), client)
        .catchError((Object e) {
      if (kind == 'Anime') return animeMatches(topic);
      throw e;
    });
    t = results.where((x) => x.name.toLowerCase() == topic).firstOrNull ??
        results.firstOrNull;
  }
  if (t == null)
    return (
      text:
          'Which title? Include the format, for example “Tell me about the movie Interstellar”.',
      titles: <TitleInfo>[]
    );
  final info = t;
  final parts = <String>[
    info.name,
    [
      info.kind,
      if (info.year.isNotEmpty) info.year,
      if (info.total != null && !info.game && !info.film)
        '${info.total} ${info.book ? "chapters" : "episodes"}'
    ].join(' · ')
  ];
  if (RegExp('characters?|cast|who is|who are').hasMatch(q)) {
    final cast = await fetchCharacters(info).catchError((_) => <CastMember>[]);
    parts.add(cast.isEmpty
        ? 'No confirmed cast or character details available.'
        : cast
            .take(8)
            .map((e) => e.role.isEmpty ? e.name : '${e.name} · ${e.role}')
            .join('\n'));
  } else {
    final extra =
        await fetchExtras(info).catchError((_) => const TitleExtras());
    parts.addAll([
      if (extra.genres.isNotEmpty) extra.genres.take(5).join(' · '),
      if (extra.status.isNotEmpty) extra.status,
      if (extra.rating.isNotEmpty) 'Catalog rating ${extra.rating}'
    ]);
    if (info.summary.isNotEmpty &&
        !RegExp('episode|chapter|release|rating|status|spoiler').hasMatch(q)) {
      final line = info.summary
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .split(RegExp(r'(?<=[.!?])\s'))
          .first;
      parts.add(line.length > 220 ? '${line.substring(0, 217)}…' : line);
    }
    if ((q.contains('episode') || q.contains('chapter')) && info.total == null)
      parts.add('The catalog has no confirmed total.');
  }
  parts.add('Catalog · ${providerName(info.kind)}');
  return (text: parts.join('\n'), titles: [info]);
}

final _animeRows = jsonDecode(watchCatalog) as List;
List<TitleInfo> animeMatches(String term) {
  if (term.length < 2) return [];
  final matches = <TitleInfo>[];
  for (final row in _animeRows) {
    final name = row[2].toString().toLowerCase();
    if (name.contains(term) || row[6].toString().toLowerCase().contains(term)) {
      matches.add(TitleInfo('Anime:${row[5]}', row[2], 'Anime', row[1],
          year: row[3].toString(), cover: row[4]));
    }
  }
  matches.sort((a, b) => a.year.compareTo(b.year));
  return matches;
}

Future<String> characterBio(String name, http.Client client) async {
  final res = await client
      .get(Uri.https('kitsu.app', '/api/edge/characters',
          {'filter[name]': name, 'page[limit]': '15'}))
      .timeout(const Duration(seconds: 10));
  if (res.statusCode != 200) throw StateError('Lookup failed');
  final matches = (jsonDecode(utf8.decode(res.bodyBytes))['data'] as List)
      .map((e) => e['attributes'] as Map)
      .where((v) => v['canonicalName'] != null)
      .toList();
  if (matches.isEmpty)
    return 'No character found. Try a full name or “Characters in Naruto”.';
  final exact = matches
      .where((e) =>
          _words(e['canonicalName']).containsAll(_words(name)) &&
          _words(e['canonicalName']).length == _words(name).length)
      .firstOrNull;
  if (exact == null && matches.length > 1)
    return 'Which character? Try a full name from Kitsu.\n\n' +
        matches.take(6).map((e) => e['canonicalName']).join('\n');
  final person = exact ?? matches.first;
  final line = (person['description'] ?? '')
      .toString()
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .trim()
      .split(RegExp(r'\n|(?<=[.!?])\s'))
      .first;
  return [
    person['canonicalName'],
    if (line.isNotEmpty)
      line.length > 200 ? '${line.substring(0, 197)}…' : line,
    'Source · Kitsu'
  ].join('\n');
}
