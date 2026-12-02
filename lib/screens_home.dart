import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'logic.dart';
import 'models.dart';
import 'screens_costs.dart';
import 'screens_pay.dart';
import 'screens_tools.dart';
import 'screens_settings.dart';
import 'charts.dart';
import 'screens_boxes.dart';
import 'ui.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    final owner = S.isOwner;
    final pages = <Widget>[
      const CustomersTab(),
      if (owner) const CollectTab(),
      if (owner) const CostsTab(),
      if (owner) const ReportsTab(),
      const SettingsTab(),
    ];
    final dests = <(String, String)>[
      ('users', t('customers')),
      if (owner) ('wallet', t('collection')),
      if (owner) ('fuel', t('costs')),
      if (owner) ('chart', t('reports')),
      ('cog', t('settings')),
    ];
    if (i >= pages.length) i = 0;
    final wide = kIsWeb && MediaQuery.of(context).size.width >= 900;
    if (wide) {
      // laptop: side rail and a centred content column
      return Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SafeArea(
            child: Row(children: [
              NavigationRail(
                selectedIndex: i,
                onDestinationSelected: (v) => setState(() => i = v),
                labelType: NavigationRailLabelType.all,
                destinations: [for (final d in dests) NavigationRailDestination(icon: Icon(ic(d.$1)), label: Text(d.$2))],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: IndexedStack(index: i, children: pages)))),
            ]),
          ),
        ),
      );
    }
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(child: IndexedStack(index: i, children: pages)),
        bottomNavigationBar: Dock(index: i, items: dests, onTap: (v) => setState(() => i = v)),
      ),
    );
  }
}

class CustomersTab extends StatelessWidget {
  const CustomersTab({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final b = S.business;
          final left = b?.daysLeft;
          return RefreshIndicator(
            onRefresh: () async {
              final e = await S.sync();
              if (e != null && context.mounted) toast(context, errText(e));
            },
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
              _hero(context, b),
              if (S.isOwner || S.boxes.isNotEmpty)
                Panel(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BoxesScreen())),
                    child: Row(children: [Icon(ic('zap'), color: kTeal), const SizedBox(width: 12), Expanded(child: Text(t('boxes'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))), Text('${S.boxes.length}', style: const TextStyle(color: kMuted, fontWeight: FontWeight.w700)), const SizedBox(width: 6), Icon(ic('chev'), size: 18, color: kMuted)])),
              if (S.isOwner) _alerts(),
              if (S.offline) _banner(ic('cloud'), t('offline'), kWarn),
              if (S.queue.isNotEmpty) _banner(ic('clock'), '${S.queue.length} ${t('pending')}', kWarn),
              if (S.isOwner && left != null && left <= 5)
                _banner(ic('alert'), left < 0 ? t('expired_soon0') : '${t('expires_in')} $left ${t('days')}', kWarn),
              if (S.customers.isEmpty)
                emptyState(ic('users'), S.isOwner ? t('no_customers_owner') : t('no_customers_reader'))
              else
                for (final c in S.customers) _tile(context, c),
            ]),
          );
        },
      );

  Widget _alerts() {
    final out = <Widget>[];
    for (final (icon, code, sev) in S.alerts) {
      final parts = code.split(':');
      final v = parts.length > 1 ? parts[1] : '';
      final msg = switch (parts[0]) {
        'trial_over' => t('al_trial_over'),
        'trial_left' => '${t('al_trial_left')} $v ${t('days')}',
        'limit' => '${t('al_limit')} $v',
        'diesel_low' => '${t('al_diesel')} ≈ $v L',
        'abn' => '${t('al_abn')} $v',
        'late' => '${t('al_late')} $v',
        _ => code,
      };
      out.add(_banner(ic(icon), msg, sev == 2 ? kBad : kWarn));
    }
    return Column(children: out);
  }

  Widget _hero(BuildContext context, Business? b) {
    final now = DateTime.now();
    final total = S.customers.length;
    final done = S.customers.where((c) => c.last != null && c.last!.date.year == now.year && c.last!.date.month == now.month).length;
    return HeroCard(
      label: '${b?.name.isNotEmpty == true ? b!.name : t('app')}  ·  ${b?.code ?? ''}',
      value: '$done / $total',
      sub: '${t('read_this_month')}  ·  ${S.me?.username ?? ''}',
      progress: total == 0 ? 0 : done / total,
      trailing: S.isOwner
          ? GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerForm())),
              child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: kAmber, borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(ic('plus'), size: 15, color: kInk), const SizedBox(width: 4), Text(t('add'), style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 13))])))
          : null,
    );
  }

  Widget _banner(IconData i, String m, Color c) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [Icon(i, size: 18, color: c), const SizedBox(width: 10), Expanded(child: Text(m, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 14)))]),
      );

  Widget _tile(BuildContext context, Customer c) {
    final last = c.last;
    final owner = S.isOwner;
    final bal = c.balance;
    final ring = !owner ? kTeal : bal <= 0.005 ? kGood : (c.paid > 0 ? kWarn : kBad);
    final now = DateTime.now();
    final read = last != null && last.date.year == now.year && last.date.month == now.month;
    return Panel(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerScreen(c.id))),
      child: Row(children: [
        Container(
            width: 46, height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring, width: 2.2), color: ring.withValues(alpha: .08)),
            child: Center(child: Icon(icf('user'), color: ring, size: 24))),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5)),
          const SizedBox(height: 3),
          Row(children: [
            if (read) ...[Icon(icf('check'), size: 14, color: kGood), const SizedBox(width: 4)],
            Flexible(
                child: Text(
                    [
                      if (c.meterNo.isNotEmpty) c.meterNo,
                      if (owner && bal > 0.005) mnyBase(bal),
                      if (owner && c.assignedTo != null && bal <= 0.005) S.nameOf(c.assignedTo),
                    ].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: owner && bal > 0.005 ? ring : kMuted, fontSize: 13.5, fontWeight: owner && bal > 0.005 ? FontWeight.w700 : FontWeight.w500))),
          ]),
        ])),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Odo(fmtNum(c.lastValue, dec: S.settings.decimals).replaceAll(',', '')),
          if (last != null && last.pending) Padding(padding: const EdgeInsets.only(top: 4), child: Icon(ic('clock'), size: 14, color: kWarn)),
        ]),
      ]),
    );
  }
}

