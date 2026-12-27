import 'package:remya_client/remya_client.dart';

import '../../l10n/l10n.dart';

const screenshotPreferencesKey = 'screenshot';
const defaultFileNameTemplate = 'Screenshot_{date}_{time}';

/// Placeholders a file name template may use, with their descriptions.
Map<String, String> get fileNameVariables => {
  '{date}': l10n.date20261207,
  '{time}': l10n.time143005,
  '{year}': l10n.year,
  '{month}': l10n.month0112,
  '{day}': l10n.day0131,
  '{hour}': l10n.hour0023,
  '{minute}': l10n.minute,
  '{second}': l10n.second,
  '{width}': l10n.widthInPixels,
  '{height}': l10n.heightInPixels,
};

/// Null when [template] can be saved, otherwise the reason it cannot.
String? fileNameTemplateError(String template) {
  if (template.trim().isEmpty) return l10n.enterAFileName;
  if (template.contains('/')) return l10n.fileNamesCannotContain;
  if (template.length > 200) return l10n.useAtMost200Characters;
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
