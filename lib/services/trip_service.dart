import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/trip_model.dart';

/// Service for managing trip data in Firestore
class TripService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get all trips for a specific driver
  Future<List<Trip>> getTripsForDriver(String driverId, String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('trips')
          .where('driverId', isEqualTo: driverId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => Trip.fromFirestore(doc)).toList();
    } catch (e) {
      throw Exception('Failed to load trips: $e');
    }
  }

  /// Get a single trip by ID
  Future<Trip?> getTrip(String tripId, String userId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('trips')
          .doc(tripId)
          .get();

      if (doc.exists) {
        return Trip.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load trip: $e');
    }
  }

  /// Create a new trip with 'pending' status
  Future<String> createTrip(Trip trip) async {
    try {
      final docRef = await _firestore
          .collection('users')
          .doc(trip.userId)
          .collection('trips')
          .add(trip.toFirestore());

      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create trip: $e');
    }
  }

  /// Update an existing trip
  Future<void> updateTrip(Trip trip) async {
    try {
      await _firestore
          .collection('users')
          .doc(trip.userId)
          .collection('trips')
          .doc(trip.id)
          .update(trip.toFirestore());
    } catch (e) {
      throw Exception('Failed to update trip: $e');
    }
  }

  /// Delete a trip
  Future<void> deleteTrip(String tripId, String userId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('trips')
          .doc(tripId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete trip: $e');
    }
  }

  /// Update trip status (pending/done)
  Future<void> updateTripStatus(
    String tripId,
    String status,
    String userId,
  ) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('trips')
          .doc(tripId)
          .update({'status': status});
    } catch (e) {
      throw Exception('Failed to update trip status: $e');
    }
  }

  /// Get all pending trips across all drivers
  Future<List<Trip>> getAllPendingTrips(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('trips')
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => Trip.fromFirestore(doc)).toList();
    } catch (e) {
      throw Exception('Failed to load pending trips: $e');
    }
  }

  /// Get all trips across all drivers
  Future<List<Trip>> getAllTrips(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('trips')
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => Trip.fromFirestore(doc)).toList();
    } catch (e) {
      throw Exception('Failed to load all trips: $e');
    }
  }

  /// Get trip statistics for a driver
  Future<Map<String, dynamic>> getDriverStats(
    String driverId,
    String userId,
  ) async {
    try {
      final trips = await getTripsForDriver(driverId, userId);

      final totalTrips = trips.length;
      final pendingTrips = trips.where((t) => t.status == 'pending').length;
      final completedTrips = trips.where((t) => t.status == 'done').length;

      double totalEarnings = 0;
      double totalCommission = 0;

      for (final trip in trips.where((t) => t.status == 'done')) {
        totalEarnings += trip.driverPrice;
        totalCommission += trip.commission;
      }

      return {
        'totalTrips': totalTrips,
        'pendingTrips': pendingTrips,
        'completedTrips': completedTrips,
        'totalEarnings': totalEarnings,
        'totalCommission': totalCommission,
      };
    } catch (e) {
      throw Exception('Failed to get driver stats: $e');
    }
  }
}
