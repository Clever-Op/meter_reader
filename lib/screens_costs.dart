import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'logic.dart';
import 'models.dart';
import 'charts.dart';
import 'ui.dart';

const expenseCats = ['salary', 'maintenance', 'parts', 'rent', 'transport', 'other'];
String catName(String c) => expenseCats.contains(c) ? t('cat_$c') : c;

String _money(num v) => fmtMoney(v, usd: S.settings.usd);

// ================= costs tab =================
class CostsTab extends StatefulWidget {
  const CostsTab({super.key});
  @override
  State<CostsTab> createState() => _CostsTabState();
}

class _CostsTabState extends State<CostsTab> {
  int seg = 0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) => RefreshIndicator(
          onRefresh: () async => S.sync(),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            Row(children: [
              Expanded(child: Text(t('costs'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
              FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => seg == 0 ? FuelForm.open(context) : ExpenseForm.open(context),
                  icon: Icon(ic('plus'), size: 18),
                  label: Text(seg == 0 ? t('add_fuel') : t('add_expense'))),
            ]),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(selectedBackgroundColor: kTeal.withValues(alpha: .12), selectedForegroundColor: kTeal, textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700)),
              segments: [ButtonSegment(value: 0, label: Text(t('diesel')), icon: Icon(ic('fuel'), size: 16)), ButtonSegment(value: 1, label: Text(t('expenses')), icon: Icon(ic('receipt'), size: 16))],
              selected: {seg},
              onSelectionChanged: (s) => setState(() => seg = s.first),
            ),
            const SizedBox(height: 12),
            if (seg == 0) ..._fuel(context) else ..._exp(context),
          ]),
        ),
      );

  List<Widget> _fuel(BuildContext context) {
    if (S.fuel.isEmpty) return [emptyState(ic('fuel'), t('no_fuel'))];
    final l = S.fuel.fold<double>(0, (a, f) => a + f.liters);
    final c = S.fuel.fold<double>(0, (a, f) => a + f.cost);
    return [
      Row(children: [
        Expanded(child: Stat(t('total_liters'), '${fmtNum(l, dec: 0)} L', icon: ic('fuel'))),
        const SizedBox(width: 10),
        Expanded(child: Stat(t('total_cost'), _money(c), icon: ic('wallet'))),
      ]),
      const SizedBox(height: 10),
      for (final f in S.fuel)
        Panel(
            onTap: () => FuelForm.open(context, f: f),
            child: Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${fmtNum(f.liters, dec: f.liters == f.liters.roundToDouble() ? 0 : 1)} L  ×  ${_money(f.pricePerLiter)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 2),
                Text([DateFormat('yyyy-MM-dd').format(f.date), if (f.supplier.isNotEmpty) f.supplier].join(' · '), style: const TextStyle(color: kMuted, fontSize: 13.5)),
              ])),
              Text(_money(f.cost), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ])),
    ];
  }

  List<Widget> _exp(BuildContext context) {
    if (S.expenses.isEmpty) return [emptyState(ic('receipt'), t('no_expenses'))];
    final c = S.expenses.fold<double>(0, (a, f) => a + f.amount);
    return [
      Stat(t('total_cost'), _money(c), icon: ic('wallet')),
      const SizedBox(height: 10),
      for (final f in S.expenses)
        Panel(
            onTap: () => ExpenseForm.open(context, f: f),
            child: Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(catName(f.category), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 2),
                Text([DateFormat('yyyy-MM-dd').format(f.date), if (f.note.isNotEmpty) f.note].join(' · '), style: const TextStyle(color: kMuted, fontSize: 13.5)),
              ])),
              Text(_money(f.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ])),
    ];
  }
}

Future<DateTime?> pickDate(BuildContext c, DateTime init) =>
    showDatePicker(context: c, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 1)));

class FuelForm extends StatefulWidget {
  const FuelForm({super.key, this.f});
  final FuelRec? f;
  static void open(BuildContext c, {FuelRec? f}) => showModalBottomSheet(
      context: c, isScrollControlled: true, backgroundColor: Colors.white, builder: (_) => FuelForm(f: f));
  @override
  State<FuelForm> createState() => _FuelFormState();
}

