import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mobo_crm/global_methods/services/isar_caching_service.dart';
import 'package:mobo_crm/models/isar/lead_and_customer_models.dart';
import 'package:mobo_crm/models/isar/lead_tag_model_isar.dart';
import 'package:mobo_crm/models/models.dart';
import 'package:mobo_crm/global_methods/services/global_error_handler.dart';
import 'package:mobo_crm/screens/login/server_setup_screen.dart';
import 'package:mobo_crm/services/auth_service.dart';
import 'package:mobo_crm/services/storage_service.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/company/session/company_session_manager.dart';
import 'models/LoginPage/session_model.dart';

/// Central state manager and Odoo RPC client wrapper for the CRM mobile application.
///
/// Manages:
/// * Odoo RPC client lifecycle
/// * Authentication session
/// * Cached company/lead/customer/sales team data
/// * User profile picture
/// * Local storage synchronization (SharedPreferences + Isar)
///
/// This class is provided at the app root through `Provider`.
class OdooClientManager extends ChangeNotifier {

  /// Currently active and authenticated Odoo RPC client.
  /// Usually initialized via [initializeOdooClient] or [ensureClient].
  OdooClient? _client;

  /// Base URL of the connected Odoo server, or `null` before a client exists.
  String? _url;
  /// Error captured by the last failed [initializeOdooClient], or `null` when it succeeded.
  AppError? initialError;
  /// Whether the last [initializeOdooClient] run failed; see [initialError].
  bool hasError = false;
  /// Id of the company's currency (`res.company.currency_id`), or `null` until company data is loaded.
  int? currencycode;
  /// `res.partner` id of the logged-in user, or `null` before initialization.
  int? currentPartnerId;
  /// Symbol of the company currency (`res.currency.symbol`), or `null` until company data is loaded.
  String? currencySymbol;
  /// Leads loaded for the lead pickers (from `crm.lead`, or the Isar cache when offline).
  final List<LeadItem> _leadItems = [];
  /// Customers loaded for the customer pickers (from `res.partner`, or the Isar cache when offline).
  final List<CustomerItem> _customerItems = [];
  /// Users with their sales team, loaded for the salesperson pickers.
  final List<SalesPersonItem> _salesPersonItems = [];
  /// Active sales teams (`crm.team`) loaded for the team pickers.
  final List<SalesTeam> _salesTeams = [];

  /// Active sales teams loaded by [getSalesTeamsAndSalesperson].
  List<SalesTeam> get salesTeams => _salesTeams;
  /// Companies returned by [getCompany] (`name` and `id` per entry).
  List _companyDetails = [];
  /// CRM tags (`crm.tag`), from the server or the Isar cache when offline.
  List<LeadTag> _crmTagDetails = [];
  /// Id of the company's country (`res.company.country_id`), or `null` until company data is loaded.
  int? countryId;
  /// Company logo as an image ready to display, or `null` when the company has none.
  MemoryImage? companyPicUrl;
  /// Raw bytes of the company logo, or `null` when the company has none.
  Uint8List? logo;
  /// Session of the logged-in user, or `null` when no session has been loaded.
  SessionModel? _currentsession;

  /// The authenticated Odoo RPC client, or `null` until one has been created.
  OdooClient? get client => _client;

  /// CRM tags loaded by [getTags].
  List<LeadTag> get crmTagDetails => _crmTagDetails;
  /// Raw `search_read` result of the logged-in `res.users` record stored by [storeUserSession].
  dynamic _userdetails;

  /// Session of the logged-in user, or `null` when no session has been loaded.
  SessionModel? get currentsession => _currentsession;

  /// Companies loaded by [getCompany].
  List get companyDetails => _companyDetails;

  /// Leads loaded by [getCrmLead].
  List<LeadItem> get leadItems => _leadItems;

  /// Customers loaded by [getCrmLead].
  List<CustomerItem> get customerItems => _customerItems;

  /// Salespeople (users with their sales team) loaded by [getSalesTeamsAndSalesperson].
  List<SalesPersonItem> get salesPersonItem => _salesPersonItems;

  /// Raw `search_read` result of the logged-in `res.users` record stored by [storeUserSession].
  dynamic get userDetails => _userdetails;
  /// Whether the server runs Odoo 18 or newer (so 19 and 20 are also `true`); defaults to `true` until detected.
  bool isOdoo18 = true;

