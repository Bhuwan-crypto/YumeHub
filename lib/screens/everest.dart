import 'package:material_ui/material_ui.dart';
import '../services/everest.dart';

const _art = 'assets/images/everest.png';
Color _rewardInk(ColorScheme scheme) =>
    scheme.brightness == Brightness.light ? const Color(0xff815000) : _gold;

const _gold = Color(0xffffd579);
const _strong = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
const _gap = SizedBox(height: 14);

class EverestCard extends StatelessWidget {
  final Everest model;
  final bool compact;
  const EverestCard(this.model, {super.key, this.compact = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final a = model.climb;
        return Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(compact ? 14 : 20),
            clipBehavior: Clip.antiAlias,
            child: Ink(
                decoration: BoxDecoration(
                    image: DecorationImage(
                        image: const AssetImage(_art),
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -.75),
                        colorFilter: ColorFilter.mode(
                            scheme.surface.withAlpha(75), BlendMode.srcOver))),
                child: InkWell(
                    onTap: () {
                      model.refresh();
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => EverestPage(model)));
                    },
                    child: Container(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                          scheme.surface,
                          scheme.surface.withAlpha(222),
                          scheme.surface.withAlpha(190)
                        ])),
                        padding: EdgeInsets.symmetric(
                            horizontal: 14, vertical: compact ? 10 : 19),
                        child: Row(children: [
                          Icon(Icons.landscape_rounded,
                              color: scheme.primary, size: 24),
                          const SizedBox(width: 9),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('Everest Journey',
                                    style: TextStyle(
                                        color: scheme.onSurface,
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold)),
                                if (!compact)
                                  Text(
                                      '${camps[a.camp]}  ·  ${model.projected ? "~" : ""}${a.xp} XP',
                                      style: TextStyle(color: scheme.primary)),
                                const SizedBox(height: 5),
                                LinearProgressIndicator(
                                    value: a.fraction,
                                    minHeight: 3,
                                    color: scheme.primary,
                                    backgroundColor:
                                        scheme.primary.withAlpha(38))
                              ])),
                          const SizedBox(width: 14),
                          Text('Lv. ${a.level}',
                              style: TextStyle(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.bold)),
                          Icon(Icons.chevron_right,
                              color: scheme.onSurface, size: 18)
                        ])))));
      });
}

class EverestPage extends StatefulWidget {
  final Everest model;
  const EverestPage(this.model, {super.key});
  @override
  State<EverestPage> createState() => _EverestPageState();
}

class _EverestPageState extends State<EverestPage> {
  Everest get m => widget.model;
  int? selected;
  static const points = [
    Offset(.27, .85),
    Offset(.55, .72),
    Offset(.38, .58),
    Offset(.60, .43),
    Offset(.43, .28),
    Offset(.5, .105)
  ];
  Future<void> inspect(BuildContext ctx, int i) async {
    setState(() => selected = i);
    await _Achievements(m).inspect(ctx, i);
    if (mounted) setState(() => selected = null);
  }

