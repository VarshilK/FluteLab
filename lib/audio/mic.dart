import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:record/record.dart';

const micSampleRate = 44100;

/// Raw 16-bit mono audio. It stays in memory on this device and is never saved
/// or sent.
abstract class Mic {
  Future<void> start(
    void Function(Uint8List) onData,
    void Function() onInterrupted,
  );
  Future<void> stop();
}

class MicDenied implements Exception {}

/// Replaced in tests.
Mic Function() createMic = RecorderMic.new;

class RecorderMic implements Mic {
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _data;
  StreamSubscription<RecordState>? _state;

  @override
  Future<void> start(
    void Function(Uint8List) onData,
    void Function() onInterrupted,
  ) async {
    if (!await _recorder.hasPermission()) throw MicDenied();
    // Voice processing would bend pitch and loudness, so all of it is off.
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: micSampleRate,
        numChannels: 1,
      ),
    );
    _state = _recorder.onStateChanged().listen((s) {
      if (s == RecordState.pause) onInterrupted();
    });
    _data = stream.listen(onData, onError: (_) => onInterrupted());
  }

  @override
  Future<void> stop() async {
    await _state?.cancel();
    await _data?.cancel();
    await _recorder.dispose();
  }
}

/// Runs the microphone for one tool and turns it off when the tool closes or
/// the app goes to the background.
class MicSession extends ChangeNotifier {
  MicSession({this.onStopped}) {
    _lifecycle = AppLifecycleListener(onHide: stop);
  }

  final VoidCallback? onStopped;
  late final AppLifecycleListener _lifecycle;
  Mic? _mic;
  bool _disposed = false;
  String? error;

  bool get active => _mic != null;

  /// Returns true once the microphone is running.
  Future<bool> start(void Function(Uint8List) onData) async {
    if (active) return false;
    error = null;
    final mic = _mic = createMic();
    notifyListeners();
    try {
      await mic.start(
        (bytes) {
          if (identical(_mic, mic)) onData(bytes);
        },
        () {
          if (!identical(_mic, mic)) return;
          error = 'The microphone was interrupted. Start again when ready.';
          stop();
        },
      );
    } catch (e) {
      if (identical(_mic, mic)) {
        _mic = null;
        error = e is MicDenied || '$e'.contains('NotAllowed')
            ? 'FluteLab needs the microphone for this. '
                  'Allow it in your browser or phone settings, then try again.'
            : 'The microphone could not start. Check that one is connected.';
        if (!_disposed) notifyListeners();
      }
      await _release(mic);
      return false;
    }
    // Stopped or closed while permission was being asked for.
    if (!identical(_mic, mic)) {
      await _release(mic);
      return false;
    }
    return true;
  }

  void stop() {
    final mic = _mic;
    if (mic == null) return;
    _mic = null;
    _release(mic);
    if (_disposed) return;
    onStopped?.call();
    notifyListeners();
  }

  static Future<void> _release(Mic mic) async {
    try {
      await mic.stop();
    } catch (_) {
      // Already gone, for example an unplugged microphone.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    _lifecycle.dispose();
    super.dispose();
  }
}
