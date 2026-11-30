# Screen Capture showcase

Run from the repository root with the FVM toolchain, the sibling Core checkout,
the Inter system font, and Xvfb installed.

```bash
fvm flutter pub get
fvm flutter build linux --debug --target showcase/render.dart
dbus-run-session -- xvfb-run -a env -u WAYLAND_DISPLAY GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 \
  build/linux/x64/debug/bundle/remya_screen_capture --settings
```

The Linux Flutter renderer uses the real region overlay and its selection model
to export `region-copy-edit.png` and `region-scan-qr.png`. The trail card and
its `https://example.com` QR code are sample content.

The other PNGs are existing documentation artwork for the annotation editor,
video editor, and color picker.
