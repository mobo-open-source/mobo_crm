import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobo_crm/screens/login/login.dart';
import 'package:mobo_crm/screens/login/login_layout.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/security/self_signed.dart';
import '../../services/network_service.dart';
import '../../services/odoo_server_database.dart';

/// A screen that allows the user to configure the Odoo server connection.
///
/// This screen handles:
/// - Input of server URL with protocol selection (http / https)
/// - Fetching available databases from the server
/// - Providing URL history suggestions
/// - Validation and error handling for URL and database selection
///
/// Once the server URL and database are selected and validated,
/// it navigates to the [LoginPage].
///
/// Optional parameters:
/// - [serverUrl] — pre-filled server URL
/// - [database] — pre-selected database name
class ServerSetupScreen extends StatefulWidget {
  /// Server address to prefill; a leading `http://` or `https://` selects the protocol. Its databases are fetched right away.
  final String? serverUrl;

  /// Database to preselect when the server lists it.
  final String? database;

  /// Message shown under the form on arrival, such as why the user was
  /// signed out.
  final String? initialError;

  const ServerSetupScreen({
    super.key,
    this.database,
    this.serverUrl,
    this.initialError,
  });

  @override
  State<ServerSetupScreen> createState() => _ServerSetupScreenState();
}

/// State implementation for [ServerSetupScreen].
///
/// Responsibilities:
/// - Manages the TextEditingController for the server URL
/// - Handles URL protocol selection (`http` / `https`)
/// - Maintains URL history and suggestions loaded from SharedPreferences
/// - Debounces user input to avoid excessive server requests
/// - Validates URLs and normalizes them
/// - Fetches database lists from the server using [NetworkService]
/// - Handles errors with user-friendly messages (_formatLoginError)
/// - Updates the UI to show dropdowns, loading state, and validation errors
/// - Determines whether the "Next" button should be enabled
///
/// Key private methods:
/// - [_loadUrlHistory] — Loads stored URL history and associated metadata
/// - [_setProtocol] — Updates the protocol and triggers validation
/// - [_isValidUrl] — Checks if the server URL is syntactically valid
/// - [_getUrlValidationError] — Returns error message if URL is invalid
/// - [_normalizeUrl] — Normalizes URL to include protocol and remove trailing slashes
/// - [_validateUrlAndFetchDatabases] — Fetches the database list and handles errors
/// - [_formatLoginError] — Maps exceptions to readable user-facing messages
///
/// The UI consists of:
/// - [LoginUrlTextField] for server URL input with history dropdown
/// - [LoginDropdownField] for database selection (if multiple databases found)
/// - [LoginErrorDisplay] for showing validation errors
/// - [LoginButton] to proceed to the login page
class _ServerSetupScreenState extends State<ServerSetupScreen> {
  /// Controller for the server address field (scheme excluded).
  final _urlController = TextEditingController();

  /// Scheme chosen in the protocol selector, `https://` or `http://`.
  String _selectedProtocol = 'https://';

  /// Database picked from [_databases], or null when none is picked.
  String? _selectedDatabase;

  /// Database names the server listed for the current address; empty when none were listed.
  List<String> _databases = [];

  /// Whether the server hides its database list (`list_db = False`) but picks
  /// its own database, so there is none to choose and Next goes on without one.
  bool _serverPicksDatabase = false;

  /// Whether the server hides its database list and the database is settled
  /// without the user: its own ([_serverPicksDatabase]) or the one last signed
  /// into on it. The database field stays hidden then.
  bool _databaseSettled = false;

  /// Saved history keyed by full address (scheme included), with the `db` and `username` last used there.
  final Map<String, Map<String, String>> _urlHistory = {};

  /// Full addresses from history offered as autocomplete options, without duplicates.
  List<String> _urlSuggestions = [];

  /// Whether the address is being checked and its databases fetched.
  bool _isLoading = false;

  /// Whether fields validate on every change; set once the user has tried to continue.
  bool _shouldValidate = false;

