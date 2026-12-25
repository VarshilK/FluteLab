import 'package:flutter/foundation.dart';

import '../app/settings.dart';
import '../coach/coach.dart';
import '../sheet/sheet_music.dart';
import 'account.dart';
import 'chat_store.dart';

/// Loads the account's instrument and sheet music on sign-in, moves what was
/// made before signing in into the account, and saves instrument changes while
/// signed in. Returns a function that stops it.
VoidCallback startAccountSync() {
  String? syncedUser;
  var applying = false;
  var started = false;

  Future<void> signedInAs(AccountUser? user) async {
    if (started && user?.id == syncedUser) return;
    if (started) coachRest.value = null;
    started = true;
    syncedUser = user?.id;
    final local = [
      for (final p in sheetLibrary.value)
        if (!p.inAccount && p.bytes != null) p,
    ];
    sheetLibrary.value = const [];
    if (user == null) return;
    moveDeviceChats().catchError(
      (Object e) => debugPrint('Device chats not moved: $e'),
    );
    try {
      final saved = Instrument.named(await accounts.loadInstrument());
      if (syncedUser != user.id) return;
      if (saved == null) {
        await accounts.saveInstrument(settings.instrument.value.name);
      } else {
        applying = true;
        settings.instrument.value = saved;
        applying = false;
      }
    } on AccountException catch (e) {
      debugPrint('Instrument not synced: $e');
    }
    try {
      final pieces = await accounts.loadPieces();
      if (syncedUser == user.id) sheetLibrary.value = pieces;
    } on AccountException catch (e) {
      debugPrint('Sheet music not loaded: $e');
    }
    for (final piece in local) {
      SheetPiece kept = piece;
      try {
        kept = await accounts.savePiece(piece);
      } on AccountException catch (e) {
        debugPrint('Sheet music not moved: $e');
      }
      if (syncedUser != user.id) return;
      sheetLibrary.value = [...sheetLibrary.value, kept];
    }
  }

  final service = accounts;
  void userChanged() => signedInAs(service.user.value);
  void instrumentChanged() {
    if (applying || !signedIn) return;
    service
        .saveInstrument(settings.instrument.value.name)
        .catchError((Object e) => debugPrint('Instrument not saved: $e'));
  }

  service.user.addListener(userChanged);
  settings.instrument.addListener(instrumentChanged);
  signedInAs(service.user.value);
  return () {
    service.user.removeListener(userChanged);
    settings.instrument.removeListener(instrumentChanged);
  };
}
