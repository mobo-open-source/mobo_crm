import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_crm/core/security/self_signed.dart';
import 'package:mobo_crm/services/device_user_agent.dart';
import 'package:mobo_crm/services/network_service.dart';
import 'package:odoo_rpc/odoo_rpc.dart';

void main() {
  group('DeviceUserAgent.build', () {
    test('the moto g45 5G reads as the app, then the phone', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        osVersion: '15',
        model: 'Motorola moto g45 5G',
        appVersion: '1.0.0',
      );
      expect(
        ua,
        'MoboCRM/1.0.0 (Linux; Android 15; Motorola moto g45 5G) '
        'Mozilla/5.0',
      );
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test(
      'Android: app name, then the device; Odoo reads "Android Mozilla"',
      () {
        final ua = DeviceUserAgent.build(
          platform: DevicePlatform.android,
          osVersion: '14',
          model: 'Google Pixel 7',
          appVersion: '2.0.1',
        );
        expect(
          ua,
          'MoboCRM/2.0.1 (Linux; Android 14; Google Pixel 7) Mozilla/5.0',
        );
        expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
      },
    );

    test('iPhone: Odoo reads "Iphone Mozilla"', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.iphone,
        osVersion: '17.5',
        model: 'iPhone 15 Pro',
        appVersion: '2.0.1',
      );
      expect(ua, contains('iPhone 15 Pro'));
      expect(DeviceUserAgent.odooReads(ua), ('iphone', 'mozilla'));
    });

    test('iPad: Odoo reads "Ipad Mozilla"', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.ipad,
        osVersion: '17.5',
        model: 'iPad Air',
      );
      expect(ua, contains('iPad Air'));
      expect(DeviceUserAgent.odooReads(ua), ('ipad', 'mozilla'));
    });

    test('a model Odoo would read as a browser is left out', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        osVersion: '14',
        model: 'Motorola Edge 40',
        appVersion: '2.0.1',
      );
      expect(ua, isNot(contains('Edge')));
      expect(ua, contains('Android 14'));
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test('a model Odoo would read as another platform is left out', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        model: 'Studios Phone',
      );
      expect(ua, isNot(contains('Studios')));
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test('characters that could break the header are removed', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        model: 'Pixel (7);\r\nX-Evil: 1',
      );
      expect(ua, isNot(contains('\n')));
      expect(ua, isNot(contains(':')));
      expect('('.allMatches(ua).length, 1);
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });
  });

  group('DeviceUserAgent.odooReads matches Odoo on real browsers', () {
    test('Chrome on Linux', () {
      expect(
        DeviceUserAgent.odooReads(
          'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36',
        ),
        ('linux', 'chrome'),
      );
    });

    test("Dart's default client is unknown to Odoo", () {
      expect(DeviceUserAgent.odooReads('Dart/3.11 (dart:io)'), (null, null));
    });
  });

  group('every Odoo request carries the device user agent', () {
    late HttpServer server;
    late List<String?> seen;
    late String url;

    setUp(() async {
      seen = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        seen.add(request.headers.value(HttpHeaders.userAgentHeader));
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write('{"jsonrpc": "2.0", "id": 1, "result": ["demo"]}')
          ..close();
      });
      url = 'http://127.0.0.1:${server.port}';
    });

    tearDown(() => server.close(force: true));

    test('odoo_rpc calls over the shared ioClient', () async {
      final client = OdooClient(url, httpClient: ioClient);
      await client.callRPC('/web/database/list', 'call', {});
      expect(seen, [DeviceUserAgent.value]);
      expect(seen.first, startsWith('MoboCRM'));
    });

    test('the database list, sent over dart:io', () async {
      expect(await NetworkService().fetchDatabaseList(url), ['demo']);
      expect(seen, [DeviceUserAgent.value]);
    });
  });
}
