import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/widgets/captcha_box.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends State<ForgotPasswordScreen> {
  final _auth = AuthService();

  // 0 = Email OTP
  // 1 = Security Questions
  int _mode = 0;

  // Shared controllers
  final _emailController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController =
      TextEditingController();

  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  String? _errorMessage;

  // OTP recovery:
  // 0 = Enter email
  // 1 = Verify OTP
  // 2 = Enter new password
  int _otpStep = 0;

  final _otpController = TextEditingController();

  // Security questions recovery
  bool _questionsLoaded = false;

  List<String> _userQuestions = [];

  final List<TextEditingController> _answerControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];

  // CAPTCHA
  final _captchaController = TextEditingController();

  String _captchaId = '';
  String _captchaChallenge = '';

  bool _captchaLoading = false;

  bool get _busy => _loading || _captchaLoading;

  bool get _isEmailLocked =>
      (_mode == 0 && _otpStep > 0) ||
      (_mode == 1 && _questionsLoaded);

  // ==========================================================
  // CLEAN UP RESOURCES
  // ==========================================================

  @override
  void dispose() {
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _otpController.dispose();
    _captchaController.dispose();

    for (final controller in _answerControllers) {
      controller.dispose();
    }

    super.dispose();
  }

  // ==========================================================
  // ORIGINAL PASSWORD COMPLEXITY REQUIREMENTS
  // ==========================================================

  bool get _hasMinLength =>
      _newPasswordController.text.length >= 8;

  bool get _hasUppercase =>
      RegExp(r'[A-Z]').hasMatch(
        _newPasswordController.text,
      );

  bool get _hasDigit =>
      RegExp(r'[0-9]').hasMatch(
        _newPasswordController.text,
      );

  bool get _hasSpecialChar =>
      RegExp(r'[^A-Za-z0-9\s]').hasMatch(
        _newPasswordController.text,
      );

  int get _passwordCriteriaCount =>
      (_hasMinLength ? 1 : 0) +
      (_hasUppercase ? 1 : 0) +
      (_hasDigit ? 1 : 0) +
      (_hasSpecialChar ? 1 : 0);

  String? _validateNewPassword(String pass) {
    if (pass.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(pass)) {
      return 'Password must include at least '
          '1 capital letter (A-Z).';
    }

    if (!RegExp(r'[0-9]').hasMatch(pass)) {
      return 'Password must include at least '
          '1 number (0-9).';
    }

    if (!RegExp(r'[^A-Za-z0-9\s]').hasMatch(pass)) {
      return 'Password must include at least '
          '1 special key (e.g. !@#\$%).';
    }

    return null;
  }

  bool _validatePasswords() {
    final newPass = _newPasswordController.text;
    final confirmPass = _confirmPasswordController.text;

    final passError = _validateNewPassword(newPass);

    if (passError != null) {
      _showError(passError);
      return false;
    }

    if (newPass != confirmPass) {
      _showError('Passwords do not match.');
      return false;
    }

    return true;
  }

  bool _validateEmail() {
    final email = _emailController.text.trim();

    if (email.isEmpty ||
        !email.contains('@') ||
        email.contains(' ')) {
      _showError('Please enter a valid email address.');
      return false;
    }

    return true;
  }

  // ==========================================================
  // ERROR AND NOTIFICATION HELPERS
  // ==========================================================

  void _showError(String message) {
    if (!mounted) return;

    setState(() {
      _errorMessage = message;
    });
  }

  void _clearError() {
    if (_errorMessage == null) return;

    setState(() {
      _errorMessage = null;
    });
  }

  void _showSuccess(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================================
  // RESET LOCAL RECOVERY STATE
  // Prevent old OTP or question answers from being reused
  // when changing email or recovery method.
  // ==========================================================

  void _resetRecoveryState() {
    _otpStep = 0;
    _questionsLoaded = false;
    _userQuestions = [];

    _otpController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
    _captchaController.clear();

    for (final controller in _answerControllers) {
      controller.clear();
    }

    _captchaId = '';
    _captchaChallenge = '';

    _obscureNew = true;
    _obscureConfirm = true;

    _errorMessage = null;
  }

  void _changeMode(int mode) {
    if (_busy || _mode == mode) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _resetRecoveryState();
      _mode = mode;
    });
  }

  void _changeEmail() {
    if (_busy) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _resetRecoveryState();
    });
  }

  // ==========================================================
  // ASYNCHRONOUS REQUEST HANDLING
  // Prevent duplicate recovery requests.
  // ==========================================================

  Future<void> _runRequest(
    Future<void> Function() action, {
    bool refreshCaptchaOnError = false,
  }) async {
    if (_busy) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      await action();
    } catch (e) {
      if (!mounted) return;

      _showError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      if (refreshCaptchaOnError) {
        await _loadCaptcha();
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ==========================================================
  // ORIGINAL CAPTCHA SECURITY
  // ==========================================================

  Future<void> _loadCaptcha() async {
    if (!mounted || _captchaLoading) return;

    setState(() {
      _captchaLoading = true;

      _captchaId = '';
      _captchaChallenge = '';

      _captchaController.clear();
    });

    try {
      final data = await _auth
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
      });

      if (_captchaId.isEmpty ||
          _captchaChallenge.isEmpty) {
        _showError(
          'Invalid CAPTCHA response. Please refresh.',
        );
      }
    } catch (e) {
      if (!mounted) return;

      final message = e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      final previousError = _errorMessage;

      _showError(
        previousError == null
            ? 'Failed to load CAPTCHA: $message'
            : '$previousError\n'
                'Failed to refresh CAPTCHA: $message',
      );
    } finally {
      if (mounted) {
        setState(() {
          _captchaLoading = false;
        });
      }
    }
  }

  // ==========================================================
  // EMAIL OTP RECOVERY — STEP 1
  // ORIGINAL SEND RESET OTP API
  // ==========================================================

  Future<void> _sendResetOtp() async {
    if (_busy || _mode != 0 || _otpStep != 0) return;

    if (!_validateEmail()) return;

    final email = _emailController.text.trim();

    await _runRequest(() async {
      await _auth.sendResetOtp(email);

      if (!mounted) return;

      setState(() {
        _otpController.clear();
        _otpStep = 1;
      });

      _showSuccess(
        'Reset OTP sent to your email.',
      );
    });
  }

  // ==========================================================
  // EMAIL OTP RECOVERY — STEP 2
  // ORIGINAL VERIFY RESET OTP API
  // ==========================================================

  Future<void> _verifyResetOtp() async {
    if (_busy || _mode != 0 || _otpStep != 1) return;

    final email = _emailController.text.trim();
    final otp = _otpController.text.trim();

    if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
      _showError('Please enter the 6-digit OTP.');
      return;
    }

    await _runRequest(() async {
      await _auth.verifyResetOtp(
        email: email,
        otp: otp,
      );

      if (!mounted) return;

      setState(() {
        _otpStep = 2;
      });
    });
  }

  // ==========================================================
  // EMAIL OTP RECOVERY — STEP 3
  // ORIGINAL RESET PASSWORD API
  // ==========================================================

  Future<void> _submitOtpNewPassword() async {
    if (_busy || _mode != 0 || _otpStep != 2) return;

    if (!_validatePasswords()) return;

    final email = _emailController.text.trim();
    final otp = _otpController.text.trim();
    final newPass = _newPasswordController.text;

    await _runRequest(() async {
      await _auth.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPass,
      );

      if (!mounted) return;

      _completeRecovery();
    });
  }

  // ==========================================================
  // SECURITY QUESTIONS — LOAD REGISTERED QUESTIONS
  // ==========================================================

  Future<void> _loadUserQuestions() async {
    if (_busy || _mode != 1 || _questionsLoaded) return;

    if (!_validateEmail()) return;

    final email = _emailController.text.trim();

    await _runRequest(() async {
      final questions =
          await _auth.fetchUserSecurityQuestions(
        email: email,
      );

      if (!mounted) return;

      if (questions.isEmpty) {
        _showError(
          'No security questions found for this account.',
        );

        return;
      }

      // Prevent an out-of-range controller error.
      if (questions.length > _answerControllers.length) {
        _showError(
          'Unexpected number of security questions. '
          'Please contact the administrator.',
        );

        return;
      }

      setState(() {
        _userQuestions = questions;
        _questionsLoaded = true;

        for (final controller in _answerControllers) {
          controller.clear();
        }
      });

      // Load CAPTCHA only when required by this
      // recovery method.
      await _loadCaptcha();
    });
  }

  // ==========================================================
  // SECURITY QUESTIONS — RESET PASSWORD
  // ORIGINAL BACKEND VERIFICATION
  // ==========================================================

  Future<void> _submitQuestionsReset() async {
    if (_busy ||
        _mode != 1 ||
        !_questionsLoaded ||
        _userQuestions.isEmpty) {
      return;
    }

    for (int i = 0; i < _userQuestions.length; i++) {
      if (_answerControllers[i].text.trim().isEmpty) {
        _showError(
          'Please answer all security questions.',
        );

        return;
      }
    }

    if (_captchaId.isEmpty ||
        _captchaChallenge.isEmpty) {
      _showError(
        'Please refresh the CAPTCHA first.',
      );

      return;
    }

    if (_captchaController.text.trim().isEmpty) {
      _showError(
        'Please enter the CAPTCHA code.',
      );

      return;
    }

    if (!_validatePasswords()) return;

    final email = _emailController.text.trim();

    final newPass = _newPasswordController.text;

    final captchaId = _captchaId;

    final captchaAnswer =
        _captchaController.text.trim().toUpperCase();

    final answers = List.generate(
      _userQuestions.length,
      (i) => {
        'question': _userQuestions[i],
        'answer': _answerControllers[i].text.trim(),
      },
    );

    await _runRequest(
      () async {
        await _auth.resetPasswordWithQuestions(
          email: email,
          answers: answers,
          newPassword: newPass,
          captchaId: captchaId,
          captchaAnswer: captchaAnswer,
        );

        if (!mounted) return;

        _completeRecovery();
      },
      refreshCaptchaOnError: true,
    );
  }

  // ==========================================================
  // SUCCESSFUL PASSWORD RECOVERY
  // ==========================================================

  void _completeRecovery() {
    _showSuccess(
      'Password reset successful! Please log in.',
    );

    Navigator.pop(context);
  }

  void _goBack() {
    if (_busy) return;

    FocusScope.of(context).unfocus();

    Navigator.of(context).maybePop();
  }

  // ==========================================================
  // PREMIUM INPUT DECORATION
  // ==========================================================

  InputDecoration _inputDecoration({
    String? label,
    required String hint,
    IconData? prefixIcon,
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

      prefixIcon: prefixIcon == null
          ? null
          : Icon(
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

      disabledBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.borderLight,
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
    );
  }

  // ==========================================================
  // FULL-SCREEN EMERALD GRADIENT
  // MATCHES LOGIN, REGISTER AND OTP SCREENS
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
                                        area.maxHeight < 650;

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
  // DECORATIVE BACKGROUND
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
  // BACK TO LOGIN — NO COMPANY LOGO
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

        label: const Text('Back to Login'),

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
  // RESPONSIVE CONTENT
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
                child: _buildResetCard(
                  isMobile: false,
                  compact: compact,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 10,
      ),

      child: _buildResetCard(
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
            'ACCOUNT RECOVERY',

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
                text: 'Recover your access.\n',
              ),

              TextSpan(
                text: 'Continue your journey.',

                style: TextStyle(
                  color: Color(0xFFB5E7D7),
                ),
              ),
            ],
          ),

          style: TextStyle(
            fontSize: compact ? 40 : 52,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.6,
            height: 1.12,
            color: Colors.white,
          ),
        ),

        SizedBox(height: compact ? 14 : 22),

        Text(
          'Restore access to your account using '
          'your registered email address or security '
          'questions, and continue discovering '
          'venues and local businesses across Caraga.',

          style: TextStyle(
            fontSize: compact ? 14 : 16,
            height: 1.6,
            color: const Color(0xFFD4EAE4),
          ),
        ),

        SizedBox(height: compact ? 20 : 30),

        _buildHeroFeature(
          Icons.mark_email_read_outlined,
          'Email OTP recovery',
          'Verify your registered email address.',
        ),

        const SizedBox(height: 12),

        _buildHeroFeature(
          Icons.shield_outlined,
          'Security questions',
          'Recover using your registered answers.',
        ),

        const SizedBox(height: 12),

        _buildHeroFeature(
          Icons.lock_reset_rounded,
          'Create a new password',
          'Restore access to your account.',
        ),
      ],
    );
  }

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

  // ==========================================================
  // PREMIUM RESET PASSWORD CARD
  // ==========================================================

  Widget _buildResetCard({
    required bool isMobile,
    required bool compact,
  }) {
    final spacing = compact ? 10.0 : 14.0;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 490,
      ),

      child: Container(
        width: double.infinity,

        padding: EdgeInsets.all(
          isMobile
              ? 18
              : (compact ? 20 : 26),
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

        child: AbsorbPointer(
          absorbing: _loading,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment:
                CrossAxisAlignment.stretch,

            children: [
              _buildCardHeader(),

              SizedBox(height: spacing + 4),

              _buildModeSelector(),

              SizedBox(height: spacing),

              if (_mode == 0) ...[
                _buildOtpProgress(),

                SizedBox(height: spacing),
              ],

              if (_errorMessage != null) ...[
                _buildErrorMessage(),

                SizedBox(height: spacing),
              ],

              _buildEmailField(),

              SizedBox(height: spacing),

              if (_mode == 0)
                _buildOtpSection(spacing)
              else
                _buildQuestionsSection(spacing),

              SizedBox(height: spacing),

              const Divider(),

              const SizedBox(height: 8),

              _buildLoginLink(),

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
                'ACCOUNT PROTECTION',

                style: TextStyle(
                  color: AppTheme.accent,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Reset password.',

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
                'Choose your account recovery method.',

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
          width: 46,
          height: 46,

          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,

            borderRadius: AppTheme.mediumRadius,
          ),

          child: Icon(
            _mode == 0
                ? Icons.mark_email_read_outlined
                : Icons.shield_outlined,

            color: AppTheme.primary,
            size: 24,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // RECOVERY METHOD SELECTOR
  // ==========================================================

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(4),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,

        borderRadius: AppTheme.mediumRadius,

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Row(
        children: [
          Expanded(
            child: _buildModeTab(
              mode: 0,
              icon: Icons.email_outlined,
              label: 'Email OTP',
            ),
          ),

          const SizedBox(width: 4),

          Expanded(
            child: _buildModeTab(
              mode: 1,
              icon: Icons.shield_outlined,
              label: 'Security Questions',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTab({
    required int mode,
    required IconData icon,
    required String label,
  }) {
    final selected = _mode == mode;

    return Material(
      color: Colors.transparent,

      child: InkWell(
        onTap: _busy
            ? null
            : () => _changeMode(mode),

        borderRadius: AppTheme.smallRadius,

        child: AnimatedContainer(
          duration: const Duration(
            milliseconds: 180,
          ),

          constraints: const BoxConstraints(
            minHeight: 42,
          ),

          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 10,
          ),

          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primary
                : Colors.transparent,

            borderRadius: AppTheme.smallRadius,
          ),

          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.center,

            children: [
              Icon(
                icon,
                size: 16,

                color: selected
                    ? Colors.white
                    : AppTheme.textMuted,
              ),

              const SizedBox(width: 5),

              Flexible(
                child: Text(
                  label,

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,

                    color: selected
                        ? Colors.white
                        : AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // OTP RECOVERY PROGRESS INDICATOR
  // ==========================================================

  Widget _buildOtpProgress() {
    const labels = [
      'Email',
      'Verify OTP',
      'Password',
    ];

    return Row(
      children: List.generate(3, (index) {
        final active = _otpStep == index;
        final completed = _otpStep > index;

        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(
              milliseconds: 180,
            ),

            margin: EdgeInsets.only(
              right: index < 2 ? 5 : 0,
            ),

            padding: const EdgeInsets.symmetric(
              horizontal: 5,
              vertical: 8,
            ),

            decoration: BoxDecoration(
              color: active || completed
                  ? AppTheme.primaryLight
                  : AppTheme.surfaceSoft,

              borderRadius: AppTheme.smallRadius,

              border: Border.all(
                color: active
                    ? AppTheme.primary
                    : AppTheme.borderLight,
              ),
            ),

            child: Row(
              mainAxisAlignment:
                  MainAxisAlignment.center,

              children: [
                Container(
                  width: 17,
                  height: 17,

                  alignment: Alignment.center,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    color: active || completed
                        ? AppTheme.primary
                        : AppTheme.textMuted,
                  ),

                  child: completed
                      ? const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Colors.white,
                        )
                      : Text(
                          '${index + 1}',

                          style: const TextStyle(
                            fontSize: 9,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),

                const SizedBox(width: 4),

                Flexible(
                  child: Text(
                    labels[index],

                    textAlign: TextAlign.center,

                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,

                      color: active || completed
                          ? AppTheme.primary
                          : AppTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  // ==========================================================
  // REGISTERED EMAIL FIELD
  // ==========================================================

  Widget _buildEmailField() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'EMAIL ADDRESS',

                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textBody,
                  letterSpacing: 0.7,
                ),
              ),
            ),

            if (_isEmailLocked)
              TextButton(
                onPressed: _busy
                    ? null
                    : _changeEmail,

                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),

                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),

                  tapTargetSize:
                      MaterialTapTargetSize.shrinkWrap,
                ),

                child: const Text(
                  'Change Email',

                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 6),

        TextField(
          controller: _emailController,

          enabled: !_busy && !_isEmailLocked,

          keyboardType:
              TextInputType.emailAddress,

          textInputAction: TextInputAction.next,

          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),

          onChanged: (_) => _clearError(),

          decoration: _inputDecoration(
            hint: 'Enter your registered email',

            prefixIcon:
                Icons.alternate_email_rounded,

            suffixIcon: _isEmailLocked
                ? const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppTheme.primary,
                    size: 19,
                  )
                : null,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // EMAIL OTP RECOVERY SECTION
  // ==========================================================

  Widget _buildOtpSection(double spacing) {
    // STEP 1 — Request OTP
    if (_otpStep == 0) {
      return _buildPrimaryButton(
        label: 'Send Reset OTP',
        icon: Icons.send_rounded,

        onPressed: _busy
            ? null
            : _sendResetOtp,
      );
    }

    // STEP 2 — Verify OTP
    if (_otpStep == 1) {
      return Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          _buildOtpField(),

          SizedBox(height: spacing),

          _buildPrimaryButton(
            label: 'Verify OTP',
            icon: Icons.verified_outlined,

            onPressed: _busy
                ? null
                : _verifyResetOtp,
          ),
        ],
      );
    }

    // STEP 3 — Create a new password
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        Container(
          padding: const EdgeInsets.all(10),

          decoration: const BoxDecoration(
            color: AppTheme.successLight,

            borderRadius: AppTheme.smallRadius,
          ),

          child: const Row(
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: 18,
                color: AppTheme.success,
              ),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'OTP verified. Create your new password.',

                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.success,
                  ),
                ),
              ),
            ],
          ),
        ),

        SizedBox(height: spacing),

        _buildPasswordFields(),

        SizedBox(height: spacing + 4),

        _buildPrimaryButton(
          label: 'Save New Password',

          icon: Icons.check_circle_outline_rounded,

          onPressed: _busy
              ? null
              : _submitOtpNewPassword,
        ),
      ],
    );
  }

  // ==========================================================
  // SIX-DIGIT OTP INPUT
  // ==========================================================

  Widget _buildOtpField() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,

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
              letterSpacing: 0.7,
            ),
          ),

          const SizedBox(height: 10),

          TextField(
            controller: _otpController,

            enabled: !_busy,

            keyboardType: TextInputType.number,

            autofillHints: const [
              AutofillHints.oneTimeCode,
            ],

            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],

            maxLength: 6,

            textAlign: TextAlign.center,

            onChanged: (_) => _clearError(),

            style: const TextStyle(
              fontSize: 24,
              letterSpacing: 7,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),

            decoration: _inputDecoration(
              hint: '••••••',
            ).copyWith(
              counterText: '',

              fillColor: AppTheme.surface,

              hintStyle: const TextStyle(
                fontSize: 24,
                letterSpacing: 7,
                color: AppTheme.textMuted,
              ),
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Check your email inbox or spam folder.',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 10.5,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SECURITY QUESTIONS RECOVERY SECTION
  // ==========================================================

  Widget _buildQuestionsSection(double spacing) {
    if (!_questionsLoaded) {
      return _buildPrimaryButton(
        label: 'Load My Security Questions',

        icon: Icons.lock_open_rounded,

        onPressed: _busy
            ? null
            : _loadUserQuestions,
      );
    }

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        _buildSecurityQuestionFields(),

        SizedBox(height: spacing),

        _buildCaptchaSection(),

        SizedBox(height: spacing),

        _buildPasswordFields(),

        SizedBox(height: spacing + 4),

        _buildPrimaryButton(
          label: 'Reset Password',

          icon: Icons.check_circle_outline_rounded,

          onPressed: _busy ||
                  _captchaId.isEmpty ||
                  _captchaChallenge.isEmpty
              ? null
              : _submitQuestionsReset,
        ),
      ],
    );
  }

  // ==========================================================
  // SECURITY QUESTION FIELDS
  // ==========================================================

  Widget _buildSecurityQuestionFields() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,

        borderRadius: AppTheme.mediumRadius,

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          const Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 16,
                color: AppTheme.primary,
              ),

              SizedBox(width: 6),

              Expanded(
                child: Text(
                  'YOUR SECURITY QUESTIONS',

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

          const SizedBox(height: 12),

          for (int i = 0; i < _userQuestions.length; i++) ...[
            Text(
              'Q${i + 1}: ${_userQuestions[i]}',

              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
                height: 1.4,
              ),
            ),

            const SizedBox(height: 5),

            TextField(
              controller: _answerControllers[i],

              enabled: !_busy,

              textInputAction:
                  TextInputAction.next,

              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textDark,
              ),

              onChanged: (_) => _clearError(),

              decoration: _inputDecoration(
                hint: 'Enter your answer',

                prefixIcon:
                    Icons.key_outlined,
              ).copyWith(
                fillColor: AppTheme.surface,
              ),
            ),

            if (i < _userQuestions.length - 1)
              const SizedBox(height: 10),
          ],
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
            isLoading: _captchaLoading,

            onRefresh: () async {
              if (!_busy) {
                _clearError();
                await _loadCaptcha();
              }
            },
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // NEW PASSWORD AND CONFIRM PASSWORD
  // ==========================================================

  Widget _buildPasswordFields() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        TextField(
          controller: _newPasswordController,

          enabled: !_busy,

          obscureText: _obscureNew,

          textInputAction:
              TextInputAction.next,

          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),

          onChanged: (_) {
            setState(() {
              _errorMessage = null;
            });
          },

          decoration: _inputDecoration(
            label: 'New password',

            hint: 'Create a strong password',

            prefixIcon:
                Icons.lock_outline_rounded,

            suffixIcon: IconButton(
              tooltip: _obscureNew
                  ? 'Show password'
                  : 'Hide password',

              icon: Icon(
                _obscureNew
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,

                size: 19,
                color: AppTheme.textMuted,
              ),

              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _obscureNew = !_obscureNew;
                      });
                    },
            ),
          ),
        ),

        const SizedBox(height: 8),

        _buildPasswordStrengthIndicator(),

        const SizedBox(height: 12),

        TextField(
          controller: _confirmPasswordController,

          enabled: !_busy,

          obscureText: _obscureConfirm,

          textInputAction:
              TextInputAction.done,

          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),

          onChanged: (_) => _clearError(),

          decoration: _inputDecoration(
            label: 'Confirm password',

            hint: 'Re-enter your new password',

            prefixIcon:
                Icons.lock_outline_rounded,

            suffixIcon: IconButton(
              tooltip: _obscureConfirm
                  ? 'Show password'
                  : 'Hide password',

              icon: Icon(
                _obscureConfirm
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,

                size: 19,
                color: AppTheme.textMuted,
              ),

              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _obscureConfirm =
                            !_obscureConfirm;
                      });
                    },
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // ORIGINAL PASSWORD STRENGTH INDICATOR
  // ==========================================================

  Widget _buildPasswordStrengthIndicator() {
    final count = _passwordCriteriaCount;

    final hasPassword =
        _newPasswordController.text.isNotEmpty;

    String label = '';
    Color color = AppTheme.textMuted;
    int activeBars = 0;

    if (hasPassword) {
      if (count <= 2) {
        label = 'Weak password';
        color = AppTheme.danger;
        activeBars = 1;
      } else if (count == 3) {
        label = 'Medium password';
        color = AppTheme.warning;
        activeBars = 2;
      } else {
        label = 'Strong password';
        color = AppTheme.success;
        activeBars = 3;
      }
    }

    return Container(
      padding: const EdgeInsets.all(10),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,

        borderRadius: AppTheme.smallRadius,

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          if (hasPassword) ...[
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: List.generate(3, (index) {
                      return Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(
                            milliseconds: 200,
                          ),

                          height: 5,

                          margin: EdgeInsets.only(
                            right: index < 2 ? 5 : 0,
                          ),

                          decoration: BoxDecoration(
                            color: index < activeBars
                                ? color
                                : AppTheme.border,

                            borderRadius:
                                BorderRadius.circular(5),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(width: 10),

                Text(
                  label,

                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
          ],

          Wrap(
            spacing: 12,
            runSpacing: 5,

            children: [
              _buildReqChip(
                '8+ characters',
                _hasMinLength,
              ),

              _buildReqChip(
                '1 Capital (A-Z)',
                _hasUppercase,
              ),

              _buildReqChip(
                '1 Number (0-9)',
                _hasDigit,
              ),

              _buildReqChip(
                '1 Special (!@#)',
                _hasSpecialChar,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReqChip(
    String text,
    bool met,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(
          met
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked,

          size: 13,

          color: met
              ? AppTheme.success
              : AppTheme.textMuted,
        ),

        const SizedBox(width: 4),

        Text(
          text,

          style: TextStyle(
            fontSize: 10.5,

            fontWeight: met
                ? FontWeight.w700
                : FontWeight.w500,

            color: met
                ? AppTheme.success
                : AppTheme.textMuted,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // PREMIUM PRIMARY BUTTON
  // ==========================================================

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback? onPressed,
    IconData icon = Icons.arrow_forward_rounded,
  }) {
    return SizedBox(
      height: 48,

      child: ElevatedButton(
        onPressed: onPressed,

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
            : Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  Flexible(
                    child: Text(
                      label,

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  Icon(
                    icon,
                    size: 18,
                  ),
                ],
              ),
      ),
    );
  }

  // ==========================================================
  // ERROR MESSAGE
  // ==========================================================

  Widget _buildErrorMessage() {
    return Container(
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
  // RETURN TO LOGIN
  // ==========================================================

  Widget _buildLoginLink() {
    return Wrap(
      alignment: WrapAlignment.center,

      crossAxisAlignment:
          WrapCrossAlignment.center,

      spacing: 5,
      runSpacing: 4,

      children: [
        const Text(
          'Remembered your password?',

          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),

        GestureDetector(
          onTap: _busy ? null : _goBack,

          child: const Text(
            'Sign in',

            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // RECOVERY SECURITY INFORMATION
  // ==========================================================

  Widget _buildSecurityNote() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 8,
      ),

      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,

        borderRadius: AppTheme.smallRadius,
      ),

      child: Row(
        mainAxisAlignment:
            MainAxisAlignment.center,

        children: [
          const Icon(
            Icons.shield_outlined,
            color: AppTheme.primary,
            size: 14,
          ),

          const SizedBox(width: 6),

          Flexible(
            child: Text(
              _mode == 0
                  ? 'Email OTP account recovery'
                  : 'Security questions and CAPTCHA verification',

              textAlign: TextAlign.center,

              style: const TextStyle(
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