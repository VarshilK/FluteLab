import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'angles.dart';

const poseSupported = true;

/// Defined in web/pose.js.
@JS('flutelabPose')
external _PoseScript get _script;

extension type _PoseScript(JSObject _) implements JSObject {
  external JSPromise<JSAny?> start(web.HTMLElement host, JSFunction onFrame);
  external void stop();
}

/// Camera preview with body tracking. Frames never leave the browser; only the
/// body points reach the app.
class PoseCamera {
  static final Completer<web.HTMLElement> _host = Completer();
  static web.HTMLElement? _element;
  static bool _registered = false;

  PoseCamera() {
    if (_registered) return;
    _registered = true;
    ui_web.platformViewRegistry.registerViewFactory('pose-camera', (int id) {
      final element = _element ??= web.HTMLDivElement()
        ..style.width = '100%'
        ..style.height = '100%';
      if (!_host.isCompleted) _host.complete(element);
      return element;
    });
  }

  Widget get view => const HtmlElementView(viewType: 'pose-camera');

  Future<void> start(void Function(PoseFrame) onFrame) async {
    final host = await _host.future;
    void receive(JSFloat32Array data, double seconds) {
      final v = data.toDart;
      final n = v.length ~/ 3;
      onFrame(
        PoseFrame(
          seconds,
          [for (var i = 0; i < n; i++) v[i * 3]],
          [for (var i = 0; i < n; i++) v[i * 3 + 1]],
          [for (var i = 0; i < n; i++) v[i * 3 + 2]],
        ),
      );
    }

    await _script.start(host, receive.toJS).toDart;
  }

  void stop() => _script.stop();
}
