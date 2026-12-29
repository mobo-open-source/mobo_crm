import 'dart:async';
import 'dart:convert';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:mobo_crm/bottom_nav_screen.dart';
import 'package:mobo_crm/screens/settings/screens/profile/SwitchAccount/switch_credentials_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../core/security/self_signed.dart';
import '../../../../../models/LoginPage/session_model.dart';
import '../../../../../services/network_service.dart';
import '../../../../../services/odoo_server_database.dart';
import '../../../../../utils/globals.dart';

/// Screen for configuring a server URL and selecting a database for login.
///
/// This screen allows the user to input the server URL, select a database,
/// and navigate to the credentials screen. It also maintains a history of previously
/// used server URLs and databases.
///
/// Features:
/// - Protocol selection (http or https)
/// - URL autocomplete from history
/// - Database selection via dropdown
/// - Validation and error handling for network or server issues
/// - Saves last used server and database in local storage
class ServerUrlScreen extends StatefulWidget {
  /// Server address of the account being switched from, used to prefill the URL field.
  final String serverUrl;

  /// Database of the account being switched from; preselected when the server lists it.
  final String database;

  /// Session of the account being switched from.
  final SessionModel session;

  const ServerUrlScreen({
    super.key,
    required this.serverUrl,
    required this.database,
    required this.session,
  });

  @override
  State<ServerUrlScreen> createState() => _ServerUrlScreenState();
}

/// State for [ServerUrlScreen] managing the input, network requests,
/// and UI state.
class _ServerUrlScreenState extends State<ServerUrlScreen> {
  /// The server address in the field, without a scheme unless one was typed.
  String _url = '';

  /// Controller for the address text field.
  final TextEditingController _urlController = TextEditingController();

  /// Previously used server addresses shown as autocomplete options.
  List<String> _urlSuggestions = [];

  /// Saved history keyed by full address (scheme included), with the `db` and `username` last used there.
  final Map<String, Map<String, String>> _urlHistory = {};

  /// Databases the server listed for the current address.
  List<String> _databases = [];

  /// Database chosen from [_databases], or null when none is chosen.
  String? _selectedDatabase;

  /// Whether the server hides its database list (`list_db = False`) but picks
  /// its own database, so there is none to choose and Next goes on without one.
  bool _serverPicksDatabase = false;

  /// Whether the server hides its database list and the database is settled
  /// without the user: its own ([_serverPicksDatabase]) or the one last signed
  /// into on it. The database field stays hidden then.
  bool _databaseSettled = false;

  /// Whether a database lookup is in flight.
  bool _isLoading = false;

  /// Message shown under the form, or null when there is nothing to report.
  String? _errorMessage;

  /// Whether autocomplete suggestions from history are suppressed; always false.
  final bool _hideHistorySuggestions = false;

  /// Timer that delays the database lookup until typing pauses.
  Timer? _debounce;

  /// Counts the lookups, and the edits that outdate one. The address is looked
  /// up while it is being typed, and the lookup of a half-typed one can fail
  /// long after the full address was found: only the latest may report.
  int _serverCheck = 0;

  /// Scheme chosen in the protocol dropdown, `https://` or `http://`.
  String selectedProtocol = 'https://';

  /// Whether the error panel is shown beneath the address field.
  bool showError = false;

  /// Scheme the last successful database lookup used, or null when none has succeeded.
  String? _workingProtocol;

  /// Fetches the database list from the server.
  final NetworkService _networkService = NetworkService();