  /// Base URL of the connected Odoo server, or `null` before a client exists.
  String? get url => _url;
  /// Whether [initializeOdooClient] is still running or has not run yet.
  bool? isLoading = true;
  /// Client created while previewing another account during an account switch; separate from [client].
  OdooClient? _tempClient;

  /// Temporary client of the account being switched to, or `null` when no switch is in progress.
  OdooClient? get tempClient => _tempClient;
  /// Accounts saved in SharedPreferences (`accounts` key), shown in the account switcher.
  List<Map<String, dynamic>> storedaccounts = [];
  /// Product variants (`product.product`) loaded by [getFullProductData], each with an `attributes` list.
  List allproducts = [];
  /// Base64 image of the logged-in user's avatar, or `null` when there is none.
  String? _currentUserImageBase64;

  /// Base64 avatar of the logged-in user, or `null` when there is none.
  String? get currentUserImage => _currentUserImageBase64;

  /// Clears nearly all in-memory state (the RPC client is kept) and notifies listeners.
  ///
  /// Used before dispose or when the active account changes.
  void clearvariables() {
    _url = null;
    currencycode = null;
    currencySymbol = null;
    companyPicUrl = null;
    logo = null;
    _userdetails = null;
    _currentsession = null;
    _leadItems.clear();
    _customerItems.clear();
    _salesPersonItems.clear();
    _salesTeams.clear();
    _companyDetails.clear();
    _crmTagDetails.clear();
    allproducts.clear();
    companyPicUrl = null;
    isLoading = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _client = null;
    _tempClient = null;
    clearvariables();
    super.dispose();
  }

  /// Loads the logged-in user's avatar; wrapper around [loadCurrentUserImage].
  Future<void> _initCurrentUserImage() async {
    await loadCurrentUserImage();
  }

  /// Loads the logged-in user's avatar into [currentUserImage] and notifies listeners.
  ///
  /// Uses the image saved with the stored account when present, otherwise reads
  /// `image_1920` of the user from Odoo. Silently does nothing on failure.
  Future<void> loadCurrentUserImage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId') ?? 0;
      final storage = StorageService();
      final accounts = await storage.getAccounts();

      if (userId == 0) return;

      final currentAccount = accounts.firstWhere(
        (acc) => acc['userId'] == userId,
        orElse: () => {},
      );

      final imageValue = currentAccount['image'];

