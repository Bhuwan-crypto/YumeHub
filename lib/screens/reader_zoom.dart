import 'package:material_ui/material_ui.dart';

/// Magnify the reader viewport while leaving page layout and bookmarks intact.
class ReaderZoom extends StatefulWidget {
  final Widget Function(ScrollPhysics? physics) content;
  final bool controls;
  final VoidCallback toggle;
  const ReaderZoom(
      {super.key,
      required this.content,
      required this.toggle,
      required this.controls});
  @override
  State<ReaderZoom> createState() => _ReaderZoomState();
}

class _ReaderZoomState extends State<ReaderZoom>
    with SingleTickerProviderStateMixin {
  final transform = TransformationController();
  late final animation = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 200))
    ..addListener(tick);
  final fingers = <int>{};
  Offset doubleTap = Offset.zero;
  late Matrix4 start, end;
  double get scale => transform.value.getMaxScaleOnAxis();
  bool get zoomed => scale > 1.001;
  void tick() {
    final t = Curves.easeOutCubic.transform(animation.value);
    transform.value = Matrix4.fromList(
        List.generate(16, (i) => start[i] + (end[i] - start[i]) * t));
  }

  void zoom(double target, {Offset? point}) {
    final size = context.size!;
    final focus = point ?? size.center(Offset.zero);
    final origin = transform.toScene(focus);
    final next = target.clamp(1.0, 4.0);
    final dx =
        (focus.dx - origin.dx * next).clamp(size.width * (1 - next), 0.0);
    final dy =
        (focus.dy - origin.dy * next).clamp(size.height * (1 - next), 0.0);
    start = transform.value.clone();
    end = Matrix4.diagonal3Values(next, next, next)
      ..setTranslationRaw(dx, dy, 0);
    animation.stop();
    if (MediaQuery.disableAnimationsOf(context)) {
      transform.value = end;
    } else {
      animation.forward(from: 0);
    }
  }

  void release(PointerEvent event) {
    if (fingers.remove(event.pointer) && fingers.length == 1) setState(() {});
  }

  @override
  void dispose() {
    animation.dispose();
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    // Keep the page images and slivers stable through each transform.
    Widget? scrolling, stationary;
    return ValueListenableBuilder<Matrix4>(
        valueListenable: transform,
        builder: (_, matrix, child) {
          final locked = zoomed || fingers.length > 1;
          return Stack(fit: StackFit.expand, children: [
            Listener(
                onPointerDown: (event) {
                  animation.stop();
                  fingers.add(event.pointer);
                  if (fingers.length == 2) setState(() {});
                },
                onPointerUp: release,
                onPointerCancel: release,
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.toggle,
                    onDoubleTapDown: (details) =>
                        doubleTap = details.localPosition,
                    onDoubleTap: () => zoom(zoomed ? 1 : 2, point: doubleTap),
                    child: InteractiveViewer(
                        transformationController: transform,
                        minScale: 1,
                        maxScale: 4,
                        panEnabled: locked,
                        child: locked
                            ? (stationary ??= widget
                                .content(const NeverScrollableScrollPhysics()))
                            : (scrolling ??= widget.content(null))))),
            if (widget.controls)
              Positioned(
                  left: 10,
                  bottom: 8,
                  child: Material(
                      color: const Color(0xe6202029),
                      shape: StadiumBorder(
                          side: BorderSide(color: Colors.white.withAlpha(44))),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            tooltip: 'Zoom out',
                            onPressed: zoomed ? () => zoom(scale - .5) : null,
                            icon: const Icon(Icons.remove_rounded)),
                        TextButton(
                            style: TextButton.styleFrom(
                                foregroundColor: c.onSurface,
                                minimumSize: const Size(56, 48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4)),
                            onPressed: () => zoom(1),
                            child: Tooltip(
                                message: 'Reset zoom',
                                child: Text('${(scale * 100).round()}%',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700)))),
                        IconButton(
                            tooltip: 'Zoom in',
                            onPressed:
                                scale < 3.999 ? () => zoom(scale + .5) : null,
                            icon: const Icon(Icons.add_rounded)),
                      ])))
          ]);
        });
  }
}
