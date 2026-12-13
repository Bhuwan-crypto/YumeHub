import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';
import '../services/library_sync.dart';

class SyncScreen extends StatefulWidget {
  final LibrarySync service;
  final List<Entry> entries;
  const SyncScreen(this.service, this.entries, {super.key});
  @override
  State<SyncScreen> createState() => _SyncState();
}

class _SyncState extends State<SyncScreen> {
  LibraryMerge? merge;
  int? revision;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    preview();
  }

  Future<void> preview() async {
    setState(() {
      error = null;
      merge = null;
    });
    try {
      final plan = await widget.service.preview(widget.entries);
      if (mounted)
        setState(() {
          merge = plan.merge;
          revision = plan.revision;
        });
    } catch (_) {
      if (mounted)
        setState(() => error =
            'Cloud unavailable. Check your connection and account. Your device library is unchanged.');
    }
  }

  Future<void> apply() async {
    if (busy) return;
    final entries = merge!.result();
    setState(() => busy = true);
    try {
      await widget.service.commit(revision, entries);
      if (mounted) {
        setState(() => busy = false);
        Navigator.pop(context, entries);
      }
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error =
              'Sync could not be confirmed. Refresh the preview to check both copies.';
        });
    }
  }

  String label(Entry? item) => item == null
      ? 'Absent'
      : '${item.status} · ${item.title.progressText(item.progress)} · ${item.score}/10${item.favorite ? " ♥" : ""}\n${item.details.notes}';
  Widget change(String id) {
    final diff = merge!.changes[id]!;
    final choice = merge!.choices[id];
    final result = choice == true ? diff.device : diff.cloud;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((diff.device ?? diff.cloud)!.title.name,
                  style: Theme.of(context).textTheme.titleMedium),
              Text('Device · ${label(diff.device)}'),
              Text('Cloud · ${label(diff.cloud)}'),
              if (merge!.conflicts.contains(id))
                Wrap(spacing: 8, children: [
                  for (final side in [true, false])
                    ChoiceChip(
                        label: Text(side ? 'Keep device' : 'Keep cloud'),
                        selected: choice == side,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => merge!.choices[id] = side))
                ]),
              Text(
                  choice == null
                      ? 'Choose a version'
                      : result == null
                          ? 'Remove from both libraries'
                          : choice
                              ? 'Upload device copy'
                              : 'Download cloud copy',
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.primary)),
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final ids = merge?.changes.keys.toList() ?? [];
    return PopScope(
        canPop: !busy,
        child: Scaffold(
            appBar: AppBar(
                title: const Text('Cloud sync'),
                automaticallyImplyLeading: !busy),
            body: SafeArea(
                child: Column(children: [
              const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'Review changes before syncing your entire library, including private notes and history, with your Supabase account. Each choice keeps one complete version.')),
              if (error != null) ...[
                Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
                TextButton(
                    onPressed: preview, child: const Text('Refresh preview'))
              ] else if (merge == null || busy)
                const LinearProgressIndicator()
              else ...[
                if (ids.isEmpty) const Text('Both libraries match.'),
                Expanded(
                    child: ListView.builder(
                        itemCount: ids.length,
                        itemBuilder: (_, i) => change(ids[i]))),
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton(
                        onPressed:
                            merge!.choices.length == ids.length ? apply : null,
                        child: Text(ids.isEmpty
                            ? 'Confirm sync'
                            : 'Apply changes (${ids.length})')))
              ]
            ]))));
  }
}
