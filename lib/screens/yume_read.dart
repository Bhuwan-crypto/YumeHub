import 'reader_zoom.dart';
import '../services/catalog.dart' show Entry;
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/reader.dart';
import 'station_media.dart' show WatchTracking;

class YumeRead extends StatefulWidget {
  final String owner;
  final WatchTracking? tracking;
  const YumeRead(this.owner, this.tracking, {super.key});
  @override
  State<YumeRead> createState() => _YumeReadState();
}

class _YumeReadState extends State<YumeRead> {
  final api = ReaderApi();
  final search = TextEditingController();
  final saved = <String, Book>{};
  final marks = <String, List>{};
  String get key => 'read.v1.${widget.owner}';
  String server = servers.first, kind = 'Manga', query = '';
  int page = 0;
  bool local = false, ready = false;
  late Future<List<Book>> results;
  @override
  void initState() {
    super.initState();
    results = load();
    restore();
  }

  Future<List<Book>> load() => api.browse(server, kind, query, page);
  Future<void> restore() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw != null) {
        final data = jsonDecode(raw);
        for (final item in data['shelf']) {
          final book = Book.restore(item);
          saved[book.title.id] = book;
        }
        marks.addAll(Map<String, List>.from(data['marks']));
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Reading history could not load.')));
    }
    if (mounted) setState(() => ready = true);
  }

  Future<void> persist() async {
    if (!ready) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        key,
        jsonEncode({
          'shelf': saved.values.map((b) => b.map).toList(),
          'marks': marks
        }));
  }

  @override
  void dispose() {
    api.close();
    search.dispose();
    super.dispose();
  }

  void refresh([int n = 0]) {
    FocusScope.of(context).unfocus();
    setState(() {
      page = n;
      query = search.text.trim();
      if (!local) results = load();
    });
  }

  void open(Book b) async {
    final id = b.title.id;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => _BookPage(
                    b, api, widget.tracking, saved.containsKey(id), marks[id],
                    (bool keep, List? mark) {
                  if (keep) {
                    saved.remove(id);
                    saved[id] = b;
                  } else {
                    saved.remove(id);
                  }
                  if (mark != null) marks[id] = mark;
                  persist();
                })));
    if (mounted) setState(() {});
  }

  Entry? matchFor(Book b) => widget.tracking
      ?.entries()
      .where((e) =>
          e.title.id == b.title.id ||
          (e.title.kind == b.kind &&
              e.title.name.toLowerCase() == b.name.toLowerCase()))
      .firstOrNull;
  String shelfFilter = 'All saved';
  List<Book> shelf() {
    final books = {...saved};
    if (shelfFilter == 'Tracking') {
      for (final e in widget.tracking?.entries() ?? <Entry>[]) {
        final t = e.title;
        if (t.book && t.id.startsWith('reader:')) {
          final id = t.id.split(':');
          if (id.length == 3 &&
              servers.contains(id[1]) &&
              RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(id[2]))
            books[t.id] = Book(id[1], id[2], t.name, t.kind, t.cover);
        }
      }
    }
    final result = books.values
        .toList()
        .reversed
        .where((b) =>
            b.name.toLowerCase().contains(query.toLowerCase()) &&
            switch (shelfFilter) {
              'Continue reading' => marks.containsKey(b.title.id),
              'Tracking' => matchFor(b) != null,
              'Manga' || 'Manhwa' => b.kind == shelfFilter,
              _ => true
            })
        .toList();
    if (shelfFilter == 'A–Z')
      result
          .sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  Future<void> quick(Book b) async {
    final id = b.title.id;
    final known = matchFor(b);
    final choice = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  title: Text(b.name,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${b.kind} · ${b.source}')),
              if (marks[id] != null)
                ListTile(
                    leading: const Icon(Icons.auto_stories),
                    title: const Text('Continue reading'),
                    onTap: () => Navigator.pop(ctx, 'resume')),
              ListTile(
                  leading: Icon(saved.containsKey(id)
                      ? Icons.bookmark_remove_outlined
                      : Icons.bookmark_add_outlined),
                  title: Text(saved.containsKey(id)
                      ? 'Remove from Library'
                      : 'Save to Library'),
                  onTap: () => Navigator.pop(ctx, 'save')),
              if (widget.tracking != null)
                ListTile(
                    leading: const Icon(Icons.playlist_add),
                    title: Text(
                        known == null ? 'Add to My List' : 'Edit progress'),
                    onTap: () => Navigator.pop(ctx, 'track')),
              ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: Text(
                      'Find on ${servers.firstWhere((s) => s != b.source)}'),
                  onTap: () => Navigator.pop(ctx, 'switch'))
            ]))));
    if (!mounted) return;
    if (choice == 'resume') resumeBook(b);
    if (choice == 'save') await toggle(b);
    if (choice == 'track') await track(b);
    if (choice == 'switch') {
      tab = 0;
      local = false;
      kind = b.kind;
      server = servers.firstWhere((s) => s != b.source);
      search.text = b.name;
      refresh();
    }
  }

  Future<void> toggle(Book b) async {
    final id = b.title.id;
    setState(() {
      if (saved.remove(id) == null) saved[id] = b;
    });
    await persist();
  }

  bool opening = false;
  Future<void> resumeBook(Book b) async {
    final id = b.title.id;
    final mark = marks[id];
    if (opening || mark == null) return;
    setState(() => opening = true);
    try {
      final list = await api.chapters(b);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final n = list.indexWhere((ch) => ch.id == mark[0]);
      if (n < 0) {
        open(b);
        return;
      }
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => _Pages(api, b, list, n, mark[1], (ch, page) {
                    marks[id] = [ch.id, page, ch.label];
                    saved.remove(id);
                    saved[id] = b;
                    persist();
                  })));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not resume. Open the series to retry.')));
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  int tab = 0;
  bool rows = false, alphabetical = false;
  static const heading =
      TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.55);

  Future<void> track(Book b) async {
    await widget.tracking!.edit(matchFor(b)?.title ?? b.title);
    if (mounted) setState(() {});
  }

  Widget action(Book b) {
    final tracked = matchFor(b) != null;
    return IconButton.filled(
        tooltip: tracked ? 'Edit progress' : 'Add to My List',
        style: IconButton.styleFrom(
            backgroundColor: const Color(0xd9101422),
            foregroundColor: Colors.white,
            minimumSize: const Size(32, 32),
            padding: const EdgeInsets.all(6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        onPressed: ready ? () => track(b) : null,
        icon:
            Icon(tracked ? Icons.check_rounded : Icons.add_rounded, size: 20));
  }

  Widget tile(Book b) {
    final mark = marks[b.title.id];
    final kept = saved.containsKey(b.title.id);
    final title = Text(b.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700));
    final subtitle = GestureDetector(
        onTap: mark == null ? null : () => resumeBook(b),
        child: Text(mark == null ? b.source : 'Resume · p. ${mark[1] + 1}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 11,
                color: mark == null
                    ? Theme.of(context).colorScheme.onSurfaceVariant
                    : Theme.of(context).colorScheme.primary)));
    if (rows)
      return ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 5),
          onTap: ready ? () => open(b) : null,
          onLongPress: ready ? () => quick(b) : null,
          leading: SizedBox(width: 46, height: 62, child: _cover(b)),
          title: title,
          subtitle: subtitle,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
                tooltip: kept ? 'Remove bookmark' : 'Save for later',
                onPressed: ready ? () => toggle(b) : null,
                icon: Icon(kept
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded)),
            if (widget.tracking != null) action(b)
          ]));
    return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: ready ? () => open(b) : null,
        onLongPress: ready ? () => quick(b) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
              aspectRatio: 1 / 1.39,
              child: Stack(fit: StackFit.expand, children: [
                _cover(b),
                if (widget.tracking != null)
                  Positioned(right: 5, top: 5, child: action(b)),
                if (kept)
                  const Positioned(
                      left: 6,
                      top: 6,
                      child: Icon(Icons.bookmark_rounded,
                          color: Colors.white,
                          shadows: [Shadow(blurRadius: 6)])),
                Positioned(
                    left: 6,
                    bottom: 6,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                            color: const Color(0xd6101422),
                            borderRadius: BorderRadius.circular(7)),
                        child: Text(b.kind,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700))))
              ])),
          const SizedBox(height: 7),
          Flexible(child: title),
          subtitle
        ]));
  }

  Widget resumeCards(List<Book> books, ColorScheme c) => SizedBox(
      height: 112,
      child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: books.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) {
            final b = books[i], mark = marks[b.title.id]!;
            return SizedBox(
                width: (MediaQuery.sizeOf(context).width - 46)
                    .clamp(0, 330)
                    .toDouble(),
                child: Material(
                    color: c.surfaceContainer,
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                        onTap: () => resumeBook(b),
                        child: Row(children: [
                          Padding(
                              padding: const EdgeInsets.all(8),
                              child: SizedBox(
                                  width: 68, height: 96, child: _cover(b))),
                          Expanded(
                              child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(b.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15)),
                                const SizedBox(height: 5),
                                Text(
                                    '${mark.length > 2 ? mark[2] : b.kind} · p. ${mark[1] + 1}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13))
                              ])),
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Icon(Icons.auto_stories_rounded,
                                  size: 32, color: c.primary))
                        ]))));
          }));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
        appBar: AppBar(
            titleSpacing: 0,
            title: Row(children: [
              Icon(Icons.auto_stories_outlined, size: 30, color: c.primary),
              const SizedBox(width: 8),
              const Text('YumeRead', style: heading)
            ])),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: RefreshIndicator(
                        onRefresh: () async {
                          refresh(page);
                          if (!local) {
                            try {
                              await results;
                            } catch (_) {/* FutureBuilder displays retry */}
                          }
                        },
                        child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              header(c),
                              if (local)
                                collection(shelf())
                              else
                                FutureBuilder<List<Book>>(
                                    future: results,
                                    builder: (_, snap) {
                                      if (snap.connectionState !=
                                          ConnectionState.done)
                                        return const SliverToBoxAdapter(
                                            child: LinearProgressIndicator());
                                      if (snap.hasError)
                                        return SliverToBoxAdapter(
                                            child: TextButton(
                                                onPressed: () => refresh(page),
                                                child: const Text(
                                                    'Server unavailable · Retry')));
                                      return collection([...snap.requireData]);
                                    }),
                              if (!local)
                                SliverToBoxAdapter(
                                    child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                      IconButton(
                                          onPressed: page == 0
                                              ? null
                                              : () => refresh(page - 1),
                                          icon: const Icon(Icons.chevron_left)),
                                      Flexible(
                                          child: Text(
                                              '$server  ·  Page ${page + 1}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis)),
                                      IconButton(
                                          onPressed: () => refresh(page + 1),
                                          icon: const Icon(Icons.chevron_right))
                                    ])),
                              const SliverToBoxAdapter(
                                  child: SizedBox(height: 24))
                            ]))))));
  }

  Widget header(ColorScheme c) {
    final resume = saved.values
        .where((b) => marks.containsKey(b.title.id))
        .toList()
        .reversed
        .toList();
    return SliverPadding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        sliver: SliverToBoxAdapter(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                  color: c.surfaceContainerHighest.withAlpha(165),
                  borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                for (final (i, label)
                    in ['Discover', 'Tracking', 'Library'].indexed)
                  Expanded(
                      child: Semantics(
                          selected: i == tab,
                          button: true,
                          child: InkWell(
                              borderRadius: BorderRadius.circular(13),
                              onTap: () => setState(() {
                                    tab = i;
                                    local = i != 0;
                                    shelfFilter =
                                        i == 1 ? 'Tracking' : 'All saved';
                                    search.clear();
                                    query = '';
                                    page = 0;
                                    if (!local) results = load();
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
          const SizedBox(height: 14),
          TextField(
              controller: search,
              onChanged: (v) => setState(() {
                    if (local) query = v.trim();
                  }),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => refresh(),
              decoration: InputDecoration(
                  isDense: true,
                  fillColor: c.surfaceContainer,
                  filled: true,
                  hintText: local ? 'Search saved series' : 'Search $kind',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: search.text.isEmpty
                      ? null
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                search.clear();
                                refresh();
                              },
                              icon: const Icon(Icons.close_rounded)),
                          if (!local)
                            IconButton(
                                tooltip: 'Search',
                                onPressed: () => refresh(),
                                icon: const Icon(Icons.arrow_forward))
                        ]))),
          if (opening) const LinearProgressIndicator(),
          if (!local && resume.isNotEmpty && query.isEmpty) ...[
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Continue reading', style: heading)),
            resumeCards(resume, c)
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: Text(
                    query.isNotEmpty
                        ? 'Results'
                        : ['$kind library', 'In My List', 'Saved series'][tab],
                    style: heading)),
            if (local)
              PopupMenuButton<String>(
                  tooltip: 'Filter library',
                  initialValue: shelfFilter,
                  onSelected: (v) {
                    shelfFilter = v;
                    tab = v == 'Tracking' ? 1 : 2;
                    alphabetical = v == 'A–Z';
                    refresh();
                  },
                  icon: const Icon(Icons.tune),
                  itemBuilder: (_) => [
                        for (final v in [
                          'All saved',
                          'Continue reading',
                          'Tracking',
                          'Manga',
                          'Manhwa',
                          'A–Z'
                        ])
                          PopupMenuItem(value: v, child: Text(v))
                      ]),
            PopupMenuButton<String>(
                tooltip: 'Sort series',
                icon: const Icon(Icons.sort_rounded),
                initialValue: alphabetical ? 'A–Z' : 'Default',
                onSelected: (v) => setState(() {
                      alphabetical = v == 'A–Z';
                      if (shelfFilter == 'A–Z') shelfFilter = 'All saved';
                    }),
                itemBuilder: (_) => [
                      for (final v in ['Default', 'A–Z'])
                        PopupMenuItem(value: v, child: Text(v))
                    ]),
            IconButton(
                tooltip: rows ? 'Grid view' : 'List view',
                onPressed: () => setState(() => rows = !rows),
                icon: Icon(
                    rows ? Icons.grid_view_rounded : Icons.view_list_rounded))
          ]),
          if (!local)
            Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final k in ['Manga', 'Manhwa'])
                    ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        showCheckmark: false,
                        selected: kind == k,
                        onSelected: (_) {
                          kind = k;
                          search.clear();
                          refresh();
                        },
                        label: Text(k, style: const TextStyle(fontSize: 12))),
                  DropdownButton<String>(
                      value: server,
                      items: [
                        for (final v in servers)
                          DropdownMenuItem(
                              value: v,
                              child:
                                  Text(v, style: const TextStyle(fontSize: 12)))
                      ],
                      onChanged: (v) {
                        server = v!;
                        refresh();
                      })
                ])
          else
            Text(shelfFilter, style: TextStyle(color: c.onSurfaceVariant))
        ])));
  }

  Widget collection(List<Book> items) {
    if (alphabetical)
      items
          .sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverMainAxisGroup(slivers: [
          SliverToBoxAdapter(
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                      '${items.length} titles${alphabetical ? "  ·  A–Z" : ""}',
                      style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant)))),
          if (items.isEmpty)
            SliverToBoxAdapter(
                child: Center(
                    child: Text(local
                        ? (shelfFilter == 'All saved' && query.isEmpty
                            ? 'Save a series to start your shelf.'
                            : 'No series match this filter.')
                        : 'No results. Try another server.')))
          else if (rows)
            SliverList.builder(
                itemCount: items.length, itemBuilder: (_, i) => tile(items[i]))
          else
            SliverLayoutBuilder(builder: (_, box) {
              final columns = (box.crossAxisExtent / 108).floor().clamp(2, 5);
              final width =
                  (box.crossAxisExtent - (columns - 1) * 11) / columns;
              return SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 11,
                      mainAxisSpacing: 14,
                      mainAxisExtent: width * 1.39 + 66),
                  itemCount: items.length,
                  itemBuilder: (_, i) => tile(items[i]));
            })
        ]));
  }
}

