import 'package:first_app/screens/reader_zoom.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final mode in ['vertical', 'ltr', 'rtl']) {
    testWidgets('Zoom, pan, reset and navigate $mode', (t) async {
      t.view.physicalSize = const Size(320, 620);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final vertical = mode == 'vertical';
      int page = 0;
      var taps = 0;
      await t.pumpWidget(MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
              body: ReaderZoom(
                  controls: true,
                  toggle: () => taps++,
                  content: (physics) => vertical
                      ? ListView(physics: physics, children: const [
                          SizedBox(
                              height: 1200,
                              child: ColoredBox(color: Colors.red))
                        ])
                      : PageView(
                          physics: physics,
                          reverse: mode == 'rtl',
                          onPageChanged: (v) => page = v,
                          children: const [
                              ColoredBox(color: Colors.red),
                              ColoredBox(color: Colors.white)
                            ])))));
      final viewer = find.byType(InteractiveViewer);
      final transform =
          t.widget<InteractiveViewer>(viewer).transformationController!;
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.byTooltip('Zoom in'));
      expect(find.text('150%'), findsOneWidget);
      await t.drag(viewer, const Offset(-60, -40));
      await t.pumpAndSettle();
      expect(transform.value[12], lessThan(-80));
      expect(page, 0);
      await tap(find.byTooltip('Zoom out'));
      expect(find.text('100%'), findsOneWidget);
      await t.tapAt(const Offset(80, 160));
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(const Offset(80, 160));
      await t.pumpAndSettle();
      expect(find.text('200%'), findsOneWidget);
      expect(taps, 0);
      await tap(find.text('200%'));
      final a = await t.startGesture(const Offset(110, 300), pointer: 1);
      final b = await t.startGesture(const Offset(210, 300), pointer: 2);
      await t.pump();
      for (int i = 1; i <= 7; i++) {
        await a.moveBy(const Offset(-9, 0));
        await b.moveBy(const Offset(9, 0));
        await t.pump(const Duration(milliseconds: 20));
      }
      await a.up();
      await b.up();
      await t.pumpAndSettle();
      expect(transform.value.getMaxScaleOnAxis(), greaterThan(1.1));
      await tap(find.byTooltip('Reset zoom'));
      expect(find.text('100%'), findsOneWidget);
      await t.drag(
          viewer,
          vertical
              ? const Offset(0, -300)
              : Offset(mode == 'rtl' ? 260 : -260, 0));
      await t.pumpAndSettle();
      if (vertical) {
        expect(
            t.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
            greaterThan(0));
      } else {
        expect(page, 1);
      }
      expect(t.takeException(), isNull);
    });
  }
}
