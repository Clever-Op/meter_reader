import 'dart:math';

/// ---------- number formatting ----------
String fmtNum(num v, {int dec = 2}) {
  var s = v.toStringAsFixed(dec);
  final p = s.split('.');
  final neg = p[0].startsWith('-');
  var ip = neg ? p[0].substring(1) : p[0];
  final b = StringBuffer();
  for (var i = 0; i < ip.length; i++) {
    if (i > 0 && (ip.length - i) % 3 == 0) b.write(',');
    b.write(ip[i]);
  }
  return '${neg ? '-' : ''}$b${p.length > 1 ? '.${p[1]}' : ''}';
}

String fmtMoney(num v, {bool usd = true}) =>
    usd ? '\$${fmtNum(v)}' : '${fmtNum(v, dec: 0)} ل.ل';

/// ---------- bill ----------
class Bill {
  final double kwh, energy, fee, total;
  Bill(this.kwh, this.energy, this.fee, this.total);
}

/// Total = kWh x price + amps x per-amp price + fixed fee. Unused parts are 0,
/// so per-kWh, per-amp and fixed-only pricing are all the same formula.
Bill computeBill(double prev, double curr, double price, double fee, {double amps = 0, double ampPrice = 0}) {
  final kwh = max(0.0, curr - prev);
  final energy = kwh * price + amps * ampPrice;
  return Bill(kwh, energy, fee, energy + fee);
}

/// Convert a payment typed in [currency] to the business base currency.
/// [rate] is LBP per 1 USD. [baseUsd] says whether the base currency is USD.
double toBase(double amount, String currency, double rate, bool baseUsd) {
  if (baseUsd) return currency == 'USD' ? amount : (rate > 0 ? amount / rate : 0);
  return currency == 'LBP' ? amount : amount * rate;
}

/// Is a reading unusual compared with the customer's recent usage?
bool isAbnormal(double kwh, List<double> recent) {
  final h = recent.where((x) => x > 0).toList();
  if (h.length < 2) return false;
  final avg = h.reduce((a, b) => a + b) / h.length;
  return kwh > avg * 2.5 || (kwh < avg * 0.2 && avg > 5);
}

String fillTemplate(String tpl, Map<String, String> v) =>
    tpl.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => v[m[1]] ?? m[0]!);

const defaultTplAr = '''مرحبا {name}،
فاتورة المولدة بتاريخ {date}
القراءة السابقة: {prev}
القراءة الحالية: {curr}
الاستهلاك: {kwh} ك.و.س
سعر الكيلوواط: {price}
الاشتراك الثابت: {fee}
المجموع: {total}
الرصيد المستحق: {balance}
شكراً لك''';

const defaultTplEn = '''Hello {name},
Generator bill dated {date}
Previous reading: {prev}
Current reading: {curr}
Usage: {kwh} kWh
Price per kWh: {price}
Fixed fee: {fee}
Total: {total}
Balance due: {balance}
Thank you''';

/// ---------- OCR parsing ----------
String _arabicDigits(String s) {
  const a = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final i = a.indexOf(c);
    b.write(i >= 0 ? '$i' : c);
  }
  return b.toString();
}

final _labelRe = RegExp(
    r'(kwh|k\.?w\.?h|volt|amp|hz|imp|rev|class|cl\.|type|serial|s/n|made|model|phase|wire|50\s*hz|60\s*hz|\bkw\b|iec|cat|ip\d)',
    caseSensitive: false);

String _fixLetters(String s) {
  const m = {'O': '0', 'o': '0', 'D': '0', 'Q': '0', 'l': '1', 'I': '1', '|': '1', 'i': '1', 'S': '5', 's': '5', 'B': '8', 'Z': '2', 'z': '2', 'G': '6', 'g': '9'};
  final b = StringBuffer();
  for (final ch in s.split('')) {
    b.write(m[ch] ?? ch);
  }
  return b.toString();
}

class Cand {
  final double value;
  final double score;
  Cand(this.value, this.score);
}

