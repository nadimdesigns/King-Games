import 'package:flutter_test/flutter_test.dart';

import 'package:schoolzee_flutter/app_state.dart';
import 'package:schoolzee_flutter/school_app.dart';

void main() {
  testWidgets('open a student, delete it into the Recycle Bin, restore it', (tester) async {
    await store.load();
    await tester.pumpWidget(const ShikkhaLoyApp());
    await tester.tap(find.text('Students'));
    await tester.pumpAndSettle();
    final first = store.active.first;
    await tester.tap(find.text(first.name).first);
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete student?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(store.trash.map((s) => s.id), contains(first.id));
    expect(store.active.map((s) => s.id), isNot(contains(first.id)));
    await store.restore(first);
    expect(store.trash, isEmpty);
  });
}
