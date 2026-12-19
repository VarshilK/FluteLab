// Body tracking runs in the browser. Phone apps do not have it yet.
export 'pose_camera_stub.dart'
    if (dart.library.js_interop) 'pose_camera_web.dart';
