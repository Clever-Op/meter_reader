import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final code = TextEditingController(), user = TextEditingController(), pass = TextEditingController();
  bool busy = false, show = false;
  String? err;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      code.text = p.getString('last_code') ?? '';
      user.text = p.getString('last_user') ?? '';
      if (mounted) setState(() {});
    });
  }

  Future<void> go() async {
    if (code.text.trim().isEmpty || user.text.trim().isEmpty || pass.text.isEmpty) {
      setState(() => err = t('e_fill'));
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    final e = await S.login(code.text, user.text, pass.text);
    if (!mounted) return;
    if (e == null) {
      final p = await SharedPreferences.getInstance();
      await p.setString('last_code', code.text.trim().toUpperCase());
      await p.setString('last_user', user.text.trim());
    }
    if (mounted) {
      setState(() {
        busy = false;
        err = e == null ? null : errText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                            onPressed: () => S.setLang(S.lang == 'ar' ? 'en' : 'ar'),
                            icon: Icon(ic('globe'), size: 18),
                            label: Text(S.lang == 'ar' ? 'English' : 'العربية'))),
                    const SizedBox(height: 8),
                    Center(
                        child: Container(
                            width: 68, height: 68,
                            decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: kInk.withValues(alpha: .3), blurRadius: 18, offset: const Offset(0, 8))]),
                            child: Icon(ic('zap'), color: kAmber, size: 36))),
                    const SizedBox(height: 18),
                    Text(t('app'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(t('login_sub'), textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 15)),
                    const SizedBox(height: 28),
                    Fld(code, t('biz_id'), latin: true, hint: 'owner'),
                    Fld(user, t('username'), latin: true),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: pass, obscureText: !show, textDirection: TextDirection.ltr,
                        onSubmitted: (_) => go(),
                        decoration: InputDecoration(
                            labelText: t('password'),
                            suffixIcon: IconButton(
                                icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: kMuted),
                                onPressed: () => setState(() => show = !show))),
                      ),
                    ),
                    if (err != null)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(children: [
                            Icon(ic('alert'), size: 18, color: kBad),
                            const SizedBox(width: 8),
                            Expanded(child: Text(err!, style: const TextStyle(color: kBad, fontSize: 14.5))),
                          ])),
                    FilledButton(
                        onPressed: busy ? null : go,
                        child: busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                            : Text(t('login'))),
                    const SizedBox(height: 18),
                    Text(t('login_help'), textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 13.5, height: 1.5)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final b = S.business!;
    final suspended = b.status != 'active';
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: 76, height: 76,
                    decoration: BoxDecoration(color: kWarn.withValues(alpha: .1), shape: BoxShape.circle),
                    child: Icon(ic('lock'), color: kWarn, size: 34)),
                const SizedBox(height: 20),
                Text(suspended ? t('blocked_susp') : t('blocked_exp'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text(t('blocked_msg'), textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 15.5, height: 1.5)),
                const SizedBox(height: 16),
                Panel(child: Column(children: [Kv(t('biz_id'), b.code), Kv(t('business'), b.name)])),
                const SizedBox(height: 8),
                FilledButton.icon(
                    onPressed: S.syncing ? null : () => S.sync(),
                    icon: Icon(ic('refresh'), size: 18),
                    label: Text(t('check_again'))),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => S.logout(), child: Text(t('logout'))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
