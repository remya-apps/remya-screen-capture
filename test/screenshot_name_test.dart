import 'package:flutter_test/flutter_test.dart';
import 'package:remya_screen_capture/features/screenshot/screenshot_name.dart';

void main() {
  final time = DateTime(2026, 3, 4, 5, 6, 7);
  String name(String template) =>
      screenshotFileName(template, time, width: 800, height: 600);

  test('expands variables and keeps unknown placeholders', () {
    expect(name(defaultFileNameTemplate), 'Screenshot_2026-03-04_05-06-07.png');
    expect(
      name('{year}{month}{day}-{hour}{minute}{second} {width}x{height} {x}'),
      '20260304-050607 800x600 {x}.png',
    );
  });

  test('does not double the extension and rejects unsafe names', () {
    expect(name('shot.PNG'), 'shot.png');
    expect(name('a/b'), 'Screenshot_2026-03-04_05-06-07.png');
    expect(name('  '), 'Screenshot_2026-03-04_05-06-07.png');
    expect(name('..'), 'Screenshot.png');
    expect(name('a\nb'), 'ab.png');
  });

  test('parses only valid preferences', () {
    expect(parseScreenshotPreferences({'fileName': 'x'}), 'x');
    expect(
      () => parseScreenshotPreferences({'fileName': 'a/b'}),
      throwsFormatException,
    );
  });
}
