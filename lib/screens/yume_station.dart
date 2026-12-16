import 'yume_read.dart';
import 'yume_ai.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'railway.dart';
import 'station_media.dart';

const _fox = 'assets/images/sleeping_fox.png';

enum Destination {
  watch('Watch', 'YumeWatch', Icons.play_circle_outline),
  read('Read', 'YumeRead', Icons.menu_book_outlined),
  music('Music', 'YumeMusic', Icons.headphones_outlined),
  ai('YumeAI', 'YumeAI', Icons.auto_awesome_outlined);

  const Destination(this.label, this.title, this.icon);
  final String label, title;
  final IconData icon;
  void open(BuildContext context,
      [String owner = 'guest.local', WatchTracking? tracking]) {
    if (this == music || this == watch) {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => StationMedia(
                  owner: owner, music: this == music, tracking: tracking)));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => this == read
            ? YumeRead(owner, tracking)
            : YumeAI(owner, tracking)));
  }
}

class YumeStation extends StatelessWidget {
  final String owner;
  final WatchTracking? tracking;
  const YumeStation({super.key, this.tracking, this.owner = 'guest.local'});
  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          Image.asset(_fox,
              width: 48,
              height: 34,
              cacheWidth: 180,
              excludeFromSemantics: true),
          const SizedBox(width: 9),
          Text('Yume Station',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 19))
        ]),
        const SizedBox(height: 4),
        Row(children: [
          for (final item in Destination.values.take(4))
            Expanded(
                child: _PressFeedback(
                    child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => item.open(context, owner, tracking),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(children: [
                              if (item == Destination.watch ||
                                  item == Destination.read ||
                                  item == Destination.ai)
                                CustomPaint(
                                    size: const Size(34, 28),
                                    painter: _StationIcon(item,
                                        Theme.of(context).colorScheme.primary))
                              else
                                Icon(item.icon,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    size: 28),
                              const SizedBox(height: 4),
                              Text(item.label,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500))
                            ])))))
        ])
      ]);
}

class _StationIcon extends CustomPainter {
  final Destination item;
  final Color ink;
  const _StationIcon(this.item, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = ink
      ..strokeWidth = 1.7
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    if (item == Destination.ai) {
      canvas.scale(size.width / 34, size.height / 28);
      pen.strokeCap = StrokeCap.round;
      final face = Path()
        ..moveTo(4, 2)
        ..lineTo(12, 7)
        ..quadraticBezierTo(17, 5, 22, 7)
        ..lineTo(30, 2)
        ..lineTo(28, 13)
        ..lineTo(30, 16)
        ..quadraticBezierTo(23, 19, 19, 25)
        ..quadraticBezierTo(17, 27, 15, 25)
        ..quadraticBezierTo(11, 19, 4, 16)
        ..lineTo(6, 13)
        ..close();
      canvas.drawPath(face, pen);
      for (final x in [1.0, -1.0]) {
        canvas.drawLine(Offset(17 + x * 7, 14), Offset(17 + x * 4, 16), pen);
      }
      final star = Path()
        ..moveTo(17, 7)
        ..quadraticBezierTo(17.6, 11, 21, 11.6)
        ..quadraticBezierTo(17.6, 12, 17, 16)
        ..quadraticBezierTo(16.4, 12, 13, 11.6)
        ..quadraticBezierTo(16.4, 11, 17, 7);
      canvas.drawPath(star, pen..style = PaintingStyle.fill);
      canvas.drawCircle(const Offset(17, 21), 1.4, pen);
    } else if (item == Destination.watch) {
      final ticket = Path()
        ..moveTo(2, 5)
        ..lineTo(32, 5)
        ..lineTo(32, 11)
        ..cubicTo(28, 11, 28, 17, 32, 17)
        ..lineTo(32, 23)
        ..lineTo(2, 23)
        ..lineTo(2, 17)
        ..cubicTo(6, 17, 6, 11, 2, 11)
        ..close();
      canvas.drawPath(ticket, pen);
      canvas.drawPath(
          Path()
            ..moveTo(14, 10)
            ..lineTo(21, 14)
            ..lineTo(14, 18)
            ..close(),
          pen);
    } else {
      final book = Path()
        ..moveTo(2, 6)
        ..quadraticBezierTo(9, 2, 17, 6)
        ..quadraticBezierTo(25, 2, 32, 6)
        ..lineTo(32, 23)
        ..quadraticBezierTo(25, 19, 17, 23)
        ..quadraticBezierTo(9, 19, 2, 23)
        ..close();
      canvas.drawPath(book, pen);
      canvas.drawLine(const Offset(17, 6), const Offset(17, 23), pen);
      canvas.drawPath(
          Path()
            ..moveTo(24, 4)
            ..lineTo(28, 4)
            ..lineTo(28, 15)
            ..lineTo(26, 13)
            ..lineTo(24, 15)
            ..close(),
          pen..style = PaintingStyle.fill);
    }
  }

  @override
  bool shouldRepaint(_StationIcon old) => old.item != item || old.ink != ink;
}

