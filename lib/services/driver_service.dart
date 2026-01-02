import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/driver_model.dart';
import 'package:taxiapp/services/trip_service.dart';
import 'package:taxiapp/services/cloudinary_service.dart';

/// Service for managing driver data in Firestore
class DriverService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CloudinaryService _cloudinary = CloudinaryService();

  /// Get all drivers for a specific user
  Future<List<Driver>> getDrivers(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('drivers')
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => Driver.fromFirestore(doc)).toList();
    } catch (e) {
      throw Exception('Failed to load drivers: $e');
    }
  }

  /// Get a single driver by ID
  Future<Driver?> getDriver(String driverId, String userId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('drivers')
          .doc(driverId)
          .get();

      if (doc.exists) {
        return Driver.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load driver: $e');
    }
  }

  /// Create a new driver
  Future<String> createDriver(Driver driver) async {
    try {
      final docRef = await _firestore
          .collection('users')
          .doc(driver.userId)
          .collection('drivers')
          .add(driver.toFirestore());

      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create driver: $e');
    }
  }

  /// Update an existing driver
  Future<void> updateDriver(Driver driver) async {
    try {
      await _firestore
          .collection('users')
          .doc(driver.userId)
          .collection('drivers')
          .doc(driver.id)
          .update(driver.toFirestore());
    } catch (e) {
      throw Exception('Failed to update driver: $e');
    }
  }

  /// Delete a driver and all associated trips
  Future<void> deleteDriver(String driverId, String userId) async {
    try {
      // Delete all trips for this driver
      final tripService = TripService();
      final trips = await tripService.getTripsForDriver(driverId, userId);
      for (final trip in trips) {
        await tripService.deleteTrip(trip.id, userId);
      }

      // Delete driver photos from storage
      await _deleteDriverPhotos(driverId, userId);

      // Delete driver document
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('drivers')
          .doc(driverId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete driver: $e');
    }
  }

  /// Upload a photo to Cloudinary
  Future<String> uploadPhoto(
    File file,
    String userId,
    String driverId,
    String photoType,
  ) async {
    try {
      final folder = 'machantaxi/users/$userId/drivers/$driverId';
      final publicId = photoType; // e.g., 'driver1', 'driver2', 'license_front'

      final url = await _cloudinary.uploadImage(
        file: file,
        folder: folder,
        publicId: publicId,
      );

      return url;
    } catch (e) {
      throw Exception('Failed to upload photo: $e');
    }
  }

  /// Delete all photos for a driver
  Future<void> _deleteDriverPhotos(String driverId, String userId) async {
    try {
      await _cloudinary.deleteDriverPhotos(userId: userId, driverId: driverId);
    } catch (e) {
      // If folder doesn't exist, that's okay
      print('Error deleting driver photos: $e');
    }
  }

  /// Delete a specific photo
  Future<void> deletePhoto(String photoUrl) async {
    try {
      final publicId = _cloudinary.getPublicIdFromUrl(photoUrl);
      if (publicId.isNotEmpty) {
        await _cloudinary.deleteImage(publicId);
      }
    } catch (e) {
      print('Error deleting photo: $e');
    }
  }
}
