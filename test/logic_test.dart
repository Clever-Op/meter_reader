import 'package:flutter_test/flutter_test.dart';
import 'package:meterreader/logic.dart';
import 'package:meterreader/models.dart';

void main() {
  recalcTests();
  discountTests();
  test('template fills known keys and keeps unknown', () {
    expect(fillTemplate('Hi {name} {x}', {'name': 'Ali'}), 'Hi Ali {x}');
  });
  test('spaced drum digits are joined', () {
    expect(pickReadings(['0 1 2 3 4'], prev: 12000).first.value, 1234);
  });
  test('label and spec lines ignored', () {
    final c = pickReadings(['kWh', '230V 50Hz', '3000 imp/kWh', '045678'], prev: 45000);
    expect(c.first.value, 45678);
  });
  test('letter confusions fixed', () {
    expect(pickReadings(['O1234S'], prev: 0).first.value, 12345);
  });
  test('lower than previous is penalised', () {
    final c = pickReadings(['001000', '099999'], prev: 98000);
    expect(c.first.value, 99999);
  });
  test('decimal drum', () {
    expect(pickReadings(['004567'], prev: 400, decimals: 1).first.value, closeTo(456.7, 0.001));
  });
  test('bill', () {
    final b = computeBill(100, 130, 0.35, 2);
    expect(b.kwh, 30);
    expect(b.total, closeTo(12.5, 1e-9));
    expect(computeBill(100, 90, 1, 0).kwh, 0);
  });
  test('number format', () {
    expect(fmtNum(1234567.5, dec: 1), '1,234,567.5');
    expect(fmtMoney(12.5), '\$12.50');
  });
  test('profit report', () {
    final r = buildReport(DateTime(2026, 11), DateTime(2026, 12),
        sales: [ReportInput(DateTime(2026, 11, 5), 600, 1500), ReportInput(DateTime(2026, 10, 30), 999, 9)],
        fuel: [ReportInput(DateTime(2026, 11, 2), 400, 500), ReportInput(DateTime(2026, 11, 20), 200, 250)],
        expenses: [ReportInput(DateTime(2026, 11, 9), 50, 0, 'salary')]);
    expect(r.revenue, 600);
    expect(r.liters, 750);
    expect(r.fuelCost, 600);
    expect(r.avgBuy, closeTo(0.8, 1e-9));
    expect(r.avgSell, closeTo(0.4, 1e-9));
    expect(r.profit, -50);
    expect(r.byCat['salary'], 50);
    expect(const MonthKey(2026, 12).add(1), const MonthKey(2027, 1));
  });

  group('payments and pricing', () {
    test('per-amp plus kwh plus fee', () {
      final b = computeBill(100, 130, 0.35, 2, amps: 10, ampPrice: 5);
      expect(b.total, closeTo(30 * 0.35 + 50 + 2, 1e-9));
    });
    test('fixed only', () {
      expect(computeBill(0, 0, 0, 20, amps: 0, ampPrice: 0).total, 20);
    });
    test('currency conversion', () {
      expect(toBase(90000, 'LBP', 90000, true), 1);
      expect(toBase(5, 'USD', 90000, true), 5);
      expect(toBase(5, 'USD', 90000, false), 450000);
      expect(toBase(45000, 'LBP', 90000, false), 45000);
    });
    test('balance: opening + billed - paid, partial payments', () {
      final c = Customer(id: 'c', name: 'x', openingBalance: 3);
      c.readings = [
        ReadingRec(id: 'r1', customerId: 'c', date: DateTime(2026), value: 10, previous: 0, kwh: 10, price: 1, total: 10),
        ReadingRec(id: 'r2', customerId: 'c', date: DateTime(2026), value: 20, previous: 10, kwh: 10, price: 1, total: 10),
      ];
      expect(c.balance, 23);
      c.payments = [Payment(id: 'p', customerId: 'c', amount: 45000, currency: 'LBP', rate: 90000, base: 0.5, date: DateTime(2026))];
      expect(c.balance, 22.5);
      c.payments.add(Payment(id: 'p2', customerId: 'c', amount: 30, base: 30, date: DateTime(2026)));
      expect(c.balance, -7.5);
    });
    test('abnormal flag', () {
      expect(isAbnormal(500, [100, 120, 90]), true);
      expect(isAbnormal(110, [100, 120, 90]), false);
      expect(isAbnormal(500, [100]), false);
    });
  });

  group('csv', () {
    test('parse quotes, semicolons and BOM', () {
      final r = parseCsv('\uFEFFName;Meter;Phone\r\n"Ali, Jr";M1;03 111\r\nSara;M2;\r\n');
      expect(r.length, 3);
      expect(r[1][0], 'Ali, Jr');
      expect(r[2][2], '');
    });
    test('customers from English and Arabic headers', () {
      final a = csvToCustomers(parseCsv('name,meter,phone,amps\nAli,M1,03 1,10\n'));
      expect(a.single['amps'], '10');
      final b = csvToCustomers(parseCsv('الاسم,العداد,الهاتف,الرصيد\nعلي,5,70 1,12\n'));
      expect(b.single['name'], 'علي');
      expect(b.single['opening'], '12');
    });
    test('no header uses positional columns', () {
      final c = csvToCustomers(parseCsv('Ali,M9,03 5,5,100,0\n'));
      expect(c.single['meter'], 'M9');
      expect(c.single['start'], '100');
    });
    test('round trip', () {
      final t = toCsv([['a', 'b,c'], ['x"y', 1]]);
      expect(parseCsv(t)[1][0], 'x"y');
      expect(parseCsv(t)[0][1], 'b,c');
    });
  });
}

