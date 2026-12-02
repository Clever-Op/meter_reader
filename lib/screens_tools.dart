import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'platform/download_stub.dart' if (dart.library.js_interop) 'platform/download_web.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'logic.dart';
import 'pdf_invoice.dart';
import 'models.dart';
import 'screens_pay.dart';
import 'store.dart';
import 'ui.dart';

Future<void> shareBytes(BuildContext context, List<int> bytes, String name, {String? text}) async {
  if (kIsWeb) {
    await downloadBytes(bytes, name);
    return;
  }
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: text));
}

// ---------------- invoice image ----------------
class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen(this.c, this.r, {super.key});
  final Customer c;
  final ReadingRec r;
  @override
  State<InvoiceScreen> createState() => _InvoiceState();
}

class _InvoiceState extends State<InvoiceScreen> {
  final key = GlobalKey();
  bool busy = false;
  Uint8List? photo;
  bool showPhoto = true;

  @override
  void initState() {
    super.initState();
    final p = widget.r.photoPath;
    if (p != null && p.isNotEmpty && !widget.c.flat) {
      S.cloud.download(p).then((b) {
        if (mounted && b != null) setState(() => photo = b);
      });
    }
  }

  Future<void> share() async {
    setState(() => busy = true);
    try {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      await shareBytes(context, data!.buffer.asUint8List(), 'invoice-${widget.c.meterNo.isEmpty ? widget.c.id.substring(0, 6) : widget.c.meterNo}.png');
    } catch (_) {
      if (mounted) toast(context, t('e_generic'));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> pdf(InvoiceSize size, {bool print = false}) async {
    setState(() => busy = true);
    try {
      final bytes = await buildInvoicePdf(invoiceData(widget.c, widget.r, photo: showPhoto ? photo : null), size);
      final name = 'invoice-${widget.c.meterNo.isEmpty ? widget.c.id.substring(0, 6) : widget.c.meterNo}-${size == InvoiceSize.a5 ? 'a5' : '80mm'}.pdf';
      if (print) {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: name);
      }
    } catch (_) {
      if (mounted) toast(context, t('e_generic'));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('invoice'))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            RepaintBoundary(key: key, child: InvoiceCard(widget.c, widget.r, photo: showPhoto ? photo : null)),
            if (photo != null) SwitchListTile(contentPadding: EdgeInsets.zero, value: showPhoto, onChanged: (v) => setState(() => showPhoto = v), title: Text(t('show_photo'), style: const TextStyle(fontSize: 14.5))),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: busy ? null : share, icon: Icon(ic('share'), size: 20), label: Text(t('share_invoice'))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: busy ? null : () => pdf(InvoiceSize.a5), icon: Icon(ic('file'), size: 18), label: const Text('PDF A5'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: busy ? null : () => pdf(InvoiceSize.roll80), icon: Icon(ic('file'), size: 18), label: const Text('PDF 80mm'))),
            ]),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: busy ? null : () => pdf(InvoiceSize.a5, print: true), icon: Icon(ic('printer'), size: 18), label: Text(t('print'))),
          ]),
        ),
      );
}

