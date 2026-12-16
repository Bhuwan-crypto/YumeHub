import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum StationTheme {
  midnight('Midnight Express', 0xff14121e, 0xff282335, 0xffd4abff),
  sakura('Sakura Dusk', 0xff21121e, 0xff402338, 0xffffafcf),
  ocean('Moonlit Coast', 0xff09162a, 0xff162e4f, 0xff9dccff),
  forest('Cedar Valley', 0xff0b1a17, 0xff18352c, 0xffaae3bb),
  amber('Amber Line', 0xff211512, 0xff40271e, 0xffffbd77),
  snow('Snowfall', 0xff191c2c, 0xff31374e, 0xffdceaff),
  pearl('Pearl White', 0xfff5f5f7, 0xffffffff, 0xff0063cc),
  sage('Sea Glass', 0xffeff7f5, 0xffffffff, 0xff007462),
  petal('Rose Quartz', 0xfffff5f7, 0xffffffff, 0xffb22b60),
  linen('Warm Ivory', 0xfffaf7f1, 0xfffffefd, 0xff905424);

  const StationTheme(this.label, this.base, this.card, this.highlight);
  final String label;
  final int base, card, highlight;
  bool get light => background.computeLuminance() > .5;
  Color get ink => light ? const Color(0xff1d1d20) : Colors.white;
  ColorScheme get scheme => light
      ? ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light)
          .copyWith(
              primary: accent,
              secondary: accent,
              onPrimary: Colors.white,
              onSecondary: Colors.white,
              surface: surface,
              onSurface: ink,
              surfaceContainerLow: surface,
              surfaceContainer: surface,
              surfaceContainerHigh:
                  Color.alphaBlend(accent.withAlpha(12), surface),
              surfaceContainerHighest:
                  Color.alphaBlend(accent.withAlpha(19), surface),
              onSurfaceVariant: const Color(0xff565962),
              outlineVariant: const Color(0xffdcdfe5),
              surfaceTint: Colors.transparent)
      : ColorScheme.dark(
          primary: accent,
          secondary: accent,
          surface: surface,
          error: const Color(0xffff70ae));
  Color get accent => Color(highlight);
  Color get background => Color(base);
  Color get surface => Color(card);
}

final themeChoice = ValueNotifier(StationTheme.midnight);
const _key = 'appearance.theme';
Future<void> restoreTheme() async {
  final name = (await SharedPreferences.getInstance()).getString(_key);
  themeChoice.value =
      StationTheme.values.where((v) => v.name == name).firstOrNull ??
          StationTheme.midnight;
}

class Scenery extends StatelessWidget {
  final StationTheme? choice;
  const Scenery({super.key, this.choice});
  @override
  Widget build(BuildContext context) {
    final palette = choice ?? themeChoice.value;
    final i = switch (palette) {
      StationTheme.pearl => 5,
      StationTheme.sage => 3,
      StationTheme.petal => 1,
      StationTheme.linen => 4,
      _ => palette.index
    };
    if (palette.light)
      return Stack(fit: StackFit.expand, children: [
        Scenery(choice: StationTheme.values[i]),
        DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [
              palette.background.withAlpha(175),
              palette.accent.withAlpha(40),
              Colors.white30
            ])))
      ]);
    return ClipRect(
        child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
                width: 752,
                height: 326,
                child: ClipRect(
                    child: OverflowBox(
                        minWidth: 1536,
                        maxWidth: 1536,
                        minHeight: 1024,
                        maxHeight: 1024,
                        alignment: Alignment(
                            i.isEven ? -.98 : .98, ((i ~/ 2) - 1) * .98),
                        child: Image.asset('assets/images/stations.png',
                            fit: BoxFit.fill))))));
  }
}

