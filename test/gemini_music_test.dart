import 'package:first_app/services/catalog.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:first_app/screens/about.dart';
import 'dart:convert';
import 'package:first_app/services/gemini_chat.dart';
import 'package:first_app/screens/station_media.dart';
import 'package:first_app/screens/yume_ai.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final target =
      YumeEndpoint('https://project.supabase.co', 'public-key', 'test-key');
  test('Readiness checks never send messages or list data', () async {
    expect(
        await target.ready(MockClient((req) async {
          expect(jsonDecode(req.body), {'probe': true});
          expect(req.headers['authorization'], 'Bearer test-key');
          return http.Response('{"ready":true}', 200);
        })),
        isTrue);
    expect(await target.ready(MockClient((_) async => http.Response('', 503))),
        isFalse);
  });

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Only recent consenting Gemini turns leave the device', () {
    final payload = chatBody(
        'now',
        [
          {'q': 'local text'},
          {'a': 'secret'},
          {'cloud': true, 'q': 'previous'},
          {'cloud': true, 'withList': false, 'a': 'ok'}
        ],
        null);
    expect(payload['contents'], hasLength(3));
    expect(jsonEncode(payload), isNot(contains('local text')));
    expect(
        chatBody(
            'next',
            [
              {'cloud': true, 'q': 'question'},
              {'cloud': true, 'withList': true, 'a': 'private'}
            ],
            null)['contents'],
        hasLength(1));
  });
  test('Reply style stays separate from the question and optional list', () {
    final question = 'a' * 3000;
    for (final list in [null, <Entry>[]]) {
      final parts = chatBody(question, [], list)['contents'].last['parts'];
      expect(parts, hasLength(2));
      expect(parts.first['text'], contains('Skip greetings'));
      expect(parts.first['text'], contains('bullets'));
      expect(parts.first['text'].contains('My List snapshot'), list != null);
      expect(parts.last['text'], question);
    }
  });
  test('Stream handles Unicode and excludes thoughts', () async {
    final client = MockClient((req) async {
      expect(req.url.toString(), isNot(contains('test-key')));
      expect(req.url.path, '/functions/v1/yume-ai');
      expect(req.headers['authorization'], 'Bearer test-key');
      expect(req.headers['apikey'], 'public-key');
      expect(req.headers.containsKey('x-goog-api-key'), isFalse);
      return http.Response.bytes(
          utf8.encode(
              'data: {"candidates":[{"content":{"parts":[{"text":"hidden","thought":true},{"text":"Hello "}]}}]}\n\ndata: {"candidates":[{"content":{"parts":[{"text":"世界"}]}}]}\n\n'),
          200);
    });
    expect(await geminiChat(client, target, chatBody('hello', [], null)).join(),
        'Hello 世界');
  });
  test('Quota errors are actionable', () async {
    final client = MockClient((req) async => http.Response('', 429));
    await expectLater(
        geminiChat(client, target, {}).join(),
        throwsA(isA<ChatFailure>()
            .having((e) => e.message, 'message', contains('quota'))));
  });
  for (final w in [320.0, 820.0]) {
    testWidgets('Music and clean YumeAI interface at $w', (t) async {
      t.view.physicalSize = Size(w, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(() => closeStationMusic('music'));
      await t.pumpWidget(
          const MaterialApp(home: StationMedia(owner: 'music', music: true)));
      await t.pumpAndSettle();
      expect(find.text('Search on Spotify'), findsNothing);
      await t.tap(find.byTooltip('Search on Spotify'));
      await t.pumpAndSettle();
      expect(find.text('Search on Spotify'), findsOneWidget);
      await t.tap(find.byTooltip('Close search'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(const MaterialApp(home: YumeAI('assistant', null)));
      await t.pumpAndSettle();
      expect(find.byTooltip('AI settings'), findsNothing);
      final toggle = find.byType(Switch);
      expect(t.widget<Switch>(toggle).value, isFalse);
      for (final enabled in [true, false]) {
        await t.tap(toggle);
        await t.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(t.widget<Switch>(toggle).value, enabled);
      }
      expect(find.textContaining('Gemini'), findsNothing);
      await t.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await t.pumpAndSettle();
      expect(find.text('YumeAI'), findsNothing);
      expect(find.textContaining('API key'), findsNothing);
      expect(find.textContaining('Gemini'), findsNothing);
      closeStationMusic('music');
      await t.pump();
      expect(t.takeException(), isNull);
    });
  }
}
