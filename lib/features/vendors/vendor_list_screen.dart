import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/map/location_picker_screen.dart';
import 'package:venue_vendor_finder/features/vendors/vendor_detail_screen.dart';

// ==========================================================
// VENDOR LIST SCREEN
// ==========================================================

class VendorListScreen extends StatefulWidget {
  const VendorListScreen({super.key});

  @override
  State<VendorListScreen> createState() =>
      _VendorListScreenState();
}

class _VendorListScreenState
    extends State<VendorListScreen> {
  final _service = LocalDataService();

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'CAKES_AND_PASTRIES':
        return Icons.cake_outlined;
      case 'PIZZERIA':
        return Icons.local_pizza_outlined;
      case 'CATERING':
        return Icons.restaurant_menu_outlined;
      case 'BEVERAGE':
        return Icons.local_cafe_outlined;
      case 'LOCAL_EATERY':
        return Icons.ramen_dining_outlined;
      case 'FOOD_AND_BEVERAGE':
        return Icons.fastfood_outlined;
      case 'PHOTOGRAPHY':
        return Icons.camera_alt_outlined;
      case 'DECOR_AND_FLORIST':
        return Icons.local_florist_outlined;
      case 'SOUND_AND_LIGHTS':
        return Icons.speaker_outlined;
      default:
        return Icons.storefront_outlined;
    }
  }

  Color _accentForCategory(String category) {
    switch (category) {
      case 'CAKES_AND_PASTRIES':
        return const Color(0xFFB45309);
      case 'PIZZERIA':
        return const Color(0xFFBE123C);
      case 'CATERING':
        return const Color(0xFF7C3AED);
      case 'BEVERAGE':
        return const Color(0xFF0369A1);
      case 'LOCAL_EATERY':
        return const Color(0xFF047857);
      case 'PHOTOGRAPHY':
        return const Color(0xFF2563EB);
      case 'DECOR_AND_FLORIST':
        return const Color(0xFFBE185D);
      case 'SOUND_AND_LIGHTS':
        return const Color(0xFF4F46E5);
      default:
        return AppTheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListingDirectory<Vendor>(
      service: _service,
      isVenue: false,
      loadItems: _service.loadVendors,

      filters: (items) => [
        'ALL',
        ...items.map((v) => v.category).toSet(),
      ],

      filterLabel: (value) => value == 'ALL'
          ? 'All Categories'
          : formatListingLabel(value),

      filterIcon: _iconForCategory,

      matchesFilter: (vendor, value) =>
          value == 'ALL' ||
          vendor.category == value,

      matchesSearch: (vendor, query) {
        return vendor.businessName
                .toLowerCase()
                .contains(query) ||
            vendor.city.toLowerCase().contains(query) ||
            vendor.province.toLowerCase().contains(query) ||
            vendor.category.toLowerCase().contains(query) ||
            formatListingLabel(vendor.category)
                .toLowerCase()
                .contains(query) ||
            (vendor.description ?? '')
                .toLowerCase()
                .contains(query);
      },

      itemData: (vendor) => DirectoryListingData(
        name: vendor.businessName,
        description:
            (vendor.description ?? '').trim().isNotEmpty
                ? vendor.description!
                : 'Local event supplier listed in the Caraga directory.',
        location: '${vendor.city}, ${vendor.province}',
        typeLabel: formatListingLabel(vendor.category),
        imageUrl: LocalDataService.resolveImageUrl(
          vendor.imageUrl,
        ),
        accentColor: _accentForCategory(vendor.category),
        icon: _iconForCategory(vendor.category),
      ),

      onOpen: (context, vendor) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VendorDetailScreen(
              vendor: vendor,
            ),
          ),
        );
      },
    );
  }
}

// ==========================================================
// SHARED LABEL FORMATTER
// USED BY VENDOR AND VENUE DIRECTORIES
// ==========================================================

String formatListingLabel(String value) {
  return value
      .split('_')
      .map(
        (word) => word.isEmpty
            ? ''
            : '${word[0].toUpperCase()}'
                '${word.substring(1).toLowerCase()}',
      )
      .join(' ');
}

// ==========================================================
// SHARED DIRECTORY ITEM DATA
// ==========================================================

class DirectoryListingData {
  final String name;
  final String description;
  final String location;
  final String typeLabel;
  final String? imageUrl;
  final Color accentColor;
  final IconData icon;
  final String? capacity;
  final String? priceRange;

  const DirectoryListingData({
    required this.name,
    required this.description,
    required this.location,
    required this.typeLabel,
    required this.imageUrl,
    required this.accentColor,
    required this.icon,
    this.capacity,
    this.priceRange,
  });
}

// ==========================================================
// SHARED RESPONSIVE DIRECTORY
// ==========================================================

class ListingDirectory<T> extends StatefulWidget {
  final LocalDataService service;
  final bool isVenue;

  final Future<List<T>> Function() loadItems;
  final List<String> Function(List<T>) filters;
  final String Function(String) filterLabel;
  final IconData Function(String) filterIcon;
  final bool Function(T, String) matchesFilter;
  final bool Function(T, String) matchesSearch;

  final DirectoryListingData Function(T) itemData;
  final void Function(BuildContext, T) onOpen;

  const ListingDirectory({
    super.key,
    required this.service,
    required this.isVenue,
    required this.loadItems,
    required this.filters,
    required this.filterLabel,
    required this.filterIcon,
    required this.matchesFilter,
    required this.matchesSearch,
    required this.itemData,
    required this.onOpen,
  });

