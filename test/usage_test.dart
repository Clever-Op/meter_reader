import 'package:flutter_test/flutter_test.dart';
import 'package:meterreader/logic.dart';
import 'package:meterreader/screens_public.dart';

void main() {
  test('usageAlert', () {
    expect(usageAlert([200, 100, 110, 90]), 'high');
    expect(usageAlert([20, 100, 110, 90]), 'low');
    expect(usageAlert([105, 100, 110, 90]), null);
    expect(usageAlert([300, 100, 100]), null);
    expect(usageAlert([30, 2, 3, 1]), null);
  });
  test('public token parsing', () {
    const t = '123e4567-e89b-12d3-a456-426614174000';
    expect(publicBillToken(Uri.parse('https://x.web.app/b/$t')), t);
    expect(publicBillToken(Uri.parse('https://x.web.app/#/b/$t')), t);
    expect(publicBillToken(Uri.parse('https://x.web.app/')), null);
  });
}
