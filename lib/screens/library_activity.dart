import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';

class LibraryActivity extends StatefulWidget {
  final List<Entry> entries;
  const LibraryActivity(this.entries, {super.key});
  @override
  State<LibraryActivity> createState() => _LibraryActivityState();
}

class _LibraryActivityState extends State<LibraryActivity> {
  int days = 7;
  String? kind;
  late final events = [
    for (final entry in widget.entries)
      for (final event in entry.details.history)
        (entry: entry, event: event, date: event.at.toLocal())
  ]..sort((a, b) => b.date.compareTo(a.date));

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - days + 1);
    final items = events
        .where((row) =>
            (kind == null || row.entry.title.kind == kind) &&
            (days == 0 || !row.date.isBefore(start)))
        .toList();
    final labels = MaterialLocalizations.of(context);
    final titles = items.map((r) => r.entry.title.id).toSet();
    final dates = items.map((r) => DateUtils.dateOnly(r.date)).toSet();
    return Scaffold(
        appBar: AppBar(title: const Text('Activity history')),
        body: SafeArea(
            child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0)
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(spacing: 8, children: [
                            for (final n in [7, 30, 365, 0])
                              ChoiceChip(
                                  label: Text(n == 0 ? 'All time' : '$n days'),
                                  selected: days == n,
                                  showCheckmark: false,
                                  onSelected: (_) => setState(() => days = n))
                          ]),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                              initialValue: kind ?? 'All formats',
                              items: [
                                for (final k in ['All formats', ...kinds])
                                  DropdownMenuItem(value: k, child: Text(k))
                              ],
                              onChanged: (k) => setState(
                                  () => kind = k == 'All formats' ? null : k)),
                          const SizedBox(height: 18),
                          Text(
                              items.isEmpty
                                  ? 'No recorded progress for this selection.'
                                  : 'Updates  ${items.length}    •    Titles  ${titles.length}    •    Active days  ${dates.length}',
                              style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 8),
                          const Text(
                              'Based on progress and status updates for titles still in My List.'),
                        ]);
                  final row = items[i - 1];
                  final event = row.event;
                  final title = row.entry.title;
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (i == 1 ||
                            !DateUtils.isSameDay(row.date, items[i - 2].date))
                          Padding(
                              padding: const EdgeInsets.fromLTRB(0, 22, 0, 8),
                              child: Text(
                                  labels.formatMediumDate(row.date) +
                                      ' · ' +
                                      row.date.year.toString(),
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      fontWeight: FontWeight.bold))),
                        Card(
                            child: ListTile(
                                title: Text(title.name),
                                subtitle: Text([
                                  title.kind,
                                  event.status,
                                  title.progressText(event.progress),
                                  if (event.section != null)
                                    '${title.sectionLabel} ${event.section}',
                                  if (event.percent != null)
                                    '${event.percent}%',
                                  TimeOfDay.fromDateTime(row.date)
                                      .format(context)
                                ].join(' · ')),
                                onTap: () => Navigator.pop(context, title)))
                      ]);
                })));
  }
}
