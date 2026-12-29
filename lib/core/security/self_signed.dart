import 'dart:io';
import 'package:http/io_client.dart';

import '../../services/device_user_agent.dart';

/// Creates an [HttpClient] that accepts every SSL certificate, including
/// invalid, expired and self-signed ones, so the app can reach Odoo servers
/// that use them.
///
/// Because the certificate is never verified, connections to a server with a
/// bad certificate are open to interception.
HttpClient _getHttpClient() {
  final client = HttpClient()
    ..badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
  return client;
}

/// The single app-wide [IOClient] built on the certificate-accepting client,
/// sending [DeviceUserAgent.value] as `User-Agent` so Odoo's Devices list
/// names this phone.
///
/// Every `OdooClient` shares it, so it must never be closed.
final ioClient = DeviceUserAgentClient(IOClient(_getHttpClient()));
