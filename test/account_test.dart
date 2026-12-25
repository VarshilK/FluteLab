import 'dart:async';
import 'dart:typed_data';

import 'package:flutelab/account/account.dart';
import 'package:flutelab/account/account_sync.dart';
import 'package:flutelab/account/chat_store.dart';
import 'package:flutelab/app/settings.dart';
import 'package:flutelab/coach/coach.dart';
import 'package:flutelab/coach/http_coach.dart';
import 'package:flutelab/main.dart';
import 'package:flutelab/sheet/sheet_music.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sheet_test.dart' show FakeSheet;

class FakeAccounts implements AccountService {
  @override
  final ValueNotifier<AccountUser?> user = ValueNotifier(null);
  final calls = <String>[];
  bool confirmEmail = false;
  String? instrument;
  final chats = <String, SavedChat>{};
  final pieces = <SheetPiece>[];
  final files = <String, Uint8List>{};

  void signInAs(String name) =>
      user.value = AccountUser(id: 'u1', email: 'a@b.co', name: name);

  @override
  bool get connected => true;

  @override
  String? get accessToken =>
      user.value == null ? null : 'token-${user.value!.id}';

  @override
  Future<void> signInWithGoogle() async {
    calls.add('google');
    signInAs('Google User');
  }

  @override
  Future<bool> createAccount({
    required String username,
    required String email,
    required String password,
  }) async {
    calls.add('create $username $email');
    if (username == 'taken') {
      throw const AccountException('That username is taken.');
    }
    if (confirmEmail) return false;
    signInAs(username);
    return true;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('sign in $email');
    if (password != 'right-password') {
      throw const AccountException('Wrong email or password.');
    }
    signInAs('ryan');
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      calls.add('reset $email');

  @override
  Future<void> signOut() async => user.value = null;

  @override
  Future<String?> loadInstrument() async => instrument;

  @override
  Future<void> saveInstrument(String value) async {
    calls.add('instrument $value');
    instrument = value;
  }

  @override
  Future<List<SavedChat>> loadChats() async => chats.values.toList();

  @override
  Future<void> saveChat(SavedChat chat) async => chats[chat.id] = chat;

  @override
  Future<void> deleteChat(String id) async => chats.remove(id);

  @override
  Future<List<SheetPiece>> loadPieces() async => [
    for (final p in pieces)
      p.saved(id: p.id!, storagePath: p.storagePath!)..bytes = null,
  ];

  @override
  Future<SheetPiece> savePiece(SheetPiece piece) async {
    final id = newId();
    files['u1/$id.pdf'] = piece.bytes!;
    final saved = piece.saved(id: id, storagePath: 'u1/$id.pdf');
    pieces.add(saved);
    return saved;
  }

  @override
  Future<void> updatePiece(SheetPiece piece) async =>
      calls.add('update ${piece.title} ${piece.bpm} ${piece.lastPage}');

  @override
  Future<void> deletePiece(SheetPiece piece) async {
    pieces.removeWhere((p) => p.id == piece.id);
    files.remove(piece.storagePath);
  }

  @override
  Future<Uint8List> downloadPiece(SheetPiece piece) async {
    calls.add('download ${piece.title}');
    return files[piece.storagePath]!;
  }
}

class EchoCoach implements Coach {
  @override
  Stream<String> ask(List<CoachMessage> conversation) =>
      Stream.value('Answer to ${conversation.last.text}');
}

late FakeAccounts fake;

Future<void> openApp(WidgetTester tester, {String? tab, String? tool}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const FluteLabApp());
  if (tab != null) {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }
  if (tool != null) {
    await tester.tap(find.text(tool));
    await tester.pumpAndSettle();
  }
}

