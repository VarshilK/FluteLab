import 'dart:math';

import 'package:flutter/foundation.dart';

import '../sheet/sheet_music.dart';

/// Set at build time with --dart-define. The publishable key is public by
/// design: Row Level Security in supabase/schema.sql protects the data.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const supabaseConfigured = supabaseUrl != '' && supabaseKey != '';

class AccountUser {
  const AccountUser({required this.id, this.email, this.name});

  final String id;
  final String? email;
  final String? name;

  String get label => name ?? email ?? 'Signed in';
}

class AccountException implements Exception {
  const AccountException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SavedChat {
  SavedChat({
    required this.id,
    required this.title,
    required this.messages,
    required this.updated,
  });

  factory SavedChat.fromJson(Map<String, dynamic> json) => SavedChat(
    id: json['id'] as String,
    title: json['title'] as String,
    messages: [
      for (final m in json['messages'] as List) Map<String, dynamic>.from(m),
    ],
    updated: DateTime.parse(json['updated_at'] as String),
  );

  final String id;
  final String title;

  /// Same shape as the coach server's messages:
  /// {role: student | coach, text, attachment?: {title, details}}.
  final List<Map<String, dynamic>> messages;
  final DateTime updated;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'messages': messages,
    'updated_at': updated.toUtc().toIso8601String(),
  };
}

abstract class AccountService {
  ValueListenable<AccountUser?> get user;

  /// False until the app is built with the Supabase settings.
  bool get connected;

  /// The signed-in session's token, sent to the coach so it counts questions
  /// by account.
  String? get accessToken;

  /// On the web this leaves the page and comes back signed in.
  Future<void> signInWithGoogle();

  /// True when signed in straight away, false when the email has to be
  /// confirmed first.
  Future<bool> createAccount({
    required String username,
    required String email,
    required String password,
  });

  Future<void> signIn({required String email, required String password});

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  Future<String?> loadInstrument();

  Future<void> saveInstrument(String instrument);

  Future<List<SavedChat>> loadChats();

  Future<void> saveChat(SavedChat chat);

  Future<void> deleteChat(String id);

  Future<List<SheetPiece>> loadPieces();

  /// Uploads the PDF and returns the piece with its account id.
  Future<SheetPiece> savePiece(SheetPiece piece);

  /// Saves the tempo and last page.
  Future<void> updatePiece(SheetPiece piece);

  Future<void> deletePiece(SheetPiece piece);

  Future<Uint8List> downloadPiece(SheetPiece piece);
}

/// Used until Supabase is set up: nobody can sign in.
class OfflineAccounts implements AccountService {
  static const _off = AccountException('Accounts are not set up yet.');

  @override
  final ValueNotifier<AccountUser?> user = ValueNotifier(null);

  @override
  bool get connected => false;

  @override
  String? get accessToken => null;

  @override
  Future<void> signInWithGoogle() async => throw _off;

  @override
  Future<bool> createAccount({
    required String username,
    required String email,
    required String password,
  }) async => throw _off;

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async => throw _off;

  @override
  Future<void> sendPasswordReset(String email) async => throw _off;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> loadInstrument() async => throw _off;

  @override
  Future<void> saveInstrument(String instrument) async => throw _off;

  @override
  Future<List<SavedChat>> loadChats() async => throw _off;

  @override
  Future<void> saveChat(SavedChat chat) async => throw _off;

  @override
  Future<void> deleteChat(String id) async => throw _off;

  @override
  Future<List<SheetPiece>> loadPieces() async => throw _off;

  @override
  Future<SheetPiece> savePiece(SheetPiece piece) async => throw _off;

  @override
  Future<void> updatePiece(SheetPiece piece) async => throw _off;

  @override
  Future<void> deletePiece(SheetPiece piece) async => throw _off;

  @override
  Future<Uint8List> downloadPiece(SheetPiece piece) async => throw _off;
}

AccountService accounts = OfflineAccounts();

bool get signedIn => accounts.user.value != null;

final _random = Random.secure();

/// A random UUID (version 4), the id format the database uses.
String newId() {
  final b = List.generate(16, (_) => _random.nextInt(256));
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
