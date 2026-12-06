part of dughry;

/// Typed, cloud-backed transport data access.
/// Mutations are delegated to the reviewed Postgres RPCs; the client never
/// writes ride, offer, event, or driver-location rows directly.
class TransportRideRecord {
  final String id;
  final String passengerUserId;
  final String pickupLabel;
  final double pickupLatitude;
  final double pickupLongitude;
  final String destinationLabel;
  final double destinationLatitude;
  final double destinationLongitude;
  final String governorateAr;
  final double proposedFare;
  final double? agreedFare;
  final String status;
  final String? assignedDriverProviderId;
  final DateTime createdAt;

  const TransportRideRecord({
    required this.id,
    required this.passengerUserId,
    required this.pickupLabel,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.destinationLabel,
    required this.destinationLatitude,
    required this.destinationLongitude,
    required this.governorateAr,
    required this.proposedFare,
    required this.agreedFare,
    required this.status,
    required this.assignedDriverProviderId,
    required this.createdAt,
  });

  factory TransportRideRecord.fromMap(Map<String, dynamic> row) {
    double number(String key) => (row[key] as num).toDouble();
    return TransportRideRecord(
      id: row['id'] as String,
      passengerUserId: row['passenger_user_id'] as String,
      pickupLabel: row['pickup_label'] as String? ?? '',
      pickupLatitude: number('pickup_latitude'),
      pickupLongitude: number('pickup_longitude'),
      destinationLabel: row['destination_label'] as String? ?? '',
      destinationLatitude: number('destination_latitude'),
      destinationLongitude: number('destination_longitude'),
      governorateAr: row['governorate_ar'] as String? ?? '',
      proposedFare: number('proposed_fare'),
      agreedFare: (row['agreed_fare'] as num?)?.toDouble(),
      status: row['status'] as String? ?? 'searching',
      assignedDriverProviderId: row['assigned_driver_provider_id'] as String?,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class TransportRideOfferRecord {
  final String id;
  final String rideId;
  final String driverProviderId;
  final double offeredFare;
  final String message;
  final String status;
  final DateTime createdAt;

  const TransportRideOfferRecord({
    required this.id,
    required this.rideId,
    required this.driverProviderId,
    required this.offeredFare,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  factory TransportRideOfferRecord.fromMap(Map<String, dynamic> row) {
    return TransportRideOfferRecord(
      id: row['id'] as String,
      rideId: row['ride_id'] as String,
      driverProviderId: row['driver_provider_id'] as String,
      offeredFare: (row['offered_fare'] as num).toDouble(),
      message: row['message'] as String? ?? '',
      status: row['status'] as String? ?? 'pending',
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class TransportDriverLocationRecord {
  final double latitude;
  final double longitude;
  final double? heading;
  final double? accuracyMeters;
  final DateTime updatedAt;

  const TransportDriverLocationRecord({
    required this.latitude,
    required this.longitude,
    required this.heading,
    required this.accuracyMeters,
    required this.updatedAt,
  });

  factory TransportDriverLocationRecord.fromMap(Map<String, dynamic> row) {
    return TransportDriverLocationRecord(
      latitude: (row['latitude'] as num).toDouble(),
      longitude: (row['longitude'] as num).toDouble(),
      heading: (row['heading'] as num?)?.toDouble(),
      accuracyMeters: (row['accuracy_meters'] as num?)?.toDouble(),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class DughryTransportStore {
  static int _safeLimit(int value) => value < 1 ? 1 : (value > 100 ? 100 : value);

  static String get _userId {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) throw StateError('سجّل الدخول أولاً لاستخدام المشاوير.');
    return user.id;
  }

  static Future<String> createRide({
    required String pickupLabel,
    required double pickupLatitude,
    required double pickupLongitude,
    required String destinationLabel,
    required double destinationLatitude,
    required double destinationLongitude,
    required String governorateAr,
    required double proposedFare,
  }) async {
    final result = await dughrySupabase.rpc(
      'create_transport_ride',
      params: {
        'p_pickup_label': pickupLabel.trim(),
        'p_pickup_latitude': pickupLatitude,
        'p_pickup_longitude': pickupLongitude,
        'p_destination_label': destinationLabel.trim(),
        'p_destination_latitude': destinationLatitude,
        'p_destination_longitude': destinationLongitude,
        'p_governorate_ar': governorateAr.trim(),
        'p_proposed_fare': proposedFare,
      },
    );
    return result.toString();
  }

  static Future<String> submitOffer({
    required String rideId,
    required double offeredFare,
    String message = '',
  }) async {
    final result = await dughrySupabase.rpc(
      'submit_transport_ride_offer',
      params: {
        'p_ride_id': rideId,
        'p_offered_fare': offeredFare,
        'p_message': message.trim(),
      },
    );
    return result.toString();
  }

  static Future<String> selectOffer(String offerId) async {
    final result = await dughrySupabase.rpc(
      'select_transport_ride_offer',
      params: {'p_offer_id': offerId},
    );
    return result.toString();
  }

  static Future<void> cancelRide(String rideId, {String reason = ''}) async {
    await dughrySupabase.rpc(
      'cancel_transport_ride',
      params: {'p_ride_id': rideId, 'p_reason': reason.trim()},
    );
  }

  static Future<void> completeRide(String rideId, {required double fareCollected}) async {
    await dughrySupabase.rpc(
      'complete_transport_ride',
      params: {'p_ride_id': rideId, 'p_fare_collected': fareCollected},
    );
  }

  static Future<void> updateRideStatus(String rideId, String nextStatus) async {
    await dughrySupabase.rpc(
      'update_transport_ride_status',
      params: {'p_ride_id': rideId, 'p_next_status': nextStatus},
    );
  }

  static Future<void> updateDriverLocation({
    required double latitude,
    required double longitude,
    double? heading,
    double? accuracyMeters,
  }) async {
    await dughrySupabase.rpc(
      'update_transport_driver_location',
      params: {
        'p_latitude': latitude,
        'p_longitude': longitude,
        'p_heading': heading,
        'p_accuracy_meters': accuracyMeters,
      },
    );
  }

  static Future<List<TransportRideRecord>> loadMyRides({int limit = 50}) async {
    final rows = await dughrySupabase
        .from('transport_rides')
        .select()
        .eq('passenger_user_id', _userId)
        .order('created_at', ascending: false)
        .limit(_safeLimit(limit));
    return (rows as List)
        .map((row) => TransportRideRecord.fromMap(
              Map<String, dynamic>.from(row as Map),
            ))
        .toList(growable: false);
  }

  static Future<List<TransportRideRecord>> loadOpenRidesForDriver({
    required String governorateAr,
    int limit = 50,
  }) async {
    final rows = await dughrySupabase
        .from('transport_rides')
        .select()
        .eq('status', 'searching')
        .eq('governorate_ar', governorateAr)
        .order('created_at', ascending: false)
        .limit(_safeLimit(limit));
    return (rows as List)
        .map((row) => TransportRideRecord.fromMap(
              Map<String, dynamic>.from(row as Map),
            ))
        .toList(growable: false);
  }

  static Future<List<TransportRideRecord>> loadAssignedRidesForDriver({int limit = 50}) async {
    final provider = await dughrySupabase
        .from('registration_requests')
        .select('id')
        .eq('user_id', _userId)
        .eq('provider_type', 'transportProvider')
        .eq('status', 'active')
        .maybeSingle();
    if (provider == null) return const <TransportRideRecord>[];
    final rows = await dughrySupabase
        .from('transport_rides')
        .select()
        .eq('assigned_driver_provider_id', provider['id'] as String)
        .inFilter('status', ['driver_selected', 'driver_arriving', 'driver_arrived', 'in_progress'])
        .order('updated_at', ascending: false)
        .limit(_safeLimit(limit));
    return (rows as List)
        .map((row) => TransportRideRecord.fromMap(Map<String, dynamic>.from(row as Map)))
        .toList(growable: false);
  }
  static Future<TransportDriverLocationRecord?> loadDriverLocationForRide(
    String rideId,
  ) async {
    final ride = await dughrySupabase
        .from('transport_rides')
        .select('assigned_driver_provider_id,status')
        .eq('id', rideId)
        .maybeSingle();
    if (ride == null) return null;
    final status = ride['status'] as String? ?? '';
    const activeStatuses = {
      'driver_selected',
      'driver_arriving',
      'driver_arrived',
      'in_progress',
    };
    final providerId = ride['assigned_driver_provider_id'] as String?;
    if (providerId == null || !activeStatuses.contains(status)) return null;

    final row = await dughrySupabase
        .from('transport_driver_locations')
        .select('latitude,longitude,heading,accuracy_meters,updated_at')
        .eq('driver_provider_id', providerId)
        .maybeSingle();
    if (row == null) return null;
    return TransportDriverLocationRecord.fromMap(
      Map<String, dynamic>.from(row),
    );
  }

  static Future<List<TransportRideOfferRecord>> loadOffersForRide(
    String rideId,
  ) async {
    final rows = await dughrySupabase
        .from('transport_ride_offers')
        .select()
        .eq('ride_id', rideId)
        .order('created_at');
    return (rows as List)
        .map((row) => TransportRideOfferRecord.fromMap(
              Map<String, dynamic>.from(row as Map),
            ))
        .toList(growable: false);
  }
}
