import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobo_crm/core/company/services/company_session_service.dart';
import 'package:mobo_crm/core/company/session/company_session_manager.dart';
import 'package:mobo_crm/global_methods/services/isar_caching_service.dart';
import 'package:mobo_crm/screens/lead/isar/lead_form_data_model.dart';
import 'package:mobo_crm/screens/lead/providers/lead_form_provider.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mock classes to simulate dependencies and external services
class MockBuildContext extends Mock implements BuildContext {}

class MockSessionService extends Mock implements CompanySessionService {}

class MockOdooClient extends Mock implements OdooClient {}

class MockIsarService extends Mock implements IsarService {}

class FakeLeadFormDataModel extends Fake implements LeadFormDataModel {}

/// A test subclass of [LeadFormProvider] overriding fetchStatus to avoid actual API calls
class TestLeadFormProvider extends LeadFormProvider {
  TestLeadFormProvider({
    required super.sessionService,
    required super.isarService,
  });

  @override
  Future<void> fetchStatus(OdooClient client, dynamic lead,
      {bool loading = false}) async {}
}

/// A loopback stand-in for the Odoo server.
///
/// [LeadFormProvider.saveChanges] sends its write through the static
/// `CompanySessionManager` rather than through the injected session service,
/// so the test answers the JSON-RPC calls at the HTTP level instead.
class FakeOdooServer {
  FakeOdooServer._(this._server);

  final HttpServer _server;

  /// Every `call_kw` payload received, in order (`fields_get` excluded).
  final List<Map<String, dynamic>> calls = [];

  /// Result returned for a `write`; ignored when [writeError] is set.
  dynamic writeResult = true;

  /// When set, a `write` is answered with an Odoo error carrying this text.
  String? writeError;

  String get url => 'http://${_server.address.host}:${_server.port}';

  static Future<FakeOdooServer> start() async {
    final server =
        await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = FakeOdooServer._(server);
    server.listen(fake._handle);
    return fake;
  }

