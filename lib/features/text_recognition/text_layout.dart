import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../../src/rust_bridge/api.dart' show TextLine;

enum TextLayout {
  lines,
  paragraph,
  code;

  String get label => switch (this) {
    .lines => l10n.lines,
    .paragraph => l10n.paragraph,
    .code => l10n.code,
  };
}

/// Recognized lines arranged as plain text.
class ArrangedText {
  const ArrangedText(this.text, this.sources, this.uncertain);

  final String text;

  /// Where each recognized line ended up in [text], in text order.
  final List<({int start, int end, int line})> sources;

  /// Characters the model was not sure about.
  final List<({int start, int end})> uncertain;

  /// The recognized line at a text offset.
  int? lineAt(int offset) {
    for (final source in sources) {
      if (offset >= source.start && offset <= source.end) return source.line;
    }
    return null;
  }
}

const _uncertainScore = .65;

/// Monospaced text fits a column grid this closely (in columns); measured
/// with PP-OCRv6: monospaced 0.10-0.24, proportional 0.35 or more.
const _gridError = .25;

/// [TextLayout.code] for mostly ASCII monospaced text, else [TextLayout.lines].
TextLayout detectLayout(List<TextLine> lines) {
  final glyphs = lines.expand((line) => line.glyphs);
  final visible = glyphs.where((glyph) => glyph.trim().isNotEmpty);
  final ascii = visible.where((glyph) => glyph.codeUnitAt(0) < 128).length;
  final errors = [for (final line in lines) ?_fitGrid(line)?.error];
  return errors.length >= 2 &&
          ascii >= visible.length * .6 &&
          _median(errors) < _gridError
      ? .code
      : .lines;
}

ArrangedText arrangeText(
  List<TextLine> lines,
  TextLayout layout, {
  bool restoreSymbols = true,
}) {
  final rows = _rows(lines);
  final writer = _Writer(lines);
  switch (layout) {
    case .lines:
      for (final row in rows) {
        if (row != rows.first) writer.text('\n');
        writer.row(row);
      }
    case .paragraph:
      _writeParagraphs(writer, rows);
    case .code:
      _writeCode(writer, rows, restoreSymbols);
  }
  return writer.finish();
}

/// Lines that share a baseline, from left to right.
class _Row {
  _Row(this.lines, this.source);

  /// Indexes into [source].
  final List<int> lines;
  final List<TextLine> source;

  Iterable<TextLine> get _items => lines.map((index) => source[index]);
  double get top => _items.map((line) => line.region.y).reduce(math.min) + 0;
  double get bottom =>
      _items
          .map((line) => line.region.y + line.region.height)
          .reduce(math.max) +
      0;
  double get left => _items.first.region.x + 0;
  double get right =>
      _items.map((line) => line.region.x + line.region.width).reduce(math.max) +
      0;
  double get height => bottom - top;
  double get center => (top + bottom) / 2;
}

double _center(TextLine line) => line.region.y + line.region.height / 2;

/// shortcut: rows span the whole selection, so side-by-side columns of prose
/// interleave; split the selection into columns if that becomes common.
List<_Row> _rows(List<TextLine> lines) {
  final order = List.generate(lines.length, (index) => index)
    ..sort((a, b) => _center(lines[a]).compareTo(_center(lines[b])));
  final rows = <_Row>[];
  for (final index in order) {
    final line = lines[index];
    final last = rows.lastOrNull;
    final reference = last == null ? null : lines[last.lines.first];
    if (reference != null &&
        (_center(line) - _center(reference)).abs() <
            math.min(line.region.height, reference.region.height) / 2) {
      last!.lines.add(index);
    } else {
      rows.add(_Row([index], lines));
    }
  }
  for (final row in rows) {
    row.lines.sort((a, b) => lines[a].region.x.compareTo(lines[b].region.x));
  }
  return rows;
}

void _writeParagraphs(_Writer writer, List<_Row> rows) {
  // Rows of one block share a text size and sit close together.
  final blocks = <List<_Row>>[];
  for (final row in rows) {
    final last = blocks.lastOrNull?.last;
    if (last != null &&
        row.top - last.bottom < .9 * math.min(row.height, last.height) &&
        math.max(row.height, last.height) <
            1.5 * math.min(row.height, last.height)) {
      blocks.last.add(row);
    } else {
      blocks.add([row]);
    }
  }
  for (final block in blocks) {
    if (block != blocks.first) writer.text('\n\n');
    final left = block.map((row) => row.left).reduce(math.min);
    final right = block.map((row) => row.right).reduce(math.max);
    for (final (index, row) in block.indexed) {
      if (index > 0) {
        final previous = block[index - 1];
        final wrapped =
            previous.right >=
                left + (writer.endsSentence ? .97 : .8) * (right - left) &&
            row.left < previous.left + 1.5 * row.height &&
            !_listItem.hasMatch(writer.plain(row));
        if (!wrapped) {
          writer.text('\n');
        } else if (!writer.endsWith('-') &&
            !(writer.endsWide && _wide(writer.plain(row)))) {
          writer.text(' ');
        }
      }
      writer.row(row);
    }
  }
}

