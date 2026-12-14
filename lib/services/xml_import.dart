import 'dart:convert';

import 'catalog.dart';

class LibraryImport {
  final List<Entry> additions = [];
  int duplicates = 0, invalid = 0;
  LibraryImport(String json, List<Entry> library) {
    String identity(TitleInfo t) =>
        '${t.kind}:${t.name.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ')}';
    final keys = library.map((e) => identity(e.title)).toSet();
    final ids = library.map((e) => e.title.id).toSet();
    final input = jsonDecode(json);
    if (input is Map &&
        (input['format'] != 'yumehub.library' || input['version'] != 2)) {
      throw const FormatException('Unsupported library version');
    }
    final rows = input is Map ? input['entries'] : input;
    if (rows is! List || rows.length > 10000) throw const FormatException();
    for (final row in rows) {
      try {
        if (row is! Map) throw const FormatException();
        final e = row['title'] is Map
            ? _backup(row)
            : _decode(Map<String, String>.from(row));
        if (ids.contains(e.title.id) || keys.contains(identity(e.title))) {
          duplicates++;
          continue;
        }
        keys.add(identity(e.title));
        ids.add(e.title.id);
        additions.add(e);
      } on TypeError {
        invalid++;
      } on FormatException {
        invalid++;
      }
    }
  }
  static Entry _backup(Map row) {
    final e = Entry.fromMap(row);
    final t = e.title;
    final percent = e.details.percent;
    if (t.id.trim().isEmpty ||
        t.name.trim().isEmpty ||
        !kinds.contains(t.kind) ||
        e.progress < 0 ||
        e.score < 0 ||
        e.score > 10 ||
        (t.total != null && (t.total! < 1 || e.progress > t.total!)) ||
        (percent != null && (percent < 0 || percent > 100)) ||
        ![
          t.plan,
          t.active,
          t.repeat,
          'Completed',
          'Dropped',
          'Paused',
        ].contains(e.status)) {
      throw const FormatException();
    }
    if (t.cover.isNotEmpty) {
      final url = Uri.tryParse(t.cover);
      if (url == null ||
          url.scheme != 'https' ||
          url.host.isEmpty ||
          url.userInfo.isNotEmpty)
        throw const FormatException();
    }
    return e;
  }

  static Entry _decode(Map<String, String> row) {
    String read(List<String> keys) =>
        keys
            .map((k) => row[k]?.trim() ?? '')
            .where((v) => v.isNotEmpty)
            .firstOrNull ??
        '';
    int value(List<String> keys, {int max = 999999}) {
      final raw = read(keys);
      if (raw.isEmpty) return 0;
      final n = int.tryParse(raw);
      if (n == null || n < 0 || n > max) throw const FormatException();
      return n;
    }

    String? date(String k) {
      final raw = row[k] ?? '';
      final d = DateTime.tryParse(raw);
      if (d == null ||
          d.year < 1 ||
          d.toIso8601String().split('T').first != raw)
        return null;
      return raw;
    }

    final name = read(['series_title', 'manga_title', 'title', 'name']);
    final rawKind = read(['kind', 'type', 'element']).toLowerCase();
    final kind = kinds.where((v) => v.toLowerCase() == rawKind).firstOrNull;
    if (kind == null || name.isEmpty || name.length > 500)
      throw const FormatException();
    final external = read(['series_animedb_id', 'manga_mangadb_id']);
    final id = RegExp(r'^[1-9][0-9]*$').hasMatch(external)
        ? 'mal:$kind:$external'
        : 'xml:$kind:${base64Url.encode(utf8.encode(name.toLowerCase()))}';
    final total = value(['series_episodes', 'manga_chapters', 'total']);
    final title = TitleInfo(
      id,
      name,
      kind,
      kind == 'Movies'
          ? 1
          : total == 0
          ? null
          : total,
    );
    final n = value(['my_watched_episodes', 'my_read_chapters', 'progress']);
    if (title.total != null && n > title.total!) throw const FormatException();
    final score = value(['my_score', 'score'], max: 10);
    final rawStatus = read(['my_status', 'status'])
        .toLowerCase()
        .replaceAll(RegExp(r'[ _-]'), '');
    final repeat = read(['my_rewatching', 'my_rereading']) == '1';
    final status = repeat
        ? title.repeat
        : switch (rawStatus) {
            '1' ||
            'watching' ||
            'reading' ||
            'playing' ||
            'current' ||
            'inprogress' => title.active,
            '2' || 'completed' || 'finished' => 'Completed',
            '3' || 'onhold' || 'paused' => 'Paused',
            '4' || 'dropped' => 'Dropped',
            '6' ||
            'plantowatch' ||
            'plantoread' ||
            'plantoplay' ||
            'planning' ||
            'planned' => title.plan,
            'rewatching' || 'rereading' || 'replaying' => title.repeat,
            '' =>
              n == 0
                  ? title.plan
                  : n == title.total
                  ? 'Completed'
                  : title.active,
            _ => throw const FormatException(),
          };
    final started = date('my_start_date');
    final finished = date('my_finish_date');
    final volume = value(['my_read_volumes']);
    return Entry(
      title,
      status,
      status == 'Completed' ? title.total ?? n : n,
      score,
      ['true', '1', 'yes'].contains(row['favorite']?.toLowerCase()),
      details: TrackingDetails(
        notes: read(['my_comments', 'notes']),
        collections: collectionNames(read(['my_tags', 'collections'])),
        section: volume == 0 ? null : volume,
        started: started,
        finished:
            status == 'Completed' &&
                (started == null ||
                    finished == null ||
                    finished.compareTo(started) >= 0)
            ? finished
            : null,
      ),
    );
  }
}

String libraryXmlExport(List<Entry> entries) {
  final buffer = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n')
    ..writeln(
      '<yumehub version="2" exportedAt="${DateTime.now().toUtc().toIso8601String()}">',
    );
  void emit(String tag, Object? value) {
    if (value == null) return;
    buffer.write('<$tag>');
    if (value is Map) {
      for (final field in value.entries) {
        emit(field.key as String, field.value);
      }
    } else if (value is List) {
      for (final item in value) {
        emit(tag == 'history' ? 'event' : 'collection', item);
      }
    } else {
      final text = value.toString();
      if (RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\uFFFE\uFFFF]').hasMatch(text)) {
        throw const FormatException('Use JSON for control characters');
      }
      buffer.write(
        text
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;')
            .replaceAll('\r', '&#13;'),
      );
    }
    buffer.write('</$tag>');
  }

  for (final e in entries) {
    emit('entry', e.toMap());
    buffer.writeln();
  }
  return (buffer..write('</yumehub>')).toString();
}