Widget _cover(Book b) {
  const missing = Center(child: Icon(Icons.menu_book_outlined));
  Widget artwork(String url) => Image.network(url,
      fit: BoxFit.cover,
      headers: readerHeaders,
      frameBuilder: (context, child, frame, sync) =>
          sync || MediaQuery.disableAnimationsOf(context)
              ? child
              : AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 250),
                  child: child),
      errorBuilder: (_, __, ___) =>
          b.source == servers.first && url.endsWith('.256.jpg')
              ? artwork(url.substring(0, url.length - 8))
              : missing);
  return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
          color: const Color(0x208b80a0),
          child: b.cover.isEmpty ? missing : artwork(b.cover)));
}

class _BookPage extends StatefulWidget {
  final Book b;
  final ReaderApi api;
  final WatchTracking? tracking;
  final bool kept;
  final List? mark;
  final void Function(bool, List?) save;
  const _BookPage(
      this.b, this.api, this.tracking, this.kept, this.mark, this.save);
  @override
  State<_BookPage> createState() => _BookState();
}

class _BookState extends State<_BookPage> {
  late bool kept = widget.kept;
  late List? mark = widget.mark;
  late Future<List<Chapter>> chapters = widget.api.chapters(widget.b);
  bool reverse = false;
  Future<void> findChapter(List<Chapter> list) async {
    String term = '';
    final chosen = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
              final results = list.indexed
                  .where((pair) => pair.$2.label.toLowerCase().contains(term))
                  .toList();
              if (num.tryParse(term) != null) {
                final exact = RegExp(
                    r'(^|[^0-9.])' + RegExp.escape(term) + r'([^0-9.]|$)');
                results.sort((a, b) => (exact.hasMatch(a.$2.label) ? 0 : 1)
                    .compareTo(exact.hasMatch(b.$2.label) ? 0 : 1));
              }
              return SafeArea(
                  child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          14, 0, 14, MediaQuery.viewInsetsOf(ctx).bottom),
                      child: SizedBox(
                          height: MediaQuery.sizeOf(ctx).height * .55,
                          child: Column(children: [
                            TextField(
                                autofocus: true,
                                decoration: const InputDecoration(
                                    hintText: 'Chapter number or name',
                                    prefixIcon: Icon(Icons.search)),
                                onChanged: (v) => update(
                                    () => term = v.toLowerCase().trim())),
                            if (results.isEmpty)
                              const Text('No matching chapters.'),
                            Expanded(
                                child: ListView.builder(
                                    itemCount: results.length,
                                    itemBuilder: (_, i) => ListTile(
                                        title: Text(results[i].$2.label),
                                        onTap: () =>
                                            Navigator.pop(ctx, results[i].$1))))
                          ]))));
            }));
    if (chosen != null && mounted) await read(list, chosen);
  }

  Future<void> read(List<Chapter> list, int i) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => _Pages(widget.api, widget.b, list, i,
                    mark?[0] == list[i].id ? mark![1] : 0, (ch, p) {
                  kept = true;
                  mark = [ch.id, p, ch.label];
                  widget.save(true, mark);
                })));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final match = widget.tracking
        ?.entries()
        .where((e) =>
            e.title.id == b.title.id ||
            (e.title.kind == b.kind &&
                e.title.name.toLowerCase() == b.name.toLowerCase()))
        .firstOrNull;
    return Scaffold(
        appBar: AppBar(title: Text(b.source), actions: [
          IconButton(
              tooltip: 'Save to library',
              onPressed: () {
                setState(() => kept = !kept);
                widget.save(kept, null);
              },
              icon: Icon(kept ? Icons.bookmark : Icons.bookmark_outline))
        ]),
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  Row(children: [
                    SizedBox(width: 84, height: 122, child: _cover(b)),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(b.name,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis),
                          Text(b.kind),
                          if (widget.tracking != null)
                            TextButton.icon(
                                onPressed: () async {
                                  await widget.tracking!
                                      .edit(match?.title ?? b.title);
                                  if (mounted) setState(() {});
                                },
                                icon: const Icon(Icons.playlist_add),
                                label: Text(match == null
                                    ? 'Add to My List'
                                    : 'Edit progress'))
                        ]))
                  ]),
                  const SizedBox(height: 12),
                  Expanded(
                      child: FutureBuilder<List<Chapter>>(
                          future: chapters,
                          builder: (_, s) {
                            if (s.hasError || s.data?.isEmpty == true)
                              return Center(
                                  child: TextButton(
                                      onPressed: () => setState(() =>
                                          chapters = widget.api.chapters(b)),
                                      child: const Text(
                                          'No chapters available · Retry')));
                            if (!s.hasData)
                              return const Center(
                                  child: CircularProgressIndicator());
                            final list = s.data!;
                            final resume =
                                list.indexWhere((v) => v.id == mark?[0]);
                            return Column(children: [
                              SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                      onPressed: () =>
                                          read(list, resume < 0 ? 0 : resume),
                                      icon: const Icon(Icons.auto_stories),
                                      label: Text(resume < 0
                                          ? 'Start reading'
                                          : 'Continue · Page ${mark![1] + 1}'))),
                              Row(children: [
                                Expanded(
                                    child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                            alignment: Alignment.centerLeft,
                                            padding: EdgeInsets.zero),
                                        onPressed: () => findChapter(list),
                                        icon:
                                            const Icon(Icons.search, size: 18),
                                        label: Text('${list.length} chapters',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis))),
                                TextButton.icon(
                                    onPressed: () =>
                                        setState(() => reverse = !reverse),
                                    icon: const Icon(Icons.swap_vert),
                                    label: Text(reverse
                                        ? 'Newest first'
                                        : 'Oldest first'))
                              ]),
                              Expanded(
                                  child: ListView.builder(
                                      key: ValueKey(reverse),
                                      itemCount: list.length,
                                      itemBuilder: (_, i) {
                                        final n =
                                            reverse ? list.length - 1 - i : i;
                                        return ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            selected: n == resume,
                                            title: Text(list[n].label,
                                                maxLines: 2,
                                                overflow:
                                                    TextOverflow.ellipsis),
                                            trailing:
                                                const Icon(Icons.chevron_right),
                                            onTap: () => read(list, n));
                                      }))
                            ]);
                          }))
                ]))));
  }
}

