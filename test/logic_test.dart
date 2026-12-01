import 'package:flutter_test/flutter_test.dart';
import 'package:meterreader/logic.dart';

void main() {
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
}
