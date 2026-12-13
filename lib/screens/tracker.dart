import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'about.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show MethodChannel;
import 'profile_editor.dart';
import '../services/profile.dart';
import '../services/auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../services/catalog.dart';
import 'title_editor.dart';
import '../services/library_sync.dart';
import 'sync_screen.dart';

const muted = Color(0xffb5b1cb);
const heading = TextStyle(
  fontWeight: FontWeight.w800,
  fontSize: 22,
  letterSpacing: -.6,
);
const gap = SizedBox(height: 16);

class Tracker extends ConsumerStatefulWidget {
  final String email;
  final Future<void> Function() onLogout;
  const Tracker({super.key, required this.email, required this.onLogout});
  @override
  ConsumerState<Tracker> createState() => _TrackerState();
}

class _TrackerState extends ConsumerState<Tracker> {
  bool get guest => widget.email == 'Guest';
  late final shelf = Shelf(
    guest ? 'guest.local' : ref.read(authProvider).owner(widget.email),
  );
  List<Entry> entries = [];
  Profiles? profiles;
  PrivateProfile? profileData;

  Future<void> editProfile() async {
    final updated = await Navigator.push<PrivateProfile>(
        context, MaterialPageRoute(builder: (_) => ProfileEditor(profiles!)));
    if (mounted && updated != null) setState(() => profileData = updated);
  }

  Future<void> loadProfile() async {
    try {
      final value = await profiles!.read();
      if (mounted && profileData == null) setState(() => profileData = value);
    } catch (_) {
      // A missing network connection must not block the local library.
    }
  }

  Future<void> syncLibrary() async {
    if (!ready || writing) return;
    final result = await Navigator.push<List<Entry>>(
        context,
        MaterialPageRoute(
            builder: (_) => SyncScreen(
                LibrarySync(shelf, Supabase.instance.client), entries)));
    if (!mounted || result == null) return;
    setState(() {
      entries = result;
      group = null;
    });
    toast('Library synced');
  }

