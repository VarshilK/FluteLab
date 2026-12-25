import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Browsers allow this only straight after a tap or key press.
void enterFullScreen() {
  final page = web.document.documentElement;
  if (page == null || web.document.fullscreenElement != null) return;
  page.requestFullscreen().toDart.then((_) {}, onError: (_) {});
}

void exitFullScreen() {
  if (web.document.fullscreenElement == null) return;
  web.document.exitFullscreen().toDart.then((_) {}, onError: (_) {});
}
