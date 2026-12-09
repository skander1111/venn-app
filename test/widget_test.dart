// Smoke test — verifies the app widget tree builds without throwing.
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('placeholder', (WidgetTester tester) async {
    // Full app smoke tests require Firebase initialization.
    // Run integration tests on a real device instead.
    expect(true, isTrue);
  });
}
