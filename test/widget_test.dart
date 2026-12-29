import 'package:flutter_test/flutter_test.dart';
import 'package:hafiye/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Verify HafiyeApp builds without crashing
    await tester.pumpWidget(const HafiyeApp());
  });
}
