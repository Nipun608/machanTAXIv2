import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/notification_model.dart';
import 'package:uuid/uuid.dart';

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'notifications';

  // Get all notifications for a user
  Future<List<NotificationModel>> getNotifications(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => NotificationModel.fromMap(doc.data()))
          .toList();
    } catch (e) {
      throw Exception('Error loading notifications: $e');
    }
  }

  // Add a new notification
  Future<void> addNotification(NotificationModel notification) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(notification.id)
          .set(notification.toMap());
    } catch (e) {
      throw Exception('Error adding notification: $e');
    }
  }

  // Update an existing notification
  Future<void> updateNotification(NotificationModel notification) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(notification.id)
          .update(notification.toMap());
    } catch (e) {
      throw Exception('Error updating notification: $e');
    }
  }

  // Delete a notification
  Future<void> deleteNotification(String notificationId) async {
    try {
      await _firestore.collection(_collection).doc(notificationId).delete();
    } catch (e) {
      throw Exception('Error deleting notification: $e');
    }
  }
}
