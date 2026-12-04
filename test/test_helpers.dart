import 'package:remya_screen_capture/features/screenshot/capture_geometry.dart';

CaptureMonitor testCaptureMonitor({
  int id = 1,
  String name = 'DP-1',
  bool focused = true,
  int x = 0,
  int y = 0,
  int width = 1440,
  int height = 1050,
  double scale = 1.5,
  int transform = 0,
  int activeWorkspaceId = 1,
}) => CaptureMonitor({
  'id': id,
  'name': name,
  'focused': focused,
  'x': x,
  'y': y,
  'width': width,
  'height': height,
  'scale': scale,
  'transform': transform,
  'activeWorkspace': {'id': activeWorkspaceId},
  'specialWorkspace': <String, Object>{},
});
