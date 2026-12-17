import 'package:first_app/screens/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final width in [320.0, 800.0]) {
    testWidgets('Theme picker saves selection without media preview at $width',
        (t) async {
      SharedPreferences.setMockInitialValues({});
      final initial = themeChoice.value;
      addTearDown(() => themeChoice.value = initial);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 700);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ThemeChooser())),
                      child: const Text('Choose'))))));
      await t.tap(find.text('Choose'));
      await t.pumpAndSettle();
      await t.tap(find.text(StationTheme.sage.label));
      await t.pumpAndSettle();
      expect(themeChoice.value, initial);
      await t.scrollUntilVisible(find.text('Apply theme'), 180);
      await t.pumpAndSettle();
      expect(find.text('Theme preview'), findsNothing);
      expect(find.byType(Slider), findsNothing);
      await t.tap(find.text('Apply theme'));
      await t.pumpAndSettle();
      expect(find.text('Choose'), findsOneWidget);
      expect(themeChoice.value, StationTheme.sage);
      themeChoice.value = initial;
      await restoreTheme();
      expect(themeChoice.value, StationTheme.sage);
    });
  }
}