InvoiceData invoiceData(Customer c, ReadingRec r, {Uint8List? photo}) {
  final dec = S.settings.decimals;
  final fee = r.total + r.discount - r.kwh * r.price - r.ampCharge;
  final bal = c.balance;
  final box = S.boxes.where((b) => b.id == c.boxId).firstOrNull;
  final isLatest = c.readings.isNotEmpty && c.readings.first.id == r.id;
  final prevBal = bal - r.total;
  return InvoiceData(
    business: S.business?.name.isNotEmpty == true ? S.business!.name : ta('app'),
    forMonth: DateFormat('yyyy-MM').format(r.date),
    printDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    name: c.name,
    meter: c.meterNo,
    box: box == null ? '' : [box.number, box.area].where((x) => x.isNotEmpty).join(' - '),
    amps: c.amps > 0 ? fmtNum(c.amps, dec: 0) : '',
    rows: [
      if (!c.flat) (ta('previous'), fmtNum(r.previous, dec: dec)),
      if (!c.flat) (ta('current'), fmtNum(r.value, dec: dec)),
      if (!c.flat) ('kWh', fmtNum(r.kwh, dec: dec)),
      if (!c.flat) (ta('price_kwh'), mnyBase(r.price)),
      if (r.ampCharge > 0) (ta('amps'), mnyBase(r.ampCharge)),
      if (fee > 0.0001) (ta('fee'), mnyBase(fee)),
      if (r.discount > 0.0001) ('${ta('discount')}${r.discountNote.isEmpty ? '' : ' (${r.discountNote})'}', '-${mnyBase(r.discount)}'),
      if (isLatest && prevBal.abs() > 0.005) (ta('prev_balance'), mnyBase(prevBal)),
    ],
    total: mnyBase(r.total),
    totalAlt: mnyAlt(r.total),
    totalLabel: ta('total'),
    balanceLabel: bal > 0.005 ? ta('balance') : ta('all_paid'),
    balance: bal > 0.005 ? mnyBase(bal) : '',
    balanceBad: bal > 0.005,
    photo: photo,
    phones: invoicePhones(),
    note: invoiceNote(),
    logoBase64: S.business?.logo ?? '',
    titleLabel: ta('invoice'),
    monthLabel: ta('for_month'),
    printLabel: ta('print_date'),
    meterLabel: ta('meter'),
    boxLabel: ta('box'),
    ampsLabel: ta('amps'),
  );
}

String invoicePhones() {
  final p = (S.settings.invoicePhone ?? '').trim();
  return p.isEmpty ? '' : '${ta('inquiries')}: $p';
}

String invoiceNote() => (S.settings.invoiceNote ?? defaultFooterAr).trim();

