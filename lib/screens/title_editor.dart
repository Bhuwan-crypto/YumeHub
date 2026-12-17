import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'tracking_fields.dart';
import '../services/catalog.dart';

class Poster extends StatelessWidget {
  final TitleInfo title;
  const Poster(this.title, {super.key});
  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
          child: Icon(
              title.book
                  ? Icons.menu_book_outlined
                  : title.game
                      ? Icons.sports_esports_outlined
                      : Icons.movie_outlined,
              color: Theme.of(context).colorScheme.primary)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: title.cover.isEmpty
          ? fallback
          : Image.network(
              title.cover,
              cacheWidth: 420,
              fit: title.game ? BoxFit.contain : BoxFit.cover,
              errorBuilder: (_, error, stack) => fallback,
            ),
    );
  }
}

class TitleEditor extends StatefulWidget {
  final TitleInfo? title;
  final Entry? existing;
  final String kind;
  const TitleEditor({super.key, this.title, this.existing, required this.kind});
  @override
  State<TitleEditor> createState() => _TitleEditorState();
}

class _TitleEditorState extends State<TitleEditor> {
  late String kind = widget.title?.kind ?? widget.kind;
  TitleInfo? enriched;
  final client = http.Client();
  @override
  void initState() {
    super.initState();
    if (widget.title?.ended == true) loadTotal(widget.title!);
  }

  Future<void> loadTotal(TitleInfo title) async {
    try {
      final full = await details(title, client);
      if (!mounted ||
          full.total == null ||
          (int.tryParse(count.text) ?? 0) > full.total!) return;
      setState(() {
        enriched = full;
        total.text = full.total.toString();
      });
    } catch (_) {
      /* An unknown total still permits offline progress updates. */
    }
  }

  late final name = TextEditingController(text: widget.title?.name);
  late final total = TextEditingController(
    text: widget.title?.total?.toString(),
  );
  late final count = TextEditingController(
    text: (widget.existing?.progress ?? 0).toString(),
  );
  late String status = widget.existing?.status ?? info.plan;
  late int score = widget.existing?.score ?? 0;
  late bool favorite = widget.existing?.favorite ?? false;
  late final draft =
      TrackingDraft(widget.existing?.details ?? const TrackingDetails());
  String? error;
  bool confirm = false;
  late final id = 'custom:${DateTime.now().microsecondsSinceEpoch}';
  TitleInfo get info =>
      enriched ??
      widget.title ??
      TitleInfo(
        id,
        name.text.trim(),
        kind,
        kind == 'Movies'
            ? 1
            : kind == 'Games'
                ? null
                : int.tryParse(total.text),
      );
  @override
  void dispose() {
    draft.dispose();
    client.close();
    name.dispose();
    total.dispose();
    count.dispose();
    super.dispose();
  }

  void submit() {
    final t = info;
    final n =
        t.film ? (status == 'Completed' ? 1 : 0) : int.tryParse(count.text);
    if (t.name.isEmpty) {
      setState(() => error = 'Enter a title.');
      return;
    }
    if (total.text.isNotEmpty && (t.total == null || t.total! < 1)) {
      setState(() => error = 'Enter a positive total or leave it blank.');
      return;
    }
    if (n == null || n < 0 || (t.total != null && n > t.total!)) {
      setState(() => error = 'Check your progress against the total.');
      return;
    }
    final finished = status == 'Completed' || n == t.total;
    late final TrackingDetails metadata;
    try {
      metadata = draft.value(t, finished);
    } on FormatException catch (e) {
      setState(() => error = e.message);
      return;
    }
    final entry = Entry(
      t,
      finished
          ? 'Completed'
          : n > 0 && status == t.plan
              ? t.active
              : status,
      finished ? t.total ?? n : n,
      score,
      favorite,
      details: metadata,
    );
    Navigator.pop(context, (item: entry, remove: false));
  }

  @override
  Widget build(BuildContext context) {
    final t = info;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (widget.title != null) ...[
                SizedBox(width: 70, height: 96, child: Poster(t)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  widget.title?.name ?? 'Add a title',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 21,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => favorite = !favorite),
                tooltip: 'Favorite',
                icon: Icon(
                  favorite ? Icons.favorite : Icons.favorite_border,
                  color: pink,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: 'Close',
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          if (widget.title == null) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final k in kinds)
                  ChoiceChip(
                    label: Text(k),
                    selected: kind == k,
                    onSelected: (_) => setState(() {
                      kind = k;
                      total.clear();
                      count.text = "0";
                      status = info.plan;
                    }),
                  ),
              ],
            ),
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 10),
            if (!t.game && !t.film)
              TextField(
                controller: total,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Total (optional)',
                ),
              ),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              [
                t.kind,
                if (t.year != '') t.year,
                if (!t.game && !t.film) '${t.total ?? '?'} ${t.unit}',
              ].join('  •  '),
              style: const TextStyle(color: cyan),
            ),
            if (t.id.startsWith('tv:'))
              SelectableText(
                'TVmaze • CC BY-SA 4.0\nhttps://www.tvmaze.com/shows/${t.id.split(':').last}',
                style: const TextStyle(fontSize: 11),
              ),
            if (t.summary.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Synopsis'),
                children: [Text(t.summary)],
              ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            children: [
              for (final label in [
                t.plan,
                t.active,
                t.repeat,
                'Completed',
                'Paused',
                'Dropped',
              ])
                ChoiceChip(
                  selectedColor: purple,
                  showCheckmark: false,
                  label: Text(label),
                  selected: status == label,
                  onSelected: (_) => setState(() {
                    if (label == t.repeat && status != label) {
                      count.text = '0';
                      draft.finished = null;
                      draft.started = null;
                      draft.section.clear();
                      if (t.game) draft.percent.text = '0';
                    }
                    if (label != 'Completed') draft.finished = null;
                    status = label;
                    if (label == 'Completed' && info.total != null)
                      count.text = info.total.toString();
                    if (label == t.plan) count.text = '0';
                    if (label == t.active &&
                        count.text == info.total?.toString()) count.text = '0';
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (!t.film)
            TextField(
              controller: count,
              keyboardType: TextInputType.number,
              onChanged: (_) {
                if (status == 'Completed' || status == t.plan)
                  setState(() => status = t.active);
              },
              decoration: InputDecoration(labelText: t.label),
            ),
          const SizedBox(height: 12),
          Text(score == 0 ? 'Not rated' : 'Your score  •  $score / 10'),
          Slider(
            value: score.toDouble(),
            min: 0,
            max: 10,
            divisions: 10,
            onChanged: (v) => setState(() => score = v.round()),
          ),
          TrackingFields(
              draft: draft,
              title: t,
              done: status == 'Completed',
              history: widget.existing?.details.history ?? const []),
          if (error != null) Text(error!, style: const TextStyle(color: pink)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: purple,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 50),
            ),
            onPressed: submit,
            child: Text(
              widget.existing == null ? 'Add to My List' : 'Save changes',
            ),
          ),
          if (widget.existing != null)
            TextButton(
              onPressed: () {
                if (!confirm) {
                  setState(() => confirm = true);
                  return;
                }
                Navigator.pop(context, (item: widget.existing!, remove: true));
              },
              child: Text(
                confirm ? 'Confirm removal' : 'Remove from list',
                style: const TextStyle(color: pink),
              ),
            ),
        ],
      ),
    );
  }
}
