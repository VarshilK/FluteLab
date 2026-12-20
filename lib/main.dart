import 'package:flutter/material.dart';

import 'app/settings.dart';
import 'app/shell.dart';
import 'app/theme.dart';
import 'coach/http_coach.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await settings.load();
  await connectCoach();
  runApp(const FluteLabApp());
}

class FluteLabApp extends StatelessWidget {
  const FluteLabApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.theme,
    builder: (context, mode, _) => MaterialApp(
      title: 'FluteLab',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: lightTheme,
      darkTheme: darkTheme,
      home: const AppShell(),
    ),
  );
}
