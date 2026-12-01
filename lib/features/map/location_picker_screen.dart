import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:venue_vendor_finder/core/theme/app_theme.dart';

class LocationPickerScreen extends StatefulWidget {
  final LatLng initialPoint;
  final LatLng? initialLocation;
  final String initialCity;
  final String title;

  const LocationPickerScreen({
    super.key,
    required this.initialPoint,
    this.initialLocation,
    required this.initialCity,
    this.title = 'Pin Exact Location',
  });

  @override
  State<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState
    extends State<LocationPickerScreen> {

  // ========================================
  // MAP CONTROLLER AND STATE
  // ========================================

  final MapController _mapController = MapController();

  late LatLng _picked;

  bool _mapReady = false;
  bool _mapLoadError = false;

  static const double _minZoom = 8.0;
  static const double _maxZoom = 18.0;

  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF64748B);
  static const Color _borderColor = Color(0xFFE2E8F0);
  static const Color _surfaceColor = Color(0xFFF6F8F7);
  static const Color _primaryLight = Color(0xFFE0F2EE);

  @override
  void initState() {
    super.initState();

    // Restore an existing selected location if available.
    _picked = widget.initialLocation ?? widget.initialPoint;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  // ========================================
  // MAP CONTROLS
  // ========================================

  void _changeZoom(double amount) {
    if (!_mapReady) return;

    final camera = _mapController.camera;

    final targetZoom = (camera.zoom + amount)
        .clamp(_minZoom, _maxZoom)
        .toDouble();

    _mapController.move(
      camera.center,
      targetZoom,
    );
  }

  void _centerOnPin() {
    if (!_mapReady) return;

    _mapController.move(
      _picked,
      _mapController.camera.zoom,
    );
  }

  void _resetLocation() {
    if (!_mapReady) return;

    setState(() {
      _picked =
          widget.initialLocation ?? widget.initialPoint;
    });

    _mapController.move(
      _picked,
      14.0,
    );
  }

  void _confirmLocation() {
    Navigator.of(context).pop(_picked);
  }

  // ========================================
  // MAP ERROR HANDLING
  // ========================================

  void _handleMapError() {
    if (!mounted || _mapLoadError) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _mapLoadError) return;

      setState(() {
        _mapLoadError = true;
      });
    });
  }

  // ========================================
  // MAIN SCREEN
  // ========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surfaceColor,

      // ====================================
      // UPDATED APP BAR
      // ====================================

      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        toolbarHeight: 70,

        leading: IconButton(
          tooltip: 'Go back',
          onPressed: () {
            Navigator.of(context).pop();
          },
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Colors.white,
          ),
        ),

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 3),

            Text(
              widget.initialCity,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFFCCFBF1),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),

        actions: [
          IconButton(
            tooltip: 'Reset selected location',
            onPressed: _mapReady ? _resetLocation : null,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),

          const SizedBox(width: 8),
        ],
      ),

      // ====================================
      // RESPONSIVE BODY
      // ====================================

      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _buildMap(),
                  ),

                  // MAP INSTRUCTION
                  Positioned(
                    top: 14,
                    left: 14,
                    right: 14,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 600,
                        ),
                        child: _buildInstructionCard(),
                      ),
                    ),
                  ),

                  // ZOOM AND CENTER BUTTONS
                  Positioned(
                    right: 14,
                    bottom: 18,
                    child: _buildMapControls(),
                  ),

                  // MAP ATTRIBUTION
                  Positioned(
                    left: 8,
                    bottom: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '© OpenStreetMap contributors · © CARTO',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // COORDINATES AND CONFIRMATION PANEL
            _buildBottomPanel(),
          ],
        ),
      ),
    );
  }

  // ========================================
  // FLUTTER MAP
  // ========================================

  Widget _buildMap() {
    return FlutterMap(
      mapController: _mapController,

      options: MapOptions(
        initialCenter: _picked,
        initialZoom: 14.0,
        minZoom: _minZoom,
        maxZoom: _maxZoom,
        backgroundColor: const Color(0xFFE8EEEB),

        onMapReady: () {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;

            setState(() {
              _mapReady = true;
            });
          });
        },

        onTap: (_, point) {
          setState(() {
            _picked = point;
          });
        },
      ),

      children: [
        TileLayer(
          urlTemplate:
              'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png?key=cb1_54pd_1_ac008f6dcbacfdb3575f73c1',

          subdomains: const ['a', 'b', 'c', 'd'],

          retinaMode: RetinaMode.isHighDensity(context),

          userAgentPackageName:
              'com.example.venue_vendor_finder',

          errorTileCallback: (tile, error, stackTrace) {
            _handleMapError();
          },
        ),

        // SELECTED LOCATION MARKER
        MarkerLayer(
          markers: [
            Marker(
              point: _picked,
              width: 48,
              height: 48,
              alignment: Alignment.topCenter,

              child: const Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    color: Colors.white,
                    size: 48,
                  ),

                  Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFFE11D48),
                    size: 44,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ========================================
  // MAP INSTRUCTION CARD
  // ========================================

  Widget _buildInstructionCard() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),

          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _borderColor),
            boxShadow: const [
              BoxShadow(
                color: Color(0x16000000),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),

          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,

                decoration: BoxDecoration(
                  color: _primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),

                child: const Icon(
                  Icons.touch_app_rounded,
                  color: AppTheme.primary,
                  size: 23,
                ),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Text(
                      'Choose your exact location',
                      style: TextStyle(
                        color: _textDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    SizedBox(height: 4),

                    Text(
                      'Tap anywhere on the map to move the pin.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ==================================
        // MAP CONNECTION WARNING
        // ==================================

        if (_mapLoadError) ...[
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFFDE68A),
              ),
            ),

            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFB45309),
                  size: 22,
                ),

                const SizedBox(width: 10),

                const Expanded(
                  child: Text(
                    'Some map tiles could not load. '
                    'Check your internet connection and '
                    'verify the location before confirming.',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 11.5,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                IconButton(
                  tooltip: 'Dismiss warning',
                  onPressed: () {
                    setState(() {
                      _mapLoadError = false;
                    });
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF92400E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ========================================
  // MAP CONTROL BUTTONS
  // ========================================

  Widget _buildMapControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _mapButton(
          icon: Icons.add_rounded,
          tooltip: 'Zoom in',
          onPressed: () => _changeZoom(1),
        ),

        const SizedBox(height: 8),

        _mapButton(
          icon: Icons.remove_rounded,
          tooltip: 'Zoom out',
          onPressed: () => _changeZoom(-1),
        ),

        const SizedBox(height: 12),

        _mapButton(
          icon: Icons.my_location_rounded,
          tooltip: 'Center on selected pin',
          onPressed: _centerOnPin,
          highlighted: true,
        ),
      ],
    );
  }

  Widget _mapButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool highlighted = false,
  }) {
    return Container(
      width: 46,
      height: 46,

      decoration: BoxDecoration(
        color: highlighted
            ? AppTheme.primary
            : Colors.white,

        borderRadius: BorderRadius.circular(12),

        border: Border.all(
          color: highlighted
              ? AppTheme.primary
              : _borderColor,
        ),

        boxShadow: const [
          BoxShadow(
            color: Color(0x16000000),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
      ),

      child: IconButton(
        tooltip: tooltip,
        onPressed: _mapReady ? onPressed : null,
        icon: Icon(
          icon,
          size: 23,
          color: highlighted
              ? Colors.white
              : AppTheme.primary,
        ),
      ),
    );
  }

  // ========================================
  // RESPONSIVE BOTTOM PANEL
  // ========================================

  Widget _buildBottomPanel() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),

      decoration: const BoxDecoration(
        color: Colors.white,

        border: Border(
          top: BorderSide(color: _borderColor),
        ),

        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),

      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 1100,
          ),

          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 720;

              if (isWide) {
                // DESKTOP / WIDE SCREEN
                return Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _buildLocationHeading(),
                    ),

                    const SizedBox(width: 20),

                    Expanded(
                      flex: 3,
                      child: _buildCoordinates(),
                    ),

                    const SizedBox(width: 20),

                    _buildConfirmButton(),
                  ],
                );
              }

              // MOBILE / TABLET
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  _buildLocationHeading(),

                  const SizedBox(height: 14),

                  _buildCoordinates(),

                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,
                    child: _buildConfirmButton(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ========================================
  // LOCATION PANEL HEADING
  // ========================================

  Widget _buildLocationHeading() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,

          decoration: BoxDecoration(
            color: _primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),

          child: const Icon(
            Icons.location_on_outlined,
            color: AppTheme.primary,
            size: 25,
          ),
        ),

        const SizedBox(width: 12),

        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Selected Location',
                style: TextStyle(
                  color: _textDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Review your coordinates before confirming.',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ========================================
  // COORDINATE DISPLAY
  // ========================================

  Widget _buildCoordinates() {
    return Row(
      children: [
        Expanded(
          child: _coordinateCard(
            label: 'LATITUDE',
            value: _picked.latitude.toStringAsFixed(5),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _coordinateCard(
            label: 'LONGITUDE',
            value: _picked.longitude.toStringAsFixed(5),
          ),
        ),
      ],
    );
  }

  Widget _coordinateCard({
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),

      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _borderColor),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,

        children: [
          Text(
            label,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),

          const SizedBox(height: 5),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: _textDark,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // CONFIRM LOCATION BUTTON
  // ========================================

  Widget _buildConfirmButton() {
    return ElevatedButton.icon(
      onPressed: _mapReady ? _confirmLocation : null,

      icon: const Icon(
        Icons.check_circle_outline_rounded,
        size: 20,
      ),

      label: const Text(
        'Confirm Location',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),

      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,

        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 17,
        ),

        minimumSize: const Size(0, 50),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}