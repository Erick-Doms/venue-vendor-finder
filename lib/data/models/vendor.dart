class Vendor {
  final String id;
  final String businessName;
  final String? description;
  final String category;
  final String city;
  final String province;
  final double latitude;
  final double longitude;
  final String? contactEmail;
  final String? contactNumber;
  final bool isVerified;
  final String? imageUrl; // ✅ Gidugang para sa Vendor photos

  Vendor({
    required this.id,
    required this.businessName,
    this.description,
    required this.category,
    required this.city,
    required this.province,
    required this.latitude,
    required this.longitude,
    this.contactEmail,
    this.contactNumber,
    required this.isVerified,
    this.imageUrl, // ✅ Gidugang sa constructor
  });

  factory Vendor.fromJson(Map<String, dynamic> json) {
    return Vendor(
      id: (json['vendor_id'] ?? json['id']).toString(),
      businessName: json['business_name'] ?? json['businessName'] ?? '',
      description: json['description'],
      category: json['category'] ?? '',
      city: json['city'] ?? '',
      province: json['province'] ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      contactEmail: json['contact_email'] ?? json['contactEmail'],
      contactNumber: json['contact_number']?.toString() ?? json['contactNumber']?.toString(),
      isVerified: json['is_verified'] ?? json['isVerified'] ?? false,
      // ✅ Basahon ang image_url gikan sa PostgreSQL database o JSON:
      imageUrl: json['image_url']?.toString() ?? json['imageUrl']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vendor_id': id,
      'business_name': businessName,
      'description': description,
      'category': category,
      'city': city,
      'province': province,
      'latitude': latitude,
      'longitude': longitude,
      'contact_email': contactEmail,
      'contact_number': contactNumber,
      'is_verified': isVerified,
      'image_url': imageUrl,
    };
  }
}
