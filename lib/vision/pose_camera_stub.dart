import 'package:flutter/widgets.dart';

import 'angles.dart';

const poseSupported = false;

class PoseCamera {
  Widget get view => const SizedBox.shrink();
  Future<void> start(void Function(PoseFrame) onFrame) async =>
      throw UnsupportedError('Body tracking is not available here.');
  void stop() {}
}
