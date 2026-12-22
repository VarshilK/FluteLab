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
      label: 'Change color on each click',
      child: Switch(value: on, onChanged: (v) => settings.beatColors.value = v),
    ),
  );
}

class ClickVolumeSlider extends StatelessWidget {
  const ClickVolumeSlider({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.clickVolume,
    builder: (context, volume, _) => Row(
      children: [
        Expanded(
          child: Slider(
            min: 5,
            max: 100,
            value: volume.toDouble(),
            semanticFormatterCallback: (v) => 'Volume ${v.round()}%',
            onChanged: (v) => settings.clickVolume.value = v.round(),
          ),
        ),
        SizedBox(width: 48, child: Text('$volume%', textAlign: TextAlign.end)),
      ],
    ),
  );
}
