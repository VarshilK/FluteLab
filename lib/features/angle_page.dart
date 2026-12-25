import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/widgets.dart';
import '../vision/angles.dart';
import '../vision/pose_camera.dart';

class AnglePage extends StatefulWidget {
  const AnglePage({super.key});

  @override
  State<AnglePage> createState() => _AnglePageState();
}

class _AnglePageState extends State<AnglePage> {
  final _camera = PoseCamera();
  late final AppLifecycleListener _lifecycle;
  AngleJudge _judge = AngleJudge();
  int _take = 0;
  bool _running = false;
  bool _loading = false;
  double _shown = 0;
  String _hint =
      'Face the camera with your head, shoulders and whole flute in '
      'view.';
  String? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _stop);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_running) _camera.stop();
    super.dispose();
  }

  Future<void> _start() async {
    final take = ++_take;
    setState(() {
      _judge = AngleJudge();
      _running = _loading = true;
      _error = null;
      _shown = 0;
    });
    try {
      await _camera.start((frame) {
        if (!mounted || take != _take) return;
        _judge.add(measureAngles(frame));
        if (frame.time - _shown < 0.4) return;
        setState(() {
          _shown = frame.time;
          _hint = _judge.hint;
        });
      });
      if (mounted && take == _take) setState(() => _loading = false);
    } catch (e) {
      if (!mounted || take != _take) return;
      setState(() {
        _running = _loading = false;
        _error = '$e'.contains('NotAllowed')
            ? '${settings.studioName} needs the camera for this. '
                  'Allow it in your browser settings, then try again.'
            : 'Angle Check could not start. Check your camera and internet '
                  'connection.';
      });
    }
  }

  void _stop() {
    if (!_running) return;
    _take++;
    _camera.stop();
    setState(() => _running = _loading = false);
  }

  String _degrees(double? v) => v == null ? '--' : '${v.abs().round()}°';

  String _side(double? v) => v == null || v.abs() < 1
      ? ''
      : v > 0
      ? ', right lower'
      : ', left lower';

  Widget _picture() => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF0A0C16)),
        _camera.view,
        if (!_running)
          const Icon(
            Icons.videocam_outlined,
            size: 56,
            color: Color(0xFFABB4CF),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final flute = _judge.flute;
    return ToolPage(
      title: 'Angle Check',
      fill: true,
      maxWidth: double.infinity,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            // Scrolls in a tiny window, so the button always has room.
            Flexible(child: SingleChildScrollView(child: ErrorNote(_error))),
            const SizedBox(height: 12),
          ],
          StartButton(running: _running, onPressed: _running ? _stop : _start),
        ],
      ),
      children: [
        Expanded(
          child: Stack(
            children: [
              // The least height, so a tiny window scrolls instead of
              // losing the picture.
              const SizedBox(height: 100, width: double.infinity),
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, box) => Center(
                    child: SizedBox(
                      width: math.min(box.maxWidth, box.maxHeight * 16 / 9),
                      height: box.maxHeight,
                      child: _picture(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Panel(
              child: Column(
                children: [
                  Text(
                    _loading ? 'Loading body tracking' : _hint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stat(
                          'Head tilt${_side(_judge.head)}',
                          _degrees(_judge.head),
                        ),
                      ),
                      Expanded(
                        child: Stat(
                          'Shoulders${_side(_judge.shoulders)}',
                          _degrees(_judge.shoulders),
                        ),
                      ),
                      Expanded(
                        child: Stat(
                          'Flute${flute == null || flute.abs() < 1
                              ? ''
                              : flute > 0
                              ? ', foot lower'
                              : ', foot higher'}',
                          _degrees(flute),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Video is stored only on this device',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
