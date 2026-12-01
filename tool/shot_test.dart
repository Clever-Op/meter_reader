import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meterreader/main.dart';
import 'package:meterreader/models.dart';
import 'package:meterreader/screens_home.dart';
import 'package:meterreader/screens_pay.dart';
import 'package:meterreader/screens_tools.dart';
import 'package:meterreader/store.dart';
import 'package:meterreader/ui.dart';

void main() {
  Future<void> load(String fam, String path) async {
    final l = FontLoader(fam)..addFont(Future.value(ByteData.view(File(path).readAsBytesSync().buffer)));
    await l.load();
  }

  testWidgets('screens render', (tester) async {
    await load('Tajawal', 'assets/fonts/Tajawal-Regular.ttf');
    await load('Tajawal', 'assets/fonts/Tajawal-Bold.ttf');
    const d = '/home/sandbox/.pub-cache/hosted/pub.dev/phosphor_flutter-2.1.0/lib/fonts';
    await load('packages/phosphor_flutter/PhosphorRegular', '$d/Phosphor.ttf');
    await load('packages/phosphor_flutter/PhosphorFill', '$d/Phosphor-Fill.ttf');
    await load('packages/phosphor_flutter/PhosphorBold', '$d/Phosphor-Bold.ttf');
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    SharedPreferences.setMockInitialValues({'s_refresh': 'r', 's_uid': 'u1', 'lang': 'ar'});
    S = Store(await SharedPreferences.getInstance());
    S.me = Profile('u1', 'admin', 'owner', 'u1');
    S.business = Business('b', 'demo', 'مولدة الأمل', 'active', '', DateTime.now().add(const Duration(days: 200)), DateTime.now());
    S.settings = Settings(price: 0.4, fee: 5, lbpRate: 89500, ampPrice: 0.5, showBoth: true);
    final names = ['أحمد خليل', 'محمد حسن', 'علي شحادة', 'فاطمة نصر', 'حسين عواد', 'زينب مرتضى'];
    S.customers = [
      for (var i = 0; i < names.length; i++)
        Customer(id: 'c$i', name: names[i], meterNo: 'M-${1000 + i}', amps: 10)
          ..readings = [ReadingRec(id: 'r$i', customerId: 'c$i', date: DateTime.now(), value: 1234.0 + i * 400, previous: 1100, kwh: 134, price: 0.4, total: 63 + i * 5)]
          ..payments = i % 3 == 0 ? [Payment(id: 'p$i', customerId: 'c$i', amount: 63.0 + i * 5, base: 63.0 + i * 5, date: DateTime.now())] : i % 3 == 1 ? [Payment(id: 'p$i', customerId: 'c$i', amount: 20, base: 20, date: DateTime.now())] : [],
    ];
    S.payments = [for (final c in S.customers) ...c.payments];
    await tester.pumpWidget(const MeterApp());
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);
    await expectLater(find.byType(MeterApp), matchesGoldenFile('shots/home.png'));
    await tester.tap(find.text('التحصيل'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MeterApp), matchesGoldenFile('shots/collect.png'));
    expect(find.byType(CollectTab), findsOneWidget);
    Navigator.of(tester.element(find.byType(CollectTab))).push(MaterialPageRoute(builder: (_) => InvoiceScreen(S.customers[2], S.customers[2].readings.first)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MeterApp), matchesGoldenFile('shots/invoice.png'));
    Navigator.of(tester.element(find.byType(InvoiceScreen))).pop();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(CollectTab))).push(MaterialPageRoute(builder: (_) => const DataScreen()));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MeterApp), matchesGoldenFile('shots/data.png'));
  });
}
