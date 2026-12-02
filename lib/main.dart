import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'autosync.dart';
import 'screens_admin.dart';
import 'screens_auth.dart';
import 'screens_home.dart';
import 'screens_public.dart';
import 'store.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  S = Store(p);
  final pub = kIsWeb && publicBillToken(Uri.base) != null;
  runApp(const MeterApp());
  if (pub) return;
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
          builder: (ctx, child) {
            final body = ColoredBox(
                color: kBg,
                child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewPadding.bottom), child: child));
            return kIsWeb ? IdleGuard(child: body) : body;
          },
          home: kIsWeb && publicBillToken(Uri.base) != null ? PublicBillScreen(publicBillToken(Uri.base)!) : const Root(),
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
              : (kIsWeb && !S.isOwner)
                  ? const WebOwnerOnly()
                  : S.isAdmin
                  ? AdminShell()
                  : S.blocked
                      ? BlockedScreen()
                      : HomeShell();
          return KeyedSubtree(key: ValueKey('${S.lang}-${w.runtimeType}'), child: w);
        },
      );
}

/// Browser only: signs the owner out after 15 minutes without a click, key or scroll.
class IdleGuard extends StatefulWidget {
  const IdleGuard({super.key, required this.child});
  final Widget child;
  @override
  State<IdleGuard> createState() => _IdleGuardState();
}

class _IdleGuardState extends State<IdleGuard> {
  static const limit = Duration(minutes: 15);
  Timer? _t;

  void _poke() {
    _t?.cancel();
    _t = Timer(limit, () {
      if (S.loggedIn) S.logout();
    });
  }

  bool _key(KeyEvent e) {
    _poke();
    return false;
  }

  @override
  void initState() {
    super.initState();
    _poke();
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _poke(),
      onPointerMove: (_) => _poke(),
      onPointerSignal: (_) => _poke(),
      child: widget.child);
}

class WebOwnerOnly extends StatelessWidget {
  const WebOwnerOnly({super.key});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(t('web_owner_only'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: () => S.logout(), child: Text(t('logout'))),
                  ]))),
        ),
      );
}
