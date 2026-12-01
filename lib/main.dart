import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'autosync.dart';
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
  AutoSync.start();
  if (S.cloud.hasSession) S.sync();
}

class MeterApp extends StatelessWidget {
  const MeterApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: langNotifier,
        builder: (_, __, ___) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Meter Reader',
          theme: buildTheme(),
          locale: Locale(langNotifier.value),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Android 15+ draws edge to edge: keep everything above the system navigation bar.
          builder: (ctx, child) => ColoredBox(
              color: kBg,
              child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewPadding.bottom), child: child)),
          home: const Root(),
        ),
      );
}

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final Widget w = !S.loggedIn
              ? LoginScreen()
              : S.isAdmin
                  ? AdminShell()
                  : S.blocked
                      ? BlockedScreen()
                      : HomeShell();
          return KeyedSubtree(key: ValueKey('${S.lang}-${w.runtimeType}'), child: w);
        },
      );
}
