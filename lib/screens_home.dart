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
import 'screens_settings.dart';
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
    final dests = <NavigationDestination>[
      NavigationDestination(icon: Icon(ic('users')), label: t('customers')),
      if (owner) NavigationDestination(icon: Icon(ic('wallet')), label: t('collection')),
      if (owner) NavigationDestination(icon: Icon(ic('fuel')), label: t('costs')),
      if (owner) NavigationDestination(icon: Icon(ic('chart')), label: t('reports')),
      NavigationDestination(icon: Icon(ic('cog')), label: t('settings')),
    ];
    if (i >= pages.length) i = 0;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(child: IndexedStack(index: i, children: pages)),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
          child: NavigationBar(selectedIndex: i, onDestinationSelected: (v) => setState(() => i = v), destinations: dests),
        ),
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
              Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b?.name.isNotEmpty == true ? b!.name : t('app'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text('${b?.code ?? ''} · ${S.me?.username ?? ''}', style: const TextStyle(color: kMuted, fontSize: 13.5)),
                ])),
                if (S.isOwner)
                  FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerForm())),
                      icon: Icon(ic('plus'), size: 18),
                      label: Text(t('add'))),
              ]),
              const SizedBox(height: 12),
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

  Widget _banner(IconData i, String m, Color c) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [Icon(i, size: 18, color: c), const SizedBox(width: 10), Expanded(child: Text(m, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 14)))]),
      );

  Widget _tile(BuildContext context, Customer c) {
    final last = c.last;
    return Panel(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerScreen(c.id))),
      child: Row(children: [
        Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: kTeal.withValues(alpha: .09), borderRadius: BorderRadius.circular(12)),
            child: Center(child: Text(c.name.isEmpty ? '?' : c.name.characters.first, style: const TextStyle(color: kTeal, fontWeight: FontWeight.w800, fontSize: 18)))),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
          const SizedBox(height: 2),
          Text(
              [
                if (c.meterNo.isNotEmpty) '${t('meter')} ${c.meterNo}',
                '${t('last')}: ${fmtNum(c.lastValue, dec: S.settings.decimals)}',
                if (S.isOwner && c.assignedTo != null) S.nameOf(c.assignedTo),
              ].join(' · '),
              style: const TextStyle(color: kMuted, fontSize: 13.5)),
        ])),
        if (last != null && last.pending) Icon(ic('clock'), size: 18, color: kWarn) else Icon(ic('chev'), color: kMuted, size: 20),
      ]),
    );
  }
}

// ---------------- customer ----------------
String billText(Customer c, ReadingRec r) {
  final s = S.settings;
  final ar = s.billLang == 'ar';
  final tpl = ar ? (s.tplAr ?? defaultTplAr) : (s.tplEn ?? defaultTplEn);
  final dec = s.decimals;
  return fillTemplate(tpl, {
    'name': c.name,
    'date': DateFormat('yyyy-MM-dd').format(r.date),
    'prev': fmtNum(r.previous, dec: dec),
    'curr': fmtNum(r.value, dec: dec),
    'kwh': fmtNum(r.kwh, dec: dec),
    'price': mny(r.price).replaceAll('.00', ''),
    'balance': mny(c.balance),
    'fee': mny(s.fee),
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

class BillSheet extends StatelessWidget {
  const BillSheet(this.c, this.r, {super.key});
  final Customer c;
  final ReadingRec r;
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
            Kv(t('fee'), mny(r.total - r.kwh * r.price - r.ampCharge)),
            const Divider(),
            Kv(t('total'), mny(r.total), bold: true, color: kTeal),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: () => sendWhatsApp(context, c, r), icon: Icon(ic('send'), size: 18), label: Text(t('send_wa'))),
            const SizedBox(height: 8),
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

  double? get val => parseNum(ctl.text);

  @override
  Widget build(BuildContext context) {
    final v = val;
    final bill = v == null ? null : computeBill(c.lastValue, v, S.settings.price, S.settings.fee, amps: c.amps, ampPrice: S.settings.ampPrice);
    final low = v != null && v < c.lastValue;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(c.name)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
          if (photo != null)
            ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: kIsWeb ? const SizedBox() : Image.file(File(photo!), height: 220, fit: BoxFit.cover))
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
          Row(children: [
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
          Panel(
              child: Column(children: [
            Kv(t('previous'), fmtNum(c.lastValue, dec: S.settings.decimals)),
            if (bill != null) ...[
              Kv('kWh', fmtNum(bill.kwh, dec: S.settings.decimals)),
              Kv(t('price_kwh'), mny(S.settings.price)),
              const Divider(),
              Kv(t('total'), mny(bill.total), bold: true, color: kTeal),
              if (isAbnormal(bill.kwh, [for (final r in c.readings.take(6)) r.kwh]))
                Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Icon(ic('alert'), size: 18, color: kWarn), const SizedBox(width: 8), Expanded(child: Text('${t('abnormal')}: ${t('abnormal_q')}', style: const TextStyle(color: kWarn, fontWeight: FontWeight.w700, fontSize: 13.5)))])),
            ],
          ])),
          if (low) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t('lower_warn'), style: const TextStyle(color: kWarn, fontWeight: FontWeight.w700))),
          FilledButton(
              onPressed: v == null || busy
                  ? null
                  : () async {
                      if (low && !await confirm(context, t('lower_confirm'), ok: t('save'))) return;
                      await S.saveReading(c, v, photoFile: photo);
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
  String? assigned;
  bool busy = false;

  @override
  void initState() {
    super.initState();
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
          Fld(start, t('start_reading'), num: true),
          Fld(amps, t('amps'), num: true),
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
