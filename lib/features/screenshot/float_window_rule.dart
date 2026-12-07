import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../process_command.dart';

/// Makes Hyprland map one of our windows as a centered float.
///
/// Register it right before showing the window so it never tiles first. Sizes
/// are Lua expressions in logical pixels that may read `scale` (the target
/// monitor's); the result is capped to 90% of that monitor. Without [output],
/// the focused monitor is used, where Hyprland opens new windows.
///
/// The named rule lives only in the running compositor: registering it again
/// replaces it, and a config reload drops it without touching user files.
Future<void> registerFloatRule({
  required String title,
  required String width,
  required String height,
  String? output,
}) async {
  final monitor = output == null
      ? 'hl.get_active_monitor()'
      : 'hl.get_monitor(${jsonEncode(output)}) or hl.get_active_monitor()';
  final script =
      '''
local m = $monitor
local scale = m.scale
local w = math.floor(math.min($width, m.width / scale * 0.9))
local h = math.floor(math.min($height, m.height / scale * 0.9))
hl.window_rule({
  name = ${jsonEncode('remya-screen-capture/$title')},
  match = {
    class = "^top\\\\.remya\\\\.screen_capture(\\\\.Resident)?\$",
    initial_title = ${jsonEncode('^${RegExp.escape(title)}\$')},
  },
  float = true,
  monitor = m.name,
  size = w .. " " .. h,
  center = true,
})
return "ok"
''';
  try {
    final result = await runCommand('hyprctl', [
      'repl',
      script,
    ], timeout: const Duration(milliseconds: 500));
    if (result.stdout.toString().trim() != 'ok') {
      debugPrint('Could not register the $title window rule.');
    }
  } catch (error) {
    debugPrint('Registering the $title window rule: $error');
  }
}
