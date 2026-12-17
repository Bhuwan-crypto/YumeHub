import '../services/library_index.dart';
import 'expanding_search.dart';
import 'search_delay.dart';
import 'library_removal.dart';
import 'feature_banner.dart';
import 'themes.dart';
import 'music_bar.dart';
import 'station_media.dart'
    show WatchTracking, closeStationMusic, stationTabChanged;
import 'spotlight.dart';
import '../services/ongoing.dart';
import 'dart:convert' show utf8;

import 'profile_tools.dart';
import '../services/xml_import.dart';
import 'episode_alerts.dart';
import 'yume_station.dart' show YumeStation;
import 'everest.dart';
import '../services/everest.dart';
import 'watching_shelf.dart';
import 'railway.dart';
import '../services/rail_catalog.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'about.dart';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show MethodChannel;

import 'profile_editor.dart';
import 'identity_fields.dart';
import '../services/profile.dart';
import '../services/auth.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../services/catalog.dart';
import 'title_editor.dart';
import '../services/library_sync.dart';
import 'sync_screen.dart';
import 'library_activity.dart';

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
  late final Everest journey;
  late final EpisodeAlerts alerts;
  LibraryIndex libraryIndex = LibraryIndex([]);
  List<Entry> get entries => libraryIndex.entries;
  set entries(List<Entry> value) => libraryIndex = LibraryIndex(value);
  Profiles? profiles;
  PrivateProfile? profileData;
  String get displayLabel => guest
      ? 'Guest'
      : profileData?.label ??
          (profiles == null ? widget.email.split('@').first : 'My profile');
  String get handle => guest
      ? 'On this device'
      : profileData?.username.isNotEmpty == true
          ? '@${profileData!.username}'
          : 'View profile';

  final bannerKey = GlobalKey<BannerPictureState>();

  Future<void> openProfileMenu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (profiles != null)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Edit profile'),
              onTap: () => Navigator.pop(context, 'profile'),
            ),
          ListTile(
            leading: const Icon(Icons.panorama_outlined),
            title: const Text('Change banner'),
            onTap: () => Navigator.pop(context, 'banner'),
          ),
        ]),
      ),
    );
    if (!mounted) return;
    if (action == 'profile') await editProfile();
    if (action == 'banner') await bannerKey.currentState?.choose();
  }

  Future<void> editProfile() async {
    final updated = await Navigator.push<PrivateProfile>(
      context,
      MaterialPageRoute(builder: (_) => ProfileEditor(profiles!)),
    );
    if (mounted && updated != null) setState(() => profileData = updated);
  }

  Future<void> loadProfile() async {
    try {
      final value = await profiles!.read();
      if (mounted && profileData == null) setState(() => profileData = value);
      if (value.empty &&
          profiles!.supportsIdentity &&
          await profiles!.draft() != null &&
          mounted &&
          profileData == value) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Review your signup profile before saving it.'),
            action: SnackBarAction(
              label: 'Review',
              onPressed: () {
                if (mounted) editProfile();
              },
            ),
          ),
        );
      }
    } catch (_) {
      // A missing network connection must not block the local library.
    }
  }

  Future<void> syncLibrary() async {
    if (!ready || writing) return;
    final result = await Navigator.push<List<Entry>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            SyncScreen(LibrarySync(shelf, Supabase.instance.client), entries),
      ),
    );
    if (!mounted || result == null) return;
    journey
      ..track(result)
      ..refresh();
    alerts.sync(result);
    setState(() {
      entries = result;
      group = null;
    });
    toast('Library synced');
  }

  bool importing = false;
  Future<void> importList() async {
    if (writing || importing || !ready) return;
    final owner = shelf.owner;
    setState(() => importing = true);
    try {
      final payload = await const MethodChannel('yumehub/library')
          .invokeMethod<String>('importList');
      if (payload == null || !mounted || owner != shelf.owner) return;
      final before = entries;
      final plan = LibraryImport(payload, before);
      final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => ImportPreview(plan, displayLabel)),
      );
      if (!mounted || ok != true || plan.additions.isEmpty) return;
      if (writing || before != entries || owner != shelf.owner) {
        toast('Library changed. Please review the file again.');
        return;
      }
      writing = true;
      try {
        final updated = [...entries, ...plan.additions];
        await shelf.write(updated);
        if (!mounted) return;
        journey.track(updated);
        alerts.sync(updated);
        setState(() => entries = updated);
        goList('All');
        toast('Added ${plan.additions.length} titles');
      } finally {
        writing = false;
      }
    } catch (_) {
      if (mounted) toast('Choose a valid YumeHub JSON or XML list up to 8 MB.');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  bool exporting = false;
  Future<void> exportLibrary() async {
    if (exporting) return;
    setState(() => exporting = true);
    try {
      final format = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text('Export library', style: heading),
                subtitle: Text(
                  'Both formats include private notes and history. Choose a secure location.',
                ),
              ),
              for (final value in ['JSON', 'XML'])
                ListTile(
                  leading: Icon(
                    value == 'JSON' ? Icons.data_object : Icons.code,
                  ),
                  title: Text(value),
                  subtitle: Text('YumeHub-library.${value.toLowerCase()}'),
                  onTap: () => Navigator.pop(context, value),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || format == null) return;
      final xml = format == 'XML';
      final payload = xml ? libraryXmlExport(entries) : libraryExport(entries);
      if (entries.length > 10000 ||
          utf8.encode(payload).length > 8 * 1024 * 1024) {
        toast(
          'This backup exceeds the import limit of 8 MB or 10,000 entries.',
        );
        return;
      }
      final saved = await const MethodChannel('yumehub/library')
          .invokeMethod<bool>(xml ? 'exportXml' : 'export', payload);
      if (mounted && saved == true) toast('Library exported');
    } on FormatException {
      if (mounted) toast('Some text cannot be exported to XML. Choose JSON.');
    } catch (_) {
      if (mounted) toast('Export failed. Choose another location and retry.');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  bool ready = false, failed = false, writing = false;
  int _tab = 0;
  int get tab => _tab;
  set tab(int value) {
    if (_tab == value) return;
    _tab = value;
    stationTabChanged();
  }

  Color get secondary => Theme.of(context).brightness == Brightness.light
      ? Theme.of(context).colorScheme.onSurfaceVariant
      : soft;
  String sort = 'Recent';
  String? group;
  String category = 'All formats', filter = 'All', localQuery = '';
  Search search = (kind: 'All', query: '', page: 0);
  final query = TextEditingController();
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    journey = Everest(shelf.owner)..refresh();
    alerts = EpisodeAlerts(shelf.owner);
    load();
    if (!guest && AuthStore.useSupabase) {
      profiles = Profiles(Supabase.instance.client);
      loadProfile();
    }
  }

  @override
  void dispose() {
    journey.dispose();
    closeStationMusic(shelf.owner);
    alerts.call('stop');
    alerts.dispose();
    listScroll.dispose();
    listDelay.cancel();
    listQuery.dispose();
    query.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await shelf.read();
      final stored = (await SharedPreferences.getInstance()).getStringList(
        pinKey,
      );
      if (mounted) {
        journey.track(data);
        alerts.sync(data);
      }
      if (mounted)
        setState(() {
          entries = data;
          pins = stored ?? [];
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
    await persistEntries(
        updated,
        remove
            ? 'Removed from My List'
            : '${item.title.name}  ·  ${item.status}');
  }

  Future<void> removeList() async {
    if (!ready || writing || importing || entries.isEmpty) return;
    final before = entries;
    final owner = shelf.owner;
    final selected = await chooseRemoval(context, before);
    if (!mounted || selected == null || selected.isEmpty) return;
    if (writing || importing || before != entries || owner != shelf.owner) {
      toast('Library changed. Review your selection again.');
      return;
    }
    final updated =
        before.where((e) => !selected.contains(e.title.kind)).toList();
    await persistEntries(
        updated, 'Removed ${before.length - updated.length} from My List');
  }

  Future<void> persistEntries(List<Entry> updated, String message) async {
    writing = true;
    try {
      await shelf.write(updated);
      if (mounted) {
        journey.track(updated);
        alerts.sync(updated);
        setState(() {
          entries = updated;
          if (!entries.any((e) => e.details.collections.contains(group)))
            group = null;
        });
        toast(message);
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => TitleEditor(
        title: t == null ? null : saved(t)?.title ?? t,
        existing: t == null ? null : saved(t),
        kind: tab == 2 && category != 'All formats'
            ? category
            : search.kind == 'All'
                ? 'Anime'
                : search.kind,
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
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        const MusicBar(),
        NavigationBar(
          height: 70,
          backgroundColor: Theme.of(context).colorScheme.surface,
          animationDuration: const Duration(milliseconds: 240),
          indicatorColor: Theme.of(context).colorScheme.primary.withAlpha(22),
          selectedIndex: tab,
          onDestinationSelected: (i) {
            FocusScope.of(context).unfocus();
            if (tab != i) setState(() => tab = i);
          },
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(
                Icons.home,
                color: Theme.of(context).colorScheme.primary,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(
                Icons.explore,
                color: Theme.of(context).colorScheme.primary,
              ),
              label: 'Explore',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(
                Icons.bookmarks,
                color: Theme.of(context).colorScheme.primary,
              ),
              label: 'My List',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(
                Icons.person,
                color: Theme.of(context).colorScheme.primary,
              ),
              label: 'Profile',
            ),
          ],
        )
      ]),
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
                : _TabMotion(index: tab, children: [
                    () => Consumer(builder: (_, tabRef, __) => home(tabRef)),
                    () =>
                        Consumer(builder: (_, tabRef, __) => discover(tabRef)),
                    () => library(),
                    () => profile()
                  ]),
          ),
        ),
      ),
    );
  }

  final listDelay = SearchDelay();
  final listQuery = TextEditingController();
  final listScroll = ScrollController();
  String? genre;
  bool showFilters = false;
  void goList(String choice) {
    listDelay.cancel();
    listQuery.clear();
    setState(() {
      tab = 2;
      category = 'All formats';
      group = null;
      filter = choice;
      localQuery = '';
      showFilters = false;
    });
    if (listScroll.hasClients) listScroll.jumpTo(0);
  }

  Widget tabs(List<String> names, String active, ValueChanged<String> select) =>
      SizedBox(
          height: 46,
          child: ListView.separated(
              key: PageStorageKey(names.first),
              scrollDirection: Axis.horizontal,
              itemCount: names.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (_, i) {
                final n = names[i];
                return ChoiceChip(
                    label: Text(n),
                    selected: n == active,
                    showCheckmark: false,
                    onSelected: (_) => select(n),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)));
              }));
  String progress(Entry e) {
    final t = e.title;
    if (t.game || t.film) return t.progressText(e.progress);
    return '${e.progress} / ${t.total ?? "?"} ${t.book ? "chapters" : "episodes"}';
  }

  Widget rowFor(Entry e) {
    final t = e.title;
    final done = e.status == 'Completed';
    final canAdd = !done && e.progress < (t.total ?? 999999);
    return InkWell(
      onTap: () => t.id.startsWith('reader:') ||
              t.id.startsWith("custom:") ||
              t.id.startsWith("local:")
          ? edit(t)
          : showTitle(t),
      onLongPress: () => save(
        Entry(
          t,
          e.status,
          e.progress,
          e.score,
          !e.favorite,
          details: e.details,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            SizedBox(width: 76, height: 85, child: Poster(t)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          t.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (e.favorite)
                        const Icon(
                          Icons.favorite,
                          color: Color(0xffff90ad),
                          size: 15,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${t.kind} · ${done ? "Completed" : progress(e)}',
                    style: TextStyle(color: secondary, fontSize: 13),
                  ),
                  ...[
                    if (!e.inProgress && !done ||
                        e.status == t.repeat ||
                        e.score > 0 ||
                        e.details.section != null ||
                        e.details.percent != null)
                      Text(
                        [
                          if (!e.inProgress && !done || e.status == t.repeat)
                            e.status,
                          if (e.details.section != null)
                            '${t.sectionLabel} ${e.details.section}',
                          if (e.details.percent != null)
                            '${e.details.percent}%',
                          if (e.score > 0) '★ ${e.score}',
                        ].join(' · '),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                        ),
                      ),
                    if (e.details.collections.isNotEmpty ||
                        e.details.platform.isNotEmpty)
                      Text(
                        [
                          if (e.details.platform.isNotEmpty) e.details.platform,
                          ...e.details.collections,
                        ].join(' · '),
                        style: TextStyle(color: secondary, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (e.progressFraction >= 0) ...[
                      const SizedBox(height: 9),
                      meter(e.progressFraction),
                    ],
                  ],
                ],
              ),
            ),
            if (canAdd)
              IconButton(
                tooltip: t.game
                    ? 'Add one hour'
                    : t.film
                        ? 'Mark watched'
                        : 'Add one',
                onPressed: () => save(e.next()),
                style: IconButton.styleFrom(
                    backgroundColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    foregroundColor:
                        Theme.of(context).colorScheme.onPrimaryContainer),
                icon: const Icon(Icons.add),
              )
            else
              SizedBox(
                width: 48,
                child: Icon(
                  done ? Icons.check : Icons.edit_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget meter(double value) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LinearProgressIndicator(
          value: value,
          color: Theme.of(context).colorScheme.primary,
          backgroundColor: const Color(0xff433d52),
          minHeight: 5,
        ),
      );
  Widget posters(List<TitleInfo> items, {bool names = true}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < 3; i++)
            Expanded(
              child: i >= items.length
                  ? const SizedBox()
                  : Padding(
                      padding: EdgeInsets.only(
                        left: i == 0 ? 0 : 5,
                        right: i == 2 ? 0 : 5,
                      ),
                      child: InkWell(
                        onTap: () => showTitle(items[i]),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AspectRatio(
                              aspectRatio: names ? .8 : 1.44,
                              child: Poster(items[i]),
                            ),
                            if (names) ...[
                              const SizedBox(height: 5),
                              Text(
                                items[i].name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
        ],
      );
  void showTitle(TitleInfo title, {bool live = false}) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Spotlight(
                title, () => saved(title), () => edit(title), save,
                live: live)));
  }

  Widget home(WidgetRef tabRef) {
    final current = entries.where((e) => e.inProgress).firstOrNull;
    final watching = entries
        .where((e) => e.status == 'Watching' || e.status == 'Rewatching')
        .toList(growable: false);
    final feed = tabRef.watch(liveTitles);
    return RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(liveTitles);
          try {
            await ref.read(liveTitles.future);
          } catch (_) {}
        },
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => tab = 3),
                      child: Row(
                        children: [
                          ProfileAvatar(profileData?.photo, radius: 23),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayLabel,
                                  style: heading,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  handle,
                                  style: TextStyle(color: secondary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  EpisodeBell(alerts),
                ],
              ),
              gap,
              YumeStation(
                  owner: shelf.owner,
                  tracking: WatchTracking(() => entries, (t) => edit(t))),
              gap,
              JourneyBanner(
                  backdrop: _themeBanner(landscape: true),
                  title: current?.title.name,
                  caption: current == null ? '' : progress(current),
                  progress: current?.progressFraction ?? -1,
                  open: () {
                    if (current == null) {
                      setState(() => tab = 1);
                    } else {
                      showTitle(current.title);
                    }
                  },
                  edit: current == null ? null : () => edit(current.title)),
              gap,
              Row(
                children: [
                  const Expanded(child: Text('Watching List', style: heading)),
                  TextButton(
                    onPressed: () => goList('Watching'),
                    child: Text(
                      'See all',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary),
                    ),
                  ),
                ],
              ),
              if (watching.isEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Find a show to start watching'),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: () => setState(() => tab = 1),
                ),
              if (watching.isNotEmpty)
                WatchingShelf(
                  shows: watching,
                  onEdit: (e) => showTitle(e.title),
                  onAdvance: (e) => save(e.next()),
                ),
              space,
              WeekRoute(entries, openActivity),
              space,
              const Text('Airing & ongoing', style: heading),
              const SizedBox(height: 12),
              feed.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => TextButton(
                      onPressed: () => ref.invalidate(liveTitles),
                      child: const Text('Catalog unavailable · Retry')),
                  data: (items) => LayoutBuilder(builder: (context, b) {
                        final width =
                            ((b.maxWidth - 20) / 3).clamp(86.0, 174.0);
                        return SizedBox(
                            height: width * 1.55,
                            child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: items.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (_, i) {
                                  final t = items[i];
                                  return InkWell(
                                      onTap: () => showTitle(t, live: true),
                                      child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: SizedBox(
                                              width: width,
                                              child: Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    Poster(t),
                                                    const DecoratedBox(
                                                        decoration: BoxDecoration(
                                                            gradient: LinearGradient(
                                                                begin: Alignment
                                                                    .topCenter,
                                                                end: Alignment
                                                                    .bottomCenter,
                                                                colors: [
                                                          Colors.transparent,
                                                          Colors.black
                                                        ],
                                                                stops: [
                                                          .38,
                                                          1
                                                        ]))),
                                                    Positioned(
                                                        bottom: 9,
                                                        left: 5,
                                                        right: 5,
                                                        child:
                                                            Column(children: [
                                                          Text(t.name,
                                                              textAlign:
                                                                  TextAlign
                                                                      .center,
                                                              maxLines: 2,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold)),
                                                          Text(t.kind,
                                                              style: const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 12))
                                                        ]))
                                                  ]))));
                                }));
                      })),
              const SizedBox(height: 10),
              Text('Kitsu  •  TVmaze · CC BY-SA',
                  style: TextStyle(fontSize: 11, color: secondary))
            ]));
  }

  Widget _themeBanner({bool landscape = false}) =>
      ValueListenableBuilder<StationTheme>(
          valueListenable: themeChoice,
          builder: (_, choice, __) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: SizedBox.expand(
                  key: ValueKey(choice),
                  child: Scenery(
                      choice: !landscape
                          ? choice
                          : switch (choice) {
                              StationTheme.pearl => StationTheme.snow,
                              StationTheme.sage => StationTheme.forest,
                              StationTheme.petal => StationTheme.sakura,
                              StationTheme.linen => StationTheme.amber,
                              _ => choice
                            }))));
  Widget discover(WidgetRef tabRef) {
    final games = search.kind == 'Games';
    final feed = exploreFeed((search: search, genre: genre));
    final data = tabRef.watch(feed);
    final landing = search.kind == 'All' && search.query.isEmpty;
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: SizedBox(
                        height: 148,
                        child: Stack(fit: StackFit.expand, children: [
                          _themeBanner(),
                          const DecoratedBox(
                              decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                Color(0x99070922),
                                Color(0x20070922)
                              ]))),
                          Padding(
                              padding: const EdgeInsets.all(14),
                              child: Align(
                                  alignment: Alignment.topCenter,
                                  child: ExpandingSearch(
                                      controller: query,
                                      hint: 'Search titles',
                                      leading: Row(children: [
                                        Expanded(
                                            child: Text('Explore',
                                                style: railTitle.copyWith(
                                                    color: Colors.white))),
                                        IconButton.filledTonal(
                                            tooltip: 'Add a title',
                                            onPressed: () => edit(),
                                            icon: const Icon(Icons.add))
                                      ]),
                                      onClear: () {
                                        genre = null;
                                        find();
                                      },
                                      onSubmit: () {
                                        genre = null;
                                        find();
                                      })))
                        ]))),
                const SizedBox(height: 10),
                tabs(['All', ...kinds], search.kind, (k) {
                  genre = null;
                  find(kind: k);
                }),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        genre ??
                            (search.query.isNotEmpty
                                ? 'Search results'
                                : landing
                                    ? 'Trending'
                                    : 'Explore ${search.kind}'),
                        style: heading,
                      ),
                    ),
                    if (genre != null)
                      IconButton(
                        tooltip: 'Clear genre',
                        onPressed: () {
                          genre = null;
                          find(kind: 'All');
                        },
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                gap,
                if (landing) ...[
                  data.when(
                    data: (items) => items.isEmpty
                        ? const Text('No results')
                        : posters(items.take(3).toList()),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => TextButton(
                      onPressed: () => ref.invalidate(feed),
                      child: const Text('Catalog unavailable · Retry'),
                    ),
                  ),
                  space,
                  const Text('Anime by genre', style: heading),
                  const SizedBox(height: 10),
                  SizedBox(
                      height: 68,
                      child: ListView(
                          key: const PageStorageKey('genres'),
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final item in [
                              ('Action', Icons.bolt_outlined),
                              ('Fantasy', Icons.castle_outlined),
                              ('Romance', Icons.favorite_border),
                              ('Mystery', Icons.search),
                              ('Comedy', Icons.sentiment_satisfied_alt),
                              ('Sports', Icons.sports_soccer)
                            ])
                              Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Material(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primaryContainer
                                          .withAlpha(128),
                                      borderRadius: BorderRadius.circular(16),
                                      child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          onTap: () {
                                            query.clear();
                                            genre = item.$1;
                                            find(kind: 'Anime');
                                          },
                                          child: SizedBox(
                                              width: 104,
                                              child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Icon(item.$2,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .primary),
                                                    const SizedBox(height: 4),
                                                    Text(item.$1)
                                                  ])))))
                          ])),
                  space,
                  const Text('More to explore', style: heading),
                ],
                Text(
                  search.kind == 'All'
                      ? 'Kitsu · Cinemeta · Steam · TVmaze • CC BY-SA'
                      : 'Catalog by ${providerName(search.kind)}',
                  style: TextStyle(color: secondary, fontSize: 11),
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
                  onPressed: () => ref.invalidate(feed),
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
                    itemCount: landing
                        ? (items.length - 3).clamp(0, items.length)
                        : items.length,
                    itemBuilder: (_, i) {
                      final t = items[landing ? i + 3 : i];
                      return InkWell(
                        onTap: () => showTitle(t),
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
                              style: TextStyle(
                                fontSize: 12,
                                color: secondary,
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

  Future<void> openActivity() async {
    if (writing || !ready) return;
    final selected = await Navigator.push<TitleInfo>(
      context,
      MaterialPageRoute(builder: (_) => LibraryActivity(entries)),
    );
    if (mounted && selected != null) await edit(selected);
  }

  Widget library() {
    final shown = libraryIndex.select(
        query: localQuery,
        category: category,
        filter: filter,
        sort: sort,
        group: group);
    final groups = libraryIndex.groups;
    void refresh() =>
        setState(() => localQuery = listQuery.text.toLowerCase().trim());
    return ListView.builder(
      controller: listScroll,
      padding: const EdgeInsets.all(16),
      itemCount: shown.length + 1,
      itemBuilder: (_, i) {
        if (i > 0)
          return Column(children: [
            if (i > 1) const Divider(height: 1),
            rowFor(shown[i - 1])
          ]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('My List', style: railTitle)),
                IconButton(
                  tooltip: 'Activity history',
                  icon: const Icon(Icons.history),
                  onPressed: openActivity,
                ),
                IconButton(
                  tooltip: 'Add a title',
                  onPressed: () => edit(),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(children: [
              for (final stat in [
                ('All', entries.length),
                ('In progress', libraryIndex.active),
                ('Completed', libraryIndex.completed)
              ])
                Expanded(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Material(
                            color: filter == stat.$1
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainer,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => setState(() => filter = stat.$1),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12, horizontal: 3),
                                    child: Column(children: [
                                      Text('${stat.$2}', style: heading),
                                      FittedBox(
                                          child: Text(stat.$1,
                                              style: const TextStyle(
                                                  fontSize: 12)))
                                    ]))))))
            ]),
            gap,
            Row(
              children: [
                Expanded(
                    child: ExpandingSearch(
                        controller: listQuery,
                        hint: 'Search my list',
                        onChanged: (_) => listDelay.schedule(refresh),
                        onClear: () {
                          listDelay.cancel();
                          refresh();
                        },
                        onSubmit: () {
                          listDelay.cancel();
                          refresh();
                        })),
                IconButton(
                  tooltip: 'Filters and sorting',
                  onPressed: () => setState(() => showFilters = !showFilters),
                  icon: Icon(
                    Icons.tune,
                    color: showFilters ||
                            group != null ||
                            category != 'All formats' ||
                            sort != 'Recent'
                        ? Theme.of(context).colorScheme.primary
                        : secondary,
                  ),
                ),
              ],
            ),
            gap,
            tabs([
              'Favorites',
              'Planned',
              'Watching',
              'Reading',
              'Playing',
              'Paused',
              'Repeating',
              'Dropped',
            ], filter, (v) => setState(() => filter = v == filter ? 'All' : v)),
            if (category != 'All formats' || group != null || sort != 'Recent')
              Wrap(spacing: 6, children: [
                if (category != 'All formats')
                  InputChip(
                      label: Text(category),
                      onDeleted: () =>
                          setState(() => category = 'All formats')),
                if (group != null)
                  InputChip(
                      label: Text(group!),
                      onDeleted: () => setState(() => group = null)),
                if (sort != 'Recent')
                  InputChip(
                      label: Text(sort),
                      onDeleted: () => setState(() => sort = 'Recent'))
              ]),
            if (showFilters) ...[
              DropdownButtonFormField<String>(
                initialValue: sort,
                decoration: const InputDecoration(labelText: 'Sort by'),
                items: [
                  for (final v in ['Recent', 'Score', 'Title', 'Progress'])
                    DropdownMenuItem(value: v, child: Text(v)),
                ],
                onChanged: (v) => setState(() => sort = v!),
              ),
              gap,
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Format'),
                items: [
                  for (final v in ['All formats', ...kinds])
                    DropdownMenuItem(value: v, child: Text(v)),
                ],
                onChanged: (v) => setState(() => category = v!),
              ),
              gap,
              if (groups.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey(group),
                  initialValue: group ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Collection'),
                  items: [
                    for (final v in ['', ...groups])
                      DropdownMenuItem(
                        value: v,
                        child: Text(
                          v.isEmpty ? 'All collections' : v,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => group = v == '' ? null : v),
                ),
              TextButton(
                onPressed: () {
                  sort = 'Recent';
                  goList('All');
                },
                child: const Text('Reset filters'),
              ),
            ],
            if (shown.isEmpty)
              Text(
                entries.isEmpty
                    ? 'Add your first title in Explore.'
                    : 'No matching titles.',
                style: TextStyle(color: secondary),
              ),
            if (shown.isNotEmpty)
              Text(
                '${shown.length} of ${entries.length} titles',
                style: TextStyle(color: secondary, fontSize: 12),
              ),
          ],
        );
      },
    );
  }

  List<String> pins = [];
  String get pinKey => 'pins.v1.${shelf.owner}';
  Future<void> pickPins(List<Entry> favorites) async {
    if (favorites.isEmpty) {
      goList('All');
      return;
    }
    final selection = pins
        .where((id) => favorites.any((e) => e.title.id == id))
        .take(3)
        .toList();
    final value = await showModalBottomSheet<List<String>>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) => StatefulBuilder(
        builder: (context, change) => SafeArea(
          child: Column(
            children: [
              ListTile(
                title: const Text('Pin up to three favorites'),
                trailing: TextButton(
                  onPressed: () => Navigator.pop(context, selection),
                  child: const Text('Save'),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final e in favorites)
                      CheckboxListTile(
                        value: selection.contains(e.title.id),
                        title: Text(e.title.name),
                        onChanged: (v) => change(() {
                          if (v != true) {
                            selection.remove(e.title.id);
                          } else if (selection.length < 3) {
                            selection.add(e.title.id);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (value == null || !mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setStringList(pinKey, value))
        throw StateError('storage');
      if (mounted) setState(() => pins = value);
    } catch (_) {
      if (mounted) toast('Could not save pins.');
    }
  }

  Widget profile() {
    final rated = entries.where((e) => e.score > 0);
    final stats = {
      'Titles saved': '${entries.length}',
      'In progress': '${libraryIndex.active}',
      'Favorite titles': '${entries.where((e) => e.favorite).length}',
      'Collections':
          '${entries.expand((e) => e.details.collections).toSet().length}',
      'Completed': '${libraryIndex.completed}',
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
    final favorites = entries.where((e) => e.favorite).toList();
    final pinned = [
      for (final id in pins) ...favorites.where((e) => e.title.id == id),
    ];
    final visible =
        pins.isEmpty ? favorites.take(3).toList() : pinned.take(3).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        Stack(
          children: [
            Positioned.fill(
              child: BannerPicture(shelf.owner, key: bannerKey),
            ),
            if (Theme.of(context).brightness == Brightness.light)
              Positioned.fill(
                  child: IgnorePointer(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                    Colors.transparent,
                    Theme.of(context).scaffoldBackgroundColor
                  ],
                                  stops: const [
                    .48,
                    .91
                  ]))))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 14, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Image.asset('assets/images/kitsune.png',
                          width: 28, height: 28, excludeFromSemantics: true),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Profile',
                          style: TextStyle(
                            color: Colors.white,
                            letterSpacing: .3,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).width * .38)
                        .clamp(112.0, 220.0)
                        .toDouble(),
                  ),
                  Row(
                    children: [
                      ProfileAvatar(profileData?.photo, radius: 33),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayLabel,
                              style: railTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              handle,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Profile options',
                        onPressed: openProfileMenu,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (profileData?.biography.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(profileData!.biography),
                ),
              gap,
              Ticket(stats),
              gap,
              EverestCard(journey),
              space,
              WeekRoute(entries, openActivity, detailed: true),
              gap,
              Row(
                children: [
                  const Expanded(
                    child: Text('Pinned favorites', style: heading),
                  ),
                  IconButton(
                    tooltip: 'Choose favorites',
                    icon: Icon(
                      Icons.push_pin_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    onPressed: () => pickPins(favorites),
                  ),
                ],
              ),
              if (visible.isEmpty)
                TextButton(
                  onPressed: () => goList('All'),
                  child: const Text('Hold a title in My List to favorite it'),
                )
              else
                Row(
                  children: [
                    for (final item in visible)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => showTitle(item.title),
                          child: Container(
                            margin: const EdgeInsets.all(4),
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: const Color(0xffddcdbb),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: AspectRatio(
                              aspectRatio: .87,
                              child: Poster(item.title),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              gap,
              ExpansionTile(
                key: const PageStorageKey('profile-stats'),
                title: const Text('Library statistics'),
                children: [
                  for (final s in stats.entries)
                    ListTile(
                      title: Text(s.key),
                      trailing: Text(
                        s.value,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Activity history'),
                subtitle: const Text('View updates by date and format'),
                onTap: openActivity,
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SettingsScreen(
                        guest: guest,
                        identity: () => (
                              name: displayLabel,
                              handle: handle,
                              photo: profileData?.photo
                            ),
                        edit: profiles == null ? null : editProfile,
                        sync: !guest && AuthStore.useSupabase
                            ? syncLibrary
                            : null,
                        readList: !kIsWeb &&
                                defaultTargetPlatform == TargetPlatform.android
                            ? importList
                            : null,
                        writeList: exportLibrary,
                        removeList: removeList,
                        canExport: () => entries.isNotEmpty),
                  ),
                ),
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
          ),
        ),
      ],
    );
  }
}

class _TabMotion extends StatefulWidget {
  final int index;
  final List<Widget Function()> children;
  const _TabMotion({required this.index, required this.children});
  @override
  State<_TabMotion> createState() => _TabMotionState();
}

class _TabMotionState extends State<_TabMotion>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 310), value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && previous != null)
        setState(() {
          previous = null;
          outgoing = null;
        });
    });
  // Keep the outgoing tree only for the duration of the transition.
  Widget? outgoing, active;
  final storage = PageStorageBucket();
  int? previous;
  @override
  void didUpdateWidget(_TabMotion old) {
    super.didUpdateWidget(old);
    final oldActive = active;
    active = null;
    if (widget.index == old.index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      previous = null;
      outgoing = null;
      motion.value = 1;
    } else {
      previous = old.index;
      outgoing = oldActive;
      motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageStorage(
      bucket: storage,
      child: ClipRect(
          child: Stack(fit: StackFit.expand, children: [
        for (int i = 0; i < widget.children.length; i++) pane(i)
      ])));
  Widget pane(int i) {
    final selected = i == widget.index;
    final visible = selected || previous == i;
    if (!visible) return const SizedBox.shrink();
    final content = selected
        ? (active ??= widget.children[i]())
        : (outgoing ??= widget.children[i]());
    return KeyedSubtree(
        key: PageStorageKey<int>(i),
        child: IgnorePointer(
            ignoring: !selected,
            child: ExcludeSemantics(
                excluding: !selected,
                child: AnimatedBuilder(
                    animation: motion,
                    child: RepaintBoundary(child: content),
                    builder: (_, child) {
                      final t = motion.value;
                      // Keep the same subtree at rest so search focus and scroll state survive.
                      final fade = selected
                          ? const Interval(.14, .85, curve: Curves.easeOut)
                              .transform(t)
                          : 1 -
                              const Interval(0, .47, curve: Curves.easeIn)
                                  .transform(t);
                      final travel = selected
                          ? 1 - Curves.easeOutCubic.transform(t)
                          : Curves.easeIn.transform(t);
                      return Opacity(
                          opacity: fade,
                          child: Transform.translate(
                              offset: Offset(0, (selected ? 20 : -16) * travel),
                              child: child));
                    }))));
  }
}
