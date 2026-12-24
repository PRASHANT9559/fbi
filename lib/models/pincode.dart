/// Models for the opt-in India Post pincode lookup.
///
/// A lookup result is always labelled with its `source`. It enriches a record;
/// it never replaces shard data and never invents a value.
library;

class PostOffice {
  const PostOffice({
    required this.name,
    required this.description,
    required this.branchType,
    required this.deliveryStatus,
    required this.district,
    required this.state,
    required this.country,
    required this.pincode,
    this.latitude,
    this.longitude,
  });

  final String name;
  final String description;
  final String branchType;
  final String deliveryStatus;
  final String district;
  final String state;
  final String country;
  final String pincode;
  final double? latitude;
  final double? longitude;
}

class PincodeLookup {
  const PincodeLookup({
    required this.pincode,
    required this.message,
    required this.status,
    required this.postOffices,
    this.source = 'postal_api',
    this.cachedAt,
  });

  final String pincode;
  final String message;
  final String status;
  final List<PostOffice> postOffices;
  final String source;
  final DateTime? cachedAt;

  bool get found => postOffices.isNotEmpty;

  PostOffice? get primary => postOffices.isEmpty ? null : postOffices.first;

  PincodeLookup withSource(String value, {DateTime? cached}) => PincodeLookup(
        pincode: pincode,
        message: message,
        status: status,
        postOffices: postOffices,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, Object?> toCacheRow() => {
        'pincode': pincode,
        'district': primary?.district ?? '',
        'state': primary?.state ?? '',
        'country': primary?.country ?? 'India',
        'latitude': primary?.latitude,
        'longitude': primary?.longitude,
        'source': source,
        'cached_at': (cachedAt ?? DateTime.now()).toIso8601String(),
      };

  static PincodeLookup fromCacheRow(Map<String, Object?> row) {
    final pincode = row['pincode']?.toString() ?? '';
    final district = row['district']?.toString() ?? '';
    final state = row['state']?.toString() ?? '';
    final country = row['country']?.toString() ?? 'India';
    final office = PostOffice(
      name: district,
      description: district,
      branchType: 'cached',
      deliveryStatus: 'cached',
      district: district,
      state: state,
      country: country,
      pincode: pincode,
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
    );
    return PincodeLookup(
      pincode: pincode,
      message: 'Cached online lookup',
      status: 'Success',
      postOffices: [office],
      source: row['source']?.toString() ?? 'pincode_cache',
      cachedAt: DateTime.tryParse(row['cached_at']?.toString() ?? ''),
    );
  }
}
