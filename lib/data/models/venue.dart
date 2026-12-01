class Venue {
  final String id;
  final String name;
  final String? description;
  final String? address;
  final String? contactNumber;
  final String city;
  final String province;
  final double latitude;
  final double longitude;
  final int capacity;
  final String priceRange;
  final List<String> venueTypes;
  final String? imageUrl;
  final bool isActive;

  Venue({
    required this.id,
    required this.name,
    this.description,
    this.address,
    this.contactNumber,
    required this.city,
    required this.province,
    required this.latitude,
    required this.longitude,
    required this.capacity,
    required this.priceRange,
    required this.venueTypes,
    this.imageUrl,
    required this.isActive,
  });

  factory Venue.fromJson(Map<String, dynamic> json) {
    final rawTypes = json['venue_types'] ?? '';
    final types = rawTypes is List
        ? rawTypes.map((e) => e.toString()).toList()
        : rawTypes.toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    return Venue(
      id: json['venue_id'].toString(),
      name: json['name'] ?? '',
      description: json['description'],
      address: json['address'],
      contactNumber: json['contact_number']?.toString(),
      city: json['city'] ?? '',
      province: json['province'] ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      priceRange: json['price_range'] ?? '',
      venueTypes: types,
      imageUrl: json['image_url'],
      isActive: json['is_active'] ?? true,
    );
  }
}
