import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/notification_model.dart';
import 'package:taxiapp/services/notification_service.dart';

class NotificationProvider with ChangeNotifier {
  final NotificationService _service = NotificationService();
  List<NotificationModel> _notifications = [];
  bool _isLoading = false;

  List<NotificationModel> get notifications => _notifications;
  bool get isLoading => _isLoading;

  Future<void> loadNotifications(String userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      _notifications = await _service.getNotifications(userId);
    } catch (e) {
      debugPrint('Error loading notifications: $e');
      _notifications = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addNotification(NotificationModel notification) async {
    await _service.addNotification(notification);

    // Send Push Notification (FCM)

    await loadNotifications(notification.userId);
  }

  Future<void> updateNotification(NotificationModel notification) async {
    await _service.updateNotification(notification);
    await loadNotifications(notification.userId);
  }

  Future<void> deleteNotification(String notificationId, String userId) async {
    await _service.deleteNotification(notificationId);
    await loadNotifications(userId);
  }
}
