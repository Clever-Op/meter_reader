import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'logic.dart';
import 'models.dart';
import 'push.dart';
import 'screens_pay.dart' show waPhone;
import 'screens_tools.dart' show shareBytes;
import 'screens_settings.dart';
import 'ui.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int i = 0;
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SafeArea(child: IndexedStack(index: i, children: const [BusinessesTab(), SettingsTab(admin: true)])),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
            child: NavigationBar(selectedIndex: i, onDestinationSelected: (v) => setState(() => i = v), destinations: [
              NavigationDestination(icon: Icon(ic('building')), label: t('businesses')),
              NavigationDestination(icon: Icon(ic('cog')), label: t('settings')),
            ]),
          ),
        ),
      );
}

(String, Color) statusOf(Business b) {
  if (b.status != 'active') return (t('st_suspended'), kBad);
  if (b.expired) return (t('st_expired'), kBad);
  if (b.inGrace) return (t('in_grace'), kWarn);
  final d = b.daysLeft;
  if (d != null && d <= 5) return (t('st_soon'), kWarn);
  return (t('st_active'), kGood);
}

class BusinessesTab extends StatefulWidget {
  const BusinessesTab({super.key});
  @override
  State<BusinessesTab> createState() => _BusinessesTabState();
}

class _BusinessesTabState extends State<BusinessesTab> {
  final q = TextEditingController();
  String filter = 'all'; // all | soon | expired | suspended
  bool byExpiry = true;

  bool _soon(Business b) => b.status == 'active' && !b.expired && b.expiresAt != null && (b.daysLeft ?? 99) <= 5;

  List<Business> _view() {
    final k = q.text.trim().toLowerCase();
    var l = S.adminBiz.where((b) {
      if (k.isNotEmpty && !('${b.name} ${b.code} ${b.ownerUsername}'.toLowerCase().contains(k))) return false;
      return switch (filter) {
        'soon' => _soon(b) || b.inGrace,
        'expired' => b.expired,
        'suspended' => b.status != 'active',
        _ => true,
      };
    }).toList();
    if (byExpiry) {
      // earliest expiry first, businesses without expiry last
      l.sort((a, b) {
        if (a.expiresAt == null && b.expiresAt == null) return 0;
        if (a.expiresAt == null) return 1;
        if (b.expiresAt == null) return -1;
        return a.expiresAt!.compareTo(b.expiresAt!);
      });
    } else {
      l.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final all = S.adminBiz;
          final l = _view();
          final active = all.where((b) => b.usable).length;
          final paid = all.fold<double>(0, (a, b) => a + b.paidTotal);
          return RefreshIndicator(
            onRefresh: () async => S.sync(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
              Row(children: [
                Expanded(child: Text(t('businesses'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                IconButton(
                    tooltip: t('push_admin'),
                    onPressed: () async {
                      await Push.register(S, ask: true);
                      if (context.mounted) toast(context, switch (Push.status) { 'on' => t('push_on'), 'denied' => t('push_denied'), 'no_config' => t('push_noconfig'), _ => t('push_off') });
                    },
                    icon: Icon(ic('bell'), size: 22)),
                IconButton(
                    tooltip: t('pay_log'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PaymentLogScreen())),
                    icon: Icon(ic('receipt'), size: 22)),
                FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewBusiness())),
                    icon: Icon(ic('plus'), size: 18),
                    label: Text(t('add'))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Stat(t('active_biz'), '$active / ${all.length}', icon: ic('check'))),
                const SizedBox(width: 10),
                Expanded(child: Stat(t('collected'), fmtMoneyPlain(paid), icon: ic('wallet'))),
              ]),
              const SizedBox(height: 12),
              TextField(
                  controller: q,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(hintText: t('search'), prefixIcon: Icon(ic('search'), size: 20))),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final f in const ['all', 'soon', 'expired', 'suspended'])
                  ChoiceChip(label: Text(t(switch (f) { 'all' => 'f_all', 'soon' => 'f_soon', 'expired' => 'f_expired', _ => 'f_suspended' })), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
                ActionChip(
                    avatar: Icon(ic('calendar'), size: 16),
                    label: Text(byExpiry ? t('sort_expiry') : t('sort_new')),
                    onPressed: () => setState(() => byExpiry = !byExpiry)),
              ]),
              const SizedBox(height: 12),
              if (all.isEmpty) emptyState(ic('building'), t('no_biz')) else if (l.isEmpty) emptyState(ic('search'), t('no_match')),
              for (final b in l) _tile(context, b),
            ]),
          );
        },
      );

  Widget _tile(BuildContext context, Business b) {
    final (st, col) = statusOf(b);
    return Panel(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BusinessScreen(b.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
          Pill(st, col),
        ]),
        const SizedBox(height: 4),
        Text('${b.code}  ·  ${b.ownerUsername}', style: const TextStyle(color: kMuted, fontSize: 13.5)),
        const SizedBox(height: 8),
        Text(
            '${t('valid_until')}: ${b.expiresAt == null ? t('no_expiry') : DateFormat('yyyy-MM-dd').format(b.expiresAt!)}   ·   ${b.customers} ${t('customers')}   ·   ${b.readers} ${t('readers')}',
            style: const TextStyle(fontSize: 13.5)),
      ]),
    );
  }
}

