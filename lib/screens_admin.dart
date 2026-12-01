import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'models.dart';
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
  final d = b.daysLeft;
  if (d != null && d <= 5) return (t('st_soon'), kWarn);
  return (t('st_active'), kGood);
}

class BusinessesTab extends StatelessWidget {
  const BusinessesTab({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) {
          final l = S.adminBiz;
          final active = l.where((b) => b.usable).length;
          final paid = l.fold<double>(0, (a, b) => a + b.paidTotal);
          return RefreshIndicator(
            onRefresh: () async => S.sync(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
              Row(children: [
                Expanded(child: Text(t('businesses'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewBusiness())),
                    icon: Icon(ic('plus'), size: 18),
                    label: Text(t('add'))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Stat(t('active_biz'), '$active / ${l.length}', icon: ic('check'))),
                const SizedBox(width: 10),
                Expanded(child: Stat(t('collected'), fmtMoneyPlain(paid), icon: ic('wallet'))),
              ]),
              const SizedBox(height: 12),
              if (l.isEmpty) emptyState(ic('building'), t('no_biz')),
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
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: AlertDialog(
                backgroundColor: Colors.white,
                title: Text(t('renew')),
                content: Column(mainAxisSize: MainAxisSize.min, children: [Fld(dd, t('days'), num: true), Fld(amount, t('amount_paid'), num: true), Fld(note, t('note'))]),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t('save'))),
                ],
              ),
            ));
    if (ok != true) return;
    final e = await S.adminRenew(b.id, (parseNum(dd.text) ?? d).toInt(), parseNum(amount.text), note.text);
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
    final n = TextEditingController(text: b.name), no = TextEditingController(text: b.notes);
    DateTime? exp = b.expiresAt;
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
    final e = await S.adminUpdate(b.id, n.text, no.text, exp);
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
                          Text('${DateFormat('yyyy-MM-dd').format(r.at)}${r.note.isEmpty ? '' : ' · ${r.note}'}', style: const TextStyle(color: kMuted, fontSize: 13)),
                        ])),
                        if (r.amount != null) Text(fmtMoneyPlain(r.amount!), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ])),
              ]),
            ),
          );
        },
      );
}