class _Pages extends StatefulWidget {
  final ReaderApi api;
  final Book book;
  final List<Chapter> list;
  final int start, page;
  final void Function(Chapter, int) mark;
  const _Pages(
      this.api, this.book, this.list, this.start, this.page, this.mark);
  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  late int chapter = widget.start, page = widget.page;
  late String mode =
      widget.book.kind == 'Manhwa' ? 'Vertical' : 'Right to left';
  late Future<List<String>> pages;
  bool hide = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    final n = chapter;
    pages = widget.api.pages(widget.book, widget.list[n]).then((items) {
      if (items.isEmpty) throw StateError('Pages unavailable');
      if (mounted && chapter == n) {
        page = page.clamp(0, items.length - 1);
      }
      return items;
    });
  }

  void move(int n) {
    setState(() {
      chapter = n;
      page = 0;
      hide = false;
      load();
    });
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: ThemeData.dark(),
      child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
              child: Column(children: [
            if (!hide)
              Row(children: [
                const BackButton(),
                Expanded(
                    child: Text(widget.list[chapter].label,
                        maxLines: 2, overflow: TextOverflow.ellipsis)),
                PopupMenuButton<String>(
                    tooltip: 'Reading direction',
                    initialValue: mode,
                    onSelected: (m) => setState(() => mode = m),
                    itemBuilder: (_) => [
                          for (final m in [
                            'Vertical',
                            'Right to left',
                            'Left to right'
                          ])
                            PopupMenuItem(value: m, child: Text(m))
                        ],
                    icon: const Icon(Icons.swap_calls))
              ]),
            Expanded(
                child: FutureBuilder<List<String>>(
                    future: pages,
                    builder: (_, snap) {
                      if (snap.connectionState != ConnectionState.done)
                        return const Center(child: CircularProgressIndicator());
                      if (!snap.hasData)
                        return Center(
                            child: TextButton(
                                onPressed: () => setState(load),
                                child:
                                    const Text('Pages unavailable · Retry')));
                      final urls = snap.data!;
                      return _CanvasPages(
                          key: ValueKey((chapter, mode, urls)),
                          urls: urls,
                          initial: page,
                          controls: !hide,
                          mode: mode,
                          toggle: () => setState(() => hide = !hide),
                          saved: (n) {
                            page = n;
                            widget.mark(widget.list[chapter], n);
                          },
                          katana: widget.book.source == servers.last);
                    })),
            if (!hide)
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                TextButton(
                    onPressed: chapter == 0 ? null : () => move(chapter - 1),
                    child: const Text('Previous')),
                Text('${chapter + 1} / ${widget.list.length}'),
                TextButton(
                    onPressed: chapter + 1 == widget.list.length
                        ? null
                        : () => move(chapter + 1),
                    child: const Text('Next chapter'))
              ])
          ]))));
}

