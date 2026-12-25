import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sheet/sheet_music.dart';
import 'account.dart';

/// Phones come back from Google sign-in through this link. It is registered
/// in AndroidManifest.xml and Info.plist, and must be listed in Supabase
/// under Authentication, URL Configuration.
const mobileRedirect = 'soundworksstudio://login-callback';

const _bucket = 'sheet-music';

class SupabaseAccounts implements AccountService {
  SupabaseAccounts() {
    _show(_auth.currentUser);
    _auth.onAuthStateChange.listen(
      (state) => _show(state.session?.user),
      onError: (_) {},
    );
  }

  static Future<void> start() async {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    accounts = SupabaseAccounts();
  }

  final _user = ValueNotifier<AccountUser?>(null);

  SupabaseClient get _client => Supabase.instance.client;
  GoTrueClient get _auth => _client.auth;

  @override
  ValueListenable<AccountUser?> get user => _user;

  @override
  bool get connected => true;

  @override
  String? get accessToken => _auth.currentSession?.accessToken;

  void _show(User? u) {
    if (u?.id == _user.value?.id) return;
    final data = u?.userMetadata ?? const {};
    _user.value = u == null
        ? null
        : AccountUser(
            id: u.id,
            email: u.email,
            name:
                (data['username'] ?? data['full_name'] ?? data['name'])
                    as String?,
          );
  }

  String get _id {
    final id = _auth.currentUser?.id;
    if (id == null) throw const AccountException('Sign in first.');
    return id;
  }

  /// The page the web app is served from, such as
  /// https://varshilk.github.io/Soundworks-Studio/.
  String get _redirect =>
      kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : mobileRedirect;

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AccountException {
      rethrow;
    } on AuthException catch (e) {
      debugPrint('Auth: ${e.code} ${e.message}');
      throw AccountException(_authMessage(e));
    } on PostgrestException catch (e) {
      debugPrint('Database: ${e.code} ${e.message}');
      throw const AccountException(
        'Your account could not be reached. Try again.',
      );
    } on StorageException catch (e) {
      debugPrint('Storage: ${e.statusCode} ${e.message}');
      throw const AccountException(
        'The file could not be saved to your account. Try again.',
      );
    } catch (e) {
      debugPrint('Account: $e');
      throw const AccountException('Check your connection and try again.');
    }
  }

  static String _authMessage(AuthException e) => switch (e.code) {
    'invalid_credentials' => 'Wrong email or password.',
    'user_already_exists' ||
    'email_exists' => 'An account with this email already exists.',
    'weak_password' => 'Choose a longer password.',
    'email_not_confirmed' => 'Confirm your email first. Check your inbox.',
    'over_email_send_rate_limit' ||
    'over_request_rate_limit' => 'Too many tries. Wait a few minutes.',
    'validation_failed' ||
    'email_address_invalid' => 'Check the email address.',
    _ => 'Sign-in did not work. Try again.',
  };

  @override
  Future<void> signInWithGoogle() => _run(() async {
    await _auth.signInWithOAuth(OAuthProvider.google, redirectTo: _redirect);
  });

  @override
  Future<bool> createAccount({
    required String username,
    required String email,
    required String password,
  }) => _run(() async {
    final taken = await _client.rpc<bool>(
      'username_taken',
      params: {'name': username},
    );
    if (taken) throw const AccountException('That username is taken.');
    final result = await _auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
      emailRedirectTo: _redirect,
    );
    return result.session != null;
  });

  @override
  Future<void> signIn({required String email, required String password}) =>
      _run(() => _auth.signInWithPassword(email: email, password: password));

  @override
  Future<void> sendPasswordReset(String email) =>
      _run(() => _auth.resetPasswordForEmail(email, redirectTo: _redirect));

  @override
  Future<void> signOut() => _run(() => _auth.signOut());

  @override
  Future<String?> loadInstrument() => _run(() async {
    final row = await _client
        .from('profiles')
        .select('instrument')
        .eq('id', _id)
        .maybeSingle();
    return row?['instrument'] as String?;
  });

  @override
  Future<void> saveInstrument(String instrument) => _run(() async {
    await _client.from('profiles').upsert({
      'id': _id,
      'instrument': instrument,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  });

  @override
  Future<List<SavedChat>> loadChats() => _run(() async {
    final rows = await _client
        .from('coach_chats')
        .select('id, title, messages, updated_at')
        .order('updated_at', ascending: false)
        .limit(50);
    return [for (final r in rows) SavedChat.fromJson(r)];
  });

  @override
  Future<void> saveChat(SavedChat chat) => _run(() async {
    await _client.from('coach_chats').upsert({
      ...chat.toJson(),
      'user_id': _id,
    });
  });

  @override
  Future<void> deleteChat(String id) => _run(() async {
    await _client.from('coach_chats').delete().eq('id', id);
  });

  @override
  Future<List<SheetPiece>> loadPieces() => _run(() async {
    final rows = await _client
        .from('pieces')
        .select()
        .order('created_at', ascending: true);
    return [
      for (final r in rows)
        SheetPiece(
          id: r['id'] as String,
          storagePath: r['storage_path'] as String,
          title: r['title'] as String,
          pages: r['pages'] as int,
          autoFlip: r['auto_flip'] as bool,
          repeats: r['has_repeats'] as bool,
          beatsPerMeasure: r['beats_per_measure'] as int,
          measures: r['measures'] as int,
          bpm: r['bpm'] as int,
        )..lastPage = r['last_page'] as int,
    ];
  });

  @override
  Future<SheetPiece> savePiece(SheetPiece piece) => _run(() async {
    final user = _id;
    final id = newId();
    final path = '$user/$id.pdf';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          piece.bytes!,
          fileOptions: const FileOptions(contentType: 'application/pdf'),
        );
    try {
      await _client.from('pieces').insert({
        'id': id,
        'user_id': user,
        'title': piece.title,
        'storage_path': path,
        'pages': piece.pages,
        'auto_flip': piece.autoFlip,
        'has_repeats': piece.repeats,
        'beats_per_measure': piece.beatsPerMeasure,
        'measures': piece.measures,
        'bpm': piece.bpm,
        'last_page': piece.lastPage,
      });
    } catch (_) {
      try {
        await _client.storage.from(_bucket).remove([path]);
      } catch (_) {}
      rethrow;
    }
    return piece.saved(id: id, storagePath: path);
  });

  @override
  Future<void> updatePiece(SheetPiece piece) => _run(() async {
    await _client
        .from('pieces')
        .update({
          'bpm': piece.bpm,
          'last_page': piece.lastPage,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', piece.id!);
  });

  @override
  Future<void> deletePiece(SheetPiece piece) => _run(() async {
    await _client.from('pieces').delete().eq('id', piece.id!);
    await _client.storage.from(_bucket).remove([piece.storagePath!]);
  });

  @override
  Future<Uint8List> downloadPiece(SheetPiece piece) =>
      _run(() => _client.storage.from(_bucket).download(piece.storagePath!));
}
