import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/venues/venue_detail_screen.dart';

// Shared responsive directory, listing cards,
// image viewer, submission dialog and RBAC.

import 'package:venue_vendor_finder/features/vendors/vendor_list_screen.dart'
    show
        ListingDirectory,
        DirectoryListingData,
        formatListingLabel;

// ==========================================================
// VENUE LIST SCREEN
// ==========================================================

class VenueListScreen extends StatefulWidget {
  const VenueListScreen({super.key});

  @override
  State<VenueListScreen> createState() =>
      _VenueListScreenState();
}

class _VenueListScreenState
    extends State<VenueListScreen> {
  final _service = LocalDataService();

  // ========================================================
  // CARAGA CITY FILTERS
  // ========================================================

  static const List<String> _cityFilters = [
    'ALL',
    'Butuan City',
    'Cabadbaran City',
    'Bayugan City',
    'Surigao City',
    'Bislig City',
    'Tandag City',
  ];

  // ========================================================
  // VENUE TYPE LABEL
  // ========================================================

  String _primaryTypeLabel(Venue venue) {
    if (venue.venueTypes.isEmpty) {
      return 'Event Venue';
    }

    return formatListingLabel(
      venue.venueTypes.first,
    );
  }

  // ========================================================
  // VENUE ICON
  // ========================================================

  IconData _iconForVenue(Venue venue) {
    final joined =
        venue.venueTypes.join(' ').toLowerCase();

    if (joined.contains('resort') ||
        joined.contains('pool')) {
      return Icons.pool_outlined;
    }

    if (joined.contains('hotel')) {
      return Icons.hotel_outlined;
    }

    if (joined.contains('garden') ||
        joined.contains('outdoor')) {
      return Icons.park_outlined;
    }

    if (joined.contains('convention') ||
        joined.contains('hall')) {
      return Icons.meeting_room_outlined;
    }

    if (joined.contains('beach')) {
      return Icons.beach_access_outlined;
    }

    return Icons.apartment_outlined;
  }

  // ========================================================
  // VENUE ACCENT COLOR
  // ========================================================

  Color _accentForVenue(Venue venue) {
    final joined =
        venue.venueTypes.join(' ').toLowerCase();

    if (joined.contains('resort') ||
        joined.contains('pool')) {
      return const Color(0xFF0369A1);
    }

    if (joined.contains('hotel')) {
      return const Color(0xFF7C3AED);
    }

    if (joined.contains('garden') ||
        joined.contains('outdoor')) {
      return const Color(0xFF047857);
    }

    if (joined.contains('convention') ||
        joined.contains('hall')) {
      return const Color(0xFFB45309);
    }

    return AppTheme.primary;
  }

  // ========================================================
  // VENUE SEARCH
  // ========================================================

  bool _matchesSearch(
    Venue venue,
    String query,
  ) {
    return venue.name
            .toLowerCase()
            .contains(query) ||
        venue.city
            .toLowerCase()
            .contains(query) ||
        venue.province
            .toLowerCase()
            .contains(query) ||
        venue.venueTypes.any(
          (type) =>
              type.toLowerCase().contains(query) ||
              type
                  .replaceAll('_', ' ')
                  .toLowerCase()
                  .contains(query),
        ) ||
        (venue.description ?? '')
            .toLowerCase()
            .contains(query);
  }

  // ========================================================
  // CITY FILTER VALIDATION
  // ========================================================

  bool _matchesCity(
    Venue venue,
    String selectedCity,
  ) {
    return selectedCity == 'ALL' ||
        venue.city.trim().toLowerCase() ==
            selectedCity.trim().toLowerCase();
  }

  // ========================================================
  // VENUE CARD DATA
  // ========================================================

  DirectoryListingData _buildVenueData(
    Venue venue,
  ) {
    final priceText =
        venue.priceRange.trim();

    final descText =
        (venue.description ?? '').trim();

    final resolvedUrl =
        LocalDataService.resolveImageUrl(
      venue.imageUrl,
    );

    final description = descText.isNotEmpty
        ? descText
        : 'Local event venue listed in the Caraga directory.';

    return DirectoryListingData(
      name: venue.name,
      description: description,
      location:
          '${venue.city}, ${venue.province}',
      typeLabel: _primaryTypeLabel(venue),
      imageUrl: resolvedUrl,
      accentColor: _accentForVenue(venue),
      icon: _iconForVenue(venue),
      capacity: '${venue.capacity} pax capacity',
      priceRange: priceText,
    );
  }

  // ========================================================
  // OPEN VENUE DETAILS
  // ========================================================

  void _openVenueDetails(
    BuildContext context,
    Venue venue,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VenueDetailScreen(
          venue: venue,
        ),
      ),
    );
  }

  // ========================================================
  // MAIN RESPONSIVE VENUE DIRECTORY
  //
  // isVenue: true activates venue-specific:
  //
  // - Venue Owner authorization
  // - List Your Venue button
  // - Venue submission form
  // - Venue image upload
  // - Capacity and pricing fields
  // - Admin approval process
  //
  // Customer and Vendor Owner accounts cannot
  // submit venues.
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return ListingDirectory<Venue>(
      service: _service,

      // RBAC: Enable venue-owner mode.

      isVenue: true,

      // Existing venue loading and cache.

      loadItems: _service.loadVenues,

      // Existing city filters.

      filters: (_) => _cityFilters,

      filterLabel: (city) =>
          city == 'ALL'
              ? 'All Cities'
              : city,

      filterIcon: (_) =>
          Icons.location_on_outlined,

      matchesFilter: _matchesCity,

      matchesSearch: _matchesSearch,

      itemData: _buildVenueData,

      onOpen: _openVenueDetails,
    );
  }
}