// ---------------- customer ----------------
String billText(Customer c, ReadingRec r) {
  final s = S.settings;
  final ar = s.billLang == 'ar';
  var tpl = ar ? (s.tplAr ?? defaultTplAr) : (s.tplEn ?? defaultTplEn);
  final dec = s.decimals;
  // the fee and discount are the ones saved on this bill, not today's settings
  final fee = r.total + r.discount - r.kwh * r.price - r.ampCharge;
  if (r.discount > 0.0001 && !tpl.contains('{discount}')) {
    final lines = tpl.split('\n');
    var at = lines.indexWhere((l) => l.contains('{fee}'));
    if (at < 0) at = lines.indexWhere((l) => l.contains('{total}')) - 1;
    lines.insert(at + 1 < 0 ? lines.length : at + 1, '${ar ? 'الخصم' : 'Discount'}: {discount}');
    tpl = lines.join('\n');
  }
  return fillTemplate(tpl, {
    'name': c.name,
    'date': DateFormat('yyyy-MM-dd').format(r.date),
    'prev': fmtNum(r.previous, dec: dec),
    'curr': fmtNum(r.value, dec: dec),
    'kwh': fmtNum(r.kwh, dec: dec),
    'price': mny(r.price).replaceAll('.00', ''),
    'balance': mny(c.balance),
    'fee': mny(fee > 0.0001 ? fee : 0),
    'discount': '-${mny(r.discount)}',
    'total': mny(r.total),
  });
}

Future<void> sendWhatsApp(BuildContext context, Customer c, ReadingRec r) async {
  await openWa(context, c, billText(c, r));
}

