import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/auth/login_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _items = [];

  bool _loading = false;
  bool _loggingOut = false;
  bool _needsRefresh = false;

  String? _error;
  String? _busyId;

  String _typeFilter = 'all';
  String _statusFilter = 'all';
  String _searchQuery = '';

  static const _pendingColor = Color(0xFF956023);
  static const _disabledColor = Color(0xFF64748B);
  static const _venueColor = Color(0xFF4F46A5);

  bool get _locked =>
      _loading || _loggingOut || _busyId != null;

  bool get _canModerate =>
      !_locked && !_needsRefresh && _error == null;

  @override
  void initState() {
    super.initState();
    _fetchSubmissions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================================
  // ADMIN API AUTHENTICATION
  // ==========================================================

  Map<String, String> _headers({bool json = false}) {
    final token = AuthService.token;

    if (token == null || token.trim().isEmpty) {
      throw Exception(
        'No active session. Please log in again.',
      );
    }

    return {
      'Authorization': 'Bearer $token',
      if (json) 'Content-Type': 'application/json',
    };
  }

  void _checkResponse(
    http.Response response,
    String action,
  ) {
    if (response.statusCode == 401 ||
        response.statusCode == 403) {
      throw Exception(
        'Admin access required. Please log in again.',
      );
    }

    if (response.statusCode != 200) {
      throw Exception(
        '$action failed (${response.statusCode}).',
      );
    }
  }

  // ==========================================================
  // FETCH ADMIN SUBMISSIONS
  // ==========================================================

  Future<void> _fetchSubmissions() async {
    if (!mounted || _locked) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await http
          .get(
            Uri.parse(
              '${AuthService.baseUrl}/admin/submissions',
            ),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 15));

      _checkResponse(response, 'Load submissions');

      final decoded =
          jsonDecode(response.body) as List<dynamic>;

      final items = decoded
          .map(
            (item) =>
                Map<String, dynamic>.from(item as Map),
          )
          .toList();

      if (!mounted) return;

      setState(() {
        _items = items;
        _needsRefresh = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _items = [];
        _error = _errorMessage(e);
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _errorMessage(Object error) {
    return error.toString().replaceFirst(
      'Exception: ',
      '',
    );
  }

  void _notify(
    String message, {
    Color color = AppTheme.primary,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ==========================================================
  // LISTING DATA HELPERS
  // ==========================================================

  String _value(
    dynamic value, [
    String fallback = '',
  ]) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _type(Map<String, dynamic> item) {
    return _value(item['entity_type']).toLowerCase();
  }

  String _id(Map<String, dynamic> item) {
    return _value(item['entity_id']);
  }

  String _key(Map<String, dynamic> item) {
    return '${_type(item)}:${_id(item)}';
  }

  String _name(Map<String, dynamic> item) {
    return _value(item['name'], 'Unnamed listing');
  }

  bool _validListing(Map<String, dynamic> item) {
    return (_type(item) == 'vendor' ||
            _type(item) == 'venue') &&
        _id(item).isNotEmpty;
  }

  String _listingStatus(Map<String, dynamic> item) {
    final approval = _value(
      item['approval_status'],
      'unknown',
    ).toLowerCase();

    if (approval == 'approved') {
      return item['is_active'] == true
          ? 'active'
          : 'disabled';
    }

    if (approval == 'pending' ||
        approval == 'rejected') {
      return approval;
    }

    return 'unknown';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'active':
        return AppTheme.success;
      case 'pending':
        return _pendingColor;
      case 'rejected':
        return AppTheme.danger;
      default:
        return _disabledColor;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'active':
        return 'LIVE';
      case 'pending':
        return 'PENDING APPROVAL';
      case 'rejected':
        return 'REJECTED';
      case 'disabled':
        return 'DISABLED';
      default:
        return 'UNKNOWN';
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'active':
        return Icons.check_circle_outline;
      case 'pending':
        return Icons.pending_actions_rounded;
      case 'rejected':
        return Icons.cancel_outlined;
      case 'disabled':
        return Icons.visibility_off_outlined;
      default:
        return Icons.help_outline_rounded;
    }
  }

  // ==========================================================
  // CONFIRMATION DIALOG
  // ==========================================================

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    required IconData icon,
    required Color color,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          scrollable: true,
          backgroundColor: AppTheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.extraLargeRadius,
          ),
          title: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 34,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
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
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  // ==========================================================
  // ADMIN ACTION GUARD
  // ==========================================================

  Future<void> _runAction(
    Map<String, dynamic> item, {
    required String title,
    required String message,
    required String confirmLabel,
    required IconData icon,
    required Color color,
    required Future<void> Function() action,
  }) async {
    if (!_canModerate || !_validListing(item)) return;

    setState(() => _busyId = _key(item));

    try {
      final confirmed = await _confirmAction(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        icon: icon,
        color: color,
      );

      if (!mounted || !confirmed) return;

      await action();
    } catch (e) {
      if (!mounted) return;

      setState(() => _needsRefresh = true);

      _notify(
        '${_errorMessage(e)} '
        'Refresh submissions before trying again.',
        color: AppTheme.danger,
      );
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  void _updateListing(
    String key,
    Map<String, dynamic> changes,
  ) {
    if (!mounted) return;

    setState(() {
      for (final item in _items) {
        if (_key(item) == key) {
          item.addAll(changes);
        }
      }
    });
  }

  // ==========================================================
  // APPROVE / REJECT SUBMISSIONS
  // ==========================================================

  Future<void> _decide(
    Map<String, dynamic> item,
    String decision,
  ) async {
    if (_listingStatus(item) != 'pending') return;

    if (decision != 'approved' &&
        decision != 'rejected') {
      return;
    }

    final approve = decision == 'approved';
    final type = _type(item);
    final id = _id(item);
    final name = _name(item);

    await _runAction(
      item,
      title: approve
          ? 'Approve submission?'
          : 'Reject submission?',
      message: approve
          ? 'Approve "$name"?\n\n'
              'This listing will become visible in '
              'the public directory and map.'
          : 'Reject "$name"?\n\n'
              'This submission will remain hidden '
              'from the public directory and map.',
      confirmLabel: approve ? 'Approve' : 'Reject',
      icon: approve
          ? Icons.check_circle_outline
          : Icons.cancel_outlined,
      color: approve
          ? AppTheme.success
          : AppTheme.danger,
      action: () async {
        final response = await http
            .patch(
              Uri.parse(
                '${AuthService.baseUrl}'
                '/admin/submissions/$type/'
                '${Uri.encodeComponent(id)}/decision',
              ),
              headers: _headers(json: true),
              body: jsonEncode({
                'decision': decision,
              }),
            )
            .timeout(const Duration(seconds: 15));

        _checkResponse(response, 'Review submission');

        final body = jsonDecode(response.body)
            as Map<String, dynamic>;

        if (body['approval_status'] is! String ||
            body['is_active'] is! bool) {
          throw Exception(
            'Unexpected submission response.',
          );
        }

        if (!mounted) return;

        _updateListing(
          '$type:$id',
          {
            'approval_status': body['approval_status'],
            'is_active': body['is_active'],
          },
        );

        _notify(
          approve
              ? '$name approved successfully.'
              : '$name rejected successfully.',
          color: approve
              ? AppTheme.success
              : AppTheme.danger,
        );
      },
    );
  }

  // ==========================================================
  // ENABLE / DISABLE LISTING
  // ==========================================================

  Future<void> _toggleActive(
    Map<String, dynamic> item,
  ) async {
    final status = _listingStatus(item);

    if (status != 'active' &&
        status != 'disabled') {
      return;
    }

    final type = _type(item);
    final id = _id(item);
    final name = _name(item);
    final disabling = status == 'active';

    await _runAction(
      item,
      title: disabling
          ? 'Disable listing?'
          : 'Enable listing?',
      message: disabling
          ? 'Hide "$name" from the public directory '
              'and map?\n\n'
              'You can enable it again later.'
          : 'Make "$name" visible again in '
              'the public directory and map?',
      confirmLabel: disabling ? 'Disable' : 'Enable',
      icon: disabling
          ? Icons.visibility_off_outlined
          : Icons.visibility_outlined,
      color: disabling
          ? _pendingColor
          : AppTheme.success,
      action: () async {
        final collection =
            type == 'vendor' ? 'vendors' : 'venues';

        final response = await http
            .patch(
              Uri.parse(
                '${AuthService.baseUrl}/admin/'
                '$collection/${Uri.encodeComponent(id)}/toggle',
              ),
              headers: _headers(),
            )
            .timeout(const Duration(seconds: 10));

        _checkResponse(response, 'Update listing');

        final body = jsonDecode(response.body)
            as Map<String, dynamic>;

        final newActive = body['is_active'];

        if (newActive is! bool) {
          throw Exception(
            'Unexpected listing status response.',
          );
        }

        if (!mounted) return;

        _updateListing(
          '$type:$id',
          {'is_active': newActive},
        );

        _notify(
          '$name is now '
          '${newActive ? 'enabled' : 'disabled'}.',
          color: newActive
              ? AppTheme.success
              : _pendingColor,
        );
      },
    );
  }

  // ==========================================================
  // PERMANENT DELETE
  // ==========================================================

  Future<void> _confirmAndDelete(
    Map<String, dynamic> item,
  ) async {
    final status = _listingStatus(item);

    if (status == 'pending') return;

    final type = _type(item);
    final id = _id(item);
    final name = _name(item);

    await _runAction(
      item,
      title: 'Delete permanently?',
      message: 'Delete "$name" ($id)?\n\n'
          'This is a permanent database action. '
          'Associated reviews may also be deleted. '
          'This action cannot be undone.',
      confirmLabel: 'Delete Permanently',
      icon: Icons.delete_forever_outlined,
      color: AppTheme.danger,
      action: () async {
        final collection =
            type == 'vendor' ? 'vendors' : 'venues';

        final response = await http
            .delete(
              Uri.parse(
                '${AuthService.baseUrl}/admin/'
                '$collection/${Uri.encodeComponent(id)}',
              ),
              headers: _headers(),
            )
            .timeout(const Duration(seconds: 10));

        _checkResponse(response, 'Delete listing');

        if (!mounted) return;

        setState(() {
          _items.removeWhere(
            (entry) => _key(entry) == '$type:$id',
          );
        });

        _notify(
          '$name deleted successfully.',
          color: AppTheme.danger,
        );
      },
    );
  }

  // ==========================================================
  // ADMIN LOGOUT
  // ==========================================================

  Future<void> _logout() async {
    if (_locked) return;

    setState(() => _loggingOut = true);

    try {
      final confirmed = await _confirmAction(
        title: 'Log out of Admin Panel?',
        message: 'You will need to sign in again '
            'to manage submissions and listings.',
        confirmLabel: 'Log Out',
        icon: Icons.logout_rounded,
        color: AppTheme.danger,
      );

      if (!mounted || !confirmed) return;

      await AuthService.logout();

      if (!mounted) return;

      final route = ModalRoute.of(context);

      if (route != null && !route.isCurrent) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (_) => false,
      );
    } catch (_) {
      _notify(
        'Unable to complete logout. Please try again.',
        color: AppTheme.danger,
      );
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  // ==========================================================
  // SEARCH AND FILTERS
  // ==========================================================

  List<Map<String, dynamic>> get _filteredItems {
    final query = _searchQuery.trim().toLowerCase();

    final filtered = _items.where((item) {
      if (_typeFilter != 'all' &&
          _type(item) != _typeFilter) {
        return false;
      }

      if (_statusFilter != 'all' &&
          _listingStatus(item) != _statusFilter) {
        return false;
      }

      if (query.isEmpty) return true;

      final searchText = [
        item['name'],
        item['entity_id'],
        item['city'],
        item['province'],
        item['subtitle'],
        item['submitted_by_name'],
        item['submitted_by_email'],
      ].map((value) => _value(value))
          .join(' ')
          .toLowerCase();

      return searchText.contains(query);
    }).toList();

    filtered.sort((a, b) {
      final aDate = DateTime.tryParse(
        _value(a['created_at']),
      );
      final bDate = DateTime.tryParse(
        _value(b['created_at']),
      );

      if (aDate == null && bDate == null) {
        return _key(a).compareTo(_key(b));
      }

      if (aDate == null) return 1;
      if (bDate == null) return -1;

      final order = bDate.compareTo(aDate);

      return order == 0
          ? _key(a).compareTo(_key(b))
          : order;
    });

    return filtered;
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _typeFilter = 'all';
      _statusFilter = 'all';
      _searchQuery = '';
    });

    FocusScope.of(context).unfocus();
  }

  int _countStatus(String status) {
    return _items.where(
      (item) => _listingStatus(item) == status,
    ).length;
  }

  // ==========================================================
  // DATE AND TIME GROUPING
  // ==========================================================

  String _dateGroupLabel(dynamic value) {
    final date = DateTime.tryParse(
      _value(value),
    )?.toLocal();

    if (date == null) {
      return 'Seed / Legacy or Undated Data';
    }

    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final yesterday = DateTime(
      now.year,
      now.month,
      now.day - 1,
    );

    final itemDay = DateTime(
      date.year,
      date.month,
      date.day,
    );

    if (itemDay == today) return 'Today';
    if (itemDay == yesterday) return 'Yesterday';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year}';
  }

  String _formatTime(dynamic value) {
    final date = DateTime.tryParse(
      _value(value),
    )?.toLocal();

    if (date == null) return 'Time unavailable';

    final hour =
        date.hour % 12 == 0 ? 12 : date.hour % 12;

    final minute =
        date.minute.toString().padLeft(2, '0');

    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Map<String, List<Map<String, dynamic>>> _groupByDate(
    List<Map<String, dynamic>> items,
  ) {
    final groups =
        <String, List<Map<String, dynamic>>>{};

    for (final item in items) {
      final date = _dateGroupLabel(item['created_at']);

      groups.putIfAbsent(date, () => []).add(item);
    }

    return groups;
  }

  // ==========================================================
  // MAIN RESPONSIVE ADMIN SCREEN
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final grouped = _groupByDate(filtered);

    return Scaffold(
      backgroundColor: AppTheme.background,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 800;

            return CustomScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              physics:
                  const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _buildHeader(compact),
                ),

                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 14 : 26,
                    20,
                    compact ? 14 : 26,
                    12,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      children: [
                        _buildSummaryCards(),

                        const SizedBox(height: 18),

                        _buildControls(),

                        const SizedBox(height: 18),

                        if (_needsRefresh) ...[
                          _buildRefreshWarning(),
                          const SizedBox(height: 16),
                        ],

                        _buildResultsHeading(
                          filtered.length,
                        ),
                      ],
                    ),
                  ),
                ),

                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 14 : 26,
                    0,
                    compact ? 14 : 26,
                    28,
                  ),
                  sliver: _buildSubmissionSliver(grouped),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ==========================================================
  // UPDATED ADMIN HEADER
  //
  // Admin name, refresh and logout are now aligned
  // at the far right of the header.
  // ==========================================================

  Widget _buildHeader(bool compact) {
    return Container(
      width: double.infinity,

      padding: EdgeInsets.all(
        compact ? 18 : 28,
      ),

      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              // ADMIN ICON - LEFT SIDE
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: 0.12,
                  ),
                  borderRadius: AppTheme.mediumRadius,
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: AppTheme.gold,
                  size: 28,
                ),
              ),

              // Push all remaining controls to the right.
              const Spacer(),

              // ==========================================
              // ADMIN PROFILE - RIGHT SIDE
              // ==========================================

              if (!compact) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(
                      alpha: 0.08,
                    ),
                    borderRadius: AppTheme.pillRadius,
                    border: Border.all(
                      color: Colors.white.withValues(
                        alpha: 0.15,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        color: AppTheme.gold,
                        size: 19,
                      ),

                      const SizedBox(width: 8),

                      // Bounded width instead of Flexible.
                      // Prevents the name from occupying
                      // half of the header's remaining space.
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 220,
                        ),
                        child: Text(
                          AuthService.currentUserName ??
                              'Admin',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),
              ],

              // REFRESH BUTTON - RIGHT SIDE
              IconButton(
                tooltip: 'Refresh submissions',

                onPressed:
                    _locked ? null : _fetchSubmissions,

                icon: const Icon(
                  Icons.refresh_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),

              const SizedBox(width: 4),

              // LOGOUT BUTTON - FAR RIGHT
              IconButton(
                tooltip: 'Log out',

                onPressed: _locked ? null : _logout,

                icon: const Icon(
                  Icons.logout_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          const Text(
            'CARAGA ADMINISTRATION',
            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            'Admin Moderation Panel',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 25 : 34,
              fontWeight: FontWeight.w900,
              height: 1.2,
              letterSpacing: -0.7,
            ),
          ),

          const SizedBox(height: 9),

          const Text(
            'Review submissions, manage regional listings '
            'and control their public visibility.',
            style: TextStyle(
              color: Color(0xFFD4EAE4),
              fontSize: 13,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 17),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _headerChip(
                Icons.admin_panel_settings_outlined,
                'Admin Workspace',
              ),
              _headerChip(
                Icons.location_on_outlined,
                'Caraga Region',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerChip(
    IconData icon,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: AppTheme.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: AppTheme.gold,
            size: 15,
          ),

          const SizedBox(width: 6),

          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE ADMIN KPI CARDS
  // ==========================================================

  Widget _buildSummaryCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 1100
            ? 5
            : width >= 700
                ? 3
                : width >= 280
                    ? 2
                    : 1;

        const gap = 12.0;

        final cardWidth =
            (width - gap * (columns - 1)) / columns;

        final cards = [
          _kpiCard(
            'Total Entries',
            _items.length,
            Icons.inventory_2_outlined,
            AppTheme.primary,
            'All listings',
          ),
          _kpiCard(
            'Active (Live)',
            _countStatus('active'),
            Icons.check_circle_outline,
            AppTheme.success,
            'Publicly visible',
            filter: 'active',
          ),
          _kpiCard(
            'Pending Approval',
            _countStatus('pending'),
            Icons.pending_actions_rounded,
            _pendingColor,
            'Awaiting decision',
            filter: 'pending',
          ),
          _kpiCard(
            'Rejected',
            _countStatus('rejected'),
            Icons.cancel_outlined,
            AppTheme.danger,
            'Not approved',
            filter: 'rejected',
          ),
          _kpiCard(
            'Disabled',
            _countStatus('disabled'),
            Icons.visibility_off_outlined,
            _disabledColor,
            'Hidden listings',
            filter: 'disabled',
          ),
        ];

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: card,
              ),
          ],
        );
      },
    );
  }

  Widget _kpiCard(
    String label,
    int count,
    IconData icon,
    Color color,
    String subtitle, {
    String filter = 'all',
  }) {
    final selected = _statusFilter == filter;

    return Container(
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 18,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppTheme.mediumRadius,
        child: InkWell(
          borderRadius: AppTheme.mediumRadius,
          onTap: _loading
              ? null
              : () {
                  setState(() => _statusFilter = filter);
                },
          child: Container(
            constraints: const BoxConstraints(
              minHeight: 142,
            ),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: AppTheme.mediumRadius,
              border: Border.all(
                color: selected
                    ? color
                    : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color.withValues(
                          alpha: 0.10,
                        ),
                        borderRadius: AppTheme.smallRadius,
                      ),
                      child: Icon(
                        icon,
                        color: color,
                        size: 20,
                      ),
                    ),

                    const Spacer(),

                    if (selected)
                      Icon(
                        Icons.check_circle_rounded,
                        size: 15,
                        color: color,
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                Text(
                  _loading || _error != null
                      ? '—'
                      : '$count',
                  style: TextStyle(
                    color: color,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10.5,
                    height: 1.4,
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
  // SEARCH AND FILTER CONTROLS
  // ==========================================================

  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Manage Submissions',
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              TextButton(
                onPressed: _clearFilters,
                child: const Text('Clear'),
              ),
            ],
          ),

          const Text(
            'Search and filter venue and vendor records.',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11.5,
            ),
          ),

          const SizedBox(height: 16),

          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _searchQuery = value);
            },
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText:
                  'Search name, ID, city or submitter...',
              hintStyle: const TextStyle(fontSize: 12),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.primary,
              ),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                      ),
                    ),
              filled: true,
              fillColor: AppTheme.surfaceContainerLow,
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
                  width: 1.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'Listing Type',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterChip(
                'All Types',
                _typeFilter == 'all',
                () => setState(
                  () => _typeFilter = 'all',
                ),
              ),
              _filterChip(
                'Vendors',
                _typeFilter == 'vendor',
                () => setState(
                  () => _typeFilter = 'vendor',
                ),
              ),
              _filterChip(
                'Venues',
                _typeFilter == 'venue',
                () => setState(
                  () => _typeFilter = 'venue',
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Text(
            'Listing Status',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _statusFilterChip('All Status', 'all'),
              _statusFilterChip(
                'Pending (${_countStatus('pending')})',
                'pending',
              ),
              _statusFilterChip('Active', 'active'),
              _statusFilterChip('Rejected', 'rejected'),
              _statusFilterChip('Disabled', 'disabled'),

              if (_countStatus('unknown') > 0)
                _statusFilterChip('Unknown', 'unknown'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusFilterChip(
    String label,
    String value,
  ) {
    return _filterChip(
      label,
      _statusFilter == value,
      () => setState(() => _statusFilter = value),
    );
  }

  Widget _filterChip(
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppTheme.primary,
      backgroundColor: AppTheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      labelStyle: TextStyle(
        color: selected
            ? Colors.white
            : AppTheme.primary,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(
        color: selected
            ? AppTheme.primary
            : AppTheme.border,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: AppTheme.pillRadius,
      ),
      onSelected: (_) => onTap(),
    );
  }

  // ==========================================================
  // RESULTS HEADER
  // ==========================================================

  Widget _buildResultsHeading(int count) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Submission Records',
            style: TextStyle(
              color: AppTheme.textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        if (!_loading && _error == null)
          _badge(
            '$count results',
            AppTheme.primary,
          ),
      ],
    );
  }

  Widget _buildRefreshWarning() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.goldLight,
        borderRadius: AppTheme.mediumRadius,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Text(
            'Refresh required',
            style: TextStyle(
              color: _pendingColor,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'The previous request may have reached '
            'the server. Reload the current listing '
            'statuses before performing another action.',
            style: TextStyle(
              color: AppTheme.textBody,
              fontSize: 12,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed:
                _locked ? null : _fetchSubmissions,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh Submissions'),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // LAZY SUBMISSIONS LIST
  // ==========================================================

  Widget _buildSubmissionSliver(
    Map<String, List<Map<String, dynamic>>> grouped,
  ) {
    if (_loading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(36),
          child: Column(
            children: [
              CircularProgressIndicator(
                color: AppTheme.primary,
              ),
              SizedBox(height: 16),
              Text(
                'Loading admin submissions...',
                style: TextStyle(
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return SliverToBoxAdapter(
        child: _buildEmptyPanel(
          icon: Icons.cloud_off_rounded,
          title: 'Submissions Unavailable',
          message: _error!,
          action: OutlinedButton.icon(
            onPressed:
                _locked ? null : _fetchSubmissions,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
          ),
        ),
      );
    }

    if (grouped.isEmpty) {
      return SliverToBoxAdapter(
        child: _buildEmptyPanel(
          icon: Icons.inbox_outlined,
          title: 'No submissions found',
          message: 'Try changing your search or filters.',
          action: OutlinedButton(
            onPressed: _clearFilters,
            child: const Text('Clear Filters'),
          ),
        ),
      );
    }

    final rows = <Object>[];

    for (final entry in grouped.entries) {
      rows.add(entry.key);
      rows.addAll(entry.value);
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final row = rows[index];

          if (row is String) {
            return _buildDateHeader(
              row,
              grouped[row]!.length,
            );
          }

          final item = row as Map<String, dynamic>;

          return KeyedSubtree(
            key: ValueKey(_key(item)),
            child: _buildSubmissionCard(item),
          );
        },
        childCount: rows.length,
      ),
    );
  }

  Widget _buildEmptyPanel({
    required IconData icon,
    required String title,
    required String message,
    required Widget action,
  }) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: AppTheme.primary,
            size: 45,
          ),

          const SizedBox(height: 14),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textDark,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 18),

          action,
        ],
      ),
    );
  }

  // ==========================================================
  // DATE GROUP HEADER
  // ==========================================================

  Widget _buildDateHeader(
    String label,
    int count,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        2, 15, 2, 10,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            color: AppTheme.primary,
            size: 17,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textDark,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          _badge('$count', AppTheme.primary),
        ],
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE SUBMISSION CARD
  // ==========================================================

  Widget _buildSubmissionCard(
    Map<String, dynamic> item,
  ) {
    final status = _listingStatus(item);
    final color = _statusColor(status);
    final type = _type(item);
    final isBusy = _busyId == _key(item);

    final background = status == 'pending'
        ? const Color(0xFFFFFBEE)
        : status == 'rejected'
            ? const Color(0xFFFFF5F5)
            : AppTheme.surface;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppTheme.largeRadius,
        border: Border.all(
          color: color.withValues(alpha: 0.22),
        ),
        boxShadow: AppTheme.softShadow,
      ),
      clipBehavior: Clip.antiAlias,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 4,
            child: ColoredBox(color: color),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide =
                    constraints.maxWidth >= 850;

                final information = _buildListingInfo(
                  item,
                  status,
                  type,
                );

                final actions = _buildSubmissionActions(
                  item,
                  status,
                  isBusy,
                );

                if (wide) {
                  return Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.center,
                    children: [
                      Expanded(child: information),

                      const SizedBox(width: 20),

                      SizedBox(
                        width: 280,
                        child: actions,
                      ),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    information,

                    const SizedBox(height: 12),

                    const Divider(
                      height: 1,
                      color: AppTheme.borderLight,
                    ),

                    const SizedBox(height: 12),

                    actions,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // LISTING INFORMATION
  // ==========================================================

  Widget _buildListingInfo(
    Map<String, dynamic> item,
    String status,
    String type,
  ) {
    final typeColor = type == 'vendor'
        ? AppTheme.primary
        : type == 'venue'
            ? _venueColor
            : _disabledColor;

    final subtitle = _value(item['subtitle']);
    final city = _value(item['city']);
    final province = _value(item['province']);

    final location = [
      city,
      province,
    ].where(
      (part) => part.isNotEmpty,
    ).join(', ');

    final description = [
      subtitle,
      location,
    ].where(
      (part) => part.isNotEmpty,
    ).join(' • ');

    final submitter = _value(
      item['submitted_by_name'],
      'Seed / System or unknown',
    );

    final email = _value(item['submitted_by_email']);

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          crossAxisAlignment:
              WrapCrossAlignment.center,
          children: [
            _badge(
              '${type.toUpperCase()} • ${_id(item)}',
              typeColor,
            ),

            _badge(
              _statusLabel(status),
              _statusColor(status),
              icon: _statusIcon(status),
            ),

            Text(
              _formatTime(item['created_at']),
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: typeColor.withValues(alpha: 0.10),
                borderRadius: AppTheme.smallRadius,
              ),
              child: Icon(
                type == 'vendor'
                    ? Icons.storefront_outlined
                    : Icons.villa_outlined,
                color: typeColor,
                size: 23,
              ),
            ),

            const SizedBox(width: 11),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    _name(item),
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),

                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 5),

                    Text(
                      description,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 13),

        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerLow,
            borderRadius: AppTheme.smallRadius,
          ),
          child: Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.person_outline_rounded,
                color: AppTheme.primary,
                size: 18,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Submitted by',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      submitter,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 3),

                      Text(
                        email,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 5),

        TextButton.icon(
          onPressed: _locked
              ? null
              : () => _showDetails(item),
          icon: const Icon(
            Icons.info_outline_rounded,
            size: 18,
          ),
          label: const Text('View Details'),
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primary,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // ADMIN MODERATION ACTIONS
  // ==========================================================

  Widget _buildSubmissionActions(
    Map<String, dynamic> item,
    String status,
    bool isBusy,
  ) {
    if (isBusy) {
      return const Padding(
        padding: EdgeInsets.all(10),
        child: Row(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                color: AppTheme.primary,
                strokeWidth: 2,
              ),
            ),

            SizedBox(width: 10),

            Flexible(
              child: Text(
                'Moderation action in progress...',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final enabled =
        _canModerate && _validListing(item);

    if (status == 'pending') {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        children: [
          ElevatedButton.icon(
            onPressed: enabled
                ? () => _decide(item, 'approved')
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.success,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 44),
            ),
            icon: const Icon(
              Icons.check_rounded,
              size: 17,
            ),
            label: const Text('Approve'),
          ),

          OutlinedButton.icon(
            onPressed: enabled
                ? () => _decide(item, 'rejected')
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.danger,
              minimumSize: const Size(0, 44),
            ),
            icon: const Icon(
              Icons.close_rounded,
              size: 17,
            ),
            label: const Text('Reject'),
          ),
        ],
      );
    }

    final canToggle =
        status == 'active' || status == 'disabled';

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment:
          WrapCrossAlignment.center,
      children: [
        if (canToggle)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                status == 'active'
                    ? 'Enabled'
                    : 'Disabled',
                style: TextStyle(
                  color: _statusColor(status),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(width: 6),

              Switch(
                value: status == 'active',
                activeThumbColor: AppTheme.primary,
                onChanged: enabled
                    ? (_) => _toggleActive(item)
                    : null,
              ),
            ],
          ),

        if (status != 'unknown')
          OutlinedButton.icon(
            onPressed: enabled
                ? () => _confirmAndDelete(item)
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.danger,
            ),
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
            ),
            label: const Text('Delete'),
          ),

        if (status == 'unknown')
          const Text(
            'Unknown status. Refresh to verify.',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11,
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // STATUS BADGES
  // ==========================================================

  Widget _badge(
    String label,
    Color color, {
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: AppTheme.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 13,
              color: color,
            ),
            const SizedBox(width: 5),
          ],

          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // COMPLETE SUBMISSION DETAILS
  // ==========================================================

  Future<void> _showDetails(
    Map<String, dynamic> item,
  ) async {
    final rawDetails = item['details'];

    final details = rawDetails is Map
        ? rawDetails
        : item;

    final imageUrl = LocalDataService.resolveImageUrl(
      item['image_url']?.toString(),
    );

    final fields = <String, dynamic>{
      'Listing ID': item['entity_id'],
      'Type': item['entity_type'],
      'Status': _statusLabel(_listingStatus(item)),
      'Category / Type': item['subtitle'],
      'Description': details['description'],
      'Address': details['address'],
      'City': item['city'],
      'Province': item['province'],
      'Contact Number': details['contact_number'],
      'Contact Email': details['contact_email'],
      'Capacity': details['capacity'],
      'Price Range': details['price_range'],
      'Latitude': details['latitude'],
      'Longitude': details['longitude'],
      'Submitted By': item['submitted_by_name'],
      'Submitter Email': item['submitted_by_email'],
      'Submitted At': item['created_at'],
    };

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          scrollable: true,
          backgroundColor: AppTheme.surface,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.extraLargeRadius,
          ),

          title: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const Text(
                'SUBMISSION INSPECTION',
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                _name(item),
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          content: SizedBox(
            width: 540,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                if (imageUrl != null &&
                    imageUrl.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: AppTheme.mediumRadius,
                    child: AspectRatio(
                      aspectRatio: 3 / 2,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color:
                                AppTheme.surfaceContainer,
                            child: Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                              loadingBuilder: (
                                context,
                                child,
                                progress,
                              ) {
                                if (progress == null) {
                                  return child;
                                }

                                return const Center(
                                  child:
                                      CircularProgressIndicator(
                                    color: AppTheme.primary,
                                  ),
                                );
                              },
                              errorBuilder: (_, _, _) {
                                return _photoFallback();
                              },
                            ),
                          ),

                          Positioned(
                            top: 10,
                            right: 10,
                            child: Material(
                              color:
                                  const Color(0xCC033B35),
                              borderRadius:
                                  AppTheme.smallRadius,
                              child: IconButton(
                                tooltip:
                                    'View original photo',
                                onPressed: () {
                                  _openFullPhoto(
                                    dialogContext,
                                    imageUrl,
                                    _name(item),
                                  );
                                },
                                icon: const Icon(
                                  Icons.fullscreen_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),
                ] else ...[
                  Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceContainerLow,
                      borderRadius: AppTheme.mediumRadius,
                    ),
                    child: _photoFallback(),
                  ),

                  const SizedBox(height: 18),
                ],

                for (final entry in fields.entries)
                  if (_value(entry.value).isNotEmpty)
                    _buildDetailField(
                      entry.key,
                      _value(entry.value),
                    ),
              ],
            ),
          ),

          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Close Details'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailField(
    String label,
    String value,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.smallRadius,
        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),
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

          const SizedBox(height: 5),

          SelectableText(
            value,
            style: const TextStyle(
              color: AppTheme.textDark,
              fontSize: 13,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // PHOTO FALLBACK
  // ==========================================================

  Widget _photoFallback() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: AppTheme.textMuted,
            size: 30,
          ),

          SizedBox(height: 8),

          Text(
            'Image unavailable',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // FULLSCREEN PHOTO VIEWER
  // ==========================================================

  void _openFullPhoto(
    BuildContext context,
    String url,
    String title,
  ) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppTheme.primaryDark,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.largeRadius,
          ),
          clipBehavior: Clip.antiAlias,

          child: SizedBox(
            width: 1000,
            height:
                MediaQuery.sizeOf(dialogContext).height *
                    0.80,

            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    14, 8, 8, 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        color: AppTheme.gold,
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),

                      IconButton(
                        tooltip: 'Close photo',
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ColoredBox(
                    color: const Color(0xFF091D19),
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      panEnabled: true,
                      scaleEnabled: true,

                      child: SizedBox.expand(
                        child: Image.network(
                          url,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                          filterQuality: FilterQuality.high,

                          errorBuilder: (_, _, _) {
                            return const Center(
                              child: Text(
                                'Unable to load photo.',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Pinch or scroll to zoom',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}