import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_screen_capture/features/text_recognition/text_layout.dart';
import 'package:remya_ui/preview_ui.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_screen_capture/features/text_recognition/text_models.dart';
import 'package:remya_screen_capture/features/text_recognition/text_result.dart';
import 'package:remya_screen_capture/features/text_recognition/text_review_panel.dart';
import 'package:remya_screen_capture/src/rust_bridge/api.dart';

TextLine _line(String text, int x, int y, {int? uncertain}) => TextLine(
  region: TextRegion(x: x, y: y, width: 10 * text.length, height: 20),
  glyphs: text.split(''),
  centers: .fromList([for (var i = 0; i < text.length; i++) x + 10.0 * i + 5]),
  scores: .fromList([
    for (var i = 0; i < text.length; i++) i == uncertain ? .4 : 1.0,
  ]),
);

final _lines = [
  _line('if ready {', 10, 10),
  _line('return 0k;', 50, 40, uncertain: 7),
  _line('}', 10, 70),
];

void _size(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Result keys change the copied layout and keep the bar open', (
    tester,
  ) async {
    _size(tester, const Size(TextResult.width, TextResult.height));
    final copied = <String>[];
    final edited = <TextLayout>[];
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TextResult(
          lines: _lines,
          layout: .code,
          restoreSymbols: true,
          copyError: null,
          onCopy: (text) async => copied.add(text),
          onEdit: edited.add,
          onOpen: (_) => fail('The text is not a link'),
          onClose: () => closed++,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Text copied · 3 lines'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    expect(copied, ['if ready {\nreturn 0k;\n}']);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    expect(copied.last, 'if ready {\n    return 0k;\n}');
    await tester.pump(const Duration(seconds: 5));
    expect(closed, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    expect(edited, [TextLayout.code]);
    await tester.pump(const Duration(seconds: 7));
    expect(closed, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(closed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Result offers to open a lone link and keeps failed copies', (
    tester,
  ) async {
    _size(tester, const Size(TextResult.width, TextResult.height));
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        home: TextResult(
          lines: [_line('https://example.com', 0, 0)],
          layout: .lines,
          restoreSymbols: true,
          copyError: 'wl-copy failed',
          onCopy: (_) async {},
          onEdit: (_) {},
          onOpen: opened.add,
          onClose: () => fail('A failed copy stays'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Text found · Copy failed'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    expect(opened.single.host, 'example.com');
    await tester.pump(const Duration(seconds: 10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Review panel edits, finds uncertain text and copies', (
    tester,
  ) async {
    _size(tester, TextReviewPanel.size);
    final copied = <String>[];
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TextReviewPanel(
          png: _pixel,
          imageSize: const Size(300, 100),
          lines: _lines,
          layout: .code,
          restoreSymbols: true,
          model: .small,
          models: const [TextModel.small, TextModel.medium],
          onRecognize: (model) async => [_line('better', 10, 10)],
          onCopy: (text) async => copied.add(text),
          onOpenSettings: () async {},
          onClose: () => closed++,
          onMoveWindow: () {},
        ),
      ),
    );
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(find.text('1 uncertain'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    expect(field.controller!.selection.textInside(field.controller!.text), '0');
    tester.testTextInput.enterText('if ready {\n    return Ok;\n}');
    await tester.pump();
    expect(find.text('1 uncertain'), findsNothing);

    Future<void> control(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    await control(LogicalKeyboardKey.keyC);
    expect(copied, ['if ready {\n    return Ok;\n}']);
    await control(LogicalKeyboardKey.digit1);
    expect(field.controller!.text, 'if ready {\nreturn 0k;\n}');
    await control(LogicalKeyboardKey.keyM);
    await tester.pump();
    expect(field.controller!.text, 'better');
    expect(find.textContaining('PP-OCRv6 medium'), findsWidgets);
    await control(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(copied.last, 'better');
    expect(closed, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('code review colors tokens and keeps uncertain marks', (
    tester,
  ) async {
    _size(tester, TextReviewPanel.size);
    final requests = <String>[];
    const plain = (
      foreground: null,
      role: null,
      bold: false,
      italic: false,
      underline: false,
    );
    final controller = RemyaCodeHighlightController(
      highlight: (request) async {
        requests.add(request.text);
        final lines = request.text.split('\n');
        return CodeHighlight(
          language: 'Rust',
          confidence: .9,
          styles: const [
            plain,
            (
              foreground: 0xffff0000,
              role: null,
              bold: false,
              italic: false,
              underline: false,
            ),
          ],
          lines: [
            for (final line in lines)
              line.startsWith('if ')
                  ? [('if', 1), (line.substring(2), 0)]
                  : line.contains('return')
                  ? [(line, 1)]
                  : [(line, 0)],
          ],
        );
      },
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: RemyaCodeHighlighter(
          controller: controller,
          child: TextReviewPanel(
            png: _pixel,
            imageSize: const Size(300, 100),
            lines: _lines,
            layout: .code,
            restoreSymbols: true,
            model: .small,
            models: const [TextModel.small],
            onRecognize: (model) async => _lines,
            onCopy: (text) async {},
            onOpenSettings: () async {},
            onClose: () {},
            onMoveWindow: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    final span = field.controller!.buildTextSpan(
      context: tester.element(find.byType(TextField)),
      withComposing: false,
    );
    final pieces = <String, TextStyle?>{};
    span.visitChildren((child) {
      if (child is TextSpan && child.text != null) {
        pieces[child.text!] = child.style;
      }
      return true;
    });
    expect(pieces['if']!.color, const Color(0xffff0000));
    // The uncertain "0" keeps the code color and gains the underline.
    expect(pieces['0']!.color, const Color(0xffff0000));
    expect(pieces['0']!.decoration, TextDecoration.underline);
    expect(find.text('Rust'), findsOneWidget);

    // Edits are highlighted again once typing settles.
    tester.testTextInput.enterText('if ready {\n    return Ok;\n}');
    await tester.pump(const Duration(milliseconds: 100));
    expect(requests, hasLength(1));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(requests.last, 'if ready {\n    return Ok;\n}');
    expect(tester.takeException(), isNull);
  });

  testWidgets('recognized text follows the shared display and mono fonts', (
    tester,
  ) async {
    _size(tester, TextReviewPanel.size);
    final fonts = RemyaFonts(
      const TypographyConfig(
        display: ['Source Sans'],
        monospace: ['Custom Mono'],
      ),
    );
    final theme = ThemeData(
      fontFamily: fonts.display.first,
      fontFamilyFallback: fonts.display.sublist(1),
      extensions: [fonts],
    );

    Future<void> pump(TextLayout layout) => tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: TextReviewPanel(
          png: _pixel,
          imageSize: const Size(300, 100),
          lines: _lines,
          layout: layout,
          restoreSymbols: true,
          model: .small,
          models: const [TextModel.small],
          onRecognize: (_) async => _lines,
          onCopy: (_) async {},
          onOpenSettings: () async {},
          onClose: () {},
          onMoveWindow: () {},
        ),
      ),
    );

    await pump(.lines);
    await tester.pump();
    var style = tester.widget<TextField>(find.byType(TextField)).style!;
    expect(style.fontFamily, 'Source Sans');
    expect(style.fontFamilyFallback, contains('sans-serif'));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    style = tester.widget<TextField>(find.byType(TextField)).style!;
    expect(style.fontFamily, 'Custom Mono');

    await tester.pumpWidget(const SizedBox());
    await pump(.code);
    await tester.pump();
    style = tester.widget<TextField>(find.byType(TextField)).style!;
    expect(style.fontFamily, 'Custom Mono');
    expect(style.fontFamilyFallback, contains('Source Sans'));
    expect(style.fontSize, 13);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: TextResult(
          lines: _lines,
          layout: .code,
          restoreSymbols: true,
          copyError: null,
          onCopy: (_) async {},
          onEdit: (_) {},
          onOpen: (_) {},
          onClose: () {},
        ),
      ),
    );
    await tester.pump();
    final preview = tester.widget<Text>(find.text('if ready {'));
    expect(preview.style?.fontFamily, 'Custom Mono');
    expect(tester.takeException(), isNull);
  });
}

final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);
