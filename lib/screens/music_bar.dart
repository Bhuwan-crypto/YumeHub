import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

final musicDeck = MusicDeck();

class MusicDeck extends ChangeNotifier with WidgetsBindingObserver {
  static const _channel = MethodChannel('yumehub/deck');
  final tracks = <String>[];
  int index = -1, token = 0, position = 0, duration = 0;
  Timer? timer;
  bool playing = false, error = false;
  bool get active => index >= 0;
  String get title => active ? tracks[index] : '';
  String get artist => 'On this device';
  // Suspend only UI polling. Native playback and track completion continue.
  bool foreground = true;
  void _monitor() {
    timer?.cancel();
    if (foreground && active && !error) {
      timer = Timer.periodic(const Duration(milliseconds: 450), (_) => poll());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    _monitor();
    if (foreground && active && !error) unawaited(poll());
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  MusicDeck() {
    WidgetsBinding.instance.addObserver(this);
    foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _channel.setMethodCallHandler((call) async {
      if (!active || call.arguments != token) return;
      if (call.method == 'done') await skip(1);
      if (call.method == 'failed') fail();
    });
  }
  void fail() {
    timer?.cancel();
    error = true;
    playing = false;
    notifyListeners();
  }

  Future<void> poll() async {
    if (!active) return;
    try {
      final s = await _channel.invokeListMethod<dynamic>('status');
      if (s == null || s.first != token || !active) return;
      if (s[1] == position && s[2] == duration && s[3] == playing) return;
      position = s[1];
      duration = s[2];
      playing = s[3];
      notifyListeners();
    } on PlatformException {
      if (active) fail();
    }
  }

  Future<void> start(int i) async {
    if (i < 0 || i >= tracks.length) return;
    timer?.cancel();
    index = i;
    position = 0;
    duration = 0;
    error = false;
    playing = false;
    final generation = ++token;
    notifyListeners();
    try {
      await _channel.invokeMethod('load', {'token': generation, 'index': i});
      if (token != generation) return;
      _monitor();
      await poll();
    } catch (_) {
      if (generation == token) fail();
    }
  }

  Future<void> command(String action, [int? value]) async {
    try {
      await _channel.invokeMethod(action, value);
      await poll();
    } catch (_) {
      if (active) fail();
    }
  }

  Future<void> toggle() => error ? start(index) : command('toggle');
  Future<void> skip(int delta) {
    const first = 0;
    final count = tracks.length;
    return start(first + (index - first + delta) % count);
  }

  void stop({bool clear = false}) {
    if (!active && !clear) return;
    timer?.cancel();
    token++;
    index = -1;
    playing = false;
    if (clear) tracks.clear();
    unawaited(command(clear ? 'clear' : 'stop'));
    if (clear) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  Future<void> pick(BuildContext c, VoidCallback stopVideo) async {
    final session = token;
    try {
      final selection = await _channel.invokeListMethod<String>('pick');
      if (selection == null ||
          selection.isEmpty ||
          !c.mounted ||
          session != token) return;
      final first = tracks.length;
      tracks.addAll(selection);
      stopVideo();
      await start(first);
    } catch (_) {
      if (c.mounted)
        ScaffoldMessenger.of(c).showSnackBar(
            const SnackBar(content: Text('Could not open the audio picker.')));
    }
  }
}

class MusicBar extends StatelessWidget {
  const MusicBar({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: musicDeck,
      builder: (c, _) {
        final d = musicDeck;
        final colors = Theme.of(c).colorScheme;
        if (!d.active) return const SizedBox.shrink();
        return Material(
            color: colors.surface,
            child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 5, 10, 2),
                        child: Material(
                            color: Color.alphaBlend(
                                colors.primary.withAlpha(22), colors.surface),
                            borderRadius: BorderRadius.circular(16),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                      height: 56,
                                      child: Row(children: [
                                        Expanded(
                                            child: InkWell(
                                                onTap: () =>
                                                    showModalBottomSheet<void>(
                                                        context: c,
                                                        showDragHandle: true,
                                                        isScrollControlled:
                                                            true,
                                                        builder: (_) =>
                                                            const _DeckSheet()),
                                                child: Row(children: [
                                                  const SizedBox(width: 9),
                                                  ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                      child: Image.asset(
                                                          'assets/images/window_seat.png',
                                                          width: 39,
                                                          height: 39,
                                                          fit: BoxFit.cover)),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                      child: Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                        Text(d.title,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: const TextStyle(
                                                                fontSize: 14,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700)),
                                                        Text(
                                                            d.error
                                                                ? 'Tap retry'
                                                                : d.artist,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                                fontSize: 11,
                                                                color: colors
                                                                    .onSurfaceVariant))
                                                      ]))
                                                ]))),
                                        IconButton(
                                            tooltip: d.error
                                                ? 'Retry'
                                                : d.playing
                                                    ? 'Pause audio'
                                                    : 'Play audio',
                                            onPressed: d.toggle,
                                            icon: Icon(
                                                d.error
                                                    ? Icons.refresh
                                                    : d.playing
                                                        ? Icons.pause_rounded
                                                        : Icons
                                                            .play_arrow_rounded,
                                                size: 29)),
                                        IconButton(
                                            tooltip: 'Next track',
                                            onPressed: () => d.skip(1),
                                            icon: const Icon(
                                                Icons.skip_next_rounded)),
                                        IconButton(
                                            tooltip: 'Close audio',
                                            onPressed: () => d.stop(),
                                            icon: const Icon(Icons.close,
                                                size: 18))
                                      ])),
                                  LinearProgressIndicator(
                                      value: d.duration > 0
                                          ? (d.position / d.duration)
                                              .clamp(0, 1)
                                          : 0,
                                      minHeight: 2,
                                      backgroundColor: Colors.transparent)
                                ]))))));
      });
}

class _DeckSheet extends StatelessWidget {
  const _DeckSheet();
  String clock(int ms) =>
      '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, "0")}';
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: musicDeck,
      builder: (c, _) {
        final d = musicDeck;
        return SafeArea(
            child: SizedBox(
                height: MediaQuery.sizeOf(c).height * .64,
                child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset('assets/images/window_seat.png',
                              height: 172, fit: BoxFit.cover)),
                      const SizedBox(height: 18),
                      Text(d.title, style: Theme.of(c).textTheme.titleLarge),
                      Text(d.artist),
                      Slider(
                          value: d.duration > 0
                              ? (d.position / d.duration).clamp(0, 1)
                              : 0,
                          onChanged: (v) =>
                              d.command('seek', (v * d.duration).round())),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(clock(d.position)),
                            Text(clock(d.duration))
                          ]),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                                onPressed: () => d.skip(-1),
                                icon: const Icon(Icons.skip_previous_rounded,
                                    size: 34)),
                            const SizedBox(width: 18),
                            IconButton.filled(
                                onPressed: d.toggle,
                                icon: Icon(
                                    d.playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 38)),
                            const SizedBox(width: 18),
                            IconButton(
                                onPressed: () => d.skip(1),
                                icon: const Icon(Icons.skip_next_rounded,
                                    size: 34))
                          ]),
                      const SizedBox(height: 12),
                      for (int i = 0; i < d.tracks.length; i++)
                        ListTile(
                            selected: d.index == i,
                            title: Text(d.tracks[i]),
                            leading: Icon(d.index == i
                                ? Icons.equalizer
                                : Icons.music_note_outlined),
                            onTap: () => d.start(i))
                    ])));
      });
}
