import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/clicks.dart';

final settings = Settings();

class Settings {
  static const minA4 = 430, maxA4 = 450;

  final theme = ValueNotifier(ThemeMode.dark);

  final a4 = ValueNotifier(440);

  final flats = ValueNotifier(false);

  final liveMarks = ValueNotifier(true);

  final clickSound = ValueNotifier(ClickSound.click);

  /// Metronome volume in percent.
  final clickVolume = ValueNotifier(50);

  final beatColors = ValueNotifier(false);

  Future<void> load() async {
    try {
      final saved = await SharedPreferences.getInstance();
      if (saved.getString('theme') == 'light') theme.value = ThemeMode.light;
      a4.value = (saved.getInt('a4') ?? 440).clamp(minA4, maxA4);
      flats.value = saved.getBool('flats') ?? false;
      liveMarks.value = saved.getBool('liveMarks') ?? true;
      clickSound.value =
          ClickSound.values.asNameMap()[saved.getString('clickSound')] ??
          ClickSound.click;
      clickVolume.value = (saved.getInt('clickVolume') ?? 50).clamp(5, 100);
      beatColors.value = saved.getBool('beatColors') ?? false;
    } catch (_) {
      // Storage can be blocked, for example in private browsing. Use defaults.
    }
    theme.addListener(_save);
    a4.addListener(_save);
    flats.addListener(_save);
    liveMarks.addListener(_save);
    clickSound.addListener(_save);
    clickVolume.addListener(_save);
    beatColors.addListener(_save);
  }

  Future<void> _save() async {
    try {
      final saved = await SharedPreferences.getInstance();
      await saved.setString('theme', theme.value.name);
      await saved.setInt('a4', a4.value);
      await saved.setBool('flats', flats.value);
      await saved.setBool('liveMarks', liveMarks.value);
      await saved.setString('clickSound', clickSound.value.name);
      await saved.setInt('clickVolume', clickVolume.value);
      await saved.setBool('beatColors', beatColors.value);
    } catch (_) {}
  }
}
