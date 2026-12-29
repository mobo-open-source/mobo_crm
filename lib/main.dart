import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobo_crm/global_methods/services/crm_lead_voice_creation.dart';
import 'package:mobo_crm/global_methods/services/isar_caching_service.dart';
import 'package:mobo_crm/global_methods/services/network_checker.dart';
import 'package:mobo_crm/global_methods/services/siri_intent_service.dart';
import 'package:mobo_crm/screens/myActivities/activities_main/activity_main_provider.dart';
import 'package:mobo_crm/screens/discuss/providers/discuss_provider.dart';
import 'package:mobo_crm/screens/lead/providers/activity_create_provider.dart';
import 'package:mobo_crm/auth/auth.dart';
import 'package:mobo_crm/screens/customers/provider/customer_data_provider.dart';
import 'package:mobo_crm/screens/customers/customers_main_screen.dart';
import 'package:mobo_crm/screens/customers/provider/customer_form_provider.dart';
import 'package:mobo_crm/screens/dashboard/dashboard.dart';
import 'package:mobo_crm/screens/dashboard/provider/dashboard_provider.dart';
import 'package:mobo_crm/screens/discuss/chat/discuss.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/screens/lead/providers/lead_form_provider.dart';
import 'package:mobo_crm/screens/lead/providers/lead_data_provider.dart';
import 'package:mobo_crm/screens/lead/lead_main_screen.dart';
import 'package:mobo_crm/global_methods/widgets/loading_screen.dart';
import 'package:mobo_crm/screens/login/get_started_screen.dart';
import 'package:mobo_crm/screens/login/login.dart';
import 'package:mobo_crm/screens/login/server_setup_screen.dart';
import 'package:mobo_crm/screens/myActivities/activity/my_activites_main_screen.dart';
import 'package:mobo_crm/screens/myActivities/activity/provider/activity_data_provider.dart';
import 'package:mobo_crm/screens/myActivities/mail/provider/mail_data_provider.dart';
import 'package:mobo_crm/screens/opportunity/opportunity_main_screen.dart';
import 'package:mobo_crm/screens/opportunity/providers/opportunity_data_provider.dart';
import 'package:mobo_crm/screens/opportunity/providers/stage_provider.dart';
import 'package:mobo_crm/screens/quotation/provider/quotation_view_provider.dart';
import 'package:mobo_crm/screens/quotation/provider/quotebuilder_provider.dart';
import 'package:mobo_crm/screens/quotation/provider/quotation_form_provider.dart';
import 'package:mobo_crm/screens/quotation/quotation_main_screen.dart';
import 'package:mobo_crm/screens/settings/screens/profile/provider/provider_profile.dart';
import 'package:mobo_crm/screens/splash/splash_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/company/providers/company_provider.dart';
import 'core/company/services/company_session_service_impl.dart';
import 'core/company/session/company_session_manager.dart';
import 'core/navigation/global_keys.dart';
import 'core/providers/theme_provider.dart';
import 'core/security/first_launch_guard.dart';
import 'services/device_user_agent.dart';
import 'services/session_sign_out.dart';

/// Global navigator key used for programmatic navigation across the app
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Entry point of the Flutter application
///
/// Initializes Flutter bindings, sets system UI overlay style,
/// checks login status from SharedPreferences, initializes Isar database,
/// sets up Siri shortcuts (if applicable), and runs the app with multiple providers.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before the first request, so Odoo's Devices list names this phone.
  await DeviceUserAgent.init();

  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final exceptionStr = details.exception.toString();
    if (details.library == 'image resource service' &&
        exceptionStr.contains('statusCode: 404') &&
        exceptionStr.contains('/web/image/')) {
      return;
    }
    previousOnError?.call(details);
  };

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await clearStaleSessionOnFreshInstall();

  final prefs = await SharedPreferences.getInstance();
  bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
  final crmService = CrmService();

  await IsarService.init();

  SiriIntentService.initialize(crmService);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(
          create: (_) {
            final p = CompanyProvider();
            p.initialize();
            return p;
          },
        ),
        ChangeNotifierProvider(create: (context) => OdooClientManager()),
        ChangeNotifierProvider(
            create: (context) => LeadFormProvider(
                sessionService: CompanySessionServiceImpl(),
                isarService: IsarService())),
        ChangeNotifierProvider(create: (context) => DashboardProvider()),
        ChangeNotifierProvider(create: (context) => LeadDataProvider()),
        ChangeNotifierProvider(
            create: (context) => OpportunityDataProvider(
                sessionService: CompanySessionServiceImpl())),
        ChangeNotifierProvider(
            create: (context) => QuotationFormProvider(
                sessionService: CompanySessionServiceImpl())),
        ChangeNotifierProvider(
            create: (context) => QuoteBuilderProvider(
                sessionService: CompanySessionServiceImpl())),
        ChangeNotifierProvider(create: (context) => QuotationViewProvider()),
        ChangeNotifierProvider(
            create: (context) => ActivitiesMainProvider(
                sessionService: CompanySessionServiceImpl())),
        ChangeNotifierProvider(create: (context) => ActivityDataProvider()),
        ChangeNotifierProvider(create: (context) => CustomerDataProvider()),
        ChangeNotifierProvider(
            create: (context) => CustomerFormProvider(
                sessionService: CompanySessionServiceImpl())),
        ChangeNotifierProvider(create: (context) => ActivityCreateProvider()),
        ChangeNotifierProvider(create: (context) => DiscussProvider()),
        ChangeNotifierProvider(create: (context) => MailDataProvider()),
        ChangeNotifierProvider(create: (context) => StageProvider()),
        ChangeNotifierProvider(
            create: (context) => ProfileConfigurationProvider()),
      ],
      child: RestartApp(
        child: MyApp(
          isLoggedIn: isLoggedIn,
        ),
      ),
    ),
  );
}

