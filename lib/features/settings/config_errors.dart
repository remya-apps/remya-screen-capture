import 'dart:io';

import 'package:remya_client/remya_client.dart';

import '../screenshot/screenshot_name.dart';
import '../text_recognition/text_preferences.dart';
import 'startup_mode.dart';

const captureRepository = 'https://github.com/remyhuang03/remya-screen-capture';

/// Every setting in `linux/packaging/remya-screen-capture.json`.
const capturePreferenceKeys = [
  screenshotPreferencesKey,
  residentStartupKey,
  'recording',
  'color-picker',
  textPreferencesKey,
];

/// Saved settings that Remya Core rejects, one message each. Empty when Core is
/// unavailable, because that says nothing about the settings.
Future<List<String>> readConfigErrors(AppPreferences preferences) async {
  final errors = await Future.wait([
    for (final key in capturePreferenceKeys)
      preferences
          .get(key)
          .timeout(const Duration(seconds: 1))
          .then<String?>(
            (_) => null,
            onError: (Object error) => configError('$error'),
          ),
  ]);
  // A file that cannot be parsed fails every setting with the same message.
  return errors.nonNulls.toSet().toList();
}

/// The readable part of a Core [error], or null when it is not about a setting.
String? configError(String error) {
  // shortcut: matches the D-Bus error name in the text, like
  // describePreferenceError; use a typed check once remya_client exports one.
  final detail = RegExp(
    r'^top\.remya\.Core1\.(?:InvalidArgument|OperationFailed): (.+)$',
    dotAll: true,
  ).firstMatch(error)?[1];
  return detail
      ?.replaceFirstMapped(
        RegExp(r'^Invalid stored value for [a-z0-9-]+\.([a-z0-9-]+): '),
        (match) => '[${match[1]}] ',
      )
      .replaceFirst('InvalidArgument:', '')
      .trim();
}

/// Where Core keeps these settings, with the home directory shortened.
String captureConfigPath([Map<String, String>? environment]) {
  final env = environment ?? Platform.environment;
  final home = env['HOME'] ?? '';
  final xdg = env['XDG_CONFIG_HOME'] ?? '';
  final root = xdg.startsWith('/') ? xdg : '$home/.config';
  final path = '$root/remya/screen-capture/settings.toml';
  return home.isNotEmpty && path.startsWith('$home/')
      ? '~${path.substring(home.length)}'
      : path;
}
