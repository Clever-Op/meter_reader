import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'store.dart';
import 'strings.dart';

late Store S;
String t(String k) => strings[S.lang]?[k] ?? strings['en']![k] ?? k;
String ta(String k) => strings['ar']![k] ?? k;
bool get rtl => S.lang == 'ar';

const kTeal = Color(0xFF12304F); // primary: deep navy
const kNavy = Color(0xFF0B1F36);
const kInk = Color(0xFF0E1A28);
const kAmber = Color(0xFFF2A81D); // accent: generator amber
const kMuted = Color(0xFF6B7380);
const kLine = Color(0xFFE7E2D6);
const kBg = Color(0xFFF5F2EA);
const kWarn = Color(0xFFB7791F);
const kBad = Color(0xFFC0392B);
const kGood = Color(0xFF1E8A57);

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
            backgroundColor: kAmber, foregroundColor: kInk,
            disabledBackgroundColor: const Color(0xFFD9D4C7), disabledForegroundColor: const Color(0xFF7A7568),
            minimumSize: const Size(0, 54), padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 17, fontWeight: FontWeight.w800))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            foregroundColor: kInk, backgroundColor: Colors.white, minimumSize: const Size(0, 52), side: const BorderSide(color: kTeal, width: 1.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 16, fontWeight: FontWeight.w700))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            foregroundColor: kTeal, minimumSize: const Size(0, 46),
            textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 15.5, fontWeight: FontWeight.w700))),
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
  if (e.startsWith('locked:')) return t('e_locked').replaceAll('{s}', e.substring(7));
  final m = {
    'username taken': 'e_taken', 'invalid username': 'e_username', 'password too short': 'e_pass',
    'business suspended': 'e_suspended', 'is closed': 'e_closed', 'customer limit': 'e_limit', 'not your user': 'e_generic',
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
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kLine), boxShadow: [BoxShadow(color: kInk.withValues(alpha: .04), blurRadius: 12, offset: const Offset(0, 4))]),
        child: Material(
          color: Colors.transparent,
          child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: EdgeInsets.all(pad), child: child)),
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

final Map<String, (IconData, IconData)> _icons = {
  'users': (PhosphorIconsRegular.usersThree, PhosphorIconsFill.usersThree),
  'chart': (PhosphorIconsRegular.chartBar, PhosphorIconsFill.chartBar),
  'fuel': (PhosphorIconsRegular.gasPump, PhosphorIconsFill.gasPump),
  'cog': (PhosphorIconsRegular.slidersHorizontal, PhosphorIconsFill.slidersHorizontal),
  'camera': (PhosphorIconsRegular.camera, PhosphorIconsFill.camera),
  'bell': (PhosphorIconsRegular.bell, PhosphorIconsFill.bell),
  'search': (PhosphorIconsRegular.magnifyingGlass, PhosphorIconsBold.magnifyingGlass),
  'plus': (PhosphorIconsBold.plus, PhosphorIconsBold.plus),
  'building': (PhosphorIconsRegular.buildings, PhosphorIconsFill.buildings),
  'receipt': (PhosphorIconsRegular.receipt, PhosphorIconsFill.receipt),
  'send': (PhosphorIconsRegular.paperPlaneTilt, PhosphorIconsFill.paperPlaneTilt),
  'zap': (PhosphorIconsFill.lightning, PhosphorIconsFill.lightning),
  'user': (PhosphorIconsRegular.user, PhosphorIconsFill.user),
  'key': (PhosphorIconsRegular.key, PhosphorIconsFill.key),
  'logout': (PhosphorIconsRegular.signOut, PhosphorIconsFill.signOut),
  'trash': (PhosphorIconsRegular.trash, PhosphorIconsFill.trash),
  'edit': (PhosphorIconsRegular.pencilSimpleLine, PhosphorIconsFill.pencilSimpleLine),
  'refresh': (PhosphorIconsRegular.arrowsClockwise, PhosphorIconsBold.arrowsClockwise),
  'clock': (PhosphorIconsRegular.clock, PhosphorIconsFill.clock),
  'alert': (PhosphorIconsRegular.warning, PhosphorIconsFill.warning),
  'check': (PhosphorIconsRegular.checkCircle, PhosphorIconsFill.checkCircle),
  'lock': (PhosphorIconsRegular.lockKey, PhosphorIconsFill.lockKey),
  'wallet': (PhosphorIconsRegular.wallet, PhosphorIconsFill.wallet),
  'trend': (PhosphorIconsRegular.trendUp, PhosphorIconsBold.trendUp),
  'image': (PhosphorIconsRegular.image, PhosphorIconsFill.image),
  'gauge': (PhosphorIconsRegular.gauge, PhosphorIconsFill.gauge),
  'phone': (PhosphorIconsRegular.phone, PhosphorIconsFill.phone),
  'history': (PhosphorIconsRegular.clockCounterClockwise, PhosphorIconsBold.clockCounterClockwise),
  'globe': (PhosphorIconsRegular.translate, PhosphorIconsBold.translate),
  'copy': (PhosphorIconsRegular.copy, PhosphorIconsFill.copy),
  'cloud': (PhosphorIconsRegular.cloudSlash, PhosphorIconsFill.cloudSlash),
  'pause': (PhosphorIconsRegular.pauseCircle, PhosphorIconsFill.pauseCircle),
  'play': (PhosphorIconsRegular.playCircle, PhosphorIconsFill.playCircle),
  'calendar': (PhosphorIconsRegular.calendarBlank, PhosphorIconsFill.calendarBlank),
  'chev': (PhosphorIconsBold.caretRight, PhosphorIconsBold.caretRight),
  'back': (PhosphorIconsBold.caretLeft, PhosphorIconsBold.caretLeft),
  'share': (PhosphorIconsRegular.shareNetwork, PhosphorIconsFill.shareNetwork),
  'download': (PhosphorIconsRegular.downloadSimple, PhosphorIconsBold.downloadSimple),
  'upload': (PhosphorIconsRegular.uploadSimple, PhosphorIconsBold.uploadSimple),
  'file': (PhosphorIconsRegular.fileText, PhosphorIconsFill.fileText),
  'printer': (PhosphorIconsRegular.printer, PhosphorIconsFill.printer),
  'shield': (PhosphorIconsRegular.shieldCheck, PhosphorIconsFill.shieldCheck),
  'coins': (PhosphorIconsRegular.coins, PhosphorIconsFill.coins),
};
IconData ic(String n) => (_icons[n] ?? _icons['gauge']!).$1;
IconData icf(String n) => (_icons[n] ?? _icons['gauge']!).$2;