class CustomerScreen extends StatelessWidget {
  const CustomerScreen(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final c = S.customers.where((x) => x.id == id).firstOrNull;
          if (c == null) return Scaffold(appBar: AppBar());
          return Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(title: Text(c.name), actions: [
                if (S.isOwner)
                  IconButton(
                      icon: Icon(ic('edit'), size: 20),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerForm(c: c)))),
              ]),
              body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                Panel(
                    child: Column(children: [
                  Kv(t('meter'), c.meterNo.isEmpty ? '-' : c.meterNo),
                  Kv(t('phone'), c.phone.isEmpty ? '-' : c.phone),
                  Kv(t('last_reading'), fmtNum(c.lastValue, dec: S.settings.decimals), bold: true),
                  if (S.isOwner) Kv(t('assigned'), S.nameOf(c.assignedTo)),
                ])),
                if (S.isOwner) ...[BalancePanel(c), const SizedBox(height: 10)],
                FilledButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReadingScreen(c.id))),
                    icon: Icon(ic('camera'), size: 20),
                    label: Text(t('new_reading'))),
                if (S.isOwner && c.payments.isNotEmpty) ...[secTitle(t('payments_hist')), PaymentsList(c)],
                if (!c.flat && c.readings.length >= 2) ...[secTitle(t('usage_chart')), _UsagePanel(c)],
                if (S.isOwner) ...[const SizedBox(height: 8), OutlinedButton.icon(onPressed: () => showPrivateLink(context, c), icon: Icon(ic('share'), size: 18), label: Text(t('private_link')))],
                secTitle(t('history')),
                if (c.readings.isEmpty) emptyState(ic('history'), t('no_readings')),
                for (final r in c.readings)
                  Panel(
                      onTap: () => showModalBottomSheet(context: context, backgroundColor: Colors.white, isScrollControlled: true, builder: (_) => BillSheet(c, r)),
                      child: Row(children: [
                        Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(DateFormat('yyyy-MM-dd  HH:mm').format(r.date), style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text('${fmtNum(r.previous, dec: S.settings.decimals)} → ${fmtNum(r.value, dec: S.settings.decimals)}  ·  ${fmtNum(r.kwh, dec: S.settings.decimals)} kWh${S.isOwner ? '  ·  ${S.nameOf(r.readerId)}' : ''}',
                              style: const TextStyle(color: kMuted, fontSize: 13.5)),
                          if (r.adjusted) Padding(padding: const EdgeInsets.only(top: 3), child: Text(t('adjusted'), style: const TextStyle(color: kWarn, fontSize: 12.5, fontWeight: FontWeight.w700))),
                        ])),
                        if (r.pending) ...[Icon(ic('clock'), size: 16, color: kWarn), const SizedBox(width: 8)],
                        Text(mny(r.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: kTeal)),
                      ])),
              ]),
            ),
          );
        },
      );
}

class _UsagePanel extends StatelessWidget {
  const _UsagePanel(this.c);
  final Customer c;
  @override
  Widget build(BuildContext context) {
    final rs = c.readings.take(8).toList().reversed.toList();
    final alert = usageAlert([for (final r in c.readings) r.kwh]);
    return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (alert != null)
        Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: kWarn.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [Icon(ic('alert'), size: 16, color: kWarn), const SizedBox(width: 8), Expanded(child: Text(t(alert == 'high' ? 'usage_high' : 'usage_low'), style: const TextStyle(color: kWarn, fontWeight: FontWeight.w700, fontSize: 13.5)))])),
      TrendChart(values: [for (final r in rs) r.kwh], labels: [for (final r in rs) '${r.date.month}/${r.date.day}'], height: 150, showValues: true),
    ]));
  }
}

String _linkUrl(String token) => '${S.webBase}/b/$token';

Future<void> showPrivateLink(BuildContext context, Customer c) async {
  await showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.white, builder: (_) => _LinkSheet(c));
}

class _LinkSheet extends StatefulWidget {
  const _LinkSheet(this.c);
  final Customer c;
  @override
  State<_LinkSheet> createState() => _LinkSheetState();
}

