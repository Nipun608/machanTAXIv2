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
      _syncReminders();
    } catch (e) {
      debugPrint('Error loading trips: $e');
      _allTrips = [];
      _filteredTrips = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load all trips across all drivers
  Future<void> loadAllTrips(String userId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _allTrips = await _tripService.getAllTrips(userId);
      _applyFilters();
      _syncReminders();
    } catch (e) {
      debugPrint('Error loading all trips: $e');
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
    } else if (_statusFilter == 'paid') {
      // "Paid" = Online payments that are 'payment_received'
      _filteredTrips = _allTrips
          .where(
            (trip) =>
                trip.status == 'payment_received' &&
                trip.paymentType == 'online',
          )
          .toList();
    } else if (_statusFilter == 'payment_received') {
      // "Payment Received" = Cash payments that are 'payment_received'
      _filteredTrips = _allTrips
          .where(
            (trip) =>
                trip.status == 'payment_received' && trip.paymentType == 'cash',
          )
          .toList();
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
            """ඔබගේ ගමන් වාරයට අදාල Rs. ${trip.driverPrice.toStringAsFixed(2)} මුදල ඔබගේ බැංකු ගිණුමට අප විසින් තැන්පත් කරනු ලැබේ.

කරුණාකර ඔබගේ බැංකු විස්තර අප වෙත WhatsApp මඟින් යොමු කරන්න.

The amount of Rs. ${trip.driverPrice.toStringAsFixed(2)} for your trip has been deposited into your bank account.

Please send your bank details to us via WhatsApp.""";
        _sendOneTimeSms(driverPhone, msg);
      }
      // 2. Complete -> Payment Received (Admin paying driver)
      else if (status == 'payment_received') {
        final msg =
            """ඔබගේ බැංකු ගිණුමට අප විසින් Rs. ${trip.driverPrice.toStringAsFixed(2)} බැර කර ඇත. 

එම මුදල ඔබගේ බැංකු ගිණුමට ලැබී ඇත්දැයි කරුණාකර පරීක්ෂා කර තහවුරු කරන්න.

We have transferred Rs. ${trip.driverPrice.toStringAsFixed(2)} to your bank account.

Please check and confirm if the amount has been received in your account.""";
        _sendOneTimeSms(driverPhone, msg);
      }
    }

    // Handle ONE-TIME messages for CASH payment
    if (trip != null && trip.paymentType == 'cash' && driverPhone != null) {
      // 1. Ongoing -> Complete (Done)
      if (status == 'done') {
        final msg =
            """ගමන්වාරය බාරගත්තටත්, එය හොඳින් ඉටු කිරීමත් සම්බන්ධයෙන් ඔබට ගොඩක් ස්තූතියි.

අපගේ සේවා ගාස්තුව වන Rs. ${trip.commission.toStringAsFixed(2)} මුදල පැය 2ක් ඇතුළත ඔබට පහසු ඕනෑම බැංකුවකට බැර කර රිසිට් පත වට්සැප් මගින් අප වෙත යොමු කරන්න.

අපි NTB, Sampath, Commercial, BOC, HNB සහ Cargills Food City හරහා ගෙවීම් පිළිගනිමු.

විස්තර සදහා මෙම අංක අමතන්න 0726059000 / 0412288750

මගියා ගමනාන්තයේ බැස්සවූ පසු පැය 2ක් ඇතුළත කොමිස් මුදල් කාරුණිකව ගෙවන්න.

ඔබගේ සහයෝගයට ස්තූතියි.

Thank you very much for accepting the trip and completing it successfully.

Please settle our service fee of Rs. ${trip.commission.toStringAsFixed(2)} within 2 hours at any bank is convenient for you, and send the receipt to us via WhatsApp.

We accept payments via NTB, Sampath, Commercial, BOC, HNB, and Cargills Food City.

For more details, please contact: 0726059000 / 0412288750

Kindly ensure that the commission is paid within 2 hours after the passenger has reached the destination.

Thank you for your cooperation.""";
        _sendOneTimeSms(driverPhone, msg);
      }
      // 2. Complete -> Payment Received (Driver paying admin)
      else if (status == 'payment_received') {
        final msg =
            """ඔබ අප වෙත ගෙවු Rs. ${trip.commission.toStringAsFixed(2)} මුදල ලැබී ඇත.
ඔබගේ සහයෝගයට ස්තූතියි!

We have received your payment of Rs. ${trip.commission.toStringAsFixed(2)}.
Thank you for your cooperation!""";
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

    final message = """සේවා ගාස්තු ගෙවීම මතක් කිරීමයි.

අපි NTB, Sampath, Commercial, BOC, HNB සහ Cargills Food City හරහා ගෙවීම් පිළිගනිමු.
විස්තර සදහා 0726059000 / 0412288750 අමතන්න.

මගියා ගමනාන්තයේ බැස්සවූ පසු පැය 2ක් ඇතුළත කොමිස් මුදල් ගෙවීමට කාරුණික වන්න. 

ඔබ ගෙවීම් කර ඇත්නම්, කරුණාකර මෙම මතකදීම අත්හැර දමන්න.

ඔබගේ සහයෝගයට ස්තූතියි.

Payment Reminder

We accept payments via NTB, Sampath, Commercial, BOC, HNB & Cargills Food City.
For Details Call us 0726059000 / 0412288750

Please kindly settle the commission within 2 hours after the passenger has reached the destination.

If you have already made the payment, please disregard this reminder.

Thank you for your cooperation.""";

    print('Starting Commission Reminder for $tripId to $phone');

    // DO NOT SEND IMMEDIATELY - User said "send a 2 h automatic sms... until it status change"
    // Usually "automatic sms for cash payments until..." implies periodic.
    // The "Complete" status already sends the first message (Point 11).
    // So the timer should start and send after 2 hours.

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

  /// Synchronize reminders for loaded trips
  void _syncReminders() {
    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));

    for (final trip in _allTrips) {
      // Only for 'done' status, 'cash' payment, and has driverPhone
      if (trip.status == 'done' &&
          trip.paymentType == 'cash' &&
          trip.driverPhone != null) {
        // Only for trips within last 7 days to avoid spamming old ones
        if (trip.createdAt.isAfter(sevenDaysAgo)) {
          _startCommissionReminder(trip.id, trip.driverPhone!, trip.commission);
        }
      }
    }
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