  /// Whether the address is invalid, which draws the field in its error state.
  bool _urlHasError = false;

  /// Whether the database is missing, which draws that field in its error state.
  bool _dbHasError = false;

  /// Message shown under the form, or null when there is nothing to report.
  String? _errorMessage;

  /// Timer that delays the address check until the user pauses typing.
  Timer? _debounceTimer;

  /// Counts the address checks, and the edits that outdate one. The address is
  /// checked while it is being typed, and a check of a half-typed one can fail
  /// long after the full address was found: only the latest may report.
  int _serverCheck = 0;

  /// Odoo client slot; not used by this screen.
  OdooClient? client;

  /// Scheme the last successful database lookup used, or null when none has succeeded.
  String? _workingProtocol;

  /// Whether the error panel is shown under the form.
  bool showError = false;

  /// Whether the Next button looks enabled.
  ///
  /// True when an address is entered, no check is running, and either the server
  /// listed no databases or one has been selected. The press handler itself
  /// still requires a selected database, unless the server picks its own.
  bool get _isNextButtonEnabled {
    final hasUrl = _urlController.text.trim().isNotEmpty;
    final hasValidState = _databases.isEmpty || _selectedDatabase != null;
    return hasUrl && hasValidState && !_isLoading;
  }

  @override
  void initState() {
    super.initState();
    _errorMessage = widget.initialError;
    _loadUrlHistory();
    if (widget.serverUrl != null && widget.serverUrl!.isNotEmpty) {
      final uri = Uri.tryParse(widget.serverUrl!);

      if (uri != null && uri.hasScheme) {
        _selectedProtocol = '${uri.scheme}://';
        _urlController.text =
            widget.serverUrl!.replaceFirst(RegExp(r'^https?://'), '');
      } else {
        _urlController.text = widget.serverUrl!;
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _validateUrlAndFetchDatabases();
      });
    }