/// Arabic reminder the admin sends himself from WhatsApp (wa.me opens a chat, nothing is sent by the app).
String renewalText(Business b) {
  final d = b.expiresAt == null ? '' : DateFormat('yyyy-MM-dd').format(b.expiresAt!);
  return b.expiresAt != null && b.expiresAt!.isBefore(DateTime.now())
      ? 'مرحبا ${b.name}،\nانتهى اشتراكك في CleverOp بتاريخ $d. للتجديد تواصل معنا.\nشكراً لك'
      : 'مرحبا ${b.name}،\nتذكير: اشتراكك في CleverOp بينتهي بتاريخ $d. للتجديد تواصل معنا.\nشكراً لك';
}

const kMethods = ['cash', 'whish', 'omt', 'bank', 'other'];

class PaymentLogScreen extends StatefulWidget {
  const PaymentLogScreen({super.key});
  @override
  State<PaymentLogScreen> createState() => _PaymentLogScreenState();
}

class _PaymentLogScreenState extends State<PaymentLogScreen> {
  List<Renewal>? rows;
  @override
  void initState() {
    super.initState();
    S.adminAllRenewals().then((r) {
      if (mounted) setState(() => rows = r);
    });
  }

  String _name(String id) => S.adminBiz.where((b) => b.id == id).firstOrNull?.name ?? '';
  String _code(String id) => S.adminBiz.where((b) => b.id == id).firstOrNull?.code ?? '';

  Future<void> _export() async {
    final r = rows ?? [];
    final data = <List<Object?>>[
      ['date', 'business_id', 'business', 'days', 'amount', 'currency', 'method', 'note'],
      for (final x in r) [DateFormat('yyyy-MM-dd').format(x.at), _code(x.businessId), _name(x.businessId), x.days, x.amount ?? '', x.currency, x.method, x.note],
    ];
    await shareBytes(context, utf8.encode(toCsv(data)), 'payments-${DateFormat('yyyyMMdd').format(DateTime.now())}.csv');
  }

