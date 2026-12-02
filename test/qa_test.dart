import 'package:flutter_test/flutter_test.dart';
import 'package:meterreader/logic.dart';

void main() {
  test('paper invoice sample: 7 fixed + 150 kWh x 0.62 = 100', () {
    final b = computeBill(17417, 17567, 0.62, 7);
    expect(b.kwh, 150);
    expect(b.total, closeTo(100, 0.0001));
  });
  test('amp charge and fee together', () {
    final b = computeBill(100, 250, 0.4, 5, amps: 10, ampPrice: 0.5);
    expect(b.total, closeTo(70, 1e-9));
  });
  test('reading lower than previous gives 0 kWh, never negative', () {
    expect(computeBill(500, 100, 0.4, 5).total, 5);
  });
  test('discount on discount, never below zero', () {
    expect(applyDiscounts(70, [Disc(true, 10), Disc(false, 2)]), closeTo(61, 1e-9));
    expect(applyDiscounts(10, [Disc(false, 50)]), 0);
    expect(applyDiscounts(100, [Disc(true, 150)]), 0);
    expect(applyDiscounts(100, [Disc(false, -5)]), 100);
  });
  test('LBP and USD payments convert to base', () {
    expect(toBase(895000, 'LBP', 89500, true), closeTo(10, 1e-9));
    expect(toBase(10, 'USD', 89500, false), 895000);
    expect(toBase(5, 'USD', 89500, true), 5);
    expect(toBase(5, 'LBP', 0, true), 0);
  });
  test('Arabic digits in OCR and spaced drums', () {
    expect(pickReadings(['١٧٥٦٧']).first.value, 17567);
    expect(pickReadings(['1 7 5 6 7']).first.value, 17567);
    expect(pickReadings(['kWh 50Hz 230V'], prev: 100), isEmpty);
  });
  test('csv round trip with Arabic, commas and quotes', () {
    final rows = [['الاسم', 'note'], ['محمد "أبو" علي', 'a,b\nc']];
    final back = parseCsv(toCsv(rows));
    expect(back, rows);
  });
  test('csv import: Arabic headers', () {
    final c = csvToCustomers(parseCsv('الاسم;العداد;الهاتف;الأمبير\nعلي;5;70123456;10\n'));
    expect(c.single['name'], 'علي');
    expect(c.single['amps'], '10');
  });
  test('report range: start inclusive, end exclusive, month edges', () {
    final r = buildReport(DateTime(2026, 11, 1), DateTime(2026, 12, 1),
        sales: [ReportInput(DateTime(2026, 11, 1), 10, 5), ReportInput(DateTime(2026, 12, 1), 99, 9), ReportInput(DateTime(2026, 10, 31, 23, 59), 99, 9)],
        fuel: [ReportInput(DateTime(2026, 11, 30, 23, 59), 4, 2)],
        expenses: [ReportInput(DateTime(2026, 11, 15), 1, 0, 'x')]);
    expect(r.revenue, 10);
    expect(r.profit, 5);
  });
  test('MonthKey wraps the year', () {
    expect(const MonthKey(2026, 12).add(1), const MonthKey(2027, 1));
    expect(const MonthKey(2026, 1).add(-1), const MonthKey(2025, 12));
  });
  test('number format negatives and zero', () {
    expect(fmtNum(-1234.5), '-1,234.50');
    expect(fmtNum(0), '0.00');
  });
}
