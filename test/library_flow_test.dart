import 'package:first_app/services/rail_catalog.dart';
import 'package:first_app/services/ongoing.dart';
import 'dart:convert';
import 'package:first_app/main.dart';
import 'package:first_app/services/catalog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Edit offline, resume, export only the current collection owner and history',
      (t) async {
    const owner = 'reader@example.org';
    const title = TitleInfo('manga:1', 'Local book', 'Manga', 8);
    const saved = Entry(title, 'Reading', 2, 6, true);
    SharedPreferences.setMockInitialValues({
      'demo.session': owner,
      'library.v1.demo.$owner': jsonEncode([saved.toMap()]),
      'library.v1.demo.other': '[]',
    });
    final shelf = Shelf('demo.$owner');
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 740);
    addTearDown(t.view.reset);
    const channel = MethodChannel('yumehub/library');
    String? exported;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'export');
      exported = call.arguments as String;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(ProviderScope(overrides: [
      liveTitles.overrideWith((_) async => []),
      exploreFeed.overrideWith((ref, s) async => throw StateError('offline')),
    ], child: const FirstApp()));
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('My List');
    await tap('Local book');
    await tap('Edit progress');
    await tap('Tracking details');
    for (final pair in {
      'Volume': '2',
      'Private notes': 'Keep this private',
      'Collections (comma separated)': 'Weekend'
    }.entries) {
      final field = find.widgetWithText(TextField, pair.key);
      await t.ensureVisible(field);
      await t.enterText(field, pair.value);
      await t.pumpAndSettle();
    }
    await tap('Save changes');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Add one'));
    await t.pumpAndSettle();
    final entry = (await shelf.read()).single;
    expect(entry.progress, 3);
    expect(entry.details.notes, 'Keep this private');
    expect(entry.details.section, 2);
    expect(entry.details.collections, ['Weekend']);
    expect(entry.details.history.first.progress, 3);
    await tap('Profile');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).last, const Offset(0, -380));
    await t.pumpAndSettle();
    await tap('Settings');
    await tap('Export library');
    await tap('JSON');
    expect(exported, isNot(contains(owner)));
    expect(jsonDecode(exported!)['entries'].single['details']['notes'],
        'Keep this private');
    expect(t.takeException(), isNull);
  });
}
