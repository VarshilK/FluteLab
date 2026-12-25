import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';

/// Coach chats are kept in the account when signed in, and on this device
/// otherwise.
abstract class ChatStore {
  Future<List<SavedChat>> load();

  Future<void> save(SavedChat chat);

  Future<void> delete(String id);
}

ChatStore get chatStore => signedIn ? _AccountChats() : _DeviceChats();

/// Moves the chats kept on this device into the account just signed in to.
Future<void> moveDeviceChats() async {
  final device = _DeviceChats();
  for (final chat in (await device.load()).reversed) {
    await accounts.saveChat(chat);
    await device.delete(chat.id);
  }
}

class _AccountChats implements ChatStore {
  @override
  Future<List<SavedChat>> load() => accounts.loadChats();

  @override
  Future<void> save(SavedChat chat) => accounts.saveChat(chat);

  @override
  Future<void> delete(String id) => accounts.deleteChat(id);
}

class _DeviceChats implements ChatStore {
  static const _key = 'coachChats', _most = 30;

  @override
  Future<List<SavedChat>> load() async {
    try {
      final saved = await SharedPreferences.getInstance();
      final list = jsonDecode(saved.getString(_key) ?? '[]') as List;
      return [
        for (final c in list) SavedChat.fromJson(Map<String, dynamic>.from(c)),
      ]..sort((a, b) => b.updated.compareTo(a.updated));
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<SavedChat> chats) async {
    final saved = await SharedPreferences.getInstance();
    await saved.setString(
      _key,
      jsonEncode([for (final c in chats.take(_most)) c.toJson()]),
    );
  }

  @override
  Future<void> save(SavedChat chat) async =>
      _write([chat, ...(await load()).where((c) => c.id != chat.id)]);

  @override
  Future<void> delete(String id) async =>
      _write((await load()).where((c) => c.id != id).toList());
}