Future<void> openSignIn(WidgetTester tester) async {
  await openApp(tester, tab: 'About');
  await tester.tap(find.text('Sign in to save music and chats'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings.theme.value = ThemeMode.dark;
    settings.instrument.value = Instrument.flute;
    sheetLibrary.value = const [];
    lastPractice.value = null;
    coachRest.value = null;
    createCoach = () => null;
    openSheet = (_) async => FakeSheet(2);
    pickSheet = () async => (name: 'Etude.pdf', bytes: Uint8List(3));
    fake = FakeAccounts();
    accounts = fake;
    addTearDown(startAccountSync());
    addTearDown(() => accounts = OfflineAccounts());
  });

  test('ids are random version 4 UUIDs', () {
    final id = newId();
    expect(
      id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
          r'[0-9a-f]{12}$',
        ),
      ),
    );
    expect(newId(), isNot(id));
  });

  testWidgets('without Supabase, signing in says so', (tester) async {
    accounts = OfflineAccounts();
    await openSignIn(tester);
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Accounts are not set up yet.'), findsOneWidget);
  });

  testWidgets('sign in checks the form, then signs in and out', (tester) async {
    await openSignIn(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(fake.calls, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.co');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'nope');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'right-password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('ryan'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to save music and chats'), findsOneWidget);
  });

  testWidgets('creating an account needs a username and a long password', (
    tester,
  ) async {
    fake.confirmEmail = true;
    await openSignIn(tester);
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    Future<void> submit() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'r');
    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.co');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'short');
    await submit();
    expect(find.textContaining('Usernames are 3 to 30'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Username'),
      'ryan_d',
    );
    await submit();
    expect(find.text('Passwords need at least 8 characters.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'long enough',
    );
    await submit();
    expect(fake.calls, ['create ryan_d a@b.co']);
    expect(
      find.text('Check your email to confirm your account.'),
      findsOneWidget,
    );
  });

  testWidgets('Google sign-in and password reset reach the account', (
    tester,
  ) async {
    await openSignIn(tester);
    await tester.tap(find.text('Forgot password?'));
    await tester.pump();
    expect(find.text('Enter your email address first.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.co');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('reset link'), findsOneWidget);
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(fake.calls.take(2), ['reset a@b.co', 'google']);
    expect(find.text('Google User'), findsOneWidget);
  });

  testWidgets('the instrument is remembered and follows the account', (
    tester,
  ) async {
    await openApp(tester, tab: 'About');
    await tester.ensureVisible(find.text('Flute'));
    await tester.tap(find.text('Flute'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clarinet').last);
    await tester.pumpAndSettle();
    expect(settings.instrument.value, Instrument.clarinet);
    final first = Settings();
    await first.load();
    first.instrument.value = Instrument.saxophone;
    await tester.pump();
    final second = Settings();
    await second.load();
    expect(second.instrument.value, Instrument.saxophone);
    expect(fake.calls, isEmpty, reason: 'signed out');

    fake.signInAs('ryan');
    await tester.pumpAndSettle();
    expect(fake.instrument, 'clarinet', reason: 'new account gets it');

    fake.user.value = null;
    fake.instrument = 'violin';
    fake.signInAs('ryan');
    await tester.pumpAndSettle();
    expect(settings.instrument.value, Instrument.violin);

    settings.instrument.value = Instrument.trumpet;
    await tester.pump();
    expect(fake.instrument, 'trumpet');
  });

  testWidgets('music uploaded before signing in moves into the account', (
    tester,
  ) async {
    await openApp(tester, tab: 'Advanced Tools', tool: 'Sheet Music');
    await tester.tap(find.text('Upload PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(fake.pieces, isEmpty);
    expect(
      find.text('Sign in to keep your music on all your devices'),
      findsOneWidget,
    );

    fake.signInAs('ryan');
    await tester.pumpAndSettle();
    expect(fake.pieces.single.title, 'Etude');
    expect(find.text('Etude'), findsOneWidget);
    expect(
      find.text('Sign in to keep your music on all your devices'),
      findsNothing,
    );
  });

  testWidgets('sheet music is saved to and loaded from the account', (
    tester,
  ) async {
    fake.signInAs('ryan');
    await openApp(tester, tab: 'Advanced Tools', tool: 'Sheet Music');
    await tester.tap(find.text('Upload PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(fake.pieces.single.title, 'Etude');
    expect(fake.files, hasLength(1));
    await tester.tap(find.byTooltip('Next page'));
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(fake.calls, contains('update Etude 80 1'));

    fake.user.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Etude'), findsNothing);
    fake.signInAs('ryan');
    await tester.pumpAndSettle();
    expect(find.text('Etude'), findsOneWidget);
    await tester.tap(find.text('Etude'));
    await tester.pumpAndSettle();
    expect(fake.calls, contains('download Etude'));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Remove Etude'));
    await tester.pumpAndSettle();
    expect(fake.pieces, isEmpty);
    expect(fake.files, isEmpty);
  });

  testWidgets('coach chats are saved and can be reopened', (tester) async {
    createCoach = EchoCoach.new;
    await openApp(tester, tab: 'Advanced Tools');
    await tester.tap(find.text('Give me a 15 minute warm-up'));
    await tester.pumpAndSettle();
    expect(find.text('Answer to Give me a 15 minute warm-up'), findsOneWidget);
    final onDevice = await chatStore.load();
    expect(onDevice.single.title, 'Give me a 15 minute warm-up');
    expect(onDevice.single.messages.last, {
      'role': 'coach',
      'text': 'Answer to Give me a 15 minute warm-up',
    });

    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    expect(find.text('What are you working on?'), findsOneWidget);
    await tester.tap(find.byTooltip('Saved chats'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sign in to keep chats on all your devices'),
      findsOneWidget,
    );
    await tester.tap(find.text('Give me a 15 minute warm-up').last);
    await tester.pumpAndSettle();
    expect(find.text('Answer to Give me a 15 minute warm-up'), findsOneWidget);

    fake.signInAs('ryan');
    await tester.pumpAndSettle();
    expect(
      fake.chats.values.single.title,
      'Give me a 15 minute warm-up',
      reason: 'chats on the device move into the account',
    );
    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How do I start learning vibrato?'));
    await tester.pumpAndSettle();
    expect(fake.chats, hasLength(2));
    await tester.tap(find.byTooltip('Saved chats'));
    await tester.pumpAndSettle();
    expect(find.text('How do I start learning vibrato?'), findsWidgets);
    expect(find.text('Give me a 15 minute warm-up'), findsWidgets);
    expect(
      find.text('Sign in to keep chats on all your devices'),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Delete chat').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete chat'));
    await tester.pumpAndSettle();
    expect(fake.chats, isEmpty);
    expect(find.text('No saved chats yet'), findsOneWidget);
  });

  test('the coach is told the instrument and who is asking', () async {
    final sent = <(String, Map<String, String>)>[];
    final coach = HttpCoach(
      Uri.parse('http://test/coach'),
      'a' * 32,
      post: (_, body, headers) {
        sent.add((body, headers));
        return Stream.fromIterable(['{"text":"Hi"}', '{"done":true}']);
      },
    );
    final question = [CoachMessage.student('Hello')];
    settings.instrument.value = Instrument.violin;
    await coach.ask(question).drain<void>();
    expect(sent.last.$1, contains('"instrument":"Violin"'));
    expect(sent.last.$2.containsKey('authorization'), isFalse);

    fake.signInAs('ryan');
    await coach.ask(question).drain<void>();
    expect(sent.last.$2['authorization'], 'Bearer token-u1');
    settings.instrument.value = Instrument.flute;
  });

  test('signing in or out lifts a used-up limit', () async {
    coachRest.value = CoachRest(
      DateTime.now().add(const Duration(hours: 1)),
      usedUp,
    );
    fake.signInAs('ryan');
    expect(coachRest.value, isNull);
  });

  testWidgets('a signed-out student out of questions can sign in for more', (
    tester,
  ) async {
    coachRest.value = CoachRest(
      DateTime.now().add(const Duration(hours: 1)),
      usedUpSignIn,
    );
    createCoach = EchoCoach.new;
    await openApp(tester, tab: 'Advanced Tools');
    await tester.tap(find.text('Sign in for more questions'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    coachRest.value = null;
  });
}