final _listItem = RegExp(r'^\s*([-*•·▪◦]|\d+[.)、])\s*');

void _writeCode(_Writer writer, List<_Row> rows, bool restore) {
  final cell = _cellWidth(writer.lines);
  if (cell == null) {
    for (final row in rows) {
      if (row != rows.first) writer.text('\n');
      writer.row(row, restore: restore);
    }
    return;
  }
  final glyphs = {
    for (final row in rows) row: _codeGlyphs(writer.lines, row, restore),
  };
  double start(_CodeGlyph glyph) => glyph.center - glyph.width * cell / 2;
  final origin = glyphs.values
      .where((row) => row.isNotEmpty)
      .map((row) => start(row.first))
      .reduce(math.min);
  final pitches = [
    for (var i = 1; i < rows.length; i++) rows[i].center - rows[i - 1].center,
  ];
  final pitch = pitches.isEmpty ? 0.0 : _median(pitches);
  for (final (index, row) in rows.indexed) {
    if (index > 0) {
      final gap = pitch <= 0 ? 1 : (pitches[index - 1] / pitch).round();
      writer.text('\n' * gap.clamp(1, 3));
    }
    _CodeGlyph? previous;
    for (final glyph in glyphs[row]!) {
      if (previous == null) {
        writer.text(
          ' ' * math.max(0, ((start(glyph) - origin) / cell).round()),
        );
      } else {
        final gap = (start(glyph) - start(previous)) / cell - previous.width;
        final joined = previous.line == glyph.line;
        // Character positions are only accurate to about half a column, so
        // the recognizer decides between no space and a single space.
        final spaces = joined && !glyph.spaced
            ? (gap < 1.7 ? 0 : gap.round())
            : (gap < 1.75 ? 1 : gap.round());
        writer.text(' ' * spaces);
      }
      writer.glyph(glyph.text, glyph.line, glyph.score);
      previous = glyph;
    }
  }
}

typedef _CodeGlyph = ({
  String text,
  int line,
  double center,
  double score,
  int width,
  bool spaced,
});

List<_CodeGlyph> _codeGlyphs(List<TextLine> lines, _Row row, bool restore) {
  final glyphs = <_CodeGlyph>[];
  for (final index in row.lines) {
    final line = lines[index];
    var spaced = false;
    for (final (i, glyph) in line.glyphs.indexed) {
      if (glyph.trim().isEmpty) {
        spaced = true;
        continue;
      }
      final text = restore ? _restored(line.glyphs, i) : glyph;
      glyphs.add((
        text: text,
        line: index,
        center: line.centers[i],
        score: line.scores[i],
        width: text == glyph ? _columns(glyph) : math.max(1, text.length),
        spaced: spaced,
      ));
      spaced = false;
    }
  }
  return glyphs;
}

/// Ligatures and full-width punctuation as typed in source code.
const _symbols = {
  '→': '->',
  '⇒': '=>',
  '←': '<-',
  '≠': '!=',
  '≤': '<=',
  '≥': '>=',
  '≡': '===',
  '…': '...',
  '—': '-',
  '–': '-',
  '，': ',',
  '；': ';',
  '：': ':',
  '（': '(',
  '）': ')',
  '【': '[',
  '】': ']',
  '！': '!',
  '？': '?',
  '“': '"',
  '”': '"',
  '‘': "'",
  '’': "'",
};

String _restored(List<String> glyphs, int index) {
  final glyph = glyphs[index];
  // Coding fonts draw the x of a hexadecimal number as a multiplication sign.
  if (glyph == '×' &&
      index > 0 &&
      glyphs[index - 1] == '0' &&
      index + 1 < glyphs.length &&
      RegExp('[0-9a-fA-F]').hasMatch(glyphs[index + 1])) {
    return 'x';
  }
  final symbol = _symbols[glyph];
  if (symbol == null) return glyph;
  // Punctuation and arrows of Chinese or Japanese prose stay as they are.
  String? neighbor(int step) {
    for (var i = index + step; i >= 0 && i < glyphs.length; i += step) {
      if (glyphs[i].trim().isNotEmpty) return glyphs[i];
    }
    return null;
  }

  for (final other in [neighbor(-1), neighbor(1)].nonNulls) {
    if (_ideograph.hasMatch(other)) return glyph;
  }
  return symbol;
}

