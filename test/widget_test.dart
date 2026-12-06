import 'package:flutter_test/flutter_test.dart';

import 'package:schoolzee_flutter/main.dart';

void main() {
  testWidgets('home grid opens a page and the bottom bar switches tabs', (tester) async {
    await tester.pumpWidget(const SchoolzeeApp());
    expect(find.text('Meridian Coaching Center'), findsOneWidget);
    await tester.tap(find.text('All Classes'));
    await tester.pumpAndSettle();
    expect(find.text('Play Group'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    expect(find.text('সেটিংস'), findsWidgets);
  });
}