class _FuelFormState extends State<FuelForm> {
  late final liters = TextEditingController(text: widget.f == null ? '' : '${widget.f!.liters}');
  late final price = TextEditingController(text: widget.f == null ? '' : '${widget.f!.pricePerLiter}');
  late final supplier = TextEditingController(text: widget.f?.supplier);
  late DateTime date = widget.f?.date ?? DateTime.now();
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final l = parseNum(liters.text), p = parseNum(price.text);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.f == null ? t('add_fuel') : t('edit'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            OutlinedButton.icon(
                onPressed: () async {
                  final d = await pickDate(context, date);
                  if (d != null) setState(() => date = d);
                },
                icon: Icon(ic('calendar'), size: 18),
                label: Text(DateFormat('yyyy-MM-dd').format(date))),
            const SizedBox(height: 12),
            Fld(liters, t('liters'), num: true, suffix: 'L', onChanged: (_) => setState(() {})),
            Fld(price, t('price_liter'), num: true, onChanged: (_) => setState(() {})),
            Fld(supplier, t('supplier')),
            if (l != null && p != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Kv(t('total_cost'), _money(l * p), bold: true, color: kTeal)),
            FilledButton(
                onPressed: busy || l == null || p == null || l <= 0
                    ? null
                    : () async {
                        setState(() => busy = true);
                        final f = widget.f ?? FuelRec(id: newId(), date: date, liters: l, pricePerLiter: p);
                        f.date = date;
                        f.liters = l;
                        f.pricePerLiter = p;
                        f.supplier = supplier.text.trim();
                        final e = await S.saveFuel(f, isNew: widget.f == null);
                        if (!context.mounted) return;
                        if (e != null) {
                          setState(() => busy = false);
                          toast(context, errText(e));
                        } else {
                          Navigator.pop(context);
                        }
                      },
                child: Text(t('save'))),
            if (widget.f != null)
              TextButton(
                  onPressed: () async {
                    if (!await confirm(context, t('delete_q'))) return;
                    final e = await S.deleteFuel(widget.f!);
                    if (!context.mounted) return;
                    if (e != null) {
                      toast(context, errText(e));
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  child: Text(t('delete'), style: const TextStyle(color: kBad))),
          ]),
        ),
      ),
    );
  }
}

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({super.key, this.f});
  final ExpenseRec? f;
  static void open(BuildContext c, {ExpenseRec? f}) => showModalBottomSheet(
      context: c, isScrollControlled: true, backgroundColor: Colors.white, builder: (_) => ExpenseForm(f: f));
  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  late final amount = TextEditingController(text: widget.f == null ? '' : '${widget.f!.amount}');
  late final note = TextEditingController(text: widget.f?.note);
  late DateTime date = widget.f?.date ?? DateTime.now();
  late String cat = widget.f?.category ?? 'maintenance';
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final a = parseNum(amount.text);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.f == null ? t('add_expense') : t('edit'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final c in expenseCats)
                ChoiceChip(
                    label: Text(t('cat_$c')),
                    selected: cat == c,
                    selectedColor: kTeal.withValues(alpha: .14),
                    onSelected: (_) => setState(() => cat = c)),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(
                onPressed: () async {
                  final d = await pickDate(context, date);
                  if (d != null) setState(() => date = d);
                },
                icon: Icon(ic('calendar'), size: 18),
                label: Text(DateFormat('yyyy-MM-dd').format(date))),
            const SizedBox(height: 12),
            Fld(amount, t('amount'), num: true, onChanged: (_) => setState(() {})),
            Fld(note, t('note')),
            FilledButton(
                onPressed: busy || a == null
                    ? null
                    : () async {
                        setState(() => busy = true);
                        final f = widget.f ?? ExpenseRec(id: newId(), date: date, category: cat, amount: a);
                        f.date = date;
                        f.category = cat;
                        f.amount = a;
                        f.note = note.text.trim();
                        final e = await S.saveExpense(f, isNew: widget.f == null);
                        if (!context.mounted) return;
                        if (e != null) {
                          setState(() => busy = false);
                          toast(context, errText(e));
                        } else {
                          Navigator.pop(context);
                        }
                      },
                child: Text(t('save'))),
            if (widget.f != null)
              TextButton(
                  onPressed: () async {
                    if (!await confirm(context, t('delete_q'))) return;
                    final e = await S.deleteExpense(widget.f!);
                    if (!context.mounted) return;
                    if (e != null) {
                      toast(context, errText(e));
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  child: Text(t('delete'), style: const TextStyle(color: kBad))),
          ]),
        ),
      ),
    );
  }
}