class InvoiceCard extends StatelessWidget {
  const InvoiceCard(this.c, this.r, {super.key, this.photo});
  final Uint8List? photo;
  final Customer c;
  final ReadingRec r;
  @override
  Widget build(BuildContext context) {
    final dec = S.settings.decimals;
    final fee = r.total + r.discount - r.kwh * r.price - r.ampCharge;
    final bal = c.balance;
    final box = S.boxes.where((b) => b.id == c.boxId).firstOrNull;
    final boxLabel = box == null ? '' : [box.number, box.area].where((x) => x.isNotEmpty).join(' - ');
    final isLatest = c.readings.isNotEmpty && c.readings.first.id == r.id;
    final prevBal = bal - r.total;
    Widget row(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: kMuted, fontSize: 14.5))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 17 : 15)),
        ]));
    return Directionality(textDirection: TextDirection.rtl, child: Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
            color: kInk,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Row(children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: (S.business?.logo ?? '').isNotEmpty
                      ? Container(width: 46, height: 46, color: Colors.white, child: Image.memory(base64Decode(S.business!.logo), fit: BoxFit.contain, gaplessPlayback: true))
                      : Container(width: 42, height: 42, color: kAmber, child: Icon(ic('zap'), color: kInk, size: 24))),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.business?.name.isNotEmpty == true ? S.business!.name : ta('app'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text(ta('invoice'), style: TextStyle(color: Colors.white.withValues(alpha: .65), fontSize: 13)),
              ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${ta('for_month')} ${DateFormat('yyyy-MM').format(r.date)}', style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 14, fontWeight: FontWeight.w700)),
                Text('${ta('print_date')} ${DateFormat('yyyy-MM-dd').format(DateTime.now())}', style: TextStyle(color: Colors.white.withValues(alpha: .65), fontSize: 11.5)),
              ]),
            ])),
        Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(c.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Wrap(spacing: 14, children: [
                if (c.meterNo.isNotEmpty) Text('${ta('meter')} ${c.meterNo}', style: const TextStyle(color: kMuted, fontSize: 13.5)),
                if (boxLabel.isNotEmpty) Text('${ta('box')} $boxLabel', style: const TextStyle(color: kMuted, fontSize: 13.5)),
                if (c.amps > 0) Text('${ta('amps')} ${fmtNum(c.amps, dec: 0)}', style: const TextStyle(color: kMuted, fontSize: 13.5)),
              ]),
              const SizedBox(height: 10),
              if (!c.flat) Center(child: Odo(fmtNum(r.value, dec: dec).replaceAll(',', ''), small: false)),
              const SizedBox(height: 6),
              if (!c.flat) row(ta('previous'), fmtNum(r.previous, dec: dec)),
              if (!c.flat) row(ta('current'), fmtNum(r.value, dec: dec)),
              if (!c.flat) row('kWh', fmtNum(r.kwh, dec: dec)),
              if (!c.flat) row(ta('price_kwh'), mnyBase(r.price)),
              if (r.ampCharge > 0) row(ta('amps'), mnyBase(r.ampCharge)),
              if (fee > 0.0001) row(ta('fee'), mnyBase(fee)),
              if (r.discount > 0.0001) row('${ta('discount')}${r.discountNote.isEmpty ? '' : ' (${r.discountNote})'}', '-${mnyBase(r.discount)}'),
              const Divider(height: 22),
              row(ta('total'), mnyBase(r.total), bold: true),
              if (mnyAlt(r.total).isNotEmpty) Align(alignment: AlignmentDirectional.centerEnd, child: Text(mnyAlt(r.total), style: const TextStyle(color: kMuted, fontSize: 13))),
              if (isLatest && prevBal.abs() > 0.005) row(ta('prev_balance'), mnyBase(prevBal)),
              const SizedBox(height: 10),
              Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: (bal > 0.005 ? kBad : kGood).withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Icon(bal > 0.005 ? ic('alert') : ic('check'), color: bal > 0.005 ? kBad : kGood, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(bal > 0.005 ? ta('balance') : ta('all_paid'), style: TextStyle(fontWeight: FontWeight.w700, color: bal > 0.005 ? kBad : kGood))),
                    if (bal > 0.005) Text(mnyBase(bal), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: kBad)),
                  ])),
              if (photo != null) Padding(padding: const EdgeInsets.only(top: 12), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(photo!, height: 130, fit: BoxFit.cover))),
              if (invoicePhones().isNotEmpty || invoiceNote().isNotEmpty) ...[
                const Divider(height: 26),
                if (invoicePhones().isNotEmpty) Text(invoicePhones(), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                if (invoiceNote().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(invoiceNote(), textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5))),
              ],
            ])),
      ]),
    ));
  }
}

// ---------------- data, backup, import ----------------
class DataScreen extends StatefulWidget {
  const DataScreen({super.key});
  @override
  State<DataScreen> createState() => _DataState();
}

class _DataState extends State<DataScreen> {
  bool busy = false;

  Future<void> _exportCsv(String name, List<List<Object?>> rows) async {
    await shareBytes(context, utf8.encode(toCsv(rows)), '$name-${DateFormat('yyyyMMdd').format(DateTime.now())}.csv');
  }

  Future<void> customersCsv() => _exportCsv('customers', [
        [t('name'), t('meter'), t('phone'), t('amps'), t('last_reading'), t('billed'), t('collected'), t('balance')],
        for (final c in S.customers) [c.name, c.meterNo, c.phone, c.amps, c.lastValue, c.billed.toStringAsFixed(2), c.paid.toStringAsFixed(2), c.balance.toStringAsFixed(2)],
      ]);

  Future<void> readingsCsv() => _exportCsv('readings', [
        ['date', t('name'), t('meter'), t('previous'), t('current'), 'kWh', t('total')],
        for (final c in S.customers) for (final r in c.readings) [DateFormat('yyyy-MM-dd HH:mm').format(r.date), c.name, c.meterNo, r.previous, r.value, r.kwh, r.total.toStringAsFixed(2)],
      ]);

  Future<void> paymentsCsv() => _exportCsv('payments', [
        ['date', t('name'), t('amount'), 'currency', t('note')],
        for (final c in S.customers) for (final p in c.payments) [DateFormat('yyyy-MM-dd HH:mm').format(p.date), c.name, p.amount, p.currency, p.note],
      ]);

