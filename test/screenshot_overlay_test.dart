import 'dart:ui' as ui;
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_buttons.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_labels.dart';
import 'package:remya_screen_capture/features/color_picker/color_data.dart';
import 'package:remya_screen_capture/features/ruler/measurement.dart';
import 'package:remya_screen_capture/features/screenshot/capture_geometry.dart';
import 'package:remya_screen_capture/features/screenshot/capture_overlay.dart';
import 'package:remya_screen_capture/features/screenshot/capture_session.dart';
import 'package:remya_screen_capture/src/rust_bridge/api.dart' as rust;
import 'package:remya_ui/remya_ui.dart';

import 'test_helpers.dart';

CaptureMonitor monitor({
  int id = 1,
  String name = 'DP-1',
  int x = 0,
  int y = 0,
  int width = 1440,
  int height = 1050,
  double scale = 1.5,
  int transform = 0,
}) => testCaptureMonitor(
  id: id,
  name: name,
  x: x,
  y: y,
  width: width,
  height: height,
  scale: scale,
  transform: transform,
);

CaptureWindow window(
  String id, {
  int workspace = 1,
  bool floating = false,
  bool pinned = false,
  bool hidden = false,
}) => CaptureWindow({
  'stableId': id,
  'monitor': 1,
  'workspace': {'id': workspace},
  'mapped': true,
  'hidden': hidden,
  'floating': floating,
  'pinned': pinned,
  'fullscreen': 0,
  'class': 'Browser',
  'title': 'Test window',
  'at': [10, 30],
  'size': [500, 400],
});