// ================= reports =================
class ReportsTab extends StatefulWidget {
  const ReportsTab({super.key});
  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  int mode = 0; // 0 month, 1 year, 2 all
  MonthKey mk = MonthKey.of(DateTime.now());
  int year = DateTime.now().year;

  List<ReportInput> get sales => [
        for (final c in S.customers) for (final r in c.readings) if (!r.pending) ReportInput(r.date, r.total, r.kwh)
      ];
  List<ReportInput> get fuel => [for (final f in S.fuel) ReportInput(f.date, f.cost, f.liters)];
  List<ReportInput> get exps => [for (final e in S.expenses) ReportInput(e.date, e.amount, 0, e.category)];

  Report rep(DateTime a, DateTime b) => buildReport(a, b, sales: sales, fuel: fuel, expenses: exps);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          late DateTime a, b;
          late String label;
          if (mode == 0) {
            a = DateTime(mk.y, mk.m);
            b = DateTime(mk.y, mk.m + 1);
            label = DateFormat.yMMMM(S.lang).format(a);
          } else if (mode == 1) {
            a = DateTime(year);
            b = DateTime(year + 1);
            label = '$year';
          } else {
            a = DateTime(2000);
            b = DateTime(2100);
            label = t('all_time');
          }
          final r = rep(a, b);
          final good = r.profit >= 0;
          final col = good ? kGood : kBad;
          return RefreshIndicator(
            onRefresh: () async => S.sync(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              Text(t('reports'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(selectedBackgroundColor: kTeal.withValues(alpha: .12), selectedForegroundColor: kTeal, textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700)),
                segments: [ButtonSegment(value: 0, label: Text(t('month'))), ButtonSegment(value: 1, label: Text(t('year'))), ButtonSegment(value: 2, label: Text(t('all')))],
                selected: {mode},
                onSelectionChanged: (s) => setState(() => mode = s.first),
              ),
              if (mode < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    IconButton(onPressed: () => setState(() => mode == 0 ? mk = mk.add(-1) : year--), icon: Icon(rtl ? ic('chev') : ic('back'))),
                    Expanded(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                    IconButton(onPressed: () => setState(() => mode == 0 ? mk = mk.add(1) : year++), icon: Icon(rtl ? ic('back') : ic('chev'))),
                  ]),
                )
              else
                const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: col.withValues(alpha: .09), borderRadius: BorderRadius.circular(16), border: Border.all(color: col.withValues(alpha: .25))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Icon(ic('trend'), size: 18, color: col), const SizedBox(width: 8), Text(good ? t('net_profit') : t('net_loss'), style: TextStyle(color: col, fontWeight: FontWeight.w700))]),
                  const SizedBox(height: 6),
                  Text(_money(r.profit), style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: col)),
                  if (r.revenue > 0) Text('${t('margin')} ${r.margin.toStringAsFixed(1)}%', style: TextStyle(color: col, fontSize: 14)),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Stat(t('revenue'), _money(r.revenue), icon: ic('wallet'))),
                const SizedBox(width: 10),
                Expanded(child: Stat(t('costs_total'), _money(r.costs), icon: ic('receipt'))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Stat(t('kwh_sold'), fmtNum(r.kwh, dec: 0), icon: ic('zap'))),
                const SizedBox(width: 10),
                Expanded(child: Stat(t('liters_bought'), '${fmtNum(r.liters, dec: 0)} L', icon: ic('fuel'))),
              ]),
              secTitle(t('buy_vs_sell')),
              Panel(
                  child: Column(children: [
                Kv(t('avg_buy'), r.liters > 0 ? _money(r.avgBuy) : '-'),
                Kv(t('avg_sell'), r.kwh > 0 ? _money(r.avgSell) : '-'),
                Kv(t('kwh_per_liter'), r.liters > 0 ? r.kwhPerLiter.toStringAsFixed(2) : '-'),
                Kv(t('fuel_cost'), _money(r.fuelCost)),
                Kv(t('other_exp'), _money(r.otherExp)),
                Kv(t('fuel_share'), r.revenue > 0 ? '${(r.fuelCost / r.revenue * 100).toStringAsFixed(0)}%' : '-'),
              ])),
              if (r.byCat.isNotEmpty) ...[
                secTitle(t('exp_by_cat')),
                Panel(
                    child: Column(children: [
                  for (final e in (r.byCat.entries.toList()..sort((x, y) => y.value.compareTo(x.value))))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(children: [
                        Row(children: [Expanded(child: Text(catName(e.key))), Text(_money(e.value), style: const TextStyle(fontWeight: FontWeight.w700))]),
                        const SizedBox(height: 5),
                        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: r.otherExp > 0 ? e.value / r.otherExp : 0, minHeight: 6, color: kTeal, backgroundColor: kBg)),
                      ]),
                    )
                ])),
              ],
              secTitle(t('kwh_trend')),
              Panel(child: _kwhTrend()),
              secTitle(t('collection')),
              Panel(child: _collection()),
              secTitle(t('top_consumers')),
              Panel(child: _top()),
              secTitle(t('last6')),
              Panel(child: _chart()),
              const SizedBox(height: 4),
              Text(t('rev_note'), style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
            ]),
          );
        },
      );

  Widget _kwhTrend() {
    final now = MonthKey.of(DateTime.now());
    final ms = [for (var i = 11; i >= 0; i--) now.add(-i)];
    final vals = [for (final m in ms) rep(DateTime(m.y, m.m), DateTime(m.y, m.m + 1)).kwh];
    return TrendChart(values: vals, labels: [for (final m in ms) '${m.m}']);
  }

  Widget _collection() {
    final billed = S.customers.fold(0.0, (a, c) => a + c.billed + c.openingBalance);
    final paid = S.customers.fold(0.0, (a, c) => a + c.paid);
    final due = S.customers.fold(0.0, (a, c) => a + (c.balance > 0 ? c.balance : 0));
    final rate = billed > 0 ? paid / billed : 0.0;
    return Row(children: [
      Donut(value: rate, label: '${(rate * 100).toStringAsFixed(0)}%'),
      const SizedBox(width: 18),
      Expanded(child: Column(children: [Kv(t('billed'), _money(billed)), Kv(t('collected'), _money(paid)), Kv(t('balance'), _money(due), color: due > 0 ? kBad : null)])),
    ]);
  }

  Widget _top() {
    final now = DateTime.now();
    final items = <(String, double)>[];
    for (final c in S.customers) {
      final k = c.readings.where((r) => r.date.year == now.year && r.date.month == now.month).fold(0.0, (a, r) => a + r.kwh);
      if (k > 0) items.add((c.name, k));
    }
    items.sort((a, b) => b.$2.compareTo(a.$2));
    final top = items.take(5).toList();
    if (top.isEmpty) return Text(t('no_data'), style: const TextStyle(color: kMuted));
    final mx = top.first.$2;
    return Column(children: [
      for (final e in top)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(children: [
              Row(children: [Expanded(child: Text(e.$1)), Text('${fmtNum(e.$2, dec: 0)} kWh', style: const TextStyle(fontWeight: FontWeight.w700))]),
              const SizedBox(height: 4),
              ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: e.$2 / mx, minHeight: 7, color: kAmber, backgroundColor: kBg)),
            ])),
    ]);
  }

  Widget _chart() {
    final now = MonthKey.of(DateTime.now());
    final ms = [for (var i = 5; i >= 0; i--) now.add(-i)];
    final rs = [for (final m in ms) rep(DateTime(m.y, m.m), DateTime(m.y, m.m + 1))];
    var mx = 1.0;
    for (final r in rs) {
      if (r.revenue > mx) mx = r.revenue;
      if (r.costs > mx) mx = r.costs;
    }
    return SizedBox(
      height: 150,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 6; i++)
          Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
              _bar(rs[i].revenue / mx, kTeal),
              const SizedBox(width: 3),
              _bar(rs[i].costs / mx, const Color(0xFFD4A24C)),
            ])),
            const SizedBox(height: 6),
            Text(DateFormat.MMM(S.lang).format(DateTime(ms[i].y, ms[i].m)), style: const TextStyle(fontSize: 11.5, color: kMuted)),
          ])),
      ]),
    );
  }

  Widget _bar(double f, Color c) => Container(width: 12, height: 4 + 110 * f.clamp(0, 1), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)));
}
