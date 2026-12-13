import 'package:first_app/services/profile.dart';
import 'package:first_app/screens/profile_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeProfiles implements Profiles {
  bool offline = true;
  PrivateProfile? saved;
  @override
  Future<PrivateProfile> read() async {
    if (offline) throw StateError('offline');
    return const PrivateProfile('reader', 'Biography');
  }

  @override
  Future<PrivateProfile> save(PrivateProfile value) async {
    if (value.username == 'taken')
      throw const PostgrestException(message: 'duplicate', code: '23505');
    saved = value;
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('Profile writes are restricted to editable fields', () {
    expect(const PrivateProfile(' Name_1 ', ' intro ').toMap(),
        {'username': 'name_1', 'biography': 'intro'});
    expect(const PrivateProfile('  ', '').toMap()['username'], isNull);
    expect(PrivateProfile.validateName('A B'), isNotNull);
    expect(PrivateProfile.validateName('abc_123'), isNull);
  });
  testWidgets('Profile retry, duplicate and successful save on compact screen',
      (t) async {
    final api = FakeProfiles();
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ProfileEditor(api)));
    await t.pumpAndSettle();
    api.offline = false;
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('reader'), findsOneWidget);
    for (final value in ['taken', 'new_name']) {
      await t.enterText(find.byType(TextFormField).first, value);
      await t.ensureVisible(find.text('Save profile'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save profile'));
      await t.pumpAndSettle();
      if (value == 'taken')
        expect(find.text('That username is taken.'), findsOneWidget);
    }
    expect(api.saved?.username, 'new_name');
  });
}
