import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/vendors/vendor_detail_screen.dart';
import 'package:venue_vendor_finder/features/venues/venue_detail_screen.dart';

enum MapFilterType { all, venues, vendors }

// ============================================================
// MAP SCREEN
//
// Supports normal map browsing and direct navigation
// from VendorDetailScreen and VenueDetailScreen.
// ============================================================

class MapScreen extends StatefulWidget {
  final String? initialVendorId;
  final String? initialVenueId;
  final bool embeddedInHome;

  const MapScreen({
    super.key,
    this.initialVendorId,
    this.initialVenueId,
    this.embeddedInHome = false,
  }) : assert(
          initialVendorId == null || initialVenueId == null,
        );

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  final GlobalKey _mapKey = GlobalKey();
  final _searchController = TextEditingController();

  late Future<_MapData> _dataFuture;

  MapFilterType _activeFilter = MapFilterType.all;

  String _searchQuery = '';

  bool _isRefreshing = false;
  bool _mobileResultsExpanded = false;
  bool _mapReady = false;

  // NEW: Direct map navigation state.

  bool _initialFocusPending = true;
  String? _initialFocusMessage;

  Venue? _selectedVenue;
  Vendor? _selectedVendor;

  static const LatLng _defaultCenter = LatLng(
    9.1232,
    125.5348,
  );

  static const Color _venueColor = Color(0xFF0F766E);
  static const Color _vendorColor = Color(0xFFE11D48);

  static const Color _borderColor = AppTheme.border;
  static const Color _textColor = AppTheme.textDark;
  static const Color _mutedColor = AppTheme.textMuted;

  // ==========================================================
  // DIRECT NAVIGATION HELPERS
  // ==========================================================

  bool get _openedFromDetails =>
      !widget.embeddedInHome &&
      (widget.initialVendorId != null ||
          widget.initialVenueId != null);

  LatLng get _initialMapCenter {
    final vendor = _selectedVendor;
    final venue = _selectedVenue;

    if (vendor != null) {
      return LatLng(
        vendor.latitude,
        vendor.longitude,
      );
    }

    if (venue != null) {
      return LatLng(
        venue.latitude,
        venue.longitude,
      );
    }

    return _defaultCenter;
  }

  double get _initialMapZoom =>
      _selectedVendor != null ||
              _selectedVenue != null
          ? 15.0
          : 10.5;

  bool _hasValidCoordinates(
    double latitude,
    double longitude,
  ) {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180 &&
        !(latitude == 0 && longitude == 0);
  }

  // ==========================================================
  // INITIALIZATION AND RESOURCE CLEANUP
  // ==========================================================

  @override
  void initState() {
    super.initState();

    _dataFuture = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();

    super.dispose();
  }

  // ==========================================================
  // LOAD EXISTING APPROVED VENDORS AND VENUES
  // ==========================================================

  Future<_MapData> _load() async {
    final service = LocalDataService();

    final vendors = await service.loadVendors();
    final venues = await service.loadVenues();

    // NEW: Automatically select the requested establishment
    // before rendering the interactive map.

    if (mounted && _initialFocusPending) {
      _initialFocusPending = false;

      _applyInitialFocus(
        vendors: vendors,
        venues: venues,
      );
    }

    return _MapData(
      vendors: vendors,
      venues: venues,
    );
  }

  // ==========================================================
  // AUTOMATIC FOCUS FROM VIEW IN MAP BUTTON
  // ==========================================================

  void _applyInitialFocus({
    required List<Vendor> vendors,
    required List<Venue> venues,
  }) {
    final vendorId = widget.initialVendorId;
    final venueId = widget.initialVenueId;

    if (vendorId != null) {
      for (final vendor in vendors) {
        if (vendor.id == vendorId &&
            _hasValidCoordinates(
              vendor.latitude,
              vendor.longitude,
            )) {
          _selectedVendor = vendor;
          _selectedVenue = null;

          _activeFilter = MapFilterType.vendors;

          _mobileResultsExpanded = false;

          return;
        }
      }

      _initialFocusMessage =
          'This vendor is no longer available on the map.';
    } else if (venueId != null) {
      for (final venue in venues) {
        if (venue.id == venueId &&
            _hasValidCoordinates(
              venue.latitude,
              venue.longitude,
            )) {
          _selectedVenue = venue;
          _selectedVendor = null;

          _activeFilter = MapFilterType.venues;

          _mobileResultsExpanded = false;

          return;
        }
      }

      _initialFocusMessage =
          'This venue is no longer available on the map.';
    }
  }

  // ==========================================================
  // SAFE MAP CONTROLLER
  // ==========================================================

