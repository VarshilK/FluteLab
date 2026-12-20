import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

final settings = Settings();

class Settings {
  static const minA4 = 430, maxA4 = 450;

  final theme = ValueNotifier(ThemeMode.dark);

  /// Tuning reference for A4, in Hz.
  final a4 = ValueNotifier(440);

  /// Names black-key notes as flats (B♭) instead of sharps (A♯).
  final flats = ValueNotifier(false);

  /// Scales Practice marks notes during playing, not only at the end.
  final liveMarks = ValueNotifier(true);

  Future<void> load() async {
    try {
      final saved = await SharedPreferences.getInstance();
      if (saved.getString('theme') == 'light') theme.value = ThemeMode.light;
      a4.value = (saved.getInt('a4') ?? 440).clamp(minA4, maxA4);
      flats.value = saved.getBool('flats') ?? false;
      liveMarks.value = saved.getBool('liveMarks') ?? true;
    } catch (_) {
      // Storage can be blocked, for example in private browsing. Use defaults.
    }
    theme.addListener(_save);
    a4.addListener(_save);
    flats.addListener(_save);
    liveMarks.addListener(_save);
  }

  Future<void> _save() async {
    try {
      final saved = await SharedPreferences.getInstance();
      await saved.setString('theme', theme.value.name);
      await saved.setInt('a4', a4.value);
      await saved.setBool('flats', flats.value);
      await saved.setBool('liveMarks', liveMarks.value);
    } catch (_) {}
  }
}
