import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../account/account.dart';
import '../app/full_screen.dart';
import '../sheet/sheet_music.dart';

class SheetPlayer extends StatefulWidget {
  const SheetPlayer(this.piece, {super.key});

  final SheetPiece piece;

  @override
  State<SheetPlayer> createState() => _SheetPlayerState();
}

class _SheetPlayerState extends State<SheetPlayer>
    with TickerProviderStateMixin {
  SheetPiece get _piece => widget.piece;
  SheetDocument? _document;
  String? _error;

  late int _page = _piece.lastPage.clamp(0, _piece.pages - 1);
  late bool _auto = _piece.canAutoFlip;
  bool _playing = false;
  bool _arrow = false;
  bool _controls = true;
  Timer? _hide;

  late final Ticker _ticker;
  Duration _now = Duration.zero;
  Duration _pageStart = Duration.zero;

  /// Seconds already spent on the page when playing was paused.
  double _pausedAt = 0;

  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  int get _last => _piece.pages - 1;

  double get _onPage =>
      _playing ? (_now - _pageStart).inMicroseconds / 1e6 : _pausedAt;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WakelockPlus.enable().catchError((_) {});
    enterFullScreen();
    _piece
        .load()
        .then(openSheet)
        .then(
          (document) {
            if (mounted) {
              setState(() => _document = document);
            } else {
              document.dispose();
            }
          },
          onError: (_) {
            if (mounted) {
              setState(() => _error = 'This file could not be opened.');
            }
          },
        );
  }

  @override
  void dispose() {
    _piece.lastPage = _page;
    if (_piece.inAccount) accounts.updatePiece(_piece).catchError((_) {});
    _hide?.cancel();
    _ticker.dispose();
    _flash.dispose();
    _document?.dispose();
    WakelockPlus.disable().catchError((_) {});
    exitFullScreen();
    super.dispose();
  }

  void _tick(Duration now) {
    _now = now;
    if (!_playing || !_auto) return;
    final length = _piece.secondsPerPage;
    if (_onPage >= length) {
      if (_page < _last) {
        _pageStart += Duration(microseconds: (length * 1e6).round());
        setState(() => _page++);
      } else {
        _pause();
      }
    }
    final arrow = _page < _last && length - _onPage <= _piece.warningSeconds;
    if (arrow != _arrow) {
      setState(() => _arrow = arrow);
      arrow ? _flash.repeat(reverse: true) : _flash.stop();
    }
  }

  void _restartPage() {
    _pausedAt = 0;
    _pageStart = _now;
    _setArrow(false);
  }

  void _setArrow(bool on) {
    _arrow = on;
    if (!on) _flash.stop();
  }

  void _go(int delta) {
    final page = (_page + delta).clamp(0, _last);
    if (page == _page) return;
    setState(() {
      _page = page;
      _restartPage();
    });
  }

  void _play() {
    _now = Duration.zero;
    _pageStart = -Duration(microseconds: (_pausedAt * 1e6).round());
    _ticker.start();
    setState(() => _playing = true);
    _hideSoon();
  }

  void _pause() {
    _pausedAt = _onPage;
    _ticker.stop();
    _hide?.cancel();
    setState(() {
      _playing = false;
      _controls = true;
      _setArrow(false);
    });
  }

  void _setBpm(int bpm) {
    final share = _onPage / _piece.secondsPerPage;
    setState(
      () => _piece.bpm = bpm.clamp(SheetPiece.minBpm, SheetPiece.maxBpm),
    );
    final at = share * _piece.secondsPerPage;
    _pausedAt = at;
    _pageStart = _now - Duration(microseconds: (at * 1e6).round());
  }

  void _setAuto(bool on) {
    if (!on && _playing) _pause();
    setState(() {
      _auto = on;
      _setArrow(false);
    });
  }

  void _hideSoon() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && _playing) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls && _playing) _hideSoon();
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.arrowDown) {
      _go(1);
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.arrowUp) {
      _go(-1);
    } else if (key == LogicalKeyboardKey.space && _auto) {
      _playing ? _pause() : _play();
    } else if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final document = _document;
    return Scaffold(
      backgroundColor: dark ? Colors.black : const Color(0xFFE5E7EB),
      body: Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: Stack(
          children: [
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) {
                    final x = d.localPosition.dx / box.maxWidth;
                    x < 0.3
                        ? _go(-1)
                        : x > 0.7
                        ? _go(1)
                        : _toggleControls();
                  },
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v < -200) _go(1);
                    if (v > 200) _go(-1);
                  },
                  child: Center(
                    child: _error != null
                        ? Text(_error!, style: TextStyle(color: colors.error))
                        : document == null
                        ? const CircularProgressIndicator()
                        : Semantics(
                            label: 'Page ${_page + 1} of ${_piece.pages}',
                            child: document.page(_page),
                          ),
                  ),
                ),
              ),
            ),
            if (_arrow)
              Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Center(
                    child: FadeTransition(
                      opacity: Tween(begin: 0.2, end: 0.7).animate(_flash),
                      child: Semantics(
                        label: 'Page flips soon',
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_forward,
                            size: 44,
                            color: colors.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_controls) ...[
              Positioned(top: 0, left: 0, right: 0, child: _topBar(colors)),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _bottomBar(colors),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bar(ColorScheme colors, Widget child, {required bool top}) =>
      Material(
        color: colors.surface.withValues(alpha: 0.95),
        child: SafeArea(
          top: top,
          bottom: !top,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: child,
          ),
        ),
      );

  Widget _topBar(ColorScheme colors) => _bar(
    colors,
    top: true,
    Row(
      children: [
        IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            _piece.title,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('${_page + 1} / ${_piece.pages}'),
        ),
      ],
    ),
  );

  Widget _bottomBar(ColorScheme colors) {
    final pages = [
      IconButton(
        tooltip: 'Previous page',
        onPressed: _page > 0 ? () => _go(-1) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      IconButton(
        tooltip: 'Next page',
        onPressed: _page < _last ? () => _go(1) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ];
    if (!_piece.canAutoFlip) {
      return _bar(
        colors,
        top: false,
        Row(mainAxisAlignment: MainAxisAlignment.center, children: pages),
      );
    }
    return _bar(
      colors,
      top: false,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Slower',
                onPressed: () => _setBpm(_piece.bpm - 2),
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 72,
                child: Text(
                  '${_piece.bpm} BPM',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Faster',
                onPressed: () => _setBpm(_piece.bpm + 2),
                icon: const Icon(Icons.add),
              ),
              const Spacer(),
              const Text('Auto flip'),
              const SizedBox(width: 8),
              Semantics(
                label: 'Auto flip',
                child: Switch(value: _auto, onChanged: _setAuto),
              ),
            ],
          ),
          Row(
            children: [
              ...pages,
              const Spacer(),
              FilledButton.icon(
                onPressed: _auto ? (_playing ? _pause : _play) : null,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_playing ? 'Pause' : 'Play'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