  Future<void> backup() async {
    final j = {
      'exported_at': DateTime.now().toIso8601String(),
      'business': S.business?.toJson(),
      'settings': S.settings.toJson(),
      'customers': [for (final c in S.customers) c.toJson()],
      'readings': [for (final c in S.customers) for (final r in c.readings) r.toJson()],
      'payments': [for (final p in S.payments) p.toJson()],
      'fuel': [for (final f in S.fuel) f.toJson()],
      'expenses': [for (final e in S.expenses) e.toJson()],
    };
    await shareBytes(context, utf8.encode(const JsonEncoder.withIndent(' ').convert(j)), 'backup-${S.business?.code ?? 'meter'}-${DateFormat('yyyyMMdd').format(DateTime.now())}.json');
  }

  Future<void> importCsv() async {
    final res = await FilePicker.pickFiles(type: FileType.any, withData: true);
    if (res == null || res.files.isEmpty || !mounted) return;
    final f = res.files.first;
    if (f.name.toLowerCase().endsWith('.xlsx') || f.name.toLowerCase().endsWith('.xls')) {
      toast(context, t('xlsx_hint'));
      return;
    }
    final bytes = f.bytes ?? await File(f.path!).readAsBytes();
    final rows = csvToCustomers(parseCsv(utf8.decode(bytes, allowMalformed: true)));
    if (rows.isEmpty) {
      toast(context, t('import_none'));
      return;
    }
    final existing = {for (final c in S.customers) '${c.name.toLowerCase()}|${c.meterNo}'};
    final fresh = <Customer>[];
    for (final r in rows) {
      if (existing.contains('${r['name']!.toLowerCase()}|${r['meter']}')) continue;
      fresh.add(Customer(
          id: newId(), name: r['name']!, meterNo: r['meter'] ?? '', phone: r['phone'] ?? '', startReading: parseNum(r['start'] ?? '') ?? 0,
          amps: parseNum(r['amps'] ?? '') ?? 0, openingBalance: parseNum(r['opening'] ?? '') ?? 0, assignedTo: S.readers.firstOrNull?.id ?? S.me?.id));
    }
    if (!mounted) return;
    if (fresh.isEmpty) {
      toast(context, t('import_dupes'));
      return;
    }
    if (!await confirm(context, '${t('import_q')} ${fresh.length}', ok: t('import'))) return;
    setState(() => busy = true);
    final e = await S.importCustomers(fresh);
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, e == null ? '${t('imported')} ${fresh.length}' : errText(e));
  }

  Widget _row(String icon, String title, String sub, VoidCallback onTap) => Panel(
      onTap: busy ? null : onTap,
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: kTeal.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)), child: Icon(ic(icon), color: kTeal, size: 21)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)), Text(sub, style: const TextStyle(color: kMuted, fontSize: 12.5))])),
        Icon(ic('chev'), color: kMuted, size: 18),
      ]));

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('data_backup'))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            secTitle(t('backup')),
            _row('shield', t('backup_json'), t('backup_hint'), backup),
            secTitle(t('export')),
            _row('download', t('export_customers'), 'CSV · Excel', customersCsv),
            _row('download', t('export_readings'), 'CSV · Excel', readingsCsv),
            _row('download', t('export_payments'), 'CSV · Excel', paymentsCsv),
            secTitle(t('import')),
            _row('upload', t('import_customers'), t('import_hint'), importCsv),
            secTitle(t('month_close')),
            _row('lock', t('month_close'), t('month_close_hint'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CloseScreen()))),
            secTitle(t('audit')),
            _row('history', t('audit_log'), t('audit_hint'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuditScreen()))),
            if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          ]),
        ),
      );
}

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});
  @override
  State<AuditScreen> createState() => _AuditState();
}

class _AuditState extends State<AuditScreen> {
  List<Map<String, dynamic>>? rows;
  @override
  void initState() {
    super.initState();
    S.loadAudit().then((r) {
      if (mounted) setState(() => rows = r);
    });
  }

