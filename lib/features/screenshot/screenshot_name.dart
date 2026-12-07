import 'package:remya_client/remya_client.dart';

const screenshotPreferencesKey = 'screenshot';
const defaultFileNameTemplate = 'Screenshot_{date}_{time}';

/// Placeholders a file name template may use, with their descriptions.
const fileNameVariables = {
  '{date}': 'Date (2026-12-07)',
  '{time}': 'Time (14-30-05)',
  '{year}': 'Year',
  '{month}': 'Month (01-12)',
  '{day}': 'Day (01-31)',
  '{hour}': 'Hour (00-23)',
  '{minute}': 'Minute',
  '{second}': 'Second',
  '{width}': 'Width in pixels',
  '{height}': 'Height in pixels',
};

/// Null when [template] can be saved, otherwise the reason it cannot.
String? fileNameTemplateError(String template) {
  if (template.trim().isEmpty) return 'Enter a file name';
  if (template.contains('/')) return 'File names cannot contain /';
  if (template.length > 200) return 'Use at most 200 characters';
  return null;
}

/// Expands [template] into a PNG file name. Unknown placeholders stay as typed.
String screenshotFileName(
  String template,
  DateTime date, {
  required int width,
  required int height,
}) {
  String pad(int value) => value.toString().padLeft(2, '0');
  final values = {
    'date': '${date.year}-${pad(date.month)}-${pad(date.day)}',
    'time': '${pad(date.hour)}-${pad(date.minute)}-${pad(date.second)}',
    'year': '${date.year}',
    'month': pad(date.month),
    'day': pad(date.day),
    'hour': pad(date.hour),
    'minute': pad(date.minute),
    'second': pad(date.second),
    'width': '$width',
    'height': '$height',
  };
  if (fileNameTemplateError(template) != null) {
    template = defaultFileNameTemplate;
  }
  var name = template
      .replaceAllMapped(
        RegExp(r'\{(\w+)\}'),
        (match) => values[match[1]] ?? match[0]!,
      )
      .replaceAll(RegExp(r'[\x00-\x1f]'), '')
      .trim();
  if (name.toLowerCase().endsWith('.png')) {
    name = name.substring(0, name.length - 4);
  }
  // A dot-only name would be a hidden file or a directory reference.
  if (RegExp(r'^\.*$').hasMatch(name)) name = 'Screenshot';
  return '$name.png';
}

/// Reads the saved template, falling back to the default when Core is absent.
Future<String> readFileNameTemplate() async {
  final preferences = AppPreferences('remya-screen-capture');
  try {
    final reply = await preferences.get(screenshotPreferencesKey);
    return parseScreenshotPreferences(reply['value']);
  } finally {
    await preferences.close();
  }
}

String parseScreenshotPreferences(Object? json) {
  if (json case {'fileName': final String template}
      when fileNameTemplateError(template) == null) {
    return template;
  }
  throw const FormatException(
    'Invalid screenshot preferences from Remy\'a Core.',
  );
}

Map<String, Object> screenshotPreferencesJson(String template) => {
  'fileName': template,
};
