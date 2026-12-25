import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../account/account.dart';
import '../account/sign_in_page.dart';
import '../app/full_screen.dart';
import '../app/widgets.dart';
import '../sheet/sheet_music.dart';
import 'sheet_player.dart';

class SheetMusicPage extends StatefulWidget {
  const SheetMusicPage({super.key});

  @override
  State<SheetMusicPage> createState() => _SheetMusicPageState();
}

class _SheetMusicPageState extends State<SheetMusicPage> {
  bool _busy = false;
  String? _error;

  Future<void> _upload() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await pickSheet();
      if (file == null || !mounted) return;
      final SheetDocument document;
      try {
        document = await openSheet(file.bytes);
      } catch (_) {
        if (mounted) setState(() => _error = 'This file could not be opened.');
        return;
      }
      final pages = document.pageCount;
      await document.dispose();
      if (!mounted) return;
      final piece = await showDialog<SheetPiece>(
        context: context,
        builder: (_) => PieceSetup(
          name: file.name.replaceFirst(
            RegExp(r'\.pdf$', caseSensitive: false),
            '',
          ),
          bytes: file.bytes,
          pages: pages,
        ),
      );
      if (piece == null || !mounted) return;
      var kept = piece;
      if (signedIn) {
        try {
          kept = await accounts.savePiece(piece);
        } on AccountException catch (e) {
          if (mounted) {
            setState(
              () => _error =
                  '${e.message} It stays on this device until the app closes.',
            );
          }
        }
      }
      if (!mounted) return;
      sheetLibrary.value = [...sheetLibrary.value, kept];
      _open(kept, fullScreen: false);
    } catch (_) {
      if (mounted) setState(() => _error = 'The file could not be read.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// [fullScreen] is false when the tap that allows it has already been used.
  void _open(SheetPiece piece, {bool fullScreen = true}) {
    if (fullScreen) enterFullScreen();
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => SheetPlayer(piece)));
  }

  Future<void> _remove(SheetPiece piece) async {
    setState(() => _error = null);
    if (piece.inAccount) {
      try {
        await accounts.deletePiece(piece);
      } on AccountException catch (e) {
        if (mounted) setState(() => _error = e.message);
        return;
      }
    }
    sheetLibrary.value = [
      for (final p in sheetLibrary.value)
        if (p != piece) p,
    ];
  }

  @override
  Widget build(BuildContext context) => ToolPage(
    title: 'Sheet Music',
    maxWidth: 640,
    children: [
      ValueListenableBuilder(
        valueListenable: sheetLibrary,
        builder: (context, pieces, _) => pieces.isEmpty
            ? const SizedBox.shrink()
            : Card(
                child: Column(
                  children: [
                    for (final (i, p) in pieces.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        title: Text(p.title),
                        onTap: () => _open(p),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(p.pages == 1 ? '1 page' : '${p.pages} pages'),
                            IconButton(
                              tooltip: 'Remove ${p.title}',
                              onPressed: () => _remove(p),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _busy ? null : _upload,
        icon: const Icon(Icons.upload_file),
        label: const Text('Upload PDF'),
      ),
      ErrorNote(_error),
      const SignInPrompt(
        'Sign in to keep your music on all your devices',
        padding: EdgeInsets.only(top: 8),
      ),
    ],
  );
}

/// The questions asked once for each upload.
class PieceSetup extends StatefulWidget {
  const PieceSetup({
    super.key,
    required this.name,
    required this.bytes,
    required this.pages,
  });

  final String name;
  final Uint8List bytes;
  final int pages;

  @override
  State<PieceSetup> createState() => _PieceSetupState();
}

class _PieceSetupState extends State<PieceSetup> {
  late final _title = TextEditingController(text: widget.name);
  final _measures = TextEditingController();
  bool? _auto;
  bool? _repeats;
  int _beats = 4;

  int get _measureCount => int.tryParse(_measures.text) ?? 0;

  bool get _ready =>
      _title.text.trim().isNotEmpty &&
      (_auto == false ||
          (_auto == true &&
              (_repeats == true || (_repeats == false && _measureCount > 0))));

  @override
  void dispose() {
    _title.dispose();
    _measures.dispose();
    super.dispose();
  }

  void _save() {
    enterFullScreen();
    Navigator.of(context).pop(
      SheetPiece(
        title: _title.text.trim(),
        bytes: widget.bytes,
        pages: widget.pages,
        autoFlip: _auto!,
        repeats: _repeats ?? false,
        beatsPerMeasure: _beats,
        measures: _auto! && _repeats == false ? _measureCount : 0,
      ),
    );
  }

  Widget _yesNo(bool? value, ValueChanged<bool?> onChanged) =>
      SegmentedButton<bool>(
        showSelectedIcon: false,
        emptySelectionAllowed: true,
        segments: const [
          ButtonSegment(value: false, label: Text('No')),
          ButtonSegment(value: true, label: Text('Yes')),
        ],
        selected: {?value},
        onSelectionChanged: (s) => onChanged(s.firstOrNull),
      );

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
    return AlertDialog(
      title: const Text('About this piece'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
                onChanged: (_) => setState(() {}),
              ),
              label('Do you want pages to flip automatically?'),
              _yesNo(_auto, (v) => setState(() => _auto = v)),
              if (_auto == true) ...[
                label('Does it have repeats, D.S., D.C. or a coda?'),
                _yesNo(_repeats, (v) => setState(() => _repeats = v)),
              ],
              if (_auto == true && _repeats == true) ...[
                const SizedBox(height: 12),
                const Text('No auto-flip available (yet)'),
              ],
              if (_auto == true && _repeats == false) ...[
                label('Beats per measure'),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (final n in [2, 3, 4, 5, 6])
                      ButtonSegment(value: n, label: Text('$n')),
                  ],
                  selected: {_beats},
                  onSelectionChanged: (s) => setState(() => _beats = s.first),
                ),
                label('Measures in the piece'),
                TextField(
                  controller: _measures,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'The number of the last measure',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _ready ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