    if (widget.database != null && widget.database!.isNotEmpty) {
      _selectedDatabase = widget.database;
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// Reads the saved address history from `SharedPreferences` (`urlHistory`).
  ///
  /// Each entry is normally a JSON object with `protocol`, `url`, `db` and
  /// `username`; an entry that is not JSON is kept as a plain address. Rebuilds
  /// [_urlSuggestions] and [_urlHistory] and refreshes the UI.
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

  /// Switches to [protocol] and, if the address is valid, re-checks it after a 300 ms pause.
  void _setProtocol(String protocol) {
    setState(() {
      _selectedProtocol = protocol;
    });
    final trimmed = _urlController.text.trim();
    if (trimmed.isNotEmpty && _isValidUrl(trimmed)) {
      _debounceTimer?.cancel();
      _serverCheck++;
      _debounceTimer = Timer(const Duration(milliseconds: 300), () {
        if (mounted) {
          _validateUrlAndFetchDatabases();
        }
      });
    }
  }

  /// Whether [url] is a plausible server address.
  ///
  /// Prepends the selected protocol when [url] has no scheme, then requires a
  /// host made only of letters, digits, dots and hyphens that does not begin or
  /// end with a dot.
  bool _isValidUrl(String url) {
    try {
      String urlToValidate = url.trim();
      if (urlToValidate.isEmpty) return false;

      if (!urlToValidate.startsWith('http://') &&
          !urlToValidate.startsWith('https://')) {
        urlToValidate = '$_selectedProtocol$urlToValidate';
      }

      final uri = Uri.parse(urlToValidate);

      if (!uri.hasScheme || uri.host.isEmpty) {
        return false;
      }

      final host = uri.host.toLowerCase();
      if (host.contains(' ') || host.startsWith('.') || host.endsWith('.')) {
        return false;
      }

      final validHostPattern = RegExp(r'^[a-zA-Z0-9.-]+$');
      if (!validHostPattern.hasMatch(host)) {
        return false;
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Returns the validation message for [url], or null when it is empty or valid.
  String? _getUrlValidationError(String url) {
    if (url.trim().isEmpty) {
      return null;
    }

    if (!_isValidUrl(url)) {
      return 'Please enter a valid server URL';
    }

    return null;
  }

  /// Returns [input] trimmed, without a trailing slash and with a scheme.
  ///
  /// The selected protocol is added when [input] has none.
  String _normalizeUrl(String input) {
    String url = input.trim();

    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }

    if (url.toLowerCase().startsWith('http://') ||
        url.toLowerCase().startsWith('https://')) {
      return url;
    }

    return '$_selectedProtocol$url';
  }

  /// Checks the address and fetches the database list from the server.
  ///
  /// Resets the database state first. An address that is empty or invalid only
  /// sets the message. Otherwise asks [NetworkService] for the database list with a
  /// 15 second timeout. A non-empty list preselects the database passed to the
  /// screen, or the only one listed. An empty list means listing is disabled
  /// (`list_db=false`): unless the server picks its own database or one was
  /// signed into there before, which Next then goes on with, Odoo's own message
  /// says so and Next stays disabled. Failures set an error message and show
  /// the error panel. Skips updating the UI after the screen is disposed, or
  /// once the address has been edited or checked again.
  Future<void> _validateUrlAndFetchDatabases() async {
    final check = ++_serverCheck;
    bool outdated() => !mounted || check != _serverCheck;

    final rawUrl = _urlController.text.trim();

    if (rawUrl.isEmpty) {
      if (!mounted) return;
      setState(() {
        _databases.clear();
        _selectedDatabase = null;
        _serverPicksDatabase = false;
        _databaseSettled = false;
        _errorMessage = null;
        _isLoading = false;
        _workingProtocol = null;
      });
      return;
    }

    if (!_isValidUrl(rawUrl)) {
      if (!mounted) return;
      setState(() {
        _databases.clear();
        _selectedDatabase = null;
        _serverPicksDatabase = false;
        _databaseSettled = false;
        _errorMessage = 'Please enter a valid server URL';
        _isLoading = false;
        _workingProtocol = null;
      });
      return;
    }

    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _databases.clear();
      _selectedDatabase = null;
      _serverPicksDatabase = false;
      _databaseSettled = false;
      _workingProtocol = null;
    });

    try {
      final match =
          RegExp(r'^(https?://)', caseSensitive: false).firstMatch(rawUrl);

      List<String> protocolsToTry = [];
      String host;

      if (match != null) {
        final detectedProtocol = match.group(1)!.toLowerCase();
        protocolsToTry = [detectedProtocol];
        host = rawUrl.substring(detectedProtocol.length);
      } else {
        host = rawUrl;
        protocolsToTry = [_selectedProtocol];
      }

      bool success = false;
      dynamic lastError;

      for (final protocol in protocolsToTry) {
        try {
          final baseUrl = _normalizeUrl('$protocol$host');

          final dbList =
              await NetworkService().fetchDatabaseList(baseUrl).timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

          if (outdated()) return;

          if (dbList.isNotEmpty) {
            setState(() {
              _databases = dbList;
              _workingProtocol = protocol;
              _errorMessage = null;
              if (widget.database != null && dbList.contains(widget.database)) {
                _selectedDatabase = widget.database;
              } else if (dbList.length == 1) {
                _selectedDatabase = dbList.first;
              }
            });
          } else if (!await _useServerPickedDatabase(baseUrl, protocol) &&
              !await _useRememberedDatabase(baseUrl, protocol)) {
            if (outdated()) return;
            setState(() {
              _databases = [];
              _workingProtocol = protocol;
              // Odoo's own words for a hidden list with no database it picks.
              _errorMessage =
                  'The database manager has been disabled by the administrator';
            });
          }

          success = true;
          break;
        } catch (error) {
          if (outdated()) return;
          if (error is Map && error.containsKey('data')) {
            setState(() {
              _databases = [];
              _workingProtocol = protocol;
              _errorMessage =
                  'The database manager has been disabled by the administrator';
            });
            success = true;
            break;
          }
          // An HTML page instead of the list, e.g. from a proxy that blocks
          // it, can still come from a server that hides its list.
          final baseUrl = _normalizeUrl('$protocol$host');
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
          _databases.clear();
          _selectedDatabase = null;
          _workingProtocol = null;
          showError = true;
          _errorMessage = _formatLoginError(lastError);
        });
      }
    } catch (error) {
      if (outdated()) return;
      setState(() {
        _databases.clear();
        _selectedDatabase = null;
        _workingProtocol = null;
        showError = true;
        _errorMessage = _formatLoginError(error);
      });
    } finally {
      if (!outdated()) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Switches the form to a server that does not list its databases but picks
  /// its own (see [OdooServerDatabase.serverPicksDatabase]), and returns
  /// whether it is one.
  ///
  /// Also returns true, leaving the form alone, when the address no longer
  /// reads [baseUrl] (it or the protocol changed meanwhile): the check for the
  /// new address then sets the form.
  Future<bool> _useServerPickedDatabase(String baseUrl, String protocol) async {
    // Checked over the same client the sign-in uses, which accepts
    // self-signed certificates, as the database list request does.
    if (!await OdooServerDatabase.serverPicksDatabase(
      baseUrl,
      client: ioClient,
    )) {
      return false;
    }
    if (!mounted ||
        _normalizeUrl(_urlController.text.trim()).toLowerCase() !=
            baseUrl.toLowerCase()) {
      return true;
    }
    setState(() {
      _databases = [];
      _selectedDatabase = null;
      _serverPicksDatabase = true;
      _databaseSettled = true;
      _workingProtocol = protocol;
      _errorMessage = null;
    });
    return true;
  }

  /// Settles on the database last signed into on [baseUrl]'s server, as a
  /// browser falls back to the one in its session cookie, and returns whether
  /// there was one. Only for a server that hides its list and picks no
  /// database itself.
  ///
  /// Also returns true, leaving the form alone, when the address no longer
  /// reads [baseUrl]: the check for the new address then sets the form.
  Future<bool> _useRememberedDatabase(String baseUrl, String protocol) async {
    final remembered = await OdooServerDatabase.rememberedDatabase(baseUrl);
    if (remembered == null) return false;
    if (!mounted ||
        _normalizeUrl(_urlController.text.trim()).toLowerCase() !=
            baseUrl.toLowerCase()) {
      return true;
    }
    setState(() {
      _databases = [remembered];
      _selectedDatabase = remembered;
      _serverPicksDatabase = false;
      _databaseSettled = true;
      _workingProtocol = protocol;
      _errorMessage = null;
    });
    return true;
  }

  /// Maps a connection failure [error] to a user-facing message.
  ///
  /// Matches keywords in the error text, in order, and falls back to a generic
  /// network error message.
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
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pushReplacementNamed('/get_started');
        }
      },
      child: LoginLayout(
        title: 'Sign In',
        subtitle: 'Configure your server connection',
        child: _buildServerSetupForm(),
      ),
    );
  }

  /// Builds the address field, the database dropdown, the error display and the Next button.
  Widget _buildServerSetupForm() {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LoginUrlTextField(
            controller: _urlController,
            hint: 'Enter Server Address',
            prefixIcon: Icons.dns,
            enabled: true,
            hasError: _urlHasError,
            selectedProtocol: _selectedProtocol,
            urlHistory: _urlSuggestions,
            isLoading: _isLoading,
            autovalidateMode: _shouldValidate
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            validator: (value) {
              if (_isLoading || !_shouldValidate) {
                return null;
              }
              if (value == null || value.isEmpty) {
                return 'Server URL is required';
              }
              return null;
            },
            onProtocolChanged: _setProtocol,
            onChanged: (String rawValue) {
              _debounceTimer?.cancel();
              _serverCheck++;

              String value = rawValue.trim();

              String newProtocol = _selectedProtocol;

              if (value.toLowerCase().startsWith('https://')) {
                newProtocol = 'https://';
              } else if (value.toLowerCase().startsWith('http://')) {
                newProtocol = 'http://';
              }

              if (newProtocol != _selectedProtocol) {
                setState(() {
                  _selectedProtocol = newProtocol;
                });
              }

              setState(() {
                _shouldValidate = false;
                _urlHasError = false;
                _errorMessage = null;
                _databases.clear();
                _selectedDatabase = null;
                _serverPicksDatabase = false;
                _databaseSettled = false;
                _isLoading = true;
              });

              final validationError = _getUrlValidationError(value);
              if (validationError != null) {
                setState(() {
                  _errorMessage = validationError;
                  _isLoading = false;
                });
                return;
              }

              _debounceTimer = Timer(const Duration(milliseconds: 700), () {
                if (!mounted) return;
                _validateUrlAndFetchDatabases();
              });
            },
            onHistorySelected: (selection) async {
              _debounceTimer?.cancel();

              final uri = Uri.tryParse(selection);

              if (uri != null && uri.hasScheme) {
                setState(() {
                  _selectedProtocol = '${uri.scheme}://';
                  _urlController.text =
                      selection.replaceFirst(RegExp(r'^https?://'), '');
                });
              }

              final lookup = _validateUrlAndFetchDatabases();
              final check = _serverCheck;
              await lookup;
              // Not once the user has moved on to another address.
              if (!mounted || check != _serverCheck) return;

              if (_urlHistory.containsKey(selection)) {
                final entry = _urlHistory[selection]!;
                final historyDb = entry['db'];

                if (historyDb != null &&
                    historyDb.isNotEmpty &&
                    _databases.contains(historyDb)) {
                  setState(() {
                    _selectedDatabase = historyDb;
                  });
                }
              }
            },
          ),
          const SizedBox(height: 16),
          if (!_databaseSettled && _databases.isNotEmpty) ...[
            LoginDropdownField(
              hint: _isLoading ? 'Loading...' : 'Select Database',
              value: _selectedDatabase,
              items: _databases,
              onChanged: _isLoading
                  ? null
                  : (String? newValue) {
                      setState(() {
                        _selectedDatabase = newValue;
                        _dbHasError = (newValue == null || newValue.isEmpty);
                        _errorMessage = null;
                      });
                    },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Database is required';
                }
                return null;
              },
              hasError: _dbHasError,
              autovalidateMode: _shouldValidate
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
            ),
            const SizedBox(height: 16),
          ],
          // Always holds its room, so a message appearing doesn't push the
          // button down.
          LoginErrorDisplay(error: _errorMessage),
          LoginButton(
              text: 'Next',
              isLoading: _isLoading,
              isEnabled: _isNextButtonEnabled,
              onPressed: (!_serverPicksDatabase &&
                      (_databases.isEmpty || _selectedDatabase == null))
                  ? null
                  : () {
                      setState(() {
                        showError = true;
                      });
                      if (_errorMessage == null) {
                        var trimmedUrl = _urlController.text.trim();
                        trimmedUrl =
                            trimmedUrl.replaceFirst(RegExp(r'^https?://'), '');
                        // Empty when the server picks its own database: the
                        // login page learns its name at sign-in.
                        String finalDb =
                            _serverPicksDatabase ? '' : _selectedDatabase!;
                        if (finalDb.isEmpty && !_serverPicksDatabase) {
                          setState(
                            () => _errorMessage = "Database name is required",
                          );
                          return;
                        }
                        setState(() {
                          _shouldValidate = false;
                          _urlHasError = false;
                          _errorMessage = null;
                        });
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => LoginPage(
                              protocol: _workingProtocol ?? _selectedProtocol,
                              serverUrl: trimmedUrl,
                              database: finalDb,
                              serverPicksDatabase: _serverPicksDatabase,
                            ),
                          ),
                        );
                      }
                    }),
        ],
      ),
    );
  }
}
