import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'logic.dart';
import 'models.dart';
import 'ui.dart';

/// Amount in the base currency, plus the other currency when "show both" is on.
String mny(num v) {
  final s = S.settings;
  final main = fmtMoney(v, usd: s.usd);
  if (!s.showBoth || s.lbpRate <= 0) return main;
  final other = s.usd ? fmtMoney(v * s.lbpRate, usd: false) : fmtMoney(v / s.lbpRate, usd: true);
  return '$main ($other)';
}

String mnyBase(num v) => fmtMoney(v, usd: S.settings.usd);
String mnyAlt(num v) {
  final s = S.settings;
  if (!s.showBoth || s.lbpRate <= 0) return '';
  return s.usd ? fmtMoney(v * s.lbpRate, usd: false) : fmtMoney(v / s.lbpRate, usd: true);
}

String waPhone(String raw) {
  var p = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (p.startsWith('+')) p = p.substring(1);
  if (p.startsWith('00')) p = p.substring(2);
  if (p.startsWith('0')) p = '961${p.substring(1)}';
  return p;
}

bool get isDemo => S.business?.code.toLowerCase() == 'demo';

Future<void> openWa(BuildContext context, Customer c, String text) async {
  if (isDemo) {
    // Demo tenant: numbers are fake. Never open a chat with them; use the
    // share sheet, which has no destination, so nothing is sent by accident.
    toast(context, t('demo_notice'));
    await SharePlus.instance.share(ShareParams(text: text));
    return;
  }
  final p = waPhone(c.phone);
  if (p.isEmpty) {
    toast(context, t('no_phone'));
    return;
  }
  final ok = await launchUrl(Uri.parse('https://wa.me/$p?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, t('wa_fail'));
}

String reminderText(Customer c) {
  final ar = S.settings.billLang == 'ar';
  final b = mny(c.balance);
  return ar
      ? 'مرحبا ${c.name}،\nتذكير بالمبلغ المستحق لفاتورة المولدة: $b\nشكراً لك'
      : 'Hello ${c.name},\nReminder: your generator balance due is $b.\nThank you';
}

String receiptText(Customer c, Payment p) {
  final ar = S.settings.billLang == 'ar';
  final paid = p.currency == 'LBP' ? fmtMoney(p.amount, usd: false) : fmtMoney(p.amount, usd: true);
  final d = DateFormat('yyyy-MM-dd').format(p.date);
  return ar
      ? 'إيصال دفع\n${c.name}\nالتاريخ: $d\nالمبلغ المدفوع: $paid\nالرصيد المتبقي: ${mny(c.balance)}\nشكراً لك'
      : 'Payment receipt\n${c.name}\nDate: $d\nPaid: $paid\nBalance remaining: ${mny(c.balance)}\nThank you';
}

class PaySheet extends StatefulWidget {
  const PaySheet(this.c, {super.key});
  final Customer c;
  @override
  State<PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<PaySheet> {
  final amount = TextEditingController();
  final note = TextEditingController();
  late String cur = S.settings.usd ? 'USD' : 'LBP';
  bool busy = false;

  void fillFull() {
    final b = widget.c.balance;
    if (b <= 0) return;
    final v = cur == (S.settings.usd ? 'USD' : 'LBP')
        ? b
        : (S.settings.usd ? b * S.settings.lbpRate : b / S.settings.lbpRate);
    amount.text = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  }

  Future<void> save() async {
    final v = parseNum(amount.text);
    if (v == null || v <= 0) {
      toast(context, t('e_fill'));
      return;
    }
    setState(() => busy = true);
    final ctx = context;
    final e = await S.addPayment(widget.c, v, cur, note.text.trim());
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      toast(context, errText(e));
      return;
    }
    final c = S.customers.firstWhere((x) => x.id == widget.c.id);
    final p = c.payments.first;
    Navigator.pop(context);
    toast(context, t('saved'));
    if (c.phone.isNotEmpty && ctx.mounted && await confirm(ctx, t('send_receipt_q'))) {
      if (ctx.mounted) await openWa(ctx, c, receiptText(c, p));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('add_payment'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text('${c.name} · ${t('balance')}: ${mny(c.balance)}', style: const TextStyle(color: kMuted)),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 'USD', label: Text('USD \$')), ButtonSegment(value: 'LBP', label: Text('ل.ل LBP'))],
              selected: {cur},
              onSelectionChanged: (s) => setState(() => cur = s.first),
            ),
            const SizedBox(height: 12),
            Fld(amount, t('amount'), num: true),
            Align(alignment: AlignmentDirectional.centerStart, child: TextButton(onPressed: fillFull, child: Text(t('pay_full')))),
            Fld(note, t('note')),
            const SizedBox(height: 8),
            FilledButton(onPressed: busy ? null : save, child: Text(t('save'))),
          ]),
        ),
      ),
    );
  }
}

