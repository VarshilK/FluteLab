import 'package:flutter/material.dart';

import '../audio/clicks.dart';
import 'settings.dart';

class ClickSoundPicker extends StatelessWidget {
  const ClickSoundPicker({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.clickSound,
    builder: (context, sound, _) => DropdownButton(
      value: sound,
      items: [
        for (final s in ClickSound.values)
          DropdownMenuItem(value: s, child: Text(s.label)),
      ],
      onChanged: (s) => settings.clickSound.value = s!,
    ),
  );
}

class BeatColorsSwitch extends StatelessWidget {
  const BeatColorsSwitch({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.beatColors,
    builder: (context, on, _) => Semantics(
      label: 'Change color on each click (EPILEPSY WARNING)',
      child: Switch(value: on, onChanged: (v) => settings.beatColors.value = v),
    ),
  );
}