  @override
  void initState() {
    super.initState();
    _loadUrlHistory();
    _prefillData();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  /// Prefills the screen with the URL and database passed to the widget.
  /// Also fetches the list of databases for the given URL.
  Future<void> _prefillData() async {
    if (widget.serverUrl.isEmpty) return;

    String url = widget.serverUrl.trim();

    if (url.startsWith('http://')) {
      selectedProtocol = 'http://';
      url = url.replaceFirst('http://', '');
    } else if (url.startsWith('https://')) {
      selectedProtocol = 'https://';
      url = url.replaceFirst('https://', '');
    }

    _url = url;
    _urlController.text = url;

    final lookup = _fetchDatabaseList(url);
    final check = _serverCheck;
    await lookup;
    // Not once the user has moved on to another address or protocol.
    if (!mounted || check != _serverCheck) return;
    if (widget.database.isNotEmpty &&
        !_databaseSettled &&
        _databases.contains(widget.database)) {
      _selectedDatabase = widget.database;
    }

    setState(() {});
  }

  /// Loads previously saved URL and database history from [SharedPreferences].
  Future<void> _loadUrlHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final urls = prefs.getStringList('urlHistory') ?? [];
    _urlSuggestions.clear();
    _urlHistory.clear();
    for (String entry in urls) {
      try {
        final decoded = jsonDecode(entry);
        final url = decoded['url'] ?? '';
        final protocol = decoded['protocol'] ?? 'https://';
        final fullUrl = '$protocol$url';
        _urlSuggestions.add(fullUrl);
        _urlHistory[fullUrl] = {
          'db': decoded['db'] ?? '',
          'username': decoded['username'] ?? '',
        };
      } catch (_) {
        if (entry.isNotEmpty) {
          _urlSuggestions.add(entry);
          _urlHistory[entry] = {'db': '', 'username': '', 'password': ''};
        }
      }
    }
    _urlSuggestions = _urlSuggestions.toSet().toList();
    setState(() {});
  }