  bool get _canControlMap =>
      mounted &&
      _mapReady &&
      !_isRefreshing &&
      _mapKey.currentContext != null;

  void _onMapReady() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _mapKey.currentContext == null) {
        return;
      }

      setState(() {
        _mapReady = true;
      });

      final message = _initialFocusMessage;

      if (message != null) {
        _initialFocusMessage = null;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });
  }

  void _moveMap(LatLng point, double zoom) {
    if (!_canControlMap) return;

    _mapController.move(
      point,
      zoom.clamp(8.0, 18.0).toDouble(),
    );
  }

  void _changeZoom(double amount) {
    if (!_canControlMap) return;

    final camera = _mapController.camera;

    _moveMap(
      camera.center,
      camera.zoom + amount,
    );
  }

  // ==========================================================
  // REFRESH MAP DATA
  // ==========================================================

  Future<void> _refreshMapData() async {
    if (!mounted || _isRefreshing) return;

    FocusScope.of(context).unfocus();

    final future = _load();

    setState(() {
      _isRefreshing = true;
      _mapReady = false;

      _selectedVenue = null;
      _selectedVendor = null;

      _mobileResultsExpanded = false;

      _dataFuture = future;
    });

    try {
      await future;

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Map pins refreshed!'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      // FutureBuilder handles the error.
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  // ==========================================================
  // SELECT VENUES AND VENDORS
  // ==========================================================

  void _selectVenue(Venue v) {
    if (!_canControlMap) return;

    if (!_hasValidCoordinates(
      v.latitude,
      v.longitude,
    )) {
      _showUnavailableLocation();

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _selectedVenue = v;
      _selectedVendor = null;

      _mobileResultsExpanded = false;
    });

    _moveMap(
      LatLng(v.latitude, v.longitude),
      13.5,
    );
  }

  void _selectVendor(Vendor v) {
    if (!_canControlMap) return;

    if (!_hasValidCoordinates(
      v.latitude,
      v.longitude,
    )) {
      _showUnavailableLocation();

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _selectedVendor = v;
      _selectedVenue = null;

      _mobileResultsExpanded = false;
    });

    _moveMap(
      LatLng(v.latitude, v.longitude),
      13.5,
    );
  }

  void _showUnavailableLocation() {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Map coordinates are unavailable for this listing.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _clearSelection() {
    setState(() {
      _selectedVenue = null;
      _selectedVendor = null;
    });
  }

  void _centerMap() {
    if (!_canControlMap) return;

    FocusScope.of(context).unfocus();

    _moveMap(_defaultCenter, 10.5);

    setState(() {
      _selectedVenue = null;
      _selectedVendor = null;

      _mobileResultsExpanded = false;
    });
  }

  // ==========================================================
  // SEARCH AND FILTER LOGIC
  // ==========================================================

  void _updateSearch(
    String value, {
    required bool mobile,
  }) {
    setState(() {
      _searchQuery = value;

      _selectedVenue = null;
      _selectedVendor = null;

      if (mobile) {
        _mobileResultsExpanded = true;
      }
    });
  }

  void _clearSearch({
    required bool mobile,
  }) {
    _searchController.clear();

    _updateSearch(
      '',
      mobile: mobile,
    );
  }

  void _toggleMobileResults() {
    if (_mobileResultsExpanded) {
      FocusScope.of(context).unfocus();
    }

    setState(() {
      _mobileResultsExpanded = !_mobileResultsExpanded;

      if (_mobileResultsExpanded) {
        _selectedVenue = null;
        _selectedVendor = null;
      }
    });
  }

  void _changeFilter(MapFilterType filter) {
    setState(() {
      _activeFilter = filter;

      if (filter == MapFilterType.venues) {
        _selectedVendor = null;
      }

      if (filter == MapFilterType.vendors) {
        _selectedVenue = null;
      }
    });
  }

  bool _matchesSearch(
    String query,
    List<String> values,
  ) {
    return query.isEmpty ||
        values.any(
          (value) => value.toLowerCase().contains(query),
        );
  }

  // ==========================================================
  // MAIN MAP SCREEN
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,

      resizeToAvoidBottomInset: true,

      appBar: AppBar(
        // NEW: Show Back button when opened from details.

        automaticallyImplyLeading: _openedFromDetails,

        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 12,
        toolbarHeight: 64,

        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),

              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: AppTheme.smallRadius,
              ),

              child: const Icon(
                Icons.map_rounded,
                color: AppTheme.primary,
                size: 21,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Caraga Geotag Explorer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    _openedFromDetails
                        ? 'Explore the selected location'
                        : 'Discover venues and local vendors',

                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      color: _mutedColor,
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
            tooltip: 'Refresh Map Pins',

            onPressed: _isRefreshing
                ? null
                : _refreshMapData,

            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primary,
                    ),
                  )
                : const Icon(
                    Icons.refresh_rounded,
                    color: AppTheme.primary,
                  ),
          ),

          IconButton(
            tooltip: 'Re-center Map',

            onPressed: _isRefreshing
                ? null
                : _centerMap,

            icon: const Icon(
              Icons.my_location_rounded,
              color: AppTheme.primary,
            ),
          ),

          const SizedBox(width: 4),
        ],

        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: _borderColor,
          ),
        ),
      ),

      body: FutureBuilder<_MapData>(
        future: _dataFuture,

        builder: (context, snapshot) {
          if (snapshot.connectionState !=
              ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppTheme.primary,
              ),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return _buildErrorState(snapshot.error);
          }

          final data = snapshot.data!;

          final query =
              _searchQuery.trim().toLowerCase();

          final matchedVenues = data.venues.where((v) {
            return _matchesSearch(
              query,
              [
                v.name,
                v.city,
                v.province,
              ],
            );
          }).toList();

          final matchedVendors = data.vendors.where((v) {
            return _matchesSearch(
              query,
              [
                v.businessName,
                v.city,
                v.province,
                v.category,
              ],
            );
          }).toList();

          final displayedVenues =
              _activeFilter == MapFilterType.vendors
                  ? <Venue>[]
                  : matchedVenues;

          final displayedVendors =
              _activeFilter == MapFilterType.venues
                  ? <Vendor>[]
                  : matchedVendors;

          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;

              // Prevent rendering on unavailable dimensions.

              if (!width.isFinite ||
                  !height.isFinite ||
                  width < 120 ||
                  height < 100) {
                return const SizedBox.shrink();
              }

              final isWide =
                  width >= 900 && height >= 200;

              final keyboardVisible =
                  MediaQuery.viewInsetsOf(context).bottom > 0;

              return Row(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                children: [
                  // DESKTOP SIDEBAR

                  SizedBox(
                    width: isWide ? 380 : 0,

                    child: isWide
                        ? _buildSidebarList(
                            filteredVenues: displayedVenues,
                            filteredVendors: displayedVendors,
                          )
                        : null,
                  ),

                  // RESPONSIVE INTERACTIVE MAP

                  Expanded(
                    key: const ValueKey('map_workspace'),

                    child: LayoutBuilder(
                      builder: (context, mapConstraints) {
                        return _buildMapWorkspace(
                          isWide: isWide,

                          keyboardVisible: keyboardVisible,

                          availableHeight:
                              mapConstraints.maxHeight,

                          displayedVenues:
                              displayedVenues,

                          displayedVendors:
                              displayedVendors,

                          totalVenueCount:
                              matchedVenues.length,

                          totalVendorCount:
                              matchedVendors.length,
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE MAP WORKSPACE
  // ==========================================================

  Widget _buildMapWorkspace({
    required bool isWide,
    required bool keyboardVisible,
    required double availableHeight,
    required List<Venue> displayedVenues,
    required List<Vendor> displayedVendors,
    required int totalVenueCount,
    required int totalVendorCount,
  }) {
    final showActions =
        !keyboardVisible &&
        availableHeight >= 300 &&
        (isWide || !_mobileResultsExpanded);

    final showPopup =
        !keyboardVisible &&
        availableHeight >= 270 &&
        (isWide || !_mobileResultsExpanded);

    final popupMaxHeight =
        (availableHeight - (isWide ? 110 : 160))
            .clamp(0.0, 360.0)
            .toDouble();

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,

      children: [
        // ====================================================
        // ORIGINAL INTERACTIVE MAP
        //
        // NEW: Center on selected establishment automatically.
        // ====================================================

        FlutterMap(
          key: _mapKey,

          mapController: _mapController,

          options: MapOptions(
            initialCenter: _initialMapCenter,

            initialZoom: _initialMapZoom,

            minZoom: 8.0,
            maxZoom: 18.0,

            onMapReady: _onMapReady,
          ),

          children: [
            // ORIGINAL CARTO MAP TILES

            TileLayer(
              urlTemplate:
                  'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png?key=cb1_54pd_1_ac008f6dcbacfdb3575f73c1',

              subdomains: const [
                'a',
                'b',
                'c',
                'd',
              ],

              retinaMode:
                  RetinaMode.isHighDensity(context),

              userAgentPackageName:
                  'com.example.venue_vendor_finder',
            ),

            // ORIGINAL MAP MARKERS
            // Skip missing or invalid coordinates.

            MarkerLayer(
              markers: [
                ...displayedVenues
                    .where(
                      (v) => _hasValidCoordinates(
                        v.latitude,
                        v.longitude,
                      ),
                    )
                    .map(_buildVenueMarker),

                ...displayedVendors
                    .where(
                      (v) => _hasValidCoordinates(
                        v.latitude,
                        v.longitude,
                      ),
                    )
                    .map(_buildVendorMarker),
              ],
            ),

            // MAP ATTRIBUTION

            const SimpleAttributionWidget(
              source: Text(
                'OpenStreetMap contributors | CARTO',

                style: TextStyle(
                  fontSize: 10,
                  color: Colors.black87,
                ),
              ),

              backgroundColor: Color(0xEFFFFFFF),
            ),
          ],
        ),

        // ====================================================
        // DESKTOP FILTER BAR
        // ====================================================

        if (isWide)
          Positioned(
            top: 14,
            left: 14,
            right: 14,

            child: Align(
              alignment: Alignment.topLeft,

              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,

                child: _buildFilterBar(
                  totalVenueCount: totalVenueCount,
                  totalVendorCount: totalVendorCount,
                ),
              ),
            ),
          ),

        // ====================================================
        // MAP ACTION BUTTONS
        // ====================================================

        if (showActions)
          Positioned(
            right: 12,
            bottom: 36,

            child: _buildMapActions(),
          ),

        // ====================================================
        // SELECTED VENUE OR VENDOR INFORMATION POPUP
        // ====================================================

        if (showPopup &&
            popupMaxHeight >= 100 &&
            (_selectedVenue != null ||
                _selectedVendor != null))
          Positioned(
            left: 12,

            right: showActions ? 72 : 12,

            bottom: 36,

            child: Align(
              alignment: Alignment.bottomLeft,

              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 360,
                  maxHeight: popupMaxHeight,
                ),

                child: SingleChildScrollView(
                  child: _selectedVenue != null
                      ? _buildVenueCardPopup(
                          _selectedVenue!,
                        )
                      : _buildVendorCardPopup(
                          _selectedVendor!,
                        ),
                ),
              ),
            ),
          ),

        // ====================================================
        // MOBILE SEARCH AND FILTER CONTROLS
        // ====================================================

        if (!isWide)
          Positioned(
            top: 10,
            left: 10,
            right: 10,

            child: _buildMobileControls(
              filteredVenues: displayedVenues,

              filteredVendors: displayedVendors,

              totalVenueCount: totalVenueCount,

              totalVendorCount: totalVendorCount,

              availableHeight: availableHeight,
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // MOBILE SEARCH CONTROLS
  // ==========================================================

  Widget _buildMobileControls({
    required List<Venue> filteredVenues,
    required List<Vendor> filteredVendors,
    required int totalVenueCount,
    required int totalVendorCount,
    required double availableHeight,
  }) {
    final resultCount =
        filteredVenues.length + filteredVendors.length;

    final showFilters = availableHeight >= 180;

    final maxPanelHeight =
        (availableHeight - 24)
            .clamp(0.0, 450.0)
            .toDouble();

    final resultsHeight =
        (maxPanelHeight - (showFilters ? 122.0 : 66.0))
            .clamp(0.0, 270.0)
            .toDouble();

    if (maxPanelHeight < 60) {
      return const SizedBox.shrink();
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: maxPanelHeight,
      ),

      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Material(
              color: AppTheme.surface,

              elevation: 2,

              shadowColor: const Color(0x22000000),

              borderRadius: AppTheme.mediumRadius,

              child: Padding(
                padding: const EdgeInsets.all(5),

                child: Row(
                  children: [
                    Expanded(
                      child: _buildSearchField(
                        mobile: true,
                      ),
                    ),

                    const SizedBox(width: 5),

                    Material(
                      color: _mobileResultsExpanded
                          ? AppTheme.primary
                          : AppTheme.primaryLight,

                      borderRadius: AppTheme.smallRadius,

                      child: IconButton(
                        tooltip: _mobileResultsExpanded
                            ? 'Hide results'
                            : 'Show search results',

                        onPressed: _toggleMobileResults,

                        icon: Icon(
                          _mobileResultsExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.format_list_bulleted_rounded,

                          color: _mobileResultsExpanded
                              ? Colors.white
                              : AppTheme.primary,

                          size: 21,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // MOBILE FILTERS

            if (showFilters) ...[
              const SizedBox(height: 8),

              Align(
                alignment: Alignment.centerLeft,

                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,

                  child: _buildFilterBar(
                    totalVenueCount: totalVenueCount,

                    totalVendorCount: totalVendorCount,
                  ),
                ),
              ),
            ],

            // MOBILE SEARCH RESULTS

            if (_mobileResultsExpanded &&
                resultsHeight >= 100) ...[
              const SizedBox(height: 8),

              SizedBox(
                height: resultsHeight,

                child: Material(
                  color: AppTheme.surface,

                  elevation: 3,

                  shadowColor: const Color(0x22000000),

                  borderRadius: AppTheme.mediumRadius,

                  clipBehavior: Clip.antiAlias,

                  child: Column(
                    children: [
                      SizedBox(
                        height: 44,

                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: 12,
                            right: 4,
                          ),

                          child: Row(
                            children: [
                              const Icon(
                                Icons.list_alt_rounded,
                                color: AppTheme.primary,
                                size: 18,
                              ),

                              const SizedBox(width: 7),

                              Expanded(
                                child: Text(
                                  '$resultCount Search Results',

                                  maxLines: 1,

                                  overflow:
                                      TextOverflow.ellipsis,

                                  style: const TextStyle(
                                    fontSize: 12,

                                    fontWeight:
                                        FontWeight.w800,

                                    color: _textColor,
                                  ),
                                ),
                              ),

                              IconButton(
                                tooltip: 'Close results',

                                onPressed:
                                    _toggleMobileResults,

                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: _mutedColor,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const Divider(
                        height: 1,
                        color: _borderColor,
                      ),

                      Expanded(
                        child: _buildResultsList(
                          filteredVenues:
                              filteredVenues,

                          filteredVendors:
                              filteredVendors,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // SHARED SEARCH FIELD
  // ==========================================================

  Widget _buildSearchField({
    required bool mobile,
  }) {
    return TextField(
      controller: _searchController,

      textInputAction: TextInputAction.search,

      style: TextStyle(
        fontSize: mobile ? 12 : 14,
        color: _textColor,
      ),

      onTap: () {
        if (mobile && !_mobileResultsExpanded) {
          setState(() {
            _mobileResultsExpanded = true;

            _selectedVenue = null;
            _selectedVendor = null;
          });
        }
      },

      onChanged: (value) {
        _updateSearch(
          value,
          mobile: mobile,
        );
      },

      onSubmitted: (_) {
        FocusScope.of(context).unfocus();
      },

      decoration: InputDecoration(
        hintText: mobile
            ? 'Search venue or vendor...'
            : 'Search venue, vendor, or city...',

        hintStyle: TextStyle(
          fontSize: mobile ? 11.5 : 13,
          color: _mutedColor,
        ),

        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 19,
          color: AppTheme.primary,
        ),

        prefixIconConstraints: const BoxConstraints(
          minWidth: 36,
          minHeight: 36,
        ),

        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',

                icon: const Icon(
                  Icons.close_rounded,
                  size: 17,
                ),

                onPressed: () {
                  _clearSearch(
                    mobile: mobile,
                  );
                },
              )
            : null,

        filled: true,

        fillColor: AppTheme.surfaceSoft,

        isDense: true,

        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),

        border: const OutlineInputBorder(
          borderRadius: AppTheme.mediumRadius,

          borderSide: BorderSide(
            color: _borderColor,
          ),
        ),

        enabledBorder: const OutlineInputBorder(
          borderRadius: AppTheme.mediumRadius,

          borderSide: BorderSide(
            color: _borderColor,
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
    );
  }

  // ==========================================================
  // DESKTOP SIDEBAR
  // ==========================================================

  Widget _buildSidebarList({
    required List<Venue> filteredVenues,
    required List<Vendor> filteredVendors,
  }) {
    final total =
        filteredVenues.length + filteredVendors.length;

    return Material(
      color: AppTheme.surface,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              16,
              16,
              12,
            ),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                const Text(
                  'EXPLORE CARAGA',

                  style: TextStyle(
                    color: AppTheme.accent,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Find a location',

                  style: TextStyle(
                    color: _textColor,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  '$total matching locations',

                  style: const TextStyle(
                    color: _mutedColor,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 12),

                _buildSearchField(
                  mobile: false,
                ),
              ],
            ),
          ),

          const Divider(
            height: 1,
            color: _borderColor,
          ),

          Expanded(
            child: _buildResultsList(
              filteredVenues: filteredVenues,

              filteredVendors: filteredVendors,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SHARED SCROLLABLE RESULTS
  // ==========================================================

  Widget _buildResultsList({
    required List<Venue> filteredVenues,
    required List<Vendor> filteredVendors,
  }) {
    if (filteredVenues.isEmpty &&
        filteredVendors.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16),

          child: Text(
            'No matching venues or vendors found.',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 12,
              color: _mutedColor,
            ),
          ),
        ),
      );
    }

    return ListView(
      primary: false,

      padding: const EdgeInsets.symmetric(
        vertical: 6,
      ),

      keyboardDismissBehavior:
          ScrollViewKeyboardDismissBehavior.onDrag,

      children: [
        if (filteredVenues.isNotEmpty) ...[
          _buildSectionHeading(
            'VENUES & RESORTS (${filteredVenues.length})',
          ),

          ...filteredVenues.map(
            _buildVenueListTile,
          ),
        ],

        if (filteredVendors.isNotEmpty) ...[
          _buildSectionHeading(
            'EVENT VENDORS & SERVICES '
            '(${filteredVendors.length})',
          ),

          ...filteredVendors.map(
            _buildVendorListTile,
          ),
        ],
      ],
    );
  }

  Widget _buildSectionHeading(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        12,
        16,
        8,
      ),

      child: Text(
        title,

        style: const TextStyle(
          color: AppTheme.primary,
          fontSize: 10.5,
          letterSpacing: 0.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // ==========================================================
  // FILTER BAR
  // ==========================================================

  Widget _buildFilterBar({
    required int totalVenueCount,
    required int totalVendorCount,
  }) {
    final totalCount =
        totalVenueCount + totalVendorCount;

    return Material(
      color: AppTheme.surface,

      elevation: 2,

      shadowColor: const Color(0x18000000),

      borderRadius: AppTheme.mediumRadius,

      clipBehavior: Clip.antiAlias,

      child: Padding(
        padding: const EdgeInsets.all(5),

        child: Row(
          mainAxisSize: MainAxisSize.min,

          children: [
            _buildFilterChip(
              label: 'All ($totalCount)',

              isSelected:
                  _activeFilter == MapFilterType.all,

              onTap: () {
                _changeFilter(
                  MapFilterType.all,
                );
              },
            ),

            const SizedBox(width: 4),

            _buildFilterChip(
              label: 'Venues ($totalVenueCount)',

              icon: Icons.apartment_rounded,

              isSelected:
                  _activeFilter == MapFilterType.venues,

              onTap: () {
                _changeFilter(
                  MapFilterType.venues,
                );
              },
            ),

            const SizedBox(width: 4),

            _buildFilterChip(
              label: 'Vendors ($totalVendorCount)',

              icon: Icons.storefront_rounded,

              isSelected:
                  _activeFilter == MapFilterType.vendors,

              onTap: () {
                _changeFilter(
                  MapFilterType.vendors,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // FILTER CHIP
  // ==========================================================

  Widget _buildFilterChip({
    required String label,
    IconData? icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final foreground = isSelected
        ? Colors.white
        : AppTheme.textBody;

    return Material(
      color: isSelected
          ? AppTheme.primary
          : Colors.transparent,

      borderRadius: AppTheme.smallRadius,

      child: InkWell(
        onTap: onTap,

        borderRadius: AppTheme.smallRadius,

        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 9,
          ),

          child: Row(
            mainAxisSize: MainAxisSize.min,

            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: foreground,
                ),

                const SizedBox(width: 4),
              ],

              Text(
                label,

                style: TextStyle(
                  color: foreground,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // ORIGINAL MAP MARKERS
  // ==========================================================

  Marker _buildVenueMarker(Venue v) {
    return _buildMarker(
      latitude: v.latitude,

      longitude: v.longitude,

      color: _venueColor,

      icon: Icons.villa_rounded,

      iconSize: 20,

      isSelected: _selectedVenue?.id == v.id,

      onTap: () => _selectVenue(v),
    );
  }

  Marker _buildVendorMarker(Vendor v) {
    return _buildMarker(
      latitude: v.latitude,

      longitude: v.longitude,

      color: _vendorColor,

      icon: Icons.storefront_rounded,

      iconSize: 19,

      isSelected: _selectedVendor?.id == v.id,

      onTap: () => _selectVendor(v),
    );
  }

  // ==========================================================
  // CUSTOM ANIMATED MAP MARKER
  // ==========================================================

  Marker _buildMarker({
    required double latitude,
    required double longitude,
    required Color color,
    required IconData icon,
    required double iconSize,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Marker(
      point: LatLng(
        latitude,
        longitude,
      ),

      width: isSelected ? 48 : 40,

      height: isSelected ? 48 : 40,

      child: GestureDetector(
        onTap: onTap,

        child: AnimatedContainer(
          duration: const Duration(
            milliseconds: 180,
          ),

          decoration: BoxDecoration(
            color: color,

            shape: BoxShape.circle,

            border: Border.all(
              color: isSelected
                  ? Colors.amberAccent
                  : Colors.white,

              width: isSelected ? 3 : 2,
            ),

            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),

          child: Center(
            child: Icon(
              icon,
              color: Colors.white,
              size: iconSize,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // VENUE AND VENDOR LIST ITEMS
  // ==========================================================

  Widget _buildVenueListTile(Venue v) {
    return _buildListingTile(
      title: v.name,

      subtitle: '${v.city} • Cap: ${v.capacity} pax',

      icon: Icons.villa_outlined,

      color: _venueColor,

      isSelected: _selectedVenue?.id == v.id,

      onTap: () => _selectVenue(v),
    );
  }

  Widget _buildVendorListTile(Vendor v) {
    return _buildListingTile(
      title: v.businessName,

      subtitle: '${v.city} • ${v.category}',

      icon: Icons.storefront_outlined,

      color: _vendorColor,

      isSelected: _selectedVendor?.id == v.id,

      onTap: () => _selectVendor(v),
    );
  }

  // ==========================================================
  // LIST TILE WITH MATERIAL ANCESTOR
  // ==========================================================

  Widget _buildListingTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 2,
      ),

      child: Material(
        color: isSelected
            ? AppTheme.primaryLight
            : AppTheme.surface,

        borderRadius: AppTheme.smallRadius,

        clipBehavior: Clip.antiAlias,

        child: ListTile(
          selected: isSelected,

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 4,
          ),

          leading: Container(
            width: 38,
            height: 38,

            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.12,
              ),

              borderRadius: AppTheme.smallRadius,
            ),

            child: Icon(
              icon,
              color: color,
              size: 19,
            ),
          ),

          title: Text(
            title,

            maxLines: 2,

            overflow: TextOverflow.ellipsis,

            style: TextStyle(
              color: _textColor,
              fontSize: 12.5,

              fontWeight: isSelected
                  ? FontWeight.w800
                  : FontWeight.w600,
            ),
          ),

          subtitle: Text(
            subtitle,

            maxLines: 2,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(
              color: _mutedColor,
              fontSize: 11,
            ),
          ),

          trailing: const Icon(
            Icons.chevron_right_rounded,
            color: AppTheme.primary,
            size: 17,
          ),

          onTap: onTap,
        ),
      ),
    );
  }

  // ==========================================================
  // VENUE POPUP
  //
  // Listed in Caraga means directory inclusion only.
  // It does not represent official accreditation.
  // ==========================================================

  Widget _buildVenueCardPopup(Venue v) {
    return _buildPopupCard(
      badgeText: 'Listed in Caraga',

      badgeIcon: Icons.villa_outlined,

      badgeColor: _venueColor,

      title: v.name,

      location: '${v.city}, ${v.province}',

      extraInfo: 'Cap: ${v.capacity} pax',

      price: v.priceRange.isNotEmpty
          ? v.priceRange
          : 'Standard Rates',

      buttonText: 'View Details',

      buttonColor: AppTheme.primary,

      onPressed: () {
        // If this map was opened from the same venue profile,
        // return to that profile instead of opening a duplicate.

        if (!widget.embeddedInHome &&
            widget.initialVenueId == v.id &&
            Navigator.of(context).canPop()) {
          Navigator.of(context).pop();

          return;
        }

        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VenueDetailScreen(
              venue: v,
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // VENDOR POPUP
  // ==========================================================

  Widget _buildVendorCardPopup(Vendor v) {
    return _buildPopupCard(
      badgeText: v.category,

      badgeIcon: Icons.storefront_rounded,

      badgeColor: _vendorColor,

      title: v.businessName,

      location: '${v.city}, ${v.province}',

      buttonText: 'View Profile',

      buttonColor: AppTheme.primary,

      onPressed: () {
        // If this map was opened from the same vendor profile,
        // return to that profile instead of opening a duplicate.

        if (!widget.embeddedInHome &&
            widget.initialVendorId == v.id &&
            Navigator.of(context).canPop()) {
          Navigator.of(context).pop();

          return;
        }

        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VendorDetailScreen(
              vendor: v,
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // RESPONSIVE POPUP CARD
  // ==========================================================

  Widget _buildPopupCard({
    required String badgeText,
    required IconData badgeIcon,
    required Color badgeColor,
    required String title,
    required String location,
    String? extraInfo,
    String? price,
    required String buttonText,
    required Color buttonColor,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: AppTheme.surface,

      elevation: 4,

      shadowColor: const Color(0x33000000),

      borderRadius: AppTheme.largeRadius,

      clipBehavior: Clip.antiAlias,

      child: Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          mainAxisSize: MainAxisSize.min,

          children: [
            // POPUP BADGE AND CLOSE BUTTON

            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,

                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),

                      decoration: BoxDecoration(
                        color: badgeColor.withValues(
                          alpha: 0.10,
                        ),

                        borderRadius: AppTheme.smallRadius,
                      ),

                      child: Row(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          Icon(
                            badgeIcon,
                            color: badgeColor,
                            size: 14,
                          ),

                          const SizedBox(width: 4),

                          Flexible(
                            child: Text(
                              badgeText,

                              maxLines: 2,

                              overflow:
                                  TextOverflow.ellipsis,

                              style: TextStyle(
                                color: badgeColor,
                                fontSize: 10.5,

                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                IconButton(
                  tooltip: 'Close details',

                  onPressed: _clearSelection,

                  icon: const Icon(
                    Icons.close_rounded,
                    color: _mutedColor,
                    size: 18,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 4),

            // SELECTED ESTABLISHMENT NAME

            Text(
              title,

              style: const TextStyle(
                color: _textColor,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),

            const SizedBox(height: 7),

            // ESTABLISHMENT LOCATION

            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: AppTheme.primary,
                  size: 15,
                ),

                const SizedBox(width: 5),

                Expanded(
                  child: Text(
                    location,

                    style: const TextStyle(
                      color: _mutedColor,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),

            // VENUE CAPACITY

            if (extraInfo != null) ...[
              const SizedBox(height: 7),

              Text(
                extraInfo,

                style: const TextStyle(
                  color: AppTheme.textBody,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            // VENUE RENTAL PRICE

            if (price != null) ...[
              const SizedBox(height: 10),

              Text(
                price,

                style: const TextStyle(
                  color: AppTheme.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],

            const SizedBox(height: 12),

            // OPEN VENDOR OR VENUE DETAILS

            ElevatedButton(
              onPressed: onPressed,

              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,

                foregroundColor: Colors.white,

                elevation: 0,

                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),

                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.smallRadius,
                ),
              ),

              child: Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  Flexible(
                    child: Text(
                      buttonText,

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                  const SizedBox(width: 6),

                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // SAFE MAP ACTION BUTTONS
  // ==========================================================

  Widget _buildMapActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,

      children: [
        _buildMapActionButton(
          icon: Icons.refresh_rounded,

          tooltip: 'Refresh Pins',

          onPressed: _refreshMapData,
        ),

        const SizedBox(height: 7),

        _buildMapActionButton(
          icon: Icons.add_rounded,

          tooltip: 'Zoom In',

          onPressed: () => _changeZoom(1),
        ),

        const SizedBox(height: 7),

        _buildMapActionButton(
          icon: Icons.remove_rounded,

          tooltip: 'Zoom Out',

          onPressed: () => _changeZoom(-1),
        ),

        const SizedBox(height: 7),

        _buildMapActionButton(
          icon: Icons.navigation_rounded,

          tooltip: 'Center Cabadbaran Hub',

          onPressed: _centerMap,
        ),
      ],
    );
  }

  Widget _buildMapActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: AppTheme.surface,

      elevation: 2,

      shadowColor: const Color(0x22000000),

      borderRadius: AppTheme.smallRadius,

      child: SizedBox(
        width: 44,
        height: 44,

        child: IconButton(
          tooltip: tooltip,

          onPressed: _isRefreshing
              ? null
              : onPressed,

          icon: Icon(
            icon,
            color: AppTheme.primary,
            size: 20,
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // ERROR STATE
  // ==========================================================

  Widget _buildErrorState(Object? error) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.error_outline_rounded,

              color: AppTheme.danger,

              size: 44,
            ),

            const SizedBox(height: 12),

            const Text(
              'Could not load map data',

              style: TextStyle(
                color: _textColor,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '${error ?? "Unknown error"}',

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: _mutedColor,
                fontSize: 12,
              ),
            ),

            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: _isRefreshing
                  ? null
                  : _refreshMapData,

              icon: const Icon(
                Icons.refresh_rounded,
                size: 18,
              ),

              label: const Text('Retry'),

              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// ORIGINAL MAP DATA MODEL
// ============================================================

class _MapData {
  final List<Vendor> vendors;

  final List<Venue> venues;

  _MapData({
    required this.vendors,
    required this.venues,
  });
}