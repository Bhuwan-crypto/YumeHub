import 'package:first_app/screens/expanding_search.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
        'Expand, focus, submit, clear and close with reduced motion $reduced',
        (t) async {
      final input = TextEditingController();
      addTearDown(input.dispose);
      String result = '';
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: MediaQuery(
                  data: MediaQueryData(disableAnimations: reduced),
                  child: SizedBox(
                      width: 260,
                      child: ExpandingSearch(
                          controller: input,
                          hint: 'Find titles',
                          onSubmit: () => result = input.text,
                          onClear: () => result = ''))))));
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.byTooltip('Find titles'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      final width = t.getSize(find.byType(SizeTransition).last).width;
      if (reduced) {
        expect(width, 260);
      } else {
        expect(width, inExclusiveRange(0, 260));
      }
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isTrue);
      await t.enterText(find.byType(TextField), 'One Piece');
      await t.pump();
      await t.tap(find.byTooltip('Submit search'));
      expect(result, 'One Piece');
      await t.tap(find.byTooltip('Clear search'));
      await t.pumpAndSettle();
      expect(input.text, isEmpty);
      expect(t.testTextInput.isVisible, isTrue);
      await t.tap(find.byTooltip('Close search'));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(t.testTextInput.isVisible, isFalse);
      expect(find.byTooltip('Find titles'), findsOneWidget);
    });
  }
}
