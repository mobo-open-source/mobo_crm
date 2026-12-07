import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// A StatefulWidget that displays an Odoo login page inside an In-App WebView.
///
/// This widget allows users to open a specified Odoo server URL and handles
/// the full login flow, including loading indicators, error handling, and
/// page refresh functionality. It provides visual feedback while the page is
/// loading and shows a friendly error message when the connection fails. Users
/// can retry connecting or reload the page using built-in buttons.
///
/// Example usage:
/// ```dart
/// OdooLoginPage(
///   url: 'https://your-odoo-server.com/web/login',
///   title: 'Odoo Login',
/// )
/// ```
///
/// Features:
/// - Linear progress bar while page is loading.
/// - Circular progress indicator for initial load.
/// - Handles HTTP errors and load failures gracefully.
/// - Allows manual refresh and retry on connection errors.
class OdooLoginPage extends StatefulWidget {
  /// Full URL to open, such as the server's `/web/login` or account page.
  final String url;

  /// Text shown in the app bar.
  final String title;
  const OdooLoginPage({super.key, required this.url, required this.title});

  @override
  State<OdooLoginPage> createState() => _OdooLoginPageState();
}

/// State for [OdooLoginPage]: owns the web view controller and the loading and error flags.
///
/// Accepts any server TLS certificate in the web view so servers with
/// self-signed certificates can be reached.
class _OdooLoginPageState extends State<OdooLoginPage> {
  /// Whether the page is still loading; shows the full-screen loader at the start of a load.
  bool isLoading = true;

  /// Whether the main page failed to load, which swaps the web view for the error screen.
  bool hasError = false;

  /// Description of the last main-page failure, or null when there is none.
  String? errorMessage;

  /// Controller of the embedded web view, available once `onWebViewCreated` has fired.
  late InAppWebViewController webViewController;

  /// Page load progress from 0.0 to 1.0, driving the thin progress bar at the top.
  double loadingProgress = 0.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF181A20) : Colors.grey[50],
        appBar: AppBar(
          backgroundColor: isDark ? const Color(0xFF181A20) : Colors.grey[50],
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new,
                color: isDark ? Colors.white : Colors.black),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            widget.title,
            style: TextStyle(
                color: isDark ? Colors.white : Colors.black, fontSize: 18),
          ),
          actions: [
            if (!isLoading && !hasError)
              IconButton(
                icon: Icon(Icons.refresh,
                    color: isDark ? Colors.white : Colors.black),
                onPressed: _refreshWebView,
              ),
          ],
        ),
        body: Stack(
          children: [
            if (hasError)
              _buildErrorWidget()
            else
              Container(
                color: isDark ? const Color(0xFF181A20) : Colors.white,
                child: InAppWebView(
                  initialUrlRequest: URLRequest(url: WebUri(widget.url)),
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    useShouldOverrideUrlLoading: true,
                    useOnLoadResource: true,
                    transparentBackground: true,
                    cacheEnabled: true,
                    clearCache: false,
                    supportZoom: true,
                    builtInZoomControls: false,
                    displayZoomControls: false,
                  ),
                  onWebViewCreated: (controller) {
                    webViewController = controller;
                  },
                  onLoadStart: (controller, url) {
                    setState(() {
                      isLoading = true;
                      hasError = false;
                      errorMessage = null;
                      loadingProgress = 0.0;
                    });
                  },
                  onProgressChanged: (controller, progress) {
                    setState(() {
                      loadingProgress = progress / 100.0;
                    });
                  },
                  onLoadStop: (controller, url) async {
                    setState(() {
                      isLoading = false;
                      loadingProgress = 1.0;
                    });

                    Future.delayed(const Duration(milliseconds: 500), () {
                      if (mounted) {
                        setState(() {
                          loadingProgress = 0.0;
                        });
                      }
                    });
                  },
                  onReceivedError: (controller, request, error) {
                    // Failures of sub-resources are ignored; only the main page counts.
                    if (!(request.isForMainFrame ?? false)) return;
                    setState(() {
                      isLoading = false;
                      hasError = true;
                      errorMessage = error.description;
                      loadingProgress = 0.0;
                    });
                  },
                  onReceivedHttpError: (controller, request, errorResponse) {
                    // HTTP errors of sub-resources are ignored; only the main page counts.
                    if (!(request.isForMainFrame ?? false)) return;
                    final statusCode = errorResponse.statusCode ?? -1;
                    final description = errorResponse.reasonPhrase ?? '';
                    setState(() {
                      isLoading = false;
                      hasError = true;
                      errorMessage = 'HTTP Error $statusCode: $description';
                      loadingProgress = 0.0;
                    });
                  },
                  shouldOverrideUrlLoading: (controller, navigationAction) async {
                    return NavigationActionPolicy.ALLOW;
                  },
                  onReceivedServerTrustAuthRequest: (controller, challenge) async {
                    return ServerTrustAuthResponse(
                      action: ServerTrustAuthResponseAction.PROCEED,
                    );
                  },
                ),
              ),

            if (loadingProgress > 0.0 && loadingProgress < 1.0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: loadingProgress,
                  backgroundColor: isDark ? Colors.grey[700] : Colors.grey[200],
                  color: Theme.of(context).primaryColor,
                  minHeight: 3,
                ),
              ),

            if (isLoading && loadingProgress < 0.3)
              Container(
                color: isDark ? const Color(0xFF181A20) : Colors.white,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        color: Theme.of(context).primaryColor,
                        strokeWidth: 3,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Loading Odoo...',
                        style: TextStyle(
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Please wait while we connect to your server',
                        style: TextStyle(
                          color: isDark ? Colors.grey[600] : Colors.grey[500],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Builds the "Connection Failed" screen with a Retry button, shown when the main page fails to load.
  Widget _buildErrorWidget() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark ? const Color(0xFF181A20) : Colors.white,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.wifi_off,
                size: 48,
                color: isDark ? Colors.grey[600] : Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'Connection Failed',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Unable to connect to server',
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _retryConnection,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
  /// Clears the error state and reloads the page.
  void _retryConnection() {
    setState(() {
      hasError = false;
      errorMessage = null;
      isLoading = true;
    });

    webViewController.reload();
  }

  /// Reloads the current page, used by the app bar refresh button.
  void _refreshWebView() {
    webViewController.reload();
  }

  @override
  void dispose() {
    super.dispose();
  }
}
