import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/auth/login_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() =>
      _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _isLoading = true;
  bool _isLoggingOut = false;
  bool _hasLoadError = false;

  // ==========================================================
  // CURRENT SESSION AND ACCOUNT ROLE
  // ==========================================================

  bool get _hasSession => AuthService.isLoggedIn;

  bool get _hasVerifiedProfile =>
      AuthService.isProfileVerified;

  String get _accountType =>
      AuthService.roleDisplayName;

  String get _name {
    if (!_hasSession) return 'Guest';

    final name =
        (AuthService.currentUserName ?? '').trim();

    if (name.isNotEmpty) return name;

    if (_email.contains('@')) {
      return _email.split('@').first;
    }

    return 'Valued User';
  }

  String get _email {
    if (!_hasSession) return '';

    return (AuthService.currentUserEmail ?? '').trim();
  }

  IconData get _roleIcon {
    if (AuthService.isCustomer) {
      return Icons.person_outline_rounded;
    }

    if (AuthService.isVendorOwner) {
      return Icons.storefront_outlined;
    }

    if (AuthService.isVenueOwner) {
      return Icons.apartment_outlined;
    }

    if (AuthService.isAdmin) {
      return Icons.admin_panel_settings_outlined;
    }

    return Icons.account_circle_outlined;
  }

  String get _roleDescription {
    if (AuthService.isCustomer) {
      return 'Discover local businesses and event venues, '
          'submit ratings and reviews, and explore '
          'AI sentiment insights.';
    }

    if (AuthService.isVendorOwner) {
      return 'Submit your vendor businesses for '
          'administrator approval and monitor your '
          'submissions through My Listings.';
    }

    if (AuthService.isVenueOwner) {
      return 'Submit your event venues for '
          'administrator approval and monitor your '
          'submissions through My Listings.';
    }

    if (AuthService.isAdmin) {
      return 'Manage directory listings, review pending '
          'submissions, and moderate establishment records.';
    }

    if (_hasSession) {
      return 'Account permissions could not be verified. '
          'Refresh your profile or sign in again.';
    }

    return 'Browse local vendors and venues. '
        'Sign in to access account-specific features.';
  }

  @override
  void initState() {
    super.initState();

    _loadUserFromSession();
  }

  // ==========================================================
  // LOAD AUTHENTICATED ACCOUNT PROFILE
  //
  // Do not use unrelated or stale cached roles.
  // ==========================================================

  Future<void> _loadUserFromSession({
    bool refreshFromServer = false,
  }) async {
    if (!mounted || _isLoggingOut) return;

    setState(() {
      _isLoading = true;
      _hasLoadError = false;
    });

    try {
      if (_hasSession &&
          (refreshFromServer || !_hasVerifiedProfile)) {
        await AuthService.refreshProfile();
      }

      if (!mounted || _isLoggingOut) return;

      setState(() {
        _hasLoadError =
            _hasSession && !_hasVerifiedProfile;

        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || _isLoggingOut) return;

      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
    }
  }

  // ==========================================================
  // DYNAMIC INITIALS AVATAR
  // ==========================================================

  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'U';

    if (parts.length >= 2) {
      return (
        parts.first.characters.first +
        parts.last.characters.first
      ).toUpperCase();
    }

    return parts.first.characters
        .take(2)
        .join()
        .toUpperCase();
  }

  // ==========================================================
  // LOGIN NAVIGATION
  // ==========================================================

  void _openLogin() {
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  // ==========================================================
  // LOGOUT CONFIRMATION
  // ==========================================================

  Future<bool?> _showLogoutConfirmation() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          surfaceTintColor: Colors.transparent,
          scrollable: true,
          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.extraLargeRadius,
          ),
          title: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppTheme.dangerLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: AppTheme.danger,
                  size: 34,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Log out of your account?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: const Text(
            'Are you sure you want to log out? '
            'You will need to sign in again '
            'to access your account.\n\n'
            'Your submitted reviews and listings '
            'will not be deleted.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textBody,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),

            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              icon: const Icon(
                Icons.logout_rounded,
                size: 18,
              ),
              label: const Text('Log Out'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(0, 44),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.mediumRadius,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // SESSION CLEANUP
  //
  // Retain server IP address and unrelated app settings.
  // ==========================================================

  Future<void> _logout() async {
    if (_isLoggingOut || _isLoading) return;

    final sessionToken = AuthService.token;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      final confirmed =
          await _showLogoutConfirmation();

      if (!mounted || confirmed != true) {
        return;
      }

      if (AuthService.token != sessionToken) {
        return;
      }

      // Clear the current session and all role permissions.
      await AuthService.logout();

      // Clean remaining legacy authentication keys.
      final prefs =
          await SharedPreferences.getInstance();

      const legacySessionKeys = [
        'auth_token',
        'token',
        'fullName',
        'name',
        'email',
        'user',
        'user_data',
        'user_full_name',
      ];

      for (final key in legacySessionKeys) {
        await prefs.remove(key);
      }

      if (!mounted) return;

      final currentRoute = ModalRoute.of(context);

      if (currentRoute != null &&
          !currentRoute.isCurrent) {
        return;
      }

      _openLogin();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to complete session cleanup. '
            'Please try again.',
          ),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  // ==========================================================
  // MAIN ACCOUNT SCREEN
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.textDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 64,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: AppTheme.smallRadius,
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),

            const SizedBox(width: 11),

            const Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Account & Profile',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  SizedBox(height: 4),

                  Text(
                    'Manage your account and permissions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh account profile',
            onPressed: _isLoading || _isLoggingOut
                ? null
                : () {
                    _loadUserFromSession(
                      refreshFromServer: true,
                    );
                  },
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppTheme.primary,
            ),
          ),

          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: AppTheme.border,
          ),
        ),
      ),
      body: _isLoading
          ? _buildLoadingState()
          : _buildAccountContent(),
    );
  }

  // ==========================================================
  // RESPONSIVE ACCOUNT CONTENT
  // ==========================================================

  Widget _buildAccountContent() {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile =
              constraints.maxWidth < 650;

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 24,
              20,
              isMobile ? 14 : 24,
              28,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 1050,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      if (_hasLoadError) ...[
                        _buildProfileWarning(),

                        const SizedBox(height: 16),
                      ],

                      _buildProfileHero(),

                      const SizedBox(height: 20),

                      _buildResponsiveCards(),

                      const SizedBox(height: 20),

                      // NEW: ROLE-BASED PERMISSIONS
                      _buildPermissionsCard(),

                      const SizedBox(height: 20),

                      _buildAccountNotice(),

                      const SizedBox(height: 24),

                      _buildFooter(),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================================
  // PREMIUM EMERALD PROFILE HERO
  // ==========================================================

  Widget _buildProfileHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: AppTheme.extraLargeRadius,
        boxShadow: AppTheme.floatingShadow,
      ),
      child: Column(
        children: [
          const Text(
            'YOUR CARAGA ACCOUNT',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),

          const SizedBox(height: 24),

          // DYNAMIC USER AVATAR
          Container(
            width: 94,
            height: 94,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.13,
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.40,
                ),
                width: 2,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _getInitials(_name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // ACTUAL ACCOUNT NAME
          Text(
            _name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              height: 1.3,
            ),
          ),

          const SizedBox(height: 9),

          // ACTUAL ACCOUNT EMAIL
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 7,
            runSpacing: 5,
            children: [
              const Icon(
                Icons.email_outlined,
                color: AppTheme.gold,
                size: 17,
              ),

              Text(
                _email.isEmpty
                    ? 'Email unavailable'
                    : _email,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFD4EAE4),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // NEW: CURRENT ACCOUNT TYPE
          _buildRoleBadge(),

          const SizedBox(height: 10),

          _buildSessionBadge(),

          const SizedBox(height: 18),

          const Text(
            'Discover local. Connect with confidence.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFB5D8CC),
              fontSize: 11.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // ACCOUNT TYPE BADGE
  // ==========================================================

  Widget _buildRoleBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(
          alpha: 0.10,
        ),
        borderRadius: AppTheme.pillRadius,
        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.18,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _roleIcon,
            color: AppTheme.gold,
            size: 19,
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              _accountType,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.gold,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SESSION BADGE
  // ==========================================================

  Widget _buildSessionBadge() {
    final active = _hasSession;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: active
            ? AppTheme.primaryLight
            : AppTheme.dangerLight,
        borderRadius: AppTheme.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active
                ? Icons.check_circle_outline
                : Icons.lock_outline_rounded,
            color: active
                ? AppTheme.primary
                : AppTheme.danger,
            size: 17,
          ),

          const SizedBox(width: 7),

          Flexible(
            child: Text(
              active
                  ? 'Signed in on this device'
                  : 'No active local session',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: active
                    ? AppTheme.primary
                    : AppTheme.danger,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE PERSONAL AND SESSION CARDS
  // ==========================================================

  Widget _buildResponsiveCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final isWide = width >= 750;

        const gap = 18.0;

        final leftWidth = isWide
            ? (width - gap) * 0.55
            : width;

        final rightWidth = isWide
            ? width - gap - leftWidth
            : width;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              key: const ValueKey(
                'account_information',
              ),
              width: leftWidth,
              child: _buildCredentialsCard(),
            ),

            SizedBox(
              key: const ValueKey(
                'account_session',
              ),
              width: rightWidth,
              child: _buildSessionSecurityCard(),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // REUSABLE SECTION CARD
  // ==========================================================

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: AppTheme.smallRadius,
                ),
                child: Icon(
                  icon,
                  color: AppTheme.primary,
                  size: 22,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          const Divider(
            height: 1,
            color: AppTheme.borderLight,
          ),

          const SizedBox(height: 18),

          child,
        ],
      ),
    );
  }

  // ==========================================================
  // PERSONAL INFORMATION
  // ==========================================================

  Widget _buildCredentialsCard() {
    return _buildSectionCard(
      title: 'Personal Information',
      subtitle: 'Details from your current account session',
      icon: Icons.badge_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDataField(
            label: 'Full Name',
            value: _name,
            icon: Icons.person_outline_rounded,
          ),

          const SizedBox(height: 12),

          _buildDataField(
            label: 'Email Address',
            value: _email.isNotEmpty
                ? _email
                : 'Email unavailable',
            icon: Icons.alternate_email_rounded,
          ),

          const SizedBox(height: 12),

          // NEW: ACTUAL ACCOUNT TYPE
          _buildDataField(
            label: 'Account Type',
            value: _accountType,
            icon: _roleIcon,
          ),

          const SizedBox(height: 16),

          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 17,
                color: AppTheme.primary,
              ),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Your account type determines the features '
                  'available to you. Account permissions '
                  'are controlled by the server.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // READ-ONLY ACCOUNT INFORMATION FIELD
  // ==========================================================

  Widget _buildDataField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: AppTheme.smallRadius,
            ),
            child: Icon(
              icon,
              color: AppTheme.primary,
              size: 20,
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 6),

                SelectableText(
                  value,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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
  // ROLE-BASED ACCESS CONTROL INFORMATION
  // ==========================================================

  Widget _buildPermissionsCard() {
    return _buildSectionCard(
      title: 'Account Permissions',
      subtitle: 'Features available to your account type',
      icon: Icons.admin_panel_settings_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // CURRENT ROLE INFORMATION
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: AppTheme.softGradient,
              borderRadius: AppTheme.mediumRadius,
              border: Border.all(
                color: AppTheme.border,
              ),
            ),
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: AppTheme.smallRadius,
                  ),
                  child: Icon(
                    _roleIcon,
                    color: AppTheme.primary,
                    size: 23,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        _accountType,
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        _roleDescription,
                        style: const TextStyle(
                          color: AppTheme.textBody,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // PUBLIC DIRECTORY ACCESS
          _buildPermissionRow(
            icon: Icons.storefront_outlined,
            title: 'Browse Vendors & Venues',
            description:
                'Discover local businesses and event spaces.',
            allowed: true,
          ),

          _buildPermissionRow(
            icon: Icons.map_outlined,
            title: 'Map Navigation',
            description:
                'Explore establishment locations in Caraga.',
            allowed: true,
          ),

          _buildPermissionRow(
            icon: Icons.forum_outlined,
            title: 'Read Community Reviews',
            description:
                'View ratings, reviews and sentiment predictions.',
            allowed: true,
          ),

          _buildPermissionRow(
            icon: Icons.analytics_outlined,
            title: 'AI Sentiment Analytics',
            description:
                'Explore sentiment summaries and review insights.',
            allowed: _hasVerifiedProfile,
          ),

          // CUSTOMER-ONLY REVIEW PERMISSION
          _buildPermissionRow(
            icon: Icons.rate_review_outlined,
            title: 'Write Ratings & Reviews',
            description:
                'Submit customer feedback and ratings.',
            allowed: AuthService.canWriteReviews,
          ),

          // VENDOR OWNER-ONLY PERMISSION
          _buildPermissionRow(
            icon: Icons.add_business_outlined,
            title: 'List Your Business',
            description:
                'Submit a vendor business for admin approval.',
            allowed: AuthService.canAddVendor,
          ),

          // VENUE OWNER-ONLY PERMISSION
          _buildPermissionRow(
            icon: Icons.add_location_alt_outlined,
            title: 'List Your Venue',
            description:
                'Submit an event venue for admin approval.',
            allowed: AuthService.canAddVenue,
          ),

          // BUSINESS OWNER-ONLY PERMISSION
          _buildPermissionRow(
            icon: Icons.business_center_outlined,
            title: 'My Listings',
            description:
                'Monitor the status of your own submissions.',
            allowed: AuthService.canManageListings,
          ),

          // ADMINISTRATOR-ONLY PERMISSION
          _buildPermissionRow(
            icon: Icons.admin_panel_settings_outlined,
            title: 'Administrator Panel',
            description:
                'Review and manage establishment submissions.',
            allowed: AuthService.canAccessAdminPanel,
          ),

          if (AuthService.isBusinessOwner) ...[
            const SizedBox(height: 16),

            _buildOwnerNotice(),
          ],

          const SizedBox(height: 14),

          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                color: AppTheme.primary,
                size: 18,
              ),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Protected operations require server-side '
                  'authorization. Account types cannot be '
                  'changed from this screen.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // INDIVIDUAL PERMISSION ROW
  // ==========================================================

  Widget _buildPermissionRow({
    required IconData icon,
    required String title,
    required String description,
    required bool allowed,
  }) {
    final color = allowed
        ? AppTheme.success
        : AppTheme.textMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: allowed
                  ? AppTheme.primaryLight
                  : AppTheme.surfaceContainer,
              borderRadius: AppTheme.smallRadius,
            ),
            child: Icon(
              icon,
              color: allowed
                  ? AppTheme.primary
                  : AppTheme.textMuted,
              size: 20,
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  description,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 7),

                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      allowed
                          ? Icons.check_circle_rounded
                          : Icons.lock_outline_rounded,
                      color: color,
                      size: 14,
                    ),

                    const SizedBox(width: 5),

                    Flexible(
                      child: Text(
                        allowed ? 'Allowed' : 'Restricted',
                        style: TextStyle(
                          color: color,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // BUSINESS OWNER ACCOUNT NOTICE
  // ==========================================================

  Widget _buildOwnerNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.primary.withValues(
            alpha: 0.15,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.business_center_outlined,
            color: AppTheme.primary,
            size: 24,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Business Workspace',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  AuthService.isVendorOwner
                      ? 'Open the Vendors section to submit '
                          'your business, then use My Listings '
                          'in the navigation header or desktop sidebar '
                          'to monitor its approval status.'
                      : 'Open the Venues section to submit '
                          'your event venue, then use My Listings '
                          'in the navigation header or desktop sidebar '
                          'to monitor its approval status.',
                  style: const TextStyle(
                    color: AppTheme.textBody,
                    fontSize: 11.5,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Listings require administrator approval '
                  'before publication. A business owner account '
                  'does not represent official accreditation '
                  'or verified legal ownership.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    height: 1.5,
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
  // ACCOUNT SESSION AND LOGOUT
  // ==========================================================

  Widget _buildSessionSecurityCard() {
    return _buildSectionCard(
      title: 'Account Session',
      subtitle: 'Manage your login on this device',
      icon: Icons.security_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSessionStatus(),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: AppTheme.softGradient,
              borderRadius: AppTheme.mediumRadius,
              border: Border.all(
                color: AppTheme.border,
              ),
            ),
            child: const Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  color: AppTheme.primary,
                  size: 21,
                ),

                SizedBox(width: 9),

                Expanded(
                  child: Text(
                    'For your privacy, log out when '
                    'you finish using a shared or '
                    'public device.',
                    style: TextStyle(
                      color: AppTheme.textBody,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          if (_hasSession)
            ElevatedButton.icon(
              onPressed:
                  _isLoggingOut ? null : _logout,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(0, 50),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.mediumRadius,
                ),
              ),
              icon: _isLoggingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primary,
                      ),
                    )
                  : const Icon(
                      Icons.logout_rounded,
                      size: 19,
                    ),
              label: Text(
                _isLoggingOut
                    ? 'Signing out...'
                    : 'Log Out',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            ElevatedButton.icon(
              onPressed:
                  _isLoggingOut ? null : _openLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.mediumRadius,
                ),
              ),
              icon: const Icon(
                Icons.login_rounded,
                size: 19,
              ),
              label: const Text(
                'Log In',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================================
  // CURRENT SESSION INFORMATION
  // ==========================================================

  Widget _buildSessionStatus() {
    final active = _hasSession;

    final verified = _hasVerifiedProfile;

    final statusColor = active && verified
        ? AppTheme.primary
        : active
            ? AppTheme.warning
            : AppTheme.danger;

    final statusTitle = active && verified
        ? 'Account Profile Loaded'
        : active
            ? 'Account Permissions Unavailable'
            : 'Session Unavailable';

    final statusDescription = active && verified
        ? 'Your account role has been retrieved from '
            'the server. You are signed in as $_accountType.'
        : active
            ? 'Your local session is available, but your '
                'current account permissions could not be verified.'
            : 'Sign in again to restore your account session.';

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: active && verified
            ? AppTheme.primaryLight
            : active
                ? statusColor.withValues(alpha: 0.08)
                : AppTheme.dangerLight,
        borderRadius: AppTheme.mediumRadius,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            active && verified
                ? Icons.check_circle_outline
                : Icons.warning_amber_rounded,
            size: 22,
            color: statusColor,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusTitle,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  statusDescription,
                  style: const TextStyle(
                    color: AppTheme.textBody,
                    fontSize: 11.5,
                    height: 1.5,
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
  // ACCOUNT AND DATA PRIVACY NOTICE
  // ==========================================================

  Widget _buildAccountNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.privacy_tip_outlined,
            color: AppTheme.primary,
            size: 25,
          ),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Account & Data',
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                SizedBox(height: 7),

                Text(
                  'Logging out removes your local '
                  'login session. It does not delete '
                  'your account, submitted reviews, '
                  'or venue and vendor listings.',
                  style: TextStyle(
                    color: AppTheme.textBody,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),

                SizedBox(height: 7),

                Text(
                  'Saved server connection settings '
                  'are retained on this device.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    height: 1.5,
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
  // PROFILE LOADING ERROR
  // ==========================================================

  Widget _buildProfileWarning() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        color: AppTheme.dangerLight,
        borderRadius: AppTheme.mediumRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: AppTheme.danger,
              ),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Unable to verify account profile. '
                  'Check your server connection.',
                  style: TextStyle(
                    color: AppTheme.danger,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: _isLoggingOut
                ? null
                : () {
                    _loadUserFromSession(
                      refreshFromServer: true,
                    );
                  },
            icon: const Icon(
              Icons.refresh_rounded,
            ),
            label: const Text('Reload Profile'),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // LOADING STATE
  // ==========================================================

  Widget _buildLoadingState() {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: AppTheme.primary,
              strokeWidth: 3,
            ),

            SizedBox(height: 16),

            Text(
              'Loading your profile...',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textDark,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),

            SizedBox(height: 7),

            Text(
              'Retrieving account information and permissions',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // ACCOUNT FOOTER
  // ==========================================================

  Widget _buildFooter() {
    return const Column(
      children: [
        Icon(
          Icons.location_city_outlined,
          color: AppTheme.primary,
          size: 25,
        ),

        SizedBox(height: 8),

        Text(
          'Venue Vendor Finder',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),

        SizedBox(height: 4),

        Text(
          'Caraga Region • Philippines',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 11,
          ),
        ),

        SizedBox(height: 5),

        Text(
          'Discover local. Celebrate better.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }
}