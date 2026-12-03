import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/admin/admin_panel_screen.dart';
import 'package:venue_vendor_finder/features/home/home_screen.dart';
import 'package:venue_vendor_finder/features/welcome/welcome_screen.dart';

// ==========================================================
// APPLICATION STARTUP
// ==========================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  bool loggedIn = false;

  try {
    // Load saved server settings and user session.

    loggedIn = await AuthService.loadSavedToken();

    // ======================================================
    // MOBILE SERVER CONNECTION CHECK
    // ======================================================

    if (!kIsWeb && loggedIn) {
      final connected =
          await AuthService.testServerConnection(
        ip: AuthService.serverIp,
        port: AuthService.serverPort,
      );

      if (!connected) {
        debugPrint(
          'Server unavailable. Opening welcome screen.',
        );

        await AuthService.logout();

        loggedIn = false;
      }
    }

    // ======================================================
    // VERIFY CURRENT ACCOUNT ROLE FROM BACKEND
    // ======================================================

    if (loggedIn) {
      final refreshed =
          await AuthService.refreshProfile();

      loggedIn =
          refreshed &&
          AuthService.isLoggedIn &&
          AuthService.isProfileVerified;

      // Do not restore a protected session
      // if the current role cannot be verified.

      if (!loggedIn) {
        await AuthService.logout();
      }
    }
  } catch (e) {
    loggedIn = false;

    try {
      await AuthService.logout();
    } catch (_) {}

    debugPrint(
      'Session check failed: $e',
    );
  }

  debugPrint(
    'Saved login found: $loggedIn',
  );

  debugPrint(
    'Current backend: ${AuthService.baseUrl}',
  );

  debugPrint(
    'Current account type: '
    '${AuthService.roleDisplayName}',
  );

  runApp(
    VenueVendorApp(
      loggedIn: loggedIn,
    ),
  );
}

// ==========================================================
// MAIN APPLICATION
// ==========================================================

class VenueVendorApp extends StatefulWidget {
  final bool loggedIn;

  const VenueVendorApp({
    super.key,
    required this.loggedIn,
  });

  @override
  State<VenueVendorApp> createState() =>
      _VenueVendorAppState();
}

// ==========================================================
// APPLICATION STATE
// ==========================================================

