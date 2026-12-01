import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/features/account/account_screen.dart';
import 'package:venue_vendor_finder/features/analytics/analytics_screen.dart';
import 'package:venue_vendor_finder/features/map/map_screen.dart';
import 'package:venue_vendor_finder/features/vendors/vendor_list_screen.dart';
import 'package:venue_vendor_finder/features/venues/venue_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  String _currentUserName = 'Loading...';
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
  // ACTIVE SCREEN ONLY
  //
  // Temporary debugging fix:
  // Do not mount or layout inactive screens.
  // ==========================================================

  Widget _buildActiveScreen() {
    switch (_selectedIndex) {
      case 0:
        return const VendorListScreen();

      case 1:
        return const VenueListScreen();

      case 2:
        return const MapScreen();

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
    _loadActiveUser();
  }

  // ==========================================================
  // ORIGINAL ACTIVE USER LOADING
  // ==========================================================

  Future<void> _loadActiveUser() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      String? fullName =
          prefs.getString('full_name') ??
          prefs.getString('fullName') ??
          prefs.getString('user_full_name') ??
          prefs.getString('name') ??
          prefs.getString('user_name');

      String? email =
          prefs.getString('user_email') ??
          prefs.getString('email');

      final userJsonStr =
          prefs.getString('user') ??
          prefs.getString('user_data');

      if (userJsonStr != null) {
        try {
          final Map<String, dynamic> userMap =
              jsonDecode(userJsonStr);

          fullName ??=
              userMap['full_name']?.toString() ??
              userMap['fullName']?.toString() ??
              userMap['name']?.toString() ??
              userMap['username']?.toString();

          email ??= userMap['email']?.toString();
        } catch (_) {}
      }

      final safeEmail = (email ?? '').trim();
      final safeName = (fullName ?? '').trim();

      final resolvedName = safeName.isNotEmpty
          ? safeName
          : (safeEmail.isNotEmpty &&
                  safeEmail.contains('@')
              ? safeEmail.split('@')[0]
              : 'Active User');

      if (!mounted) return;

      setState(() {
        _currentUserName = resolvedName;
        _currentUserEmail = safeEmail;
        _avatarInitial = _getInitials(resolvedName);
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        if (_currentUserName == 'Loading...') {
          _currentUserName = 'Active User';
          _avatarInitial = 'U';
        }
      });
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

  void _selectTab(int index) {
    if (index < 0 || index >= _labels.length) {
      return;
    }

    if (_selectedIndex == index) {
      _loadActiveUser();
      return;
    }

    // Close the keyboard when switching tabs.
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _selectedIndex = index;
    });

    _loadActiveUser();
  }

  // ==========================================================
  // RESPONSIVE HOME SCREEN
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppTheme.primaryDark,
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
            backgroundColor: AppTheme.background,

            resizeToAvoidBottomInset: true,

            // ==============================================
            // SAFE AREA FIX RETAINED
            // ==============================================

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
                      // Keep a stable sidebar position
                      // during desktop/mobile resizing.
                      SizedBox(
                        width: isDesktop
                            ? (expandedSidebar ? 220 : 96)
                            : 0,

                        child: isDesktop
                            ? _buildDesktopSidebar(
                                expanded: expandedSidebar,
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
                              CrossAxisAlignment.stretch,

                          children: [
                            _buildHeader(
                              isMobile: isMobile,
                            ),

                            // ==============================
                            // IMPORTANT DEBUGGING FIX
                            //
                            // No IndexedStack.
                            // Only mount the selected tab.
                            // ==============================

                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey<int>(
                                  _selectedIndex,
                                ),

                                child: _buildActiveScreen(),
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
          // Hide the footer on short desktop windows.
          final showFooter =
              expanded && constraints.maxHeight >= 600;

          // Allow the entire sidebar to scroll on
          // unusually short windows.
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

                  children: _buildSidebarItems(
                    expanded,
                  ),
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

  List<Widget> _buildSidebarItems(bool expanded) {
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
    ];
  }

  // ==========================================================
  // SIDEBAR HEADING
  // NO COMPANY LOGO
  // ==========================================================

  Widget _buildSidebarHeading(bool expanded) {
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

    return const Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        28,
        20,
        22,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Text(
            'Venue Vendor\nFinder',

            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.7,
            ),
          ),

          SizedBox(height: 9),

          Text(
            'CARAGA REGION',

            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),

          SizedBox(height: 22),

          Divider(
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
    final selected = _selectedIndex == index;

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

            borderRadius: AppTheme.mediumRadius,

            hoverColor: Colors.white.withValues(
              alpha: 0.06,
            ),

            child: AnimatedContainer(
              duration: const Duration(
                milliseconds: 180,
              ),

              curve: Curves.easeOut,

              constraints: const BoxConstraints(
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

                borderRadius: AppTheme.mediumRadius,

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
                                TextOverflow.ellipsis,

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
                            Icons.chevron_right_rounded,
                            color: AppTheme.primary,
                            size: 18,
                          ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,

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
                              TextOverflow.ellipsis,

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
        horizontal: isMobile ? 16 : 24,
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

              mainAxisSize: MainAxisSize.min,

              children: [
                Text(
                  'Venue Vendor Finder',

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobile ? 17 : 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'CARAGA REGION',

                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB5D8CC),
                    letterSpacing: 1.3,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          _buildUserProfile(
            isMobile: isMobile,
          ),
        ],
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
      message: 'My account',

      child: Material(
        color: Colors.transparent,

        child: InkWell(
          onTap: () => _selectTab(4),

          borderRadius: AppTheme.pillRadius,

          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 5 : 9,
              vertical: 5,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.07,
              ),

              borderRadius: AppTheme.pillRadius,

              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.12,
                ),
              ),
            ),

            child: Row(
              mainAxisSize: MainAxisSize.min,

              children: [
                CircleAvatar(
                  radius: isMobile ? 18 : 19,

                  backgroundColor:
                      AppTheme.primaryLight,

                  child: Text(
                    _avatarInitial,

                    maxLines: 1,

                    style: const TextStyle(
                      color: AppTheme.primaryDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),

                if (!isMobile) ...[
                  const SizedBox(width: 10),

                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 170,
                    ),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      mainAxisSize: MainAxisSize.min,

                      children: [
                        Text(
                          _currentUserName,

                          maxLines: 1,

                          overflow:
                              TextOverflow.ellipsis,

                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 3),

                        Text(
                          _currentUserEmail.isNotEmpty
                              ? _currentUserEmail
                              : 'My account',

                          maxLines: 1,

                          overflow:
                              TextOverflow.ellipsis,

                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFFB5D8CC),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 6),

                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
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
          backgroundColor: AppTheme.primaryDark,

          surfaceTintColor: Colors.transparent,

          indicatorColor: AppTheme.primaryLight,

          indicatorShape: const RoundedRectangleBorder(
            borderRadius: AppTheme.mediumRadius,
          ),

          elevation: 0,
          height: 68,

          labelTextStyle:
              WidgetStateProperty.resolveWith<TextStyle>(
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
              WidgetStateProperty.resolveWith<IconThemeData>(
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

          backgroundColor: AppTheme.primaryDark,

          indicatorColor: AppTheme.primaryLight,

          surfaceTintColor: Colors.transparent,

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