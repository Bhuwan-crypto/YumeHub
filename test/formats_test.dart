import 'package:first_app/services/catalog.dart';
import 'package:first_app/screens/title_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Existing games keep their progress after the rename', () {
    const title = TitleInfo('steam:620', 'Portal 2', 'Video Games', null);
    final saved = Entry.fromMap(
      const Entry(title, 'Playing', 7, 9, true).toMap(),
    );
    expect(saved.title.kind, 'Games');
    expect(saved.title.game, isTrue);
    expect(saved.progress, 7);
    expect(saved.next().progress, 8);
  });
  test('All seven formats persist alongside legacy records', () async {
    SharedPreferences.setMockInitialValues({});
    final shelf = Shelf('formats');
    final entries = [
      for (final k in kinds)
        Entry(
          TitleInfo(k, k, k, k == 'Movies' ? 1 : null),
          'Planned',
          0,
          8,
          true,
        ).next(),
    ];
    await shelf.write(entries);
    final saved = await shelf.read();
    expect(saved.length, 7);
    expect(saved.map((e) => e.title.unit), [
      'Ep',
      'Ch',
      'Ch',
      'Film',
      'Ep',
      'Ep',
      'h',
    ]);
    expect(saved[3].status, 'Completed');
    expect(saved[3].next().progress, 1);
    expect(saved[6].next().progress, 2);
    expect(saved[6].status, 'Playing');
    expect(saved[2].status, 'Reading');
    final old = entries.first.title.toMap()..remove('ended');
    expect(TitleInfo.fromMap(old).ended, false);
  });
  for (final kind in kinds.skip(2)) {
    testWidgets('Manual entry for $kind', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      dynamic result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => TitleEditor(kind: kind),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Sample');
      if (kind == 'Movies') {
        await tester.ensureVisible(find.text('Completed'));
        await tester.tap(find.text('Completed'));
      } else {
        await tester.enterText(find.byType(TextField).last, '4');
      }
      await tester.ensureVisible(find.text('Add to My List'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to My List'));
      await tester.pumpAndSettle();
      expect(result.item.title.kind, kind);
      expect(result.item.progress, kind == 'Movies' ? 1 : 4);
      expect(
        result.item.status,
        kind == 'Movies' ? 'Completed' : result.item.title.active,
      );
    });
  }
}