class _VenueVendorAppState
    extends State<VenueVendorApp>
    with WidgetsBindingObserver {

  // Existing 15-minute inactivity security.

  static const Duration _idleTimeout =
      Duration(minutes: 15);

  final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();

  final GlobalKey<ScaffoldMessengerState>
      _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  Timer? _idleTimer;
  Timer? _sessionTimer;

  DateTime _lastActivity = DateTime.now();

  bool _endingSession = false;

  // ========================================================
  // INITIALIZATION
  // ========================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    AuthService.onSessionChanged =
        _handleSessionChanged;

    _resetIdleTimer();
    _syncSessionTimer();
  }

  // ========================================================
  // CLEAN UP RESOURCES
  // ========================================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    AuthService.onSessionChanged = null;

    _idleTimer?.cancel();
    _sessionTimer?.cancel();

    super.dispose();
  }

  // ========================================================
  // SESSION CHANGES
  // ========================================================

  void _handleSessionChanged() {
    if (!mounted) return;

    _idleTimer?.cancel();
    _sessionTimer?.cancel();

    if (AuthService.isLoggedIn) {
      _resetIdleTimer();
      _syncSessionTimer();
    }
  }

  // ========================================================
  // APPLICATION LIFECYCLE
  // ========================================================

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.resumed) {
      final token = AuthService.token;

      if (token == null || token.isEmpty) {
        return;
      }

      final expiry = AuthService.tokenExpiry;

      if (expiry == null ||
          !expiry.isAfter(DateTime.now())) {
        _handleSessionExpired();
        return;
      }

      if (
        DateTime.now().difference(_lastActivity)
            >= _idleTimeout
      ) {
        _handleIdleTimeout();
        return;
      }

      _resetIdleTimer();
      _syncSessionTimer();
    }
  }

  // ========================================================
  // SESSION EXPIRATION TIMER
  // ========================================================

  void _syncSessionTimer() {
    _sessionTimer?.cancel();

    final token = AuthService.token;
    final expiry = AuthService.tokenExpiry;

    if (token == null || token.isEmpty) {
      return;
    }

    if (expiry == null) {
      _handleSessionExpired();
      return;
    }

    final remaining = expiry.difference(
      DateTime.now().toUtc(),
    );

    if (remaining <= Duration.zero) {
      _handleSessionExpired();
    } else {
      _sessionTimer = Timer(
        remaining,
        _handleSessionExpired,
      );
    }
  }

  // ========================================================
  // INACTIVITY TIMER
  // ========================================================

  void _resetIdleTimer() {
    _idleTimer?.cancel();

    _lastActivity = DateTime.now();

    if (!AuthService.isLoggedIn) return;

    _idleTimer = Timer(
      _idleTimeout,
      _handleIdleTimeout,
    );
  }

  // ========================================================
  // RETURN TO WELCOME SCREEN
  // ========================================================

  void _returnToWelcome(String message) {
    if (!mounted) return;

    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const WelcomeScreen(),
      ),
      (route) => false,
    );

    _scaffoldMessengerKey.currentState
        ?.clearSnackBars();

    _scaffoldMessengerKey.currentState
        ?.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ========================================================
  // CENTRALIZED SESSION TERMINATION
  // ========================================================

  Future<void> _endSession(
    String message,
  ) async {
    if (_endingSession) return;

    final token = AuthService.token;

    if (token == null || token.isEmpty) {
      return;
    }

    _endingSession = true;

    _idleTimer?.cancel();
    _sessionTimer?.cancel();

    try {
      await AuthService.logout();

      if (!mounted) return;

      _returnToWelcome(message);
    } catch (e) {
      debugPrint(
        'Session cleanup failed: $e',
      );

      if (mounted) {
        _returnToWelcome(message);
      }
    } finally {
      _endingSession = false;
    }
  }

  // ========================================================
  // HANDLE EXPIRED SESSION
  // ========================================================

  Future<void> _handleSessionExpired() async {
    await _endSession(
      'Session expired. Please log in again.',
    );
  }

  // ========================================================
  // HANDLE 15-MINUTE INACTIVITY
  // ========================================================

  Future<void> _handleIdleTimeout() async {
    await _endSession(
      'Session expired due to 15 minutes '
      'of inactivity. Please log in again.',
    );
  }

  // ========================================================
  // INITIAL SCREEN AND ROLE REDIRECTION
  // ========================================================

  Widget _initialScreen() {
    // Guest or invalid session.

    if (!widget.loggedIn ||
        !AuthService.isLoggedIn ||
        !AuthService.isProfileVerified) {
      return const WelcomeScreen();
    }

    // Administrator workspace.

    if (AuthService.isAdmin) {
      return const AdminPanelScreen();
    }

    // Customer workspace.

    if (AuthService.isCustomer) {
      return const HomeScreen();
    }

    // Vendor owner workspace.

    if (AuthService.isVendorOwner) {
      return const HomeScreen();
    }

    // Venue owner workspace.

    if (AuthService.isVenueOwner) {
      return const HomeScreen();
    }

    // Unknown or unsupported account role.

    return const WelcomeScreen();
  }

  // ========================================================
  // MAIN APPLICATION UI
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,

      // Existing inactivity detection.

      onPointerDown: (_) => _resetIdleTimer(),

      onPointerMove: (_) => _resetIdleTimer(),

      onPointerSignal: (_) => _resetIdleTimer(),

      child: MaterialApp(
        navigatorKey: _navigatorKey,

        scaffoldMessengerKey:
            _scaffoldMessengerKey,

        debugShowCheckedModeBanner: false,

        title: 'Venue Vendor Finder',

        theme: AppTheme.light(),

        home: _initialScreen(),
      ),
    );
  }
}