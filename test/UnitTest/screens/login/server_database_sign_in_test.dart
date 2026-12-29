import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_crm/core/company/services/company_session_service.dart';
import 'package:mobo_crm/models/LoginPage/session_model.dart';
import 'package:mobo_crm/services/app_install_check.dart';
import 'package:mobo_crm/services/auth_service.dart';
import 'package:mobo_crm/services/login_service.dart';
import 'package:mobo_crm/services/odoo_server_database.dart';
import 'package:mobo_crm/services/storage_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockStorageService extends Mock implements StorageService {}

class _MockAppInstallCheck extends Mock implements AppInstallCheck {}

class _MockCompanySessionService extends Mock
    implements CompanySessionService {}

/// An Odoo server that hides its database list but picks a database itself
/// (`db_name`, single-database `dbfilter`): its login form signs anyone in on
/// `picked`, as user 7.
class _FakeOdoo {
  bool refuse = false;
  bool twoFactor = false;

  late HttpServer _server;

  /// `METHOD path` of every request, in order.
  final requests = <String>[];

  String get url => 'http://127.0.0.1:${_server.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_server.forEach(_handle));
  }

  Future<void> stop() => _server.close(force: true);

  int count(String request) => requests.where((r) => r == request).length;

  Future<void> _handle(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final path = request.uri.path;
    requests.add('${request.method} $path');
    final response = request.response;

    if (path == '/web/login') {
      if (request.method == 'GET') {
        response
          ..headers.contentType = ContentType.html
          ..headers.add('set-cookie', 'session_id=page-sid; Path=/')
          ..write(
            '<form><input type="hidden" name="csrf_token" value="tok"/></form>',
          );
      } else if (refuse) {
        response
          ..headers.contentType = ContentType.html
          ..write('<p class="alert alert-danger">Wrong login/password</p>');
      } else {
        response
          ..statusCode = HttpStatus.seeOther
          ..headers.set('location', twoFactor ? '/web/login/totp' : '/odoo')
          ..headers.add('set-cookie', 'session_id=form-sid; Path=/');
      }
      await response.close();
      return;
    }

    final json = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    final params = (json is Map ? json['params'] : null) as Map? ?? {};
    dynamic result;
    if (path == '/web/session/get_session_info') {
      result = {
        'uid': 7,
        'is_system': false,
        'user_context': {'lang': 'en_US', 'tz': 'UTC'},
        'db': 'picked',
        'server_version': '18.0',
        'name': 'Light',
        'username': 'light',
        'partner_id': 9,
      };
    } else if (path == '/web/dataset/call_kw') {
      result = params['method'] == 'read'
          ? [
              {
                'id': 7,
                'company_id': [1, 'Co'],
              },
            ]
          : false;
    } else {
      result = {};
    }

    response
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'jsonrpc': '2.0', 'id': 1, 'result': result}));
    await response.close();
  }
}

