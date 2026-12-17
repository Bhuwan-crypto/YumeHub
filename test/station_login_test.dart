import 'package:first_app/screens/login.dart';
import 'package:first_app/screens/themes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(1200, 800)
  ]) {
    testWidgets('Station login with keyboard and validation at $size',
        (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final palette =
          size.width == 412 ? StationTheme.sage : StationTheme.midnight;
      await t.pumpWidget(ProviderScope(
          child: MaterialApp(
              theme: ThemeData(
                  colorScheme: palette.scheme,
                  scaffoldBackgroundColor: palette.background),
              home: const Scaffold(body: Login()))));
      await t.pumpAndSettle();
      expect(find.text('YUME STATION'), findsOneWidget);
      final email = find.byType(TextFormField).first;
      await t.enterText(email, 'invalid');
      t.view.viewInsets = const FakeViewPadding(bottom: 260);
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final target = find.text(label);
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await tap('Sign in');
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await tap('New to YumeHub? Create account');
      expect(find.text('Create account'), findsWidgets);
      await tap('Already registered? Sign in');
      expect(find.text('Continue as guest'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