  ColorScheme get scheme => Theme.of(context).colorScheme;
  Widget panel(List<Widget> children) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: scheme.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: const Text('Everest Journey', style: _strong),
          actions: [
            if (m.cloud)
              IconButton(
                  tooltip: 'Refresh journey',
                  onPressed: () => m.refresh(),
                  icon: const Icon(Icons.refresh))
          ]),
      body: SafeArea(
          top: false,
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListenableBuilder(
                      listenable: m,
                      builder: (context, _) {
                        final a = m.climb;
                        final chosen = selected ?? a.camp;

                        final history = m.data?['history'] as List? ?? [];
                        return ListView(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
                            children: [
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(24),
                                  child: AspectRatio(
                                      aspectRatio: 1,
                                      child:
                                          LayoutBuilder(builder: (context, c) {
                                        final w = c.maxWidth;
                                        return Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              Image.asset(_art,
                                                  fit: BoxFit.cover),
                                              DecoratedBox(
                                                  decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                          begin: Alignment
                                                              .topCenter,
                                                          end: Alignment
                                                              .bottomCenter,
                                                          colors: [
                                                    scheme.primary
                                                        .withAlpha(20),
                                                    scheme.primary
                                                        .withAlpha(50),
                                                    scheme.primary
                                                        .withAlpha(90),
                                                  ]))),
                                              TweenAnimationBuilder<double>(
                                                  tween: Tween(
                                                      begin: 0,
                                                      end: a.location),
                                                  duration: const Duration(
                                                      milliseconds: 1150),
                                                  curve: Curves.easeOutCubic,
                                                  builder: (_, value, __) =>
                                                      CustomPaint(
                                                          painter: _Trail(
                                                              points,
                                                              value,
                                                              scheme.primary))),
                                              for (final (i, p)
                                                  in points.indexed)
                                                Positioned(
                                                    left: w * p.dx - 22,
                                                    top: w * p.dy - 22,
                                                    width: 44,
                                                    height: 44,
                                                    child: Semantics(
                                                        button: true,
                                                        selected: i == chosen,
                                                        label:
                                                            '${camps[i]}, level ${milestones[i]}',
                                                        child: GestureDetector(
                                                            behavior:
                                                                HitTestBehavior
                                                                    .opaque,
                                                            onTap: () => inspect(
                                                                context, i),
                                                            child: Center(
                                                                child:
                                                                    AnimatedContainer(
                                                                        duration: const Duration(
                                                                            milliseconds:
                                                                                220),
                                                                        width: i ==
                                                                                chosen
                                                                            ? 23
                                                                            : 14,
                                                                        height: i ==
                                                                                chosen
                                                                            ? 23
                                                                            : 14,
                                                                        decoration:
                                                                            BoxDecoration(
                                                                                shape: BoxShape.circle,
                                                                                color: i == chosen
                                                                                    ? _gold
                                                                                    : a.xp >= campXp[i]
                                                                                        ? scheme.primary
                                                                                        : scheme.surface,
                                                                                border: Border.all(color: scheme.onSurface, width: 2),
                                                                                boxShadow: [
                                                                              BoxShadow(color: scheme.primary.withAlpha(150), blurRadius: 12, spreadRadius: 3)
                                                                            ])))))),
                                              for (final (i, p) in points.indexed)
                                                Positioned(
                                                    left: p.dx <= .5
                                                        ? w * p.dx + 15
                                                        : null,
                                                    right: p.dx > .5
                                                        ? w * (1 - p.dx) + 15
                                                        : null,
                                                    top: w * p.dy - 13,
                                                    child: GestureDetector(
                                                        onTap: () =>
                                                            inspect(context, i),
                                                        child: Container(
                                                            padding: const EdgeInsets.symmetric(
                                                                horizontal: 8,
                                                                vertical: 5),
                                                            decoration: BoxDecoration(
                                                                color: i ==
                                                                        chosen
                                                                    ? scheme
                                                                        .primary
                                                                    : scheme
                                                                        .surface
                                                                        .withAlpha(
                                                                            238),
                                                                borderRadius:
                                                                    BorderRadius.circular(9)),
                                                            child: Text(camps[i], style: TextStyle(color: i == chosen ? scheme.onPrimary : scheme.onSurface, fontWeight: FontWeight.w700, fontSize: 12)))))
                                            ]);
                                      }))),
                              if (m.loading) const LinearProgressIndicator(),
                              Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(5, 16, 5, 22),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Expanded(
                                              child: Text(
                                                  'Level ${a.level}  ·  ${camps[a.camp]}',
                                                  style: _strong)),
                                          Text('${a.xp} XP',
                                              style: TextStyle(
                                                  color: scheme.primary,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 16))
                                        ]),
                                        const SizedBox(height: 10),
                                        LinearProgressIndicator(
                                            value: a.fraction,
                                            minHeight: 6,
                                            color: scheme.primary,
                                            backgroundColor:
                                                scheme.primary.withAlpha(35),
                                            borderRadius:
                                                BorderRadius.circular(6)),
                                        const SizedBox(height: 8),
                                        Wrap(
                                            spacing: 10,
                                            runSpacing: 5,
                                            children: [
                                              Text(
                                                  a.level == 100
                                                      ? 'Everest Legend'
                                                      : '${a.remaining} XP to level ${a.level + 1}',
                                                  style: TextStyle(
                                                      fontSize: 13,
                                                      color: scheme
                                                          .onSurfaceVariant)),
                                              if (m.projected || m.failed)
                                                Tooltip(
                                                    message: !m.cloud
                                                        ? 'Sign in and sync to confirm badges.'
                                                        : m.failed
                                                            ? 'Cloud verification unavailable. Showing your local estimate.'
                                                            : '${m.confirmed} XP confirmed. Sync your list to verify new progress.',
                                                    child: Text(
                                                        'Local estimate',
                                                        style: TextStyle(
                                                            color:
                                                                scheme.primary,
                                                            fontSize: 12)))
                                            ])
                                      ])),
                              panel([_Achievements(m)]),
                              _gap,
                              panel([
                                _details(
                                    'How to climb', Icons.terrain_outlined, [
                                  Text(
                                      'Update My List to climb. Earn the Base Camp badge at 500 XP and reach the summit at 100,000 XP. Repeats count once.',
                                      style: TextStyle(
                                          color: scheme.onSurfaceVariant)),
                                  _gap,
                                  for (final rule in [
                                    ('Anime, TV or K-drama episode', 10),
                                    ('Manga or manhwa chapter', 5),
                                    ('Finish an anime, show or game', 100),
                                    ('Finish a movie', 50)
                                  ])
                                    Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 6),
                                        child: Row(children: [
                                          Expanded(child: Text(rule.$1)),
                                          Text('+${rule.$2} XP',
                                              style: TextStyle(
                                                  color: scheme.primary))
                                        ]))
                                ]),
                                Divider(
                                    height: 1,
                                    color: scheme.primary.withAlpha(35)),
                                _details('My List progress',
                                    Icons.auto_stories_outlined, [
                                  if (m.contributions.isEmpty)
                                    const Text(
                                        'Log an episode or chapter to start climbing.'),
                                  for (final item in m.contributions.take(12))
                                    ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        dense: true,
                                        title: Text(item.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis),
                                        trailing: Text('${item.value} XP',
                                            style: TextStyle(
                                                color: scheme.primary)))
                                ]),
                                if (history.isNotEmpty) ...[
                                  Divider(
                                      height: 1,
                                      color: scheme.primary.withAlpha(35)),
                                  _details('Confirmed XP', Icons.history, [
                                    for (final item in history)
                                      ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(item['at']
                                              .toString()
                                              .split('T')
                                              .first),
                                          trailing: Text('+${item["xp"]} XP'))
                                  ])
                                ]
                              ])
                            ]);
                      })))));
  Widget _details(
          String label, IconData icon, List<Widget> items) =>
      ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          leading: Icon(icon, size: 21),
          title: Text(label,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: items);
}