class _CanvasPages extends StatefulWidget {
  final List<String> urls;
  final int initial;
  final String mode;
  final bool katana, controls;
  final VoidCallback toggle;
  final ValueChanged<int> saved;
  const _CanvasPages(
      {super.key,
      required this.urls,
      required this.initial,
      required this.mode,
      required this.katana,
      required this.controls,
      required this.toggle,
      required this.saved});
  @override
  State<_CanvasPages> createState() => _CanvasState();
}

class _CanvasState extends State<_CanvasPages> {
  late final controller = PageController(initialPage: widget.initial);
  late int page = widget.initial;
  late final anchor = GlobalKey();
  bool get vertical => widget.mode == 'Vertical';
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void arrived(int n) {
    if (!mounted) return;
    setState(() => page = n);
    widget.saved(n);
  }

  Widget image(int n) => Image.network(widget.urls[n],
      width: double.infinity,
      fit: vertical ? BoxFit.fitWidth : BoxFit.contain,
      headers: {...readerHeaders, if (widget.katana) 'Referer': '$kat/'},
      frameBuilder: (_, child, frame, __) => frame == null
          ? const SizedBox(
              height: 300, child: Center(child: CircularProgressIndicator()))
          : child,
      errorBuilder: (_, __, ___) => SizedBox(
          height: 180,
          child: Center(child: Text('Page ${n + 1} unavailable'))));
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        ReaderZoom(
            controls: widget.controls,
            toggle: widget.toggle,
            content: (physics) => vertical
                ? NotificationListener<ScrollUpdateNotification>(
                    onNotification: (n) {
                      final rb = context.findRenderObject() as RenderBox;
                      final at =
                          rb.localToGlobal(Offset(0, rb.size.height * .38)).dy;
                      for (final e in keys.entries) {
                        final box = e.value.currentContext?.findRenderObject();
                        if (box is RenderBox && box.hasSize && box.attached) {
                          final top = box.localToGlobal(Offset.zero).dy;
                          if (top <= at &&
                              top + box.size.height > at &&
                              page != e.key) {
                            arrived(e.key);
                            break;
                          }
                        }
                      }
                      return false;
                    },
                    child: CustomScrollView(
                        physics: physics,
                        center: anchor,
                        slivers: [
                          if (widget.initial > 0)
                            SliverList.builder(
                                itemCount: widget.initial,
                                itemBuilder: (_, i) =>
                                    strip(widget.initial - i - 1)),
                          SliverList.builder(
                              key: anchor,
                              itemCount: widget.urls.length - widget.initial,
                              itemBuilder: (_, i) => strip(widget.initial + i))
                        ]))
                : PageView.builder(
                    physics: physics,
                    controller: controller,
                    reverse: widget.mode == 'Right to left',
                    onPageChanged: arrived,
                    itemCount: widget.urls.length,
                    itemBuilder: (_, n) => image(n))),
        Positioned(
            right: 12,
            bottom: 10,
            child: IgnorePointer(
                child: ColoredBox(
                    color: Colors.black54,
                    child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Text('${page + 1} / ${widget.urls.length}',
                            style: const TextStyle(color: Colors.white))))))
      ]);
  final keys = <int, GlobalKey>{};
  Widget strip(int n) => KeyedSubtree(
      key: keys.putIfAbsent(n, () => GlobalKey()), child: image(n));
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.saved(page);
    });
  }
}
