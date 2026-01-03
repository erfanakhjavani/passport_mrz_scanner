import 'package:flutter_test/flutter_test.dart';
import 'package:safar_cash/main.dart';

void main() {
  testWidgets('Demo app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PassportVerificationDemoApp());
    await tester.pumpAndSettle();

    expect(find.text('Passport Verification Demo'), findsWidgets);
  });
}