final _ideograph = RegExp(r'[぀-ヿ㐀-鿿가-힯豈-﫿]');

/// Columns a character takes in a monospaced font.
int _columns(String glyph) {
  final code = glyph.runes.first;
  return (code >= 0x1100 && code <= 0x115f) ||
          (code >= 0x2e80 && code <= 0xa4cf) ||
          (code >= 0xac00 && code <= 0xd7a3) ||
          (code >= 0xf900 && code <= 0xfaff) ||
          (code >= 0xfe30 && code <= 0xfe6f) ||
          (code >= 0xff00 && code <= 0xff60) ||
          (code >= 0x1f300 && code <= 0x1faff)
      ? 2
      : 1;
}

bool _wide(String text) => text.isNotEmpty && _columns(text) == 2;

/// Least squares fit of character centers to columns. The error is the root
/// mean square distance in columns.
({double cell, double error})? _fitGrid(TextLine line) {
  final columns = <double>[];
  var column = 0.0;
  for (final glyph in line.glyphs) {
    final width = _columns(glyph);
    columns.add(column + width / 2);
    column += width;
  }
  if (column < 8) return null;
  final count = columns.length;
  final meanColumn = columns.reduce((a, b) => a + b) / count;
  final meanCenter = line.centers.reduce((a, b) => a + b) / count;
  var covariance = 0.0;
  var variance = 0.0;
  for (var i = 0; i < count; i++) {
    final offset = columns[i] - meanColumn;
    covariance += offset * (line.centers[i] - meanCenter);
    variance += offset * offset;
  }
  final cell = covariance / variance;
  if (cell.isNaN || cell <= 0) return null;
  var squares = 0.0;
  for (var i = 0; i < count; i++) {
    final error =
        (line.centers[i] - meanCenter) / cell - (columns[i] - meanColumn);
    squares += error * error;
  }
  return (cell: cell, error: math.sqrt(squares / count));
}

double? _cellWidth(List<TextLine> lines) {
  final fits = [for (final line in lines) ?_fitGrid(line)]
    ..sort((a, b) => a.error.compareTo(b.error));
  if (fits.isEmpty) return null;
  // Collapsed runs of spaces stretch a line, so the best fits decide.
  final best = fits.take(math.max(1, fits.length ~/ 2));
  return _median([for (final fit in best) fit.cell]);
}

double _median(List<double> values) {
  final sorted = [...values]..sort();
  return sorted[sorted.length ~/ 2];
}

class _Writer {
  _Writer(this.lines);

  final List<TextLine> lines;
  final _buffer = StringBuffer();
  final _sources = <({int start, int end, int line})>[];
  final _uncertain = <({int start, int end})>[];
  String _last = '';

  void text(String value) {
    if (value.isEmpty) return;
    _buffer.write(value);
    _last = value;
  }

  void glyph(String value, int line, double score) {
    final start = _buffer.length;
    text(value);
    final end = _buffer.length;
    final source = _sources.lastOrNull;
    if (source != null && source.line == line) {
      _sources.last = (start: source.start, end: end, line: line);
    } else {
      _sources.add((start: start, end: end, line: line));
    }
    if (score >= _uncertainScore || value.trim().isEmpty) return;
    final mark = _uncertain.lastOrNull;
    if (mark != null && mark.end == start) {
      _uncertain.last = (start: mark.start, end: end);
    } else {
      _uncertain.add((start: start, end: end));
    }
  }

  /// The row without reconstructed columns. Wide gaps become tabs, so tables
  /// paste into spreadsheets.
  void row(_Row row, {bool restore = false}) {
    for (final (position, index) in row.lines.indexed) {
      final line = lines[index];
      if (position > 0) {
        final previous = lines[row.lines[position - 1]].region;
        final gap = line.region.x - previous.x - previous.width;
        text(gap > 2 * line.region.height ? '\t' : ' ');
      }
      var end = line.glyphs.length;
      while (end > 0 && line.glyphs[end - 1].trim().isEmpty) {
        end--;
      }
      var started = false;
      for (var i = 0; i < end; i++) {
        started |= line.glyphs[i].trim().isNotEmpty;
        if (!started) continue;
        glyph(
          restore ? _restored(line.glyphs, i) : line.glyphs[i],
          index,
          line.scores[i],
        );
      }
    }
  }

  String plain(_Row row) => lines[row.lines.first].glyphs.join().trimLeft();

  bool endsWith(String value) => _last.endsWith(value);
  bool get endsSentence => '.!?。！？'.contains(_last);
  bool get endsWide =>
      _last.isNotEmpty && _columns(String.fromCharCode(_last.runes.last)) == 2;

  ArrangedText finish() =>
      ArrangedText(_buffer.toString(), _sources, _uncertain);
}
