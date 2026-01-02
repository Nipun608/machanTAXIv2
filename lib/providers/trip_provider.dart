import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/trip_model.dart';
import 'package:taxiapp/services/trip_service.dart';
import 'package:taxiapp/services/sms_service.dart';

/// Provider for managing trip state
class TripProvider with ChangeNotifier {
  final TripService _tripService = TripService();

  List<Trip> _allTrips = [];
  List<Trip> _filteredTrips = [];
  bool _isLoading = false;
  String _statusFilter = 'all'; // 'all', 'pending', 'done'

  List<Trip> get trips => _filteredTrips;
  bool get isLoading => _isLoading;
  String get statusFilter => _statusFilter;

  /// Load all trips for a specific driver
  Future<void> loadTripsForDriver(String driverId, String userId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _allTrips = await _tripService.getTripsForDriver(driverId, userId);
      _applyFilters();
    } catch (e) {
      debugPrint('Error loading trips: $e');
      _allTrips = [];
      _filteredTrips = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Filter trips by status
  void filterByStatus(String status) {
    _statusFilter = status;
    _applyFilters();
    notifyListeners();
  }

  /// Apply current filters
  void _applyFilters() {
    if (_statusFilter == 'all') {
      _filteredTrips = _allTrips;
    } else {
      _filteredTrips = _allTrips
          .where((trip) => trip.status == _statusFilter)
          .toList();
    }
  }

  /// Add a new trip
  Future<void> addTrip(Trip trip) async {
    await _tripService.createTrip(trip);
    await loadTripsForDriver(trip.driverId, trip.userId);
  }

  /// Update an existing trip
  Future<void> updateTrip(Trip trip) async {
    await _tripService.updateTrip(trip);
    await loadTripsForDriver(trip.driverId, trip.userId);
  }

  /// Delete a trip
  Future<void> deleteTrip(String tripId, String driverId, String userId) async {
    await _tripService.deleteTrip(tripId, userId);
    await loadTripsForDriver(driverId, userId);
  }

  final Map<String, Timer> _activeTimers = {};
  final SmsService _smsService = SmsService();

  /// Update trip status
  Future<void> updateTripStatus(
    String tripId,
    String status,
    String driverId,
    String userId, {
    String? driverPhone,
  }) async {
    // 1. Handle Automation Logic BEFORE reloading (so we have current trip data)
    final trip = _allTrips.cast<Trip?>().firstWhere(
      (t) => t?.id == tripId,
      orElse: () => null,
    );

    // Stop existing timer if status changing
    if (_activeTimers.containsKey(tripId)) {
      _stopCommissionReminder(tripId);
    }

    // Start new timer if 'done' (Complete) and 'cash'
    if (status == 'done' &&
        trip != null &&
        trip.paymentType == 'cash' &&
        driverPhone != null) {
      _startCommissionReminder(tripId, driverPhone, trip.commission);
    }

    // Handle ONE-TIME messages for ONLINE payment
    if (trip != null && trip.paymentType == 'online' && driverPhone != null) {
      // 1. Ongoing -> Complete (Done)
      if (status == 'done') {
        final msg =
            "Your driver payment of Rs. ${trip.driverPrice.toStringAsFixed(2)} is pending.";
        _sendOneTimeSms(driverPhone, msg);
      }
      // 2. Complete -> Payment Received
      else if (status == 'payment_received') {
        final msg =
            "We have successfully paid your amount to your bank. Thank you.";
        _sendOneTimeSms(driverPhone, msg);
      }
    }

    // 2. Update Database
    await _tripService.updateTripStatus(tripId, status, userId);

    // 3. Reload UI
    await loadTripsForDriver(driverId, userId);
  }

  void _startCommissionReminder(
    String tripId,
    String phone,
    double commission,
  ) {
    if (_activeTimers.containsKey(tripId)) return; // Already running

    final message =
        "This is the commission Rs. ${commission.toStringAsFixed(2)} and transfer it.";

    print('Starting Commission Reminder for $tripId to $phone');

    // Send immediately
    _smsService.sendRichmoSms(phoneNumber: phone, message: message).catchError((
      e,
    ) {
      debugPrint('Error sending auto-SMS: $e');
    });

    // Schedule periodic (every 2 hours)
    _activeTimers[tripId] = Timer.periodic(const Duration(hours: 2), (timer) {
      print('Sending periodical Commission Reminder for $tripId');
      _smsService
          .sendRichmoSms(phoneNumber: phone, message: message)
          .catchError((e) {
            debugPrint('Error sending periodic auto-SMS: $e');
          });
    });
  }

  void _stopCommissionReminder(String tripId) {
    if (_activeTimers.containsKey(tripId)) {
      print('Stopping Commission Reminder for $tripId');
      _activeTimers[tripId]?.cancel();
      _activeTimers.remove(tripId);
    }
  }

  /// Helper to send one-off SMS without timer
  void _sendOneTimeSms(String phone, String message) {
    debugPrint('Sending One-Time SMS to $phone: $message');
    _smsService.sendRichmoSms(phoneNumber: phone, message: message).catchError((
      e,
    ) {
      debugPrint('Error sending SMS: $e');
    });
  }

  @override
  void dispose() {
    // Cancel all timers when provider is disposed (e.g. app close)
    for (final timer in _activeTimers.values) {
      timer.cancel();
    }
    _activeTimers.clear();
    super.dispose();
  }

  /// Clear all data
  void clear() {
    _allTrips = [];
    _filteredTrips = [];
    _statusFilter = 'all';
    notifyListeners();
  }
}
