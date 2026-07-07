import 'package:flutter_test/flutter_test.dart';

import 'package:joker_hat/main.dart';

void main() {
  testWidgets('App boots into the loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const JokerHatApp());
    await tester.pump();

    expect(find.textContaining('Loading'), findsOneWidget);
  });
}
