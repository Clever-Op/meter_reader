import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'logic.dart';
import 'screens_tools.dart';
import 'push.dart';
import 'ui.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key, this.admin = false});
  final bool admin;
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  late final price = TextEditingController(text: _s(S.settings.price));
  late final fee = TextEditingController(text: _s(S.settings.fee));
  late final ampP = TextEditingController(text: _s(S.settings.ampPrice));
  late final rate = TextEditingController(text: _s(S.settings.lbpRate));
  late final tankOpen = TextEditingController(text: _s(S.settings.tankOpening));
  late final kwhL = TextEditingController(text: _s(S.settings.kwhPerLiter));
  late final tankAl = TextEditingController(text: _s(S.settings.tankAlert));
  late final tplAr = TextEditingController(text: S.settings.tplAr ?? defaultTplAr);
  late final tplEn = TextEditingController(text: S.settings.tplEn ?? defaultTplEn);
  late final footPhone = TextEditingController(text: S.settings.invoicePhone ?? '');
  late final footNote = TextEditingController(text: S.settings.invoiceNote ?? defaultFooterAr);
  bool busy = false;
  late final bizName = TextEditingController(text: S.business?.name ?? '');

  Future<void> saveName() async {
    final n = bizName.text.trim();
    if (n.isEmpty) { toast(context, t('e_fill')); return; }
    final e = await S.setBranding(name: n);
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  Future<void> pickLogo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 320, maxHeight: 320, imageQuality: 85);
    if (x == null) return;
    final e = await S.setBranding(logo: base64Encode(await x.readAsBytes()));
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  Future<void> removeLogo() async {
    final e = await S.setBranding(clearLogo: true);
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  String _s(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  Future<void> saveOwner() async {
    final p = parseNum(price.text), f = parseNum(fee.text);
    if (p == null || p < 0 || f == null || f < 0) {
      toast(context, t('e_fill'));
      return;
    }
    setState(() => busy = true);
    S.settings.price = p;
    S.settings.fee = f;
    S.settings.ampPrice = parseNum(ampP.text) ?? 0;
    S.settings.tankOpening = parseNum(tankOpen.text) ?? 0;
    S.settings.kwhPerLiter = (parseNum(kwhL.text) ?? 3) <= 0 ? 3 : parseNum(kwhL.text)!;
    S.settings.tankAlert = parseNum(tankAl.text) ?? 0;
    final rt = parseNum(rate.text);
    if (rt != null && rt > 0) S.settings.lbpRate = rt;
    S.settings.invoicePhone = footPhone.text.trim();
    S.settings.invoiceNote = footNote.text.trim() == defaultFooterAr ? null : footNote.text.trim();
    S.settings.tplAr = tplAr.text.trim() == defaultTplAr ? null : tplAr.text;
    S.settings.tplEn = tplEn.text.trim() == defaultTplEn ? null : tplEn.text;
    final e = await S.pushSettings();
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, e == null ? t('saved') : errText(e));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final b = S.business;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
            Text(t('settings'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            secTitle(t('account')),
            Panel(
                child: Column(children: [
              if (!widget.admin) ...[
                Kv(t('business'), b?.name ?? '-'),
                Row(children: [
                  Expanded(child: Kv(t('biz_id'), b?.code ?? '-')),
                  IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(ic('copy'), size: 18, color: kMuted),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: b?.code ?? ''));
                        if (context.mounted) toast(context, t('copied'));
                      }),
                ]),
              ],
              if (!widget.admin && b != null) Kv(t('plan'), '${t('plan_${b.plan}')}${b.maxCustomers == null ? '' : ' · ${S.customers.length}/${b.maxCustomers}'}'),
              if (!widget.admin && b?.plan == 'trial' && b?.trialEnds != null) Kv(t('trial_ends'), DateFormat('yyyy-MM-dd').format(b!.trialEnds!)),
              Kv(t('username'), S.me?.username ?? '-'),
              Kv(t('role'), S.isAdmin ? t('role_admin') : S.isOwner ? t('role_owner') : t('role_reader')),
              if (!widget.admin && b?.expiresAt != null) Kv(t('valid_until'), DateFormat('yyyy-MM-dd').format(b!.expiresAt!)),
            ])),
            if (S.isOwner && !widget.admin) ...[
              secTitle(t('branding')),
              Panel(
                  child: Row(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                        width: 64, height: 64, color: kInk,
                        child: (b?.logo ?? '').isNotEmpty ? Image.memory(base64Decode(b!.logo), fit: BoxFit.contain, gaplessPlayback: true) : Icon(ic('zap'), color: kAmber, size: 30))),
                const SizedBox(width: 14),
                Expanded(child: Wrap(spacing: 8, runSpacing: 4, children: [
                  OutlinedButton.icon(onPressed: pickLogo, icon: Icon(ic('image'), size: 18), label: Text(t('logo_pick'))),
                  if ((b?.logo ?? '').isNotEmpty) TextButton(onPressed: removeLogo, child: Text(t('logo_remove'))),
                ])),
              ])),
              Fld(bizName, t('biz_name'), onChanged: (_) {}),
              Align(alignment: AlignmentDirectional.centerStart, child: FilledButton.tonal(onPressed: saveName, child: Text(t('save')))),
            ],
            secTitle(t('language')),
            SegmentedButton<String>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(selectedBackgroundColor: kTeal.withValues(alpha: .12), selectedForegroundColor: kTeal, textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700)),
              segments: const [ButtonSegment(value: 'ar', label: Text('العربية')), ButtonSegment(value: 'en', label: Text('English'))],
              selected: {S.lang},
              onSelectionChanged: (s) => S.setLang(s.first),
            ),
            if (S.isOwner && !widget.admin) ...[
              secTitle(t('pricing')),
              Fld(price, t('price_kwh'), num: true),
              Fld(fee, t('fee'), num: true),
              Fld(ampP, t('amp_price'), num: true),
              Text(t('pricing_hint'), style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
              const SizedBox(height: 8),
              Fld(rate, t('lbp_rate'), num: true),
              Panel(
                  pad: 4,
                  child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      title: Text(t('show_both')),
                      value: S.settings.showBoth,
                      activeThumbColor: kTeal,
                      onChanged: (v) {
                        S.settings.showBoth = v;
                        S.pushSettings();
                      })),
              Panel(
                  pad: 4,
                  child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      title: Text(t('use_usd')),
                      value: S.settings.usd,
                      activeThumbColor: kTeal,
                      onChanged: (v) {
                        S.settings.usd = v;
                        S.pushSettings();
                      })),
              Panel(
                  child: Row(children: [
                Expanded(child: Text(t('decimals'))),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [ButtonSegment(value: 0, label: Text('0')), ButtonSegment(value: 1, label: Text('1')), ButtonSegment(value: 2, label: Text('2'))],
                  selected: {S.settings.decimals.clamp(0, 2)},
                  onSelectionChanged: (s) {
                    S.settings.decimals = s.first;
                    S.pushSettings();
                  },
                ),
              ])),
              secTitle(t('tank')),
              Fld(tankOpen, t('tank_opening')),
              Fld(kwhL, t('kwh_per_liter')),
              Fld(tankAl, t('tank_alert')),
              Text(t('tank_hint'), style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
              secTitle(t('bill_msg')),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [ButtonSegment(value: 'ar', label: Text(t('bill_ar'))), ButtonSegment(value: 'en', label: Text(t('bill_en')))],
                selected: {S.settings.billLang},
                onSelectionChanged: (s) {
                  S.settings.billLang = s.first;
                  S.pushSettings();
                },
              ),
              const SizedBox(height: 12),
              secTitle(t('invoice_footer')),
              Fld(footPhone, t('footer_phones')),
              Fld(footNote, t('footer_note'), lines: 3),
              Text(t('footer_hint'), style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
              const SizedBox(height: 12),
              Fld(tplAr, t('tpl_ar'), lines: 8),
              Fld(tplEn, t('tpl_en'), lines: 8),
              Text(t('tpl_hint'), style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
              const SizedBox(height: 12),
              FilledButton(onPressed: busy ? null : saveOwner, child: Text(t('save'))),
              secTitle(t('notifications')),
              Panel(
                  onTap: () async {
                    await Push.register(S, ask: true);
                    if (mounted) {
                      setState(() {});
                      toast(context, switch (Push.status) { 'on' => t('push_on'), 'denied' => t('push_denied'), 'no_config' => t('push_noconfig'), _ => t('push_off') });
                    }
                  },
                  child: Row(children: [
                    Icon(ic('bell'), color: kTeal),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t('push_enable'), style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text(Push.status == 'on' ? t('push_on') : '', style: const TextStyle(color: kGood, fontWeight: FontWeight.w700)),
                  ])),
              secTitle(t('data_backup')),
              Panel(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DataScreen())),
                  child: Row(children: [
                    Icon(ic('shield'), color: kTeal),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t('data_backup'), style: const TextStyle(fontWeight: FontWeight.w700))),
                    Icon(ic('chev'), color: kMuted, size: 20),
                  ])),
              secTitle(t('team')),
              Panel(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UsersScreen())),
                  child: Row(children: [
                    Icon(ic('users'), color: kTeal),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${t('manage_readers')} (${S.readers.where((p) => p.role == 'reader').length})', style: const TextStyle(fontWeight: FontWeight.w700))),
                    Icon(ic('chev'), color: kMuted, size: 20),
                  ])),
            ],
            secTitle(''),
            OutlinedButton.icon(onPressed: () async {
              final e = await S.sync();
              if (context.mounted) toast(context, e == null ? t('synced') : errText(e));
            }, icon: Icon(ic('refresh'), size: 18), label: Text(t('sync_now'))),
            const SizedBox(height: 10),
            OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: kBad),
                onPressed: () async {
                  if (S.queue.isNotEmpty && !await confirm(context, t('logout_pending'))) return;
                  S.logout();
                },
                icon: Icon(ic('logout'), size: 18),
                label: Text(t('logout'))),
          ]);
        },
      );
}

