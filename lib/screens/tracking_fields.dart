import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';

class TrackingDraft {
  final notes = TextEditingController(),
      review = TextEditingController(),
      groups = TextEditingController(),
      platform = TextEditingController(),
      section = TextEditingController(),
      percent = TextEditingController();
  String? started, finished;
  TrackingDraft(TrackingDetails data) {
    notes.text = data.notes;
    review.text = data.review;
    groups.text = data.collections.join(', ');
    platform.text = data.platform;
    section.text = data.section?.toString() ?? '';
    percent.text = data.percent?.toString() ?? '';
    started = data.started;
    finished = data.finished;
  }
  void dispose() {
    for (final controller in [
      notes,
      review,
      groups,
      platform,
      section,
      percent
    ]) {
      controller.dispose();
    }
  }

  TrackingDetails value(TitleInfo title, bool done) {
    final index = int.tryParse(section.text);
    final completion = int.tryParse(percent.text);
    if (title.hasSection &&
        section.text.isNotEmpty &&
        (index == null || index < 1)) {
      throw FormatException(
          'Enter a positive ${title.sectionLabel.toLowerCase()} number.');
    }
    if (title.game &&
        percent.text.isNotEmpty &&
        (completion == null || completion < 0 || completion > 100)) {
      throw const FormatException('Game completion must be between 0 and 100.');
    }
    if (done &&
        started != null &&
        finished != null &&
        started!.compareTo(finished!) > 0) {
      throw const FormatException(
          'Completion must be on or after the start date.');
    }
    return TrackingDetails(
        notes: notes.text.trim(),
        review: review.text.trim(),
        collections: collectionNames(groups.text),
        platform: title.game ? platform.text.trim() : '',
        percent: title.game ? completion : null,
        section: title.hasSection ? index : null,
        started: started,
        finished: done ? finished : null);
  }
}

class TrackingFields extends StatefulWidget {
  final TrackingDraft draft;
  final TitleInfo title;
  final bool done;
  final List<ProgressEvent> history;
  const TrackingFields(
      {super.key,
      required this.draft,
      required this.title,
      required this.done,
      required this.history});
  @override
  State<TrackingFields> createState() => _FieldsState();
}

class _FieldsState extends State<TrackingFields> {
  Widget dateButton(bool start) {
    final d = widget.draft;
    final value = start ? d.started : d.finished;
    return OutlinedButton.icon(
        icon: const Icon(Icons.calendar_today_outlined, size: 16),
        label:
            Text('${start ? 'Started' : 'Completed'}  ·  ${value ?? 'Auto'}'),
        onPressed: () async {
          final now = DateTime.now();
          final date = await showDatePicker(
              context: context,
              firstDate: DateTime(1900),
              lastDate: now,
              initialDate: DateTime.tryParse(value ?? '') ?? now);
          if (date != null && mounted)
            setState(() {
              final day = date.toIso8601String().split('T').first;
              if (start) {
                d.started = day;
              } else {
                d.finished = day;
              }
            });
        });
  }

  Widget field(TextEditingController c, String label,
          {bool digits = false, int lines = 1, int limit = 120}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
              controller: c,
              maxLines: lines,
              maxLength: limit,
              keyboardType: digits ? TextInputType.number : null,
              decoration: InputDecoration(labelText: label, counterText: '')));
  @override
  Widget build(BuildContext context) {
    final t = widget.title, d = widget.draft;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Tracking details'),
          children: [
            if (t.hasSection)
              field(d.section, t.sectionLabel, digits: true, limit: 6),
            if (t.game) ...[
              field(d.platform, 'Gaming platform'),
              field(d.percent, 'Completion (%)', digits: true, limit: 3)
            ],
            field(d.groups, 'Collections (comma separated)', limit: 500),
            field(d.notes, 'Private notes', lines: 3, limit: 4000),
            field(d.review, 'Personal review', lines: 4, limit: 6000),
            Wrap(spacing: 8, children: [
              dateButton(true),
              if (widget.done) dateButton(false)
            ]),
          ]),
      if (widget.history.isNotEmpty)
        ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Progress history (${widget.history.length})'),
            children: [
              for (final event in widget.history)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        '${event.status} · ${t.progressText(event.progress)}'),
                    subtitle: Text([
                      event.at.toLocal().toString().substring(0, 16),
                      if (event.section != null)
                        '${t.sectionLabel} ${event.section}',
                      if (event.percent != null) '${event.percent}%'
                    ].join(' · ')))
            ]),
    ]);
  }
}
