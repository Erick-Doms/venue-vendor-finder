import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/features/account/account_screen.dart';
import 'package:venue_vendor_finder/features/analytics/analytics_screen.dart';
import 'package:venue_vendor_finder/features/map/map_screen.dart';
import 'package:venue_vendor_finder/features/vendors/vendor_list_screen.dart';
import 'package:venue_vendor_finder/features/venues/venue_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  // Open the Map tab inside the existing HomeScreen.
  // Preserve the current account and navigation layout.
  static void openMap(
    BuildContext context, {
    String? vendorId,
    String? venueId,
  }) {
    assert(vendorId == null || venueId == null);

    final navigator = Navigator.of(context);
    final home = _HomeScreenState._activeHome;

    final homeRoute = home != null && home.mounted
        ? ModalRoute.of(home.context)
        : null;

    // Return to the existing HomeScreen.
    if (home != null &&
        home.mounted &&
        homeRoute != null &&
        homeRoute.isActive &&
        identical(homeRoute.navigator, navigator)) {
      home._focusMap(
        vendorId: vendorId,
        venueId: venueId,
      );

      navigator.popUntil(
        (route) => identical(route, homeRoute),
      );

      return;
    }

    // Fallback for screens outside the HomeScreen,
    // such as administrator previews.
    navigator.push(
      MaterialPageRoute(
        builder: (_) => MapScreen(
          initialVendorId: vendorId,
          initialVenueId: venueId,
        ),
      ),
    );
  }

  @override
  State<HomeScreen> createState() =>
      _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  static _HomeScreenState? _activeHome;

  String? _mapVendorId;
  String? _mapVenueId;

  int _mapFocusVersion = 0;

  String _currentUserName = 'Active User';
  String _currentUserEmail = '';
  String _avatarInitial = 'U';

  // ==========================================================
  // NAVIGATION DESTINATIONS
  // ==========================================================

  static const List<String> _labels = [
    'Vendors',
    'Venues',
    'Map',
    'Analytics',
    'Account',
  ];

  static const List<IconData> _icons = [
    Icons.storefront_outlined,
    Icons.apartment_outlined,
    Icons.map_outlined,
    Icons.analytics_outlined,
    Icons.person_outline,
  ];

  static const List<IconData> _selectedIcons = [
    Icons.storefront,
    Icons.apartment,
    Icons.map,
    Icons.analytics,
    Icons.person,
  ];

  // ==========================================================
  // ROLE-BASED PERMISSIONS
  // ==========================================================

  bool get _canAccessMyListings =>
      AuthService.isBusinessOwner;

  String get _accountType =>
      AuthService.roleDisplayName;

  IconData get _accountTypeIcon {
    if (AuthService.isVendorOwner) {
      return Icons.storefront_outlined;
    }

    if (AuthService.isVenueOwner) {
      return Icons.apartment_outlined;
    }

    if (AuthService.isAdmin) {
      return Icons.admin_panel_settings_outlined;
    }

    return Icons.person_outline_rounded;
  }

  // ==========================================================
  // ACTIVE SCREEN ONLY
  //
  // Preserve existing layout debugging fix.
  // Do not mount inactive screens.
  // ==========================================================

  Widget _buildActiveScreen() {
    switch (_selectedIndex) {
      case 0:
        return const VendorListScreen();

      case 1:
        return const VenueListScreen();

      case 2:
        return MapScreen(
          key: ValueKey<int>(_mapFocusVersion),
          initialVendorId: _mapVendorId,
          initialVenueId: _mapVenueId,
          embeddedInHome: true,
        );

      case 3:
        return const AnalyticsScreen();

      case 4:
        return const AccountScreen();

      default:
        return const VendorListScreen();
    }
  }

  // ==========================================================
  // INITIALIZATION
  // ==========================================================

  @override
  void initState() {
    super.initState();

    _activeHome = this;

    _loadActiveUser(
      rebuild: false,
    );
  }

  // ==========================================================
  // LOAD AUTHENTICATED USER INFORMATION
  //
  // Use AuthService instead of unrelated cached user data.
  // ==========================================================

  @override
  void dispose() {
    if (identical(_activeHome, this)) {
      _activeHome = null;
    }

    super.dispose();
  }

  void _loadActiveUser({
    bool rebuild = true,
  }) {
    final safeEmail =
        (AuthService.currentUserEmail ?? '')
            .trim();

    final safeName =
        (AuthService.currentUserName ?? '')
            .trim();

    final resolvedName = safeName.isNotEmpty
        ? safeName
        : (
            safeEmail.isNotEmpty &&
            safeEmail.contains('@')
                ? safeEmail.split('@')[0]
                : AuthService.isLoggedIn
                    ? 'Active User'
                    : 'Guest'
          );

    void updateProfile() {
      _currentUserName = resolvedName;
      _currentUserEmail = safeEmail;
      _avatarInitial =
          _getInitials(resolvedName);
    }

    if (!mounted) return;

    if (rebuild) {
      setState(updateProfile);
    } else {
      updateProfile();
    }
  }

  // ==========================================================
  // USER INITIALS
  // ==========================================================

  String _getInitials(String name) {
    if (name.trim().isEmpty) {
      return 'U';
    }

    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'U';
    }

    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'
          .toUpperCase();
    }

    return parts.first
        .substring(
          0,
          parts.first.length >= 2 ? 2 : 1,
        )
        .toUpperCase();
  }

  // ==========================================================
  // NAVIGATION HANDLER
  // ==========================================================

  void _focusMap({
    String? vendorId,
    String? venueId,
  }) {
    if (!mounted) return;

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _mapVendorId = vendorId;
      _mapVenueId = venueId;

      // The Map tab is index 2.
      _selectedIndex = 2;

      // Rebuild the map even when Map is already active.
      _mapFocusVersion++;
    });
  }

  void _selectTab(int index) {
    if (index < 0 ||
        index >= _labels.length) {
      return;
    }

    if (_selectedIndex == index) {
      _loadActiveUser();
      return;
    }

    FocusManager.instance
        .primaryFocus
        ?.unfocus();

    setState(() {
      _selectedIndex = index;

      _mapVendorId = null;
      _mapVenueId = null;
    });

    _loadActiveUser();
  }

  // ==========================================================
  // OWNER-ONLY MY LISTINGS NAVIGATION
  // ==========================================================

  Future<void> _openMyListings() async {
    if (!_canAccessMyListings) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'My Listings is available only '
            'to business owner accounts.',
          ),
        ),
      );

      return;
    }

    FocusManager.instance
        .primaryFocus
        ?.unfocus();

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            const MyListingsScreen(),
      ),
    );

    if (mounted) {
      _loadActiveUser();
    }
  }

  // ==========================================================
  // RESPONSIVE HOME SCREEN
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,

        statusBarIconBrightness:
            Brightness.light,

        statusBarBrightness:
            Brightness.dark,

        systemNavigationBarColor:
            AppTheme.primaryDark,

        systemNavigationBarIconBrightness:
            Brightness.light,
      ),

      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop =
              constraints.maxWidth >= 900;

          final isMobile =
              constraints.maxWidth < 600;

          final expandedSidebar =
              constraints.maxWidth >= 1200;

          return Scaffold(
            backgroundColor:
                AppTheme.background,

            resizeToAvoidBottomInset: true,

            body: ColoredBox(
              color: AppTheme.primaryDark,

              child: SafeArea(
                top: true,
                left: true,
                right: true,
                bottom: isDesktop,

                child: ColoredBox(
                  color: AppTheme.background,

                  child: Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,

                    children: [
                      // ======================================
                      // DESKTOP SIDEBAR
                      // ======================================

                      SizedBox(
                        width: isDesktop
                            ? (
                                expandedSidebar
                                    ? 220
                                    : 96
                              )
                            : 0,

                        child: isDesktop
                            ? _buildDesktopSidebar(
                                expanded:
                                    expandedSidebar,
                              )
                            : null,
                      ),

                      // ======================================
                      // MAIN APPLICATION AREA
                      // ======================================

                      Expanded(
                        key: const ValueKey(
                          'main_application_area',
                        ),

                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .stretch,

                          children: [
                            _buildHeader(
                              isMobile: isMobile,
                            ),

                            // Preserve active screen-only fix.

                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey<int>(
                                  _selectedIndex,
                                ),

                                child:
                                    _buildActiveScreen(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ==============================================
            // MOBILE BOTTOM NAVIGATION
            // ==============================================

            bottomNavigationBar: isDesktop
                ? null
                : _buildMobileNavigation(),
          );
        },
      ),
    );
  }

  // ==========================================================
  // PREMIUM DESKTOP SIDEBAR
  // ==========================================================

  Widget _buildDesktopSidebar({
    required bool expanded,
  }) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,

          colors: [
            AppTheme.primaryDark,
            AppTheme.primary,
            AppTheme.primaryDark,
          ],
        ),

        border: Border(
          right: BorderSide(
            color: Color(0xFF28685D),
            width: 1,
          ),
        ),
      ),

      child: LayoutBuilder(
        builder: (context, constraints) {
          final showFooter =
              expanded &&
              constraints.maxHeight >= 600;

          if (constraints.maxHeight < 400) {
            return ListView(
              padding: EdgeInsets.zero,

              children: [
                _buildSidebarHeading(expanded),

                ..._buildSidebarItems(expanded),
              ],
            );
          }

          return Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,

            children: [
              _buildSidebarHeading(expanded),

              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: expanded ? 12 : 8,
                    vertical: 12,
                  ),

                  children:
                      _buildSidebarItems(expanded),
                ),
              ),

              if (showFooter)
                _buildSidebarFooter(),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================
  // SIDEBAR NAVIGATION ITEMS
  // ==========================================================

  List<Widget> _buildSidebarItems(
    bool expanded,
  ) {
    return [
      if (expanded)
        const Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            4,
            12,
            14,
          ),

          child: Text(
            'WORKSPACE',

            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF9BC7BB),
            ),
          ),
        ),

      for (int i = 0; i < _labels.length; i++)
        Padding(
          padding: const EdgeInsets.only(
            bottom: 7,
          ),

          child: _buildSidebarItem(
            index: i,
            expanded: expanded,
          ),
        ),

      // ======================================================
      // OWNER-ONLY WORKSPACE
      // ======================================================

      if (_canAccessMyListings) ...[
        const SizedBox(height: 12),

        const Divider(
          color: Color(0xFF37796D),
        ),

        const SizedBox(height: 8),

        if (expanded)
          const Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              4,
              12,
              10,
            ),

            child: Text(
              'BUSINESS WORKSPACE',

              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: Color(0xFF9BC7BB),
              ),
            ),
          ),

        _buildOwnerSidebarItem(
          expanded: expanded,
        ),
      ],
    ];
  }

  // ==========================================================
  // SIDEBAR HEADING
  // ==========================================================

  Widget _buildSidebarHeading(
    bool expanded,
  ) {
    if (!expanded) {
      return const Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 24,
        ),

        child: Column(
          children: [
            Text(
              'VVF',

              style: TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),

            SizedBox(height: 5),

            Text(
              'CARAGA',

              style: TextStyle(
                color: AppTheme.gold,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        24,
        28,
        20,
        22,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Text(
            'Venue Vendor\nFinder',

            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.7,
            ),
          ),

          const SizedBox(height: 9),

          const Text(
            'CARAGA REGION',

            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),

          const SizedBox(height: 14),

          // ACCOUNT TYPE BADGE

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 7,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.09,
              ),

              borderRadius:
                  AppTheme.smallRadius,

              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.15,
                ),
              ),
            ),

            child: Row(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(
                  _accountTypeIcon,
                  color: AppTheme.gold,
                  size: 16,
                ),

                const SizedBox(width: 6),

                Flexible(
                  child: Text(
                    _accountType,

                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          const Divider(
            height: 1,
            color: Color(0xFF37796D),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // DESKTOP NAVIGATION ITEM
  // ==========================================================

  Widget _buildSidebarItem({
    required int index,
    required bool expanded,
  }) {
    final selected =
        _selectedIndex == index;

    final foreground = selected
        ? AppTheme.primaryDark
        : const Color(0xFFD4EAE4);

    final icon = selected
        ? _selectedIcons[index]
        : _icons[index];

    return Semantics(
      selected: selected,
      button: true,

      child: Tooltip(
        message: _labels[index],

        child: Material(
          color: Colors.transparent,

          child: InkWell(
            onTap: () => _selectTab(index),

            borderRadius:
                AppTheme.mediumRadius,

            hoverColor: Colors.white.withValues(
              alpha: 0.06,
            ),

            child: AnimatedContainer(
              duration: const Duration(
                milliseconds: 180,
              ),

              curve: Curves.easeOut,

              constraints:
                  const BoxConstraints(
                minHeight: 54,
              ),

              padding: EdgeInsets.symmetric(
                horizontal: expanded ? 13 : 4,
                vertical: expanded ? 12 : 10,
              ),

              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.primaryLight
                    : Colors.transparent,

                borderRadius:
                    AppTheme.mediumRadius,

                border: Border.all(
                  color: selected
                      ? Colors.white.withValues(
                          alpha: 0.15,
                        )
                      : Colors.transparent,
                ),
              ),

              child: expanded
                  ? Row(
                      children: [
                        Icon(
                          icon,
                          color: foreground,
                          size: 22,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            _labels[index],

                            maxLines: 1,

                            overflow:
                                TextOverflow
                                    .ellipsis,

                            style: TextStyle(
                              color: foreground,
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),

                        if (selected)
                          const Icon(
                            Icons
                                .chevron_right_rounded,
                            color:
                                AppTheme.primary,
                            size: 18,
                          ),
                      ],
                    )

                  : Column(
                      mainAxisSize:
                          MainAxisSize.min,

                      children: [
                        Icon(
                          icon,
                          color: foreground,
                          size: 23,
                        ),

                        const SizedBox(height: 5),

                        Text(
                          _labels[index],

                          maxLines: 1,

                          overflow:
                              TextOverflow
                                  .ellipsis,

                          style: TextStyle(
                            fontSize: 10.5,
                            color: foreground,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // OWNER SIDEBAR ITEM
  // ==========================================================

  Widget _buildOwnerSidebarItem({
    required bool expanded,
  }) {
    return Tooltip(
      message: 'My Listings',

      child: Material(
        color: Colors.transparent,

        child: InkWell(
          onTap: _openMyListings,

          borderRadius:
              AppTheme.mediumRadius,

          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 13 : 4,
              vertical: 12,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.07,
              ),

              borderRadius:
                  AppTheme.mediumRadius,

              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.12,
                ),
              ),
            ),

            child: expanded
                ? const Row(
                    children: [
                      Icon(
                        Icons.business_center_outlined,
                        color: AppTheme.gold,
                        size: 22,
                      ),

                      SizedBox(width: 12),

                      Expanded(
                        child: Text(
                          'My Listings',

                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight:
                                FontWeight.w700,
                          ),
                        ),
                      ),

                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.gold,
                        size: 17,
                      ),
                    ],
                  )

                : const Column(
                    mainAxisSize:
                        MainAxisSize.min,

                    children: [
                      Icon(
                        Icons.business_center_outlined,
                        color: AppTheme.gold,
                        size: 23,
                      ),

                      SizedBox(height: 5),

                      Text(
                        'Listings',

                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white,
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // SIDEBAR FOOTER
  // ==========================================================

  Widget _buildSidebarFooter() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        20,
        24,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Divider(
            color: Color(0xFF37796D),
          ),

          SizedBox(height: 16),

          Text(
            'Discover.\nConnect.\nCelebrate.',

            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB5E7D7),
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Supporting local businesses.',

            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: Color(0xFF9BC7BB),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // PREMIUM EMERALD HEADER
  // ==========================================================

  Widget _buildHeader({
    required bool isMobile,
  }) {
    return Container(
      constraints: BoxConstraints(
        minHeight: isMobile ? 64 : 72,
      ),

      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 10,
      ),

      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,

        border: Border(
          bottom: BorderSide(
            color: Color(0xFF28685D),
          ),
        ),
      ),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              mainAxisSize:
                  MainAxisSize.min,

              children: [
                Text(
                  'Venue Vendor Finder',

                  maxLines: 1,

                  overflow:
                      TextOverflow.ellipsis,

                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobile ? 17 : 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 4),

                // DISPLAY CURRENT ACCOUNT TYPE

                Text(
                  'CARAGA REGION • $_accountType',

                  maxLines: 1,

                  overflow:
                      TextOverflow.ellipsis,

                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB5D8CC),
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // ==================================================
          // OWNER-ONLY MY LISTINGS BUTTON
          // ==================================================

          if (_canAccessMyListings) ...[
            _buildMyListingsButton(
              isMobile: isMobile,
            ),

            const SizedBox(width: 6),
          ],

          _buildUserProfile(
            isMobile: isMobile,
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // MY LISTINGS HEADER SHORTCUT
  // ==========================================================

  Widget _buildMyListingsButton({
    required bool isMobile,
  }) {
    if (isMobile) {
      return IconButton(
        tooltip: 'My Listings',

        onPressed: _openMyListings,

        style: IconButton.styleFrom(
          backgroundColor:
              Colors.white.withValues(
            alpha: 0.09,
          ),
        ),

        icon: const Icon(
          Icons.business_center_outlined,

          color: AppTheme.gold,

          size: 21,
        ),
      );
    }

    return TextButton.icon(
      onPressed: _openMyListings,

      icon: const Icon(
        Icons.business_center_outlined,

        color: AppTheme.gold,

        size: 20,
      ),

      label: const Text(
        'My Listings',

        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),

      style: TextButton.styleFrom(
        foregroundColor: Colors.white,

        backgroundColor:
            Colors.white.withValues(
          alpha: 0.09,
        ),

        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 12,
        ),

        shape: const RoundedRectangleBorder(
          borderRadius:
              AppTheme.mediumRadius,
        ),
      ),
    );
  }

  // ==========================================================
  // USER PROFILE SHORTCUT
  // ==========================================================

  Widget _buildUserProfile({
    required bool isMobile,
  }) {
    return Tooltip(
      message: _currentUserEmail.isNotEmpty
          ? '$_accountType • $_currentUserEmail'
          : 'My account',

      child: Material(
        color: Colors.transparent,

        child: InkWell(
          onTap: () => _selectTab(4),

          borderRadius:
              AppTheme.pillRadius,

          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 5 : 9,
              vertical: 5,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.07,
              ),

              borderRadius:
                  AppTheme.pillRadius,

              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.12,
                ),
              ),
            ),

            child: Row(
              mainAxisSize:
                  MainAxisSize.min,

              children: [
                CircleAvatar(
                  radius: isMobile ? 18 : 19,

                  backgroundColor:
                      AppTheme.primaryLight,

                  child: Text(
                    _avatarInitial,

                    maxLines: 1,

                    style: const TextStyle(
                      color:
                          AppTheme.primaryDark,

                      fontWeight:
                          FontWeight.w800,

                      fontSize: 13,
                    ),
                  ),
                ),

                if (!isMobile) ...[
                  const SizedBox(width: 10),

                  ConstrainedBox(
                    constraints:
                        const BoxConstraints(
                      maxWidth: 170,
                    ),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      mainAxisSize:
                          MainAxisSize.min,

                      children: [
                        Text(
                          _currentUserName,

                          maxLines: 1,

                          overflow:
                              TextOverflow.ellipsis,

                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight:
                                FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 3),

                        Text(
                          _accountType,

                          maxLines: 1,

                          overflow:
                              TextOverflow.ellipsis,

                          style: const TextStyle(
                            fontSize: 10.5,
                            color:
                                Color(0xFFB5D8CC),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 6),

                  const Icon(
                    Icons
                        .keyboard_arrow_down_rounded,

                    color: Color(0xFFB5D8CC),

                    size: 17,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // PREMIUM MOBILE BOTTOM NAVIGATION
  // ==========================================================

  Widget _buildMobileNavigation() {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.primaryDark,

        boxShadow: [
          BoxShadow(
            color: Color(0x24033B35),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),

      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor:
              AppTheme.primaryDark,

          surfaceTintColor:
              Colors.transparent,

          indicatorColor:
              AppTheme.primaryLight,

          indicatorShape:
              const RoundedRectangleBorder(
            borderRadius:
                AppTheme.mediumRadius,
          ),

          elevation: 0,

          height: 68,

          labelTextStyle:
              WidgetStateProperty
                  .resolveWith<TextStyle>(
            (states) {
              final selected = states.contains(
                WidgetState.selected,
              );

              return TextStyle(
                color: selected
                    ? Colors.white
                    : const Color(0xFFB5D8CC),

                fontSize: 10.5,

                fontWeight: selected
                    ? FontWeight.w800
                    : FontWeight.w500,
              );
            },
          ),

          iconTheme:
              WidgetStateProperty
                  .resolveWith<IconThemeData>(
            (states) {
              final selected = states.contains(
                WidgetState.selected,
              );

              return IconThemeData(
                color: selected
                    ? AppTheme.primaryDark
                    : const Color(0xFFB5D8CC),

                size: 23,
              );
            },
          ),
        ),

        child: NavigationBar(
          selectedIndex: _selectedIndex,

          onDestinationSelected: _selectTab,

          backgroundColor:
              AppTheme.primaryDark,

          indicatorColor:
              AppTheme.primaryLight,

          surfaceTintColor:
              Colors.transparent,

          elevation: 0,

          height: 68,

          labelBehavior:
              NavigationDestinationLabelBehavior
                  .alwaysShow,

          destinations: List.generate(
            _labels.length,

            (index) {
              return NavigationDestination(
                icon: Icon(
                  _icons[index],
                ),

                selectedIcon: Icon(
                  _selectedIcons[index],
                ),

                label: _labels[index],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// MY LISTINGS SCREEN
//
// OWNER-ONLY BUSINESS WORKSPACE
//
// Connected to:
// GET /owner/listings
//
// The backend returns only listings belonging
// to the authenticated account.
// ==========================================================

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() =>
      _MyListingsScreenState();
}

class _MyListingsScreenState
    extends State<MyListingsScreen> {

  late Future<List<Map<String, dynamic>>>
      _listingsFuture;

  late final String? _sessionToken;

  late final String _sessionUrl;

  late final String? _sessionRole;

  String _statusFilter = 'all';

  // ========================================================
  // INITIALIZATION
  // ========================================================

  @override
  void initState() {
    super.initState();

    _sessionToken = AuthService.token;

    _sessionUrl = AuthService.baseUrl;

    _sessionRole =
        AuthService.currentUserRole;

    _listingsFuture =
        _fetchMyListings();
  }

  // ========================================================
  // CURRENT SESSION CHECK
  // ========================================================

  bool get _hasOwnerAccess {
    return AuthService.isBusinessOwner &&
        _sessionToken != null &&
        AuthService.token == _sessionToken &&
        AuthService.baseUrl == _sessionUrl &&
        AuthService.currentUserRole ==
            _sessionRole;
  }

  bool get _isVendor =>
      _sessionRole ==
      AuthService.roleVendorOwner;

  // ========================================================
  // FETCH AUTHENTICATED OWNER LISTINGS
  // ========================================================

  Future<List<Map<String, dynamic>>>
      _fetchMyListings() async {

    if (!_hasOwnerAccess) {
      throw Exception(
        'Business owner access required.',
      );
    }

    final response = await http
        .get(
          Uri.parse(
            '$_sessionUrl/owner/listings',
          ),

          headers: {
            'Authorization':
                'Bearer $_sessionToken',

            'Accept': 'application/json',
          },
        )
        .timeout(
          const Duration(seconds: 15),
        );

    if (!_hasOwnerAccess) {
      throw Exception(
        'Your account session has changed.',
      );
    }

    if (response.statusCode == 401) {
      throw Exception(
        'Session expired. Please log in again.',
      );
    }

    if (response.statusCode == 403) {
      throw Exception(
        'Your account does not have '
        'permission to access these listings.',
      );
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Unable to load listings '
        '(${response.statusCode}).',
      );
    }

    final decoded =
        jsonDecode(response.body);

    if (decoded is! Map) {
      throw Exception(
        'Invalid listing response.',
      );
    }

    final key = _isVendor
        ? 'vendors'
        : 'venues';

    final items = decoded[key];

    if (items is! List) {
      throw Exception(
        'Invalid listing data.',
      );
    }

    return items
        .whereType<Map>()
        .map(
          (item) =>
              Map<String, dynamic>.from(item),
        )
        .toList();
  }

  // ========================================================
  // REFRESH LISTINGS
  // ========================================================

  Future<void> _refreshListings() async {
    if (!mounted || !_hasOwnerAccess) {
      return;
    }

    final future =
        _fetchMyListings();

    setState(() {
      _listingsFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder will display the error.
    }
  }

  // ========================================================
  // APPROVAL STATUS HELPERS
  // ========================================================

  String _getStatus(
    Map<String, dynamic> item,
  ) {
    final status = (
      item['approval_status'] ?? 'unknown'
    ).toString().toLowerCase();

    if (
      status == 'approved' &&
      item['is_active'] == false
    ) {
      return 'disabled';
    }

    return status;
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Approved';

      case 'pending':
        return 'Pending';

      case 'rejected':
        return 'Rejected';

      case 'disabled':
        return 'Disabled';

      default:
        return 'Unknown';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return AppTheme.success;

      case 'pending':
        return AppTheme.warning;

      case 'rejected':
        return AppTheme.danger;

      case 'disabled':
        return AppTheme.textMuted;

      default:
        return AppTheme.textMuted;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'approved':
        return Icons.check_circle_outline;

      case 'pending':
        return Icons.schedule_rounded;

      case 'rejected':
        return Icons.cancel_outlined;

      case 'disabled':
        return Icons.visibility_off_outlined;

      default:
        return Icons.help_outline;
    }
  }

  String _statusDescription(String status) {
    switch (status) {
      case 'approved':
        return 'Your listing is published '
            'in the public directory.';

      case 'pending':
        return 'Waiting for administrator '
            'review and approval.';

      case 'rejected':
        return 'Your submission was not approved. '
            'Review your listing details '
            'before submitting again.';

      case 'disabled':
        return 'Your listing is currently '
            'hidden from the public directory.';

      default:
        return 'Listing status is unavailable.';
    }
  }

  // ========================================================
  // MAIN SCREEN
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          AppTheme.background,

      appBar: AppBar(
        backgroundColor:
            AppTheme.primaryDark,

        foregroundColor:
            Colors.white,

        elevation: 0,

        title: const Text(
          'My Listings',

          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),

        actions: [
          if (_hasOwnerAccess)
            IconButton(
              tooltip: 'Refresh listings',

              onPressed: () {
                _refreshListings();
              },

              icon: const Icon(
                Icons.refresh_rounded,
              ),
            ),

          const SizedBox(width: 8),
        ],
      ),

      body: !_hasOwnerAccess
          ? _buildAccessDenied()

          : FutureBuilder<
              List<Map<String, dynamic>>>(
              future: _listingsFuture,

              builder: (context, snapshot) {
                if (!_hasOwnerAccess) {
                  return _buildAccessDenied();
                }

                if (
                  snapshot.connectionState ==
                  ConnectionState.waiting
                ) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.primary,
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return _buildErrorState(
                    snapshot.error
                        .toString()
                        .replaceFirst(
                          'Exception: ',
                          '',
                        ),
                  );
                }

                final listings =
                    snapshot.data ?? [];

                final filtered =
                    _statusFilter == 'all'
                        ? listings
                        : listings.where(
                            (item) =>
                                _getStatus(item) ==
                                _statusFilter,
                          ).toList();

                return RefreshIndicator(
                  color: AppTheme.primary,

                  onRefresh:
                      _refreshListings,

                  child: LayoutBuilder(
                    builder:
                        (context, constraints) {

                      final isDesktop =
                          constraints.maxWidth
                              >= 900;

                      return ListView(
                        physics:
                            const AlwaysScrollableScrollPhysics(),

                        padding:
                            EdgeInsets.all(
                          isDesktop ? 28 : 16,
                        ),

                        children: [
                          Center(
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(
                                maxWidth: 1100,
                              ),

                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .stretch,

                                children: [
                                  _buildOwnerHeader(),

                                  const SizedBox(
                                    height: 20,
                                  ),

                                  _buildSummary(
                                    listings,
                                  ),

                                  const SizedBox(
                                    height: 20,
                                  ),

                                  _buildStatusFilters(),

                                  const SizedBox(
                                    height: 16,
                                  ),

                                  if (
                                    filtered.isEmpty
                                  )
                                    _buildEmptyState(
                                      hasListings:
                                          listings
                                              .isNotEmpty,
                                    )

                                  else
                                    ...filtered.map(
                                      (item) =>
                                          Padding(
                                        padding:
                                            const EdgeInsets
                                                .only(
                                          bottom: 12,
                                        ),

                                        child:
                                            _buildListingCard(
                                          item,
                                        ),
                                      ),
                                    ),

                                  const SizedBox(
                                    height: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
    );
  }

  // ========================================================
  // OWNER DASHBOARD HEADER
  // ========================================================

  Widget _buildOwnerHeader() {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        gradient:
            AppTheme.primaryGradient,

        borderRadius:
            BorderRadius.circular(20),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.12,
              ),

              borderRadius:
                  AppTheme.pillRadius,
            ),

            child: Text(
              _isVendor
                  ? 'VENDOR OWNER WORKSPACE'
                  : 'VENUE OWNER WORKSPACE',

              style: const TextStyle(
                color: AppTheme.gold,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
              ),
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Hello, '
            '${AuthService.currentUserName ?? "Business Owner"}',

            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _isVendor
                ? 'Track the approval status '
                    'of your submitted vendor businesses.'
                : 'Track the approval status '
                    'of your submitted event venues.',

            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Color(0xFFD4EAE4),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // LISTING STATUS SUMMARY
  // ========================================================

  Widget _buildSummary(
    List<Map<String, dynamic>> items,
  ) {
    final approved = items.where(
      (item) =>
          _getStatus(item) == 'approved',
    ).length;

    final pending = items.where(
      (item) =>
          _getStatus(item) == 'pending',
    ).length;

    final rejected = items.where(
      (item) =>
          _getStatus(item) == 'rejected',
    ).length;

    final disabled = items.where(
      (item) =>
          _getStatus(item) == 'disabled',
    ).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 850
                ? 5
                : constraints.maxWidth >= 480
                    ? 3
                    : 2;

        return GridView.count(
          crossAxisCount: columns,

          shrinkWrap: true,

          physics:
              const NeverScrollableScrollPhysics(),

          crossAxisSpacing: 10,

          mainAxisSpacing: 10,

          childAspectRatio:
              columns == 2 ? 1.6 : 1.5,

          children: [
            _buildSummaryCard(
              label: 'Total',
              count: items.length,
              icon: Icons.list_alt_rounded,
              color: AppTheme.primary,
            ),

            _buildSummaryCard(
              label: 'Approved',
              count: approved,
              icon: Icons.check_circle_outline,
              color: AppTheme.success,
            ),

            _buildSummaryCard(
              label: 'Pending',
              count: pending,
              icon: Icons.schedule_rounded,
              color: AppTheme.warning,
            ),

            _buildSummaryCard(
              label: 'Rejected',
              count: rejected,
              icon: Icons.cancel_outlined,
              color: AppTheme.danger,
            ),

            _buildSummaryCard(
              label: 'Disabled',
              count: disabled,
              icon: Icons.visibility_off_outlined,
              color: AppTheme.textMuted,
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryCard({
    required String label,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppTheme.surface,

        borderRadius:
            AppTheme.mediumRadius,

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: FittedBox(
        fit: BoxFit.scaleDown,

        alignment:
            Alignment.centerLeft,

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Icon(
              icon,
              color: color,
              size: 23,
            ),

            const SizedBox(height: 5),

            Text(
              '$count',

              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),

            Text(
              label,

              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // STATUS FILTERS
  // ========================================================

  Widget _buildStatusFilters() {
    const filters = {
      'all': 'All',
      'approved': 'Approved',
      'pending': 'Pending',
      'rejected': 'Rejected',
      'disabled': 'Disabled',
    };

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Text(
          _isVendor
              ? 'My Vendor Businesses'
              : 'My Event Venues',

          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
          ),
        ),

        const SizedBox(height: 12),

        Wrap(
          spacing: 8,

          runSpacing: 8,

          children: filters.entries.map(
            (entry) {
              final selected =
                  _statusFilter == entry.key;

              return ChoiceChip(
                label: Text(
                  entry.value,
                ),

                selected: selected,

                showCheckmark: false,

                selectedColor:
                    AppTheme.primary,

                backgroundColor:
                    AppTheme.surface,

                labelStyle: TextStyle(
                  color: selected
                      ? Colors.white
                      : AppTheme.textDark,

                  fontSize: 12,

                  fontWeight:
                      FontWeight.w600,
                ),

                side: BorderSide(
                  color: selected
                      ? AppTheme.primary
                      : AppTheme.border,
                ),

                onSelected: (_) {
                  setState(() {
                    _statusFilter =
                        entry.key;
                  });
                },
              );
            },
          ).toList(),
        ),
      ],
    );
  }

  // ========================================================
  // PORTABLE LISTING IMAGE URL
  // ========================================================

  String? _resolveImageUrl(
    dynamic rawValue,
  ) {
    final value =
        rawValue?.toString().trim() ?? '';

    if (value.isEmpty) {
      return null;
    }

    final uri = Uri.tryParse(value);

    if (uri == null) return null;

    if (
      uri.scheme == 'http' ||
      uri.scheme == 'https'
    ) {
      return value;
    }

    if (uri.hasScheme ||
        uri.hasAuthority) {
      return null;
    }

    return Uri.parse(
      '$_sessionUrl/',
    ).resolve(value).toString();
  }

  // ========================================================
  // LISTING CARD
  // ========================================================

  Widget _buildListingCard(
    Map<String, dynamic> item,
  ) {
    final name = (
      _isVendor
          ? item['business_name']
          : item['name']
    )?.toString() ?? 'Untitled Listing';

    final id = (
      _isVendor
          ? item['vendor_id']
          : item['venue_id']
    )?.toString() ?? '';

    final city =
        item['city']?.toString() ?? '';

    final province =
        item['province']?.toString() ?? '';

    final location = [
      city,
      province,
    ].where(
      (value) => value.trim().isNotEmpty,
    ).join(', ');

    final status =
        _getStatus(item);

    final statusColor =
        _statusColor(status);

    final imageUrl =
        _resolveImageUrl(
      item['image_url'],
    );

    final description =
        item['description']
            ?.toString()
            .trim() ?? '';

    final category =
        item['category']
            ?.toString()
            .replaceAll('_', ' ') ?? '';

    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: AppTheme.surface,

        borderRadius:
            BorderRadius.circular(16),

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              _buildListingImage(
                imageUrl,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      name,

                      maxLines: 2,

                      overflow:
                          TextOverflow.ellipsis,

                      style:
                          const TextStyle(
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w800,
                        color:
                            AppTheme.textDark,
                      ),
                    ),

                    const SizedBox(height: 5),

                    if (id.isNotEmpty)
                      Text(
                        'Listing ID: $id',

                        style:
                            const TextStyle(
                          fontSize: 11,
                          color:
                              AppTheme.textMuted,
                        ),
                      ),

                    if (_isVendor &&
                        category.isNotEmpty) ...[
                      const SizedBox(height: 4),

                      Text(
                        category,

                        style:
                            const TextStyle(
                          fontSize: 11,
                          fontWeight:
                              FontWeight.w600,
                          color:
                              AppTheme.primary,
                        ),
                      ),
                    ],

                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 5),

                      Row(
                        children: [
                          const Icon(
                            Icons
                                .location_on_outlined,

                            size: 14,

                            color:
                                AppTheme.textMuted,
                          ),

                          const SizedBox(
                            width: 4,
                          ),

                          Expanded(
                            child: Text(
                              location,

                              maxLines: 2,

                              overflow:
                                  TextOverflow
                                      .ellipsis,

                              style:
                                  const TextStyle(
                                fontSize: 11,
                                color:
                                    AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 8),

                    _buildStatusBadge(
                      status,
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (description.isNotEmpty) ...[
            const SizedBox(height: 12),

            Text(
              description,

              maxLines: 3,

              overflow:
                  TextOverflow.ellipsis,

              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],

          const SizedBox(height: 12),

          Container(
            padding:
                const EdgeInsets.all(10),

            decoration: BoxDecoration(
              color: statusColor.withValues(
                alpha: 0.08,
              ),

              borderRadius:
                  AppTheme.smallRadius,
            ),

            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Icon(
                  _statusIcon(status),

                  color: statusColor,

                  size: 17,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    _statusDescription(status),

                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: statusColor,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // LISTING IMAGE
  // ========================================================

  Widget _buildListingImage(
    String? imageUrl,
  ) {
    Widget placeholder() {
      return Container(
        width: 84,

        height: 88,

        alignment:
            Alignment.center,

        decoration: const BoxDecoration(
          color: AppTheme.primaryLight,
        ),

        child: Icon(
          _isVendor
              ? Icons.storefront_outlined
              : Icons.apartment_outlined,

          size: 30,

          color: AppTheme.primary,
        ),
      );
    }

    return ClipRRect(
      borderRadius:
          BorderRadius.circular(12),

      child: imageUrl == null
          ? placeholder()

          : Image.network(
              imageUrl,

              width: 84,

              height: 88,

              fit: BoxFit.cover,

              errorBuilder:
                  (context, error, stackTrace) {
                return placeholder();
              },

              loadingBuilder:
                  (context, child, progress) {
                if (progress == null) {
                  return child;
                }

                return placeholder();
              },
            ),
    );
  }

  // ========================================================
  // STATUS BADGE
  // ========================================================

  Widget _buildStatusBadge(
    String status,
  ) {
    final color =
        _statusColor(status);

    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),

      decoration: BoxDecoration(
        color: color.withValues(
          alpha: 0.10,
        ),

        borderRadius:
            AppTheme.pillRadius,

        border: Border.all(
          color: color.withValues(
            alpha: 0.20,
          ),
        ),
      ),

      child: Row(
        mainAxisSize:
            MainAxisSize.min,

        children: [
          Icon(
            _statusIcon(status),
            size: 13,
            color: color,
          ),

          const SizedBox(width: 5),

          Text(
            _statusLabel(status),

            style: TextStyle(
              fontSize: 10.5,
              fontWeight:
                  FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // EMPTY STATE
  // ========================================================

  Widget _buildEmptyState({
    required bool hasListings,
  }) {
    return Container(
      padding:
          const EdgeInsets.all(28),

      decoration: BoxDecoration(
        color: AppTheme.surface,

        borderRadius:
            BorderRadius.circular(18),

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Column(
        children: [
          const Icon(
            Icons.inventory_2_outlined,

            color: AppTheme.primary,

            size: 48,
          ),

          const SizedBox(height: 14),

          Text(
            hasListings
                ? 'No matching listings'
                : 'No listings yet',

            textAlign:
                TextAlign.center,

            style: const TextStyle(
              fontSize: 18,

              fontWeight:
                  FontWeight.w800,

              color:
                  AppTheme.textDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            hasListings
                ? 'Try selecting another status filter.'

                : _isVendor
                    ? 'Submit your vendor business '
                        'from the Vendors section. '
                        'Your submission will appear here.'

                    : 'Submit your event venue '
                        'from the Venues section. '
                        'Your submission will appear here.',

            textAlign:
                TextAlign.center,

            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 18),

          if (hasListings)
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _statusFilter = 'all';
                });
              },

              child: const Text(
                'Show All Listings',
              ),
            )

          else
            OutlinedButton.icon(
              onPressed: _refreshListings,

              icon: const Icon(
                Icons.refresh_rounded,
              ),

              label: const Text(
                'Refresh Listings',
              ),
            ),
        ],
      ),
    );
  }

  // ========================================================
  // ERROR STATE
  // ========================================================

  Widget _buildErrorState(
    String message,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding:
            const EdgeInsets.all(24),

        child: Column(
          mainAxisSize:
              MainAxisSize.min,

          children: [
            const Icon(
              Icons.cloud_off_outlined,

              color: AppTheme.danger,

              size: 48,
            ),

            const SizedBox(height: 14),

            const Text(
              'Unable to load listings',

              textAlign:
                  TextAlign.center,

              style: TextStyle(
                fontSize: 18,

                fontWeight:
                    FontWeight.w800,

                color:
                    AppTheme.textDark,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              message,

              textAlign:
                  TextAlign.center,

              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 18),

            ElevatedButton.icon(
              onPressed:
                  _refreshListings,

              icon: const Icon(
                Icons.refresh_rounded,
              ),

              label: const Text(
                'Try Again',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // UNAUTHORIZED ACCOUNT
  // ========================================================

  Widget _buildAccessDenied() {
    return Center(
      child: Padding(
        padding:
            const EdgeInsets.all(24),

        child: Column(
          mainAxisSize:
              MainAxisSize.min,

          children: [
            const Icon(
              Icons.lock_outline_rounded,

              color: AppTheme.danger,

              size: 48,
            ),

            const SizedBox(height: 14),

            const Text(
              'Access Restricted',

              style: TextStyle(
                fontSize: 20,

                fontWeight:
                    FontWeight.w800,

                color:
                    AppTheme.textDark,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'My Listings is available only '
              'to authenticated business owners.',

              textAlign:
                  TextAlign.center,

              style: TextStyle(
                fontSize: 13,

                color:
                    AppTheme.textMuted,
              ),
            ),

            const SizedBox(height: 18),

            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context)
                    .maybePop();
              },

              icon: const Icon(
                Icons.arrow_back_rounded,
              ),

              label: const Text(
                'Go Back',
              ),
            ),
          ],
        ),
      ),
    );
  }
}