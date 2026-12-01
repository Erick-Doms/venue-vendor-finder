import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/map/location_picker_screen.dart';
import 'package:venue_vendor_finder/features/vendors/vendor_detail_screen.dart';

class VendorListScreen extends StatefulWidget {
  const VendorListScreen({super.key});

  @override
  State<VendorListScreen> createState() => _VendorListScreenState();
}

class _VendorListScreenState extends State<VendorListScreen> {
  final _service = LocalDataService();
  final _searchController = TextEditingController();

  late Future<List<Vendor>> _vendorsFuture;

  String _query = '';
  String _category = 'ALL';

  @override
  void initState() {
    super.initState();
    _vendorsFuture = _service.loadVendors();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================================
  // RELOAD VENDORS
  // ==========================================================

  Future<void> _reloadVendors() async {
    if (!mounted) return;

    final future = _service.loadVendors();

    setState(() {
      _vendorsFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder handles the error.
    }
  }

  // ==========================================================
  // CATEGORY LABELS
  // ==========================================================

  String _formatCategoryLabel(String category) {
    if (category == 'ALL') {
      return 'All Categories';
    }

    return category
        .split('_')
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}'
                  '${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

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

  // ==========================================================
  // BUSINESS SUBMISSION
  // ==========================================================

  Future<void> _openListBusinessDialog() async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ListBusinessDialog(service: _service),
    );

    if (created == true && mounted) {
      _reloadVendors();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your small business was submitted for admin approval. '
            'It will appear in the directory and map once approved.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _query = '';
      _category = 'ALL';
    });
  }

  // ==========================================================
  // MAIN VENDOR DIRECTORY
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: FutureBuilder<List<Vendor>>(
        future: _vendorsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppTheme.primary,
              ),
            );
          }

          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error);
          }

          final allVendors = snapshot.data ?? <Vendor>[];

          final categories = <String>{
            'ALL',
            ...allVendors.map((v) => v.category),
          }.toList();

          final activeCategory = categories.contains(_category)
              ? _category
              : 'ALL';

          final q = _query.trim().toLowerCase();

          final filtered = allVendors.where((vendor) {
            final matchesCategory =
                activeCategory == 'ALL' ||
                vendor.category == activeCategory;

            final matchesQuery =
                q.isEmpty ||
                vendor.businessName.toLowerCase().contains(q) ||
                vendor.city.toLowerCase().contains(q) ||
                vendor.province.toLowerCase().contains(q) ||
                vendor.category.toLowerCase().contains(q) ||
                _formatCategoryLabel(vendor.category)
                    .toLowerCase()
                    .contains(q) ||
                (vendor.description ?? '').toLowerCase().contains(q);

            return matchesCategory && matchesQuery;
          }).toList();

          return RefreshIndicator(
            onRefresh: _reloadVendors,
            color: AppTheme.primary,
            backgroundColor: AppTheme.surface,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                final horizontalPadding = isWide ? 28.0 : 16.0;

                final crossAxisCount = constraints.maxWidth >= 1200
                    ? 3
                    : constraints.maxWidth >= 700
                        ? 2
                        : 1;

                const gridSpacing = 16.0;

                final cardWidth =
                    (constraints.maxWidth -
                        horizontalPadding * 2 -
                        gridSpacing * (crossAxisCount - 1)) /
                    crossAxisCount;

                // Uniform 3:2 photo dimensions.
                final photoHeight = cardWidth * (2 / 3);

                final textScale =
                    (MediaQuery.textScalerOf(context).scale(14) / 14)
                        .clamp(1.0, 4.0)
                        .toDouble();

                final cardHeight = photoHeight + 205 * textScale;

                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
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
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildDirectoryHeader(
                              isWide: isWide,
                              total: allVendors.length,
                            ),
                            const SizedBox(height: 18),
                            _buildSearchField(),
                            const SizedBox(height: 12),
                            _buildCategoryFilters(
                              categories,
                              activeCategory,
                            ),
                            const SizedBox(height: 12),
                            _buildResultsHeader(
                              filtered.length,
                              allVendors.length,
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
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final vendor = filtered[index];

                              return _VendorCard(
                                vendor: vendor,
                                photoHeight: photoHeight,
                                accentColor: _accentForCategory(
                                  vendor.category,
                                ),
                                icon: _iconForCategory(vendor.category),
                                categoryLabel: _formatCategoryLabel(
                                  vendor.category,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => VendorDetailScreen(
                                        vendor: vendor,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                            childCount: filtered.length,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            mainAxisSpacing: gridSpacing,
                            crossAxisSpacing: gridSpacing,
                            mainAxisExtent: cardHeight,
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

  // ==========================================================
  // DIRECTORY HEADER
  // ==========================================================

  Widget _buildDirectoryHeader({
    required bool isWide,
    required int total,
  }) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DISCOVER LOCAL BUSINESSES',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: AppTheme.accent,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Caraga Event Vendors',
          style: TextStyle(
            fontSize: isWide ? 29 : 23,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '$total local suppliers & small businesses across Region XIII',
          style: const TextStyle(
            fontSize: 12.5,
            color: AppTheme.textMuted,
            height: 1.4,
          ),
        ),
      ],
    );

    final action = ElevatedButton.icon(
      onPressed: _openListBusinessDialog,
      icon: const Icon(
        Icons.add_business_rounded,
        size: 19,
      ),
      label: const Text('List Your Business'),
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
      padding: EdgeInsets.all(isWide ? 24 : 16),
      decoration: BoxDecoration(
        gradient: AppTheme.softGradient,
        borderRadius: AppTheme.largeRadius,
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: content),
                const SizedBox(width: 20),
                action,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                content,
                const SizedBox(height: 15),
                action,
              ],
            ),
    );
  }

  // ==========================================================
  // SEARCH FIELD
  // ==========================================================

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
          hintText: 'Search vendor, city, or service...',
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
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: AppTheme.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          enabledBorder: const OutlineInputBorder(
            borderRadius: AppTheme.mediumRadius,
            borderSide: BorderSide(color: AppTheme.border),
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
    );
  }

  // ==========================================================
  // CATEGORY FILTERS
  // ==========================================================

  Widget _buildCategoryFilters(
    List<String> categories,
    String activeCategory,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(_formatCategoryLabel(category)),
                avatar: Icon(
                  category == 'ALL'
                      ? Icons.apps_rounded
                      : _iconForCategory(category),
                  size: 16,
                  color: activeCategory == category
                      ? Colors.white
                      : AppTheme.primary,
                ),
                selected: activeCategory == category,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _category = category);
                },
                selectedColor: AppTheme.primary,
                backgroundColor: AppTheme.surface,
                surfaceTintColor: Colors.transparent,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: activeCategory == category
                      ? Colors.white
                      : AppTheme.textBody,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                side: BorderSide(
                  color: activeCategory == category
                      ? AppTheme.primary
                      : AppTheme.border,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.pillRadius,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================================
  // RESULTS HEADER
  // ==========================================================

  Widget _buildResultsHeader(int filtered, int total) {
    return Row(
      children: [
        const Icon(
          Icons.storefront_outlined,
          size: 17,
          color: AppTheme.primary,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '$filtered of $total vendors',
            style: const TextStyle(
              color: AppTheme.textBody,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (_query.isNotEmpty || _category != 'ALL')
          TextButton(
            onPressed: _clearFilters,
            child: const Text(
              'Clear filters',
              style: TextStyle(fontSize: 12),
            ),
          )
        else
          IconButton(
            tooltip: 'Refresh vendors',
            onPressed: _reloadVendors,
            icon: const Icon(
              Icons.refresh_rounded,
              size: 20,
              color: AppTheme.primary,
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // ERROR AND EMPTY STATES
  // ==========================================================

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
            const Text(
              'Could not load vendors',
              style: TextStyle(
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
              onPressed: _reloadVendors,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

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
            const Text(
              'No vendors found',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try another keyword or category.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _clearFilters,
              child: const Text('Clear filters'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// PREMIUM VENDOR CARD
// ============================================================

class _VendorCard extends StatelessWidget {
  final Vendor vendor;
  final Color accentColor;
  final IconData icon;
  final String categoryLabel;
  final double photoHeight;
  final VoidCallback onTap;

  const _VendorCard({
    required this.vendor,
    required this.accentColor,
    required this.icon,
    required this.categoryLabel,
    required this.photoHeight,
    required this.onTap,
  });

  // ==========================================================
  // FALLBACK PHOTO
  // ==========================================================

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
                color: accentColor.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: accentColor,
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

  // ==========================================================
  // FULL ORIGINAL IMAGE VIEWER
  // ==========================================================

  void _openFullPhoto(
    BuildContext context,
    String imageUrl,
  ) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        final screenSize = MediaQuery.sizeOf(dialogContext);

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
                  padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
                  decoration: const BoxDecoration(
                    gradient: AppTheme.primaryGradient,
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vendor.businessName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Original business photo',
                              style: TextStyle(
                                color: Color(0xFFB5D8CC),
                                fontSize: 11,
                              ),
                            ),
                          ],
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

                // Full original image without cropping.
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
                          imageUrl,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                          filterQuality: FilterQuality.high,
                          loadingBuilder: (
                            context,
                            child,
                            progress,
                          ) {
                            if (progress == null) return child;

                            return const Center(
                              child: CircularProgressIndicator(
                                color: AppTheme.primaryLight,
                              ),
                            );
                          },
                          errorBuilder: (_, _, _) {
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
                    mainAxisAlignment: MainAxisAlignment.center,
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
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFB5D8CC),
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

  // ==========================================================
  // UNIFORM 3:2 VENDOR PHOTO
  // ==========================================================

  Widget _buildVendorPhoto(
    BuildContext context,
    String? resolvedUrl,
  ) {
    if (resolvedUrl == null || resolvedUrl.trim().isEmpty) {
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
              resolvedUrl,
              width: double.infinity,
              height: photoHeight,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;

                return const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: AppTheme.primary,
                      strokeWidth: 2,
                    ),
                  ),
                );
              },
              errorBuilder: (_, _, _) => _buildFallbackBanner(),
            ),
          ),

          // Subtle gradient behind the fullscreen button.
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
              borderRadius: AppTheme.smallRadius,
              child: IconButton(
                tooltip: 'View full photo',
                onPressed: () {
                  _openFullPhoto(context, resolvedUrl);
                },
                icon: const Icon(
                  Icons.fullscreen_rounded,
                  color: Colors.white,
                  size: 23,
                ),
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                padding: const EdgeInsets.all(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // DIRECTORY LISTING BADGE
  //
  // Indicates directory inclusion only.
  // Does not imply official verification or accreditation.
  // ==========================================================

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

  // ==========================================================
  // VENDOR CARD CONTENT
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = LocalDataService.resolveImageUrl(
      vendor.imageUrl,
    );

    final description = (vendor.description ?? '').trim().isNotEmpty
        ? vendor.description!
        : 'Local event supplier listed in the Caraga directory.';

    return Container(
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVendorPhoto(context, resolvedUrl),

              const Divider(
                height: 1,
                thickness: 1,
                color: AppTheme.borderLight,
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category and directory listing badge.
                      Wrap(
                        spacing: 8,
                        runSpacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            categoryLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                            ),
                          ),
                          _buildListingBadge(),
                        ],
                      ),

                      const SizedBox(height: 8),

                      Text(
                        vendor.businessName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                          height: 1.25,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppTheme.textMuted,
                        ),
                      ),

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
                              '${vendor.city}, ${vendor.province}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textBody,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryLight,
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

// ============================================================
// LIST YOUR BUSINESS DIALOG
// ORIGINAL BUSINESS SUBMISSION LOGIC RETAINED
// ============================================================

class _ListBusinessDialog extends StatefulWidget {
  final LocalDataService service;

  const _ListBusinessDialog({
    required this.service,
  });

  @override
  State<_ListBusinessDialog> createState() =>
      _ListBusinessDialogState();
}

class _ListBusinessDialogState extends State<_ListBusinessDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _customCategoryCtrl = TextEditingController();
  final _specCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  final _imagePicker = ImagePicker();

  String _category = 'PHOTOGRAPHY';
  String _city = 'Butuan City';

  LatLng? _pinnedLocation;

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;

  bool _submitting = false;
  bool _pickingImage = false;

  String? _error;

  // ==========================================================
  // CARAGA CITIES AND PROVINCES
  // ==========================================================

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

  // ==========================================================
  // BUSINESS CATEGORIES
  // ==========================================================

  static const List<Map<String, String>> _categories = [
    {
      'value': 'PHOTOGRAPHY',
      'label': 'Photography & Video',
    },
    {
      'value': 'DECOR_AND_FLORIST',
      'label': 'Decor & Florist',
    },
    {
      'value': 'SOUND_AND_LIGHTS',
      'label': 'Sound & Lights',
    },
    {
      'value': 'CATERING',
      'label': 'Catering Services',
    },
    {
      'value': 'CAKES_AND_PASTRIES',
      'label': 'Cakes & Pastries',
    },
    {
      'value': 'BEVERAGE',
      'label': 'Beverage / Coffee Cart',
    },
    {
      'value': 'LOCAL_EATERY',
      'label': 'Local Eatery',
    },
    {
      'value': 'PIZZERIA',
      'label': 'Pizzeria',
    },
    {
      'value': 'FOOD_AND_BEVERAGE',
      'label': 'Food & Beverage',
    },
    {
      'value': 'OTHERS',
      'label': 'Others (Specify)',
    },
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _customCategoryCtrl.dispose();
    _specCtrl.dispose();
    _descCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  // ==========================================================
  // CUSTOM CATEGORY
  // ==========================================================

  String _resolveCategoryValue() {
    if (_category != 'OTHERS') {
      return _category;
    }

    final cleaned = _customCategoryCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');

    if (cleaned.isEmpty) {
      return 'OTHER_SERVICES';
    }

    return cleaned.length > 50
        ? cleaned.substring(0, 50)
        : cleaned;
  }

  // ==========================================================
  // PHOTO PICKER
  // ==========================================================

  Future<void> _pickImage() async {
    if (_submitting || _pickingImage) return;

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

  // ==========================================================
  // LOCATION PICKER
  // ==========================================================

  Future<void> _pickLocationOnMap() async {
    if (_submitting || _pickingImage) return;

    final startPoint =
        _pinnedLocation ??
        (_cityCenters[_city] ?? const LatLng(8.9475, 125.5406));

    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialPoint: startPoint,
          initialCity: _city,
        ),
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _pinnedLocation = picked;
      });
    }
  }

  // ==========================================================
  // ORIGINAL ADMIN APPROVAL SUBMISSION
  // ==========================================================

  Future<void> _submit() async {
    if (_submitting || _pickingImage) return;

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

      if (_pickedImageBytes != null) {
        uploadedImageUrl = await widget.service.uploadImage(
          bytes: _pickedImageBytes!,
          filename: _pickedImageName ?? 'vendor.jpg',
          entityType: 'vendor',
        );
      }

      // Existing backend vendor creation API.
      await widget.service.createVendor(
        businessName: _nameCtrl.text.trim(),
        category: _resolveCategoryValue(),
        city: _city,
        province: _cityProvinces[_city] ?? 'Agusan del Norte',
        latitude: _pinnedLocation?.latitude,
        longitude: _pinnedLocation?.longitude,
        specialization: _specCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        contactNumber: _phoneCtrl.text.trim(),
        contactEmail: _emailCtrl.text.trim(),
        imageUrl: uploadedImageUrl,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // ==========================================================
  // INPUT DECORATION
  // ==========================================================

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
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(color: AppTheme.border),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(color: AppTheme.border),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.primary,
          width: 1.5,
        ),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(color: AppTheme.danger),
      ),
    );
  }

  Widget _sectionLabel(String label, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
                color: AppTheme.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // PHOTO UPLOAD PREVIEW
  // ==========================================================

  Widget _buildPhotoPicker() {
    if (_pickedImageBytes != null) {
      return Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: AppTheme.mediumRadius,
          border: Border.all(color: AppTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              height: 220,
              color: AppTheme.surfaceContainer,
              child: Image.memory(
                _pickedImageBytes!,
                width: double.infinity,
                height: 220,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                errorBuilder: (_, _, _) {
                  return const Center(
                    child: Text('Photo preview unavailable'),
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        size: 17,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _pickedImageName ?? 'Business photo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textBody,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: _submitting || _pickingImage
                            ? null
                            : _pickImage,
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 16,
                        ),
                        label: const Text('Change photo'),
                      ),
                      TextButton.icon(
                        onPressed: _submitting || _pickingImage
                            ? null
                            : () {
                                setState(() {
                                  _pickedImageBytes = null;
                                  _pickedImageName = null;
                                });
                              },
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                        ),
                        label: const Text('Remove'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.danger,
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
      color: AppTheme.surfaceContainerLow,
      borderRadius: AppTheme.mediumRadius,
      child: InkWell(
        onTap: _submitting || _pickingImage ? null : _pickImage,
        borderRadius: AppTheme.mediumRadius,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: AppTheme.mediumRadius,
            border: Border.all(color: AppTheme.border),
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
                  size: 32,
                ),
              const SizedBox(height: 8),
              const Text(
                'Add business photo',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Optional — select a photo from your gallery',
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

  // ==========================================================
  // ADMIN APPROVAL NOTICE
  // Approval is for directory publication.
  // ==========================================================

  Widget _buildApprovalNotice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: AppTheme.mediumRadius,
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.pending_actions_rounded,
            color: AppTheme.primary,
            size: 20,
          ),
          SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admin approval required',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Your business will appear in the directory '
                  'and map after it has been approved by the '
                  'administrator.',
                  style: TextStyle(
                    color: AppTheme.textBody,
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
  // BUSINESS SUBMISSION FORM
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final province = _cityProvinces[_city] ?? 'Agusan del Norte';
    final busy = _submitting || _pickingImage;

    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 24,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.extraLargeRadius,
        ),

        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: AppTheme.mediumRadius,
              ),
              child: const Icon(
                Icons.add_business_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GROW YOUR BUSINESS',
                    style: TextStyle(
                      color: AppTheme.accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'List Your Business',
                    style: TextStyle(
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
              absorbing: busy,
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Help Caraga event organizers '
                      'discover your local services '
                      'through the directory and map.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 16),

                    _buildApprovalNotice(),

                    const SizedBox(height: 20),

                    // BUSINESS PHOTO
                    _sectionLabel(
                      'BUSINESS PHOTO',
                      Icons.photo_outlined,
                    ),

                    _buildPhotoPicker(),

                    const SizedBox(height: 20),

                    // BUSINESS INFORMATION
                    _sectionLabel(
                      'BUSINESS INFORMATION',
                      Icons.storefront_outlined,
                    ),

                    TextFormField(
                      controller: _nameCtrl,
                      decoration: _fieldDecoration(
                        label: 'Business Name *',
                        hint: 'e.g. Butuan Lens & Moments',
                        icon: Icons.business_outlined,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your business name';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    // CATEGORY
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      dropdownColor: AppTheme.surface,
                      borderRadius: AppTheme.mediumRadius,
                      decoration: _fieldDecoration(
                        label: 'Category *',
                        icon: Icons.category_outlined,
                      ),
                      items: _categories.map((c) {
                        return DropdownMenuItem<String>(
                          value: c['value'],
                          child: Text(
                            c['label']!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: busy
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _category = value);
                              }
                            },
                    ),

                    // CUSTOM CATEGORY
                    if (_category == 'OTHERS') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _customCategoryCtrl,
                        decoration: _fieldDecoration(
                          label: 'Specify Business Category *',
                          hint: 'e.g. Makeup Artist, Host, Photobooth',
                        ),
                        validator: (value) {
                          if (_category == 'OTHERS' &&
                              (value == null || value.trim().isEmpty)) {
                            return 'Please specify your business category';
                          }
                          return null;
                        },
                      ),
                    ],

                    const SizedBox(height: 12),

                    // SPECIALIZATION
                    TextFormField(
                      controller: _specCtrl,
                      decoration: _fieldDecoration(
                        label: 'Specialization / Tagline',
                        hint: 'Wedding photography, balloon arch...',
                        icon: Icons.auto_awesome_outlined,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // BUSINESS LOCATION
                    _sectionLabel(
                      'BUSINESS LOCATION',
                      Icons.location_on_outlined,
                    ),

                    DropdownButtonFormField<String>(
                      initialValue: _city,
                      isExpanded: true,
                      dropdownColor: AppTheme.surface,
                      borderRadius: AppTheme.mediumRadius,
                      decoration: _fieldDecoration(
                        label: 'Caraga City / Municipality *',
                        helper: 'Province: $province',
                        icon: Icons.location_city_outlined,
                      ),
                      items: _cityProvinces.keys.map((city) {
                        return DropdownMenuItem<String>(
                          value: city,
                          child: Text(
                            city,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: busy
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _city = value);
                              }
                            },
                    ),

                    const SizedBox(height: 12),

                    // EXACT LOCATION PICKER
                    OutlinedButton.icon(
                      onPressed: busy ? null : _pickLocationOnMap,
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
                        style: const TextStyle(fontSize: 12),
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

                    const SizedBox(height: 20),

                    // ABOUT AND CONTACT
                    _sectionLabel(
                      'ABOUT & CONTACT INFORMATION',
                      Icons.info_outline_rounded,
                    ),

                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: _fieldDecoration(
                        label: 'About Your Services',
                        hint: 'Describe packages, rates, or coverage area...',
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: _fieldDecoration(
                        label: 'Contact Number',
                        hint: '09XX XXX XXXX',
                        icon: Icons.phone_outlined,
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _fieldDecoration(
                        label: 'Contact Email',
                        hint: 'business@email.com',
                        icon: Icons.email_outlined,
                      ),
                    ),

                    // ERROR MESSAGE
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: AppTheme.dangerLight,
                          borderRadius: AppTheme.smallRadius,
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

                    // SUBMISSION LOADING STATE
                    if (_submitting) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(
                        color: AppTheme.primary,
                        backgroundColor: AppTheme.primaryLight,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Submitting your business...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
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

        actions: [
          TextButton(
            onPressed: busy
                ? null
                : () {
                    Navigator.of(context).pop(false);
                  },
            child: const Text('Cancel'),
          ),

          ElevatedButton(
            onPressed: busy ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primary,
                    ),
                  )
                : const Text('Submit for Approval'),
          ),
        ],
      ),
    );
  }
}