  @override
  Widget build(BuildContext context) {
    final r = rows;
    // month -> currency -> total
    final months = <String, Map<String, double>>{};
    for (final x in r ?? <Renewal>[]) {
      if (x.amount == null) continue;
      final m = DateFormat('yyyy-MM').format(x.at);
      months.putIfAbsent(m, () => {});
      months[m]![x.currency] = (months[m]![x.currency] ?? 0) + x.amount!;
    }
    final keys = months.keys.toList()..sort((a, b) => b.compareTo(a));
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(t('pay_log')), actions: [IconButton(icon: Icon(ic('download'), size: 22), tooltip: t('export_log'), onPressed: r == null || r.isEmpty ? null : _export)]),
        body: r == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (r.isEmpty) emptyState(ic('receipt'), t('no_payments')),
                for (final m in keys) ...[
                  secTitle('$m  ·  ${t('month_total')}'),
                  Panel(
                      pad: 12,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final c in months[m]!.entries)
                          Text(c.key == 'USD' ? fmtMoneyPlain(c.value) : '${NumberFormat('#,##0').format(c.value)} LBP', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ])),
                  for (final x in r.where((x) => DateFormat('yyyy-MM').format(x.at) == m && x.amount != null))
                    Panel(
                        pad: 12,
                        child: Row(children: [
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(_name(x.businessId), style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${DateFormat('yyyy-MM-dd').format(x.at)} · +${x.days} ${t('days')} · ${t('m_${x.method}')}${x.note.isEmpty ? '' : ' · ${x.note}'}', style: const TextStyle(color: kMuted, fontSize: 13)),
                          ])),
                          Text(x.currency == 'USD' ? fmtMoneyPlain(x.amount!) : '${NumberFormat('#,##0').format(x.amount!)} LBP', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ])),
                ],
              ]),
      ),
    );
  }
}

String fmtMoneyPlain(double v) => '\$${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

class NewBusiness extends StatefulWidget {
  const NewBusiness({super.key});
  @override
  State<NewBusiness> createState() => _NewBusinessState();
}

class _NewBusinessState extends State<NewBusiness> {
  final name = TextEditingController(), user = TextEditingController(), pass = TextEditingController();
  final days = TextEditingController(text: '30'), amount = TextEditingController();
  bool busy = false;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('new_business'))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
            Fld(name, t('business_name')),
            Fld(user, t('owner_username'), latin: true),
            Fld(pass, t('owner_password'), latin: true),
            Fld(days, t('first_days'), num: true),
            Fld(amount, t('amount_paid'), num: true),
            Text(t('new_biz_hint'), style: const TextStyle(color: kMuted, fontSize: 13, height: 1.5)),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (name.text.trim().isEmpty || user.text.trim().isEmpty || pass.text.length < 6) {
                          toast(context, t('e_fill'));
                          return;
                        }
                        setState(() => busy = true);
                        final e = await S.adminCreate(name.text, user.text, pass.text, (parseNum(days.text) ?? 30).toInt(), parseNum(amount.text));
                        if (!context.mounted) return;
                        setState(() => busy = false);
                        if (e != null) {
                          toast(context, errText(e));
                        } else {
                          final b = S.adminBiz.where((x) => x.name == name.text.trim()).lastOrNull;
                          Navigator.pop(context);
                          if (b != null) {
                            showDialog(
                                context: context,
                                builder: (_) => Directionality(
                                      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                                      child: AlertDialog(
                                        backgroundColor: Colors.white,
                                        title: Text(t('created')),
                                        content: Text('${t('biz_id')}: ${b.code}\n${t('username')}: ${user.text.trim().toLowerCase()}', style: const TextStyle(fontSize: 17, height: 1.7)),
                                        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('ok')))],
                                      ),
                                    ));
                          }
                        }
                      },
                child: Text(t('create'))),
          ]),
        ),
      );
}

