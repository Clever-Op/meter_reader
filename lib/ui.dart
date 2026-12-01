import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'store.dart';
import 'strings.dart';

late Store S;
String t(String k) => strings[S.lang]?[k] ?? strings['en']![k] ?? k;
bool get rtl => S.lang == 'ar';

const kTeal = Color(0xFF0F766E);
const kInk = Color(0xFF14201F);
const kMuted = Color(0xFF66737A);
const kLine = Color(0xFFE2E7EA);
const kBg = Color(0xFFF5F7F8);
const kWarn = Color(0xFFB45309);
const kBad = Color(0xFFB42318);
const kGood = Color(0xFF15803D);

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(seedColor: kTeal, brightness: Brightness.light).copyWith(primary: kTeal, surface: Colors.white);
  OutlineInputBorder ob(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Tajawal',
    colorScheme: base,
    scaffoldBackgroundColor: kBg,
    appBarTheme: const AppBarTheme(
        backgroundColor: kBg, foregroundColor: kInk, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'Tajawal', fontSize: 20, fontWeight: FontWeight.w700, color: kInk)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white, border: ob(kLine), enabledBorder: ob(kLine),
        focusedBorder: ob(kTeal, 1.6), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: kTeal, minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 16, fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            foregroundColor: kInk, minimumSize: const Size(0, 50), side: const BorderSide(color: kLine),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 15, fontWeight: FontWeight.w600))),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white, indicatorColor: kTeal.withValues(alpha: .12), height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: 'Tajawal', fontSize: 12.5, fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? kTeal : kMuted)),
        iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? kTeal : kMuted))),
    dividerTheme: const DividerThemeData(color: kLine, space: 1, thickness: 1),
    snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating, backgroundColor: kInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
  );
}

void toast(BuildContext c, String m) {
  ScaffoldMessenger.of(c).hideCurrentSnackBar();
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m, style: const TextStyle(fontFamily: 'Tajawal', fontSize: 14.5))));
}

String errText(String? e) {
  if (e == null) return '';
  if (e == 'net') return t('e_net');
  if (e == 'bad_login') return t('e_login');
  final m = {
    'username taken': 'e_taken', 'invalid username': 'e_username', 'password too short': 'e_pass',
    'business suspended': 'e_suspended', 'not your user': 'e_generic',
  };
  for (final k in m.keys) {
    if (e.contains(k)) return t(m[k]!);
  }
  return e.length > 120 ? t('e_generic') : e;
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.pad = 16, this.onTap, this.margin});
  final Widget child;
  final double pad;
  final VoidCallback? onTap;
  final EdgeInsets? margin;
  @override
  Widget build(BuildContext c) => Container(
        margin: margin ?? const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
        child: Material(
          color: Colors.transparent,
          child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: Padding(padding: EdgeInsets.all(pad), child: child)),
        ),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );
}

class Kv extends StatelessWidget {
  const Kv(this.k, this.v, {super.key, this.bold = false, this.color});
  final String k, v;
  final bool bold;
  final Color? color;
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: kMuted, fontSize: 14.5))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 17 : 15, color: color ?? kInk)),
        ]),
      );
}

class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.color, this.icon});
  final String label, value;
  final Color? color;
  final IconData? icon;
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 16, color: kMuted), const SizedBox(width: 6)],
            Expanded(child: Text(label, style: const TextStyle(color: kMuted, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 6),
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: color ?? kInk))),
        ]),
      );
}

Widget secTitle(String s, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(children: [
        Expanded(child: Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kInk))),
        if (trailing != null) trailing,
      ]),
    );

Widget emptyState(IconData i, String msg) => Padding(
      padding: const EdgeInsets.all(36),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 64, height: 64,
            decoration: BoxDecoration(color: kTeal.withValues(alpha: .08), shape: BoxShape.circle),
            child: Icon(i, color: kTeal, size: 28)),
        const SizedBox(height: 14),
        Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 15)),
      ]),
    );

class Fld extends StatelessWidget {
  const Fld(this.ctl, this.label, {super.key, this.num = false, this.obscure = false, this.lines = 1, this.hint, this.latin = false, this.onChanged, this.suffix});
  final TextEditingController ctl;
  final String label;
  final bool num, obscure, latin;
  final int lines;
  final String? hint, suffix;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: ctl, obscureText: obscure, minLines: lines, maxLines: obscure ? 1 : lines, onChanged: onChanged,
          keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : (latin ? TextInputType.visiblePassword : TextInputType.text),
          inputFormatters: num ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,٠-٩]'))] : null,
          autocorrect: !latin && !obscure, enableSuggestions: !latin && !obscure,
          textDirection: latin || num ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label, hintText: hint, suffixText: suffix),
        ),
      );
}

double? parseNum(String s) {
  const a = '٠١٢٣٤٥٦٧٨٩';
  var x = s.trim();
  for (var i = 0; i < 10; i++) {
    x = x.replaceAll(a[i], '$i');
  }
  x = x.replaceAll(',', '.');
  return double.tryParse(x);
}

Future<bool> confirm(BuildContext c, String msg, {String? ok}) async {
  final r = await showDialog<bool>(
      context: c,
      builder: (_) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(msg, style: const TextStyle(fontSize: 16, height: 1.5)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
              TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ok ?? t('yes'), style: const TextStyle(color: kBad, fontWeight: FontWeight.w800))),
            ],
          ));
  return r ?? false;
}

IconData ic(String n) => const {
      'users': LucideIcons.users, 'chart': LucideIcons.barChart3, 'fuel': LucideIcons.fuel, 'cog': LucideIcons.settings,
      'camera': LucideIcons.camera, 'plus': LucideIcons.plus, 'building': LucideIcons.building2, 'receipt': LucideIcons.receipt,
      'send': LucideIcons.send, 'zap': LucideIcons.zap, 'user': LucideIcons.user, 'key': LucideIcons.keyRound,
      'logout': LucideIcons.logOut, 'trash': LucideIcons.trash2, 'edit': LucideIcons.pencil, 'refresh': LucideIcons.refreshCw,
      'clock': LucideIcons.clock, 'alert': LucideIcons.alertTriangle, 'check': LucideIcons.checkCircle2, 'lock': LucideIcons.lock,
      'wallet': LucideIcons.wallet, 'trend': LucideIcons.trendingUp, 'image': LucideIcons.image, 'gauge': LucideIcons.gauge,
      'phone': LucideIcons.phone, 'history': LucideIcons.history, 'globe': LucideIcons.languages, 'copy': LucideIcons.copy,
      'cloud': LucideIcons.cloudOff, 'pause': LucideIcons.pauseCircle, 'play': LucideIcons.playCircle, 'calendar': LucideIcons.calendar,
      'chev': LucideIcons.chevronRight, 'back': LucideIcons.chevronLeft,
    }[n] ?? LucideIcons.circle;
