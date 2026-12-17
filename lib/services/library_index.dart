import 'catalog.dart';

/// A snapshot belongs to one immutable revision of the current profile's list.
/// Normalize searchable fields only when the user actually searches or sorts.
class LibraryIndex {
  final List<Entry> entries;
  LibraryIndex(this.entries);
  late final _search = {for (final e in entries) e: _Fields(e)};
  late final groups =
      entries.expand((e) => e.details.collections).toSet().toList()..sort();
  late final active = entries.where((e) => e.inProgress).length;
  late final completed = entries.where((e) => e.status == 'Completed').length;

  List<Entry> select(
      {required String query,
      required String category,
      required String filter,
      required String sort,
      String? group}) {
    if (query.isEmpty &&
        group == null &&
        category == 'All formats' &&
        filter == 'All' &&
        sort == 'Recent') return entries;
    final shown = entries
        .where((e) =>
            (group == null || e.details.collections.contains(group)) &&
            (category == 'All formats' || e.title.kind == category) &&
            (filter == 'All' ||
                filter == e.status ||
                (filter == 'Watching' && e.status == 'Rewatching') ||
                (filter == 'In progress' && e.inProgress) ||
                (filter == 'Repeating' && e.status == e.title.repeat) ||
                (filter == 'Planned' && e.status == e.title.plan) ||
                (filter == 'Favorites' && e.favorite)) &&
            (query.isEmpty || _search[e]!.matches(query)))
        .toList();
    if (sort == 'Progress')
      shown.sort((a, b) => b.progressFraction.compareTo(a.progressFraction));
    if (sort == 'Title')
      shown.sort((a, b) => _search[a]!.name.compareTo(_search[b]!.name));
    if (sort == 'Score') shown.sort((a, b) => b.score.compareTo(a.score));
    return shown;
  }
}

class _Fields {
  final String name, platform;
  final List<String> collections;
  _Fields(Entry e)
      : name = e.title.name.toLowerCase(),
        platform = e.details.platform.toLowerCase(),
        collections = [for (final c in e.details.collections) c.toLowerCase()];
  bool matches(String term) {
    if (name.contains(term) || platform.contains(term)) return true;
    for (final c in collections) {
      if (c.contains(term)) return true;
    }
    return false;
  }
}
