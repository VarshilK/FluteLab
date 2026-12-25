import 'package:flutter/foundation.dart';

import '../app/settings.dart';
import '../coach/coach.dart';
import '../sheet/sheet_music.dart';
import 'account.dart';

/// Loads the account's instrument and sheet music on sign-in, and saves
/// instrument changes while signed in. Returns a function that stops it.
VoidCallback startAccountSync() {
  String? syncedUser;
  var applying = false;
  var started = false;

  Future<void> signedInAs(AccountUser? user) async {
    if (started && user?.id == syncedUser) return;
    if (started) coachRest.value = null;
    started = true;
    syncedUser = user?.id;
    sheetLibrary.value = const [];
    if (user == null) return;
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