  String _line(Map<String, dynamic> r) {
    final d = Map<String, dynamic>.from(r['detail'] ?? {});
    final who = d['customer'] ?? '';
    switch ('${r['entity']}:${r['action']}') {
      case 'reading:edit':
        return '$who: ${d['old_value']} → ${d['new_value']}';
      case 'reading:delete':
        return '$who: ${d['value']}';
      case 'payment:add':
        return '$who: ${d['amount']} ${d['currency']}';
      case 'payment:delete':
        return '${d['amount']} ${d['currency']}';
      case 'month:close':
        return '${d['month']}  ${fmtNum((d['profit'] ?? 0) as num, dec: 0)}';
      case 'month:reopen':
        return '${d['month']}';
      case 'customers:import':
        return '${d['count']}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('audit_log'))),
          body: rows == null
              ? const Center(child: CircularProgressIndicator())
              : rows!.isEmpty
                  ? emptyState(ic('history'), t('audit_none'))
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                      for (final r in rows!)
                        Panel(
                            child: Row(children: [
                          Icon(r['action'] == 'delete' ? ic('trash') : r['action'] == 'edit' ? ic('edit') : ic('plus'), size: 19, color: r['action'] == 'delete' ? kBad : kTeal),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${t('a_${r['entity']}')} · ${t('a_${r['action']}')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (_line(r).isNotEmpty) Text(_line(r), style: const TextStyle(color: kMuted, fontSize: 13.5)),
                          ])),
                          Text(DateFormat('MM-dd HH:mm').format(DateTime.parse(r['at']).toLocal()), style: const TextStyle(color: kMuted, fontSize: 12.5)),
                        ])),
                    ]),
        ),
      );
}

class CloseScreen extends StatefulWidget {
  const CloseScreen({super.key});
  @override
  State<CloseScreen> createState() => _CloseState();
}

class _CloseState extends State<CloseScreen> {
  Future<void> toggle(String m, bool closed) async {
    if (!await confirm(context, closed ? t('reopen_q') : t('close_q'), ok: closed ? t('reopen') : t('close'))) return;
    final e = closed ? await S.reopenMonth(m) : await S.closeMonth(m);
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('month_close'))),
          body: ListenableBuilder(
            listenable: S,
            builder: (_, __) {
              final now = Store.ym(DateTime.now());
              return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                Text(t('month_close_hint'), style: const TextStyle(color: kMuted, fontSize: 13.5, height: 1.5)),
                const SizedBox(height: 8),
                if (S.months.isEmpty) emptyState(ic('calendar'), t('no_readings')),
                for (final m in S.months) _tile(m, S.closings.where((c) => c.month == m).firstOrNull, m == now),
              ]);
            },
          ),
        ),
      );

  Widget _tile(String m, Closing? cl, bool current) {
    final closed = cl != null;
    final s = closed ? cl.summary : S.monthSummary(m);
    num n(String k) => (s[k] ?? 0) as num;
    final usd = S.settings.usd;
    String money(num v) => fmtMoney(v, usd: usd);
    return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(closed ? ic('lock') : ic('calendar'), size: 20, color: closed ? kGood : kTeal),
        const SizedBox(width: 10),
        Expanded(child: Text(m, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
        Pill(closed ? t('closed') : current ? t('open_now') : t('open'), closed ? kGood : kWarn),
      ]),
      const SizedBox(height: 8),
      Kv(t('billed'), money(n('billed'))),
      Kv(t('collected'), money(n('collected')), color: kGood),
      Kv(t('fuel_cost'), money(n('fuel_cost'))),
      Kv(t('other_exp'), money(n('expenses'))),
      Kv(n('profit') >= 0 ? t('net_profit') : t('net_loss'), money(n('profit')), bold: true, color: n('profit') >= 0 ? kGood : kBad),
      const SizedBox(height: 6),
      OutlinedButton.icon(
          onPressed: () => toggle(m, closed),
          icon: Icon(closed ? ic('play') : ic('lock'), size: 18),
          label: Text(closed ? t('reopen') : t('close_month'))),
    ]));
  }
}
