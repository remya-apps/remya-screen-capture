#ifndef REMYA_CAPTURE_COMMAND_H_
#define REMYA_CAPTURE_COMMAND_H_

#include <glib.h>

// Capture subcommands; names match CaptureEntrypoint in lib/main.dart.
inline constexpr const char* kCaptureCommands[] = {
    "region", "window", "text", "qr", "screen", "color", "ruler", "record"};

inline bool is_capture_command(const char* name) {
  for (const char* command : kCaptureCommands) {
    if (g_strcmp0(command, name) == 0) return true;
  }
  return false;
}

inline constexpr char kCommandSummary[] =
    "Commands:\n"
    "  region  Select a region to capture (default)\n"
    "  window  Select a window to capture\n"
    "  text    Select a region and copy its text\n"
    "  qr      Select a region and scan its QR codes\n"
    "  screen  Capture the screen under the pointer\n"
    "  color   Pick a color from the screen\n"
    "  ruler   Measure elements on the screen\n"
    "  record  Record the screen";

#endif