class _LinkSheetState extends State<_LinkSheet> {
  late final site = TextEditingController(text: S.webBase);
  String? token;
  bool busy = false, failed = false;

  Future<void> make() async {
    setState(() {
      busy = true;
      failed = false;
    });
    await S.setWebBase(site.text);
    final tk = S.webBase.isEmpty ? null : await S.customerLink(widget.c.id);
    if (!mounted) return;
    setState(() {
      busy = false;
      token = tk;
      failed = tk == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final url = token == null ? '' : _linkUrl(token!);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).viewPadding.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t('private_link'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(t('link_note'), style: const TextStyle(color: kMuted, fontSize: 13.5, height: 1.5)),
          const SizedBox(height: 12),
          TextField(controller: site, textDirection: TextDirection.ltr, decoration: InputDecoration(labelText: t('link_site'), hintText: t('link_site_hint'))),
          const SizedBox(height: 10),
          if (token == null) FilledButton(onPressed: busy ? null : make, child: Text(busy ? '...' : t('private_link'))),
          if (failed) Padding(padding: const EdgeInsets.only(top: 8), child: Text(t('link_fail'), style: const TextStyle(color: kBad))),
          if (token != null) ...[
            SelectableText(url, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: () => copyText(context, url), icon: Icon(ic('file'), size: 18), label: Text(t('link_copy'))),
            if (c.phone.isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => openWa(context, c, '${c.name}\n$url'), icon: Icon(ic('send'), size: 18), label: Text(t('link_send'))),
            ],
            const SizedBox(height: 8),
            TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  final ok = await S.revokeLink(c.id);
                  if (!context.mounted) return;
                  toast(context, ok ? t('link_revoked') : t('link_fail'));
                  if (ok) nav.pop();
                },
                child: Text(t('link_revoke'), style: const TextStyle(color: kBad))),
          ],
        ]),
      ),
    );
  }
}

class BillSheet extends StatelessWidget {
  const BillSheet(this.c, this.r, {super.key});
  final Customer c;
  final ReadingRec r;

  Future<void> _edit(BuildContext context) async {
    final ctl = TextEditingController(text: '${r.value}');
    final nav = Navigator.of(context);
    final v = await showDialog<double>(
        context: context,
        builder: (ctx) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: AlertDialog(
              title: Text(t('edit_reading')),
              content: Column(mainAxisSize: MainAxisSize.min, children: [Text(t('edit_reading_hint'), style: const TextStyle(color: kMuted, fontSize: 13.5)), const SizedBox(height: 12), Fld(ctl, t('reading'), num: true)]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
                TextButton(onPressed: () => Navigator.pop(ctx, parseNum(ctl.text)), child: Text(t('save'))),
              ],
            )));
    if (v == null) return;
    await S.editReading(c, r, v);
    nav.pop();
  }
  @override
  Widget build(BuildContext context) {
    final dec = S.settings.decimals;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(c.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(DateFormat('yyyy-MM-dd HH:mm').format(r.date), style: const TextStyle(color: kMuted)),
            const SizedBox(height: 12),
            Kv(t('previous'), fmtNum(r.previous, dec: dec)),
            Kv(t('current'), fmtNum(r.value, dec: dec)),
            Kv('kWh', fmtNum(r.kwh, dec: dec)),
            Kv(t('price_kwh'), mny(r.price)),
            if (r.ampCharge > 0) Kv(t('amps'), mny(r.ampCharge)),
            if (r.total + r.discount - r.kwh * r.price - r.ampCharge > 0.0001) Kv(t('fee'), mny(r.total + r.discount - r.kwh * r.price - r.ampCharge)),
            if (r.discount > 0.0001) Kv(t('discount'), '-${mny(r.discount)}'),
            const Divider(),
            Kv(t('total'), mny(r.total), bold: true, color: kTeal),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: () => sendWhatsApp(context, c, r), icon: Icon(ic('send'), size: 18), label: Text(t('send_wa'))),
            const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceScreen(c, r)));
                },
                icon: Icon(ic('file'), size: 18),
                label: Text(t('share_invoice'))),
            const SizedBox(height: 8),
            if (S.isOwner && c.readings.isNotEmpty && c.readings.first.id == r.id && !r.pending && !S.isClosed(r.date))
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: () => _edit(context), icon: Icon(ic('edit'), size: 18), label: Text(t('edit_reading')))),
                const SizedBox(width: 8),
                OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: kBad, minimumSize: const Size(56, 50)),
                    onPressed: () async {
                      final nav = Navigator.of(context);
                      if (!await confirm(context, t('delete_reading_q'))) return;
                      await S.deleteReading(c, r);
                      nav.pop();
                    },
                    child: Icon(ic('trash'), size: 19)),
              ]),
            if (S.isOwner && c.readings.isNotEmpty && c.readings.first.id == r.id && !r.pending && !S.isClosed(r.date)) const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: billText(c, r)));
                  if (context.mounted) toast(context, t('copied'));
                },
                icon: Icon(ic('copy'), size: 18),
                label: Text(t('copy_bill'))),
          ]),
        ),
      ),
    );
  }
}