class ThemeDots extends StatelessWidget {
  final StationTheme palette;
  const ThemeDots(this.palette, {super.key});
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (final v in [1.0, .64, .3])
          Padding(
              padding: const EdgeInsets.only(right: 5),
              child: CircleAvatar(
                  radius: 9,
                  backgroundColor:
                      Color.lerp(palette.surface, palette.accent, v)))
      ]);
}

class ThemeChooser extends StatefulWidget {
  const ThemeChooser({super.key});
  @override
  State<ThemeChooser> createState() => _ThemeChooserState();
}

class _ThemeChooserState extends State<ThemeChooser> {
  StationTheme selected = themeChoice.value;
  double preview = .4;
  @override
  Widget build(BuildContext context) => AnimatedTheme(
      duration: const Duration(milliseconds: 220),
      data: ThemeData(
          colorScheme: selected.scheme,
          scaffoldBackgroundColor: selected.background),
      child: Scaffold(
          backgroundColor: selected.background,
          appBar: AppBar(
              title: const Text('Themes'),
              backgroundColor: selected.background),
          body: SafeArea(
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: ListView(
                          padding: const EdgeInsets.all(14),
                          children: [
                            for (final i in [6, 8, 0, 2, 4])
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Row(children: [
                                    Expanded(
                                        child: tile(StationTheme.values[i])),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: tile(StationTheme.values[i + 1]))
                                  ])),
                            Container(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 14, 14, 6),
                                decoration: BoxDecoration(
                                    color: selected.surface,
                                    borderRadius: BorderRadius.circular(16)),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('Theme preview',
                                          style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold)),
                                      Row(children: [
                                        Icon(Icons.play_circle_fill,
                                            size: 32, color: selected.accent),
                                        const SizedBox(width: 8),
                                        Text(
                                            '${(preview * 204) ~/ 60}:${((preview * 204).floor() % 60).toString().padLeft(2, "0")}'),
                                        Expanded(
                                            child: Slider(
                                                activeColor: selected.accent,
                                                inactiveColor:
                                                    selected.background,
                                                value: preview,
                                                onChanged: (v) => setState(
                                                    () => preview = v))),
                                        const Text('3:24')
                                      ])
                                    ])),
                            const SizedBox(height: 14),
                            FilledButton(
                                style: FilledButton.styleFrom(
                                    backgroundColor: selected.accent,
                                    foregroundColor: selected.background,
                                    minimumSize: const Size.fromHeight(50)),
                                onPressed: () async {
                                  final choice = selected;
                                  try {
                                    if (!await (await SharedPreferences
                                            .getInstance())
                                        .setString(_key, choice.name))
                                      throw StateError('storage');
                                    themeChoice.value = choice;
                                    if (context.mounted) Navigator.pop(context);
                                  } catch (_) {
                                    if (context.mounted)
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'Could not save theme.')));
                                  }
                                },
                                child: const Text('Apply theme'))
                          ]))))));
  Widget tile(StationTheme t) => Semantics(
      selected: selected == t,
      button: true,
      child: InkWell(
          onTap: () => setState(() => selected = t),
          child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              clipBehavior: Clip.antiAlias,
              foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      width: 2,
                      color: selected == t
                          ? t.accent
                          : t.light
                              ? const Color(0xffd8dbe1)
                              : Colors.white10)),
              decoration: BoxDecoration(
                  color: t.surface, borderRadius: BorderRadius.circular(16)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                        aspectRatio: 1.85,
                        child: Stack(fit: StackFit.expand, children: [
                          Scenery(choice: t),
                          if (selected == t)
                            Positioned(
                                top: 8,
                                right: 8,
                                child: CircleAvatar(
                                    radius: 13,
                                    backgroundColor: t.accent,
                                    child: Icon(Icons.check,
                                        size: 18, color: t.background)))
                        ])),
                    Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(t.label,
                                      style: TextStyle(
                                          color: t.ink,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold))),
                              const SizedBox(height: 8),
                              ThemeDots(t)
                            ]))
                  ]))));
}