  Future<void> _handle(HttpRequest request) async {
    final body = jsonDecode(await utf8.decoder.bind(request).join());
    final params = Map<String, dynamic>.from(body['params'] as Map);
    final method = params['method'];

    Object response;
    if (method == 'fields_get') {
      // No schema: the app then sends its payload through unchanged.
      response = {
        'error': {'code': 200, 'message': 'Odoo Server Error: no schema'}
      };
    } else {
      calls.add(params);
      response = writeError != null
          ? {
              'error': {'code': 200, 'message': writeError}
            }
          : {'result': writeResult};
    }
    request.response
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'jsonrpc': '2.0', 'id': body['id'], ...response as Map}));
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockBuildContext mockBuildContext;
  late MockSessionService mockSessionService;
  late MockOdooClient mockOdooClient;
  late MockIsarService mockIsarService;
  late LeadFormProvider provider;

  /// Register fallback values for mocking
  setUpAll(() {
    registerFallbackValue(FakeLeadFormDataModel());
    // The test binding blocks real sockets; the fake server needs loopback.
    HttpOverrides.global = null;
  });

  /// Setup dependencies before each test
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockBuildContext = MockBuildContext();
    mockSessionService = MockSessionService();
    mockOdooClient = MockOdooClient();
    mockIsarService = MockIsarService();
    provider = TestLeadFormProvider(
      sessionService: mockSessionService,
      isarService: mockIsarService,
    );

    when(() => mockBuildContext.mounted).thenReturn(true);
  });

  /// Group of tests for `LeadFormProvider.saveChanges` method
  group("LeadFormProvider.saveChanges - ", () {
    late FakeOdooServer server;

    setUp(() async {
      server = await FakeOdooServer.start();
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'sessionId': 'session_123',
        'url': server.url,
        'database': 'demo',
        'odoo_session_id_raw': 'session_123',
        'userId': 1,
        'companyId': 1,
        'version': 17,
      });
      await CompanySessionManager.clearSessionCache();
      provider.isloading = false;
      provider.isEdit = true;
      provider.nameController.text = 'Updated Lead';
    });

    tearDown(() async {
      await CompanySessionManager.clearSessionCache();
      await server.close();
    });

    /// Test that saveChanges writes the edited lead and leaves edit mode
    test('Should update lead successfully', () async {
      final result = await provider
          .saveChanges(mockOdooClient, mockBuildContext, {'id': 1});
      expect(result, true);

      expect(server.calls, hasLength(1));
      final call = server.calls.single;
      expect(call['model'], 'crm.lead');
      expect(call['method'], 'write');
      final args = call['args'] as List;
      expect(args[0], [1]);
      expect((args[1] as Map)['name'], 'Updated Lead');
      expect(provider.isEdit, false);
      expect(provider.isChanged, true);
      expect(provider.isloading, false);
    });

    /// Test that saveChanges returns false and stays in edit mode when
    /// the server refuses the write
    test('Should update lead fails', () async {
      server.writeResult = false;

      final result = await provider
          .saveChanges(mockOdooClient, mockBuildContext, {'id': 1});
      expect(result, false);

      expect(server.calls, hasLength(1));
      expect(provider.isEdit, true);
      expect(provider.isloading, false);
    });

    /// Test that an API error is reported to the user and reported as a
    /// failed save rather than thrown at the caller
    test('Should return false when API throws exception', () async {
      server.writeError = 'Odoo Server Error: API Error';

      final result = await provider
          .saveChanges(mockOdooClient, mockBuildContext, {'id': 1});
      expect(result, false);

      expect(server.calls, hasLength(1));
      expect(provider.isEdit, true);
      expect(provider.isloading, false);
    });

    /// Test that an invalid probability is rejected before any request
    test('Should not call the API when probability is invalid', () async {
      provider.probablityController.text = '150';

      final result = await provider
          .saveChanges(mockOdooClient, mockBuildContext, {'id': 1});
      expect(result, false);

      expect(server.calls, isEmpty);
      expect(provider.isEdit, true);
    });

    /// Test that a save already in progress is not started twice
    test('Should ignore a second save while one is in progress', () async {
      provider.isloading = true;

      final result = await provider
          .saveChanges(mockOdooClient, mockBuildContext, {'id': 1});
      expect(result, false);

      expect(server.calls, isEmpty);
    });
  });

  /// Group of tests for `LeadFormProvider.createOpportunity` method
  group("LeadFormProvider.createOpportunity - ", () {
    // A new provider reports isloading until its form data has loaded, and
    // creation is refused meanwhile.
    setUp(() => provider.isloading = false);

    /// Test that createOpportunity returns false when the name field is empty
    test('Should show warning when name is empty', () async {
      provider.nameController.text = '';

      final result = await provider.createOpportunity(
          mockOdooClient, mockBuildContext, 'lead');

      expect(result, false);
    });

    /// Test that createOpportunity successfully creates a lead when valid data is provided
    test('Should create lead successfully', () async {
      provider.nameController.text = "Test Lead";
      when(() => mockSessionService.callKwWithCompany(any()))
          .thenAnswer((_) async => 1);

      final result = await provider.createOpportunity(
          mockOdooClient, mockBuildContext, 'lead');
      expect(result, true);

      verify(() => mockSessionService.callKwWithCompany(any())).called(1);
    });

    /// Test that createOpportunity returns false if the API throws an exception
    test('Should return false when API throws exception', () async {
      provider.nameController.text = "Test Lead";
      when(() => mockSessionService.callKwWithCompany(any()))
          .thenThrow(Exception('API Error'));

      final result = await provider.createOpportunity(
          mockOdooClient, mockBuildContext, 'lead');
      expect(result, false);

      verify(() => mockSessionService.callKwWithCompany(any())).called(1);
    });
  });
}
