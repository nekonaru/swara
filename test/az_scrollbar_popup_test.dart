import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/widgets/az_scrollbar.dart';

// The A-Z bubble is a single letter on a solid bubble. A divider or an
// underline under the letter reads as a rendering glitch, so the popup is
// pinned to stay clean while the rail keeps its scroll behavior.
void main() {
  testWidgets('the letter popup draws no divider or underline', (tester) async {
    final selected = <String>[];
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Row(
          children: [
            const Expanded(child: SizedBox()),
            SizedBox(
              width: 20,
              child: AzScrollbar(
                availableLetters: const {'A', 'B', 'C'},
                onLetterSelected: selected.add,
              ),
            ),
          ],
        ),
      ),
    ));
    await tester.pump();

    final rail = find.byType(AzScrollbar);
    // Hold the finger on the rail so the bubble is still up while asserting.
    // Start near the top so the nearest available letter is A.
    final gesture = await tester.startGesture(
      tester.getTopLeft(rail) + const Offset(10, 8),
    );
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();

    // The bubble follows the finger and shows the letter.
    expect(find.text('B'), findsOneWidget);
    expect(selected, contains('B'));
    // Nothing draws a line under the letter.
    expect(find.byType(Divider), findsNothing);
    final letter = tester.widget<Text>(find.text('B'));
    expect(letter.style?.decoration, TextDecoration.none);

    // Releasing fades the bubble out again; the rail keeps working.
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('B'), findsNothing);
  });
}
