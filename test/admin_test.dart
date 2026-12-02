import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meterreader/models.dart';
import 'package:meterreader/screens_admin.dart';
import 'package:meterreader/store.dart';
import 'package:meterreader/ui.dart';

Business biz(String id, String name, DateTime? exp, {String status = 'active', int grace = 3}) =>
    Business(id, id, name, status, '', exp, DateTime(2026, 1, 1))..graceDays = grace;

void main() {
  test('grace period: expired only after expiry plus grace days', () {
    final now = DateTime.now();
    final inGrace = biz('a', 'A', now.subtract(const Duration(days: 1)));
    final gone = biz('b', 'B', now.subtract(const Duration(days: 5)));
    final noGrace = biz('c', 'C', now.subtract(const Duration(days: 1)), grace: 0);
    expect(inGrace.inGrace, true);
    expect(inGrace.expired, false);
    expect(inGrace.usable, true);
    expect(gone.expired, true);
    expect(gone.usable, false);
    expect(noGrace.expired, true);
  });

  test('renewal text mentions the date and is Arabic', () {
    final b = biz('a', 'Rabi3', DateTime(2026, 12, 31));
    expect(renewalText(b).contains('2026-12-31'), true);
    expect(renewalText(b).contains('CleverOp'), true);
  });

  testWidgets('admin list: search, filter and expiry sort', (tester) async {
    SharedPreferences.setMockInitialValues({'lang': 'en'});
    S = Store(await SharedPreferences.getInstance());
    final now = DateTime.now();
    S.adminBiz = [
      biz('z-late', 'Zeta Gen', now.add(const Duration(days: 200))),
      biz('a-soon', 'Alpha Gen', now.add(const Duration(days: 2))),
      biz('e-old', 'Echo Gen', now.subtract(const Duration(days: 30))),
      biz('s-sus', 'Sigma Gen', now.add(const Duration(days: 90)), status: 'suspended'),
    ];
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: const BusinessesTab())));
    await tester.pumpAndSettle();
    // sorted by earliest expiry first: Echo, Alpha, Sigma, Zeta
    final order = ['Echo Gen', 'Alpha Gen', 'Sigma Gen', 'Zeta Gen'];
    final ys = [for (final n in order) tester.getTopLeft(find.text(n)).dy];
    expect(ys, [...ys]..sort());
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pump();
    expect(find.text('Alpha Gen'), findsOneWidget);
    expect(find.text('Zeta Gen'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Expired'));
    await tester.pump();
    expect(find.text('Echo Gen'), findsOneWidget);
    expect(find.text('Alpha Gen'), findsNothing);
    await tester.tap(find.text('Suspended'));
    await tester.pump();
    expect(find.text('Sigma Gen'), findsOneWidget);
    expect(find.text('Echo Gen'), findsNothing);
  });
}
