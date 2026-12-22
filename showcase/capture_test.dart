import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_buttons.dart';
import 'package:remya_screen_capture/features/screenshot/capture_overlay.dart';
import 'package:remya_screen_capture/features/screenshot/capture_session.dart';

import 'samples.dart';
import 'support.dart';

const _viewport = Size(820, 480);

void main() {
  testWidgets('capture overlay: modes, region, QR code and ruler', (
    tester,
  ) async {
    await loadCaptureShowcaseFonts(tester);

    final outputs = <Brightness, FrozenOutput>{};
    for (final brightness in Brightness.values) {
      outputs[brightness] = (await tester.runAsync(
        () => sampleFrozenOutput(brightness, viewport: _viewport),
      ))!;
    }
    addTearDown(() {
      for (final output in outputs.values) {
        output.dispose();
      }
    });

    // 1. Top mode bar (transparent crop of the 4 peer capture modes).
    await captureAdaptive(
      tester,
      'capture-modes-canvas',
      _viewport,
      (brightness) {
        final output = outputs[brightness]!;
        final session = CaptureSession([output], [], output);
        return captureShowcaseApp(
          brightness: brightness,
          transparent: true,
          child: CaptureOverlay(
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
            onBack: session.clearSelection,
            onDone: () {},
            onDownloadModel: () {},
            onTextSettings: () {},
          ),
        );
      },
      whole: false,
      crops: {'capture-modes': find.byType(CaptureSurface).first},
      cropArea: (rect) => rect.inflate(14),
      verify: (tester, _) async {
        expect(find.text('Region'), findsOneWidget);
        expect(find.text('Window'), findsOneWidget);
        expect(find.text('Text'), findsOneWidget);
        expect(find.text('QR code'), findsOneWidget);
      },
    );

    Widget buildSelection(
      Brightness brightness,
      CaptureMode mode,
      Offset start,
      Offset end,
    ) {
      final output = outputs[brightness]!;
      final session = CaptureSession([output], [], output, mode: mode);
      session.startDrag(output, start, _viewport);
      session.endDrag(output, end, _viewport);
      return _overlay(brightness, session);
    }

    // 2. Region selection with Copy / Edit / Scroll actions.
    await captureAdaptive(
      tester,
      'capture-region',
      _viewport,
      (brightness) => buildSelection(
        brightness,
        .region,
        const Offset(118, 76),
        const Offset(536, 300),
      ),
      verify: (tester, _) async {
        expect(find.text('Copy'), findsWidgets);
        expect(find.text('Edit'), findsWidgets);
      },
    );

    // 3. QR code selection with Scan QR action.
    await captureAdaptive(
      tester,
      'capture-qr',
      _viewport,
      (brightness) => buildSelection(
        brightness,
        .qr,
        const Offset(546, 102),
        const Offset(686, 242),
      ),
      verify: (tester, _) async {
        expect(find.text('Scan QR'), findsWidgets);
      },
    );

    // Leave room between the unit switch and the saved QR measurement.
    const rulerSize = Size(820, 388);
    final rulerOutputs = <Brightness, FrozenOutput>{};
    for (final brightness in Brightness.values) {
      final output = (await tester.runAsync(
        () => sampleFrozenOutput(brightness, viewport: rulerSize, cardTop: 104),
      ))!;
      addTearDown(output.dispose);
      rulerOutputs[brightness] = output;
    }
    await captureAdaptive(
      tester,
      'screen-ruler',
      rulerSize,
      (brightness) {
        final output = rulerOutputs[brightness]!;
        final session = CaptureSession([output], [], output, mode: .ruler);
        session.startDrag(output, const Offset(552, 152), rulerSize);
        final qr = session.endMeasuring(
          output,
          const Offset(680, 280),
          rulerSize,
        );
        session.keepMeasurement(qr!);
        session.startDrag(output, const Offset(136, 208), rulerSize);
        session.endMeasuring(output, const Offset(508, 326), rulerSize);
        return _overlay(brightness, session);
      },
      verify: (tester, _) async {
        expect(find.text('Logical'), findsOneWidget);
        expect(find.text('Physical'), findsOneWidget);
        expect(find.text('128 × 128'), findsOneWidget);
        expect(find.text('372 × 118'), findsOneWidget);
        final toolbar = tester.getRect(find.byType(CaptureSurface).first);
        expect(
          tester.getTopLeft(find.text('128 × 128')).dy,
          greaterThan(toolbar.bottom),
        );
      },
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Widget _overlay(Brightness brightness, CaptureSession session) {
  return captureShowcaseApp(
    brightness: brightness,
    transparent: true,
    child: CaptureOverlay(
      session: session,
      output: session.active,
      onCapture: (_) {},
      onCopyMeasurement: (_) {},
      onPickColor: (_, {required keepPicking}) {},
      onColorHistory: () {},
      onScroll: () {},
      onScrollMode: () {},
      onScrollAt: (_) {},
      onBack: session.clearSelection,
      onDone: () {},
      onDownloadModel: () {},
      onTextSettings: () {},
    ),
  );
}
