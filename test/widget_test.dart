import 'package:flutter_test/flutter_test.dart';

import 'package:remind_me_there/main.dart';

void main() {
  testWidgets('Shows welcome screen', (WidgetTester tester) async {
    await tester.pumpWidget(const RemindMeThereApp());

    expect(find.text('RemindMeThere'), findsOneWidget);
    expect(
      find.text('Location-based reminders, right when you arrive.'),
      findsOneWidget,
    );
  });
}