class _Trail extends CustomPainter {
  final List<Offset> points;
  final double progress;
  final Color accent;
  _Trail(this.points, this.progress, this.accent);
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    for (int i = 0; i < points.length - 1; i++) {
      final a = points[i] * size.width, b = points[i + 1] * size.width;
      canvas.drawLine(
          a,
          b,
          Paint()
            ..color = const Color(0x77061028)
            ..strokeWidth = 5);
      for (int k = 0; k < 9; k++) {
        final t = k / 9;
        canvas.drawLine(Offset.lerp(a, b, t)!, Offset.lerp(a, b, t + .053)!,
            stroke..color = Colors.white70);
      }
      final p = Offset.lerp(a, b, (progress - i).clamp(0, 1))!;
      if (progress > i) canvas.drawLine(a, p, stroke..color = accent);
      if (progress > i && progress < i + 1)
        canvas.drawCircle(p, 5, Paint()..color = _gold);
    }
  }

  @override
  bool shouldRepaint(_Trail old) =>
      accent != old.accent || progress != old.progress;
}

class _Achievements extends StatelessWidget {
  final Everest model;
  const _Achievements(this.model);
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final a = model.climb;
    final badges = model.badges;
    final count = List.generate(6, (i) => i)
        .where((i) => badges.contains(i) || a.xp >= campXp[i])
        .length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: Text('Achievements', style: _strong)),
        Text('$count / 6',
            style:
                TextStyle(color: scheme.primary, fontWeight: FontWeight.bold))
      ]),
      const SizedBox(height: 5),
      _gap,
      LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth < 284 ? 2 : 3;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (int i = 0; i < 6; i++)
            SizedBox(
                width: (box.maxWidth - 8 * (cols - 1)) / cols,
                child: tile(context, i, a, badges.contains(i)))
        ]);
      })
    ]);
  }

  Widget tile(BuildContext context, int i, Ascent a, bool confirmed) {
    final scheme = Theme.of(context).colorScheme;
    final goal = campXp[i];
    final reached = confirmed || a.xp >= goal;
    final color = reached ? _rewardInk(scheme) : scheme.onSurfaceVariant;
    final state = confirmed
        ? 'Unlocked'
        : reached
            ? 'Local'
            : '${campXp[i]} XP';
    Widget medal(double size) => _Medal(i, size, reached);
    return Material(
        color: reached
            ? Color.alphaBlend(_gold.withAlpha(35), scheme.surface)
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: () => inspect(context, i),
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 3),
                child: Column(children: [
                  TweenAnimationBuilder<double>(
                      tween: Tween(begin: .86, end: 1),
                      duration: Duration(milliseconds: 300 + 80 * i),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) =>
                          Transform.scale(scale: v, child: child),
                      child: medal(68)),
                  const SizedBox(height: 6),
                  FittedBox(
                      child: Text(camps[i],
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13))),
                  const SizedBox(height: 2),
                  FittedBox(
                      child: Text(state,
                          style: TextStyle(color: color, fontSize: 11)))
                ]))));
  }

  Future<void> inspect(BuildContext context, int i) async {
    final scheme = Theme.of(context).colorScheme;
    final a = model.climb, goal = campXp[i];
    final confirmed = model.badges.contains(i),
        reached = confirmed || a.xp >= goal;
    final color = reached ? _rewardInk(scheme) : scheme.primary;
    await showModalBottomSheet<void>(
        context: context,
        backgroundColor: scheme.surface,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _Medal(i, 124, reached),
                  _gap,
                  Text(rewards[i],
                      style: _strong.copyWith(
                          color: reached ? color : scheme.onSurface,
                          fontSize: 21)),
                  const SizedBox(height: 6),
                  Text('${camps[i]}  ·  Level ${milestones[i]}  ·  $goal XP',
                      style: TextStyle(color: color)),
                  _gap,
                  Text(
                      confirmed
                          ? 'This badge is in your collection.'
                          : reached
                              ? 'Reached on this device. Sync your progress to confirm this badge.'
                              : '${goal - a.xp} more XP to unlock this badge.',
                      textAlign: TextAlign.center),
                  if (!reached) ...[
                    _gap,
                    LinearProgressIndicator(value: a.xp / goal, color: color)
                  ]
                ]))));
  }
}

