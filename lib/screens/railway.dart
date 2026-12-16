import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';

const lilac = Color(0xffd2a6fa);
const soft = Color(0xffbab5c7);
const railTitle =
    TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.7);
const space = SizedBox(height: 20);

// The two panoramas share a single asset. Fit each half independently.
class Landscape extends StatelessWidget {
  final bool station;
  const Landscape({super.key, this.station = false});
  @override
  Widget build(BuildContext context) => ClipRect(
      child: FittedBox(
          fit: BoxFit.cover,
          alignment: station ? Alignment.center : Alignment.centerRight,
          child: SizedBox(
              width: 1000,
              height: 498,
              child: ClipRect(
                  child: OverflowBox(
                      maxWidth: 1000,
                      minWidth: 1000,
                      maxHeight: 1000,
                      minHeight: 1000,
                      alignment: station
                          ? Alignment.topCenter
                          : Alignment.bottomCenter,
                      child: Image.asset('assets/images/railway.png',
                          fit: BoxFit.fill))))));
}

class WeekRoute extends StatelessWidget {
  final List<Entry> entries;
  final VoidCallback onTap;
  final bool detailed;
  const WeekRoute(this.entries, this.onTap, {this.detailed = false, super.key});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final days = <int>{};
    for (final e in entries) {
      for (final event in e.details.history) {
        final date = event.at.toLocal();
        if (date.isBefore(monday)) break;
        if (!date.isAfter(now)) days.add(date.weekday);
      }
    }
    return InkWell(
        onTap: onTap,
        child: Column(children: [
          Row(children: [
            Expanded(
                child: Text(detailed ? 'Weekly journey' : 'Your week',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800))),
            Text('${days.length} active ${days.length == 1 ? "day" : "days"}',
                style: TextStyle(color: Theme.of(context).colorScheme.primary))
          ]),
          const SizedBox(height: 8),
          ExcludeSemantics(
              child: SizedBox(
                  height: detailed ? 74 : 46,
                  width: double.infinity,
                  child: CustomPaint(
                      painter: _RoutePaint(days, now.weekday, detailed,
                          Theme.of(context).colorScheme.primary)))),
          Row(children: [
            for (final day in 'MTWTFSS'.split(''))
              Expanded(
                  child: Center(
                      child: Text(day,
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 12))))
          ])
        ]));
  }
}

class _RoutePaint extends CustomPainter {
  final Set<int> days;
  final int today;
  final bool detailed;
  final Color lilac;
  _RoutePaint(this.days, this.today, this.detailed, this.lilac);
  @override
  void paint(Canvas c, Size s) {
    final d = s.width / 7, y = s.height - 10;
    final brush = Paint()..strokeCap = StrokeCap.round;
    if (detailed) {
      for (int j = 0; j < 10; j++) {
        final path = Path()..moveTo(0, y - 10 + j * 2);
        for (final p in const [
          (.12, 22.0),
          (.22, 16.0),
          (.34, 45.0),
          (.4, 51.0),
          (.51, 24.0),
          (.62, 36.0),
          (.72, 16.0),
          (.87, 41.0),
          (1.0, 12.0)
        ]) {
          path.lineTo(p.$1 * s.width, y - p.$2 + j * 3);
        }
        c.drawPath(
            path,
            brush
              ..style = PaintingStyle.stroke
              ..strokeWidth = .8
              ..color = const Color(0x456b4c96));
      }
    }
    brush.style = PaintingStyle.fill;
    final line = Path()..moveTo(d / 2, y);
    for (int i = 1; i < 7; i++) {
      line.quadraticBezierTo(
          i * d, y + (detailed ? (i.isOdd ? -9 : 9) : 0), (i + .5) * d, y);
    }
    c.drawPath(
        line,
        brush
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..color = const Color(0xff635b77));
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, (today - .5) * d, s.height));
    c.drawPath(line, brush..color = lilac);
    c.restore();
    for (int i = 1; i <= 7; i++) {
      final pt = Offset((i - .5) * d, y);
      c.drawCircle(
          pt,
          4.7,
          brush
            ..style = PaintingStyle.fill
            ..color = days.contains(i) ? lilac : soft);
      if (!days.contains(i))
        c.drawCircle(pt, 3.1, brush..color = const Color(0xff14101e));
    }
    c.translate((today - .5) * d, y - 16);
    c.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-16, -7, 32, 15), const Radius.circular(3)),
        brush..color = const Color(0xff9866c9));
    c.drawLine(
        const Offset(-13, -7),
        const Offset(13, -7),
        brush
          ..color = lilac
          ..strokeWidth = 2);
    for (int i = 0; i < 5; i++)
      c.drawRect(Rect.fromLTWH(-13 + i * 5.5, -4, 4, 6),
          brush..color = const Color(0xffffdd96));
    for (final x in [-10.0, 10.0])
      c.drawCircle(Offset(x, 9), 2.4, brush..color = soft);
  }

  @override
  bool shouldRepaint(_RoutePaint old) => true;
}

class Ticket extends StatelessWidget {
  final Map<String, String> stats;
  const Ticket(this.stats, {super.key});
  @override
  Widget build(BuildContext context) => ClipPath(
      clipper: _Notches(),
      child: Container(
          decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
            Color.alphaBlend(
                Theme.of(context).colorScheme.primary.withAlpha(54),
                Theme.of(context).colorScheme.surface),
            Theme.of(context).colorScheme.surface
          ])),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 20),
          child: Row(children: [
            for (final pair in [
              ('Titles saved', 'Titles'),
              ('Completed', 'Completed'),
              ('Average rating', 'Avg rating')
            ])
              Expanded(
                  child: Column(children: [
                Text(stats[pair.$1]!.split(' / ').first, style: railTitle),
                Text(pair.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant))
              ])),
            const SizedBox(width: 8),
            Column(children: [
              for (int i = 0; i < 16; i++)
                Container(
                    width: 17,
                    height: i % 3 == 0 ? 2 : 1,
                    margin: const EdgeInsets.only(bottom: 2),
                    color: Theme.of(context).colorScheme.primary.withAlpha(170))
            ]),
            const SizedBox(width: 6)
          ])));
}

class _Notches extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final shape = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(12)));
    final holes = Path();
    for (final x in [0.0, size.width])
      holes.addOval(
          Rect.fromCircle(center: Offset(x, size.height / 2), radius: 8));
    for (double i = 0; i < size.height; i += 7)
      holes.addRect(Rect.fromLTWH(size.width - 46, i, 1.4, 4));
    return Path.combine(PathOperation.difference, shape, holes);
  }

  @override
  bool shouldReclip(_Notches old) => false;
}