/// Dark hero card with a faint dial motif. [progress] 0..1 draws an amber bar.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.label, required this.value, this.sub, this.progress, this.trailing});
  final String label, value;
  final String? sub;
  final double? progress;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kInk, Color(0xFF173A5E)]),
            boxShadow: [BoxShadow(color: kNavy.withValues(alpha: .25), blurRadius: 22, offset: const Offset(0, 10))]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: CustomPaint(
            painter: _DialPainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(label, style: TextStyle(color: Colors.white.withValues(alpha: .66), fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: .3))),
                  if (trailing != null) trailing!,
                ]),
                const SizedBox(height: 6),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, height: 1.15, fontFeatures: [FontFeature.tabularFigures()]))),
                if (progress != null) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(value: progress!.clamp(0.0, 1.0), minHeight: 7, backgroundColor: Colors.white.withValues(alpha: .14), valueColor: const AlwaysStoppedAnimation(kAmber))),
                ],
                if (sub != null) ...[const SizedBox(height: 10), Text(sub!, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 13.5))],
              ]),
            ),
          ),
        ),
      );
}

class _DialPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * (rtl ? 0.1 : 0.9), size.height * 0.15);
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(c, 34.0 * i, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white.withValues(alpha: .06 + (i == 2 ? .03 : 0)));
    }
    final p = Paint()..color = kAmber.withValues(alpha: .9)..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: c, radius: 68), 2.4, 1.1, false, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Odometer-style reading: dark digit cells, last one amber.
class Odo extends StatelessWidget {
  const Odo(this.text, {super.key, this.small = true});
  final String text;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final cs = text.split('');
    final w = small ? 15.0 : 22.0, h = small ? 22.0 : 32.0;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < cs.length; i++)
          cs[i] == ',' || cs[i] == '.'
              ? SizedBox(width: 4, child: Text(cs[i], style: TextStyle(color: kMuted, fontWeight: FontWeight.w800, fontSize: small ? 12 : 16)))
              : Container(
                  width: w, height: h, margin: const EdgeInsets.only(right: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(4)),
                  child: Text(cs[i], style: TextStyle(color: i == cs.length - 1 ? kAmber : Colors.white, fontWeight: FontWeight.w800, fontSize: small ? 13 : 19, fontFeatures: const [FontFeature.tabularFigures()]))),
      ]),
    );
  }
}

/// Floating dark dock navigation.
class Dock extends StatelessWidget {
  const Dock({super.key, required this.index, required this.items, required this.onTap});
  final int index;
  final List<(String, String)> items; // icon key, label
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: kInk.withValues(alpha: .3), blurRadius: 18, offset: const Offset(0, 8))]),
        child: Row(children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(color: i == index ? kAmber : Colors.transparent, borderRadius: BorderRadius.circular(20)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(i == index ? icf(items[i].$1) : ic(items[i].$1), size: 22, color: i == index ? kInk : Colors.white.withValues(alpha: .7)),
                    const SizedBox(height: 3),
                    Text(items[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: i == index ? kInk : Colors.white.withValues(alpha: .7))),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
