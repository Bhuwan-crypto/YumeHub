import 'package:material_ui/material_ui.dart';

class JourneyBanner extends StatelessWidget {
  final Widget backdrop;
  final String? title;
  final String caption;
  final double progress;
  final VoidCallback open;
  final VoidCallback? edit;

  const JourneyBanner({
    super.key,
    required this.backdrop,
    this.title,
    this.caption = '',
    this.progress = -1,
    required this.open,
    this.edit,
  });

  @override
  Widget build(BuildContext context) {
    final active = title != null;
    final value = progress.clamp(0.0, 1.0);
    final tint =
        Color.lerp(Theme.of(context).colorScheme.primary, Colors.white, .74)!;
    return Material(
      color: const Color(0xff101629),
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(20),
      child: Stack(children: [
        Positioned.fill(child: ExcludeSemantics(child: backdrop)),
        const Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0x99051124), Color(0x49051124), Colors.transparent],
            stops: [0, .48, .94],
          ),
        ))),
        const Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Color(0x16070d1e),
                Color(0xd9081022)
              ],
              stops: [
                0,
                .32,
                1
              ]),
        ))),
        Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: open,
              onLongPress: edit,
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 460;
                return Container(
                  constraints: BoxConstraints(
                      minHeight: (box.maxWidth * .46).clamp(150.0, 210.0)),
                  alignment: Alignment.bottomLeft,
                  padding: EdgeInsets.fromLTRB(
                      wide ? 26 : 18, 20, wide ? 26 : 18, 16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                            active
                                ? 'Continue your journey'
                                : 'Start your journey',
                            style: TextStyle(
                                color: tint,
                                fontSize: 12,
                                letterSpacing: .55,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 5),
                        Text(title ?? 'Explore titles',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: wide ? 30 : 24,
                                height: 1.1,
                                letterSpacing: -.6,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                shadows: const [
                                  Shadow(color: Colors.black26, blurRadius: 8)
                                ])),
                        if (active)
                          Semantics(
                              label: 'Edit progress',
                              button: edit != null,
                              child: InkWell(
                                  onTap: edit,
                                  child: Padding(
                                      padding: const EdgeInsets.only(
                                          top: 10, bottom: 2),
                                      child: Column(children: [
                                        Row(children: [
                                          Expanded(
                                              child: Text(caption,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500))),
                                          if (progress >= 0)
                                            Text('${(value * 100).round()}%',
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12))
                                        ]),
                                        if (progress >= 0) ...[
                                          const SizedBox(height: 8),
                                          TweenAnimationBuilder<double>(
                                              tween:
                                                  Tween(begin: 0, end: value),
                                              duration: const Duration(
                                                  milliseconds: 420),
                                              curve: Curves.easeOutCubic,
                                              builder: (_, v, __) =>
                                                  LinearProgressIndicator(
                                                      value: v,
                                                      minHeight: 3.5,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              5),
                                                      backgroundColor:
                                                          Colors.white30,
                                                      color: tint))
                                        ]
                                      ]))))
                        else
                          const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text('Find your next favorite',
                                  style: TextStyle(color: Colors.white70))),
                      ]),
                );
              }),
            ))
      ]),
    );
  }
}
