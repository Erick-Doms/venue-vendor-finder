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

        // Clear the old session while retaining
        // the saved server IP address.
        await AuthService.logout();

        loggedIn = false;
      }
    }

    // Refresh full name and user role.
    if (loggedIn) {
      loggedIn = await AuthService.refreshProfile();
    }
  } catch (e) {
    loggedIn = false;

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

  // ========================================================
  // INITIALIZATION
  // ========================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    AuthService.onSessionChanged =
        _syncSessionTimer;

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
  // APPLICATION LIFECYCLE
  // ========================================================

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.resumed) {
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

    if (
      token == null ||
      token.isEmpty ||
      expiry == null
    ) {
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
    _lastActivity = DateTime.now();

    _idleTimer?.cancel();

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
  // HANDLE EXPIRED SESSION
  // ========================================================

  Future<void> _handleSessionExpired() async {
    final token = AuthService.token;

    if (token == null || token.isEmpty) return;

    await AuthService.logout();

    _idleTimer?.cancel();
    _sessionTimer?.cancel();

    _returnToWelcome(
      'Session expired. Please log in again.',
    );
  }

  // ========================================================
  // HANDLE 15-MINUTE INACTIVITY
  // ========================================================

  Future<void> _handleIdleTimeout() async {
    final token = AuthService.token;

    if (token == null || token.isEmpty) return;

    await AuthService.logout();

    _idleTimer?.cancel();
    _sessionTimer?.cancel();

    _returnToWelcome(
      'Session expired due to 15 minutes '
      'of inactivity. Please log in again.',
    );
  }

  // ========================================================
  // INITIAL SCREEN AND ROLE REDIRECTION
  // ========================================================

  Widget _initialScreen() {

    // No valid session:
    // Display the new premium landing page.
    if (!widget.loggedIn) {
      return const WelcomeScreen();
    }

    // Valid administrator session.
    if (AuthService.isAdmin) {
      return const AdminPanelScreen();
    }

    // Valid regular user session.
    return const HomeScreen();
  }

  // ========================================================
  // MAIN APPLICATION UI
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,

      // Retain existing inactivity detection.
      onPointerDown: (_) => _resetIdleTimer(),

      onPointerMove: (_) => _resetIdleTimer(),

      onPointerSignal: (_) => _resetIdleTimer(),

      child: MaterialApp(
        navigatorKey: _navigatorKey,

        scaffoldMessengerKey:
            _scaffoldMessengerKey,

        debugShowCheckedModeBanner: false,

        title: 'Venue Vendor Finder',

        // Apply the new premium global theme.
        theme: AppTheme.light(),

        // Display Welcome, User or Admin screen
        // depending on the saved session.
        home: _initialScreen(),
      ),
    );
  }
}