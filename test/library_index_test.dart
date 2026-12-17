import 'package:first_app/services/catalog.dart';
import 'package:first_app/services/library_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Search, collection, status and sort preserve the original list', () {
    const items = [
      Entry(TitleInfo('g', 'Zephyr', 'Games', null), 'Playing', 2, 7, false,
          details:
              TrackingDetails(platform: 'Console', collections: ['Weekend'])),
      Entry(TitleInfo('a', 'Aurora', 'Anime', 12), 'Rewatching', 3, 8, true),
      Entry(TitleInfo('m', 'Moon', 'Manga', 10), 'Completed', 10, 9, true)
    ];
    final index = LibraryIndex(items);
    List<String> ids(
            {String query = '',
            String filter = 'All',
            String sort = 'Recent',
            String category = 'All formats',
            String? group}) =>
        index
            .select(
                query: query,
                filter: filter,
                category: category,
                sort: sort,
                group: group)
            .map((e) => e.title.id)
            .toList();
    expect(ids(query: 'console'), ['g']);
    expect(ids(query: 'week'), ['g']);
    expect(ids(query: 'aur', filter: 'Watching'), ['a']);
    expect(ids(filter: 'Repeating'), ['a']);
    expect(ids(filter: 'Favorites', sort: 'Score'), ['m', 'a']);
    expect(ids(sort: 'Title'), ['a', 'm', 'g']);
    expect(ids(category: 'Anime', group: 'Weekend'), isEmpty);
    expect(ids(), ['g', 'a', 'm']);
    expect(index.active, 2);
    expect(index.completed, 1);
    expect(index.groups, ['Weekend']);
    expect(LibraryIndex([]).groups, isEmpty);
  });
}
