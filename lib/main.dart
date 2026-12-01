import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_admin.dart';
import 'screens_auth.dart';
import 'screens_home.dart';
import 'store.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  S = Store(p);
  runApp(const MeterApp());
  if (S.cloud.hasSession) S.sync();
}

class MeterApp extends StatelessWidget {
  const MeterApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Meter Reader',
          theme: buildTheme(),
          locale: Locale(S.lang),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const Root(),
        ),
      );
}

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) {
    if (!S.loggedIn) return const LoginScreen();
    if (S.isAdmin) return const AdminShell();
    if (S.blocked) return const BlockedScreen();
    return const HomeShell();
  }
}