  @override
  State<ListingDirectory<T>> createState() =>
      _ListingDirectoryState<T>();
}

class _ListingDirectoryState<T>
    extends State<ListingDirectory<T>> {
  final _searchController = TextEditingController();

  late Future<List<T>> _itemsFuture;

  String _query = '';
  String _selectedFilter = 'ALL';

  bool get _isVenue => widget.isVenue;

  String get _plural =>
      _isVenue ? 'venues' : 'vendors';

  // ========================================================
  // ROLE-BASED ACCESS CONTROL
  // ========================================================

  bool get _canSubmit => _isVenue
      ? AuthService.canAddVenue
      : AuthService.canAddVendor;

  @override
  void initState() {
    super.initState();
    _itemsFuture = widget.loadItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!mounted) return;

    final future = widget.loadItems();

    setState(() {
      _itemsFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder displays the error.
    }
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _query = '';
      _selectedFilter = 'ALL';
    });
  }

  // ========================================================
  // OWNER-ONLY SUBMISSION DIALOG
  // ========================================================

  Future<void> _openSubmissionDialog() async {
    if (!_canSubmit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isVenue
                ? 'Venue Owner access required.'
                : 'Vendor Owner access required.',
          ),
        ),
      );

      return;
    }

    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ListingSubmissionDialog(
        service: widget.service,
        isVenue: _isVenue,
      ),
    );

    if (created == true && mounted) {
      _reload();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isVenue
                ? 'Your venue was submitted for admin approval. '
                    'Track its status in My Listings.'
                : 'Your business was submitted for admin approval. '
                    'Track its status in My Listings.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ========================================================
  // MAIN DIRECTORY
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: FutureBuilder<List<T>>(
        future: _itemsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppTheme.primary,
              ),
            );
          }

          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error);
          }

          final items = snapshot.data ?? <T>[];

          final filters = widget.filters(items);

          final activeFilter =
              filters.contains(_selectedFilter)
                  ? _selectedFilter
                  : 'ALL';

          final query =
              _query.trim().toLowerCase();

          final filtered = items.where((item) {
            return widget.matchesFilter(
                  item,
                  activeFilter,
                ) &&
                (query.isEmpty ||
                    widget.matchesSearch(
                      item,
                      query,
                    ));
          }).toList();

          return RefreshIndicator(
            onRefresh: _reload,
            color: AppTheme.primary,
            backgroundColor: AppTheme.surface,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (!constraints.maxWidth.isFinite ||
                    constraints.maxWidth < 100 ||
                    constraints.maxHeight < 60) {
                  return const SizedBox.shrink();
                }

                final isWide =
                    constraints.maxWidth >= 900;

                final horizontalPadding =
                    isWide ? 28.0 : 16.0;

                final crossAxisCount =
                    constraints.maxWidth >= 1200
                        ? 3
                        : constraints.maxWidth >= 700
                            ? 2
                            : 1;

                const gridSpacing = 16.0;

                final cardWidth =
                    (constraints.maxWidth -
                            horizontalPadding * 2 -
                            gridSpacing *
                                (crossAxisCount - 1)) /
                        crossAxisCount;

                final photoHeight =
                    cardWidth * (2 / 3);

                final textScale =
                    (MediaQuery.textScalerOf(context)
                                .scale(14) /
                            14)
                        .clamp(1.0, 4.0)
                        .toDouble();

                final cardHeight = photoHeight +
                    (_isVenue ? 245 : 205) *
                        textScale;

                return CustomScrollView(
                  physics:
                      const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          20,
                          horizontalPadding,
                          12,
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.stretch,
                          children: [
                            _buildDirectoryHeader(
                              isWide: isWide,
                              total: items.length,
                            ),
                            const SizedBox(height: 18),
                            _buildSearchField(),
                            const SizedBox(height: 12),
                            _buildFilters(
                              filters,
                              activeFilter,
                            ),
                            const SizedBox(height: 12),
                            _buildResultsHeader(
                              filtered.length,
                              items.length,
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          4,
                          horizontalPadding,
                          24,
                        ),
                        sliver: SliverGrid(
                          delegate:
                              SliverChildBuilderDelegate(
                            (context, index) {
                              final item =
                                  filtered[index];

                              return DirectoryListingCard(
                                data: widget.itemData(item),
                                photoHeight: photoHeight,
                                onTap: () {
                                  widget.onOpen(
                                    context,
                                    item,
                                  );
                                },
                              );
                            },
                            childCount:
                                filtered.length,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount:
                                crossAxisCount,
                            mainAxisSpacing:
                                gridSpacing,
                            crossAxisSpacing:
                                gridSpacing,
                            mainAxisExtent:
                                cardHeight,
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
  // DIRECTORY HEADER
  // ========================================================

  Widget _buildDirectoryHeader({
    required bool isWide,
    required int total,
  }) {
    final canSubmit = _canSubmit;

    final content = Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          _isVenue
              ? 'DISCOVER LOCAL EVENT SPACES'
              : 'DISCOVER LOCAL BUSINESSES',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: AppTheme.accent,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isVenue
              ? 'Caraga Event Venues'
              : 'Caraga Event Vendors',
          style: TextStyle(
            fontSize: isWide ? 29 : 23,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _isVenue
              ? '$total resorts, halls & event spaces across Region XIII'
              : '$total local suppliers & small businesses across Region XIII',
          style: const TextStyle(
            fontSize: 12.5,
            color: AppTheme.textMuted,
            height: 1.4,
          ),
        ),
      ],
    );

    final action = ElevatedButton.icon(
      onPressed: _openSubmissionDialog,
      icon: Icon(
        _isVenue
            ? Icons.add_location_alt_rounded
            : Icons.add_business_rounded,
        size: 19,
      ),
      label: Text(
        _isVenue
            ? 'List Your Venue'
            : 'List Your Business',
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.mediumRadius,
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(
        isWide ? 24 : 16,
      ),
      decoration: BoxDecoration(
        gradient: AppTheme.softGradient,
        borderRadius: AppTheme.largeRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
        boxShadow: AppTheme.softShadow,
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: content),

                // RBAC: Hide button for unauthorized roles.
                if (canSubmit) ...[
                  const SizedBox(width: 20),
                  action,
                ],
              ],
            )
          : Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                content,

                // RBAC: Mobile button restriction.
                if (canSubmit) ...[
                  const SizedBox(height: 15),
                  action,
                ],
              ],
            ),
    );
  }

  // ========================================================
  // SEARCH FIELD
  // ========================================================

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppTheme.mediumRadius,
        boxShadow: AppTheme.softShadow,
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _query = value);
        },
        style: const TextStyle(
          fontSize: 14,
          color: AppTheme.textDark,
        ),
        decoration: InputDecoration(
          hintText: _isVenue
              ? 'Search venue, city, or venue type...'
              : 'Search vendor, city, or service...',
          hintStyle: const TextStyle(
            fontSize: 13,
            color: AppTheme.textMuted,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppTheme.primary,
            size: 22,
          ),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                  ),
                  onPressed: () {
                    _searchController.clear();

                    setState(() {
                      _query = '';
                    });
                  },
                )
              : null,
          filled: true,
          fillColor: AppTheme.surface,
          contentPadding:
              const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          enabledBorder:
              const OutlineInputBorder(
            borderRadius: AppTheme.mediumRadius,
            borderSide: BorderSide(
              color: AppTheme.border,
            ),
          ),
          focusedBorder:
              const OutlineInputBorder(
            borderRadius: AppTheme.mediumRadius,
            borderSide: BorderSide(
              color: AppTheme.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ========================================================
  // CATEGORY AND CITY FILTERS
  // ========================================================

  Widget _buildFilters(
    List<String> filters,
    String activeFilter,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in filters)
            Padding(
              padding: const EdgeInsets.only(
                right: 8,
              ),
              child: ChoiceChip(
                label: Text(
                  widget.filterLabel(filter),
                ),
                avatar: Icon(
                  filter == 'ALL'
                      ? Icons.apps_rounded
                      : widget.filterIcon(filter),
                  size: 16,
                  color: activeFilter == filter
                      ? Colors.white
                      : AppTheme.primary,
                ),
                selected:
                    activeFilter == filter,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() {
                    _selectedFilter = filter;
                  });
                },
                selectedColor: AppTheme.primary,
                backgroundColor: AppTheme.surface,
                surfaceTintColor: Colors.transparent,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: activeFilter == filter
                      ? Colors.white
                      : AppTheme.textBody,
                ),
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                side: BorderSide(
                  color: activeFilter == filter
                      ? AppTheme.primary
                      : AppTheme.border,
                ),
                shape:
                    const RoundedRectangleBorder(
                  borderRadius:
                      AppTheme.pillRadius,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ========================================================
  // RESULTS HEADER
  // ========================================================

  Widget _buildResultsHeader(
    int filtered,
    int total,
  ) {
    return Row(
      children: [
        Icon(
          _isVenue
              ? Icons.apartment_outlined
              : Icons.storefront_outlined,
          size: 17,
          color: AppTheme.primary,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '$filtered of $total $_plural',
            style: const TextStyle(
              color: AppTheme.textBody,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (_query.isNotEmpty ||
            _selectedFilter != 'ALL')
          TextButton(
            onPressed: _clearFilters,
            child: const Text(
              'Clear filters',
              style: TextStyle(fontSize: 12),
            ),
          )
        else
          IconButton(
            tooltip: 'Refresh $_plural',
            onPressed: _reload,
            icon: const Icon(
              Icons.refresh_rounded,
              size: 20,
              color: AppTheme.primary,
            ),
          ),
      ],
    );
  }

  // ========================================================
  // ERROR STATE
  // ========================================================

  Widget _buildErrorState(Object? error) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 48,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              'Could not load $_plural',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _reload,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // EMPTY STATE
  // ========================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: AppTheme.primary,
                size: 35,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No $_plural found',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isVenue
                  ? 'Try another keyword or city.'
                  : 'Try another keyword or category.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _clearFilters,
              child: const Text(
                'Clear filters',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// SHARED PREMIUM LISTING CARD
// ==========================================================

class DirectoryListingCard extends StatelessWidget {
  final DirectoryListingData data;
  final double photoHeight;
  final VoidCallback onTap;

  const DirectoryListingCard({
    super.key,
    required this.data,
    required this.photoHeight,
    required this.onTap,
  });

  // ========================================================
  // FALLBACK PHOTO
  // ========================================================

  Widget _buildFallbackBanner() {
    return Container(
      width: double.infinity,
      height: photoHeight,
      decoration: const BoxDecoration(
        gradient: AppTheme.softGradient,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: data.accentColor.withValues(
                  alpha: 0.10,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                data.icon,
                color: data.accentColor,
                size: 38,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'No photo available',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // FULLSCREEN ORIGINAL PHOTO VIEWER
  // ========================================================

  void _openFullPhoto(
    BuildContext context,
    String imageUrl,
  ) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        final screenSize =
            MediaQuery.sizeOf(dialogContext);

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
            height: screenSize.height * 0.80,
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.fromLTRB(
                    18,
                    10,
                    8,
                    10,
                  ),
                  decoration: const BoxDecoration(
                    gradient:
                        AppTheme.primaryGradient,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        color: AppTheme.gold,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Text(
                              data.name,
                              maxLines: 2,
                              overflow:
                                  TextOverflow
                                      .ellipsis,
                              style:
                                  const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight:
                                    FontWeight.w800,
                              ),
                            ),
                            const SizedBox(
                              height: 4,
                            ),
                            const Text(
                              'Original listing photo',
                              style: TextStyle(
                                color:
                                    Color(0xFFB5D8CC),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close photo',
                        onPressed: () {
                          Navigator.of(
                            dialogContext,
                          ).pop();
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
                    color:
                        const Color(0xFF091D19),
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      panEnabled: true,
                      scaleEnabled: true,
                      child: SizedBox.expand(
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          alignment:
                              Alignment.center,
                          filterQuality:
                              FilterQuality.high,
                          loadingBuilder:
                              (context, child,
                                  progress) {
                            if (progress == null) {
                              return child;
                            }

                            return const Center(
                              child:
                                  CircularProgressIndicator(
                                color: AppTheme
                                    .primaryLight,
                              ),
                            );
                          },
                          errorBuilder:
                              (_, _, _) {
                            return const Center(
                              child: Text(
                                'Unable to load photo',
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
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.zoom_in_rounded,
                        size: 18,
                        color: AppTheme.gold,
                      ),
                      SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          'Pinch or scroll to zoom the photo',
                          textAlign:
                              TextAlign.center,
                          style: TextStyle(
                            color:
                                Color(0xFFB5D8CC),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ========================================================
  // UNIFORM 3:2 PHOTO
  // ========================================================

  Widget _buildPhoto(BuildContext context) {
    final imageUrl = data.imageUrl;

    if (imageUrl == null ||
        imageUrl.trim().isEmpty) {
      return _buildFallbackBanner();
    }

    return SizedBox(
      width: double.infinity,
      height: photoHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: AppTheme.surfaceContainer,
            child: Image.network(
              imageUrl,
              width: double.infinity,
              height: photoHeight,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              loadingBuilder:
                  (context, child, progress) {
                if (progress == null) {
                  return child;
                }

                return const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child:
                        CircularProgressIndicator(
                      color: AppTheme.primary,
                      strokeWidth: 2,
                    ),
                  ),
                );
              },
              errorBuilder: (_, _, _) =>
                  _buildFallbackBanner(),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 60,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x33000000),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: Material(
              color: const Color(0xC9033B35),
              borderRadius:
                  AppTheme.smallRadius,
              child: IconButton(
                tooltip: 'View full photo',
                onPressed: () {
                  _openFullPhoto(
                    context,
                    imageUrl,
                  );
                },
                icon: const Icon(
                  Icons.fullscreen_rounded,
                  color: Colors.white,
                  size: 23,
                ),
                constraints:
                    const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                padding:
                    const EdgeInsets.all(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // DIRECTORY LISTING BADGE
  //
  // Does not represent government accreditation.
  // ========================================================

  Widget _buildListingBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: AppTheme.pillRadius,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_outlined,
            color: AppTheme.primary,
            size: 12,
          ),
          SizedBox(width: 4),
          Text(
            'Listed in Caraga',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
    IconData icon,
    String text, {
    bool isPrice = false,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 17,
          color: AppTheme.primary,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isPrice ? 12 : 11.5,
              fontWeight: isPrice
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: isPrice
                  ? AppTheme.primary
                  : AppTheme.textBody,
            ),
          ),
        ),
      ],
    );
  }

  // ========================================================
  // CARD CONTENT
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius:
            BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              _buildPhoto(context),
              const Divider(
                height: 1,
                thickness: 1,
                color: AppTheme.borderLight,
              ),
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 5,
                        crossAxisAlignment:
                            WrapCrossAlignment.center,
                        children: [
                          Text(
                            data.typeLabel,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  FontWeight.w800,
                              color:
                                  data.accentColor,
                            ),
                          ),
                          _buildListingBadge(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        data.name,
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight:
                              FontWeight.w800,
                          color:
                              AppTheme.textDark,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        data.description,
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color:
                              AppTheme.textMuted,
                        ),
                      ),

                      if (data.capacity != null) ...[
                        const SizedBox(height: 10),
                        _detailRow(
                          Icons.groups_outlined,
                          data.capacity!,
                        ),
                      ],

                      if ((data.priceRange ?? '')
                          .trim()
                          .isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _detailRow(
                          Icons.payments_outlined,
                          data.priceRange!,
                          isPrice: true,
                        ),
                      ],

                      const Spacer(),
                      const Divider(
                        height: 12,
                        color: AppTheme.borderLight,
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppTheme.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              data.location,
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style:
                                  const TextStyle(
                                fontSize: 11.5,
                                fontWeight:
                                    FontWeight.w600,
                                color:
                                    AppTheme.textBody,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding:
                                const EdgeInsets.all(7),
                            decoration:
                                const BoxDecoration(
                              color:
                                  AppTheme.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppTheme.primary,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// SHARED OWNER SUBMISSION DIALOG
//
// Vendor Owner: vendor submissions only.
// Venue Owner: venue submissions only.
// Customer and Admin: no ordinary submissions.
// ==========================================================

class ListingSubmissionDialog extends StatefulWidget {
  final LocalDataService service;
  final bool isVenue;

  const ListingSubmissionDialog({
    super.key,
    required this.service,
    required this.isVenue,
  });

  @override
  State<ListingSubmissionDialog> createState() =>
      _ListingSubmissionDialogState();
}

class _ListingSubmissionDialogState
    extends State<ListingSubmissionDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _customCategoryCtrl = TextEditingController();
  final _specCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  final _addressCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  final _imagePicker = ImagePicker();

  String _category = 'PHOTOGRAPHY';
  String _venueType = 'Function Hall';
  String _city = 'Butuan City';

  LatLng? _pinnedLocation;

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;

  bool _submitting = false;
  bool _pickingImage = false;

  String? _error;

  late final String? _sessionToken;
  late final String _sessionUrl;

  bool get _busy =>
      _submitting || _pickingImage;

  bool get _isVenue => widget.isVenue;

  String get _entityType =>
      _isVenue ? 'venue' : 'vendor';

  String get _title =>
      _isVenue
          ? 'List Your Venue'
          : 'List Your Business';

  // ========================================================
  // ROLE AND SESSION VALIDATION
  // ========================================================

  bool get _hasPermission =>
      (_isVenue
          ? AuthService.canAddVenue
          : AuthService.canAddVendor) &&
      _sessionToken != null &&
      AuthService.token == _sessionToken &&
      AuthService.baseUrl == _sessionUrl;

  @override
  void initState() {
    super.initState();

    _sessionToken = AuthService.token;
    _sessionUrl = AuthService.baseUrl;
  }

  // ========================================================
  // CARAGA CITIES AND PROVINCES
  // ========================================================

  static const Map<String, String> _cityProvinces = {
    'Butuan City': 'Agusan del Norte',
    'Cabadbaran City': 'Agusan del Norte',
    'Bayugan City': 'Agusan del Sur',
    'Surigao City': 'Surigao del Norte',
    'Bislig City': 'Surigao del Sur',
    'Tandag City': 'Surigao del Sur',
  };

  static const Map<String, LatLng> _cityCenters = {
    'Butuan City': LatLng(8.9475, 125.5406),
    'Cabadbaran City': LatLng(9.1228, 125.5356),
    'Bayugan City': LatLng(8.7144, 125.7481),
    'Surigao City': LatLng(9.7890, 125.4950),
    'Bislig City': LatLng(8.2111, 126.3222),
    'Tandag City': LatLng(9.0786, 126.1986),
  };

  // ========================================================
  // VENDOR CATEGORIES
  // ========================================================

  static const Map<String, String> _categories = {
    'PHOTOGRAPHY': 'Photography & Video',
    'DECOR_AND_FLORIST': 'Decor & Florist',
    'SOUND_AND_LIGHTS': 'Sound & Lights',
    'CATERING': 'Catering Services',
    'CAKES_AND_PASTRIES': 'Cakes & Pastries',
    'BEVERAGE': 'Beverage / Coffee Cart',
    'LOCAL_EATERY': 'Local Eatery',
    'PIZZERIA': 'Pizzeria',
    'FOOD_AND_BEVERAGE': 'Food & Beverage',
    'OTHERS': 'Others (Specify)',
  };

  // ========================================================
  // VENUE TYPES
  // ========================================================

  static const List<String> _venueTypes = [
    'Function Hall',
    'Resort & Pool',
    'Garden Venue',
    'Hotel Ballroom',
    'Convention Center',
    'Beachfront Venue',
    'Private Events Place',
  ];

  @override
  void dispose() {
    for (final controller in [
      _nameCtrl,
      _customCategoryCtrl,
      _specCtrl,
      _descCtrl,
      _phoneCtrl,
      _emailCtrl,
      _addressCtrl,
      _capacityCtrl,
      _priceCtrl,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  // ========================================================
  // CUSTOM CATEGORY
  // ========================================================

  String _resolveCategoryValue() {
    if (_category != 'OTHERS') {
      return _category;
    }

    final cleaned = _customCategoryCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(
          RegExp(r'[^A-Z0-9]+'),
          '_',
        )
        .replaceAll(
          RegExp(r'^_+|_+$'),
          '',
        );

    if (cleaned.isEmpty) {
      return 'OTHER_SERVICES';
    }

    return cleaned.length > 50
        ? cleaned.substring(0, 50)
        : cleaned;
  }

  // ========================================================
  // PHOTO PICKER
  // ========================================================

  Future<void> _pickImage() async {
    if (_busy || !_hasPermission) return;

    setState(() {
      _pickingImage = true;
      _error = null;
    });

    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );

      if (picked == null) return;

      final bytes = await picked.readAsBytes();

      if (!mounted) return;

      if (!_hasPermission) {
        throw Exception(
          'Account session changed.',
        );
      }

      setState(() {
        _pickedImageBytes = bytes;
        _pickedImageName = picked.name;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Could not select photo: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _pickingImage = false;
        });
      }
    }
  }

  // ========================================================
  // EXACT LOCATION PICKER
  // ========================================================

  Future<void> _pickLocationOnMap() async {
    if (_busy || !_hasPermission) return;

    final startPoint =
        _pinnedLocation ??
        (_cityCenters[_city] ??
            const LatLng(
              8.9475,
              125.5406,
            ));

    final picked =
        await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialPoint: startPoint,
          initialCity: _city,
        ),
      ),
    );

    if (picked != null &&
        mounted &&
        _hasPermission) {
      setState(() {
        _pinnedLocation = picked;
      });
    }
  }

  // ========================================================
  // SUBMIT FOR ADMIN APPROVAL
  // ========================================================

  Future<void> _submit() async {
    if (_busy) return;

    // RBAC: Check role before image upload.

    if (!_hasPermission) {
      setState(() {
        _error = _isVenue
            ? 'Venue Owner access required.'
            : 'Vendor Owner access required.';
      });

      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      String? uploadedImageUrl;

      // Existing image upload API.

      if (_pickedImageBytes != null) {
        uploadedImageUrl =
            await widget.service.uploadImage(
          bytes: _pickedImageBytes!,
          filename: _pickedImageName ??
              '$_entityType.jpg',
          entityType: _entityType,
        );
      }

      if (!mounted) return;

      // RBAC: Check again after asynchronous upload.
      // Prevent submissions using a changed session.

      if (!_hasPermission) {
        throw Exception(
          'Account session changed. '
          'Please reopen the form.',
        );
      }

      final province =
          _cityProvinces[_city] ??
          'Agusan del Norte';

      // ====================================================
      // VENUE OWNER SUBMISSION
      // ====================================================

      if (_isVenue) {
        final capacity =
            int.tryParse(
              _capacityCtrl.text.trim(),
            ) ??
            50;

        await widget.service.createVenue(
          name: _nameCtrl.text.trim(),
          city: _city,
          province: province,
          address: _addressCtrl.text.trim(),
          capacity: capacity,
          priceRange: _priceCtrl.text.trim(),
          venueTypes: [_venueType],
          description: _descCtrl.text.trim(),
          contactNumber: _phoneCtrl.text.trim(),
          imageUrl: uploadedImageUrl,
          latitude: _pinnedLocation?.latitude,
          longitude: _pinnedLocation?.longitude,
        );
      }

      // ====================================================
      // VENDOR OWNER SUBMISSION
      // ====================================================

      else {
        await widget.service.createVendor(
          businessName: _nameCtrl.text.trim(),
          category: _resolveCategoryValue(),
          city: _city,
          province: province,
          latitude: _pinnedLocation?.latitude,
          longitude: _pinnedLocation?.longitude,
          specialization: _specCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          contactNumber: _phoneCtrl.text.trim(),
          contactEmail: _emailCtrl.text.trim(),
          imageUrl: uploadedImageUrl,
        );
      }

      if (mounted) {
        setState(() {
          _submitting = false;
        });

        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    }
  }

  // ========================================================
  // INPUT DECORATION
  // ========================================================

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    IconData? icon,
    String? helper,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      hintStyle: const TextStyle(
        fontSize: 12,
        color: AppTheme.textMuted,
      ),
      labelStyle: const TextStyle(
        fontSize: 12.5,
        color: AppTheme.textBody,
      ),
      prefixIcon: icon == null
          ? null
          : Icon(
              icon,
              size: 19,
              color: AppTheme.primary,
            ),
      filled: true,
      fillColor: AppTheme.surfaceSoft,
      contentPadding:
          const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.border,
        ),
      ),
      enabledBorder:
          const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.border,
        ),
      ),
      focusedBorder:
          const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.primary,
          width: 1.5,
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

  // ========================================================
  // REUSABLE TEXT FIELD
  // ========================================================

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_busy && _hasPermission,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: _fieldDecoration(
        label: label,
        hint: hint,
        icon: icon,
      ),
      validator: validator,
    );
  }

  // ========================================================
  // SECTION LABEL
  // ========================================================

  Widget _sectionLabel(
    String label,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 10,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // DROPDOWN FIELD
  // ========================================================

  Widget _dropdown({
    required String value,
    required String label,
    required Map<String, String> items,
    required ValueChanged<String> onChanged,
    IconData? icon,
    String? helper,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: AppTheme.surface,
      borderRadius: AppTheme.mediumRadius,
      decoration: _fieldDecoration(
        label: label,
        icon: icon,
        helper: helper,
      ),
      items: items.entries.map((entry) {
        return DropdownMenuItem<String>(
          value: entry.key,
          child: Text(
            entry.value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
            ),
          ),
        );
      }).toList(),
      onChanged: _busy || !_hasPermission
          ? null
          : (newValue) {
              if (newValue != null) {
                setState(() {
                  onChanged(newValue);
                });
              }
            },
    );
  }

  // ========================================================
  // IMAGE PICKER INTERFACE
  // ========================================================

  Widget _buildPhotoPicker() {
    if (_pickedImageBytes != null) {
      return Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceSoft,
          borderRadius: AppTheme.mediumRadius,
          border: Border.all(
            color: AppTheme.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 3 / 2,
              child: Image.memory(
                _pickedImageBytes!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) {
                  return const Center(
                    child: Text(
                      'Unable to preview photo',
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _pickedImageName ??
                        'Selected photo',
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy ||
                                !_hasPermission
                            ? null
                            : _pickImage,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 17,
                        ),
                        label: const Text(
                          'Change photo',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _busy ||
                                !_hasPermission
                            ? null
                            : () {
                                setState(() {
                                  _pickedImageBytes =
                                      null;

                                  _pickedImageName =
                                      null;
                                });
                              },
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 17,
                          color: AppTheme.danger,
                        ),
                        label: const Text(
                          'Remove',
                          style: TextStyle(
                            color: AppTheme.danger,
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

    return Material(
      color: AppTheme.surfaceSoft,
      borderRadius: AppTheme.mediumRadius,
      child: InkWell(
        onTap: _busy || !_hasPermission
            ? null
            : _pickImage,
        borderRadius: AppTheme.mediumRadius,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: AppTheme.mediumRadius,
            border: Border.all(
              color: AppTheme.border,
            ),
          ),
          child: Column(
            children: [
              if (_pickingImage)
                const CircularProgressIndicator(
                  color: AppTheme.primary,
                )
              else
                const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: AppTheme.primary,
                  size: 36,
                ),
              const SizedBox(height: 10),
              const Text(
                'Upload a photo',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Select a business or venue photo '
                'from your gallery (optional).',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================================
  // ADMIN APPROVAL NOTICE
  // ========================================================

  Widget _buildApprovalNotice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.primary.withValues(
            alpha: 0.18,
          ),
        ),
      ),
      child: const Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.admin_panel_settings_outlined,
            color: AppTheme.primary,
            size: 23,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Administrator approval required',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Your submission will remain pending '
                  'until reviewed by an administrator. '
                  'Approved listings will appear in '
                  'the directory and map. Track its '
                  'status in My Listings.',
                  style: TextStyle(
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

  // ========================================================
  // CAPACITY AND PRICE FIELDS
  // ========================================================

  Widget _buildCapacityAndPriceFields() {
    final capacityField = _field(
      controller: _capacityCtrl,
      label: 'Capacity (pax)',
      hint: 'e.g. 150',
      keyboardType: TextInputType.number,
      validator: (value) {
        final text = (value ?? '').trim();

        if (text.isEmpty) return null;

        final number = int.tryParse(text);

        if (number == null || number < 1) {
          return 'Enter a valid capacity';
        }

        return null;
      },
    );

    final priceField = _field(
      controller: _priceCtrl,
      label: 'Price Range',
      hint: 'e.g. ₱5,000 - ₱12,000',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 400) {
          return Column(
            children: [
              capacityField,
              const SizedBox(height: 12),
              priceField,
            ],
          );
        }

        return Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Expanded(child: capacityField),
            const SizedBox(width: 12),
            Expanded(child: priceField),
          ],
        );
      },
    );
  }

  // ========================================================
  // LOCATION FORM
  // ========================================================

  Widget _buildLocationFields() {
    final province =
        _cityProvinces[_city] ??
        'Agusan del Norte';

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(
          _isVenue
              ? 'VENUE LOCATION'
              : 'BUSINESS LOCATION',
          Icons.location_on_outlined,
        ),
        _dropdown(
          value: _city,
          label: 'Caraga City / Municipality *',
          helper: 'Province: $province',
          icon: Icons.location_city_outlined,
          items: {
            for (final city
                in _cityProvinces.keys)
              city: city,
          },
          onChanged: (value) {
            if (_city != value) {
              _pinnedLocation = null;
            }

            _city = value;
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy || !_hasPermission
              ? null
              : _pickLocationOnMap,
          icon: Icon(
            _pinnedLocation == null
                ? Icons.add_location_alt_outlined
                : Icons.check_circle_rounded,
            color: _pinnedLocation == null
                ? AppTheme.primary
                : AppTheme.success,
          ),
          label: Text(
            _pinnedLocation == null
                ? 'Pin Exact Location on Map (Optional)'
                : 'Location pinned — Tap to change',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
            ),
          ),
        ),
        if (_pinnedLocation != null) ...[
          const SizedBox(height: 7),
          Text(
            'Latitude: '
            '${_pinnedLocation!.latitude.toStringAsFixed(4)}'
            ' • Longitude: '
            '${_pinnedLocation!.longitude.toStringAsFixed(4)}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppTheme.success,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (_isVenue) ...[
          const SizedBox(height: 12),
          _field(
            controller: _addressCtrl,
            label: 'Street / Barangay Address',
            hint: 'e.g. Brgy. Libertad, Butuan City',
            icon: Icons.location_on_outlined,
          ),
        ],
      ],
    );
  }

  // ========================================================
  // UNAUTHORIZED ACCESS
  // ========================================================

  Widget _buildAccessDenied() {
    return AlertDialog(
      title: const Text(
        'Access Restricted',
      ),
      content: Text(
        _isVenue
            ? 'Only Venue Owner accounts '
                'can submit event venues.'
            : 'Only Vendor Owner accounts '
                'can submit vendor businesses.',
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop(false);
          },
          child: const Text('Close'),
        ),
      ],
    );
  }

  // ========================================================
  // SUBMISSION FORM
  // ========================================================

  @override
  Widget build(BuildContext context) {
    // RBAC: Protect direct dialog access.

    if (!_hasPermission && !_busy) {
      return _buildAccessDenied();
    }

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding:
            const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 24,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.extraLargeRadius,
        ),
        title: Row(
          children: [
            Container(
              padding:
                  const EdgeInsets.all(11),
              decoration: const BoxDecoration(
                gradient:
                    AppTheme.primaryGradient,
                borderRadius:
                    AppTheme.mediumRadius,
              ),
              child: Icon(
                _isVenue
                    ? Icons.add_location_alt_rounded
                    : Icons.add_business_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    _isVenue
                        ? 'SHOWCASE YOUR EVENT SPACE'
                        : 'GROW YOUR BUSINESS',
                    style: const TextStyle(
                      color: AppTheme.accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _title,
                    style: const TextStyle(
                      fontSize: 19,
                      color: AppTheme.textDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        content: SizedBox(
          width: 490,
          child: SingleChildScrollView(
            child: AbsorbPointer(
              absorbing: _busy,
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize:
                      MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _isVenue
                          ? 'Help Caraga event organizers '
                              'discover your event venue '
                              'through the directory and map.'
                          : 'Help Caraga event organizers '
                              'discover your local services '
                              'through the directory and map.',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 16),

                    _buildApprovalNotice(),

                    const SizedBox(height: 20),

                    // ================================
                    // LISTING PHOTO
                    // ================================

                    _sectionLabel(
                      _isVenue
                          ? 'VENUE PHOTO'
                          : 'BUSINESS PHOTO',
                      Icons.photo_outlined,
                    ),

                    _buildPhotoPicker(),

                    const SizedBox(height: 20),

                    // ================================
                    // LISTING INFORMATION
                    // ================================

                    _sectionLabel(
                      _isVenue
                          ? 'VENUE INFORMATION'
                          : 'BUSINESS INFORMATION',
                      _isVenue
                          ? Icons.apartment_outlined
                          : Icons.storefront_outlined,
                    ),

                    _field(
                      controller: _nameCtrl,
                      label: _isVenue
                          ? 'Venue Name *'
                          : 'Business Name *',
                      hint: _isVenue
                          ? 'e.g. Balanghai Garden Pavilion'
                          : 'e.g. Butuan Lens & Moments',
                      icon: Icons.business_outlined,
                      validator: (value) {
                        final text =
                            (value ?? '').trim();

                        if (text.length < 2) {
                          return _isVenue
                              ? 'Please enter your venue name'
                              : 'Please enter your business name';
                        }

                        if (text.length > 200) {
                          return 'Name is too long';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    // ================================
                    // VENUE TYPE
                    // ================================

                    if (_isVenue)
                      _dropdown(
                        value: _venueType,
                        label: 'Venue Type *',
                        icon: Icons.category_outlined,
                        items: {
                          for (final type
                              in _venueTypes)
                            type: type,
                        },
                        onChanged: (value) {
                          _venueType = value;
                        },
                      )

                    // ================================
                    // VENDOR CATEGORY
                    // ================================

                    else ...[
                      _dropdown(
                        value: _category,
                        label: 'Category *',
                        icon: Icons.category_outlined,
                        items: _categories,
                        onChanged: (value) {
                          _category = value;
                        },
                      ),

                      if (_category == 'OTHERS') ...[
                        const SizedBox(height: 12),
                        _field(
                          controller:
                              _customCategoryCtrl,
                          label:
                              'Specify Business Category *',
                          hint:
                              'e.g. Makeup Artist, Host, Photobooth',
                          validator: (value) {
                            if (_category ==
                                    'OTHERS' &&
                                (value ?? '')
                                    .trim()
                                    .isEmpty) {
                              return 'Please specify your business category';
                            }

                            return null;
                          },
                        ),
                      ],

                      const SizedBox(height: 12),

                      _field(
                        controller: _specCtrl,
                        label:
                            'Specialization / Tagline',
                        hint:
                            'Wedding photography, balloon arch...',
                        icon:
                            Icons.auto_awesome_outlined,
                        validator: (value) {
                          if ((value ?? '').length >
                              120) {
                            return 'Maximum 120 characters';
                          }

                          return null;
                        },
                      ),
                    ],

                    const SizedBox(height: 20),

                    // ================================
                    // LOCATION
                    // ================================

                    _buildLocationFields(),

                    const SizedBox(height: 20),

                    // ================================
                    // VENUE CAPACITY AND PRICING
                    // ================================

                    if (_isVenue) ...[
                      _sectionLabel(
                        'CAPACITY & PRICING',
                        Icons.payments_outlined,
                      ),
                      _buildCapacityAndPriceFields(),
                      const SizedBox(height: 20),
                    ],

                    // ================================
                    // CONTACT INFORMATION
                    // ================================

                    _sectionLabel(
                      'ABOUT & CONTACT INFORMATION',
                      Icons.info_outline_rounded,
                    ),

                    _field(
                      controller: _descCtrl,
                      maxLines: 3,
                      label: _isVenue
                          ? 'About Your Venue'
                          : 'About Your Services',
                      hint: _isVenue
                          ? 'Describe amenities, parking, aircon, or inclusions...'
                          : 'Describe packages, rates, or coverage area...',
                    ),

                    const SizedBox(height: 12),

                    _field(
                      controller: _phoneCtrl,
                      label: 'Contact Number',
                      hint: '09XX XXX XXXX',
                      icon: Icons.phone_outlined,
                      keyboardType:
                          TextInputType.phone,
                    ),

                    if (!_isVenue) ...[
                      const SizedBox(height: 12),
                      _field(
                        controller: _emailCtrl,
                        label: 'Contact Email',
                        hint: 'business@email.com',
                        icon: Icons.email_outlined,
                        keyboardType:
                            TextInputType.emailAddress,
                      ),
                    ],

                    // ================================
                    // ERROR MESSAGE
                    // ================================

                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding:
                            const EdgeInsets.all(12),
                        decoration:
                            const BoxDecoration(
                          color: AppTheme.dangerLight,
                          borderRadius:
                              AppTheme.smallRadius,
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppTheme.danger,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],

                    // ================================
                    // SUBMISSION LOADING
                    // ================================

                    if (_submitting) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(
                        color: AppTheme.primary,
                        backgroundColor:
                            AppTheme.primaryLight,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isVenue
                            ? 'Submitting your venue...'
                            : 'Submitting your business...',
                        textAlign:
                            TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),

        // ==================================================
        // SUBMISSION ACTIONS
        // ==================================================

        actions: [
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    Navigator.of(context).pop(false);
                  },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            // RBAC: Disable unauthorized submissions.

            onPressed: _busy || !_hasPermission
                ? null
                : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                        CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primary,
                    ),
                  )
                : const Text(
                    'Submit for Approval',
                  ),
          ),
        ],
      ),
    );
  }
}