// ---------------- capture ----------------
class ReadingScreen extends StatefulWidget {
  const ReadingScreen(this.id, {super.key});
  final String id;
  @override
  State<ReadingScreen> createState() => _ReadingState();
}

class _ReadingState extends State<ReadingScreen> {
  late final Customer c = S.customers.firstWhere((x) => x.id == widget.id);
  final ctl = TextEditingController();
  String? photo;
  List<Cand> cands = [];
  bool busy = false, ocrDone = false;
  final List<Disc> ds = [];

  Future<void> pick(ImageSource s) async {
    try {
      final x = await ImagePicker().pickImage(source: s, maxWidth: 1600, imageQuality: 80);
      if (x == null) return;
      setState(() {
        photo = x.path;
        busy = true;
        ocrDone = false;
        cands = [];
      });
      if (!kIsWeb) {
        final rec = TextRecognizer(script: TextRecognitionScript.latin);
        final res = await rec.processImage(InputImage.fromFilePath(x.path));
        await rec.close();
        final lines = [for (final b in res.blocks) for (final l in b.lines) l.text];
        cands = pickReadings(lines, prev: c.lastValue, decimals: S.settings.decimals);
        if (cands.isNotEmpty && ctl.text.isEmpty) ctl.text = _fmt(cands.first.value);
      }
    } catch (_) {
      if (mounted) toast(context, t('ocr_fail'));
    }
    if (mounted) {
      setState(() {
        busy = false;
        ocrDone = true;
      });
    }
  }

  String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double? get val => c.flat ? c.lastValue : parseNum(ctl.text);

