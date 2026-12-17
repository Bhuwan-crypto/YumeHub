import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';

Future<Set<String>?> chooseRemoval(
    BuildContext context, List<Entry> entries) async {
  final counts = <String, int>{};
  for (final e in entries) {
    counts.update(e.title.kind, (n) => n + 1, ifAbsent: () => 1);
  }
  final selected = <String>{};
  final preview = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
            final total = selected.fold<int>(0, (sum, k) => sum + counts[k]!);
            return AlertDialog(
                title: const Text('Remove from My List'),
                scrollable: true,
                content: SizedBox(
                    width: 380,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('All formats'),
                          value: selected.length == counts.length,
                          onChanged: (v) => update(() {
                                selected.clear();
                                if (v == true) selected.addAll(counts.keys);
                              })),
                      const Divider(),
                      for (final kind in [
                        ...kinds,
                        ...counts.keys.where((k) => !kinds.contains(k))
                      ])
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text('$kind (${counts[kind] ?? 0})'),
                            value: selected.contains(kind),
                            onChanged: !counts.containsKey(kind)
                                ? null
                                : (v) => update(() {
                                      if (v == true) {
                                        selected.add(kind);
                                      } else {
                                        selected.remove(kind);
                                      }
                                    })),
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed:
                          total == 0 ? null : () => Navigator.pop(ctx, true),
                      child: Text('Review ($total)'))
                ]);
          }));
  if (preview != true || !context.mounted) return null;
  final affected =
      entries.where((e) => selected.contains(e.title.kind)).toList();
  final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: Text(
                  'Remove ${affected.length} ${affected.length == 1 ? "title" : "titles"}?'),
              scrollable: true,
              content: Text([
                for (final k in selected) '$k (${counts[k]})',
                '',
                for (final e in affected.take(5)) e.title.name,
                if (affected.length > 5) 'and ${affected.length - 5} more',
                '',
                'This removes the selected entries, progress, ratings and notes from this profile on this device. Cloud sync is separate. Export a backup first if you want to restore them.'
              ].join('\n')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(ctx).colorScheme.error,
                        foregroundColor: Theme.of(ctx).colorScheme.onError),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Remove'))
              ]));
  return confirmed == true ? selected : null;
}
