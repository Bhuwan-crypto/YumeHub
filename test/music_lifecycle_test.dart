import 'package:first_app/screens/music_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Backgrounding suspends polling without stopping audio',
      (tester) async {
    const channel = MethodChannel('yumehub/deck');
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'status') return [1, 100, 1000, true];
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final deck = MusicDeck()..tracks.add('Test track');
    addTearDown(deck.dispose);
    deck.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await deck.start(0);
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, ['load', 'status', 'status']);
    deck.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 3));
    expect(calls, ['load', 'status', 'status']);
    expect(deck.playing, isTrue);
    deck.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls.last, 'status');
    expect(calls.length, 4);
    deck.stop();
  });
}
