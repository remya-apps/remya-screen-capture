#ifndef RUNNER_EGL_SUPPORT_H_
#define RUNNER_EGL_SUPPORT_H_

#include <gdk/gdk.h>

// Keeps libglvnd from loading the NVIDIA driver next to Mesa, unless the
// compositor itself renders on NVIDIA. An unused NVIDIA driver costs a resident
// process about 25 MiB. Call this before anything else uses EGL.
void load_compositor_egl_driver(GdkDisplay* display);

// Releases the engine's GL context from the calling thread. Realizing an FlView
// can leave it current here, and then the raster thread can never use it again.
void release_gl_context();

#endif  // RUNNER_EGL_SUPPORT_H_
