import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/text_recognition/text_review_panel.dart';
import 'package:remya_screen_capture/src/rust_bridge/api.dart' show TextLine;

import 'samples.dart';
import 'support.dart';

void main() {
  testWidgets('text recognition review panel', (tester) async {
    await loadCaptureShowcaseFonts(tester);

    final snippets =
        <Brightness, ({Uint8List png, Size size, List<TextLine> lines})>{};
    for (final brightness in Brightness.values) {
      snippets[brightness] = (await tester.runAsync(
        () => sampleOcrSnippet(brightness),
      ))!;
    }

    await captureAdaptive(
      tester,
      'text-review',
      TextReviewPanel.size,
      (brightness) {
        final snippet = snippets[brightness]!;
        return captureShowcaseApp(
          brightness: brightness,
          child: TextReviewPanel(
            png: snippet.png,
            imageSize: snippet.size,
            lines: snippet.lines,
            layout: .code,
            restoreSymbols: true,
            model: .small,
            models: const [.tiny, .small, .medium],
            onRecognize: (_) async => snippet.lines,
            onCopy: (_) async {},
            onOpenSettings: () async {},
            onClose: () {},
            onMoveWindow: () {},
          ),
        );
      },
      verify: (tester, _) async {
        expect(find.text('Extracted text'), findsOneWidget);
        expect(find.text('Code'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
      },
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