void discountTests() {
  group('discounts', () {
    test('fixed then percent', () {
      expect(applyDiscounts(100, [Disc(false, 10), Disc(true, 10)]), closeTo(81, 1e-9));
    });
    test('percent then fixed', () {
      expect(applyDiscounts(100, [Disc(true, 10), Disc(false, 10)]), closeTo(80, 1e-9));
    });
    test('never below zero', () {
      expect(applyDiscounts(5, [Disc(false, 50)]), 0);
    });
  });
}

void recalcTests() {
  // Mirrors the server function reading_recalc (supabase/tests/readings_fix_test.sql uses the same numbers).
  double recalc(double price, double amp, double total, double disc, double kwhOld, double kwhNew, List<Disc> ds) {
    final fee = (total + disc) - kwhOld * price - amp;
    final sub = kwhNew * price + amp + (fee.abs() < 0.0001 ? 0.0 : fee);
    return ds.isEmpty ? (sub - disc < 0 ? 0.0 : sub - disc) : applyDiscounts(sub, ds);
  }

  group('bill recalculation after previous is corrected', () {
    test('per-amp + fee + fixed discount', () => expect(recalc(1000, 300, 16950, 400, 17, 10, [Disc(false, 400)]), 9950));
    test('percent discount', () => expect(recalc(1000, 300, 22815, 2535, 25, 20, [Disc(true, 10)]), closeTo(18315, 0.001)));
    test('stacked fixed then percent', () => expect(recalc(1000, 300, 25965, 3385, 29, 20, [Disc(false, 500), Disc(true, 10)]), closeTo(17865, 0.001)));
    test('old row without discount list keeps the amount', () => expect(recalc(1000, 0, 14950, 100, 15, 20, []), 19950));
  });

  test('reading json keeps discounts', () {
    final r = ReadingRec(id: 'a', customerId: 'c', date: DateTime(2026, 1, 1), value: 10, previous: 0, kwh: 10, price: 1, total: 9, discounts: [{'p': true, 'v': 10}], adjusted: true);
    final j = r.toJson();
    final back = ReadingRec.fromJson(j);
    expect(back.discounts.first['v'], 10);
    expect(back.adjusted, true);
  });
}