  @override
  Widget build(BuildContext context) {
    final v = val;
    final bill = v == null ? null : (c.flat ? Bill(0, c.flatAmount, 0, c.flatAmount) : computeBill(c.lastValue, v, S.settings.price, S.settings.fee, amps: c.amps, ampPrice: S.settings.ampPrice));
    final net = bill == null ? null : applyDiscounts(bill.total, ds);
    final low = v != null && v < c.lastValue;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(c.name)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
          if (!c.flat) ...[
          if (photo != null)
            SizedBox(
                height: 240,
                child: ScanFrame(
                    scanning: busy,
                    captured: !busy && ocrDone && cands.isNotEmpty ? '${t('captured')}: ${_fmt(cands.first.value)}' : null,
                    child: kIsWeb ? const SizedBox() : Image.file(File(photo!), fit: BoxFit.cover)))
          else
            Panel(
                child: SizedBox(
                    height: 150,
                    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(ic('gauge'), size: 40, color: kTeal),
                      const SizedBox(height: 10),
                      Text(t('snap_hint'), style: const TextStyle(color: kMuted)),
                    ])))),
          const SizedBox(height: 10),
          if (!kIsWeb) Row(children: [
            Expanded(child: FilledButton.icon(onPressed: busy ? null : () => pick(ImageSource.camera), icon: Icon(ic('camera'), size: 18), label: Text(t('camera')))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(onPressed: busy ? null : () => pick(ImageSource.gallery), icon: Icon(ic('image'), size: 18), label: Text(t('gallery')))),
          ]),
          if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          if (ocrDone && cands.isEmpty && photo != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(t('ocr_none'), style: const TextStyle(color: kWarn))),
          if (cands.length > 1) ...[
            secTitle(t('suggestions')),
            Wrap(spacing: 8, children: [for (final k in cands) ActionChip(label: Text(_fmt(k.value)), onPressed: () => setState(() => ctl.text = _fmt(k.value)))]),
          ],
          const SizedBox(height: 14),
          Fld(ctl, t('reading'), num: true, onChanged: (_) => setState(() {})),
          ],
          if (c.flat) Panel(child: Row(children: [Icon(ic('receipt'), color: kTeal), const SizedBox(width: 10), Expanded(child: Text(t('flat_sub'), style: const TextStyle(fontWeight: FontWeight.w700)))])),
          Panel(
              child: Column(children: [
            if (!c.flat) Kv(t('previous'), fmtNum(c.lastValue, dec: S.settings.decimals)),
            if (bill != null) ...[
              if (!c.flat) Kv('kWh', fmtNum(bill.kwh, dec: S.settings.decimals)),
              if (!c.flat) Kv(t('price_kwh'), mny(S.settings.price)),
              if (ds.any((d) => d.v > 0)) Kv(t('discount'), '-${mny(bill.total - net!)}'),
              const Divider(),
              Kv(t('total'), mny(net!), bold: true, color: kTeal),
              if (isAbnormal(bill.kwh, [for (final r in c.readings.take(6)) r.kwh]))
                Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Icon(ic('alert'), size: 18, color: kWarn), const SizedBox(width: 8), Expanded(child: Text('${t('abnormal')}: ${t('abnormal_q')}', style: const TextStyle(color: kWarn, fontWeight: FontWeight.w700, fontSize: 13.5)))])),
            ],
          ])),
          if (S.isOwner) ...[
            secTitle(t('discounts')),
            for (var i = 0; i < ds.length; i++)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [ButtonSegment(value: false, label: Text(r'$')), ButtonSegment(value: true, label: Text('%'))],
                        selected: {ds[i].pct},
                        onSelectionChanged: (s) => setState(() => ds[i].pct = s.first)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: TextFormField(
                            initialValue: ds[i].v == 0 ? '' : ds[i].v.toString(),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(labelText: t('discount')),
                            onChanged: (x) => setState(() => ds[i].v = parseNum(x) ?? 0))),
                    IconButton(icon: Icon(ic('trash'), size: 18, color: kBad), onPressed: () => setState(() => ds.removeAt(i))),
                  ])),
            Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: () => setState(() => ds.add(Disc(true, 0))), icon: Icon(ic('plus'), size: 18), label: Text(t('add_discount')))),
            Text(t('discount_hint'), style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
            const SizedBox(height: 10),
          ],
          if (low) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t('lower_warn'), style: const TextStyle(color: kWarn, fontWeight: FontWeight.w700))),
          FilledButton(
              onPressed: v == null || busy
                  ? null
                  : () async {
                      if (low && !await confirm(context, t('lower_confirm'), ok: t('save'))) return;
                      await S.saveReading(c, v, photoFile: kIsWeb ? null : photo, discounts: ds);
                      if (!context.mounted) return;
                      final r = c.readings.first;
                      Navigator.pop(context);
                      showModalBottomSheet(context: context, backgroundColor: Colors.white, isScrollControlled: true, builder: (_) => BillSheet(c, r));
                    },
              child: Text(t('save'))),
        ]),
      ),
    );
  }
}