/// Root widget of the application
///
/// Configures the [MaterialApp] with theme support (light/dark),
/// named routes, global keys, and network status initialization.
class MyApp extends StatefulWidget {
  /// Login flag read from SharedPreferences at startup; currently not used when building the app.
  final bool isLoggedIn;

  const MyApp({super.key, required this.isLoggedIn});

  @override
  State<MyApp> createState() => _MyAppState();
}

/// State of [MyApp]: signs out once the server ends the session, and checks
/// the session again when the app returns to the foreground.
class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  /// Whether the app went to the background since the last session check.
  bool _wasBackgrounded = false;

  @override
  void initState() {
    super.initState();
    CompanySessionManager.onSessionEnded = _onSessionEnded;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (CompanySessionManager.onSessionEnded == _onSessionEnded) {
      CompanySessionManager.onSessionEnded = null;
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _wasBackgrounded = true;
    if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      // The session may have been ended in Odoo while the app was away
      // (Preferences → Devices → Log out); land on the server screen now
      // rather than at the next refresh.
      unawaited(CompanySessionManager.verifySession());
    }
  }

  /// The server ended the session (Odoo's Preferences → Devices → Log out, a
  /// password change, `db_name` moving to another database): sign out of
  /// that account and open the server screen with the reason.
  ///
  /// The same steps as the Logout dialog, except the server-side end (the
  /// server already did it) and the other saved accounts, which stay.
  Future<void> _onSessionEnded() async {
    await SessionSignOut.signOut(
      keepOtherAccounts: true,
      endServerSession: false,
    );
    final context = navigatorKey.currentContext;
    if (context != null && context.mounted) {
      // These providers live above the navigator, so they would hand the
      // next account this one's filters and lists unless reset.
      final clientManager =
          Provider.of<OdooClientManager>(context, listen: false);
      final resets = <void Function()>[
        Provider.of<OpportunityDataProvider>(context, listen: false).clearAll,
        Provider.of<LeadDataProvider>(context, listen: false).clearAll,
        Provider.of<CustomerDataProvider>(context, listen: false).clearAll,
        Provider.of<QuotationViewProvider>(context, listen: false).clearAllData,
        Provider.of<DiscussProvider>(context, listen: false).clearAll,
      ];
      for (final reset in resets) {
        try {
          reset();
        } catch (_) {}
      }
      await clientManager.clearAll();
    }
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const ServerSetupScreen(
          initialError: SessionEndedException.userMessage,
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'mobo CRM',
      theme: themeProvider.lightTheme,
      darkTheme: themeProvider.darkTheme,
      themeMode: themeProvider.themeMode,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey,
      initialRoute: '/',
      builder: (context, child) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          NetworkStatusNotifier().initialize(context);
        });
        // Tapping anywhere that isn't a field or a button puts the keyboard
        // away, on every screen, dialog and sheet. Translucent so it also
        // sees taps on empty space; a text field or button underneath still
        // wins the tap, so typing and pressing are unaffected.

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child!,
        );
      },
      routes: {
        '/': (context) => const SplashScreen(),
        '/auth_check': (context) => const AuthCheck(),
        '/get_started': (context) => const GetStartedScreen(),
        '/server_setup': (context) => const ServerSetupScreen(),
        '/login': (context) => LoginPage(),
        '/lead': (context) => const LeadMainScreen(),
        '/opportunity': (context) => const OpportunityMainScreen(),
        '/discuss': (context) => const Discuss(),
        '/loading_screen': (context) => LoadingScreen(),
        '/quotation': (context) => const QuotationMainScreen(),
        '/activity': (context) => const MyActivitesMainScreen(),
        '/customer': (context) => const CustomersMainScreen(),
        '/init': (context) => const DashboardInializer(),
      },
    );
  }
}

/// Widget that allows the entire app to be restarted (hot restart simulation)
///
/// Useful when changing language, server URL, theme that requires full rebuild,
/// or after login/logout in some architectures.
class RestartApp extends StatefulWidget {
  /// Subtree rebuilt from scratch whenever [restart] is called.
  final Widget child;

  const RestartApp({super.key, required this.child});

  /// Rebuilds the whole widget tree below the nearest [RestartApp], discarding all widget state.
  ///
  /// Does nothing if [context] has no [RestartApp] ancestor.
  static void restart(BuildContext context) {
    context.findAncestorStateOfType<_RestartAppState>()?.restartApp();
  }

  @override
  State<RestartApp> createState() => _RestartAppState();
}

/// State of [RestartApp]: replaces its key to force a full rebuild of the child.
class _RestartAppState extends State<RestartApp> {
  /// Key of the wrapped subtree; replacing it makes Flutter discard and recreate the subtree.
  Key key = UniqueKey();

  /// Gives the subtree a new key, which rebuilds it from scratch.
  void restartApp() {
    setState(() {
      key = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: key,
      child: widget.child,
    );
  }
}
