import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:meterreader/pdf_invoice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final d = InvoiceData(
    business: 'مولدة الأمل', forMonth: '2026-11', printDate: '2026-11-29', name: 'محمد دبوق', meter: '1279930', box: 'ياسر - الحي الشرقي', amps: '10',
    rows: [('القراءة السابقة', '17,417'), ('القراءة الحالية', '17,567'), ('kWh', '150'), ('سعر الكيلوواط', '\$0.62'), ('الاشتراك الثابت', '\$7.00')],
    total: '\$100.00', totalAlt: '8,950,000 ل.ل', balanceLabel: 'الرصيد المستحق', balance: '\$100.00', balanceBad: true,
    phones: 'للاستعلام الاتصال على: 71480039 - 70051582 - 01542856',
    note: 'يرجى من زبائننا الكرام تسديد الفواتير قبل السابع من كل شهر لخدمتكم بشكل أفضل',
  );
  test('pdf builds for A5 and 80mm', () async {
    for (final s in InvoiceSize.values) {
      final b = await buildInvoicePdf(d, s);
      expect(b.length, greaterThan(2000));
      File('/tmp/inv-${s.name}.pdf').writeAsBytesSync(b);
    }
  });
}