/// Returns candidate readings, best first.
List<Cand> pickReadings(List<String> lines, {double? prev, int decimals = 0}) {
  final out = <Cand>[];
  for (var raw in lines) {
    var line = _arabicDigits(raw.trim());
    if (line.isEmpty) continue;
    final letters = RegExp(r'[A-Za-z]').allMatches(line).length;
    final digits = RegExp(r'\d').allMatches(line).length;
    var labelPenalty = 0.0;
    if (_labelRe.hasMatch(line)) {
      // lines that are labels or specs are ignored unless they are mostly digits
      if (digits < 4 || letters > digits) continue;
      labelPenalty = 1;
    }
    // letter-confusion fix only when the line is mostly digit-like
    if (digits >= 3 && letters <= 2) line = _fixLetters(line);
    // join spaced drum digits "0 1 2 3 4"
    final joined = line.replaceAllMapped(RegExp(r'(?<=\d) (?=\d)'), (_) => '');
    for (final m in RegExp(r'\d{3,9}(?:[.,]\d{1,3})?').allMatches(joined)) {
      final t = m[0]!.replaceAll(',', '.');
      var v = double.tryParse(t);
      if (v == null) continue;
      if (!t.contains('.') && decimals > 0 && t.length > decimals) {
        v = v / pow(10, decimals);
      }
      var score = 10.0 - labelPenalty * 3;
      final len = t.replaceAll('.', '').length;
      if (len >= 4 && len <= 8) score += 3;
      if (len == 3) score -= 2;
      if (prev != null) {
        if (v >= prev) {
          score += 4 - min(4.0, (v - prev) / max(1.0, prev + 1) * 40);
        } else {
          score -= 6;
        }
      }
      out.add(Cand(v, score));
    }
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  final seen = <double>{};
  return out.where((c) => seen.add(c.value)).take(4).toList();
}

/// ---------- profit report ----------
class MonthKey implements Comparable<MonthKey> {
  final int y, m;
  const MonthKey(this.y, this.m);
  factory MonthKey.of(DateTime d) => MonthKey(d.year, d.month);
  MonthKey add(int n) {
    final t = y * 12 + (m - 1) + n;
    return MonthKey(t ~/ 12, t % 12 + 1);
  }

  @override
  int compareTo(MonthKey o) => (y * 12 + m).compareTo(o.y * 12 + o.m);
  @override
  bool operator ==(Object o) => o is MonthKey && o.y == y && o.m == m;
  @override
  int get hashCode => y * 12 + m;
  @override
  String toString() => '$y-${m.toString().padLeft(2, '0')}';
}

class ReportInput {
  final DateTime date;
  final double amount; // revenue / cost / expense amount
  final double qty; // kwh or liters
  final String cat;
  ReportInput(this.date, this.amount, this.qty, [this.cat = '']);
}

class Report {
  double revenue = 0, kwh = 0, liters = 0, fuelCost = 0, otherExp = 0;
  final Map<String, double> byCat = {};
  double get avgBuy => liters > 0 ? fuelCost / liters : 0;
  double get avgSell => kwh > 0 ? revenue / kwh : 0;
  double get costs => fuelCost + otherExp;
  double get profit => revenue - costs;
  double get margin => revenue > 0 ? profit / revenue * 100 : 0;
  double get kwhPerLiter => liters > 0 ? kwh / liters : 0;
}

/// from/to inclusive start, exclusive end
Report buildReport(DateTime from, DateTime to,
    {required Iterable<ReportInput> sales,
    required Iterable<ReportInput> fuel,
    required Iterable<ReportInput> expenses}) {
  bool inr(DateTime d) => !d.isBefore(from) && d.isBefore(to);
  final r = Report();
  for (final s in sales.where((x) => inr(x.date))) {
    r.revenue += s.amount;
    r.kwh += s.qty;
  }
  for (final f in fuel.where((x) => inr(x.date))) {
    r.fuelCost += f.amount;
    r.liters += f.qty;
  }
  for (final e in expenses.where((x) => inr(x.date))) {
    r.otherExp += e.amount;
    r.byCat[e.cat] = (r.byCat[e.cat] ?? 0) + e.amount;
  }
  return r;
}
