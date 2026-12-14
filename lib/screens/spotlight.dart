import 'package:material_ui/material_ui.dart';

import '../services/catalog.dart';
import '../services/ongoing.dart';
import 'title_editor.dart';
import 'themes.dart';

class Spotlight extends StatefulWidget {
  final TitleInfo title;
  final Entry? Function() current;
  final Future<void> Function() edit;
  final Future<void> Function(Entry) save;
  final bool live;
  const Spotlight(this.title, this.current, this.edit, this.save,
      {this.live = false, super.key});
  @override
  State<Spotlight> createState() => _SpotlightState();
}

class _SpotlightState extends State<Spotlight> {
  late final extra = fetchExtras(widget.title);
  bool busy = false;
  Future<void> change(bool heart) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final t = widget.title;
      final old = widget.current();
      if (heart) {
        await widget.save(Entry(t, old?.status ?? t.plan, old?.progress ?? 0,
            old?.score ?? 0, !(old?.favorite ?? false),
            details: old?.details ?? const TrackingDetails()));
      } else {
        await widget.edit();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.title;
    final item = widget.current();
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: FutureBuilder<TitleExtras>(
                        future: extra,
                        builder: (context, snap) {
                          final data = snap.data ?? const TitleExtras();
                          final art = data.art.isNotEmpty ? data.art : t.cover;
                          final status = data.status.isNotEmpty
                              ? data.status
                              : widget.live
                                  ? (t.book ? 'Publishing' : 'Airing')
                                  : item?.status ?? '';
                          return ListView(
                              padding: const EdgeInsets.only(bottom: 30),
                              children: [
                                AspectRatio(
                                    aspectRatio: 1.46,
                                    child:
                                        Stack(fit: StackFit.expand, children: [
                                      if (art.isEmpty)
                                        const Scenery()
                                      else
                                        Image.network(art,
                                            alignment: const Alignment(0, -.42),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Poster(t)),
                                      const Positioned(
                                          left: 12,
                                          top: 10,
                                          child: CircleAvatar(
                                              backgroundColor: Colors.black54,
                                              child: BackButton(
                                                  color: Colors.white)))
                                    ])),
                                Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(t.name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 27)),
                                          const SizedBox(height: 8),
                                          Wrap(spacing: 12, children: [
                                            if (status.isNotEmpty)
                                              Text('●  $status',
                                                  style: TextStyle(
                                                      color: primary)),
                                            if (data.rating.isNotEmpty)
                                              Text('⭐  ${data.rating}'),
                                            if (t.year.isNotEmpty) Text(t.year)
                                          ]),
                                          const SizedBox(height: 8),
                                          Text(t.kind),
                                          if (data.genres.isNotEmpty)
                                            Wrap(spacing: 6, children: [
                                              for (final g in data.genres)
                                                Chip(label: Text(g))
                                            ]),
                                          const SizedBox(height: 16),
                                          Row(children: [
                                            Expanded(
                                                child: FilledButton.icon(
                                                    onPressed: busy
                                                        ? null
                                                        : () => change(false),
                                                    icon: Icon(item == null
                                                        ? Icons.add
                                                        : Icons.edit_outlined),
                                                    label: Text(item == null
                                                        ? 'Add to My List'
                                                        : 'Edit progress'))),
                                            const SizedBox(width: 10),
                                            IconButton.outlined(
                                                tooltip: 'Favourite',
                                                onPressed: busy
                                                    ? null
                                                    : () => change(true),
                                                icon: Icon(
                                                    item?.favorite == true
                                                        ? Icons.favorite
                                                        : Icons.favorite_border,
                                                    color: primary))
                                          ]),
                                          const SizedBox(height: 16),
                                          Text(
                                              t.summary.isEmpty
                                                  ? 'No synopsis available.'
                                                  : t.summary,
                                              style: const TextStyle(
                                                  height: 1.45)),
                                          const SizedBox(height: 14),
                                          Text(providerName(t.kind),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall),
                                          if (snap.connectionState ==
                                              ConnectionState.waiting)
                                            const LinearProgressIndicator(),
                                          if (!t.game) ...[
                                            const Divider(height: 32),
                                            _Characters(t)
                                          ]
                                        ])),
                              ]);
                        })))));
  }
}

class _Characters extends StatefulWidget {
  final TitleInfo title;
  const _Characters(this.title);
  @override
  State<_Characters> createState() => _CharactersState();
}

class _CharactersState extends State<_Characters> {
  late Future<List<CastMember>> cast = fetchCharacters(widget.title);
  @override
  Widget build(BuildContext context) {
    final t = widget.title;
    final source = t.film
        ? 'Wikidata'
        : t.id.startsWith('mal:')
            ? 'Jikan'
            : providerName(t.kind);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Characters', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      FutureBuilder<List<CastMember>>(
          future: cast,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const LinearProgressIndicator();
            if (snapshot.hasError)
              return TextButton.icon(
                  icon: const Icon(Icons.refresh),
                  onPressed: () => setState(() => cast = fetchCharacters(t)),
                  label: const Text('Characters unavailable · Retry'));
            final people = snapshot.data ?? [];
            if (people.isEmpty)
              return const Text('No characters listed for this title yet.');
            return Column(children: [
              for (final person in people)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ClipOval(
                        child: SizedBox.square(
                            dimension: 50, child: portrait(person))),
                    title: Text(person.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: person.role.isEmpty ? null : Text(person.role)),
              Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Characters · $source',
                      style: Theme.of(context).textTheme.bodySmall))
            ]);
          })
    ]);
  }

  Widget portrait(CastMember person) {
    final fallback = CircleAvatar(
        child: Text(person.name.trim().isEmpty
            ? '?'
            : person.name.trim().characters.first.toUpperCase()));
    return person.image.isEmpty
        ? fallback
        : Image.network(person.image,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            cacheWidth: 150,
            errorBuilder: (_, __, ___) => fallback);
  }
}
