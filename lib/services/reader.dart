import 'dart:convert';
import 'package:http/http.dart' as http;
import 'catalog.dart';

const servers = ['MangaDex', 'MangaKatana'];
typedef Chapter = ({String id, String label});
const kat = 'https://mangakatana.com';
const readerHeaders = {'User-Agent': 'YumeHub/1.0 (Android; reader)'};
String cleanBook(String s) => s
    .replaceAll(RegExp('<[^>]*>'), '')
    .replaceAll('&amp;', '&')
    .replaceAll('&#039;', "'")
    .replaceAll('&quot;', '"')
    .trim();

class Book {
  final String source, key, name, kind, cover;
  const Book(this.source, this.key, this.name, this.kind, this.cover);
  TitleInfo get title =>
      TitleInfo('reader:$source:$key', name, kind, null, cover: cover);
  List<String> get map => [source, key, name, kind, cover];
  factory Book.restore(List m) => Book(m[0], m[1], m[2], m[3], m[4]);
}

class ReaderApi {
  final client = http.Client();
  void close() => client.close();
  Future<String> text(Uri u) async {
    final r = await client
        .get(u, headers: readerHeaders)
        .timeout(const Duration(seconds: 16));
    if (r.statusCode != 200) throw StateError('Catalog unavailable');
    return utf8.decode(r.bodyBytes, allowMalformed: true);
  }

  Future<Map> dex(String path, [Map<String, String>? args]) async =>
      jsonDecode(await text(Uri.https('api.mangadex.org', path, args))) as Map;
  static List<Book> katBooks(String html, String kind) {
    final books = <String, Book>{};
    for (final part in html.split('class="wrap_img"').skip(1)) {
      final m = RegExp(
              r'<h3 class="title">\s*<a href="https://mangakatana\.com/manga/([\w.-]+)"[^>]*>([^<]+)')
          .firstMatch(part);
      final img = RegExp(
              r'(?:src|srcset)="(https://mangakatana\.com/imgs/cover/[^"]+)"')
          .firstMatch(part);
      if (m == null ||
          RegExp(r'/genre/(hentai|adult|smut|mature|ecchi)"').hasMatch(
              part.split('</h3>').last.split('class="summary"').first))
        continue;
      final k = part.contains('/genre/manhwa"') ? 'Manhwa' : 'Manga';
      if (k == kind)
        books[m[1]!] =
            Book(servers.last, m[1]!, cleanBook(m[2]!), k, img?[1] ?? '');
    }
    return books.values.toList();
  }

  Future<List<Book>> browse(
      String source, String kind, String q, int page) async {
    final korean = kind == 'Manhwa';
    if (source == servers.last) {
      final path = page == 0 ? '' : '/page/${page + 1}';
      final u = q.isNotEmpty
          ? Uri.https('mangakatana.com', path.isEmpty ? '/' : path,
              {'search': q, 'search_by': 'book_name'})
          : Uri.parse('$kat/genre/${korean ? "manhwa" : "action"}$path');
      return katBooks(await text(u), kind);
    }
    final m = await dex('/manga', {
      'limit': '24',
      'offset': '${page * 24}',
      'originalLanguage[]': korean ? 'ko' : 'ja',
      'contentRating[]': 'safe',
      'availableTranslatedLanguage[]': 'en',
      'includes[]': 'cover_art',
      if (q.isNotEmpty) 'title': q,
      if (q.isEmpty) 'order[followedCount]': 'desc'
    });
    return [for (final r in m['data']) dexBook(r, kind)];
  }

  static Book dexBook(Map row, String kind) {
    final title = row['attributes']['title'] as Map;
    final cover = (row['relationships'] as List)
        .where((v) => v['type'] == 'cover_art')
        .firstOrNull?['attributes']?['fileName'];
    final id = row['id'];
    return Book(
        servers.first,
        id,
        title['en'] ?? title.values.first,
        kind,
        cover == null
            ? ''
            : 'https://uploads.mangadex.org/covers/$id/$cover.256.jpg');
  }

  static List<Chapter> katChapters(String html, String slug) {
    final block = html.split('class="chapters"').last.split('</table>').first;
    return RegExp(
            'href="https://mangakatana.com/manga/${RegExp.escape(slug)}/(c[0-9.]+)"[^>]*>([^<]+)')
        .allMatches(block)
        .map((m) => (id: m[1]!, label: cleanBook(m[2]!)))
        .toList()
        .reversed
        .toList();
  }

  Future<List<Chapter>> chapters(Book b) async {
    if (b.source == servers.last)
      return katChapters(await text(Uri.parse('$kat/manga/${b.key}')), b.key);
    final result = <Chapter>[];
    final seen = <String>{};
    for (int offset = 0; offset < 10000; offset += 500) {
      final m = await dex('/manga/${b.key}/feed', {
        'translatedLanguage[]': 'en',
        'limit': '500',
        'offset': '$offset',
        'order[chapter]': 'asc',
        'includeExternalUrl': '0'
      });
      for (final r in m['data']) {
        final a = r['attributes'];
        final num = a['chapter'];
        if (a['externalUrl'] != null ||
            a['pages'] == 0 ||
            !seen.add(num ?? r['id'])) continue;
        result.add((
          id: r['id'] as String,
          label: [
            'Chapter ${num ?? "extra"}',
            if (a['title'] != null && a['title'] != '') a['title']
          ].join(' · ')
        ));
      }
      if (offset + 500 >= m['total']) break;
    }
    return result;
  }

  static List<String> katPages(String html) {
    final block =
        RegExp(r"var\s+thzq\s*=\s*\[([^\]]+)\]").firstMatch(html)?[1] ?? '';
    return RegExp(r"'(https://i\d+\.mangakatana\.com/[^']+)'")
        .allMatches(block)
        .map((m) => m[1]!)
        .toList();
  }

  Future<List<String>> pages(Book b, Chapter chapter) async {
    if (b.source == servers.last)
      return katPages(
          await text(Uri.parse('$kat/manga/${b.key}/${chapter.id}')));
    final m = await dex('/at-home/server/${chapter.id}');
    final base = Uri.parse(m['baseUrl']);
    if (base.scheme != 'https' ||
        !(base.host.endsWith('.mangadex.network') ||
            base.host.endsWith('.mangadex.org')))
      throw StateError('Unknown host');
    final ch = m['chapter'];
    return [
      for (final file in ch['dataSaver']) '$base/data-saver/${ch["hash"]}/$file'
    ];
  }
}
