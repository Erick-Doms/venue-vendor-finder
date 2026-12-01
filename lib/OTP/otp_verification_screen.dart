import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/auth/login_screen.dart';
import 'package:venue_vendor_finder/widgets/captcha_box.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;
  final String fullName;
  final String password;
  final List<Map<String, String>> securityQuestions;

  const OtpVerificationScreen({
    super.key,
    required this.email,
    required this.fullName,
    required this.password,
    required this.securityQuestions,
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
  bool _loadingCaptcha = false;

  String? _errorMessage;

  String _captchaId = '';
  String _captchaChallenge = '';

  bool get _busy => _isLoading || _isResending;

  // ==========================================================
  // INITIALIZATION
  // ==========================================================

  @override
  void initState() {
    super.initState();
    _loadCaptcha();
  }

  @override
  void dispose() {
    _otpController.dispose();
    _captchaController.dispose();

    super.dispose();
  }

  // ==========================================================
  // CAPTCHA SECURITY
  // ==========================================================

  Future<void> _loadCaptcha() async {
    if (!mounted || _loadingCaptcha) return;

    setState(() {
      _loadingCaptcha = true;

      // Clear the previous CAPTCHA before refreshing.
      _captchaId = '';
      _captchaChallenge = '';
      _captchaController.clear();
    });

    try {
      final data = await _authService
          .fetchCaptcha()
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      setState(() {
        _captchaId =
            (data['captcha_id'] ?? '').toString();

        _captchaChallenge =
            (data['code'] ??
                    data['captcha_text'] ??
                    data['challenge'] ??
                    '')
                .toString();

        _captchaController.clear();
      });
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
          _loadingCaptcha = false;
        });
      }
    }
  }

  // ==========================================================
  // ORIGINAL OTP VERIFICATION AND ACCOUNT REGISTRATION
  // ==========================================================

  Future<void> _verifyOtp() async {
    if (_busy || _loadingCaptcha) return;

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    if (_captchaId.isEmpty ||
        _captchaChallenge.isEmpty) {
      setState(() {
        _errorMessage =
            'Please refresh the CAPTCHA first.';
      });

      return;
    }

    if (_captchaController.text.trim().isEmpty) {
      setState(() {
        _errorMessage =
            'Please enter the CAPTCHA answer.';
      });

      return;
    }

    FocusScope.of(context).unfocus();

    final otp = _otpController.text.trim();

    final captchaId = _captchaId;

    final captchaAnswer = _captchaController.text
        .trim()
        .toUpperCase();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Original backend registration function.
      await _authService.verifyOtpAndRegister(
        email: widget.email,
        otp: otp,
        fullName: widget.fullName,
        password: widget.password,
        securityQuestions: widget.securityQuestions,
        captchaId: captchaId,
        captchaAnswer: captchaAnswer,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account verified! You can now log in.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );

      // Successful verification returns to Login.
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

      // Refresh CAPTCHA after failed verification.
      await _loadCaptcha();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================================
  // ORIGINAL RESEND OTP FUNCTION
  // ==========================================================

  Future<void> _resendOtp() async {
    if (_busy || _loadingCaptcha) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    try {
      await _authService.sendOtp(widget.email);

      if (!mounted) return;

      // Clear the old OTP after a successful resend.
      _otpController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A new OTP has been sent to your email.',
          ),

          behavior: SnackBarBehavior.floating,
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

  // ==========================================================
  // BACK TO REGISTRATION
  // ==========================================================

  void _goBack() {
    if (_busy) return;

    FocusScope.of(context).unfocus();

    Navigator.of(context).maybePop();
  }

  // ==========================================================
  // FULL-SCREEN EMERALD BACKGROUND
  // NO COMPANY LOGO
  // NO OUTER MINT BACKGROUND
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,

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
                            horizontal: isWide ? 48 : 16,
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

  // ==========================================================
  // DECORATIVE BACKGROUND CIRCLES
  // ==========================================================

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

  // ==========================================================
  // BACK BUTTON
  // ==========================================================

  Widget _buildBackButton() {
    return Align(
      alignment: Alignment.centerLeft,

      child: TextButton.icon(
        onPressed: _busy ? null : _goBack,

        icon: const Icon(
          Icons.arrow_back_rounded,
          size: 20,
        ),

        label: const Text(
          'Back to Registration',
        ),

        style: TextButton.styleFrom(
          foregroundColor: Colors.white,

          disabledForegroundColor: Colors.white38,

          backgroundColor:
              Colors.white.withValues(alpha: 0.07),

          minimumSize: const Size(0, 44),

          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),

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

  // ==========================================================
  // RESPONSIVE WEB AND MOBILE CONTENT
  // ==========================================================

  Widget _buildContent({
    required bool isWide,
    required bool compact,
  }) {
    if (isWide) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 32,
          vertical: 10,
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
                child: _buildOtpCard(
                  isMobile: false,
                  compact: compact,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // On mobile, prioritize the verification form.
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 10,
      ),

      child: _buildOtpCard(
        isMobile: true,
        compact: compact,
      ),
    );
  }

  // ==========================================================
  // PREMIUM DESKTOP HERO
  // ==========================================================

  Widget _buildDesktopHero({
    required bool compact,
  }) {
    return Column(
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
            "YOU'RE ALMOST THERE",

            style: TextStyle(
              color: Color(0xFFF1D3A6),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),

        SizedBox(height: compact ? 18 : 26),

        Text.rich(
          const TextSpan(
            children: [
              TextSpan(
                text: 'One final step.\n',
              ),

              TextSpan(
                text: 'A new beginning.',

                style: TextStyle(
                  color: Color(0xFFB5E7D7),
                ),
              ),
            ],
          ),

          style: TextStyle(
            fontSize: compact ? 40 : 54,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.6,
            height: 1.12,
            color: Colors.white,
          ),
        ),

        SizedBox(height: compact ? 14 : 22),

        Text(
          'Verify your email address to complete '
          'your registration and start discovering '
          'remarkable venues, local businesses '
          'and customer insights across Caraga.',

          style: TextStyle(
            fontSize: compact ? 14 : 16,
            height: 1.6,
            color: const Color(0xFFD4EAE4),
          ),
        ),

        SizedBox(height: compact ? 20 : 30),

        _buildHeroFeature(
          Icons.mark_email_read_outlined,
          'Email verification',
          'Confirm access to your email address.',
        ),

        const SizedBox(height: 12),

        _buildHeroFeature(
          Icons.verified_user_outlined,
          'Account protection',
          'Complete your registration securely.',
        ),

        const SizedBox(height: 12),

        _buildHeroFeature(
          Icons.shield_outlined,
          'CAPTCHA verification',
          'Help prevent automated registrations.',
        ),
      ],
    );
  }

  Widget _buildHeroFeature(
    IconData icon,
    String title,
    String description,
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
                description,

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

  // ==========================================================
  // PREMIUM OTP VERIFICATION CARD
  // ==========================================================

  Widget _buildOtpCard({
    required bool isMobile,
    required bool compact,
  }) {
    final spacing = compact ? 10.0 : 14.0;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 450,
      ),

      child: Container(
        width: double.infinity,

        padding: EdgeInsets.all(
          isMobile
              ? 20
              : (compact ? 22 : 28),
        ),

        decoration: BoxDecoration(
          color: AppTheme.surface,

          borderRadius:
              BorderRadius.circular(26),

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

        child: Form(
          key: _formKey,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment:
                CrossAxisAlignment.stretch,

            children: [
              _buildCardHeader(),

              SizedBox(height: spacing),

              _buildEmailInformation(),

              SizedBox(height: spacing),

              if (_errorMessage != null) ...[
                _buildErrorMessage(),

                SizedBox(height: spacing),
              ],

              _buildOtpField(),

              SizedBox(height: spacing),

              _buildCaptchaSection(),

              SizedBox(height: spacing + 4),

              _buildVerifyButton(),

              SizedBox(height: spacing),

              const Divider(),

              const SizedBox(height: 8),

              _buildResendSection(),

              const SizedBox(height: 10),

              _buildSecurityNote(),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // CARD HEADER
  // ==========================================================

  Widget _buildCardHeader() {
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
                'FINAL STEP',

                style: TextStyle(
                  color: AppTheme.accent,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Verify your email.',

                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppTheme.textDark,
                  height: 1.15,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Complete your account registration.',

                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 10),

        Container(
          width: 48,
          height: 48,

          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,

            borderRadius:
                AppTheme.mediumRadius,
          ),

          child: const Icon(
            Icons.mark_email_read_outlined,
            color: AppTheme.primary,
            size: 25,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // EMAIL INFORMATION
  // ==========================================================

  Widget _buildEmailInformation() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,

        borderRadius: AppTheme.mediumRadius,

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Container(
            width: 34,
            height: 34,

            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,

              borderRadius:
                  AppTheme.smallRadius,
            ),

            child: const Icon(
              Icons.mail_outline_rounded,
              color: AppTheme.primary,
              size: 18,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                const Text(
                  'Verification code sent to:',

                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  widget.email,

                  softWrap: true,

                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Check your inbox or spam folder.',

                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppTheme.textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SIX-DIGIT OTP INPUT
  // ==========================================================

  Widget _buildOtpField() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppTheme.surfaceSoft,

        borderRadius: AppTheme.mediumRadius,

        border: Border.all(
          color: AppTheme.border,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          const Text(
            '6-DIGIT VERIFICATION CODE',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
              letterSpacing: 0.8,
            ),
          ),

          const SizedBox(height: 10),

          TextFormField(
            controller: _otpController,

            enabled: !_busy,

            keyboardType: TextInputType.number,

            textInputAction: TextInputAction.next,

            autofillHints: const [
              AutofillHints.oneTimeCode,
            ],

            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],

            maxLength: 6,

            textAlign: TextAlign.center,

            style: const TextStyle(
              fontSize: 24,
              letterSpacing: 7,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),

            decoration: const InputDecoration(
              hintText: '••••••',

              hintStyle: TextStyle(
                fontSize: 24,
                letterSpacing: 7,
                color: AppTheme.textMuted,
              ),

              counterText: '',

              filled: true,

              fillColor: AppTheme.surface,

              contentPadding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 13,
              ),

              border: OutlineInputBorder(
                borderRadius: AppTheme.mediumRadius,

                borderSide: BorderSide(
                  color: AppTheme.border,
                ),
              ),

              enabledBorder: OutlineInputBorder(
                borderRadius: AppTheme.mediumRadius,

                borderSide: BorderSide(
                  color: AppTheme.border,
                ),
              ),

              focusedBorder: OutlineInputBorder(
                borderRadius: AppTheme.mediumRadius,

                borderSide: BorderSide(
                  color: AppTheme.primary,
                  width: 1.6,
                ),
              ),

              errorBorder: OutlineInputBorder(
                borderRadius: AppTheme.mediumRadius,

                borderSide: BorderSide(
                  color: AppTheme.danger,
                ),
              ),

              focusedErrorBorder: OutlineInputBorder(
                borderRadius: AppTheme.mediumRadius,

                borderSide: BorderSide(
                  color: AppTheme.danger,
                  width: 1.5,
                ),
              ),
            ),

            validator: (value) {
              final otp = (value ?? '').trim();

              if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
                return 'Enter the 6-digit verification code';
              }

              return null;
            },
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // ORIGINAL CAPTCHA WIDGET
  // ==========================================================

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

        AbsorbPointer(
          absorbing: _busy,

          child: CaptchaBox(
            controller: _captchaController,
            challenge: _captchaChallenge,
            isLoading: _loadingCaptcha,

            onRefresh: () async {
              if (!_busy) {
                await _loadCaptcha();
              }
            },
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // VERIFY AND REGISTER BUTTON
  // ==========================================================

  Widget _buildVerifyButton() {
    final disabled =
        _busy ||
        _loadingCaptcha ||
        _captchaId.isEmpty ||
        _captchaChallenge.isEmpty;

    return SizedBox(
      height: 48,

      child: ElevatedButton(
        onPressed: disabled
            ? null
            : _verifyOtp,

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

        child: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,

                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.primary,
                ),
              )
            : const Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  Flexible(
                    child: Text(
                      'Verify & Register',

                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                  SizedBox(width: 8),

                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 19,
                  ),
                ],
              ),
      ),
    );
  }

  // ==========================================================
  // RESEND OTP SECTION
  // ==========================================================

  Widget _buildResendSection() {
    return Column(
      children: [
        const Text(
          "Didn't receive the code?",

          textAlign: TextAlign.center,

          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),

        TextButton.icon(
          onPressed: _busy || _loadingCaptcha
              ? null
              : _resendOtp,

          icon: _isResending
              ? const SizedBox(
                  width: 14,
                  height: 14,

                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primary,
                  ),
                )
              : const Icon(
                  Icons.refresh_rounded,
                  size: 17,
                ),

          label: Text(
            _isResending
                ? 'Resending...'
                : 'Resend OTP',
          ),

          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primary,

            minimumSize: const Size(0, 36),

            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),

            textStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // ERROR MESSAGE
  // ==========================================================

  Widget _buildErrorMessage() {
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
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppTheme.danger,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _errorMessage ?? '',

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

  // ==========================================================
  // SECURITY INFORMATION
  // ==========================================================

  Widget _buildSecurityNote() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 8,
      ),

      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,

        borderRadius:
            AppTheme.smallRadius,
      ),

      child: const Row(
        mainAxisAlignment:
            MainAxisAlignment.center,

        children: [
          Icon(
            Icons.shield_outlined,
            color: AppTheme.primary,
            size: 14,
          ),

          SizedBox(width: 6),

          Flexible(
            child: Text(
              'OTP and CAPTCHA-protected registration',

              textAlign: TextAlign.center,

              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}