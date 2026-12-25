import 'package:flutter/material.dart';

import '../app/widgets.dart';
import 'account.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _create = false;
  bool _hidden = true;
  bool _busy = false;
  String? _error;
  String? _info;

  static final _usernamePattern = RegExp(r'^[A-Za-z0-9_.-]{3,30}$');

  @override
  void initState() {
    super.initState();
    accounts.user.addListener(_closeWhenSignedIn);
  }

  @override
  void dispose() {
    accounts.user.removeListener(_closeWhenSignedIn);
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _closeWhenSignedIn() {
    if (signedIn && mounted) Navigator.of(context).maybePop();
  }

  String? _problem() {
    final email = _email.text.trim();
    if (_create && !_usernamePattern.hasMatch(_username.text.trim())) {
      return 'Usernames are 3 to 30 letters, numbers, dots, dashes or '
          'underscores.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter your email address.';
    }
    if (_create && _password.text.length < 8) {
      return 'Passwords need at least 8 characters.';
    }
    if (_password.text.isEmpty) return 'Enter your password.';
    return null;
  }

  Future<void> _attempt(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final info = await action();
      if (mounted) setState(() => _info = info);
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    final problem = _problem();
    if (problem != null) {
      setState(() {
        _error = problem;
        _info = null;
      });
      return;
    }
    final email = _email.text.trim();
    _attempt(() async {
      if (!_create) {
        await accounts.signIn(email: email, password: _password.text);
        return null;
      }
      final ready = await accounts.createAccount(
        username: _username.text.trim(),
        email: email,
        password: _password.text,
      );
      return ready ? null : 'Check your email to confirm your account.';
    });
  }

  void _reset() {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    _attempt(() async {
      await accounts.sendPasswordReset(email);
      return 'If there is an account for $email, a reset link is on its way.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ToolPage(
      title: _create ? 'Create account' : 'Sign in',
      maxWidth: 440,
      children: [
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _attempt(() async {
                  await accounts.signInWithGoogle();
                  return null;
                }),
          child: const Text('Continue with Google'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'or',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Sign in')),
            ButtonSegment(value: true, label: Text('Create account')),
          ],
          selected: {_create},
          onSelectionChanged: (s) => setState(() {
            _create = s.first;
            _error = null;
            _info = null;
          }),
        ),
        const SizedBox(height: 20),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_create) ...[
                TextField(
                  controller: _username,
                  autofillHints: const [AutofillHints.newUsername],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Username'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _hidden,
                autofillHints: [
                  _create ? AutofillHints.newPassword : AutofillHints.password,
                ],
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _hidden = !_hidden),
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_create ? 'Create account' : 'Sign in'),
        ),
        if (!_create)
          Align(
            child: TextButton(
              onPressed: _busy ? null : _reset,
              child: const Text('Forgot password?'),
            ),
          ),
        ErrorNote(_error),
        if (_info case final info?)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Semantics(liveRegion: true, child: Text(info)),
          ),
      ],
    );
  }
}

/// A link to sign in, shown while accounts are set up and nobody is signed in.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt(
    this.text, {
    super.key,
    this.padding = EdgeInsets.zero,
    this.closeFirst = false,
  });

  final String text;
  final EdgeInsetsGeometry padding;

  /// Closes the sheet or dialog the prompt is in before opening sign-in.
  final bool closeFirst;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: accounts.user,
    builder: (context, user, _) => !accounts.connected || user != null
        ? const SizedBox.shrink()
        : Padding(
            padding: padding,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  final navigator = Navigator.of(context);
                  if (closeFirst) navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(builder: (_) => const SignInPage()),
                  );
                },
                icon: const Icon(Icons.account_circle_outlined),
                label: Text(text),
              ),
            ),
          ),
  );
}
