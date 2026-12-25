import 'package:flutter/material.dart';

import 'account/account.dart';
import 'account/account_sync.dart';
import 'account/supabase_accounts.dart';
import 'app/settings.dart';
import 'app/shell.dart';
import 'app/theme.dart';
import 'coach/http_coach.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await settings.load();
  await connectCoach();
  if (supabaseConfigured) {
    try {
      await SupabaseAccounts.start();
    } catch (e) {
      debugPrint('Accounts unavailable: $e');
    }
  }
  startAccountSync();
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
