import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meterreader/main.dart';
import 'package:meterreader/models.dart';
import 'package:meterreader/screens_admin.dart';
import 'package:meterreader/screens_auth.dart';
import 'package:meterreader/store.dart';
import 'package:meterreader/ui.dart';

void main() {
  testWidgets('screen switches after login and language toggles at once', (tester) async {
    SharedPreferences.setMockInitialValues({'s_refresh': 'r', 's_uid': 'u1', 'lang': 'ar'});
    S = Store(await SharedPreferences.getInstance());
    await tester.pumpWidget(const MeterApp());
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('العربية'), findsOneWidget);
    S.me = Profile('u1', 'owner', 'admin', 'u1');
    S.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AdminShell), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