class BusinessScreen extends StatefulWidget {
  const BusinessScreen(this.id, {super.key});
  final String id;
  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  List<Renewal> ren = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await S.adminRenewals(widget.id);
    if (mounted) setState(() => ren = r);
  }

  Future<void> renew(Business b, int d) async {
    final amount = TextEditingController(), note = TextEditingController();
    final dd = TextEditingController(text: '$d');
    var method = 'cash', currency = 'USD';
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(builder: (c, set) => Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: AlertDialog(
                backgroundColor: Colors.white,
                title: Text(t('renew')),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  Fld(dd, t('days'), num: true),
                  Fld(amount, t('amount_paid'), num: true),
                  DropdownButtonFormField<String>(
                      value: currency,
                      decoration: InputDecoration(labelText: t('currency')),
                      items: const [DropdownMenuItem(value: 'USD', child: Text('USD')), DropdownMenuItem(value: 'LBP', child: Text('LBP'))],
                      onChanged: (v) => set(() => currency = v ?? 'USD')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                      value: method,
                      decoration: InputDecoration(labelText: t('method')),
                      items: [for (final m in kMethods) DropdownMenuItem(value: m, child: Text(t('m_$m')))],
                      onChanged: (v) => set(() => method = v ?? 'cash')),
                  Fld(note, t('note')),
                ]),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t('save'))),
                ],
              ),
            )));
    if (ok != true) return;
    final e = await S.adminRenew(b.id, (parseNum(dd.text) ?? d).toInt(), parseNum(amount.text), note.text, method: method, currency: currency);
    if (!mounted) return;
    toast(context, e == null ? t('saved') : errText(e));
    _load();
  }

  Future<void> resetPass(Business b) async {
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
    final e = await S.adminResetPassword(b.id, p.text);
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  Future<void> setPlan(Business b) async {
    var plan = b.plan;
    final max = TextEditingController(text: b.maxCustomers?.toString() ?? '');
    final days = TextEditingController(text: '14');
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (c, set) => Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: AlertDialog(
                    backgroundColor: Colors.white,
                    title: Text(t('plan')),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                        initialValue: plan,
                        decoration: InputDecoration(labelText: t('plan')),
                        items: [for (final p in ['trial', 'starter', 'standard', 'pro', 'unlimited']) DropdownMenuItem(value: p, child: Text(t('plan_$p')))],
                        onChanged: (v) => set(() => plan = v ?? plan),
                      ),
                      const SizedBox(height: 12),
                      Fld(max, t('max_customers'), num: true, hint: t('no_limit')),
                      if (plan == 'trial') Fld(days, t('trial_days'), num: true),
                    ]),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('save'))),
                    ],
                  ),
                )));
    if (ok != true) return;
    final e = await S.adminSetPlan(b.id, plan, (parseNum(max.text) ?? 0).round(), (parseNum(days.text) ?? 0).round());
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  Future<void> edit(Business b) async {
    final n = TextEditingController(text: b.name), no = TextEditingController(text: b.notes), ph = TextEditingController(text: b.phone);
    DateTime? exp = b.expiresAt;
    var grace = b.graceDays;
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (c, set) => Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: AlertDialog(
                    backgroundColor: Colors.white,
                    title: Text(t('edit')),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      Fld(n, t('business_name')),
                      Fld(no, t('note'), lines: 3),
                      Fld(ph, t('phone'), latin: true),
                      DropdownButtonFormField<int>(
                          value: grace,
                          decoration: InputDecoration(labelText: t('grace')),
                          items: [for (final g in const [0, 3, 4, 5, 6, 7]) DropdownMenuItem(value: g, child: Text('$g ${t('grace_days')}'))],
                          onChanged: (v) => set(() => grace = v ?? 3)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                          onPressed: () async {
                            final d = await showDatePicker(context: c, initialDate: exp ?? DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime(2100));
                            if (d != null) set(() => exp = DateTime(d.year, d.month, d.day, 23, 59));
                          },
                          icon: Icon(ic('calendar'), size: 18),
                          label: Text(exp == null ? t('no_expiry') : DateFormat('yyyy-MM-dd').format(exp!))),
                      TextButton(onPressed: () => set(() => exp = null), child: Text(t('no_expiry'))),
                    ]),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('save'))),
                    ],
                  ),
                )));
    if (ok != true) return;
    var e = await S.adminUpdate(b.id, n.text, no.text, exp);
    e ??= await S.adminSetContact(b.id, ph.text, grace);
    if (mounted) toast(context, e == null ? t('saved') : errText(e));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final b = S.adminBiz.where((x) => x.id == widget.id).firstOrNull;
          if (b == null) return Scaffold(appBar: AppBar());
          final (st, col) = statusOf(b);
          final suspended = b.status != 'active';
          return Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(title: Text(b.name), actions: [IconButton(icon: Icon(ic('edit'), size: 20), onPressed: () => edit(b))]),
              body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
                Panel(
                    child: Column(children: [
                  Row(children: [Expanded(child: Text(b.code, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))), Pill(st, col)]),
                  const SizedBox(height: 6),
                  Kv(t('owner_username'), b.ownerUsername),
                  Kv(t('valid_until'), b.expiresAt == null ? t('no_expiry') : DateFormat('yyyy-MM-dd').format(b.expiresAt!)),
                  Kv(t('customers'), '${b.customers}'),
                  Kv(t('readers'), '${b.readers}'),
                  Kv(t('readings_30d'), '${b.readings30d}'),
                  Kv(t('last_activity'), b.lastReading == null ? '-' : DateFormat('yyyy-MM-dd').format(b.lastReading!)),
                  Kv(t('collected'), fmtMoneyPlain(b.paidTotal)),
                  if (b.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(b.notes, style: const TextStyle(color: kMuted)))),
                ])),
                secTitle(t('plan')),
                Panel(
                    onTap: () => setPlan(b),
                    child: Row(children: [
                      Icon(ic('coins'), color: kTeal),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('plan_${b.plan}'), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${b.maxCustomers == null ? t('no_limit') : '${b.customers}/${b.maxCustomers}'}${b.plan == 'trial' && b.trialEnds != null ? '  ·  ${DateFormat('yyyy-MM-dd').format(b.trialEnds!)}' : ''}', style: const TextStyle(color: kMuted, fontSize: 13.5)),
                      ])),
                      Icon(ic('edit'), size: 18, color: kMuted),
                    ])),
                secTitle(t('renew')),
                Row(children: [
                  Expanded(child: FilledButton(onPressed: () => renew(b, 30), child: const Text('+30'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(onPressed: () => renew(b, 90), child: const Text('+90'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(onPressed: () => renew(b, 365), child: const Text('+365'))),
                ]),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                    onPressed: () async {
                      final p = waPhone(b.phone);
                      if (p.isEmpty) {
                        toast(context, t('no_phone_biz'));
                        return;
                      }
                      final ok = await launchUrl(Uri.parse('https://wa.me/$p?text=${Uri.encodeComponent(renewalText(b))}'), mode: LaunchMode.externalApplication);
                      if (!ok && context.mounted) toast(context, t('wa_fail'));
                    },
                    icon: Icon(ic('send'), size: 18),
                    label: Text(t('wa_remind'))),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                    onPressed: () async {
                      if (!suspended && !await confirm(context, t('suspend_q'), ok: t('suspend'))) return;
                      final e = await S.adminStatus(b.id, suspended ? 'active' : 'suspended');
                      if (context.mounted && e != null) toast(context, errText(e));
                    },
                    icon: Icon(suspended ? ic('play') : ic('pause'), size: 18, color: suspended ? kGood : kBad),
                    label: Text(suspended ? t('activate') : t('suspend'))),
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: () => resetPass(b), icon: Icon(ic('key'), size: 18), label: Text(t('reset_owner_pw'))),
                secTitle(t('payments')),
                if (ren.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(t('no_payments'), style: const TextStyle(color: kMuted))),
                for (final r in ren)
                  Panel(
                      pad: 12,
                      child: Row(children: [
                        Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('+${r.days} ${t('days')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${DateFormat('yyyy-MM-dd').format(r.at)} · ${t('m_${r.method}')}${r.note.isEmpty ? '' : ' · ${r.note}'}', style: const TextStyle(color: kMuted, fontSize: 13)),
                        ])),
                        if (r.amount != null) Text(r.currency == 'USD' ? fmtMoneyPlain(r.amount!) : '${NumberFormat('#,##0').format(r.amount!)} LBP', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ])),
              ]),
            ),
          );
        },
      );
}