// ---------------- customer form ----------------
class CustomerForm extends StatefulWidget {
  const CustomerForm({super.key, this.c});
  final Customer? c;
  @override
  State<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<CustomerForm> {
  late final name = TextEditingController(text: widget.c?.name);
  late final meter = TextEditingController(text: widget.c?.meterNo);
  late final phone = TextEditingController(text: widget.c?.phone);
  late final start = TextEditingController(text: widget.c == null ? '' : '${widget.c!.startReading}');
  late final amps = TextEditingController(text: widget.c == null || widget.c!.amps == 0 ? '' : '${widget.c!.amps}');
  late final opening = TextEditingController(text: widget.c == null || widget.c!.openingBalance == 0 ? '' : '${widget.c!.openingBalance}');
  String? assigned, boxId;
  String subType = 'metered';
  late final flatAmt = TextEditingController(text: widget.c == null || widget.c!.flatAmount == 0 ? '' : '${widget.c!.flatAmount}');
  bool busy = false;

  @override
  void initState() {
    super.initState();
    boxId = widget.c?.boxId;
    subType = widget.c?.subType ?? 'metered';
    assigned = widget.c?.assignedTo ?? S.readers.firstOrNull?.id ?? S.me?.id;
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      toast(context, t('e_fill'));
      return;
    }
    setState(() => busy = true);
    final isNew = widget.c == null;
    final c = widget.c ?? Customer(id: newId(), name: '');
    c.name = name.text.trim();
    c.meterNo = meter.text.trim();
    c.phone = phone.text.trim();
    c.startReading = parseNum(start.text) ?? 0;
    c.assignedTo = assigned;
    c.amps = parseNum(amps.text) ?? 0;
    c.openingBalance = parseNum(opening.text) ?? 0;
    c.boxId = boxId;
    c.subType = subType;
    c.flatAmount = parseNum(flatAmt.text) ?? 0;
    final e = await S.upsertCustomer(c, isNew: isNew);
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      toast(context, errText(e));
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = [if (S.me != null) S.me!, ...S.readers];
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(widget.c == null ? t('add_customer') : t('edit_customer')), actions: [
          if (widget.c != null)
            IconButton(
                icon: Icon(ic('trash'), size: 20, color: kBad),
                onPressed: () async {
                  if (!await confirm(context, t('delete_customer_q'))) return;
                  final e = await S.deleteCustomer(widget.c!);
                  if (!context.mounted) return;
                  if (e != null) {
                    toast(context, errText(e));
                  } else {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  }
                }),
        ]),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
          Fld(name, t('name')),
          Fld(meter, t('meter'), latin: true),
          Fld(phone, t('phone_wa'), latin: true, hint: '03 123 456'),
          secTitle(t('sub_type')),
          SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [ButtonSegment(value: 'metered', label: Text(t('sub_metered'))), ButtonSegment(value: 'flat', label: Text(t('sub_flat')))],
              selected: {subType},
              onSelectionChanged: (s) => setState(() => subType = s.first)),
          const SizedBox(height: 12),
          if (subType == 'flat') Fld(flatAmt, t('flat_amount'), num: true),
          if (subType == 'metered') ...[Fld(start, t('start_reading'), num: true), Fld(amps, t('amps'), num: true)],
          DropdownButtonFormField<String?>(
            initialValue: S.boxes.any((b) => b.id == boxId) ? boxId : null,
            decoration: InputDecoration(labelText: t('box')),
            items: [DropdownMenuItem<String?>(value: null, child: Text(t('no_box'))), for (final b in S.boxes) DropdownMenuItem<String?>(value: b.id, child: Text('${b.number}${b.area.isEmpty ? '' : ' · ${b.area}'}'))],
            onChanged: (v) => setState(() => boxId = v),
          ),
          const SizedBox(height: 8),
          Fld(opening, t('opening_balance'), num: true),
          DropdownButtonFormField<String>(
            initialValue: people.any((p) => p.id == assigned) ? assigned : null,
            decoration: InputDecoration(labelText: t('assigned')),
            items: [for (final p in people) DropdownMenuItem(value: p.id, child: Text(p.id == S.me?.id ? '${p.username} (${t('me')})' : p.username))],
            onChanged: (v) => setState(() => assigned = v),
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : save, child: Text(t('save'))),
        ]),
      ),
    );
  }
}
