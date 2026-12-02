import 'package:flutter/material.dart';
import 'charts.dart';
import 'cloud.dart';
import 'logic.dart';
import 'ui.dart';

/// Token from a private bill address (/b/<token> or #/b/<token>), or null.
String? publicBillToken(Uri u) {
  final re = RegExp(r'/b/([0-9a-fA-F-]{36})');
  final m = re.firstMatch(u.path) ?? re.firstMatch(u.fragment);
  return m?.group(1);
}

/// Read-only bill page for one customer. No login. Data comes from a single token-checked function.
class PublicBillScreen extends StatefulWidget {
  const PublicBillScreen(this.token, {super.key});
  final String token;
  @override
  State<PublicBillScreen> createState() => _PublicBillState();
}

class _PublicBillState extends State<PublicBillScreen> {
  Map<String, dynamic>? d;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    Cloud.publicBill(widget.token).then((v) {
      if (mounted) {
        setState(() {
          d = v;
          loading = false;
        });
      }
    });
  }

  double _n(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  String _m(double v) {
    final usd = d!['usd'] != false;
    return usd ? '\$${fmtNum(v)}' : '${fmtNum(v, dec: 0)} ل.ل';
  }

  String _day(dynamic s) => '$s'.length >= 10 ? '$s'.substring(0, 10) : '$s';

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (d == null) {
      body = const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('هالرابط غير صالح أو تم إلغاؤه.', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: kMuted))));
    } else {
      final x = d!;
      final flat = x['flat'] == true;
      final reads = [for (final r in (x['readings'] as List)) Map<String, dynamic>.from(r)];
      final pays = [for (final r in (x['payments'] as List)) Map<String, dynamic>.from(r)];
      final bal = _n(x['balance']);
      final chart = reads.take(8).toList().reversed.toList();
      body = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 30), children: [
            Text('${x['business']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('${x['name']}${'${x['meter']}'.isEmpty ? '' : '  ·  عداد ${x['meter']}'}', style: const TextStyle(color: kMuted, fontSize: 15)),
            const SizedBox(height: 14),
            Panel(
                child: Row(children: [
              Expanded(child: Text(bal > 0.005 ? 'الرصيد المستحق' : 'لا يوجد رصيد مستحق', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: bal > 0.005 ? kBad : kGood))),
              if (bal > 0.005) Text(_m(bal), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: kBad)),
            ])),
            if (!flat && chart.length >= 2) ...[
              secTitle('الاستهلاك (كيلوواط)'),
              Panel(child: TrendChart(values: [for (final r in chart) _n(r['kwh'])], labels: [for (final r in chart) _day(r['taken_at']).substring(5)], height: 150, showValues: true)),
            ],
            secTitle('الفواتير'),
            if (reads.isEmpty) const Text('لا يوجد فواتير بعد', style: TextStyle(color: kMuted)),
            for (final r in reads)
              Panel(
                  child: Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_day(r['taken_at']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (!flat) Text('${fmtNum(_n(r['previous']), dec: 0)} إلى ${fmtNum(_n(r['value']), dec: 0)}  ·  ${fmtNum(_n(r['kwh']), dec: 0)} kWh', style: const TextStyle(color: kMuted, fontSize: 13.5)),
                ])),
                Text(_m(_n(r['total'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: kTeal)),
              ])),
            if (pays.isNotEmpty) ...[
              secTitle('الدفعات'),
              for (final p in pays)
                Panel(
                    child: Row(children: [
                  Expanded(child: Text(_day(p['paid_at']), style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text('${fmtNum(_n(p['amount']), dec: p['currency'] == 'USD' ? 2 : 0)} ${p['currency'] == 'USD' ? '\$' : 'ل.ل'}', style: const TextStyle(fontWeight: FontWeight.w800, color: kGood)),
                ])),
            ],
            if ('${x['phones'] ?? ''}'.isNotEmpty || '${x['note'] ?? ''}'.isNotEmpty) ...[
              const Divider(height: 30),
              if ('${x['phones'] ?? ''}'.isNotEmpty) Text('للاستفسار: ${x['phones']}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
              if ('${x['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${x['note']}', textAlign: TextAlign.center, style: const TextStyle(color: kMuted, height: 1.5))),
            ],
          ]),
        ),
      );
    }
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(backgroundColor: kBg, body: SafeArea(child: body)));
  }
}