  bool exporting = false;
  Future<void> exportLibrary() async {
    if (exporting) return;
    setState(() => exporting = true);
    try {
      final saved = await const MethodChannel('yumehub/library')
          .invokeMethod<bool>('export', libraryExport(entries));
      if (mounted && saved == true) toast('Library exported');
    } catch (_) {
      if (mounted) toast('Export failed. Choose another location and retry.');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  bool ready = false, failed = false, writing = false;
  int tab = 0;
  String sort = 'Recent';
  String? group;
  String category = 'All formats', filter = 'All', localQuery = '';
  Search search = (kind: 'Anime', query: '', page: 0);
  final query = TextEditingController();
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    load();
    if (!guest && AuthStore.useSupabase) {
      profiles = Profiles(Supabase.instance.client);
      loadProfile();
    }
  }

  @override
  void dispose() {
    query.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await shelf.read();
      if (mounted)
        setState(() {
          entries = data;
          ready = true;
          failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> save(Entry item, {bool remove = false}) async {
    if (writing) return;
    if (!remove) {
      try {
        item = item.recorded(saved(item.title));
      } on FormatException catch (e) {
        toast(e.message);
        return;
      }
    }
    final updated = [
      if (!remove) item,
      ...entries.where((e) => e.title.id != item.title.id),
    ];
    writing = true;
    try {
      await shelf.write(updated);
      if (mounted) {
        setState(() {
          entries = updated;
          if (!entries.any((e) => e.details.collections.contains(group)))
            group = null;
        });
        toast(
          remove
              ? 'Removed from My List'
              : '${item.title.name}  ·  ${item.status}',
        );
      }
    } catch (_) {
      if (mounted) toast('Could not save changes. Please retry.');
    } finally {
      writing = false;
    }
  }

  Entry? saved(TitleInfo t) =>
      entries.where((e) => e.title.id == t.id).firstOrNull;
  Future<void> edit([TitleInfo? t]) async {
    if (writing || !ready) return;
    final result = await showModalBottomSheet<({Entry item, bool remove})>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: panel,
      builder: (_) => TitleEditor(
        title: t == null ? null : saved(t)?.title ?? t,
        existing: t == null ? null : saved(t),
        kind: tab == 1 && category != 'All formats' ? category : search.kind,
      ),
    );
    if (result != null && mounted)
      await save(result.item, remove: result.remove);
  }

  void find({String? kind, int page = 0}) {
    FocusScope.of(context).unfocus();
    setState(
      () => search = (
        kind: kind ?? search.kind,
        query: query.text.trim(),
        page: page,
      ),
    );
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: NavigationBar(
        height: 70,
        backgroundColor: panel,
        indicatorColor: purple,
        selectedIndex: tab,
        onDestinationSelected: (i) {
          FocusScope.of(context).unfocus();
          setState(() => tab = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks),
            label: 'My List',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: !ready
                ? Center(
                    child: failed
                        ? TextButton(
                            onPressed: load,
                            child: const Text('Could not load list. Retry'),
                          )
                        : const CircularProgressIndicator(),
                  )
                : IndexedStack(
                    index: tab,
                    children: [discover(), library(), profile()],
                  ),
          ),
        ),
      ),
    );
  }

  Widget discover() {
    final data = ref.watch(catalogProvider(search));
    final games = search.kind == 'Games';
    final current = entries.where((e) => e.inProgress).firstOrNull;
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipOval(child: Image.asset(fox, width: 40)),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: 'Yume',
                          children: [
                            TextSpan(
                              text: 'Hub',
                              style: TextStyle(color: Color(0xffb89aff)),
                            ),
                          ],
                        ),
                        style: heading,
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Add manually',
                      onPressed: () => edit(),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                gap,
                Material(
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.circular(22),
                  child: Ink(
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage(sky),
                        fit: BoxFit.cover,
                        alignment: Alignment(.55, -.35),
                      ),
                    ),
                    child: InkWell(
                      onTap: current == null
                          ? () => edit()
                          : () => edit(current.title),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 152),
                        padding: const EdgeInsets.all(18),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xfa16122f),
                              Color(0xb020143b),
                              Colors.transparent,
                            ],
                            stops: [0, .55, 1],
                          ),
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: .73,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                current == null
                                    ? 'YOUR COLLECTION'
                                    : 'CONTINUE  •  ${current.title.progressText(current.progress)}',
                                style: const TextStyle(
                                  color: cyan,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                current?.title.name ?? 'Start your list',
                                style: heading,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                current == null
                                    ? 'Add a title manually  +'
                                    : 'Update progress  →',
                                style: const TextStyle(
                                  color: Color(0xffe5d5ff),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                gap,
                TextField(
                  controller: query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => find(),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search ${search.kind.toLowerCase()}',
                    prefixIcon: IconButton(
                      tooltip: 'Search',
                      icon: const Icon(Icons.search),
                      onPressed: () => find(),
                    ),
                    suffixIcon: query.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              query.clear();
                              find();
                            },
                          ),
                  ),
                ),
                gap,
                Wrap(
                  spacing: 6,
                  runSpacing: 0,
                  children: [
                    for (final kind in kinds)
                      ChoiceChip(
                        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        labelStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        selectedColor: purple,
                        showCheckmark: false,
                        label: Text(kind),
                        selected: search.kind == kind,
                        onSelected: (_) => find(kind: kind),
                      ),
                  ],
                ),
                gap,
                Text(
                  search.query.isEmpty
                      ? 'Explore ${search.kind}'
                      : 'Results for “${search.query}”',
                  style: heading,
                ),
                Text(
                  'Catalog by ${providerName(search.kind)}',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                gap,
              ],
            ),
          ),
        ),
        data.when(
          loading: () =>
              const SliverToBoxAdapter(child: LinearProgressIndicator()),
          error: (_, stack) => SliverToBoxAdapter(
            child: Column(
              children: [
                const Text('Catalog unavailable. Your list works offline.'),
                TextButton(
                  onPressed: () => ref.invalidate(catalogProvider(search)),
                  child: const Text('Retry search'),
                ),
              ],
            ),
          ),
          data: (items) => items.isEmpty
              ? const SliverToBoxAdapter(
                  child: Center(
                    child: Text('No titles found. Try another search.'),
                  ),
                )
              : SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: (MediaQuery.sizeOf(context).width /
                              (games ? 200 : 130))
                          .floor()
                          .clamp(2, 6),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 16,
                      mainAxisExtent: games
                          ? 166
                          : MediaQuery.sizeOf(context).width < 390
                              ? 244
                              : 262,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final t = items[i];
                      return InkWell(
                        onTap: () => edit(t),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Poster(t),
                                  if (saved(t) != null)
                                    const Positioned(
                                      top: 6,
                                      right: 6,
                                      child: CircleAvatar(
                                        radius: 14,
                                        backgroundColor: purple,
                                        child: Icon(
                                          Icons.bookmark,
                                          color: Colors.white,
                                          size: 17,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 38,
                              child: Text(
                                t.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  height: 1.18,
                                ),
                              ),
                            ),
                            Text(
                              t.metadata,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (search.page > 0)
                  TextButton(
                    onPressed: () => find(page: search.page - 1),
                    child: const Text('Previous'),
                  ),
                if ((['Anime', 'Manhwa', 'Manga'].contains(search.kind) &&
                        data.asData?.value.isNotEmpty == true) ||
                    (search.kind == 'Movies' &&
                        search.query.isEmpty &&
                        data.asData?.value.length == 50))
                  TextButton(
                    onPressed: () => find(page: search.page + 1),
                    child: const Text('Next page →'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget library() {
    final shown = entries
        .where(
          (e) =>
              (group == null || e.details.collections.contains(group)) &&
              e.title.name.toLowerCase().contains(localQuery) &&
              (category == 'All formats' || e.title.kind == category) &&
              (filter == 'All' ||
                  filter == e.status ||
                  (filter == 'Repeating' && e.status == e.title.repeat) ||
                  (filter == 'Planned' && e.status == e.title.plan) ||
                  (filter == 'Favorites' && e.favorite)),
        )
        .toList();
    final groups = entries.expand((e) => e.details.collections).toSet().toList()
      ..sort();
    if (sort == 'Title')
      shown.sort((a, b) =>
          a.title.name.toLowerCase().compareTo(b.title.name.toLowerCase()));
    if (sort == 'Score') shown.sort((a, b) => b.score.compareTo(a.score));
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            const Expanded(child: Text('My List', style: heading)),
            PopupMenuButton<String>(
                tooltip: 'Sort library',
                initialValue: sort,
                icon: const Icon(Icons.sort),
                onSelected: (value) => setState(() => sort = value),
                itemBuilder: (_) => [
                      for (final value in ['Recent', 'Title', 'Score'])
                        PopupMenuItem(value: value, child: Text(value))
                    ]),
            IconButton.filledTonal(
              onPressed: () => edit(),
              tooltip: 'Add a title',
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        gap,
        if (groups.isNotEmpty) ...[
          DropdownButtonFormField<String>(
              key: ValueKey(group),
              initialValue: group ?? '',
              isExpanded: true,
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.folder_outlined)),
              items: [
                const DropdownMenuItem(
                    value: '', child: Text('All collections')),
                for (final g in groups)
                  DropdownMenuItem(
                      value: g, child: Text(g, overflow: TextOverflow.ellipsis))
              ],
              onChanged: (g) => setState(() => group = g == '' ? null : g)),
          gap,
        ],
        DropdownButtonFormField<String>(
          initialValue: category,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.tune)),
          items: [
            for (final k in ['All formats', ...kinds])
              DropdownMenuItem(value: k, child: Text(k)),
          ],
          onChanged: (k) => setState(() => category = k!),
        ),
        gap,
        TextField(
          onChanged: (v) => setState(() => localQuery = v.toLowerCase().trim()),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Filter your titles',
          ),
        ),
        gap,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final label in [
                'All',
                'Watching',
                'Playing',
                'Reading',
                'Planned',
                'Repeating',
                'Completed',
                'Favorites',
                'Paused',
                'Dropped',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    showCheckmark: false,
                    selectedColor: purple,
                    selected: filter == label,
                    onSelected: (_) => setState(() => filter = label),
                  ),
                ),
            ],
          ),
        ),
        gap,
        if (shown.isEmpty)
          Center(
            child: Text(
              entries.isEmpty
                  ? 'Find your first title in Discover.'
                  : 'No matching titles.',
              style: const TextStyle(color: muted),
            ),
          ),
        for (final e in shown)
          Card(
            color: panel,
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () => edit(e.title),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    SizedBox(width: 60, height: 88, child: Poster(e.title)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            e.title.kind,
                            style: const TextStyle(color: cyan, fontSize: 11),
                          ),
                          Text(
                            '${e.status}${e.score == 0 ? '' : '  ★ ${e.score}'}',
                            style: const TextStyle(color: Color(0xffba9eff)),
                          ),
                          Text(
                            e.title.progressText(e.progress),
                            style: const TextStyle(color: muted),
                          ),
                          if (e.details.section != null)
                            Text(
                                '${e.title.sectionLabel} ${e.details.section}'),
                          if (e.details.percent != null)
                            Text('${e.details.percent}% complete'),
                          if (e.details.platform.isNotEmpty)
                            Text(e.details.platform),
                          if (e.title.total != null)
                            LinearProgressIndicator(
                              value: e.progress / e.title.total!,
                              color: cyan,
                            ),
                        ],
                      ),
                    ),
                    if (e.status != 'Completed' &&
                        e.progress < (e.title.total ?? 999999))
                      IconButton(
                        tooltip: e.title.film
                            ? 'Mark watched'
                            : e.title.game
                                ? 'Add one hour'
                                : 'Add one',
                        icon: Icon(
                          e.title.film
                              ? Icons.check_circle_outline
                              : Icons.add_circle,
                          color: cyan,
                        ),
                        onPressed: () => save(e.next()),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget profile() {
    final rated = entries.where((e) => e.score > 0);
    final stats = {
      'Titles saved': '${entries.length}',
      'Completed': '${entries.where((e) => e.status == 'Completed').length}',
      for (final label in [
        'Episodes watched',
        'Chapters read',
        'Movies watched',
        'Hours played',
      ])
        label:
            '${entries.where((e) => e.title.label == label).fold<int>(0, (n, e) => n + e.progress)}',
      'Average rating': rated.isEmpty
          ? '–'
          : '${(rated.fold<int>(0, (n, e) => n + e.score) / rated.length).toStringAsFixed(1)} / 10',
    };
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Center(child: ClipOval(child: Image.asset(fox, width: 96))),
        gap,
        Text(
          profileData?.username.isNotEmpty == true
              ? '@${profileData!.username}'
              : widget.email.split('@').first,
          style: heading,
          textAlign: TextAlign.center,
        ),
        Text(
          guest ? 'Local library · No account required' : widget.email,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted),
        ),
        if (profileData?.biography.isNotEmpty == true)
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text(profileData!.biography, textAlign: TextAlign.center)),
        if (profiles != null)
          TextButton.icon(
              onPressed: editProfile,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit private profile')),
        gap,
        Card(
          color: panel,
          child: Column(
            children: [
              for (final s in stats.entries)
                ListTile(
                  title: Text(s.key),
                  trailing: Text(
                    s.value,
                    style: const TextStyle(
                      color: cyan,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
        gap,
        if (!guest && AuthStore.useSupabase)
          ListTile(
              leading: const Icon(Icons.cloud_sync_outlined),
              title: const Text('Cloud sync'),
              subtitle: const Text(
                  'Saved on this device. Tap to review and sync changes.'),
              onTap: ready && !writing ? syncLibrary : null)
        else
          const Text(
            'Your list is saved on this device only.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        gap,
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Export library'),
              subtitle: const Text(
                  'JSON includes private notes and history. Choose a secure location.'),
              enabled: !exporting && !writing && entries.isNotEmpty,
              onTap: exportLibrary),
        const AboutTile(),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Settings'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => SettingsScreen(guest: guest))),
        ),
        gap,
        OutlinedButton(
          onPressed: () async {
            try {
              await widget.onLogout();
            } catch (_) {
              if (mounted) toast('Sign out failed. Please retry.');
            }
          },
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}
