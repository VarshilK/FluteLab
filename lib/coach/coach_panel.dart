import 'dart:async';

import 'package:flutter/material.dart';

import '../account/account.dart';
import '../account/chat_store.dart';
import '../account/sign_in_page.dart';
import 'coach.dart';

const _suggestions = [
  'How do I get a clearer low register?',
  'Give me a 15 minute warm-up',
  'How can I breathe better in long phrases?',
  'How do I start learning vibrato?',
];

class CoachPanel extends StatefulWidget {
  const CoachPanel({super.key});

  @override
  State<CoachPanel> createState() => _CoachPanelState();
}

class _CoachPanelState extends State<CoachPanel> {
  late final _chat = CoachChat(onAnswered: _save);
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _attach = false;
  Timer? _wake;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_toNewest);
    coachRest.addListener(_wakeAtEnd);
    _wakeAtEnd();
  }

  void _wakeAtEnd() {
    _wake?.cancel();
    final rest = coachRest.value;
    if (rest == null || !rest.active) return;
    _wake = Timer(rest.until.difference(DateTime.now()), () => setState(() {}));
  }

  @override
  void dispose() {
    _wake?.cancel();
    coachRest.removeListener(_wakeAtEnd);
    _chat.dispose();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _save(CoachChat chat) => chatStore
      .save(chat.toSaved())
      .catchError((Object e) => debugPrint('Chat not saved: $e'));

  Future<void> _showSaved() async {
    final chosen = await showModalBottomSheet<SavedChat>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _SavedChats(),
    );
    if (chosen != null && mounted) {
      _chat.open(chosen);
      _toNewest();
    }
  }

  void _toNewest() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  void _send() {
    if (_input.text.trim().isEmpty || _chat.answering || _chat.resting) {
      return;
    }
    _chat.send(_input.text, attachment: _attach ? lastPractice.value : null);
    _input.clear();
    setState(() => _attach = false);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: ListenableBuilder(
      listenable: Listenable.merge([_chat, lastPractice, coachRest]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          const Divider(height: 1),
          Expanded(
            child: _chat.messages.isEmpty ? _welcome(context) : _messages(),
          ),
          if (_chat.resting) ...[
            _notice(context, coachRest.value!.message),
            if (coachRest.value!.message.contains('Sign in'))
              const SignInPrompt(
                'Sign in for more questions',
                padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              ),
          ] else if (_chat.error case final error?)
            _problem(context, error),
          const Divider(height: 1),
          _composer(context),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, right: 8),
        child: Row(
          children: [
            Icon(Icons.chat_bubble_outline, color: colors.primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Ask Your Coach',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (_chat.connected)
              IconButton(
                tooltip: 'Saved chats',
                onPressed: _chat.answering ? null : _showSaved,
                icon: const Icon(Icons.history),
              ),
            if (_chat.messages.isNotEmpty)
              IconButton(
                tooltip: 'New chat',
                onPressed: _chat.clear,
                icon: const Icon(Icons.add_comment_outlined),
              )
            else if (!_chat.connected)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  'Coming soon',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _welcome(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          children: [
            Text(
              'What are you working on?',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            for (final question in _suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                    ),
                  ),
                  onPressed: _chat.resting ? null : () => _chat.send(question),
                  child: Text(question, textAlign: TextAlign.center),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _messages() => ListView.builder(
    controller: _scroll,
    padding: const EdgeInsets.all(20),
    itemCount: _chat.messages.length,
    itemBuilder: (context, i) => _Bubble(_chat.messages[i]),
  );

  Widget _notice(BuildContext context, String message) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _problem(BuildContext context, String error) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
        if (_chat.connected && _chat.canRetry)
          TextButton(onPressed: _chat.retry, child: const Text('Try again')),
      ],
    ),
  );

  Widget _composer(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final practice = lastPractice.value;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (practice != null && !_chat.resting)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilterChip(
                avatar: Icon(
                  _attach ? Icons.check : Icons.attach_file,
                  size: 18,
                  color: _attach ? colors.onPrimary : colors.onSurface,
                ),
                label: Text(practice.title),
                labelStyle: TextStyle(
                  color: _attach ? colors.onPrimary : colors.onSurface,
                ),
                tooltip: 'Attach your last scale result',
                selected: _attach,
                onSelected: (v) => setState(() => _attach = v),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  enabled: !_chat.resting,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: CoachChat.maxLength,
                  // Enter sends instead of adding a line.
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  // Keeps the box focused after Enter, for the next question.
                  onEditingComplete: _send,
                  buildCounter:
                      (
                        _, {
                        required currentLength,
                        required isFocused,
                        required maxLength,
                      }) => currentLength > 400
                      ? Text('$currentLength of $maxLength')
                      : null,
                  decoration: InputDecoration(
                    hintText: _chat.resting
                        ? 'Back tomorrow'
                        : 'Ask about your playing',
                    isDense: true,
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.outline),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ListenableBuilder(
                listenable: _input,
                builder: (context, _) => IconButton.filled(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  tooltip: _chat.answering ? 'Stop' : 'Send',
                  onPressed: _chat.answering
                      ? _chat.stop
                      : _input.text.trim().isEmpty || _chat.resting
                      ? null
                      : _send,
                  icon: Icon(_chat.answering ? Icons.stop : Icons.arrow_upward),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);

  final CoachMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mine = message.fromStudent;
    final color = mine ? colors.onPrimaryContainer : colors.onSurface;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: EdgeInsets.only(
          bottom: 12,
          left: mine ? 32 : 0,
          right: mine ? 0 : 32,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: mine ? colors.primaryContainer : null,
          border: mine ? null : Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.attachment case final result?)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Attached: ${result.title}',
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ),
            if (message.text.isEmpty)
              Text('Thinking', style: TextStyle(color: colors.onSurfaceVariant))
            else
              SelectableText(
                message.text,
                style: TextStyle(color: color, height: 1.4),
              ),
          ],
        ),
      ),
    );
  }
}

class _SavedChats extends StatefulWidget {
  const _SavedChats();

  @override
  State<_SavedChats> createState() => _SavedChatsState();
}

class _SavedChatsState extends State<_SavedChats> {
  final _store = chatStore;
  List<SavedChat>? _chats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _store.load().then(
      (chats) {
        if (mounted) setState(() => _chats = chats);
      },
      onError: (Object e) {
        if (mounted) {
          setState(() {
            _chats = const [];
            _error = e is AccountException
                ? e.message
                : 'Saved chats could not be loaded.';
          });
        }
      },
    );
  }

  Future<void> _delete(SavedChat chat) async {
    try {
      await _store.delete(chat.id);
      setState(() => _chats = [...?_chats]..remove(chat));
    } catch (e) {
      setState(
        () => _error = e is AccountException
            ? e.message
            : 'The chat could not be deleted.',
      );
    }
  }

  static String _when(DateTime t) {
    final local = t.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chats = _chats;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Saved chats',
                style: theme.textTheme.titleLarge!.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (chats == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (chats.isEmpty && _error == null)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: Text('No saved chats yet'),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final c in chats)
                      ListTile(
                        contentPadding: const EdgeInsets.only(
                          left: 24,
                          right: 8,
                        ),
                        title: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => Navigator.of(context).pop(c),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _when(c.updated),
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete chat',
                              onPressed: () => _delete(c),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SignInPrompt(
              'Sign in to keep chats on all your devices',
              padding: EdgeInsets.symmetric(horizontal: 12),
              closeFirst: true,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