class PaymentsList extends StatelessWidget {
  const PaymentsList(this.c, {super.key});
  final Customer c;
  @override
  Widget build(BuildContext context) {
    if (c.payments.isEmpty) return emptyState(ic('wallet'), t('no_pay'));
    return Column(children: [
      for (final p in c.payments)
        Panel(
            onTap: S.isOwner
                ? () async {
                    if (await confirm(context, t('delete_pay_q'))) {
                      final e = await S.deletePayment(p);
                      if (e != null && context.mounted) toast(context, errText(e));
                    }
                  }
                : null,
            child: Row(children: [
              Icon(ic('check'), color: kGood, size: 20),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(DateFormat('yyyy-MM-dd  HH:mm').format(p.date), style: const TextStyle(fontWeight: FontWeight.w700)),
                if (p.note.isNotEmpty) Text(p.note, style: const TextStyle(color: kMuted, fontSize: 13.5)),
              ])),
              Text(fmtMoney(p.amount, usd: p.currency == 'USD'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: kGood)),
            ])),
    ]);
  }
}

/// Owner tab: collected vs due, unpaid list with one-tap reminders.
class CollectTab extends StatelessWidget {
  const CollectTab({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final owing = [for (final c in S.customers) if (c.balance > 0.005) c]..sort((a, b) => b.balance.compareTo(a.balance));
          final billed = S.totalBilled, paid = S.totalPaid;
          return RefreshIndicator(
            onRefresh: () async => await S.sync(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
              HeroCard(
                  label: t('outstanding'),
                  value: mnyBase(S.totalDue),
                  progress: billed > 0 ? paid / billed : 0,
                  sub: '${t('collected')} ${mnyBase(paid)}   ${t('billed')} ${mnyBase(billed)}${mnyAlt(S.totalDue).isEmpty ? '' : '\n≈ ${mnyAlt(S.totalDue)}'}'),
              Row(children: [
                Expanded(child: Stat(t('unpaid_count'), '${owing.length}', icon: ic('alert'), color: kBad)),
                const SizedBox(width: 10),
                Expanded(child: Stat(t('collected_pct'), billed > 0 ? '${(paid / billed * 100).clamp(0, 100).toStringAsFixed(0)}%' : '-', icon: ic('check'), color: kGood)),
              ]),
              secTitle(t('unpaid_list')),
              if (owing.isEmpty) emptyState(ic('check'), t('all_paid')),
              for (final c in owing)
                Panel(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerPay(c.id))),
                    child: Row(children: [
                      Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        Text(c.paid > 0 ? t('partial') : t('unpaid'), style: TextStyle(color: c.paid > 0 ? kWarn : kBad, fontSize: 13)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(mnyBase(c.balance), style: const TextStyle(fontWeight: FontWeight.w800, color: kBad, fontSize: 16)),
                        if (mnyAlt(c.balance).isNotEmpty) Text(mnyAlt(c.balance), style: const TextStyle(color: kMuted, fontSize: 12)),
                      ]),
                      IconButton(
                          tooltip: t('send_reminder'),
                          icon: Icon(ic('send'), size: 20, color: kTeal),
                          onPressed: () => openWa(context, c, reminderText(c))),
                    ])),
            ]),
          );
        },
      );
}

class CustomerPay extends StatelessWidget {
  const CustomerPay(this.id, {super.key});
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
              appBar: AppBar(title: Text(c.name)),
              body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                BalancePanel(c),
                secTitle(t('payments_hist')),
                PaymentsList(c),
              ]),
            ),
          );
        },
      );
}

class BalancePanel extends StatelessWidget {
  const BalancePanel(this.c, {super.key});
  final Customer c;
  @override
  Widget build(BuildContext context) {
    final b = c.balance;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
          child: Column(children: [
        if (c.openingBalance != 0) Kv(t('opening_balance'), mny(c.openingBalance)),
        Kv(t('billed'), mny(c.billed)),
        Kv(t('collected'), mny(c.paid), color: kGood),
        Kv(t('balance'), mny(b), bold: true, color: b > 0.005 ? kBad : kGood),
      ])),
      if (S.isOwner) ...[
        FilledButton.icon(
            onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.white, builder: (_) => PaySheet(c)),
            icon: Icon(ic('wallet'), size: 20),
            label: Text(t('add_payment'))),
        if (b > 0.005 && c.phone.isNotEmpty) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: () => openWa(context, c, reminderText(c)), icon: Icon(ic('send'), size: 18), label: Text(t('send_reminder'))),
        ],
      ],
    ]);
  }
}

Future<void> copyText(BuildContext context, String s) async {
  await Clipboard.setData(ClipboardData(text: s));
  if (context.mounted) toast(context, t('copied'));
}
