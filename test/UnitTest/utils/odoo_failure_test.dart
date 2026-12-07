import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_crm/utils/odoo_failure.dart';
import 'package:odoo_rpc/odoo_rpc.dart';

/// Odoo's wording when a sale order has nothing to invoice yet.
const _noItemsToInvoice = '''
Cannot create an invoice. No items are available to invoice.

To resolve this issue, please ensure that:
   • The products have been delivered before attempting to invoice them.
   • The invoicing policy of the product is configured correctly.

If you want to invoice based on ordered quantities instead:
   • For consumable or storable products, open the product, go to the 'General Information' tab and change the 'Invoicing Policy' from 'Delivered Quantities' to 'Ordered Quantities'.
   • For services (and other products), change the 'Invoicing Policy' to 'Prepaid/Fixed Price'.''';

/// What `odoo_rpc` 0.6 puts in `OdooException.message`: the server's error map
/// printed with `toString()`.
OdooException _serverRefusal(String exceptionName, String message) {
  return OdooException(
    '{code: 200, message: Odoo Server Error, data: {name: odoo.exceptions.$exceptionName, '
    'debug: Traceback (most recent call last):\n'
    '  File "/odoo/http.py", line 1, in _call_function\n'
    'odoo.exceptions.$exceptionName: $message\n'
    ', message: $message, arguments: [$message, 3], context: {}}}',
  );
}

void main() {
  group('describeOdooFailure.fullMessage', () {
    test('keeps every paragraph and bullet of a UserError, as Odoo shows it',
        () {
      final failure = describeOdooFailure(
        _serverRefusal('UserError', _noItemsToInvoice),
        action: 'create this invoice',
      );

      expect(failure.kind, OdooFailureKind.validation);
      expect(failure.fullMessage, _noItemsToInvoice);
      expect(failure.fullMessage, contains('\n\nTo resolve this issue'));
      expect(failure.fullMessage, contains('   • The products have been'));
    });

    test('headline stays the first sentence for toasts', () {
      final failure = describeOdooFailure(
        _serverRefusal('UserError', _noItemsToInvoice),
        action: 'create this invoice',
      );

      expect(failure.headline,
          'Cannot create an invoice. No items are available to invoice.');
    });

    test('single-line ValidationError is returned whole', () {
      final failure = describeOdooFailure(
        _serverRefusal('ValidationError', 'The down payment is too high.'),
        action: 'create this invoice',
      );

      expect(failure.fullMessage, 'The down payment is too high.');
    });

    test('access error carries Odoo\'s explanation too', () {
      final failure = describeOdooFailure(
        _serverRefusal('AccessError',
            'Sorry, you are not allowed to create this document.'),
        action: 'create this invoice',
      );

      expect(failure.kind, OdooFailureKind.accessDenied);
      expect(failure.fullMessage,
          'Sorry, you are not allowed to create this document.');
    });

    test('is null when Odoo only said "Odoo Server Error"', () {
      final failure = describeOdooFailure(
        OdooException(
            '{code: 200, message: Odoo Server Error, data: {name: builtins.KeyError, '
            'debug: Traceback..., message: Odoo Server Error, arguments: [x], context: {}}}'),
        action: 'create this invoice',
      );

      expect(failure.fullMessage, isNull);
    });

    test('is null for a network failure, so the caller falls back to a toast',
        () {
      final failure = describeOdooFailure(
        const SocketException('no route to host'),
        action: 'create this invoice',
      );

      expect(failure.kind, OdooFailureKind.network);
      expect(failure.fullMessage, isNull);
    });
  });
}
