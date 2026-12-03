import 'dart:async';

import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/auth/login_screen.dart';
import 'package:venue_vendor_finder/widgets/captcha_box.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;
  final String fullName;
  final String password;
  final List<Map<String, String>> securityQuestions;

  // NEW: Selected account role.
  final String role;

  const OtpVerificationScreen({
    super.key,
    required this.email,
    required this.fullName,
    required this.password,
    required this.securityQuestions,
    this.role = AuthService.roleCustomer,
  });

  @override
  State<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState
    extends State<OtpVerificationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _otpController = TextEditingController();
  final _captchaController = TextEditingController();

  final _authService = AuthService();

  bool _isLoading = false;
  bool _isResending = false;

  Timer? _resendTimer;
  int _resendRemaining = 60;

  void _startResendCooldown() {
    _resendTimer?.cancel();

    final until = DateTime.now().add(
      const Duration(seconds: 60),
    );

    setState(() => _resendRemaining = 60);

    _resendTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        final ms = until.difference(
          DateTime.now(),
        ).inMilliseconds;

        final remaining =
            ms > 0 ? (ms + 999) ~/ 1000 : 0;

        setState(() {
          _resendRemaining = remaining;
        });

        if (remaining == 0) {
          timer.cancel();
        }
      },
    );
  }

  bool _loadingCaptcha = false;

  String? _errorMessage;

  String _captchaId = '';
  String _captchaChallenge = '';

  // ==========================================
  // ACCOUNT TYPE LABEL
  // ==========================================

  String get _accountTypeLabel {
    switch (widget.role) {
      case AuthService.roleCustomer:
        return 'Customer';

      case AuthService.roleVendorOwner:
        return 'Vendor Owner';

      case AuthService.roleVenueOwner:
        return 'Venue Owner';

      default:
        return 'Invalid account type';
    }
  }

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();
    _startResendCooldown();
    _loadCaptcha();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _otpController.dispose();
    _captchaController.dispose();

    super.dispose();
  }

  // ==========================================
  // LOAD CAPTCHA
  // ==========================================

  Future<void> _loadCaptcha() async {
    if (_loadingCaptcha) return;

    setState(() {
      _loadingCaptcha = true;
      _captchaId = '';
      _captchaChallenge = '';
      _captchaController.clear();
    });

    try {
      final data = await _authService.fetchCaptcha();

      if (!mounted) return;

      setState(() {
        _captchaId =
            (data['captcha_id'] ?? '').toString();

        _captchaChallenge = (
          data['code'] ??
          data['captcha_text'] ??
          data['challenge'] ??
          ''
        ).toString();

        _captchaController.clear();
        _loadingCaptcha = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadingCaptcha = false;

        _errorMessage = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    }
  }

  // ==========================================
  // VERIFY OTP AND REGISTER
  // ==========================================

  Future<void> _verifyOtp() async {
    if (_isLoading ||
        _isResending ||
        _loadingCaptcha) {
      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    // Check valid public registration role.

    if (!AuthService.publicRoles.contains(widget.role)) {
      setState(() {
        _errorMessage =
            'Invalid account type. Please return to registration.';
      });

      return;
    }

    if (_captchaId.isEmpty) {
      setState(() {
        _errorMessage =
            'Please refresh the CAPTCHA first.';
      });

      return;
    }

    if (_captchaController.text.trim().isEmpty) {
      setState(() {
        _errorMessage = 'Please enter the CAPTCHA code.';
      });

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _authService.verifyOtpAndRegister(
        email: widget.email,

        otp: _otpController.text.trim(),

        fullName: widget.fullName,

        password: widget.password,

        securityQuestions: widget.securityQuestions,

        captchaId: _captchaId,

        captchaAnswer:
            _captchaController.text.trim().toUpperCase(),

        // ====================================
        // NEW RBAC IMPLEMENTATION
        // Send selected role to the backend.
        // ====================================

        role: widget.role,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account verified! You can now log in.',
          ),
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });

      // CAPTCHA is single-use.
      // Generate a new challenge after failed verification.

      await _loadCaptcha();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // RESEND OTP
  // ==========================================

  Future<void> _resendOtp() async {
    if (_isLoading || _isResending || _resendRemaining > 0) return;

    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    try {
      await _authService.sendOtp(widget.email);

      if (!mounted) return;
      _otpController.clear();
      _startResendCooldown();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A new OTP has been sent to your email.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    final isWide = width >= 900;

    return PopScope(
      canPop: !_isLoading && !_isResending,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF062823),
                Color(0xFF0A3A33),
                Color(0xFF041B18),
              ],
            ),
          ),
          child: SafeArea(
            child: isWide
                ? _buildWebLayout()
                : _buildMobileLayout(),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // TOP BRAND AND BACK BUTTON
  // ==========================================

  Widget _buildTopBrand({
    bool isMobile = false,
  }) {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Wrap(
            crossAxisAlignment:
                WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(
                      isMobile ? 7 : 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F4C43),
                      borderRadius:
                          BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(
                          0xFF2DD4BF,
                        ).withValues(
                          alpha: 0.35,
                        ),
                      ),
                    ),
                    child: Icon(
                      Icons.location_on_rounded,
                      color: const Color(0xFF2DD4BF),
                      size: isMobile ? 19 : 21,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Venue Vendor ',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize:
                                  isMobile ? 17 : 19,
                              fontWeight:
                                  FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: 'Finder',
                            style: TextStyle(
                              color: const Color(
                                0xFF2DD4BF,
                              ),
                              fontSize:
                                  isMobile ? 17 : 19,
                              fontWeight:
                                  FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: 0.08,
                  ),
                  borderRadius:
                      BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: 0.18,
                    ),
                  ),
                ),
                child: Text(
                  'CARAGA REGION',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: isMobile ? 10.5 : 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: _isLoading || _isResending
              ? null
              : () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            backgroundColor: Colors.white.withValues(
              alpha: 0.08,
            ),
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(12),
              side: BorderSide(
                color: Colors.white.withValues(
                  alpha: 0.15,
                ),
              ),
            ),
          ),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 15,
          ),
          label: const Text(
            'Back',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // HERO TEXT
  // ==========================================

  Widget _buildHeroText({
    required bool isMobile,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: isMobile ? 32 : 52,
              fontWeight: FontWeight.w800,
              height: 1.13,
              letterSpacing: -0.5,
              color: Colors.white,
            ),
            children: const [
              TextSpan(
                text: 'One final step\n'
                    'to activate your\n',
              ),
              TextSpan(
                text: 'Caraga account.',
                style: TextStyle(
                  color: Color(0xFF2DD4BF),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: isMobile ? 14 : 22,
        ),
        Text(
          'We sent a 6-digit verification passcode '
          'to your email address. Enter the code '
          'below to complete your registration and '
          'unlock access to local venues, vendors '
          'and AI sentiment insights.',
          style: TextStyle(
            fontSize: isMobile ? 14.5 : 17.5,
            height: 1.6,
            color: Colors.white.withValues(
              alpha: 0.78,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // WEB LAYOUT
  // ==========================================

  Widget _buildWebLayout() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 64,
            vertical: 28,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 56
                  ? constraints.maxHeight - 56
                  : 0,
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
              children: [
                _buildTopBrand(
                  isMobile: false,
                ),
                const SizedBox(height: 24),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 1280,
                    ),
                    child: Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      crossAxisAlignment:
                          CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Padding(
                            padding:
                                const EdgeInsets.only(
                              right: 64,
                            ),
                            child: _buildHeroText(
                              isMobile: false,
                            ),
                          ),
                        ),
                        Flexible(
                          flex: 5,
                          child: _buildOtpCard(
                            isMobile: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // MOBILE LAYOUT
  // ==========================================

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 20,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 460,
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              _buildTopBrand(
                isMobile: true,
              ),
              const SizedBox(height: 24),
              _buildHeroText(
                isMobile: true,
              ),
              const SizedBox(height: 26),
              _buildOtpCard(
                isMobile: true,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // OTP VERIFICATION CARD
  // ==========================================

  Widget _buildOtpCard({
    required bool isMobile,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 450,
      ),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 24 : 32,
          vertical: isMobile ? 26 : 30,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: 0.28,
              ),
              blurRadius: 32,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: AbsorbPointer(
          absorbing: _isLoading || _isResending,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE6F4F1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      size: 26,
                      color: Color(0xFF0B6B5F),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Verify Your Email',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF062823),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Enter the 6-digit code sent to ${widget.email}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: Colors.grey.shade600,
                  ),
                ),

                // ==============================
                // DISPLAY SELECTED ACCOUNT TYPE
                // ==============================

                const SizedBox(height: 10),

                Text(
                  'Account type: $_accountTypeLabel',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 20),

                // ==============================
                // ERROR MESSAGE
                // ==============================

                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius:
                          BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.red.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: Colors.red.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: Colors.red.shade800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // ==============================
                // SIX-DIGIT OTP INPUT
                // ==============================

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F8F6),
                    borderRadius:
                        BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(
                        0xFF0B6B5F,
                      ).withValues(
                        alpha: 0.2,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '6-DIGIT OTP CODE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0B6B5F),
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _otpController,
                        keyboardType:
                            TextInputType.number,
                        enabled: !_isLoading &&
                            !_isResending,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          letterSpacing: 8,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF062823),
                        ),
                        decoration: InputDecoration(
                          hintText: '••••••',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            letterSpacing: 8,
                          ),
                          counterText: '',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding:
                              const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                          enabledBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: Colors.grey.shade300,
                            ),
                          ),
                          focusedBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFF0B6B5F),
                              width: 1.5,
                            ),
                          ),
                          errorBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: Colors.red.shade400,
                            ),
                          ),
                          focusedErrorBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: Colors.red.shade600,
                              width: 1.5,
                            ),
                          ),
                        ),
                        validator: (val) {
                          final otp = (val ?? '').trim();

                          if (!RegExp(
                            r'^\d{6}$',
                          ).hasMatch(otp)) {
                            return 'Please enter the 6-digit verification code';
                          }

                          return null;
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ==============================
                // CAPTCHA
                // ==============================

                CaptchaBox(
                  controller: _captchaController,
                  challenge: _captchaChallenge,
                  isLoading: _loadingCaptcha,
                  onRefresh: _loadCaptcha,
                ),

                const SizedBox(height: 20),

                // ==============================
                // VERIFY AND REGISTER BUTTON
                // ==============================

                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ||
                            _isResending ||
                            _loadingCaptcha
                        ? null
                        : _verifyOtp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment:
                                MainAxisAlignment.center,
                            children: [
                              Text(
                                'Verify & Register',
                                style: TextStyle(
                                  fontWeight:
                                      FontWeight.w600,
                                  fontSize: 15.5,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(
                                Icons
                                    .check_circle_outline_rounded,
                                size: 19,
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 12),

                // ==============================
                // RESEND OTP
                // ==============================

                InkWell(
                  onTap: _isResending || _isLoading || _resendRemaining > 0
                      ? null
                      : _resendOtp,
                  borderRadius:
                      BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(
                      vertical: 10,
                    ),
                    child: Text(
                      _isResending
                          ? 'Resending...'
                          : _resendRemaining > 0
                              ? 'Resend OTP in ${_resendRemaining}s'
                              : 'Resend OTP',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}