void main() {
  testWidgets(
    'overlay shortcuts keep display fonts without generic fallbacks',
    (tester) async {
      const fonts = RemyaFonts(TypographyConfig(display: ['Inter', 'CJK']));
      await _pumpSingleOverlay(
        tester,
        theme: ThemeData(
          fontFamily: fonts.display.first,
          fontFamilyFallback: fonts.display.skip(1).toList(),
          extensions: const [fonts],
        ),
      );
      final label = tester.element(find.text('Region'));
      final style = DefaultTextStyle.of(label).style;
      expect(style.fontFamily, 'Inter');
      expect(style.fontFamilyFallback, ['CJK']);
      final overlay = tester.element(find.byType(CaptureOverlay));
      expect(
        Theme.of(overlay).textTheme.bodyMedium!.fontFamilyFallback,
        contains('sans-serif'),
      );
    },
  );

  test(
    'launch metadata retains mixed scale and rotated monitor geometry',
    () async {
      final data = {
        'id': 1,
        'name': 'DP-1',
        'focused': true,
        'x': -960,
        'y': 30,
        'width': 1050,
        'height': 1440,
        'scale': 1.5,
        'transform': 1,
        'activeWorkspace': {'id': 1},
        'specialWorkspace': {},
        'mirrorOf': 'none',
      };
      final outputs = await readMonitors(
        snapshot: jsonEncode([
          data,
          {...data, 'name': 'disabled', 'disabled': true},
          {...data, 'name': 'mirror', 'mirrorOf': 'DP-1'},
        ]),
      );
      expect(outputs.single.name, 'DP-1');
      expect(outputs.single.bounds, const Rect.fromLTWH(-960, 30, 960, 700));
      expect(await readWindows(snapshot: '[]'), isEmpty);
      expect(
        await readCursor(snapshot: '{"x":-30,"y":40}'),
        const Offset(-30, 40),
      );
      expect(await readCursor(snapshot: 'invalid'), isNull);
    },
  );

  test(
    'launch metadata matches named and special workspaces by address',
    () async {
      const active = {'address': 'design', 'type': 'normal', 'name': 'design'};
      const special = {
        'address': 'special:tools',
        'type': 'special',
        'name': 'tools',
      };
      final client = {
        'monitor': 1,
        'mapped': true,
        'hidden': false,
        'pinned': false,
        'floating': false,
        'fullscreen': 0,
        'class': 'Browser',
        'title': 'Test window',
        'at': [10, 30],
        'size': [500, 400],
      };
      final (monitors, windows) = await (
        readMonitors(
          snapshot: jsonEncode([
            {
              'id': 1,
              'name': 'DP-1',
              'focused': true,
              'x': 0,
              'y': 0,
              'width': 1440,
              'height': 1050,
              'scale': 1.5,
              'transform': 0,
              'mirrorOf': 'none',
              'activeWorkspace': active,
              'specialWorkspace': special,
            },
          ]),
        ),
        readWindows(
          snapshot: jsonEncode([
            {...client, 'stableId': 'active', 'workspace': active},
            {...client, 'stableId': 'special', 'workspace': special},
            {
              ...client,
              'stableId': 'other',
              'workspace': {'address': 'other'},
            },
          ]),
        ),
      ).wait;
      const cursor = Offset(20, 40);
      expect(
        windowAt(monitors.single, [windows.first, windows.last], cursor)?.id,
        'active',
      );
      expect(windowAt(monitors.single, windows, cursor)?.id, 'special');
    },
  );

  test('window hit testing respects workspace, layer and stacking order', () {
    final output = monitor();
    final tiled = window('a');
    final floating = window('b', floating: true);
    final top = window('c', floating: true);
    final hidden = window('d', floating: true, hidden: true);
    final otherWorkspace = window('e', workspace: 2, floating: true);
    final all = [floating, top, tiled, hidden, otherWorkspace];
    final cursor = const Offset(20, 40);
    expect(windowAt(output, all, cursor), top);
    final pinned = window('f', workspace: 2, pinned: true);
    expect(windowAt(output, [pinned, ...all], cursor), pinned);
    expect(windowAt(output, all, const Offset(1, 1)), isNull);
  });

  test(
    'monitor geometry and panel placement handle mixed and rotated outputs',
    () {
      final target = monitor(x: -960);
      final other = monitor(
        id: 2,
        name: 'eDP-1',
        x: 0,
        width: 1050,
        height: 1440,
        transform: 1,
      );
      expect(other.bounds.size, const Size(960, 700));
      final selection = const Rect.fromLTWH(16, 16, 900, 660);
      expect(placeScrollPanel(target, selection, [target]), isNull);
      final panel = placeScrollPanel(target, selection, [target, other]);
      expect(panel?.output, 'eDP-1');
      expect(panel?.rect.width, 340);
      final local = placeScrollPanel(
        target,
        const Rect.fromLTWH(350, 60, 600, 600),
        [target],
      );
      expect(local?.output, 'DP-1');
      expect(local!.rect.right, lessThan(350));
    },
  );

  test('scrolling input covers the output except for the wheel position', () {
    const size = Size(100, 80);
    for (final point in const [
      Offset(40.6, 30.2),
      Offset.zero,
      Offset(99, 79),
    ]) {
      final rects = rectsAround(size, point);
      final open = [
        for (var y = 0; y < 80; y++)
          for (var x = 0; x < 100; x++)
            if (!rects.any((rect) => rect.contains(Offset(x + .5, y + .5))))
              Offset(x + .0, y + .0),
      ];
      expect(
        open,
        contains(Offset(point.dx.floorToDouble(), point.dy.floorToDouble())),
      );
      expect(open, hasLength(point == const Offset(40.6, 30.2) ? 9 : 4));
    }
  });

  testWidgets('scrolling pauses for the pointer and follows clicks', (
    tester,
  ) async {
    final anchors = <Offset>[];
    var switches = 0;
    final (:session, :output) = await _pumpSingleOverlay(
      tester,
      onScrollMode: () => switches++,
      onScrollAt: anchors.add,
    );
    session.setSelection(const Rect.fromLTRB(600, 300, 900, 600));
    ScrollPreview scroll({required bool manual}) => (
      panel: (output: output.name, rect: const Rect.fromLTWH(8, 8, 300, 500)),
      anchor: const Offset(750, 450),
      manual: manual,
      frames: 1,
      width: 300,
      height: 300,
      png: null,
      message: '',
      ready: false,
    );
    session.setScroll(scroll(manual: false));
    await tester.pump();
    expect(session.scrollPaused, isFalse);

    final view = tester.getSize(find.byType(CaptureOverlay));
    final target = scalePoint(const Offset(800, 500), output.size, view);
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(
      location: scalePoint(const Offset(760, 450), output.size, view),
    );
    // Resting where the app leaves the pointer is not the user moving it.
    await mouse.moveTo(scalePoint(const Offset(766, 450), output.size, view));
    expect(session.scrollPaused, isFalse);
    await mouse.moveTo(target);
    expect(session.scrollPaused, isTrue);
    expect(anchors, isEmpty);
    await mouse.down(target);
    await mouse.up();
    expect((anchors.single - const Offset(800, 500)).distance, lessThan(2));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    expect(switches, 1);
    session.setScroll(scroll(manual: true));
    await tester.pump();
    expect(session.scrollPaused, isFalse);
    expect(find.text('Scroll automatically'), findsOneWidget);
    await tester.tap(find.text('Scroll automatically'));
    expect(switches, 2);
  });

  testWidgets(
    'hover updates region hints and pixel readout at pointer and edges',
    (tester) async {
      await _pumpSingleOverlay(tester);
      expect(find.text('Pick color'), findsNothing);
      final regionHints = find.ancestor(
        of: find.text('Full screen'),
        matching: find.byType(CaptureSurface),
      );
      expect(regionHints, findsNothing);
      final hover = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await hover.addPointer(location: const Offset(470, 300));
      await tester.pump();
      final pixelLabel = find.ancestor(
        of: find.textContaining(' · #'),
        matching: find.byType(CaptureTooltipLabel),
      );
      expect(find.text('Drag'), findsOneWidget);
      expect(find.text('Click'), findsOneWidget);
      expect(tester.getCenter(regionHints).dx, closeTo(470, 2));
      expect(tester.getBottomLeft(regionHints).dy, lessThan(300));
      expect(tester.getCenter(pixelLabel).dx, closeTo(470, 2));
      expect(tester.getTopLeft(pixelLabel).dy, greaterThan(300));

      await hover.moveTo(const Offset(490, 320));
      await tester.pump();
      expect(tester.getCenter(regionHints).dx, closeTo(490, 2));
      expect(tester.getBottomLeft(regionHints).dy, lessThan(320));

      await hover.moveTo(const Offset(950, 690));
      await tester.pump();
      expect(tester.getBottomRight(pixelLabel).dy, lessThan(690));
      expect(tester.getBottomRight(regionHints).dx, lessThanOrEqualTo(960));
      expect(
        tester.getBottomLeft(regionHints).dy,
        lessThan(tester.getTopLeft(pixelLabel).dy),
      );
      await hover.removePointer();
    },
  );

  testWidgets(
    'toolbar drags without altering selection and primary click captures',
    (tester) async {
      final requests = <CaptureRequest>[];
      final (:session, :output) = await _pumpSingleOverlay(
        tester,
        onCapture: requests.add,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      expect(session.mode, CaptureMode.region);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      expect(session.mode, CaptureMode.window);
      await tester.pump();
      expect(find.text('Full screen'), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(session.mode, CaptureMode.region);
      await tester.pump();

      final toolbarHint = find.text('Switch');
      final before = tester.getCenter(toolbarHint);
      final frozenImage = tester.widget<RawImage>(find.byType(RawImage));
      await tester.dragFrom(
        before,
        const Offset(0, 48),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(tester.getCenter(toolbarHint), before + const Offset(0, 48));
      expect(tester.widget<RawImage>(find.byType(RawImage)), same(frozenImage));
      expect(requests, isEmpty);

      await tester.tapAt(const Offset(510, 330));
      await tester.pump();
      expect(requests.single.rect, const Rect.fromLTWH(0, 0, 1440, 1050));
      expect(requests.single.action, CaptureAction.copy);

      final mouse = await tester.startGesture(
        const Offset(240, 200),
        kind: PointerDeviceKind.mouse,
      );
      expect(session.confinedOutput, output);
      await tester.pump();
      expect(find.text('Full screen'), findsNothing);
      await mouse.moveTo(const Offset(440, 360));
      await tester.pump();
      expect(toolbarHint, findsNothing);
      await mouse.cancel();
      await tester.pump();
      expect(session.confinedOutput, isNull);
      expect(tester.getCenter(toolbarHint), before + const Offset(0, 48));
    },
  );

  testWidgets('the top bar and Tab switch between the four capture modes', (
    tester,
  ) async {
    final (:session, output: _) = await _pumpSingleOverlay(tester);
    for (final mode in [
      CaptureMode.window,
      CaptureMode.text,
      CaptureMode.qr,
      CaptureMode.region,
    ]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      expect(session.mode, mode);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(session.mode, CaptureMode.qr);
    await tester.pump();
    for (final (label, mode) in [
      ('Text', CaptureMode.text),
      ('Window', CaptureMode.window),
      ('Region', CaptureMode.region),
      ('QR code', CaptureMode.qr),
    ]) {
      await tester.tap(find.text(label).first);
      await tester.pump();
      expect(session.mode, mode);
    }
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Tools'), findsNothing);
  });

  testWidgets('QR mode scans a drag, a clicked window, or an adjusted region', (
    tester,
  ) async {
    final requests = <CaptureRequest>[];
    final (:session, :output) = await _pumpSingleOverlay(
      tester,
      mode: .qr,
      onCapture: requests.add,
    );
    final drag = await tester.startGesture(
      const Offset(240, 200),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(const Offset(440, 360));
    await drag.up();
    await tester.pump();
    expect(requests.single.action, CaptureAction.scanQr);
    expect(requests.single.rect, const Rect.fromLTRB(360, 300, 660, 540));
    expect(requests.single.window, isNull);
    session.clearSelection();
    await tester.pump();

    await tester.tapAt(const Offset(300, 300), kind: PointerDeviceKind.mouse);
    expect(requests, hasLength(2));
    expect(requests.last.action, CaptureAction.scanQr);
    session.selectClicked();
    expect(
      session.request(.scanQr).rect,
      const Rect.fromLTRB(15, 45, 765, 645),
    );
    session.clearSelection();
    await tester.pump();

    // A right drag does nothing; the tools are on the top bar.
    final right = await tester.startGesture(
      const Offset(240, 200),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await right.moveTo(const Offset(440, 360));
    await right.up();
    await tester.pump();
    expect(session.selection, isNull);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final adjust = await tester.startGesture(
      const Offset(240, 200),
      kind: PointerDeviceKind.mouse,
    );
    await adjust.moveTo(const Offset(440, 360));
    await adjust.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(requests, hasLength(2));
    final scan = find.widgetWithText(CaptureButton, 'Scan QR');
    expect(scan, findsOneWidget);
    expect(find.widgetWithText(CaptureButton, 'Extract text'), findsNothing);
    expect(find.text('Copy'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(requests.last.action, CaptureAction.scanQr);
    await tester.tap(scan);
    expect(requests.last.action, CaptureAction.scanQr);
    expect(requests.last.rect, session.selection);
    expect(output, session.active);
  });

  testWidgets('a region drag offers copy and edit', (tester) async {
    final requests = <CaptureRequest>[];
    final (:session, :output) = await _pumpSingleOverlay(
      tester,
      onCapture: requests.add,
    );
    final primary = await tester.startGesture(
      const Offset(240, 200),
      kind: PointerDeviceKind.mouse,
    );
    await primary.moveTo(const Offset(440, 360));
    await primary.up();
    await tester.pump();
    expect(find.text('Copy'), findsNWidgets(2));
    expect(find.text('Edit'), findsNWidgets(2));
    expect(find.text('Scan QR'), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(requests.last.action, CaptureAction.copy);
    expect(requests.last.rect, const Rect.fromLTRB(360, 300, 660, 540));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(requests.last.action, CaptureAction.edit);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(requests.last.rect, const Rect.fromLTRB(361, 300, 661, 540));
    expect(find.text('Scan QR'), findsNothing);

    final hintSurface = find.ancestor(
      of: find.text('Keep ratio'),
      matching: find.byType(CaptureSurface),
    );
    final badge = find.byType(CaptureSizeBadge);
    expect(
      tester.getRect(hintSurface).top,
      greaterThan(tester.getRect(badge).bottom),
    );

    session.setSelection(const Rect.fromLTRB(360, 720, 660, 1040));
    await tester.pump();
    expect(
      tester.getRect(hintSurface).bottom,
      lessThan(tester.getRect(badge).top),
    );
    session.setScroll((
      panel: (output: output.name, rect: const Rect.fromLTWH(8, 8, 300, 500)),
      anchor: const Offset(510, 880),
      manual: false,
      frames: 0,
      width: 0,
      height: 0,
      png: null,
      message: 'Starting…',
      ready: false,
    ));
    session.setBusy(true);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(session.selection, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Text mode extracts on release and Shift keeps adjusting', (
    tester,
  ) async {
    final requests = <CaptureRequest>[];
    final (:session, output: _) = await _pumpSingleOverlay(
      tester,
      mode: .text,
      onCapture: requests.add,
    );
    expect(find.text('Copy text'), findsOneWidget);

    Future<void> drag() async {
      final gesture = await tester.startGesture(
        const Offset(240, 200),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveTo(const Offset(440, 360));
      await gesture.up();
      await tester.pump();
    }

    await drag();
    expect(requests.single.action, CaptureAction.extractText);
    expect(requests.single.rect, const Rect.fromLTRB(360, 300, 660, 540));
    session.clearSelection();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await drag();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(requests, hasLength(1));
    expect(find.widgetWithText(CaptureButton, 'Extract text'), findsOneWidget);
    expect(find.widgetWithText(CaptureButton, 'Scan QR'), findsNothing);
    final selection = session.selection!;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(session.selection, selection.shift(const Offset(1, 0)));
    session.clearSelection();
    await tester.pump();

    // A click reads the window under the pointer from the frozen picture.
    await tester.tapAt(const Offset(300, 300), kind: PointerDeviceKind.mouse);
    expect(requests, hasLength(2));
    expect(requests.last.action, CaptureAction.extractText);
    session.selectClicked();
    final request = session.request(.extractText);
    expect(request.window, isNull);
    expect(request.rect, const Rect.fromLTRB(15, 45, 765, 645));
  });

  testWidgets('Extraction replaces the tools until it ends', (tester) async {
    var downloads = 0;
    final (:session, output: _) = await _pumpSingleOverlay(
      tester,
      mode: .text,
      onDownloadModel: () => downloads++,
    );
    session
      ..selectClicked()
      ..setBusy(true)
      ..setExtraction(const TextModelNeeded(.small));
    await tester.pump();
    expect(find.textContaining('PP-OCRv6 small'), findsOneWidget);
    expect(find.text('Scan QR'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(downloads, 1);
    session.setExtraction(const TextModelNeeded(.small, progress: .42));
    await tester.pump();
    expect(find.textContaining('42%'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(downloads, 1);
    session.setExtraction(
      const RecognizingText([Rect.fromLTWH(10, 10, 100, 20)]),
    );
    await tester.pump();
    expect(find.text('Recognizing text…'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(session.selection, isNull);
    session.setBusy(false);
    expect(session.extraction, isNull);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the active output keeps the keyboard when others open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final active = _frozen(monitor());
    final other = _frozen(monitor(id: 2, name: 'eDP-1', x: 960));
    final session = CaptureSession([active, other], [], active);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Row(
          children: [
            // Every output has its own app and navigator, as in CaptureViews.
            for (final output in [active, other])
              Expanded(
                child: MaterialApp(
                  home: CaptureOverlay(
                    session: session,
                    output: output,
                    nativeBackground: true,
                    onCapture: (_) {},
                    onCopyMeasurement: (_) {},
                    onPickColor: (_, {required keepPicking}) {},
                    onColorHistory: () {},
                    onScroll: () {},
                    onScrollMode: () {},
                    onScrollAt: (_) {},
                    onBack: () {},
                    onDone: () {},
                    onDownloadModel: () {},
                    onTextSettings: () {},
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1));
    expect(active.focus.hasPrimaryFocus, isTrue);
  });

  for (final mode in [CaptureMode.region, CaptureMode.color]) {
    testWidgets('${mode.name} toolbar crosses outputs while held', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final left = _frozen(monitor(x: -600, width: 900, height: 900));
      final right = _frozen(
        monitor(id: 2, name: 'eDP-1', width: 1200, height: 1200, scale: 2),
      );
      final session = CaptureSession([left, right], [], left, mode: mode);
      addTearDown(session.dispose);
      final picks = <(PickedColor, bool)>[];
      var historyOpens = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              for (final output in [left, right])
                Expanded(
                  child: CaptureOverlay(
                    session: session,
                    output: output,
                    nativeBackground: true,
                    onCapture: (_) => fail('Dragging the toolbar captured'),
                    onCopyMeasurement: (_) {},
                    onPickColor: (color, {required keepPicking}) =>
                        picks.add((color, keepPicking)),
                    onColorHistory: () => historyOpens++,
                    onScroll: () {},
                    onScrollMode: () {},
                    onScrollAt: (_) {},
                    onBack: session.clearSelection,
                    onDone: () {},
                    onDownloadModel: () {},
                    onTextSettings: () {},
                  ),
                ),
            ],
          ),
        ),
      );
      expect(find.byType(RawImage), findsNothing);
      final hint = find.widgetWithText(CaptureKeycap, 'Esc');
      final origin = tester.getCenter(hint);
      final mouse = await tester.startGesture(origin, kind: .mouse);
      await mouse.moveTo(Offset(1000, 150));
      await tester.pump();
      expect(session.toolbarDragSource, left);
      expect(session.active, right);
      expect(tester.getCenter(hint.last).dx, greaterThan(600));
      await mouse.moveTo(Offset(1030, 180));
      await mouse.up();
      await tester.pump();
      expect(session.toolbarDragSource, isNull);
      expect(hint, findsOneWidget);
      expect(tester.getCenter(hint).dx, greaterThan(600));

      if (mode == .color) {
        expect(find.text('Region'), findsNothing);
        expect(find.widgetWithText(CaptureButton, 'History'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        expect(session.mode, CaptureMode.color);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
        expect(historyOpens, 1);
        right.pixels!
          ..setUint32((800 * 1200 + 201) * 4, 0x123456ff)
          ..setUint32((800 * 1200 + 204) * 4, 0x4f378bff);
        await tester.sendEventToBinding(
          const PointerHoverEvent(
            device: 50,
            kind: .mouse,
            position: Offset(700, 400),
          ),
        );
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(picks.single.$1.color, const Color(0xff123456));
        expect(picks.single.$1.output, right.name);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tapAt(const Offset(702, 400));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(picks.last.$1.color, const Color(0xff4f378b));
        expect(picks.last.$2, isTrue);
        await tester.pumpAndSettle();
        session.setUppercaseHex(false);
        await tester.pumpAndSettle();
        expect(find.text('#4f378b'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
        expect(session.colorFormat, ColorFormat.rgb);
        await tester.tap(find.widgetWithText(CaptureButton, 'History'));
        expect(historyOpens, 2);
      } else {
        expect(find.text('History'), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        expect(session.mode, CaptureMode.window);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the ruler measures, switches units, keeps and copies', (
    tester,
  ) async {
    final copied = <String>[];
    late CaptureSession session;
    (session: session, output: _) = await _pumpSingleOverlay(
      tester,
      mode: .ruler,
      onCopyMeasurement: (value) =>
          copied.add(value.label(session.rulerUnit, separator: 'x')),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(200, 400));
    await mouse.moveTo(const Offset(220, 410));
    await tester.pump();
    expect(find.text('66.7 × 100'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
    await tester.pump();
    expect(find.text('100 × 150'), findsOneWidget);
    await tester.tap(find.text('Logical'));
    await tester.pump();
    expect(session.rulerUnit, RulerUnit.logical);

    // Shift keeps a dragged area, which snaps when it is released.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await mouse.down(const Offset(100, 300));
    await mouse.moveTo(const Offset(200, 380));
    await tester.pump();
    expect(find.text('100 × 80'), findsOneWidget);
    await mouse.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(copied, isEmpty);
    expect(
      session.keptMeasurements.single.rect,
      const Rect.fromLTRB(153, 453, 297, 567),
    );
    await mouse.moveTo(const Offset(230, 410));
    await tester.pump();
    expect(find.text('96 × 76'), findsOneWidget);

    await mouse.down(const Offset(230, 410));
    await mouse.up();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(copied, ['66.7x100', '66.7x100']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unscaled output has no ruler units', (tester) async {
    await _pumpSingleOverlay(tester, mode: .ruler, scale: 1);
    expect(find.text('Logical'), findsNothing);
    expect(find.text('Keep'), findsOneWidget);
  });

  test('a region drag stays on the display where it began', () {
    final left = _frozen(monitor(x: -960));
    final right = _frozen(
      monitor(
        id: 2,
        name: 'eDP-1',
        x: 24,
        y: 60,
        width: 1600,
        height: 1200,
        scale: 2,
      ),
    );
    final session = CaptureSession([left, right], [], left);
    addTearDown(session.dispose);
    final viewport = left.monitor.bounds.size;
    session.hover(right, const Offset(100, 200), right.monitor.bounds.size);
    expect(session.active, right);
    expect(session.confinedOutput, isNull);
    session.startDrag(
      left,
      const Offset(900, 100),
      viewport,
      confinePointer: true,
    );
    expect(session.confinedOutput, left);
    session.updateDrag(left, const Offset(945, 140), viewport);
    expect(session.draft, const Rect.fromLTRB(900, 100, 945, 140));
    session.updateDrag(left, const Offset(959, 199), viewport);
    expect(session.pointer, const Offset(959, 199));
    expect(session.draft, const Rect.fromLTRB(900, 100, 960, 199));
    session.hover(right, const Offset(52, 171), right.monitor.bounds.size);
    session.updateDrag(left, const Offset(1036, 231), viewport);
    expect(session.active, left);
    expect(session.pointer, const Offset(960, 231));
    expect(session.draft, const Rect.fromLTRB(900, 100, 960, 231));
    expect(session.endDrag(left, const Offset(1036, 231), viewport), isNull);
    expect(session.confinedOutput, isNull);
    expect(session.request(CaptureAction.copy).output, left);
    expect(session.selection, const Rect.fromLTRB(1350, 150, 1440, 347));
    session.clearSelection();

    session.startDrag(left, const Offset(950, 140), viewport);
    expect(session.endDrag(left, const Offset(985, 140), viewport), isNull);
    expect(session.active, left);
    expect(session.selection, isNull);
    session.startDrag(
      left,
      const Offset(950, 140),
      viewport,
      confinePointer: true,
    );
    session.updateDrag(left, const Offset(970, 200), viewport);
    expect(session.draft, const Rect.fromLTRB(950, 140, 960, 200));
    session.cancelDrag();
    expect(session.confinedOutput, isNull);
    expect(session.draft, isNull);
    session.hover(right, const Offset(20, 20), right.monitor.bounds.size);
    expect(session.active, right);
  });
}

Future<({CaptureSession session, FrozenOutput output})> _pumpSingleOverlay(
  WidgetTester tester, {
  ThemeData? theme,
  void Function(CaptureRequest)? onCapture,
  ValueChanged<Measurement>? onCopyMeasurement,
  CaptureMode mode = .region,
  double scale = 1.5,
  VoidCallback? onScrollMode,
  ValueChanged<Offset>? onScrollAt,
  VoidCallback? onDownloadModel,
}) async {
  tester.view.physicalSize = const Size(960, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final output = mode == .ruler
      ? FrozenOutput(
          monitor(
            width: (960 * scale).round(),
            height: (700 * scale).round(),
            scale: scale,
          ),
          null,
          null,
          pixelBuffer: _CardPixels(
            (960 * scale).round(),
            (700 * scale).round(),
          ),
        )
      : _frozen(monitor());
  final session = CaptureSession([output], [window('a')], output, mode: mode);
  addTearDown(session.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: CaptureOverlay(
        session: session,
        output: output,
        onCapture: onCapture ?? (_) {},
        onCopyMeasurement:
            onCopyMeasurement ?? (_) => fail('Only the ruler copies sizes'),
        onPickColor: (_, {required keepPicking}) =>
            fail('Screenshot mode should never pick a color'),
        onColorHistory: () {},
        onScroll: () {},
        onScrollMode: onScrollMode ?? () {},
        onScrollAt: onScrollAt ?? (_) {},
        onBack: session.clearSelection,
        onDone: () {},
        onDownloadModel: onDownloadModel ?? () {},
        onTextSettings: () {},
      ),
    ),
  );
  return (session: session, output: output);
}

FrozenOutput _frozen(CaptureMonitor output) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(const Color(0xff536789), .src);
  final picture = recorder.endRecording();
  final width = output.pixelSize.width.toInt();
  final height = output.pixelSize.height.toInt();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  addTearDown(image.dispose);
  return FrozenOutput(output, image, ByteData(width * height * 4));
}

/// Finds a 100 × 150 space around any pixel and snaps areas by 3 pixels.
class _CardPixels extends Fake implements rust.PixelBuffer {
  _CardPixels(this._width, this._height);

  final int _width;
  final int _height;

  @override
  int width() => _width;

  @override
  int height() => _height;

  @override
  bool get isDisposed => false;

  @override
  int colorAt({required int x, required int y}) => 0xff536789;

  @override
  rust.PixelEdges edgesAround({required int x, required int y}) =>
      rust.PixelEdges(left: x - 50, top: y - 75, right: x + 50, bottom: y + 75);

  @override
  rust.PixelEdges snapEdges({
    required int left,
    required int top,
    required int right,
    required int bottom,
    required int reach,
  }) => rust.PixelEdges(
    left: left + 3,
    top: top + 3,
    right: right - 3,
    bottom: bottom - 3,
  );
}
