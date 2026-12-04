#include "my_application.h"

#include <cstdio>
#include <fcntl.h>
#include <gmodule.h>
#ifdef __GLIBC__
#include <malloc.h>
#endif
#include <unistd.h>

#include "capture_command.h"
#include "capture_windows.h"

// The Dart lock uses fcntl too; locks are shared by threads in this process.
static void prefetch_cold_capture() {
  const char* runtime = g_getenv("XDG_RUNTIME_DIR");
  if (runtime == nullptr || !g_path_is_absolute(runtime)) return;
  g_autofree char* path = g_build_filename(runtime, APPLICATION_ID ".lock", nullptr);
  const int lock = open(path, O_WRONLY | O_CREAT | O_CLOEXEC, 0600);
  if (lock < 0) return;
  struct flock region = {};
  region.l_type = F_WRLCK;
  region.l_whence = SEEK_SET;
  if (fcntl(lock, F_SETLK, &region) < 0) {
    close(lock);
    return;
  }
  // Keep the descriptor open until process exit or Dart releases its lock.
  prefetch_capture_snapshot();
}

void prefetch_capture_snapshot() {
  using Prefetch = void (*)();
  static const auto prefetch = []() -> Prefetch {
    g_autofree char* executable = g_file_read_link("/proc/self/exe", nullptr);
    if (executable == nullptr) return nullptr;
    g_autofree char* directory = g_path_get_dirname(executable);
    g_autofree char* library =
        g_build_filename(directory, "lib", "libremya_capture.so", nullptr);
    auto* module = g_module_open(library, G_MODULE_BIND_LAZY);
    gpointer symbol = nullptr;
    if (module == nullptr) return nullptr;
    if (!g_module_symbol(module, "remya_prefetch_capture", &symbol)) {
      g_module_close(module);
      return nullptr;
    }
    g_module_make_resident(module);
    g_module_close(module);
    return reinterpret_cast<Prefetch>(symbol);
  }();
  if (prefetch != nullptr) prefetch();
}

int main(int argc, char** argv) {
#ifdef __GLIBC__
  mallopt(M_ARENA_MAX, 4);
  mallopt(M_MMAP_THRESHOLD, 128 * 1024);
  mallopt(M_TRIM_THRESHOLD, 128 * 1024);
#endif
  gboolean background = FALSE;
  gboolean settings = FALSE;
  g_auto(GStrv) rest = nullptr;
  const GOptionEntry entries[] = {
      {"settings", 0, G_OPTION_FLAG_NONE, G_OPTION_ARG_NONE, &settings,
       "Open the settings window, at PAGE if given", nullptr},
      {"background", 0, G_OPTION_FLAG_NONE, G_OPTION_ARG_NONE, &background,
       "Run the resident capture service", nullptr},
      {G_OPTION_REMAINING, 0, G_OPTION_FLAG_NONE, G_OPTION_ARG_STRING_ARRAY,
       &rest, nullptr, nullptr},
      {}};
  g_autoptr(GOptionContext) context =
      g_option_context_new("[COMMAND] | --settings [PAGE]");
  g_option_context_set_summary(context, kCommandSummary);
  g_option_context_add_main_entries(context, entries, nullptr);
  g_autoptr(GError) error = nullptr;
  if (!g_option_context_parse(context, &argc, &argv, &error)) {
    fprintf(stderr, "%s\n", error->message);
    return 64;
  }
  const guint count = rest == nullptr ? 0 : g_strv_length(rest);
  // Remya Core opens settings with `--settings [PAGE]`, so it stays a flag.
  const char* command = settings ? "settings" : count == 0 ? "region" : rest[0];
  if ((background && (settings || count > 0)) || count > 1 ||
      (!settings && !is_capture_command(command))) {
    g_autofree char* help = g_option_context_get_help(context, TRUE, nullptr);
    fprintf(stderr, "%s", help);
    return 64;
  }
  if (!settings && !background) {
    if (forward_resident_capture(command)) return 0;
    if (!g_str_equal(command, "screen") && !g_str_equal(command, "record")) {
      prefetch_cold_capture();
    }
  }
  // Dart receives the normalized command: [--background] or COMMAND [PAGE].
  g_autoptr(GPtrArray) arguments = g_ptr_array_new();
  g_ptr_array_add(arguments, argv[0]);
  if (background) {
    g_ptr_array_add(arguments, const_cast<char*>("--background"));
  } else {
    g_ptr_array_add(arguments, const_cast<char*>(command));
    if (settings && count == 1) g_ptr_array_add(arguments, rest[0]);
  }
  g_ptr_array_add(arguments, nullptr);
  g_autoptr(MyApplication) app = my_application_new(background);
  return g_application_run(G_APPLICATION(app),
                           static_cast<int>(arguments->len) - 1,
                           reinterpret_cast<char**>(arguments->pdata));
}
