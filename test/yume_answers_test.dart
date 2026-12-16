import 'package:first_app/screens/yume_ai.dart';
import 'package:first_app/services/yume_answers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Episode constraints and seen titles', () {
    expect(episodeLimit('under 12 episodes'), 11);
    final a = stationPicks('Comedy', 12, {});
    expect(a, isNotEmpty);
    expect(a.every((t) => t.total! <= 12 && noteFor(t) != null), isTrue);
    expect(
        stationPicks('Comedy', 12, {a.first.id}).any((t) => t.id == a.first.id),
        isFalse);
  });
  for (final w in [320.0, 820.0]) {
    testWidgets('Station chat $w', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = Size(w, 730);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: YumeAI('guest', null)));
      await t.pumpAndSettle();
      expect(find.text('What are you into?'), findsOneWidget);
      Future<void> ask(String q) async {
        await t.enterText(find.byType(TextField), q);
        await t.testTextInput.receiveAction(TextInputAction.send);
        await t.pumpAndSettle();
      }

      await ask('How many episodes in My Hero Academia?');
      expect(find.textContaining('13 episodes'), findsOneWidget);
      await ask('what are you yapping');
      expect(find.textContaining('I missed'), findsOneWidget);
      await ask('short comedy anime');
      expect(find.textContaining('I’d start with'), findsOneWidget);
      final second = stationPicks('Comedy', 13, {})[1];
      await ask('Tell me about the second one');
      expect(find.text(noteFor(second)!), findsOneWidget);
      await ask('How many episodes?');
      expect(find.textContaining('${second.name} has'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
