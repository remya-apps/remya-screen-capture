import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remya_screen_capture/features/text_recognition/text_layout.dart';
import 'package:remya_screen_capture/src/rust_bridge/api.dart';

/// PP-OCRv6 small output for rendered screenshots.
final _recognized = {
  for (final MapEntry(:key, :value) in (jsonDecode(
    File('test/fixtures/recognized_text.json').readAsStringSync(),
  ) as Map<String, dynamic>).entries)
    key: [
      for (final line in value as List)
        TextLine(
          region: TextRegion(
            x: line['box'][0] as int,
            y: line['box'][1] as int,
            width: line['box'][2] as int,
            height: line['box'][3] as int,
          ),
          glyphs: (line['glyphs'] as List).cast(),
          centers: .fromList([
            for (final center in line['centers'] as List) (center as num) + 0,
          ]),
          scores: .fromList([
            for (final score in line['scores'] as List) (score as num) + 0,
          ]),
        ),
    ],
};

List<TextLine> _sample(String name) => _recognized[name]!;

String _text(String name, TextLayout layout) =>
    arrangeText(_sample(name), layout).text;

void main() {
  test('Monospaced code is told apart from prose', () {
    for (final name in ['code_dark_1', 'term_cols_1', 'py_1', 'terminal_1']) {
      expect(detectLayout(_sample(name)), TextLayout.code, reason: name);
    }
    for (final name in ['prose_1', 'zh_prose_1', 'zh_ui_1', 'en_small_1']) {
      expect(detectLayout(_sample(name)), TextLayout.lines, reason: name);
    }
    expect(detectLayout([]), TextLayout.lines);
  });

  test('Code restores indentation, columns, blank lines and symbols', () {
    expect(_text('code_dark_1', .code), '''
impl CaptureSession {
    pub fn step(&mut self) -> Result<ScrollUpdate> {
        let idx = self.frames.len() - 1;
        if self.rows[idx] != 0x8c000000 && !done {
            return Err(anyhow!("no match: {idx}"));
        }
        0k(ScrollUpdate { frames: 1, ..Default::default() })
    }
}''');
    expect(
      _text('term_cols_1', .code),
      allOf(
        contains('-rw-r--r--  1 remy remy    873 Nov'),
        contains('-rw-r--r--  1 remy remy  16210 Nov'),
      ),
    );
    // Arrows next to ideographs are prose and stay.
    expect(
      _text('py_1', .code),
      endsWith(
        '            out.append(row.strip())\n\n'
        r'    return "\n".join(out) # → 完成',
      ),
    );
    expect(
      arrangeText(_sample('code_dark_1'), .code, restoreSymbols: false).text,
      contains('if self.rows[idx] ≠ 0×8c000000'),
    );
  });

  test('Lines keep the recognized characters', () {
    expect(
      _text('code_dark_1', .lines),
      contains('\nif self.rows[idx] ≠ 0×8c000000 && !done {\n'),
    );
  });

  test('Paragraphs join wrapped lines without spaces between ideographs', () {
    expect(
      _text('prose_1', .paragraph),
      'Remya Screen Capture is a screen capture tool for Hyprland on Linux. '
      'It provides screen, window and region capture with a native Rust '
      'backend, and it keeps every image on this computer. Nothing is '
      'uploaded.\n\n'
      'The next paragraph starts after a blank line and it is also wrapped so '
      'that joining can be verified.',
    );
    expect(
      _text('zh_prose_1', .paragraph),
      '文字识别完全在本机进行，截图不会离开这台电脑。识别完成以后，结果会立即复制到剪贴板，'
      '并在屏幕底部显示结果条。\n第二段很短。',
    );
  });

  test('Offsets map to source lines and uncertain characters', () {
    final lines = _sample('code_dark_1');
    final arranged = arrangeText(lines, .code);
    expect(
      arranged.uncertain.map(
        (range) => arranged.text.substring(range.start, range.end),
      ),
      ['&', '0'],
    );
    expect(arranged.sources.map((source) => source.line), [
      for (var line = 0; line < lines.length; line++) line,
    ]);
    expect(
      lines[arranged.lineAt(arranged.text.indexOf('return Err'))!].glyphs
          .join(),
      'return Err(anyhow!("no match: {idx}"));',
    );
  });

  test('Wide gaps between columns become tabs', () {
    TextLine line(String text, int x) => TextLine(
      region: TextRegion(x: x, y: 10, width: 60, height: 20),
      glyphs: text.split(''),
      centers: .fromList([
        for (var i = 0; i < text.length; i++) x + 10.0 * i + 5,
      ]),
      scores: .fromList([for (final _ in text.split('')) 1.0]),
    );
    final arranged = arrangeText([
      line('Value', 200),
      line('Name', 10),
    ], .lines);
    expect(arranged.text, 'Name\tValue');
    expect(arrangeText([], .code).text, '');
  });
}
