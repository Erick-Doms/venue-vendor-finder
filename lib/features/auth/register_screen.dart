import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/OTP/otp_verification_screen.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/auth/login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final List<TextEditingController> _answerControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];

  final _authService = AuthService();

  int _currentStep = 1;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _questionBankFrozen = false;

  String? _errorMessage;

  // ==========================================
  // ROLE-BASED ACCOUNT TYPE SELECTION
  // ==========================================

  String? _selectedRole;

  static const Map<String, String> _roleLabels = {
    AuthService.roleCustomer: 'Customer',
    AuthService.roleVendorOwner: 'Vendor Owner',
    AuthService.roleVenueOwner: 'Venue Owner',
  };

  static const Map<String, String> _roleDescriptions = {
    AuthService.roleCustomer:
        'Discover venues and vendors, and submit ratings and reviews.',
    AuthService.roleVendorOwner:
        'Submit your vendor business for approval and track your listings.',
    AuthService.roleVenueOwner:
        'Submit your event venue for approval and track your listings.',
  };

  // ==========================================
  // SECURITY QUESTIONS
  // ==========================================

  static const List<String> _fallbackQuestions = [
    'What was the name of your first pet?',
    'In what city were you born?',
    'What is your mother\'s maiden name?',
    'What was the name of your elementary school?',
    'What is your favorite local food?',
    'What was the model of your first mobile phone?',
    'What street did you grow up on?',
    'What is the name of your childhood best friend?',
  ];

  List<String> _questionBank =
      List<String>.from(_fallbackQuestions);

  final List<String?> _selectedQuestions = [
    null,
    null,
    null,
  ];

  @override
  void initState() {
    super.initState();

    _selectedQuestions[0] = _questionBank[0];
    _selectedQuestions[1] = _questionBank[1];
    _selectedQuestions[2] = _questionBank[2];

    _loadQuestionBank();
  }

  Future<void> _loadQuestionBank() async {
    try {
      final fetched =
          await _authService.fetchSecurityQuestionsBank();

      final uniqueQuestions = fetched.toSet().toList();

      if (!mounted ||
          _questionBankFrozen ||
          uniqueQuestions.length < 3) {
        return;
      }

      setState(() {
        _questionBank = uniqueQuestions;

        _selectedQuestions[0] = _questionBank[0];
        _selectedQuestions[1] = _questionBank[1];
        _selectedQuestions[2] = _questionBank[2];
      });
    } catch (_) {
      // Keep the fallback question bank.
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    for (final controller in _answerControllers) {
      controller.dispose();
    }

    super.dispose();
  }

  // ==========================================
  // PASSWORD VALIDATION
  // ==========================================

  bool _hasMinLength(String pwd) => pwd.length >= 8;

  bool _hasUppercase(String pwd) =>
      RegExp(r'[A-Z]').hasMatch(pwd);

  bool _hasNumber(String pwd) =>
      RegExp(r'[0-9]').hasMatch(pwd);

  bool _hasSpecialChar(String pwd) =>
      RegExp(r'[^A-Za-z0-9\s]').hasMatch(pwd);

  Widget _buildPasswordStrengthIndicator() {
    final pwd = _passwordController.text;

    final hasLen = _hasMinLength(pwd);
    final hasUpper = _hasUppercase(pwd);
    final hasNum = _hasNumber(pwd);
    final hasSpecial = _hasSpecialChar(pwd);

    final metCount = [
      hasLen,
      hasUpper,
      hasNum,
      hasSpecial,
    ].where((e) => e).length;

    String label = '';
    Color color = AppTheme.textMuted;
    int activeBars = 0;

    if (pwd.isNotEmpty) {
      if (metCount <= 2) {
        label = 'Weak password';
        color = AppTheme.danger;
        activeBars = 1;
      } else if (metCount == 3) {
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pwd.isNotEmpty) ...[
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
            const SizedBox(height: 9),
          ],
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _reqChip('8+ characters', hasLen),
              _reqChip('1 Capital (A-Z)', hasUpper),
              _reqChip('1 Number (0-9)', hasNum),
              _reqChip('1 Special (!@#)', hasSpecial),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reqChip(String text, bool met) {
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

  // ==========================================
  // REGISTRATION STEP VALIDATION
  // ==========================================

  void _goToStep2() {
    if (_isLoading) return;

    setState(() {
      _errorMessage = null;
    });

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _questionBankFrozen = true;
      _currentStep = 2;
    });
  }

  void _goToStep1() {
    if (_isLoading) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _errorMessage = null;
      _currentStep = 1;
    });
  }

  // ==========================================
  // REGISTRATION AND GMAIL OTP
  // ==========================================

  Future<void> _register() async {
    if (_isLoading || _currentStep != 2) {
      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final picked = _selectedQuestions
        .whereType<String>()
        .toSet();

    if (picked.length < 3) {
      setState(() {
        _errorMessage =
            'Please select 3 different security questions.';
      });

      return;
    }

    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    final fullName = _nameController.text.trim();
    final password = _passwordController.text;

    final role = _selectedRole;

    if (role == null ||
        !AuthService.publicRoles.contains(role)) {
      setState(() {
        _currentStep = 1;
        _errorMessage =
            'Please select a valid account type.';
      });

      return;
    }

    final securityQuestions = List.generate(3, (i) {
      return {
        'question': _selectedQuestions[i]!,
        'answer': _answerControllers[i].text.trim(),
      };
    });

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _authService.sendOtp(email);

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            email: email,
            fullName: fullName,
            password: password,
            securityQuestions: securityQuestions,

            // RBAC: Pass selected account type.
            role: role,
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
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // NAVIGATION
  // ==========================================

  void _goBack() {
    if (_isLoading) return;

    if (_currentStep == 2) {
      _goToStep1();
      return;
    }

    FocusScope.of(context).unfocus();

    final navigator = Navigator.of(context);

    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
      );
    }
  }

  void _openLogin() {
    if (_isLoading) return;

    FocusScope.of(context).unfocus();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
    );
  }

  // ==========================================
  // INPUT DECORATION
  // ==========================================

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

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLoading,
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

  // ==========================================
  // BACK BUTTON
  // ==========================================

  Widget _buildBackButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _isLoading ? null : _goBack,
        icon: const Icon(
          Icons.arrow_back_rounded,
          size: 20,
        ),
        label: Text(
          _currentStep == 2
              ? 'Back to Account Details'
              : 'Back',
        ),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white38,
          backgroundColor: Colors.white.withValues(
            alpha: 0.07,
          ),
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

  // ==========================================
  // RESPONSIVE LAYOUT
  // ==========================================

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
          crossAxisAlignment: CrossAxisAlignment.center,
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
                child: _buildRegisterCard(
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
      padding: const EdgeInsets.only(
        top: 4,
        bottom: 12,
      ),
      child: _buildRegisterCard(
        isMobile: true,
        compact: compact,
      ),
    );
  }

  // ==========================================
  // DESKTOP HERO
  // ==========================================

  Widget _buildDesktopHero({
    required bool compact,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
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
            'JOIN OUR LOCAL COMMUNITY',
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
                text: 'Discover more.\n'
                    'Connect locally.\n',
              ),
              TextSpan(
                text: 'Celebrate better.',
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
          'Join a community that connects beautiful '
          'venues, local event businesses and '
          'meaningful customer experiences across '
          'Caraga Region.',
          style: TextStyle(
            fontSize: compact ? 14 : 16,
            height: 1.6,
            color: const Color(0xFFD4EAE4),
          ),
        ),
        SizedBox(height: compact ? 20 : 30),
        _buildHeroFeature(
          Icons.villa_outlined,
          'Discover your perfect venue',
          'Explore event spaces across Caraga.',
        ),
        const SizedBox(height: 12),
        _buildHeroFeature(
          Icons.add_business_outlined,
          'Grow your local business',
          'Submit your venue or vendor for approval.',
        ),
        const SizedBox(height: 12),
        _buildHeroFeature(
          Icons.verified_user_outlined,
          'Account protection',
          'Email verification and security questions.',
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
            crossAxisAlignment: CrossAxisAlignment.start,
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

  // ==========================================
  // REGISTRATION CARD
  // ==========================================

  Widget _buildRegisterCard({
    required bool isMobile,
    required bool compact,
  }) {
    final spacing = compact ? 9.0 : 12.0;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 490,
      ),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(
          isMobile ? 18 : (compact ? 20 : 26),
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
          absorbing: _isLoading,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                _buildCardHeader(),
                SizedBox(height: spacing + 4),
                _buildStepIndicator(),
                SizedBox(height: spacing + 4),
                if (_errorMessage != null) ...[
                  _buildErrorMessage(),
                  SizedBox(height: spacing),
                ],
                if (_currentStep == 1)
                  _buildAccountDetails(spacing)
                else
                  _buildSecurityQuestions(spacing),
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
      ),
    );
  }

  // ==========================================
  // CARD HEADER
  // ==========================================

  Widget _buildCardHeader() {
    final isAccount = _currentStep == 1;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                isAccount
                    ? 'JOIN OUR COMMUNITY'
                    : 'ACCOUNT PROTECTION',
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                isAccount
                    ? 'Create account'
                    : 'Security questions',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppTheme.textDark,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                isAccount
                    ? 'Start your journey with us.'
                    : 'Choose 3 different security questions.',
                style: const TextStyle(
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
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: AppTheme.mediumRadius,
          ),
          child: Icon(
            isAccount
                ? Icons.person_add_alt_1_outlined
                : Icons.shield_outlined,
            color: AppTheme.primary,
            size: 23,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // REGISTRATION STEP INDICATOR
  // ==========================================

  Widget _buildStepIndicator() {
    return Row(
      children: [
        Expanded(
          child: _stepPill(
            stepNumber: 1,
            label: 'Account Details',
            isActive: _currentStep == 1,
            isCompleted: _currentStep > 1,
          ),
        ),
        Container(
          width: 16,
          height: 2,
          margin: const EdgeInsets.symmetric(
            horizontal: 5,
          ),
          color: _currentStep == 2
              ? AppTheme.primary
              : AppTheme.border,
        ),
        Expanded(
          child: _stepPill(
            stepNumber: 2,
            label: 'Security',
            isActive: _currentStep == 2,
            isCompleted: false,
          ),
        ),
      ],
    );
  }

  Widget _stepPill({
    required int stepNumber,
    required String label,
    required bool isActive,
    required bool isCompleted,
  }) {
    final active = isActive || isCompleted;

    return AnimatedContainer(
      duration: const Duration(
        milliseconds: 200,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: active
            ? AppTheme.primaryLight
            : AppTheme.surfaceSoft,
        borderRadius: AppTheme.smallRadius,
        border: Border.all(
          color: active
              ? AppTheme.primary
              : AppTheme.border,
          width: isActive ? 1.3 : 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 19,
            height: 19,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active
                  ? AppTheme.primary
                  : AppTheme.textMuted,
              shape: BoxShape.circle,
            ),
            child: isCompleted
                ? const Icon(
                    Icons.check_rounded,
                    size: 12,
                    color: Colors.white,
                  )
                : Text(
                    '$stepNumber',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active
                    ? AppTheme.primary
                    : AppTheme.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // NEW: ACCOUNT TYPE SELECTION
  // ==========================================

  Widget _buildAccountTypeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'ACCOUNT TYPE',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          key: const ValueKey('register_account_type'),
          initialValue: _selectedRole,
          isExpanded: true,
          dropdownColor: AppTheme.surface,
          borderRadius: AppTheme.mediumRadius,
          decoration: _inputDecoration(
            hint: 'Select your account type',
            prefixIcon: Icons.badge_outlined,
          ),
          items: _roleLabels.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(
                entry.value,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textDark,
                ),
              ),
            );
          }).toList(),
          onChanged: _isLoading
              ? null
              : (value) {
                  setState(() {
                    _selectedRole = value;
                    _errorMessage = null;
                  });
                },
          validator: (value) {
            if (value == null ||
                !AuthService.publicRoles.contains(value)) {
              return 'Please select your account type';
            }

            return null;
          },
        ),
        const SizedBox(height: 6),
        Text(
          _roleDescriptions[_selectedRole] ??
              'Choose Customer, Vendor Owner, or Venue Owner.',
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 11,
            height: 1.4,
          ),
        ),
        if (_selectedRole == AuthService.roleVendorOwner ||
            _selectedRole == AuthService.roleVenueOwner) ...[
          const SizedBox(height: 4),
          const Text(
            'New listings require administrator approval.',
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================
  // STEP 1: ACCOUNT DETAILS
  // ==========================================

  Widget _buildAccountDetails(double spacing) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ACCOUNT TYPE
        _buildAccountTypeField(),
        SizedBox(height: spacing),

        // FULL NAME
        TextFormField(
          key: const ValueKey('register_name'),
          controller: _nameController,
          enabled: !_isLoading,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),
          decoration: _inputDecoration(
            label: 'Full name',
            hint: 'Enter your full name',
            prefixIcon: Icons.person_outline_rounded,
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Full name is required';
            }

            return null;
          },
        ),
        SizedBox(height: spacing),

        // EMAIL
        TextFormField(
          key: const ValueKey('register_email'),
          controller: _emailController,
          enabled: !_isLoading,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),
          decoration: _inputDecoration(
            label: 'Email address',
            hint: 'Enter your email address',
            prefixIcon: Icons.alternate_email_rounded,
          ),
          validator: (v) {
            final email = (v ?? '').trim();

            if (email.isEmpty) {
              return 'Email is required';
            }

            if (email.contains(' ')) {
              return 'Email cannot contain spaces';
            }

            if (!email.contains('@')) {
              return 'Enter a valid email';
            }

            return null;
          },
        ),
        SizedBox(height: spacing),

        // PASSWORD
        TextFormField(
          key: const ValueKey('register_password'),
          controller: _passwordController,
          enabled: !_isLoading,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),
          onChanged: (_) {
            setState(() {});
          },
          decoration: _inputDecoration(
            label: 'Password',
            hint: 'Create a strong password',
            prefixIcon: Icons.lock_outline_rounded,
            suffixIcon: IconButton(
              tooltip: _obscurePassword
                  ? 'Show password'
                  : 'Hide password',
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 19,
                color: AppTheme.textMuted,
              ),
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
            ),
          ),
          validator: (v) {
            final pwd = v ?? '';

            if (!_hasMinLength(pwd)) {
              return 'Password must be at least 8 characters';
            }

            if (!_hasUppercase(pwd)) {
              return 'Password must include at least 1 capital letter';
            }

            if (!_hasNumber(pwd)) {
              return 'Password must include at least 1 number';
            }

            if (!_hasSpecialChar(pwd)) {
              return 'Password must include at least 1 special character';
            }

            return null;
          },
        ),
        const SizedBox(height: 8),
        _buildPasswordStrengthIndicator(),
        SizedBox(height: spacing),

        // CONFIRM PASSWORD
        TextFormField(
          key: const ValueKey('register_confirm'),
          controller: _confirmPasswordController,
          enabled: !_isLoading,
          obscureText: _obscureConfirmPassword,
          textInputAction: TextInputAction.done,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textDark,
          ),
          decoration: _inputDecoration(
            label: 'Confirm password',
            hint: 'Re-enter your password',
            prefixIcon: Icons.lock_outline_rounded,
            suffixIcon: IconButton(
              tooltip: _obscureConfirmPassword
                  ? 'Show password'
                  : 'Hide password',
              icon: Icon(
                _obscureConfirmPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 19,
                color: AppTheme.textMuted,
              ),
              onPressed: () {
                setState(() {
                  _obscureConfirmPassword =
                      !_obscureConfirmPassword;
                });
              },
            ),
          ),
          validator: (v) {
            if (v != _passwordController.text) {
              return 'Passwords do not match';
            }

            return null;
          },
        ),
        SizedBox(height: spacing + 5),
        _buildPrimaryButton(
          label: 'Next: Security Questions',
          onPressed: _goToStep2,
        ),
      ],
    );
  }

  // ==========================================
  // STEP 2: SECURITY QUESTIONS
  // ==========================================

  Widget _buildSecurityQuestions(double spacing) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // SELECTED ACCOUNT TYPE
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: AppTheme.smallRadius,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.badge_outlined,
                color: AppTheme.primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Account type: ${_roleLabels[_selectedRole] ?? "Not selected"}',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing),
        ...List.generate(3, (i) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: i < 2 ? spacing : 0,
            ),
            child: _buildQuestionField(i),
          );
        }),
        SizedBox(height: spacing + 5),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _goToStep1,
              icon: const Icon(
                Icons.arrow_back_rounded,
                size: 17,
              ),
              label: const Text('Back'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primary,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                side: const BorderSide(
                  color: AppTheme.primary,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.mediumRadius,
                ),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPrimaryButton(
                label: 'Send OTP',
                onPressed: _register,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        const Text(
          'A verification code will be sent to your email.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            color: AppTheme.textMuted,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // INDIVIDUAL SECURITY QUESTION
  // ==========================================

  Widget _buildQuestionField(int index) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'QUESTION ${index + 1}',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          key: ValueKey(
            'question_${index}_${_selectedQuestions[index]}',
          ),
          initialValue: _selectedQuestions[index],
          isExpanded: true,
          dropdownColor: AppTheme.surface,
          borderRadius: AppTheme.mediumRadius,
          menuMaxHeight: 360,
          itemHeight: null,
          decoration: _inputDecoration(
            hint: 'Select question ${index + 1}',
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppTheme.primary,
            size: 20,
          ),
          selectedItemBuilder: (context) {
            return _questionBank.map((q) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  q,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textDark,
                  ),
                ),
              );
            }).toList();
          },
          items: _questionBank.map((q) {
            return DropdownMenuItem<String>(
              value: q,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                ),
                child: Text(
                  q,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textDark,
                    height: 1.4,
                  ),
                ),
              ),
            );
          }).toList(),
          onChanged: _isLoading
              ? null
              : (val) {
                  setState(() {
                    _selectedQuestions[index] = val;
                    _errorMessage = null;
                  });
                },
          validator: (val) {
            if (val == null || val.isEmpty) {
              return 'Please select a question';
            }

            return null;
          },
        ),
        const SizedBox(height: 5),
        TextFormField(
          key: ValueKey('answer_$index'),
          controller: _answerControllers[index],
          enabled: !_isLoading,
          textInputAction: index < 2
              ? TextInputAction.next
              : TextInputAction.done,
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textDark,
          ),
          decoration: _inputDecoration(
            hint: 'Enter answer ${index + 1}',
            prefixIcon: Icons.key_outlined,
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Please provide an answer';
            }

            return null;
          },
        ),
      ],
    );
  }

  // ==========================================
  // PRIMARY ACTION BUTTON
  // ==========================================

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: _isLoading ? null : onPressed,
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
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                  ),
                ],
              ),
      ),
    );
  }

  // ==========================================
  // ERROR MESSAGE
  // ==========================================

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

  // ==========================================
  // LOGIN NAVIGATION
  // ==========================================

  Widget _buildLoginLink() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      runSpacing: 4,
      children: [
        const Text(
          'Already have an account?',
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),
        GestureDetector(
          onTap: _isLoading ? null : _openLogin,
          child: const Text(
            'Log in',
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

  // ==========================================
  // SECURITY NOTE
  // ==========================================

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
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shield_outlined,
            color: AppTheme.primary,
            size: 14,
          ),
          SizedBox(width: 6),
          Flexible(
            child: Text(
              'Email verification and account protection',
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