class FeaturePreview extends StatelessWidget {
  final Destination item;
  const FeaturePreview(this.item, {super.key});
  @override
  Widget build(BuildContext context) {
    final features = switch (item) {
      Destination.music => [
          'Anime OSTs, K-pop and lo-fi',
          'Music player and queue',
          'Favorites and playlists',
          'Listening history and stats'
        ],
      Destination.ai => [
          'Personalized recommendations',
          'Spoiler-free suggestions',
          'Library insights'
        ],
      _ => <String>[]
    };
    return Scaffold(
        appBar: AppBar(title: Text(item.title)),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(18), children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(alignment: Alignment.center, children: [
                const SizedBox(
                    height: 185,
                    width: double.infinity,
                    child: Landscape(station: true)),
                const Positioned.fill(
                    child: ColoredBox(color: Color(0x88000000))),
                Column(children: [
                  if (item == Destination.ai)
                    CustomPaint(
                        size: const Size(51, 42),
                        painter: _StationIcon(
                            item, Theme.of(context).colorScheme.primary))
                  else
                    Icon(item.icon,
                        size: 42, color: Theme.of(context).colorScheme.primary),
                  Text(item.title, style: railTitle),
                  const Text('Coming soon')
                ])
              ])),
          space,
          Text('Planned features',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          space,
          for (final name in features)
            ListTile(
                leading: const Icon(Icons.radio_button_unchecked,
                    color: lilac, size: 16),
                title: Text(name))
        ])));
  }
}

typedef SourceLink = ({String title, String label, String url});
const _episodes = <SourceLink>[
  (
    title: 'One-Punch Man',
    label: 'Episode 1 · Muse Asia',
    url: 'https://www.youtube.com/watch?v=VvK6UZWNU2Q'
  ),
  (
    title: 'A Sign of Affection',
    label: 'Episode 1 · Muse Asia',
    url: 'https://www.youtube.com/watch?v=Ib9CRlFnVhw'
  ),
  (
    title: 'Fairy Tail 100 Years Quest',
    label: 'Episode 1 · Muse Asia',
    url: 'https://www.youtube.com/watch?v=ubXtZ9r6W-4'
  )
];
const _anime = <SourceLink>[
  (
    title: 'Muse Asia',
    label: 'Anime playlists on YouTube',
    url: 'https://www.youtube.com/channel/UCGbshtvS9t-8CW11W7TooQg/playlists'
  ),
  (
    title: 'Ani-One Asia',
    label: 'Anime playlists on YouTube',
    url: 'https://www.youtube.com/channel/UC0wNSTMWIL3qaorLx0jie6A/playlists'
  )
];
const _manga = <SourceLink>[
  (
    title: 'MANGA Plus',
    label: 'Browse manga by SHUEISHA',
    url: 'https://mangaplus.shueisha.co.jp/'
  ),
  (
    title: 'One Piece',
    label: 'Free chapters · VIZ',
    url: 'https://www.viz.com/shonenjump/chapters/one-piece'
  ),
  (
    title: 'Shonen Jump',
    label: 'Browse manga · VIZ',
    url: 'https://www.viz.com/shonenjump'
  )
];
const _manhwa = <SourceLink>[
  (
    title: 'WEBTOON',
    label: 'Browse manhwa and webcomics',
    url: 'https://www.webtoons.com/en/'
  ),
  (
    title: 'Omniscient Reader',
    label: 'Action · WEBTOON',
    url:
        'https://www.webtoons.com/en/action/omniscient-reader/list?title_no=2154'
  ),
  (
    title: 'Tower of God',
    label: 'Fantasy · WEBTOON',
    url: 'https://www.webtoons.com/en/fantasy/tower-of-god/list?title_no=95'
  )
];

class SourceBrowser extends StatelessWidget {
  final bool watch;
  const SourceBrowser({super.key, required this.watch});
  Future<void> open(BuildContext context, SourceLink source) async {
    final uri = Uri.parse(source.url);
    for (final mode in [
      LaunchMode.inAppBrowserView,
      LaunchMode.externalApplication
    ]) {
      if (!context.mounted) return;
      try {
        if (await launchUrl(uri, mode: mode)) return;
      } catch (_) {}
    }
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Unable to open this source. Check your browser.')));
  }

  @override
  Widget build(BuildContext context) {
    final groups = watch
        ? {'First episodes': _episodes, 'Browse channels': _anime}
        : {'Manga': _manga, 'Manhwa & webcomics': _manhwa};
    return Scaffold(
        appBar: AppBar(title: Text(watch ? 'YumeWatch' : 'YumeRead')),
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(children: [
                    Positioned.fill(child: Landscape(station: !watch)),
                    const Positioned.fill(
                        child: ColoredBox(color: Color(0x80000000))),
                    Padding(
                        padding: const EdgeInsets.fromLTRB(16, 52, 16, 16),
                        child: Text(
                            watch ? 'Watch free anime' : 'Read free chapters',
                            style: railTitle.copyWith(color: Colors.white)))
                  ])),
              const SizedBox(height: 12),
              const Text(
                  'Opens the official provider in a browser or app. Free access varies by title and region. Some content requires a subscription.',
                  style: TextStyle(fontSize: 13)),
              for (final group in groups.entries) ...[
                space,
                Text(group.key,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 19)),
                const SizedBox(height: 8),
                for (final source in group.value)
                  Card(
                      color: Theme.of(context).colorScheme.surface,
                      margin: const EdgeInsets.only(bottom: 7),
                      child: ListTile(
                          leading: Icon(
                              watch
                                  ? Icons.play_circle_outline
                                  : Icons.menu_book_outlined,
                              color: lilac),
                          title: Text(source.title),
                          subtitle: Text(source.label,
                              style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant)),
                          trailing: const Icon(Icons.open_in_new, size: 18),
                          onTap: () => open(context, source)))
              ]
            ])));
  }
}

class _PressFeedback extends StatefulWidget {
  final Widget child;
  const _PressFeedback({required this.child});
  @override
  State<_PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<_PressFeedback> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Listener(
      onPointerDown: (_) => setState(() => down = true),
      onPointerUp: (_) => setState(() => down = false),
      onPointerCancel: (_) => setState(() => down = false),
      child: AnimatedScale(
          scale: down && !MediaQuery.disableAnimationsOf(context) ? 0.94 : 1,
          duration: Duration(milliseconds: down ? 90 : 180),
          curve: Curves.easeOutCubic,
          child: widget.child));
}
