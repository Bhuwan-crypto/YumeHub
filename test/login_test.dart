import 'package:first_app/screens/title_editor.dart';
import 'package:first_app/services/rail_catalog.dart';
import 'package:first_app/services/ongoing.dart';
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
            liveTitles.overrideWith((_) async => []),
            exploreFeed.overrideWith(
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
      await tap('Explore');
      await tap('Sky');
      await tap('Add to My List');
      final add = find.descendant(
          of: find.byType(TitleEditor), matching: find.text('Add to My List'));
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap('My List');
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      expect(find.text('Anime · 1 / 2 episodes'), findsOneWidget);
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      expect(find.text('Anime · Completed'), findsOneWidget);
      expect(find.byTooltip('Add one'), findsNothing);
      expect((await Shelf('demo.hello@example.com').read()).single.progress, 2);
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
      final stats = find.text('Library statistics');
      await tester.ensureVisible(stats);
      await tester.pumpAndSettle();
      await tap('Library statistics');
      await tap('My List');
      await tap('Profile');
      final statsTile =
          find.widgetWithText(ExpansionTile, 'Library statistics');
      expect(statsTile, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tap('Settings');
      final about = find.widgetWithText(ListTile, 'About Developer');
      await tester.scrollUntilVisible(about, 160,
          scrollable: find
              .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(about);
      await tester.pumpAndSettle();
      expect(find.text('Creator of YumeHub'), findsOneWidget);
      expect(find.text('Bhuwan'), findsOneWidget);
      expect(find.text('Not configured'), findsNothing);
      await tap('Privacy policy');
      final author = find.text('Bhuwan Bhatt · Founder & Developer · v1.0.0');
      final tagline = find.text('All tracking in one place');
      await tester.scrollUntilVisible(tagline, 160,
          scrollable: find
              .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      expect(author, findsOneWidget);
      expect(tester.getTopLeft(tagline).dy,
          greaterThan(tester.getTopLeft(author).dy));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Sign out');
      expect(find.text('Welcome back'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
