part of 'catalog.dart';

class ProgressEvent {
  final DateTime at;
  final String status;
  final int progress;
  final int? section, percent;
  const ProgressEvent(this.at, this.status, this.progress,
      {this.section, this.percent});
  factory ProgressEvent.fromMap(Map m) =>
      ProgressEvent(DateTime.parse(m['at']), m['status'], m['progress'],
          section: m['section'], percent: m['percent']);
  Map<String, dynamic> toMap() => {
        'at': at.toUtc().toIso8601String(),
        'status': status,
        'progress': progress,
        if (section != null) 'section': section,
        if (percent != null) 'percent': percent
      };
}

class TrackingDetails {
  final String notes, review, platform;
  final int? section, percent;
  final List<String> collections;
  final String? started, finished;
  final List<ProgressEvent> history;
  const TrackingDetails(
      {this.notes = '',
      this.review = '',
      this.platform = '',
      this.section,
      this.percent,
      this.collections = const [],
      this.started,
      this.finished,
      this.history = const []});
  factory TrackingDetails.fromMap(Map m) => TrackingDetails(
        notes: m['notes'] ?? '',
        review: m['review'] ?? '',
        platform: m['platform'] ?? '',
        section: m['section'],
        percent: m['percent'],
        started: m['started'],
        finished: m['finished'],
        collections: List<String>.from(m['collections'] ?? const []),
        history: [
          for (final event in m['history'] ?? const [])
            ProgressEvent.fromMap(event)
        ],
      );
  Map<String, dynamic> toMap() => {
        'notes': notes,
        'review': review,
        'platform': platform,
        'section': section,
        'percent': percent,
        'collections': collections,
        'started': started,
        'finished': finished,
        'history': [for (final event in history) event.toMap()]
      };

  TrackingDetails record(Entry entry, Entry? prior, DateTime now) {
    final done = entry.status == 'Completed';
    final repeat =
        entry.status == entry.title.repeat && prior?.status != entry.status;
    final date = now.toLocal().toIso8601String().split('T').first;
    final completion = entry.title.game && done ? 100 : percent;
    final changed = prior == null ||
        prior.progress != entry.progress ||
        prior.status != entry.status ||
        prior.details.section != section ||
        prior.details.percent != completion;
    final active = entry.inProgress || entry.progress > 0;
    final previous = prior?.details;
    final begin = repeat && started == null
        ? date
        : started ??
            (active &&
                    changed &&
                    (prior == null || prior.status == entry.title.plan)
                ? (finished ?? date)
                : null);
    final end = done ? finished ?? (changed ? date : null) : null;
    if (begin != null && end != null && begin.compareTo(end) > 0) {
      throw const FormatException(
          'Completion must be on or after the start date.');
    }
    return TrackingDetails(
        notes: notes,
        review: review,
        platform: platform,
        section: section,
        percent: completion,
        collections: collections,
        started: begin,
        finished: end,
        history: [
          if (changed)
            ProgressEvent(now, entry.status, entry.progress,
                section: section, percent: completion),
          ...?previous?.history,
        ]);
  }
}

extension PersonalTracking on Entry {
  // Unknown totals sort after measurable progress.
  double get progressFraction {
    if (status == 'Completed') return 1.0;
    if (title.game)
      return this.details.percent == null
          ? -1.0
          : (this.details.percent! / 100).clamp(0.0, 1.0).toDouble();
    final total = title.total;
    if (total == null || total <= 0) return -1.0;
    return (progress / total).clamp(0.0, 1.0).toDouble();
  }

  bool get inProgress => status == title.active || status == title.repeat;
  Entry recorded(Entry? prior, {DateTime? now}) =>
      Entry(title, status, progress, score, favorite,
          details: this.details.record(this, prior, now ?? DateTime.now()));
}

extension TrackingFormat on TitleInfo {
  String get repeat => game
      ? 'Replaying'
      : book
          ? 'Rereading'
          : 'Rewatching';
  String get sectionLabel => book ? 'Volume' : 'Season';
  bool get hasSection => !film && !game;
}

List<String> collectionNames(String input) {
  final names = <String, String>{};
  for (final part in input.split(',')) {
    final label = part.trim();
    if (label.isNotEmpty) names.putIfAbsent(label.toLowerCase(), () => label);
  }
  return names.values.toList();
}

String libraryExport(List<Entry> entries) =>
    const JsonEncoder.withIndent('  ').convert({
      'format': 'yumehub.library',
      'version': 2,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'entries': [for (final entry in entries) entry.toMap()],
    });
