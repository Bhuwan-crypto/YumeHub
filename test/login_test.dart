import 'package:first_app/main.dart';
import 'package:first_app/services/catalog.dart';
import 'package:first_app/services/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:package_info_plus/package_info_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PackageInfo.setMockInitialValues(
      appName: 'YumeHub',
      packageName: 'com.example.first_app',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '');
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Local credentials are hashed and sessions survive restart', () async {
    final store = AuthStore();
    expect(await store.start(), isNull);
    const address = 'test@example.org';
    final password = DateTime.now().microsecondsSinceEpoch.toString();
    expect(await store.submit(address, password, true), address);
    expect(
      store.prefs.getString('demo.user.$address'),
      isNot(contains(password)),
    );
    expect(await AuthStore().start(), address);
    await store.logout();
    expect(await AuthStore().start(), isNull);
    await expectLater(
      store.submit(address, password, true),
      throwsFormatException,
    );
    await expectLater(
      store.submit(address, 'invalid', false),
      throwsFormatException,
    );
    expect(await store.submit(address, password, false), address);
  });
  test('Manga progress and favorites survive a reload and removal', () async {
    final shelf = Shelf('reader');
    const book = TitleInfo('m1', 'Moon', 'Manga', null);
    final entry = const Entry(book, 'Plan to read', 0, 9, true).next();
    await shelf.write([entry]);
    final saved = (await Shelf('reader').read()).single;
    expect(saved.status, 'Reading');
    expect(saved.progress, 1);
    expect(saved.score, 9);
    expect(saved.favorite, isTrue);
    await shelf.write([]);
    expect(await shelf.read(), isEmpty);
  });
  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(1200, 800),
  ]) {
    testWidgets('Login and sign out at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            catalogProvider.overrideWith(
              (ref, s) async => [const TitleInfo("1", "Sky", "Anime", 2)],
            ),
          ],
          child: const FirstApp(),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        final target = find.text(text);
        if (target.evaluate().isEmpty &&
            find.byType(ListView).evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(target, 160,
              scrollable: find
                  .descendant(
                      of: find.byType(ListView).last,
                      matching: find.byType(Scrollable))
                  .first,
              maxScrolls: 10);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Sign in');
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await tap('New to YumeHub? Create account');
      expect(find.text('Create account'), findsWidgets);
      await tap('Already registered? Sign in');
      await tap('Continue as guest');
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('On this device'), findsOneWidget);
      await tap('Guest');
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('Cloud sync'), findsNothing);
      await tester.drag(find.byType(ListView).last, const Offset(0, -720));
      await tester.pumpAndSettle();
      await tap('Sign out');
      expect(await AuthStore().start(), isNull);
      await tap('Explore demo account');
      if (find.text('Sky').evaluate().isEmpty) {
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -320),
        );
        await tester.pumpAndSettle();
      }
      await tap('Sky');
      await tap('Add to My List');
      await tap('My List');
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      expect(find.text('Ep 1 / 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      expect(find.text('Ep 2 / 2'), findsOneWidget);
      expect(find.byTooltip('Add one'), findsNothing);
      expect(
        (await Shelf('demo.hello@example.com').read()).single.status,
        'Completed',
      );
      expect(await Shelf('demo.other').read(), isEmpty);
      await tap('Profile');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pumpAndSettle();
      for (final fromSettings in [false, true]) {
        if (fromSettings) await tap('Settings');
        await tap('About Developer');
        expect(find.text('Version 1.0.0 (1)'), findsOneWidget);
        expect(find.text('Watch. Read. Track.'), findsOneWidget);
        expect(find.text('Bhuwan Bhatt'), findsOneWidget);
        expect(find.text('Not configured'), findsNothing);
        await tap('Privacy policy');
        await tester.ensureVisible(find.text('All tracking in one place'));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('All tracking in one place')).dy,
            greaterThan(tester.getTopLeft(find.text('© 2026 YumeHub')).dy));
        await tester.pageBack();
        await tester.pumpAndSettle();
        if (fromSettings) {
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
      }
      await tap('Sign out');
      expect(find.text('Welcome back'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
