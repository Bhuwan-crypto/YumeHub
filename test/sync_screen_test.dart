import 'package:first_app/screens/sync_screen.dart';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/services/library_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const item =
    Entry(TitleInfo('id', 'Moon', 'Anime', 20), 'Watching', 1, 7, false);

class FakeSync implements LibrarySync {
  bool offline = false;
  List<Entry>? saved;
  @override
  Future<({LibraryMerge merge, int? revision})> preview(
      List<Entry> local) async {
    if (offline) throw StateError('offline');
    return (merge: LibraryMerge([item], local, [item.next()]), revision: 3);
  }

  @override
  Future<void> commit(int? revision, List<Entry> entries) async {
    expect(revision, 3);
    saved = entries;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Offline retry, preview and explicit resolution before upload',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    final sync = FakeSync()..offline = true;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => SyncScreen(sync, const []))),
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cloud unavailable'), findsOneWidget);
    sync.offline = false;
    await tester.tap(find.text('Refresh preview'));
    await tester.pumpAndSettle();
    final apply = find.text('Apply changes (1)');
    await tester.tap(apply);
    expect(sync.saved, isNull);
    await tester.ensureVisible(find.text('Keep cloud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep cloud'));
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(sync.saved!.single.progress, 2);
    expect(find.text('Open'), findsOneWidget);
  });
}
