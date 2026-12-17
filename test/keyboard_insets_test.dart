import 'package:first_app/main.dart';
import 'package:first_app/screens/yume_ai.dart';
import 'package:first_app/screens/expanding_search.dart';
import 'package:first_app/screens/themes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Keyboard animation keeps the app theme and input stable',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    final original = themeChoice.value;
    themeChoice.value = StationTheme.petal;
    addTearDown(() => themeChoice.value = original);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 915);
    addTearDown(t.view.reset);
    await t.pumpWidget(const ProviderScope(child: FirstApp()));
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Navigator.of(t.element(find.byType(Gate))).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
          body: SafeArea(
              child: ExpandingSearch(
                  controller: controller,
                  hint: 'Search',
                  onSubmit: () {},
                  onClear: () {}))),
    ));
    await t.pumpAndSettle();
    final app = t.widget<MaterialApp>(find.byType(MaterialApp));
    Future<void> animateKeyboard() async {
      final field = find.byType(TextField);
      await t.enterText(field, 'Yume');
      for (final inset in [24, 80, 160, 245, 310, 320, 240, 100, 0]) {
        t.view.viewInsets = FakeViewPadding(bottom: inset.toDouble());
        await t.pump(const Duration(milliseconds: 16));
        expect(identical(t.widget<MaterialApp>(find.byType(MaterialApp)), app),
            isTrue,
            reason: 'App rebuilt at keyboard inset $inset');
        expect(t.getBottomRight(field).dy, lessThanOrEqualTo(915 - inset));
        expect(t.testTextInput.isVisible, isTrue);
        expect(t.widget<TextField>(field).controller!.text, 'Yume');
      }
      await t.pumpAndSettle();
    }

    await t.tap(find.byTooltip('Search'));
    await t.pump();
    await animateKeyboard();
    Navigator.of(t.element(find.byType(ExpandingSearch))).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const YumeAI('guest', null)));
    await t.pumpAndSettle();
    await animateKeyboard();
    themeChoice.value = StationTheme.midnight;
    await t.pumpAndSettle();
    expect(t.widget<MaterialApp>(find.byType(MaterialApp)).theme!.brightness,
        Brightness.dark);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
