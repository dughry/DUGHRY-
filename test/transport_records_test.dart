import 'package:flutter_test/flutter_test.dart';
import 'package:dughry/main.dart';

void main() {
  group('DUGHRY transport records', () {
    test('parses a passenger ride returned by Supabase', () {
      final ride = TransportRideRecord.fromMap({
        'id': 'ride-1',
        'passenger_user_id': 'user-1',
        'pickup_label': 'المنيا - العدوة',
        'pickup_latitude': 28.9,
        'pickup_longitude': 30.8,
        'destination_label': 'مغاغة',
        'destination_latitude': 28.6,
        'destination_longitude': 30.8,
        'governorate_ar': 'المنيا',
        'proposed_fare': 120,
        'agreed_fare': 135,
        'status': 'driver_selected',
        'assigned_driver_provider_id': 'provider-1',
        'created_at': '2026-12-05T10:00:00Z',
      });

      expect(ride.id, 'ride-1');
      expect(ride.proposedFare, 120);
      expect(ride.agreedFare, 135);
      expect(ride.status, 'driver_selected');
      expect(ride.assignedDriverProviderId, 'provider-1');
    });

    test('parses a live driver location update', () {
      final location = TransportDriverLocationRecord.fromMap({
        'latitude': 28.9,
        'longitude': 30.8,
        'heading': 90,
        'accuracy_meters': 8.5,
        'updated_at': '2026-12-06T08:00:00Z',
      });

      expect(location.latitude, 28.9);
      expect(location.longitude, 30.8);
      expect(location.heading, 90);
      expect(location.accuracyMeters, 8.5);
      expect(location.updatedAt.isUtc, isTrue);
    });

    test('parses a driver counter-offer', () {
      final offer = TransportRideOfferRecord.fromMap({
        'id': 'offer-1',
        'ride_id': 'ride-1',
        'driver_provider_id': 'provider-1',
        'offered_fare': 145,
        'message': 'السعر شامل الانتظار',
        'status': 'countered',
        'created_at': '2026-12-05T10:05:00Z',
      });

      expect(offer.rideId, 'ride-1');
      expect(offer.offeredFare, 145);
      expect(offer.status, 'countered');
      expect(offer.message, contains('الانتظار'));
    });
  });
}
