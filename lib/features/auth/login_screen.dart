import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/admin/admin_panel_screen.dart';
import 'package:venue_vendor_finder/features/auth/forgot_password.dart';
import 'package:venue_vendor_finder/features/auth/register_screen.dart';
import 'package:venue_vendor_finder/features/home/home_screen.dart';
import 'package:venue_vendor_finder/features/welcome/welcome_screen.dart';
import 'package:venue_vendor_finder/widgets/captcha_box.dart';

// ==========================================================
// LOGIN SCREEN
// ==========================================================

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _captchaController = TextEditingController();

  final _auth = AuthService();

  String _captchaId = '';
  String _captchaChallenge = '';

  bool _captchaLoading = false;
  int _captchaRequestId = 0;

  bool _loading = false;
  bool _obscure = true;
  bool _rememberDevice = true;

  int _failedAttempts = 0;
  String? _loginError;

  Timer? _lockoutTimer;
  int _lockoutRemaining = 0;
  bool _isIpLockout = false;

  // ========================================================
  // INITIALIZATION
  // ========================================================

  @override
  void initState() {
    super.initState();
    _loadCaptcha();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();

    _emailController.dispose();
    _passwordController.dispose();
    _captchaController.dispose();

    super.dispose();
  }

  // ========================================================
  // LOGIN LOCKOUT SECURITY
  // ========================================================

  void _startLockoutCountdown(
    int seconds, {
    bool isIp = false,
  }) {
    _lockoutTimer?.cancel();

    if (seconds <= 0 || !mounted) return;

    setState(() {
      _lockoutRemaining = seconds;
      _isIpLockout = isIp;
    });

    _lockoutTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (_lockoutRemaining <= 1) {
          timer.cancel();

          setState(() {
            _lockoutRemaining = 0;
            _isIpLockout = false;
            _loginError = null;
          });
        } else {
          setState(() {
            _lockoutRemaining--;
          });
        }
      },
    );
  }

  // ========================================================
  // HANDLE BACKEND LOCKOUT MESSAGES
  // ========================================================

  void _handleLockoutFromMessage(String msg) {
    final ipMinSec = RegExp(
      r'Try again in (\d+)m (\d+)s',
      caseSensitive: false,
    ).firstMatch(msg);

    if (ipMinSec != null) {
      final mins =
          int.tryParse(ipMinSec.group(1) ?? '0') ?? 0;

      final secs =
          int.tryParse(ipMinSec.group(2) ?? '0') ?? 0;

      _startLockoutCountdown(
        mins * 60 + secs,
        isIp: true,
      );

      return;
    }

    final ipBlocked = RegExp(
      r'Blocked for (\d+) minutes?',
      caseSensitive: false,
    ).firstMatch(msg);

    if (ipBlocked != null) {
      final mins =
          int.tryParse(ipBlocked.group(1) ?? '10') ?? 10;

      _startLockoutCountdown(
        mins * 60,
        isIp: true,
      );

      return;
    }

    final secOnly = RegExp(
      r'Try again in (\d+)s',
      caseSensitive: false,
    ).firstMatch(msg);

    if (secOnly != null) {
      final secs =
          int.tryParse(secOnly.group(1) ?? '0') ?? 0;

      _startLockoutCountdown(
        secs,
        isIp: false,
      );
    }
  }

  String _formatRemainingTime(int totalSeconds) {
    if (totalSeconds >= 60) {
      final mins = totalSeconds ~/ 60;
      final secs = totalSeconds % 60;

      return '${mins}m ${secs}s';
    }

    return '${totalSeconds}s';
  }

  String get _displayedErrorText {
    if (_lockoutRemaining > 0) {
      final formatted = _formatRemainingTime(
        _lockoutRemaining,
      );

      if (_isIpLockout) {
        return 'IP temporarily blocked due to too many '
            'failed attempts. Try again in $formatted.';
      }

      return 'Too many failed log-ins. '
          'Try again in $formatted.';
    }

    return _loginError ?? '';
  }

  // ========================================================
  // CAPTCHA SECURITY
  // ========================================================

  Future<void> _loadCaptcha() async {
    if (!mounted) return;

    final requestId = ++_captchaRequestId;
    final serverUrl = AuthService.baseUrl;

    setState(() {
      _captchaLoading = true;

      _captchaId = '';
      _captchaChallenge = '';

      _captchaController.clear();

      if (_loginError?.startsWith(
            'Failed to load CAPTCHA:',
          ) ==
          true) {
        _loginError = null;
      }
    });

    try {
      final data = await _auth.fetchCaptcha().timeout(
        const Duration(seconds: 10),
      );

      if (!mounted ||
          requestId != _captchaRequestId ||
          AuthService.baseUrl != serverUrl) {
        return;
      }

      final captchaId =
          (data['captcha_id'] ?? '').toString();

      final challenge =
          (data['challenge'] ?? '').toString();

      if (captchaId.isEmpty || challenge.isEmpty) {
        throw Exception(
          'Invalid CAPTCHA response from server.',
        );
      }

      setState(() {
        _captchaId = captchaId;
        _captchaChallenge = challenge;

        _captchaController.clear();
      });
    } catch (e) {
      if (!mounted ||
          requestId != _captchaRequestId) {
        return;
      }

      setState(() {
        _loginError = 'Failed to load CAPTCHA: $e';
      });
    } finally {
      if (mounted &&
          requestId == _captchaRequestId) {
        setState(() {
          _captchaLoading = false;
        });
      }
    }
  }

  // ========================================================
  // DYNAMIC SERVER SETTINGS
  // ========================================================

  Future<void> _openServerSettings() async {
    if (kIsWeb || _loading) return;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _ServerSettingsDialog(),
    );

    if (!mounted || saved != true) return;

    setState(() {
      _loginError = null;
      _passwordController.clear();
    });

    await _loadCaptcha();
  }

  // ========================================================
  // ROLE-BASED ACCESS CONTROL
  //
  // Customer     -> HomeScreen
  // Vendor Owner -> HomeScreen + My Listings
  // Venue Owner  -> HomeScreen + My Listings
  // Admin        -> AdminPanelScreen
  //
  // Role must come from the authenticated backend profile.
  // ========================================================

  Widget? _getAuthorizedDestination() {
    if (!AuthService.isLoggedIn ||
        !AuthService.isProfileVerified) {
      return null;
    }

    if (AuthService.isAdmin) {
      return const AdminPanelScreen();
    }

    if (AuthService.isCustomer ||
        AuthService.isVendorOwner ||
        AuthService.isVenueOwner) {
      return const HomeScreen();
    }

    return null;
  }

  // ========================================================
  // LOGIN AUTHENTICATION
  // ========================================================

  Future<void> _login() async {
    if (_lockoutRemaining > 0 ||
        _captchaLoading ||
        _loading) {
      return;
    }

    setState(() {
      _loginError = null;
    });

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    if (_captchaId.isEmpty) {
      setState(() {
        _loginError =
            'Please refresh the CAPTCHA first.';
      });

      return;
    }

    if (_captchaController.text.trim().isEmpty) {
      setState(() {
        _loginError =
            'Please enter the CAPTCHA code.';
      });

      return;
    }

    FocusScope.of(context).unfocus();

    final serverUrl = AuthService.baseUrl;

    setState(() {
      _loading = true;
    });

    try {
      // Authenticate using the existing backend.
      // AuthService loads the verified account profile.

      await _auth.login(
        email: _emailController.text.trim(),

        password: _passwordController.text,

        captchaId: _captchaId,

        captchaAnswer: _captchaController.text
            .trim()
            .toUpperCase(),
      );

      if (!mounted) return;

      // Prevent authentication using a changed server.

      if (AuthService.baseUrl != serverUrl) {
        await AuthService.logout();

        throw Exception(
          'Server connection changed. Please log in again.',
        );
      }

      // ====================================================
      // VERIFIED ROLE CHECK
      // ====================================================

      final destination = _getAuthorizedDestination();

      if (destination == null) {
        await AuthService.logout();

        if (!mounted) return;

        setState(() {
          _loginError =
              'Unable to verify your account permissions. '
              'Please log in again.';
        });

        await _loadCaptcha();

        return;
      }

      // Successful login.

      _lockoutTimer?.cancel();

      setState(() {
        _failedAttempts = 0;
        _lockoutRemaining = 0;
        _isIpLockout = false;
        _loginError = null;
      });

      _passwordController.clear();
      _captchaController.clear();

      debugPrint(
        'Login successful. '
        'Account type: ${AuthService.roleDisplayName}',
      );

      if (!mounted) return;

      // ====================================================
      // ROLE-BASED NAVIGATION
      // ====================================================

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => destination,
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      final msg = e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      final lowerMessage = msg.toLowerCase();

      final isNotRegistered =
          lowerMessage.contains('not registered') ||
          lowerMessage.contains('sign up');

      setState(() {
        if (!isNotRegistered) {
          _failedAttempts++;
        }

        _loginError = msg;
      });

      _handleLockoutFromMessage(msg);

      // CAPTCHA is refreshed after each failed login.

      await _loadCaptcha();
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ========================================================
  // NAVIGATION
  // ========================================================

  void _backToWelcome() {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    final navigator = Navigator.of(context);

    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const WelcomeScreen(),
        ),
        (route) => false,
      );
    }
  }

  Future<void> _openRegister() async {
    if (_loading || _lockoutRemaining > 0) return;

    FocusScope.of(context).unfocus();

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RegisterScreen(),
      ),
    );

    if (!mounted) return;

    await _loadCaptcha();
  }

  Future<void> _openForgotPassword() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ForgotPasswordScreen(),
      ),
    );

    if (!mounted) return;

    _passwordController.clear();

    await _loadCaptcha();
  }

  // ========================================================
  // INPUT FIELD DESIGN
  // ========================================================

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,

      hintStyle: const TextStyle(
        fontSize: 12,
        color: AppTheme.textMuted,
      ),

      labelStyle: const TextStyle(
        fontSize: 13,
        color: AppTheme.textMuted,
      ),

      filled: true,
      fillColor: AppTheme.surfaceSoft,
      isDense: true,

      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),

      prefixIcon: Icon(
        prefixIcon,
        size: 19,
        color: AppTheme.primary,
      ),

      suffixIcon: suffixIcon,

      border: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.border,
        ),
      ),

      enabledBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.border,
        ),
      ),

      focusedBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.primary,
          width: 1.6,
        ),
      ),

      errorBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.danger,
        ),
      ),

      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.danger,
          width: 1.5,
        ),
      ),
    );
  }

  // ========================================================
  // FULL-SCREEN EMERALD GRADIENT
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_loading,

      child: Scaffold(
        backgroundColor: AppTheme.primaryDark,
        resizeToAvoidBottomInset: true,

        body: Container(
          width: double.infinity,
          height: double.infinity,

          decoration: const BoxDecoration(
            gradient: AppTheme.primaryGradient,
          ),

          child: Stack(
            children: [
              Positioned(
                top: -180,
                right: -120,
                child: IgnorePointer(
                  child: _decorativeCircle(480),
                ),
              ),

              Positioned(
                bottom: -200,
                left: -150,
                child: IgnorePointer(
                  child: _decorativeCircle(440),
                ),
              ),

              Positioned(
                top: 100,
                left: -180,
                child: IgnorePointer(
                  child: _decorativeCircle(340),
                ),
              ),

              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide =
                        constraints.maxWidth >= 900;

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 1440,
                        ),

                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 48 : 18,
                            vertical: isWide ? 16 : 8,
                          ),

                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,

                            children: [
                              _buildBackButton(),

                              const SizedBox(height: 8),

                              Expanded(
                                child: LayoutBuilder(
                                  builder: (context, area) {
                                    final compact =
                                        area.maxHeight < 580;

                                    return SingleChildScrollView(
                                      physics:
                                          const ClampingScrollPhysics(),

                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,

                                      child: ConstrainedBox(
                                        constraints:
                                            BoxConstraints(
                                          minHeight:
                                              area.maxHeight,
                                        ),

                                        child: Center(
                                          child: _buildContent(
                                            isWide: isWide,

                                            compact: compact,

                                            availableHeight:
                                                area.maxHeight,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================================
  // DECORATIVE BACKGROUND CIRCLES
  // ========================================================

  Widget _decorativeCircle(double size) {
    return Container(
      width: size,
      height: size,

      decoration: BoxDecoration(
        shape: BoxShape.circle,

        color: Colors.white.withValues(
          alpha: 0.035,
        ),

        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.09,
          ),
        ),
      ),
    );
  }

  // ========================================================
  // BACK BUTTON
  // ========================================================

  Widget _buildBackButton() {
    return Align(
      alignment: Alignment.centerLeft,

      child: TextButton.icon(
        onPressed: _loading
            ? null
            : _backToWelcome,

        icon: const Icon(
          Icons.arrow_back_rounded,
          size: 20,
        ),

        label: const Text('Back to Home'),

        style: TextButton.styleFrom(
          foregroundColor: Colors.white,

          disabledForegroundColor: Colors.white38,

          backgroundColor:
              Colors.white.withValues(alpha: 0.07),

          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),

          minimumSize: const Size(0, 44),

          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.mediumRadius,
          ),

          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ========================================================
  // RESPONSIVE DESKTOP AND MOBILE CONTENT
  // ========================================================

  Widget _buildContent({
    required bool isWide,
    required bool compact,
    required double availableHeight,
  }) {
    if (isWide) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 32,
          vertical: 12,
        ),

        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.center,

          children: [
            Expanded(
              flex: 6,

              child: _buildDesktopHero(
                compact: compact,
              ),
            ),

            const SizedBox(width: 40),

            Expanded(
              flex: 5,

              child: Center(
                child: _buildLoginCard(
                  isMobile: false,
                  compact: compact,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 460,
      ),

      child: Column(
        mainAxisSize: MainAxisSize.min,

        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          if (availableHeight >= 680) ...[
            _buildMobileHero(),

            const SizedBox(height: 20),
          ],

          _buildLoginCard(
            isMobile: true,
            compact: compact,
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // ========================================================
  // ORIGINAL DESKTOP HERO
  // ========================================================

  Widget _buildDesktopHero({
    required bool compact,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 6,
      ),

      child: Column(
        mainAxisSize: MainAxisSize.min,

        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.09,
              ),

              borderRadius: AppTheme.pillRadius,

              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.14,
                ),
              ),
            ),

            child: const Text(
              'YOUR NEXT EVENT AWAITS',

              style: TextStyle(
                color: Color(0xFFF1D3A6),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),

          SizedBox(
            height: compact ? 16 : 24,
          ),

          Text.rich(
            const TextSpan(
              children: [
                TextSpan(
                  text: 'Discover.\nConnect.\n',
                ),

                TextSpan(
                  text: 'Celebrate.',

                  style: TextStyle(
                    color: Color(0xFFB5E7D7),
                  ),
                ),
              ],
            ),

            style: TextStyle(
              fontSize: compact ? 42 : 58,
              fontWeight: FontWeight.w800,
              height: 1.08,
              letterSpacing: -1.8,
              color: Colors.white,
            ),
          ),

          SizedBox(
            height: compact ? 14 : 20,
          ),

          Text(
            'Discover remarkable venues, connect '
            'with local businesses, and make more '
            'informed decisions with AI-powered '
            'customer insights.',

            style: TextStyle(
              color: const Color(0xFFD4EAE4),
              fontSize: compact ? 14 : 16,
              height: 1.55,
            ),
          ),

          SizedBox(
            height: compact ? 18 : 28,
          ),

          _buildHeroFeature(
            Icons.location_on_outlined,
            'Explore Caraga',
            'Find venues and vendors on the map.',
          ),

          const SizedBox(height: 12),

          _buildHeroFeature(
            Icons.storefront_outlined,
            'Support local businesses',
            'Discover local event services.',
          ),

          const SizedBox(height: 12),

          _buildHeroFeature(
            Icons.auto_awesome_rounded,
            'AI sentiment insights',
            'Understand customer experiences.',
          ),
        ],
      ),
    );
  }

  // ========================================================
  // HERO FEATURE ROW
  // ========================================================

  Widget _buildHeroFeature(
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,

          decoration: BoxDecoration(
            color: Colors.white.withValues(
              alpha: 0.09,
            ),

            borderRadius: AppTheme.smallRadius,

            border: Border.all(
              color: Colors.white.withValues(
                alpha: 0.12,
              ),
            ),
          ),

          child: Icon(
            icon,
            color: AppTheme.gold,
            size: 21,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                title,

                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 3),

              Text(
                subtitle,

                style: const TextStyle(
                  color: Color(0xFFB8D8D0),
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ========================================================
  // MOBILE HERO
  // ========================================================

  Widget _buildMobileHero() {
    return const Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Text(
            'YOUR NEXT EVENT AWAITS',

            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),

          SizedBox(height: 8),

          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Discover. Connect. ',
                ),

                TextSpan(
                  text: 'Celebrate.',

                  style: TextStyle(
                    color: Color(0xFFB5E7D7),
                  ),
                ),
              ],
            ),

            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
              height: 1.15,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Explore venues and local businesses '
            'across Caraga.',

            style: TextStyle(
              color: Color(0xFFD4EAE4),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // PREMIUM LOGIN CARD
  // ========================================================

  Widget _buildLoginCard({
    required bool isMobile,
    required bool compact,
  }) {
    final isLocked = _lockoutRemaining > 0;

    final spacing = compact ? 9.0 : 12.0;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 450,
      ),

      child: Container(
        width: double.infinity,

        padding: EdgeInsets.all(
          isMobile ? 20 : (compact ? 20 : 28),
        ),

        decoration: BoxDecoration(
          color: AppTheme.surface,

          borderRadius: BorderRadius.circular(26),

          border: Border.all(
            color: AppTheme.borderLight,
          ),

          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 36,
              offset: Offset(0, 16),
            ),
          ],
        ),

        child: AbsorbPointer(
          absorbing: _loading,

          child: Form(
            key: _formKey,

            child: Column(
              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment:
                  CrossAxisAlignment.stretch,

              children: [
                _buildLoginCardHeader(),

                SizedBox(height: spacing + 4),

                // EMAIL ADDRESS

                TextFormField(
                  controller: _emailController,

                  keyboardType:
                      TextInputType.emailAddress,

                  textInputAction:
                      TextInputAction.next,

                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textDark,
                  ),

                  onChanged: (_) {
                    if (_loginError != null &&
                        !isLocked) {
                      setState(() {
                        _loginError = null;
                      });
                    }
                  },

                  decoration: _inputDecoration(
                    label: 'Email address',

                    hint: 'Enter your email',

                    prefixIcon:
                        Icons.alternate_email_rounded,
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Please enter your email';
                    }

                    if (!value.contains('@')) {
                      return 'Enter a valid email';
                    }

                    return null;
                  },
                ),

                SizedBox(height: spacing),

                // PASSWORD FIELD

                TextFormField(
                  controller: _passwordController,

                  obscureText: _obscure,

                  textInputAction:
                      TextInputAction.next,

                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textDark,
                  ),

                  onChanged: (_) {
                    if (_loginError != null &&
                        !isLocked) {
                      setState(() {
                        _loginError = null;
                      });
                    }
                  },

                  decoration: _inputDecoration(
                    label: 'Password',

                    hint: 'Enter your password',

                    prefixIcon:
                        Icons.lock_outline_rounded,

                    suffixIcon: IconButton(
                      tooltip: _obscure
                          ? 'Show password'
                          : 'Hide password',

                      icon: Icon(
                        _obscure
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,

                        size: 19,

                        color: AppTheme.textMuted,
                      ),

                      onPressed: () {
                        setState(() {
                          _obscure = !_obscure;
                        });
                      },
                    ),
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.isEmpty) {
                      return 'Please enter your password';
                    }

                    return null;
                  },
                ),

                // ORIGINAL FORGOT PASSWORD CONDITION

                if (_failedAttempts >= 2)
                  Align(
                    alignment: Alignment.centerRight,

                    child: TextButton(
                      onPressed: _openForgotPassword,

                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 30),

                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),

                        tapTargetSize:
                            MaterialTapTargetSize
                                .shrinkWrap,
                      ),

                      child: const Text(
                        'Forgot Password?',

                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ),

                // LOGIN ERROR AND LOCKOUT MESSAGE

                if (_loginError != null ||
                    isLocked) ...[
                  SizedBox(height: spacing),

                  _buildErrorMessage(isLocked),
                ],

                SizedBox(height: spacing + 2),

                // CAPTCHA SECURITY

                _buildCaptchaSection(),

                const SizedBox(height: 4),

                // REMEMBER DEVICE

                _buildRememberDevice(),

                const SizedBox(height: 6),

                // LOGIN BUTTON

                _buildLoginButton(isLocked),

                SizedBox(height: spacing),

                const Divider(),

                const SizedBox(height: 8),

                // REGISTRATION LINK

                Wrap(
                  alignment: WrapAlignment.center,

                  crossAxisAlignment:
                      WrapCrossAlignment.center,

                  spacing: 5,
                  runSpacing: 4,

                  children: [
                    const Text(
                      "Don't have an account?",

                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),

                    GestureDetector(
                      onTap: _lockoutRemaining > 0 ? null : _openRegister,

                      child: const Text(
                        'Create an account',

                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                _buildSecurityNote(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ========================================================
  // LOGIN CARD HEADER
  // ========================================================

  Widget _buildLoginCardHeader() {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.center,

      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                'WELCOME BACK',

                style: TextStyle(
                  color: AppTheme.accent,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Sign in',

                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                  color: AppTheme.textDark,
                  height: 1.1,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Continue your journey.',

                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),

        // MOBILE SERVER CONNECTION SETTINGS

        if (!kIsWeb)
          Material(
            color: AppTheme.primaryLight,

            borderRadius: AppTheme.smallRadius,

            child: IconButton(
              tooltip: 'Server Connection Settings',

              onPressed: _loading
                  ? null
                  : _openServerSettings,

              icon: const Icon(
                Icons.settings_outlined,
                color: AppTheme.primary,
                size: 20,
              ),
            ),
          ),
      ],
    );
  }

  // ========================================================
  // ERROR AND LOCKOUT MESSAGE
  // ========================================================

  Widget _buildErrorMessage(bool isLocked) {
    return AnimatedContainer(
      duration: const Duration(
        milliseconds: 200,
      ),

      padding: const EdgeInsets.all(10),

      decoration: BoxDecoration(
        color: AppTheme.dangerLight,

        borderRadius: AppTheme.smallRadius,

        border: Border.all(
          color: const Color(0xFFF3C5C5),
        ),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(
            isLocked
                ? Icons.timer_outlined
                : Icons.error_outline_rounded,

            size: 17,

            color: AppTheme.danger,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _displayedErrorText,

              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppTheme.danger,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // CAPTCHA WIDGET
  // ========================================================

  Widget _buildCaptchaSection() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        const Row(
          children: [
            Icon(
              Icons.shield_outlined,
              color: AppTheme.primary,
              size: 15,
            ),

            SizedBox(width: 5),

            Expanded(
              child: Text(
                'SECURITY VERIFICATION',

                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        CaptchaBox(
          controller: _captchaController,

          challenge: _captchaChallenge,

          isLoading: _captchaLoading,

          onRefresh: _loadCaptcha,
        ),
      ],
    );
  }

  // ========================================================
  // REMEMBER DEVICE
  //
  // Original UI preference retained.
  // Session persistence is managed by AuthService.
  // ========================================================

  Widget _buildRememberDevice() {
    return InkWell(
      onTap: () {
        setState(() {
          _rememberDevice = !_rememberDevice;
        });
      },

      borderRadius: AppTheme.smallRadius,

      child: Row(
        children: [
          SizedBox(
            width: 36,
            height: 36,

            child: Checkbox(
              value: _rememberDevice,

              activeColor: AppTheme.primary,

              materialTapTargetSize:
                  MaterialTapTargetSize.shrinkWrap,

              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(5),
              ),

              onChanged: (value) {
                setState(() {
                  _rememberDevice = value ?? true;
                });
              },
            ),
          ),

          const SizedBox(width: 3),

          const Expanded(
            child: Text(
              'Remember this device',

              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textBody,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // LOGIN BUTTON
  // ========================================================

  Widget _buildLoginButton(bool isLocked) {
    final isDisabled =
        _loading ||
        isLocked ||
        _captchaLoading ||
        _captchaId.isEmpty;

    return SizedBox(
      height: 48,

      child: ElevatedButton(
        onPressed: isDisabled
            ? null
            : _login,

        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primary,

          foregroundColor: Colors.white,

          disabledBackgroundColor:
              AppTheme.surfaceContainer,

          disabledForegroundColor:
              AppTheme.textMuted,

          elevation: 0,

          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),

          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.mediumRadius,
          ),
        ),

        child: _loading
            ? const SizedBox(
                height: 20,
                width: 20,

                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.primary,
                ),
              )
            : isLocked
                ? Text(
                    'Try again in '
                    '${_formatRemainingTime(_lockoutRemaining)}',

                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : const Row(
                    mainAxisAlignment:
                        MainAxisAlignment.center,

                    children: [
                      Text(
                        'Sign in',

                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      SizedBox(width: 8),

                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                      ),
                    ],
                  ),
      ),
    );
  }

  // ========================================================
  // SECURITY NOTE
  // ========================================================

  Widget _buildSecurityNote() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 7,
      ),

      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,

        borderRadius: AppTheme.smallRadius,
      ),

      child: const Row(
        mainAxisAlignment:
            MainAxisAlignment.center,

        children: [
          Icon(
            Icons.shield_outlined,
            size: 13,
            color: AppTheme.primary,
          ),

          SizedBox(width: 5),

          Flexible(
            child: Text(
              'CAPTCHA-protected sign-in',

              textAlign: TextAlign.center,

              style: TextStyle(
                fontSize: 10,
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SERVER CONNECTION SETTINGS DIALOG
// ============================================================

class _ServerSettingsDialog extends StatefulWidget {
  const _ServerSettingsDialog();

  @override
  State<_ServerSettingsDialog> createState() =>
      _ServerSettingsDialogState();
}

class _ServerSettingsDialogState
    extends State<_ServerSettingsDialog> {
  final _ipController = TextEditingController(
    text: AuthService.serverIp,
  );

  final _portController = TextEditingController(
    text: AuthService.serverPort.toString(),
  );

  bool _busy = false;
  bool _success = false;

  String? _message;

  @override
  void dispose() {
    _ipController.dispose();

    _portController.dispose();

    super.dispose();
  }

  void _clearMessage(String _) {
    if (_message != null) {
      setState(() {
        _message = null;
      });
    }
  }

  // ========================================================
  // VALIDATE SERVER IP ADDRESS
  // ========================================================

  bool _isValidIpv4(String value) {
    final parts = value.split('.');

    if (parts.length != 4) {
      return false;
    }

    for (final part in parts) {
      if (!RegExp(r'^\d{1,3}$').hasMatch(part)) {
        return false;
      }

      final number = int.tryParse(part);

      if (number == null ||
          number < 0 ||
          number > 255) {
        return false;
      }
    }

    return true;
  }

  // ========================================================
  // TEST AND SAVE SERVER CONNECTION
  // ========================================================

  Future<void> _connect({
    required bool save,
  }) async {
    if (_busy) return;

    final ip = _ipController.text.trim();

    final port = int.tryParse(
      _portController.text.trim(),
    );

    if (!_isValidIpv4(ip)) {
      setState(() {
        _success = false;

        _message =
            'Enter a valid laptop IPv4 address.';
      });

      return;
    }

    if (port == null ||
        port < 1 ||
        port > 65535) {
      setState(() {
        _success = false;

        _message = 'Enter a valid port number.';
      });

      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      if (save) {
        await AuthService.saveServerSettings(
          ip: ip,
          port: port,
        );

        if (!mounted) return;

        setState(() {
          _busy = false;
        });

        Navigator.of(context).pop(true);
      } else {
        final connected =
            await AuthService.testServerConnection(
          ip: ip,
          port: port,
        );

        if (!mounted) return;

        setState(() {
          _success = connected;

          _message = connected
              ? 'Connection successful.'
              : 'Cannot connect. Check the IP, '
                  'Wi-Fi and backend.';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _success = false;

        _message = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    } finally {
      if (mounted && _busy) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ========================================================
  // SERVER CONNECTION SETTINGS UI
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,

      child: AlertDialog(
        backgroundColor: AppTheme.surface,

        scrollable: true,

        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.extraLargeRadius,
        ),

        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),

              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,

                borderRadius: AppTheme.smallRadius,
              ),

              child: const Icon(
                Icons.dns_outlined,

                color: AppTheme.primary,

                size: 21,
              ),
            ),

            const SizedBox(width: 10),

            const Expanded(
              child: Text(
                'Server Connection',

                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textDark,
                ),
              ),
            ),
          ],
        ),

        content: SizedBox(
          width: 340,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              const Text(
                'Enter your laptop IPv4 address. '
                'Use only your trusted server.',

                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 16),

              // SERVER IP ADDRESS

              TextField(
                controller: _ipController,

                enabled: !_busy,

                onChanged: _clearMessage,

                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),

                decoration: const InputDecoration(
                  labelText: 'Laptop IP address',

                  hintText: '192.168.1.31',

                  prefixIcon: Icon(
                    Icons.computer_outlined,
                    color: AppTheme.primary,
                  ),

                  isDense: true,
                ),
              ),

              const SizedBox(height: 12),

              // SERVER PORT NUMBER

              TextField(
                controller: _portController,

                enabled: !_busy,

                onChanged: _clearMessage,

                keyboardType: TextInputType.number,

                decoration: const InputDecoration(
                  labelText: 'Port',

                  prefixIcon: Icon(
                    Icons.settings_ethernet_rounded,
                    color: AppTheme.primary,
                  ),

                  isDense: true,
                ),
              ),

              // LOADING STATE

              if (_busy) ...[
                const SizedBox(height: 14),

                const LinearProgressIndicator(
                  color: AppTheme.primary,
                ),

                const SizedBox(height: 8),

                const Text(
                  'Checking server connection...',

                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],

              // CONNECTION RESULT

              if (_message != null) ...[
                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.all(10),

                  decoration: BoxDecoration(
                    color: _success
                        ? AppTheme.successLight
                        : AppTheme.dangerLight,

                    borderRadius: AppTheme.smallRadius,
                  ),

                  child: Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Icon(
                        _success
                            ? Icons.check_circle_outline
                            : Icons.error_outline,

                        size: 18,

                        color: _success
                            ? AppTheme.success
                            : AppTheme.danger,
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: Text(
                          _message!,

                          style: TextStyle(
                            fontSize: 12,

                            height: 1.4,

                            fontWeight: FontWeight.w500,

                            color: _success
                                ? AppTheme.success
                                : AppTheme.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // SERVER SETTINGS ACTIONS

        actions: [
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    Navigator.of(context).pop(false);
                  },

            child: const Text('Cancel'),
          ),

          TextButton(
            onPressed: _busy
                ? null
                : () {
                    _connect(save: false);
                  },

            child: const Text('Test'),
          ),

          FilledButton(
            onPressed: _busy
                ? null
                : () {
                    _connect(save: true);
                  },

            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
            ),

            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}