  /// Saves the current URL, database, and username to history for future autocomplete.
  ///
  /// Keeps only the last 10 entries.
  Future<void> saveUrlHistory({
    required String protocol,
    required String url,
    required String database,
    required String username,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> history = prefs.getStringList('urlHistory') ?? [];
    String finalProtocol = protocol;
    String finalUrl = url.trim();
    if (finalUrl.startsWith('https://')) {
      finalProtocol = 'https';
      finalUrl = finalUrl.replaceFirst('https://', '');
    } else if (finalUrl.startsWith('http://')) {
      finalProtocol = 'http';
      finalUrl = finalUrl.replaceFirst('http://', '');
    }
    final entry = jsonEncode({
      'protocol': finalProtocol,
      'url': finalUrl,
      'db': database,
      'username': username,
    });
    history.removeWhere((e) {
      final d = jsonDecode(e);
      return d['url'] == finalUrl && d['protocol'] == finalProtocol;
    });
    history.insert(0, entry);
    await prefs.setStringList('urlHistory', history.take(10).toList());
  }

  /// Handles changes in the URL input with debounce to avoid excessive network calls.
  void _handleUrlChanged(String value) {
    _debounce?.cancel();
    _serverCheck++;

    // Drop what was found for the previous address right away instead of
    // waiting out the debounce below: Next must not go on with it, and a
    // cleared field (e.g. right after "Add Account" prefills the current
    // session's server) must not leave its database shown as selected.
    final url = value.trim();
    setState(() {
      _url = value;
      _databases = [];
      _selectedDatabase = null;
      _serverPicksDatabase = false;
      _databaseSettled = false;
      _errorMessage = null;
      _isLoading = url.isNotEmpty;
    });
    if (url.isEmpty) return;

    _debounce = Timer(const Duration(seconds: 1), () => _fetchDatabaseList(url));
  }

  /// Fetches the list of databases available at the given [url].
  /// If the URL itself includes a scheme (e.g. pasted as "https://host"),
  /// that scheme is used as-is; otherwise the protocol chosen in the
  /// dropdown ([selectedProtocol]) is used strictly, with no silent
  /// fallback to the other scheme — a server that only speaks http must
  /// fail (and report an error) when https is selected, rather than
  /// quietly succeeding over http while the UI still shows "https".
  Future<void> _fetchDatabaseList(String url) async {
    final check = ++_serverCheck;
    bool outdated() => !mounted || check != _serverCheck;

    try {
      setState(() {
        _isLoading = true;
        _databases.clear();
        _serverPicksDatabase = false;
        _databaseSettled = false;
        _errorMessage = null;
        _workingProtocol = null;
      });

      String rawUrl = url;
      final match = RegExp(
        r'^(https?://)',
        caseSensitive: false,
      ).firstMatch(rawUrl);

      List<String> protocolsToTry = [];
      String host;

      if (match != null) {
        String detectedProtocol = match.group(1)!.toLowerCase();
        protocolsToTry = [detectedProtocol];
        host = rawUrl.substring(detectedProtocol.length);
      } else {
        host = rawUrl;
        protocolsToTry = [selectedProtocol];
      }

      bool success = false;
      dynamic lastError;

      for (String protocol in protocolsToTry) {
        final baseUrl = '$protocol$host';
        try {
          final dbList = await _networkService.fetchDatabaseList(
            '$protocol$host',
          );
          if (outdated()) return;
          if (dbList.isNotEmpty) {
            setState(() {
              _databases = dbList;
              _workingProtocol = protocol;
              _errorMessage = null;
              if (dbList.length == 1) {
                _selectedDatabase = dbList.first;
              }
            });
            success = true;
            break;
          } else if (await _useServerPickedDatabase(baseUrl, protocol) ||
              await _useRememberedDatabase(baseUrl, protocol)) {
            success = true;
            break;
          } else {
            if (outdated()) return;
            setState(() {
              _workingProtocol = protocol;
              _databases = [];
              showError = true;
              // Odoo's own words for a hidden list with no database it picks.
              _errorMessage =
                  'The database manager has been disabled by the administrator';
            });
            success = true;
            break;
          }
        } catch (error) {
          if (outdated()) return;
          if (error is Map && error.containsKey('data')) {
            setState(() {
              _workingProtocol = protocol;
              _databases = [];
              showError = true;
              _errorMessage =
                  'The database manager has been disabled by the administrator';
            });
            success = true;
            break;
          }
          // An HTML page instead of the list, e.g. from a proxy that blocks
          // it, can still come from a server that hides its list.
          if ('$error'.contains('FormatException') &&
              (await _useServerPickedDatabase(baseUrl, protocol) ||
                  await _useRememberedDatabase(baseUrl, protocol))) {
            success = true;
            break;
          }
          lastError = error;
        }
      }
      if (!success && !outdated()) {
        setState(() {
          _databases = [];
          _selectedDatabase = null;
          showError = true;
          _errorMessage = _formatLoginError(lastError);
          _workingProtocol = null;
        });
      }
    } catch (e) {
      if (outdated()) return;
      setState(() {
        showError = true;
        _errorMessage = _formatLoginError(e);
        _databases = [];
        _selectedDatabase = null;
      });
    } finally {
      if (!outdated()) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Whether the field still holds [baseUrl], read with a scheme the way
  /// [_fetchDatabaseList] builds it, so that a lookup for it may set the form.
  bool _isCurrentAddress(String baseUrl) {
    final url = _urlController.text.trim();
    final current = RegExp(r'^https?://', caseSensitive: false).hasMatch(url)
        ? url
        : '$selectedProtocol$url';
    return current.toLowerCase() == baseUrl.toLowerCase();
  }

  /// Switches the form to a server that does not list its databases but picks
  /// its own (see [OdooServerDatabase.serverPicksDatabase]), and returns
  /// whether it is one.
  ///
  /// Also returns true, leaving the form alone, when the field no longer holds
  /// [baseUrl]: the check for the new address then sets the form.
  Future<bool> _useServerPickedDatabase(String baseUrl, String protocol) async {
    // Checked over the same client the sign-in uses, which accepts
    // self-signed certificates, as the database list request does.
    if (!await OdooServerDatabase.serverPicksDatabase(
      baseUrl,
      client: ioClient,
    )) {
      return false;
    }
    if (!mounted || !_isCurrentAddress(baseUrl)) return true;
    setState(() {
      _workingProtocol = protocol;
      _databases = [];
      _selectedDatabase = null;
      _serverPicksDatabase = true;
      _databaseSettled = true;
      _errorMessage = null;
    });
    return true;
  }

  /// Settles on the database last signed into on [baseUrl]'s server, as a
  /// browser falls back to the one in its session cookie, and returns whether
  /// there was one. Only for a server that hides its list and picks no
  /// database itself.
  ///
  /// Also returns true, leaving the form alone, when the field no longer holds
  /// [baseUrl]: the check for the new address then sets the form.
  Future<bool> _useRememberedDatabase(String baseUrl, String protocol) async {
    final remembered = await OdooServerDatabase.rememberedDatabase(baseUrl);
    if (remembered == null) return false;
    if (!mounted || !_isCurrentAddress(baseUrl)) return true;
    setState(() {
      _workingProtocol = protocol;
      _databases = [remembered];
      _selectedDatabase = remembered;
      _serverPicksDatabase = false;
      _databaseSettled = true;
      _errorMessage = null;
    });
    return true;
  }

  /// Formats network/server errors into a human-readable message.
  String _formatLoginError(dynamic error) {
    final errorStr = error.toString().toLowerCase();

    if (errorStr.contains('html instead of json') ||
        errorStr.contains('formatexception')) {
      return 'Server configuration issue. This may not be an Odoo server or the URL is incorrect.';
    } else if (errorStr.contains('invalid login') ||
        errorStr.contains('wrong credentials')) {
      return 'Incorrect email or password. Please check your login credentials.';
    } else if (errorStr.contains('user not found') ||
        errorStr.contains('no such user')) {
      return 'User account not found. Please check your email address or contact your administrator.';
    } else if (errorStr.contains('database') &&
        errorStr.contains('not found')) {
      return 'Selected database is not available. Please choose a different database.';
    } else if (errorStr.contains('network') || errorStr.contains('socket')) {
      return 'Network connection failed. Please check your internet connection.';
    } else if (errorStr.contains('timeout')) {
      return 'Connection timed out. The server may be slow or unreachable.';
    } else if (errorStr.contains('unauthorized') || errorStr.contains('403')) {
      return 'Access denied. Your account may not have permission to access this database.';
    } else if (errorStr.contains('server') || errorStr.contains('500')) {
      return 'Server error occurred. Please try again later or contact your administrator.';
    } else if (errorStr.contains('ssl') || errorStr.contains('certificate')) {
      return 'SSL connection failed. Try using HTTP instead of HTTPS.';
    } else if (errorStr.contains('connection refused')) {
      return 'Server is not responding. Please verify the server URL and try again.';
    } else if (errorStr.contains('connection terminated during handshake')) {
      return 'Secure connection failed. The server may not support HTTPS or has an invalid SSL certificate. Try switching to HTTP or contact your administrator.';
    } else {
      return 'Network error occurred. Please check your internet connection and server URL';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => HomeScreen()),
        );
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[950] : Colors.grey[50],
                  image: DecorationImage(
                    image: const AssetImage("assets/loginbg.png"),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      isDark
                          ? Colors.black.withValues(alpha: 1)
                          : Colors.white.withValues(alpha: 1),
                      BlendMode.dstATop,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                bottom: false,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _isLoading
                        ? null
                        : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => HomeScreen(),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      height: 64,
                      width: 64,
                      alignment: Alignment.center,
                      child: Icon(
                        HugeIcons.strokeRoundedArrowLeft01,
                        color: _isLoading ? Colors.white54 : Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/whitecrm.png',
                      fit: BoxFit.fitWidth,
                      height: 30,
                      width: 30,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(
                          Icons.business,
                          color: AppStyle.primaryColor,
                          size: 20,
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'mobo crm',
                      style: TextStyle(
                          fontFamily: "YaroRg",
                          fontWeight: FontWeight.w400,
                          fontSize: 28,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),
                        const SizedBox(height: 45),
                        Align(
                          alignment: Alignment.center,
                          child: Text(
                            "Add Account",
                            style: GoogleFonts.montserrat(
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              fontSize: 25,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Enter your server details to continue',
                          style: GoogleFonts.manrope(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 30),
                        _UrlInputField(
                          controller: _urlController,
                          protocol: selectedProtocol,
                          url: _url,
                          isLoading: _isLoading,
                          urlSuggestions: _urlSuggestions,
                          urlHistory: _urlHistory,
                          hideHistorySuggestions: _hideHistorySuggestions,
                          onUrlChanged: _handleUrlChanged,
                          onProtocolChanged: (value) {
                            if (value == null) return;
                            setState(() => selectedProtocol = value);
                            if (_url.isNotEmpty) _handleUrlChanged(_url);
                          },
                          onDatabaseSelected: (db) {
                            setState(() => _selectedDatabase = db);
                          },
                        ),
                        const SizedBox(height: 16),
                        if (!_databaseSettled && _databases.isNotEmpty)
                          _DatabaseDropdown(
                            databases: _databases,
                            selectedDatabase: _selectedDatabase,
                            onDatabaseChanged: (db) =>
                                setState(() => _selectedDatabase = db),
                          ),
                        if (showError) ...[
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _errorMessage!,
                                style: GoogleFonts.manrope(color: Colors.white),
                              ),
                            ),
                        ],
                        const SizedBox(height: 30),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: (!_serverPicksDatabase &&
                                    (_databases.isEmpty ||
                                        _selectedDatabase == null))
                                ? null
                                : () {
                                    setState(() {
                                      showError = true;
                                    });
                                    var url = _url.trim();
                                    url = url.replaceFirst(
                                      RegExp(r'^https?://'),
                                      '',
                                    );
                                    // Empty when the server picks its own
                                    // database: the next screen learns its
                                    // name at sign-in.
                                    String finalDb = _serverPicksDatabase
                                        ? ''
                                        : _selectedDatabase!;
                                    if (finalDb.isEmpty &&
                                        !_serverPicksDatabase) {
                                      setState(
                                        () => _errorMessage =
                                            "Database name is required",
                                      );
                                      return;
                                    }
                                    if (!_serverPicksDatabase &&
                                        _urlHistory.containsKey(url)) {
                                      final entry = _urlHistory[url]!;

                                      if (_selectedDatabase == null ||
                                              _selectedDatabase!.isEmpty) {
                                        finalDb = entry['db'] ?? "";
                                      }
                                    }

                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SwitchCredentialsScreen(
                                          serverUrl: url,
                                          database: finalDb,
                                          serverPicksDatabase:
                                              _serverPicksDatabase,
                                          protocol: _workingProtocol ??
                                              selectedProtocol,
                                          urlInput: _url,
                                          session: widget.session,
                                        ),
                                      ),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Checking',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      LoadingAnimationWidget.staggeredDotsWave(
                                        color: Colors.white,
                                        size: 28,
                                      ),
                                    ],
                                  )
                                : const Text(
                                    'Next',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Widget for the URL input field with protocol selector and autocomplete.
///
/// Provides autocomplete options from URL history and allows protocol switching.
class _UrlInputField extends StatelessWidget {
  /// Controller of the address text field.
  final TextEditingController controller;

  /// Scheme selected in the protocol dropdown.
  final String protocol;

  /// Current address without a scheme.
  final String url;

  /// Whether a database lookup is running, which shows a progress indicator.
  final bool isLoading;

  /// Previously used full addresses offered as autocomplete options.
  final List<String> urlSuggestions;

  /// Saved history keyed by full address, with the `db` and `username` last used there.
  final Map<String, Map<String, String>> urlHistory;

  /// Called when the address text changes.
  final void Function(String) onUrlChanged;

  /// Called when the user picks a different protocol.
  final void Function(String?) onProtocolChanged;

  /// Called with the database stored in history when a suggestion is chosen.
  final void Function(String) onDatabaseSelected;

  /// Whether history suggestions are suppressed.
  final bool hideHistorySuggestions;

  const _UrlInputField({
    required this.controller,
    required this.protocol,
    required this.url,
    required this.isLoading,
    required this.urlSuggestions,
    required this.urlHistory,
    required this.onUrlChanged,
    required this.onProtocolChanged,
    required this.onDatabaseSelected,
    required this.hideHistorySuggestions,
  });

  @override
  Widget build(BuildContext context) {
    final validProtocols = ['http://', 'https://'];
    return RawAutocomplete<String>(
      optionsBuilder: (value) {
        if (hideHistorySuggestions) return const Iterable<String>.empty();

        final input = value.text.trim().toLowerCase();
        if (input.isEmpty) return const Iterable<String>.empty();

        return urlSuggestions.where((u) => u.toLowerCase().contains(input));
      },
      onSelected: (selection) {
        onUrlChanged(selection);
        final entry = urlHistory[selection];
        if (entry != null && entry['db']?.isNotEmpty == true) {
          onDatabaseSelected(entry['db']!);
        }
      },
      fieldViewBuilder: (context, ctrl, focusNode, onSubmitted) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Server address is required';
            }
            return null;
          },
          onChanged: onUrlChanged,
          style: GoogleFonts.manrope(
            color: Colors.black,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: "Enter Server Address",
            hintStyle: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.black.withValues(alpha: .4),
            ),
            prefixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 8),
                  child: Icon(
                    HugeIcons.strokeRoundedServerStack01,
                    size: 20,
                    color: Colors.black54,
                  ),
                ),
                Container(
                  height: 48,
                  width: 72,
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(
                        color: Colors.black.withValues(alpha: 0.2),
                        width: 1,
                      ),
                    ),
                  ),
                  child: PopupMenuButton<String>(
                    initialValue: validProtocols.contains(protocol)
                        ? protocol
                        : 'https://',
                    padding: EdgeInsets.zero,
                    color: Colors.white,
                    constraints: const BoxConstraints(
                      minWidth: 72,
                      maxWidth: 72,
                    ),
                    itemBuilder: (context) => ['http://', 'https://']
                        .map((p) => PopupMenuItem<String>(
                              value: p,
                              child: Text(
                                p,
                                style: GoogleFonts.manrope(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black,
                                ),
                              ),
                            ))
                        .toList(),
                    onSelected: onProtocolChanged,
                    child: Container(
                      height: 48,
                      width: 85,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              protocol,
                              style: GoogleFonts.manrope(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: 14,
                            color: Colors.black54,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            prefixIconColor: WidgetStateColor.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? Colors.black26
                  : Colors.black54,
            ),
            suffixIcon: isLoading
                ? Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.black54,
                        ),
                      ),
                    ),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options.elementAt(index);
                  return InkWell(
                    onTap: () {
                      onSelected(option);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Text(
                        option,
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dropdown widget to select a database from the fetched list.
class _DatabaseDropdown extends StatelessWidget {
  /// Database names the dropdown offers.
  final List<String> databases;

  /// Currently selected database, or null when none is chosen.
  final String? selectedDatabase;

  /// Called with the newly selected database.
  final void Function(String?) onDatabaseChanged;

  const _DatabaseDropdown({
    required this.databases,
    required this.selectedDatabase,
    required this.onDatabaseChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (databases.isEmpty) return const SizedBox.shrink();

    return DropdownButtonFormField2<String>(
      value: selectedDatabase,
      isExpanded: true,
      hint: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          "Select Database",
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.black.withValues(alpha: .4),
          ),
        ),
      ),
      items: databases
          .map(
            (db) => DropdownMenuItem(
              value: db,
              child: Text(
                db,
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                ),
              ),
            ),
          )
          .toList(),
      onChanged: onDatabaseChanged,
      decoration: InputDecoration(
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 8, right: 0),
          child: Icon(
            HugeIcons.strokeRoundedDatabase,
            size: 18,
            color: Colors.black54,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 14,
          minHeight: 20,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 20, vertical: 16),        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      dropdownStyleData: DropdownStyleData(
        maxHeight: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.white,
        ),
        offset: const Offset(0, -4),
      ),
      iconStyleData: const IconStyleData(
        icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black54),
      ),
    );
  }
}
