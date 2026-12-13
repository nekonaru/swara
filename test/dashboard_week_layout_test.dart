import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swara/screens/dashboard_screen.dart';

// The week activity row used spaceBetween with fixed-width day columns.
// At a 2.3x text scale on a 320dp screen the labels outgrew the row.
// The row is now pumped directly (no database) at that scale.
void main() {
  testWidgets('week activity row does not overflow at 2.3x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const days = <WeekActivityDay>[
      (label: 'Sun', hasData: true, isToday: false),
      (label: 'Mon', hasData: false, isToday: false),
      (label: 'Tue', hasData: true, isToday: false),
      (label: 'Wed', hasData: false, isToday: true),
      (label: 'Thu', hasData: true, isToday: false),
      (label: 'Fri', hasData: false, isToday: false),
      (label: 'Saturday', hasData: true, isToday: false),
    ];

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(2.3)),
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: WeekActivityRow(days: days),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Each day gets an equal Expanded share, like the bar chart labels.
    final row = tester.widget<Row>(
      find.byWidgetPredicate(
          (w) => w is Row && w.children.length == 7),
    );
    expect(
        row.children.whereType<Expanded>(), hasLength(7));
    expect(find.text('Wed'), findsOneWidget);
  });
}