      if (imageValue == null ||
          imageValue == false ||
          imageValue == '' ||
          imageValue == 'false') {

        final response = await CompanySessionManager.callKwWithCompany({
          'model': 'res.users',
          'method': 'search_read',
          'args': [
            [
              ['id', '=', userId],
            ],
          ],
          'kwargs': {
            'fields': ['image_1920']
          },
        });
        final img = response[0]['image_1920'];

        if (img != null && img != false && img != 'false') {
          _currentUserImageBase64 = img;
        } else {
          _currentUserImageBase64 = null;
        }
      } else {
        _currentUserImageBase64 = currentAccount['image'] as String?;
      }
      notifyListeners();
    } catch (_) {}
  }

  /// Re-reads the user's `image_1920` from Odoo into [currentUserImage], for example after the profile photo changed.
  ///
  /// Notifies listeners. Silently does nothing on failure.
  Future<void> updateUserImage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId') ?? 0;

      if (userId == 0) return;

      final response = await CompanySessionManager.callKwWithCompany({
        'model': 'res.users',
        'method': 'search_read',
        'args': [
          [
            ['id', '=', userId],
          ],
        ],
        'kwargs': {
          'fields': ['image_1920']
        },
      });
      _currentUserImageBase64 = response[0]['image_1920'];

      notifyListeners();
    } catch (_) {}
  }

  /// Returns the current [SessionModel], loading it from [CompanySessionManager] if needed.
  Future<SessionModel> ensureSession() async {
    if (_currentsession != null) return _currentsession!;

    final session = await CompanySessionManager.getCurrentSession();

    _currentsession = session;

    notifyListeners();
    return session!;
  }

  /// Ensures that a valid [OdooClient] exists.
  /// Creates / re-uses client from [CompanySessionManager].
  ///
  /// Returns already existing client or freshly created one.
  Future<OdooClient> ensureClient() async {
    if (_client != null) return _client!;

    final client = await CompanySessionManager.getClientEnsured();
    _client = client;
    _url = client.baseURL;
    notifyListeners();
    return _client!;
  }

  /// Resets the cached session and creates a client for a new server.
  ///
  /// Used during first setup or when the server changes; the given `url` is kept as the server URL.
  Future<void> initializeOdooClientWithUrl(String url) async {
    await CompanySessionManager.clearSessionCache();
    final client = await CompanySessionManager.getClientEnsured();

    _client = client;
    _url = url;
    notifyListeners();
  }

  /// Creates [tempClient] for an account being switched to.
  ///
  /// [url] is not used; the client comes from [CompanySessionManager].
  Future<void> initializeOdooClientSwitchAccount(String url) async {
    _tempClient = await CompanySessionManager.getClientEnsured();
    notifyListeners();
  }

  /// Replaces the current session with [session] and rebuilds the client from stored preferences.
  ///
  /// Always returns `true`.
  Future<bool> updateSession(SessionModel session) async {
    await CompanySessionManager.forceRefreshFromPrefs();
    _client = await CompanySessionManager.getClientEnsured();
    _currentsession = session;
    _url = _client?.baseURL;
    notifyListeners();
    return true;
  }

  /// Full application initialization flow after login / account switch.
  ///
  /// Sequence:
  /// 1. Loads session & client
  /// 2. Detects the server version ([isOdoo18] means 18 or newer)
  /// 3. Loads user profile picture
  /// 4. Loads company data (logo, currency, country)
  /// 5. Loads CRM leads, customers, tags, sales teams & persons
  /// 6. Loads full product catalog with attributes
  ///
  /// Sets [isLoading], [hasError], [initialError] accordingly.
  ///
  /// [context] is needed for some navigation & mounted checks
  /// [loading] whether to notify listeners during loading
  Future<bool> initializeOdooClient(BuildContext context,
      {bool loading = false}) async {
    isLoading = true;
    hasError = false;
    if (loading) notifyListeners();

    try {
      final session = await CompanySessionManager.getCurrentSession();
      if (session == null) {
        isLoading = false;
        notifyListeners();
        return false;
      }

      _client = await CompanySessionManager.getClientEnsured();
      _currentsession = session;
      _url = _client!.baseURL;
      currentPartnerId = session.partnerId;
      // Odoo 19+ rotates the session id; image/cookie headers built from
      // [currentsession] must follow it or they start failing.
      CompanySessionManager.registerSessionListener((updated) {
        _currentsession = updated;
        notifyListeners();
      });

      final versionInfo = await CompanySessionManager.callVersion();

      final serverVersion = versionInfo['server_version']?.toString() ?? '';
      // "18 or newer": the 18+ code paths also apply to 19, 20 and later.
      isOdoo18 = AuthService().parseMajorVersion(serverVersion) >= 18;
      await _initCurrentUserImage();
      await getCompanyData(_client!);
      await getCrmLead();
      await getTags();
      await getSalesTeamsAndSalesperson();

      if (context.mounted) {
        await getFullProductData(_client!, _currentsession!, context);
      }

      isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      await _initCurrentUserImage();
      initialError = await ErrorHandler.handleException(e, uri: _client?.baseURL);
      isLoading = false;
      hasError = true;
      notifyListeners();
      return false;
    }
  }

  /// Saves the logged-in account to the `stored_accounts` list in SharedPreferences.
  ///
  /// Marks it as the current account (clearing the flag on the others) and
  /// replaces an existing entry with the same user id, server URL and database;
  /// otherwise inserts it first. Failures are ignored.
  Future<void> _addToNewStoredAccountsFormat(
    OdooSession session,
    String url,
    String password,
    String username,
    String userName,
    String imageBase64,
    SharedPreferences prefs,
  ) async {
    try {
      final accountsJson = prefs.getStringList('stored_accounts') ?? [];

      List<Map<String, dynamic>> storedAccountsList =
          accountsJson.map((accountStr) {
        return Map<String, dynamic>.from(jsonDecode(accountStr));
      }).toList();

      final newAccount = {
        'id': session.userId.toString(),
        'name': userName,
        'email': username,
        'url': url.trim(),
        'database': session.dbName,
        'username': username,
        'isCurrent': true,
        'lastLogin': DateTime.now().toIso8601String(),
        'imageBase64': imageBase64.isNotEmpty && imageBase64 != 'false'
            ? imageBase64
            : null,
      };

      for (var account in storedAccountsList) {
        account['isCurrent'] = false;
      }

      final existingIndex = storedAccountsList.indexWhere((account) =>
          account['id'] == newAccount['id'] &&
          account['url'] == newAccount['url'] &&
          account['database'] == newAccount['database']);

      if (existingIndex != -1) {
        storedAccountsList[existingIndex] = newAccount;
      } else {
        storedAccountsList.insert(0, newAccount);
      }

      final updatedAccountsJson =
          storedAccountsList.map((account) => jsonEncode(account)).toList();
      await prefs.setStringList('stored_accounts', updatedAccountsJson);
    } catch (_) {}
  }

  /// Stores user credentials, session and profile info after successful login.
  ///
  /// Saves to two formats:
  /// * legacy 'accounts' list
  /// * new normalized 'stored_accounts' list
  ///
  /// Also remembers the server URL, last username and password in
  /// SharedPreferences. When [login] is `true` and [context] is still mounted,
  /// navigates to `/init` and clears the back stack. Failures are ignored.
  Future<void> storeUserSession(
    OdooSession session,
    String url,
    String password,
    String username,
    BuildContext context,
    bool login,
  ) async {
    await ensureClient();
    final prefs = await SharedPreferences.getInstance();
    final client = _client;

    if (client == null) {
      return;
    }

    try {
      int userId = prefs.getInt('userId') ?? session.userId;
      final userDetails = await CompanySessionManager.callKwWithCompany({
        'model': 'res.users',
        'method': 'search_read',
        'args': [
          [
            ['id', '=', userId]
          ]
        ],
        'kwargs': {
          'fields': ['name', 'phone', 'email', 'image_1920'],
        },
      });

      _userdetails = userDetails;

      String userName = session.userName;
      String imageBase64 = '';
      if (userDetails != null && userDetails.isNotEmpty) {
        final user = userDetails[0];
        userName = user['name']?.toString() ?? session.userName;
        imageBase64 = user['image_1920']?.toString() ?? '';
      }

      List<String> accounts = prefs.getStringList('accounts') ?? [];
      Map<String, dynamic> userData = {
        'url': url.trim(),
        'dbName': session.dbName,
        'imageurl':
            imageBase64.isNotEmpty && imageBase64 != 'false' ? imageBase64 : '',
        'userName': userName,
        'user': username,
        'userId': session.userId,
      };

      accounts.removeWhere((account) {
        final acc = jsonDecode(account) as Map<String, dynamic>;
        return acc['userId'] == session.userId;
      });

      accounts.add(jsonEncode(userData));
      await prefs.setStringList('accounts', accounts);

      storedaccounts = accounts
          .map((account) => jsonDecode(account) as Map<String, dynamic>)
          .toList();

      await _addToNewStoredAccountsFormat(
          session, url, password, username, userName, imageBase64, prefs);

      List<String> servers = prefs.getStringList('servers') ?? [];
      String trimmedUrl = url.trim();
      if (!servers.contains(trimmedUrl)) {
        servers.add(trimmedUrl);
        await prefs.setStringList('servers', servers);
      }

      await prefs.setString('lastUsername', username);
      await prefs.setString('lastUrl', url.trim());

      notifyListeners();

      if (login && context.mounted) {
        Navigator.pushNamedAndRemoveUntil(
            context, '/init', (Route<dynamic> route) => false);
      }
    } catch (_) {}
  }

  /// Returns all accounts saved in SharedPreferences (`accounts` key).
  Future<List<Map<String, dynamic>>> getStoredAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> accounts = prefs.getStringList('accounts') ?? [];
    List<Map<String, dynamic>> result = accounts
        .map((account) => jsonDecode(account) as Map<String, dynamic>)
        .toList();
    return result;
  }

  /// Returns the server URLs saved in SharedPreferences (`servers` key).
  Future<List<String>> getStoredServers() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> servers = prefs.getStringList('servers') ?? [];
    return servers;
  }

  /// Returns the accounts in [storedaccounts] whose URL equals [serverUrl] (trimmed).
  List<Map<String, dynamic>> getAccountsForServer(String serverUrl) {
    final accounts = storedaccounts
        .where((account) => account['url'] == serverUrl.trim())
        .toList();
    return accounts;
  }

  /// Removes all locally stored accounts and servers from SharedPreferences.
  Future<void> clear() async {
    companyPicUrl = null;
    storedaccounts = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accounts');
    await prefs.remove('servers');
    notifyListeners();
  }

  /// Removes almost all preferences related to active session (logout-like).
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('sessionId');
    await prefs.remove('serverVersion');
    await prefs.remove('userLang');
    await prefs.remove('userId');
    await prefs.remove('companyId');
    await prefs.remove('isLoggedIn');
    await prefs.remove('modulesInstalled');
    _client = null;
    _currentsession = null;
    _userdetails = null;
    companyPicUrl = null;
    isLoading = true;
    notifyListeners();
  }

  /// Loads CRM tags (`crm.tag`) and caches them in Isar.
  ///
  /// Falls back to the Isar cache when the request fails.
  Future<void> getTags() async {
    try {
      final response = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.tag',
        'method': 'search_read',
        'args': [[]],
        'kwargs': {
          'fields': ['id', 'name'],
        },
      });

      _crmTagDetails = (response as List<dynamic>)
          .map((tag) => LeadTag.fromJson(tag as Map<String, dynamic>))
          .toList();

      final isarTags =
          response.map((tag) => LeadTagModelIsar.fromJson(tag)).toList();
      await IsarService.saveLeadTags(isarTags);
    } catch (e) {
      final cachedTags = await IsarService.getCachedLeadTags();
      _crmTagDetails = cachedTags
          .map((tag) => LeadTag(id: tag.serverId!, name: tag.name ?? ''))
          .toList();
    }

    notifyListeners();
  }

  /// Reloads [storedaccounts] from SharedPreferences and notifies listeners.
  Future<void> setstoreddata() async {
    storedaccounts = await getStoredAccounts();
    notifyListeners();
  }

  /// Loads the company logo, currency and country from `res.company` (id 1).
  ///
  /// Fills [companyPicUrl], [logo], [currencycode], [currencySymbol] and
  /// [countryId]. Failures are ignored. [client] is not used.
  Future<void> getCompanyData(OdooClient client) async {
    await SharedPreferences.getInstance();
    try {
      final response = await CompanySessionManager.callKwWithCompany({
        'model': 'res.company',
        'method': 'read',
        'args': [
          [1]
        ],
        'kwargs': {
          'fields': ['logo', 'currency_id', 'country_id']
        },
      });
      currencycode = response[0]['currency_id'][0];
      final currencyresponse = await CompanySessionManager.callKwWithCompany({
        'model': 'res.currency',
        'method': 'search_read',
        'args': [
          [
            ['id', '=', currencycode]
          ]
        ],
        'kwargs': {
          'fields': [
            'symbol',
          ],
          'limit': 50
        },
      });
      currencySymbol = currencyresponse[0]['symbol'];
      final companyLogo = response[0]['logo'];
      countryId = response[0]['country_id'][0];
      if (companyLogo != null && companyLogo != 'false') {
        final imageData = base64Decode(companyLogo);
        logo = imageData;
        companyPicUrl = MemoryImage(Uint8List.fromList(imageData));
      }
    } catch (_) {}
  }

  /// Creates a `crm.lead` of type `lead` from voice command [parameters].
  ///
  /// Reads `name`, `phone`, `email`, `company`, `description`, `probability`
  /// and `expected_revenue`, using defaults for missing keys. Returns `true`
  /// when Odoo returns the new record id, `false` otherwise.
  Future<bool> createOpportunityFromVoice(
      Map<String, dynamic> parameters) async {
    try {
      if (client == null) {
        return false;
      }
      final response = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'create',
        'args': [
          {
            'name': parameters['name'] ?? 'Lead from Voice',
            'phone': parameters['phone'] ?? '',
            'email_from': parameters['email'] ?? '',
            'partner_name': parameters['company'] ?? '',
            'description':
                parameters['description'] ?? 'Created via voice command',
            'probability':
                double.tryParse(parameters['probability']?.toString() ?? '0') ??
                    0.0,
            'expected_revenue': double.tryParse(
                    parameters['expected_revenue']?.toString() ?? '0') ??
                0.0,
            'active': true,
            'type': 'lead',
          }
        ],
        'kwargs': {},
      });
      return response != null && response is int;
    } catch (e) {
      return false;
    }
  }

  /// Loads all leads (`crm.lead`) and customers (`res.partner`) and caches
  /// them in Isar.
  ///
  /// Falls back to the Isar cache when the request fails. Both lists are
  /// fetched without a limit.
  Future<void> getCrmLead() async {
    _leadItems.clear();
    _customerItems.clear();

    try {
      final leadDetails = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'search_read',
        'args': [[]],
        'kwargs': {
          'fields': [
            'name',
            'user_id',
            'email_from',
            'create_date',
            'stage_id',
            'partner_id'
          ],
        },
      });

      final List<LeadItemModel> leadModels = [];

      if (leadDetails != null && leadDetails is List) {
        for (var item in leadDetails) {
          final model = LeadItemModel.fromJson(item);
          leadModels.add(model);
          _leadItems.add(LeadItem(
            contactname: model.contactName,
            id: model.serverId!,
            name: model.name ?? "Unknown",
            email: model.email,
            createdon: model.createdOn ?? "Unknown",
            salesperson: model.salesperson,
            stage: model.stage ?? "Unknown",
          ));
        }
        await IsarService.saveLeads(leadModels);
      }

      final customerDetails = await CompanySessionManager.callKwWithCompany({
        'model': 'res.partner',
        'method': 'search_read',
        'args': [[]],
        'kwargs': {
          'fields': ['name', 'complete_name', 'email'],
        },
      });

      final List<CustomerItemModel> customerModels = [];

      if (customerDetails != null && customerDetails is List) {
        for (var item in customerDetails) {
          final model = CustomerItemModel.fromJson(item);
          customerModels.add(model);
          _customerItems.add(CustomerItem(
            email: model.email!,
            id: model.serverId!,
            name: model.name ?? "Unknown",
            fullname: model.fullName ?? model.name ?? "Unknown",
          ));
        }
        await IsarService.saveCustomers(customerModels);
      }
      notifyListeners();
    } catch (e) {
      final cachedLeads = await IsarService.getLeads();
      final cachedCustomers = await IsarService.getCustomers();

      for (var model in cachedLeads) {
        _leadItems.add(LeadItem(
          contactname: model.contactName,
          id: model.serverId!,
          name: model.name ?? "Unknown",
          email: model.email,
          createdon: model.createdOn ?? "Unknown",
          salesperson: model.salesperson,
          stage: model.stage ?? "Unknown",
        ));
      }

      for (var model in cachedCustomers) {
        _customerItems.add(CustomerItem(
          email: model.email!,
          id: model.serverId!,
          name: model.name ?? "Unknown",
          fullname: model.fullName ?? model.name ?? "Unknown",
        ));
      }

      notifyListeners();
    }
  }

  /// Loads the complete product catalog (`product.product`) including variant
  /// attributes and extra prices, and stores it in [allproducts].
  ///
  /// The list is left unchanged when the request fails or no products exist.
  /// [client] and [context] are not used.
  Future<void> getFullProductData(
      OdooClient client, SessionModel session, BuildContext context) async {
    try {
      final allProductResponse = await CompanySessionManager.callKwWithCompany({
        'model': 'product.product',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'domain': [],
          'fields': [
            'id',
            'name',
            'list_price',
            'uom_id',
            'default_code',
            'product_tmpl_id',
            'combination_indices',
          ],
          'context': {
            'partner_id': session.userId,
            'company_id': session.companyId,
          },
        },
      });

      if (allProductResponse == null || allProductResponse.isEmpty) {
        throw Exception("No Products Found. Add some products first.");
      }
      List<Map<String, dynamic>> allproductsraw =
          List<Map<String, dynamic>>.from(allProductResponse);

      final allAttributeRelation =
          await CompanySessionManager.callKwWithCompany({
        'model': 'product.template.attribute.value',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'domain': [],
          'fields': [
            'id',
            'product_attribute_value_id',
            'product_tmpl_id',
            'attribute_id',
            'price_extra',
          ],
        },
      });

      final allAttributeName = await CompanySessionManager.callKwWithCompany({
        'model': 'product.attribute',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'domain': [],
          'fields': ['id', 'name', 'display_type'],
        },
      });

      Map<int, String> attributeDisplayTypeMap = {
        for (var attribute in allAttributeName)
          attribute['id']: attribute['display_type']
      };

      Map<int, Map<String, dynamic>> attributeMap = {
        for (var attr in allAttributeRelation)
          attr['id']: {
            'id': attr['id'],
            'extra_price': attr['price_extra'],
            'attribute': attr['product_attribute_value_id'][1],
            'display_type':
                attributeDisplayTypeMap[attr['attribute_id'][0]] ?? 'unknown',
          }
      };

      for (var product in allproductsraw) {
        String indicesStr = product['combination_indices']?.toString() ?? '';
        List<int> indices = indicesStr
            .split(',')
            .where((e) => e.isNotEmpty)
            .map((e) => int.tryParse(e) ?? -1)
            .where((e) => e != -1)
            .toList();

        product['attributes'] = indices
            .map((id) => attributeMap[id])
            .where((attr) => attr != null)
            .toList();
      }

      allproducts = allproductsraw;
      notifyListeners();
    } catch (_) {
      // The product list simply stays as it was if the refresh fails.
    }
  }

  /// Loads active sales teams (`crm.team`) and users with their team (`res.users`).
  ///
  /// Failures are ignored and leave the lists as they were.
  Future<void> getSalesTeamsAndSalesperson() async {
    try {
      _salesPersonItems.clear();
      final salesPersonResponse =
          await CompanySessionManager.callKwWithCompany({
        'model': 'res.users',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'fields': ['name', 'sale_team_id'],
        },
      });

      if (salesPersonResponse != null && salesPersonResponse is List) {
        for (var item in salesPersonResponse) {
          _salesPersonItems.add(
            SalesPersonItem(
              teamName: item['sale_team_id'] != false
                  ? item['sale_team_id'][1]
                  : null,
              teamid: item['sale_team_id'] != false
                  ? item['sale_team_id'][0]
                  : null,
              id: item['id'],
              name: item['name'],
            ),
          );
        }
      }

      _salesTeams.clear();
      final salesTeamResponse = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.team',
        'method': 'search_read',
        'args': [
          [
            ['active', '=', true]
          ]
        ],
        'kwargs': {
          'fields': [
            'name',
          ],
        },
      });

      if (salesTeamResponse != null && salesTeamResponse is List) {
        for (var item in salesTeamResponse) {
          _salesTeams.add(
            SalesTeam(
              id: item['id'],
              name: item['name'],
            ),
          );
        }
      }
    } catch (_) {}
  }

  /// Loads the names and ids of all companies (`res.company`) into [companyDetails] and notifies listeners.
  ///
  /// Silently does nothing on failure.
  Future<void> getCompany() async {
    try {
      _companyDetails.clear();
      final companyresponse = await CompanySessionManager.callKwWithCompany({
        'model': 'res.company',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'fields': ['name', 'id'],
        },
      });

      _companyDetails = companyresponse;
      notifyListeners();
    } catch (_) {}
  }

  /// Clears all sensitive data and navigates back to server setup screen.
  ///
  /// Used during logout / sign out flow.
  Future<bool> signOut(BuildContext context) async {
    try {
      await IsarService.clearAllData();
      final prefs = await SharedPreferences.getInstance();
      final lastUrl = prefs.getString('lastUrl');
      final lastDatabase = prefs.getString('lastDatabase');
      final lastUsername = prefs.getString('lastUsername');

      await prefs.remove('sessionId');
      await prefs.remove('modulesInstalled');
      await prefs.remove('serverVersion');
      await prefs.remove('userLang');
      await prefs.remove('userId');
      await prefs.remove('companyId');
      await prefs.remove('isLoggedIn');
      await prefs.remove('accounts');

      if (lastUrl != null) {
        await prefs.setString('lastUrl', lastUrl);
      }
      if (lastDatabase != null) {
        await prefs.setString('lastDatabase', lastDatabase);
      }
      if (lastUsername != null) {
        await prefs.setString('lastUsername', lastUsername);
      }

      await prefs.setBool('hasSeenGetStarted', true);
      storedaccounts = [];
      _client = null;
      _currentsession = null;
      _userdetails = null;
      companyPicUrl = null;
      isLoading = true;
      notifyListeners();

      if (!context.mounted) return false;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => ServerSetupScreen(
            serverUrl: lastUrl,
            database: lastDatabase,
          ),
        ),
        (route) => false,
      );

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Whether the `crm` module is installed on the server.
  ///
  /// Reads the first 100 installed `ir.module.module` records, so on a server
  /// with more installed modules `crm` may be missed. Despite the name, `sale`
  /// is not checked. Returns `false` when the request fails.
  Future<bool> areCrmAndSaleInstalled() async {
    try {
      final result = await CompanySessionManager.callKwWithCompany({
        'model': 'ir.module.module',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'domain': [
            ['state', '=', 'installed']
          ],
          'fields': ['name'],
          'limit': 100,
        },
      });

      final installedModules =
          (result as List).map((module) => module['name'] as String).toSet();

      return installedModules.contains('crm');
    } catch (e) {
      return false;
    }
  }
}
