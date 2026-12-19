#include "egl_support.h"

#include <epoxy/egl.h>
#include <gdk/gdkwayland.h>
#include <sys/sysmacros.h>
#include <unistd.h>
#include <wayland-client.h>

#include <cstring>
#include <initializer_list>

#include "linux-dmabuf-client-protocol.h"

namespace {

constexpr char kVendorFiles[] = "__EGL_VENDOR_LIBRARY_FILENAMES";

// The kernel driver of the compositor's GPU, or null when it is unknown.
char* compositor_gpu_driver(GdkDisplay* display) {
  if (!GDK_IS_WAYLAND_DISPLAY(display)) return nullptr;
  auto* wayland = gdk_wayland_display_get_wl_display(display);
  auto* queue = wl_display_create_queue(wayland);
  if (queue == nullptr) return nullptr;
  auto* wrapper = wl_proxy_create_wrapper(wayland);
  if (wrapper == nullptr) {
    wl_event_queue_destroy(queue);
    return nullptr;
  }
  // A private queue keeps the roundtrips from dispatching GDK events.
  wl_proxy_set_queue(static_cast<wl_proxy*>(wrapper), queue);
  auto* registry = wl_display_get_registry(static_cast<wl_display*>(wrapper));
  wl_proxy_wrapper_destroy(wrapper);

  zwp_linux_dmabuf_v1* dmabuf = nullptr;
  const wl_registry_listener registry_listener = {
      [](void* data, wl_registry* registry, uint32_t name,
         const char* interface, uint32_t version) {
        if (version >= 4 &&
            g_str_equal(interface, zwp_linux_dmabuf_v1_interface.name)) {
          *static_cast<zwp_linux_dmabuf_v1**>(data) =
              static_cast<zwp_linux_dmabuf_v1*>(wl_registry_bind(
                  registry, name, &zwp_linux_dmabuf_v1_interface, 4));
        }
      },
      [](void*, wl_registry*, uint32_t) {},
  };
  wl_registry_add_listener(registry, &registry_listener, &dmabuf);
  wl_display_roundtrip_queue(wayland, queue);

  dev_t device = 0;
  if (dmabuf != nullptr) {
    using Feedback = zwp_linux_dmabuf_feedback_v1;
    const zwp_linux_dmabuf_feedback_v1_listener listener = {
        [](void*, Feedback*) {},
        [](void*, Feedback*, int32_t fd, uint32_t) { close(fd); },
        [](void* data, Feedback*, wl_array* device) {
          if (device->size == sizeof(dev_t)) {
            std::memcpy(data, device->data, sizeof(dev_t));
          }
        },
        [](void*, Feedback*) {},
        [](void*, Feedback*, wl_array*) {},
        [](void*, Feedback*, wl_array*) {},
        [](void*, Feedback*, uint32_t) {},
    };
    auto* feedback = zwp_linux_dmabuf_v1_get_default_feedback(dmabuf);
    zwp_linux_dmabuf_feedback_v1_add_listener(feedback, &listener, &device);
    wl_display_roundtrip_queue(wayland, queue);
    zwp_linux_dmabuf_feedback_v1_destroy(feedback);
    zwp_linux_dmabuf_v1_destroy(dmabuf);
  }
  wl_registry_destroy(registry);
  wl_event_queue_destroy(queue);
  if (device == 0) return nullptr;

  g_autofree char* link = g_strdup_printf("/sys/dev/char/%u:%u/device/driver",
                                          major(device), minor(device));
  g_autofree char* driver = g_file_read_link(link, nullptr);
  return driver == nullptr ? nullptr : g_path_get_basename(driver);
}

}  // namespace

void load_compositor_egl_driver(GdkDisplay* display) {
  if (g_getenv(kVendorFiles) || g_getenv("__EGL_VENDOR_LIBRARY_DIRS")) return;
  g_autofree char* driver = compositor_gpu_driver(display);
  if (driver == nullptr || g_str_has_prefix(driver, "nvidia")) return;
  for (const char* file : {"/etc/glvnd/egl_vendor.d/50_mesa.json",
                           "/usr/share/glvnd/egl_vendor.d/50_mesa.json"}) {
    if (!g_file_test(file, G_FILE_TEST_EXISTS)) continue;
    // libglvnd reads its vendors once, on the first query. Child processes must
    // not inherit the restriction.
    g_setenv(kVendorFiles, file, FALSE);
    eglQueryString(EGL_NO_DISPLAY, EGL_EXTENSIONS);
    g_unsetenv(kVendorFiles);
    return;
  }
}

void release_gl_context() {
  EGLDisplay display = eglGetCurrentDisplay();
  if (display != EGL_NO_DISPLAY) {
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  }
}