class UsersScreen extends StatelessWidget {
  const UsersScreen({super.key});

  Future<void> add(BuildContext context) async {
    final u = TextEditingController(), p = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: AlertDialog(
                backgroundColor: Colors.white,
                title: Text(t('add_reader')),
                content: Column(mainAxisSize: MainAxisSize.min, children: [Fld(u, t('username'), latin: true), Fld(p, t('password'), latin: true)]),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t('save'))),
                ],
              ),
            ));
    if (ok != true) return;
    final e = await S.createReader(u.text, p.text);
    if (context.mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  Future<void> reset(BuildContext context, String id) async {
    final p = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: AlertDialog(
                backgroundColor: Colors.white,
                title: Text(t('new_password')),
                content: Fld(p, t('password'), latin: true),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t('save'))),
                ],
              ),
            ));
    if (ok != true) return;
    final e = await S.resetPassword(id, p.text);
    if (context.mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final rs = S.readers.where((p) => p.role == 'reader').toList();
          return Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(title: Text(t('readers')), actions: [IconButton(icon: Icon(ic('plus')), onPressed: () => add(context))]),
              body: ListView(padding: const EdgeInsets.all(16), children: [
                Panel(child: Text('${t('readers_hint')}  ${S.business?.code ?? ''}', style: const TextStyle(color: kMuted, height: 1.5))),
                if (rs.isEmpty) emptyState(ic('users'), t('no_readers')),
                for (final p in rs)
                  Panel(
                      child: Row(children: [
                    Icon(ic('user'), color: kTeal),
                    const SizedBox(width: 12),
                    Expanded(child: Text(p.username, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    IconButton(icon: Icon(ic('key'), size: 19), onPressed: () => reset(context, p.id)),
                    IconButton(
                        icon: Icon(ic('trash'), size: 19, color: kBad),
                        onPressed: () async {
                          if (!await confirm(context, t('delete_reader_q'))) return;
                          final e = await S.deleteReader(p.id);
                          if (context.mounted && e != null) toast(context, errText(e));
                        }),
                  ])),
              ]),
            ),
          );
        },
      );
}