/// A server that picks its own database is signed into once: the session its
/// login page opens is the app's sign-in. Signing in again by name would show
/// the phone twice in Odoo's Devices list.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final signedIn = SessionModel(
    sessionId: 'form-sid',
    userId: 7,
    userLogin: 'light',
    userName: 'Light',
    serverVersion: '18.0',
    userLang: 'en_US',
    userTimezone: 'UTC',
    partnerId: 9,
    companyId: 1,
    companyName: 'Co',
    isSystem: false,
    version: 18,
    allowedCompanyIds: [1],
  );

  late _FakeOdoo odoo;
  late _MockStorageService storage;
  late _MockAppInstallCheck installCheck;
  late _MockCompanySessionService sessions;
  late LoginService loginService;

  setUpAll(() {
    // The test binding blocks real sockets; the fake server needs loopback.
    HttpOverrides.global = null;
    registerFallbackValue(signedIn);
  });

  setUp(() async {
    // No stored user id, so the portal-user check short-circuits to false.
    SharedPreferences.setMockInitialValues({});
    odoo = _FakeOdoo();
    await odoo.start();

    storage = _MockStorageService();
    installCheck = _MockAppInstallCheck();
    sessions = _MockCompanySessionService();
    loginService = LoginService(
      storageService: storage,
      appInstallCheck: installCheck,
      sessionService: sessions,
    );

    when(() => sessions.loginAndSaveSession(
          serverUrl: any(named: 'serverUrl'),
          database: any(named: 'database'),
          userLogin: any(named: 'userLogin'),
          password: any(named: 'password'),
          existingSessionId: any(named: 'existingSessionId'),
        )).thenAnswer((_) async => true);
    when(() => sessions.getCurrentSession()).thenAnswer((_) async => signedIn);
    when(() => storage.saveSession(any())).thenAnswer((_) async {});
    when(() => storage.saveLoginState(
          isLoggedIn: any(named: 'isLoggedIn'),
          database: any(named: 'database'),
          url: any(named: 'url'),
        )).thenAnswer((_) async {});
    when(() => storage.saveAccount(any())).thenAnswer((_) async {});
    when(() => installCheck.requiredModulesBlock())
        .thenAnswer((_) async => null);
  });

  tearDown(() => odoo.stop());

  Future<LoginResult> login() => loginService.loginOnServerDatabase(
        serverUrl: odoo.url,
        username: 'light',
        password: 'secret',
      );

  group('login on a server that picks its own database', () {
    test('signs in once, through the login form, and keeps that session',
        () async {
      final result = await login();

      expect(result.status, LoginStatus.success);
      expect(result.database, 'picked');
      expect(odoo.count('POST /web/login'), 1);
      expect(odoo.count('POST /web/session/authenticate'), 0);
      expect(odoo.count('POST /web/session/destroy'), 0);

      verify(() => sessions.loginAndSaveSession(
            serverUrl: odoo.url,
            database: 'picked',
            userLogin: 'light',
            password: 'secret',
            existingSessionId: 'form-sid',
          )).called(1);
      verify(() => storage.saveLoginState(
            isLoggedIn: true,
            database: 'picked',
            url: odoo.url,
          )).called(1);
      final account = verify(() => storage.saveAccount(captureAny()))
          .captured
          .single as Map<String, dynamic>;
      expect(account['sessionId'], 'form-sid');
      expect(account['database'], 'picked');
      expect(account['password'], 'secret');
    });

    test('the signed-in session is taken up without signing in again',
        () async {
      final session = await AuthService().authenticateOdoo(
        url: odoo.url,
        database: 'picked',
        username: 'light',
        password: 'secret',
        sessionId: 'form-sid',
      );

      expect(session?.sessionId, 'form-sid');
      expect(session?.userId, 7);
      expect(session?.companyId, 1);
      expect(odoo.count('POST /web/session/authenticate'), 0);
      expect(odoo.count('POST /web/session/destroy'), 0);
    });

    test("shows Odoo's refusal", () async {
      odoo.refuse = true;

      final result = await login();

      expect(result.status, LoginStatus.serverError);
      expect(
        result.error,
        isA<ServerDatabaseSignInException>().having(
          (e) => e.message,
          'message',
          'Incorrect email or password. Please check your login credentials.',
        ),
      );
      verifyNever(() => sessions.loginAndSaveSession(
            serverUrl: any(named: 'serverUrl'),
            database: any(named: 'database'),
            userLogin: any(named: 'userLogin'),
            password: any(named: 'password'),
            existingSessionId: any(named: 'existingSessionId'),
          ));
    });

    test('asks for the two-factor code', () async {
      odoo.twoFactor = true;

      final result = await login();

      expect(result.status, LoginStatus.totpRequired);
      expect(odoo.count('POST /web/session/destroy'), 0);
      verifyNever(() => sessions.loginAndSaveSession(
            serverUrl: any(named: 'serverUrl'),
            database: any(named: 'database'),
            userLogin: any(named: 'userLogin'),
            password: any(named: 'password'),
            existingSessionId: any(named: 'existingSessionId'),
          ));
    });
  });
}
