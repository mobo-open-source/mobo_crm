import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_crm/global_methods/services/global_method.dart';

const _noItemsToInvoice = '''
Cannot create an invoice. No items are available to invoice.

To resolve this issue, please ensure that:
   • The products have been delivered before attempting to invoice them.
   • The invoicing policy of the product is configured correctly.

If you want to invoice based on ordered quantities instead:
   • For consumable or storable products, open the product, go to the 'General Information' tab and change the 'Invoicing Policy' from 'Delivered Quantities' to 'Ordered Quantities'.
   • For services (and other products), change the 'Invoicing Policy' to 'Prepaid/Fixed Price'.''';

Future<void> _openDialog(WidgetTester tester, {required Brightness brightness}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => GlobalMethod.showErrorDialog(
                error: _noItemsToInvoice,
                ctx: context,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('GlobalMethod.showErrorDialog with a long Odoo message', () {
    for (final brightness in Brightness.values) {
      testWidgets('fits a small phone without overflowing ($brightness)',
          (tester) async {
        // A compact phone: 320 x 568 logical pixels.
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await _openDialog(tester, brightness: brightness);

        expect(find.text('Invalid Operation'), findsOneWidget);
        expect(find.textContaining('Cannot create an invoice.'), findsOneWidget);
        expect(find.byIcon(Icons.close), findsOneWidget);
        // A RenderFlex overflow would be reported as a pending exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the last paragraph is reachable by scrolling', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _openDialog(tester, brightness: Brightness.light);

      final message = find.byType(SingleChildScrollView);
      expect(message, findsOneWidget);
      await tester.drag(message, const Offset(0, -2000));
      await tester.pumpAndSettle();

      final scrollable = tester.state<ScrollableState>(
          find.descendant(of: message, matching: find.byType(Scrollable)));
      expect(scrollable.position.pixels, scrollable.position.maxScrollExtent);
      expect(tester.takeException(), isNull);
    });

    testWidgets('close button dismisses it', (tester) async {
      await _openDialog(tester, brightness: Brightness.light);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Invalid Operation'), findsNothing);
    });
  });
}