class _Medal extends StatelessWidget {
  final int index;
  final double size;
  final bool reached;
  const _Medal(this.index, this.size, this.reached);
  static const icons = [
    Icons.cabin_rounded,
    Icons.ac_unit_rounded,
    Icons.terrain_rounded,
    Icons.explore_rounded,
    Icons.flag_rounded,
    Icons.workspace_premium_rounded
  ];
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = Icon(icons[index],
        size: size * .39,
        color: reached ? Colors.white : scheme.onSurfaceVariant);
    return RepaintBoundary(
        child: SizedBox.square(
            dimension: size,
            child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(
                    milliseconds:
                        reached && !MediaQuery.disableAnimationsOf(context)
                            ? 1550
                            : 0),
                builder: (_, shine, child) => CustomPaint(
                    painter: _Coin(reached, scheme),
                    foregroundPainter: reached ? _Shine(shine) : null,
                    child: child),
                child: Center(
                    child: reached
                        ? ShaderMask(
                            shaderCallback: (rect) => const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xfffffcd9),
                                      Color(0xffffd164),
                                      Color(0xffd48b28),
                                      Color(0xffffe688)
                                    ]).createShader(rect),
                            child: icon)
                        : icon))));
  }
}

class _Coin extends CustomPainter {
  final bool gold;
  final ColorScheme scheme;
  const _Coin(this.gold, this.scheme);
  @override
  bool shouldRepaint(_Coin old) => scheme != old.scheme || gold != old.gold;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    canvas.translate(50, 50);
    const light = Color(0xfffff8cb),
        sun = Color(0xffffce57),
        bronze = Color(0xffb76913),
        deep = Color(0xff613205);
    const metal = SweepGradient(colors: [
      bronze,
      light,
      sun,
      deep,
      sun,
      light,
      bronze,
      light,
      sun,
      bronze
    ]);
    final rim = Paint()
      ..shader = metal.createShader(const Rect.fromLTWH(-50, -50, 100, 100));
    final silver = Paint()..color = scheme.outline;
    if (gold)
      canvas.drawCircle(
          Offset.zero,
          42,
          Paint()
            ..color = const Color(0x50ffc357)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
    canvas.drawCircle(
        const Offset(0, 2), 45, Paint()..color = gold ? deep : scheme.surface);
    canvas.drawCircle(Offset.zero, 45, gold ? rim : silver);
    canvas.drawCircle(
        Offset.zero, 41, Paint()..color = gold ? deep : scheme.surface);
    canvas.drawCircle(Offset.zero, 39, gold ? rim : silver);
    canvas.drawCircle(
        Offset.zero,
        36,
        Paint()
          ..shader = RadialGradient(
                  center: const Alignment(-.3, -.6),
                  radius: 1.5,
                  colors: gold
                      ? const [
                          Color(0xff644421),
                          Color(0xff301c0d),
                          Color(0xff100d12)
                        ]
                      : [scheme.surfaceContainerHighest, scheme.surface])
              .createShader(const Rect.fromLTWH(-36, -36, 72, 72)));
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(side, 1);
      for (int i = 0; i < 6; i++) {
        canvas.save();
        canvas.rotate(.73 - i * .26);
        canvas.translate(29, 0);
        canvas.rotate(.55);
        canvas.drawOval(
            const Rect.fromLTWH(-1.7, -4.4, 3.4, 8.8),
            Paint()
              ..color =
                  gold ? (i.isEven ? light : sun) : scheme.outlineVariant);
        canvas.restore();
      }
      canvas.restore();
    }
    for (final y in [-27.0, 27.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(0, y - 4)
            ..lineTo(3, y)
            ..lineTo(0, y + 4)
            ..lineTo(-3, y)
            ..close(),
          gold ? rim : silver);
    }
    canvas.restore();
  }
}

class _Shine extends CustomPainter {
  final double position;
  const _Shine(this.position);
  @override
  bool shouldRepaint(_Shine old) => position != old.position;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    canvas.save();
    canvas.clipPath(Path()..addOval(const Rect.fromLTWH(5, 5, 90, 90)));
    canvas.translate(170 * position - 45, 0);
    canvas.rotate(.34);
    const strip = Rect.fromLTWH(-17, -50, 34, 180);
    canvas.drawRect(
        strip,
        Paint()
          ..shader = const LinearGradient(colors: [
            Colors.transparent,
            Color(0x77fffde2),
            Colors.transparent
          ]).createShader(strip));
    canvas.restore();
    canvas.translate(78, 17);
    canvas.drawPath(
        Path()
          ..moveTo(0, -12)
          ..lineTo(2, -2)
          ..lineTo(10, 0)
          ..lineTo(2, 2)
          ..lineTo(0, 12)
          ..lineTo(-2, 2)
          ..lineTo(-10, 0)
          ..lineTo(-2, -2)
          ..close(),
        Paint()..color = const Color(0xfffffbe3));
    canvas.restore();
  }
}
