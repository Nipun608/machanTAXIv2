import 'package:cloud_firestore/cloud_firestore.dart';

/// Trip model for managing driver trips with commission calculations
class Trip {
  final String id;
  final String driverId;
  final String driverName; // Denormalized for easier display
  final String tripDetails;
  final double fullPrice;
  final double commission;
  final String paymentType; // 'online' or 'cash'
  final String status; // 'pending' or 'done'
  final String smsMessage; // Editable trip details message
  final String paymentMessage; // Payment instruction message
  final DateTime createdAt;
  final String userId; // User who created this trip

  final String? pickupLocation;
  final String? dropLocation;
  final DateTime? pickupDate; // For scheduled pickups
  final int? paxCount;
  final bool surfBoardAvailable;
  final int? bagCount;
  final String? customNote;
  final String? passengerName;
  final String? passengerContact;
  final String? paxDetails; // Format: "2 Adults, 1 Kids"
  final String? driverPhone; // For persistent reminders

  Trip({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.tripDetails,
    required this.fullPrice,
    required this.commission,
    required this.paymentType,
    this.status = 'pending',
    required this.smsMessage,
    required this.paymentMessage,
    required this.createdAt,
    required this.userId,
    this.pickupLocation,
    this.dropLocation,
    this.pickupDate,
    this.paxCount,
    this.surfBoardAvailable = false,
    this.bagCount,
    this.customNote,
    this.passengerName,
    this.passengerContact,
    this.paxDetails,
    this.driverPhone,
  });

  /// Calculate driver price (full price - commission)
  double get driverPrice => fullPrice - commission;

  /// Calculate app owner price (same as commission)
  double get appOwnerPrice => commission;

  /// Get formatted full price
  String get formattedFullPrice => 'Rs. ${fullPrice.toStringAsFixed(2)}';

  /// Get formatted commission
  String get formattedCommission => 'Rs. ${commission.toStringAsFixed(2)}';

  /// Get formatted driver price
  String get formattedDriverPrice => 'Rs. ${driverPrice.toStringAsFixed(2)}';

  /// Get formatted app owner price
  String get formattedAppOwnerPrice =>
      'Rs. ${appOwnerPrice.toStringAsFixed(2)}';

  /// Generate default SMS message with trip details (HIDE COMMISSION for Driver)
  static String generateTripDetailsMessage({
    required double fullPrice, // This is the TOTAL the customer pays
    required double commission,
    required double driverPrice,
    required String paymentType,
    String? pickupLocation,
    String? dropLocation,
    DateTime? pickupDate,
    int? paxCount,
    bool? surfBoardAvailable,
    int? bagCount,
    String? customNote,
    String? passengerName,
    String? pickupTime,
    String? paxDetails,
  }) {
    final sbDetails = StringBuffer();
    sbDetails.writeln('New Trip Assigned!');

    // Add Passenger Name if available
    if (passengerName != null && passengerName.isNotEmpty) {
      sbDetails.writeln('Customer: $passengerName');
    }

    if (pickupDate != null) {
      String dateStr = pickupDate.toString().split(' ')[0];
      if (pickupTime != null && pickupTime.isNotEmpty) {
        sbDetails.writeln('Date/Time: $dateStr at $pickupTime');
      } else {
        sbDetails.writeln('Date: $dateStr');
      }
    }
    if (pickupLocation != null && pickupLocation.isNotEmpty)
      sbDetails.writeln('Pickup: $pickupLocation');
    if (dropLocation != null && dropLocation.isNotEmpty)
      sbDetails.writeln('Drop: $dropLocation');

    // Use Pax Details if available, otherwise fall back to count
    if (paxDetails != null && paxDetails.isNotEmpty) {
      sbDetails.writeln('Pax: $paxDetails');
    } else if (paxCount != null) {
      sbDetails.writeln('Pax: $paxCount');
    }

    if (surfBoardAvailable == true) sbDetails.writeln('Surfboard: Yes');
    if (bagCount != null) sbDetails.writeln('Bags: $bagCount');
    if (customNote != null && customNote.isNotEmpty)
      sbDetails.writeln('Note: $customNote');

    sbDetails.writeln('');
    sbDetails.writeln('Full Amount: Rs. ${fullPrice.toStringAsFixed(2)}');
    // DO NOT SHOW COMMISSION OR DRIVER PRICE HERE

    sbDetails.writeln(
      'Payment Type: ${paymentType == 'online' ? 'Online' : 'Cash to Driver'}',
    );

    return sbDetails.toString();
  }

  /// Generate payment instruction message based on payment type
  static String generatePaymentMessage({
    required String paymentType,
    required double amount,
  }) {
    if (paymentType == 'online') {
      return 'Payment Received Online. App Owner will transfer Rs. ${amount.toStringAsFixed(2)} to Driver.';
    } else {
      return 'Payment Collected by Driver. Please transfer Commission Rs. ${amount.toStringAsFixed(2)} to App Owner.';
    }
  }

  /// Create Trip from Firestore document
  factory Trip.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return Trip(
      id: doc.id,
      driverId: data['driverId'] ?? '',
      driverName: data['driverName'] ?? '',
      tripDetails: data['tripDetails'] ?? '',
      fullPrice: (data['fullPrice'] ?? 0.0).toDouble(),
      commission: (data['commission'] ?? 0.0).toDouble(),
      paymentType: data['paymentType'] ?? 'cash',
      status: data['status'] ?? 'pending',
      smsMessage: data['smsMessage'] ?? '',
      paymentMessage: data['paymentMessage'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      userId: data['userId'] ?? '',
      pickupLocation: data['pickupLocation'],
      dropLocation: data['dropLocation'],
      pickupDate: data['pickupDate'] != null
          ? (data['pickupDate'] as Timestamp).toDate()
          : null,
      paxCount: data['paxCount'],
      surfBoardAvailable: data['surfBoardAvailable'] ?? false,
      bagCount: data['bagCount'],
      customNote: data['customNote'],
      passengerName: data['passengerName'],
      passengerContact: data['passengerContact'],
      paxDetails: data['paxDetails'],
      driverPhone: data['driverPhone'],
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'driverId': driverId,
      'driverName': driverName,
      'tripDetails': tripDetails,
      'fullPrice': fullPrice,
      'commission': commission,
      'driverPrice': driverPrice, // Store calculated value
      'appOwnerPrice': appOwnerPrice, // Store calculated value
      'paymentType': paymentType,
      'status': status,
      'smsMessage': smsMessage,
      'paymentMessage': paymentMessage,
      'createdAt': Timestamp.fromDate(createdAt),
      'userId': userId,
      'pickupLocation': pickupLocation,
      'dropLocation': dropLocation,
      'pickupDate': pickupDate != null ? Timestamp.fromDate(pickupDate!) : null,
      'paxCount': paxCount,
      'surfBoardAvailable': surfBoardAvailable,
      'bagCount': bagCount,
      'customNote': customNote,
      'passengerName': passengerName,
      'passengerContact': passengerContact,
      'paxDetails': paxDetails,
      'driverPhone': driverPhone,
    };
  }

  /// Create a copy with updated fields
  Trip copyWith({
    String? id,
    String? driverId,
    String? driverName,
    String? tripDetails,
    double? fullPrice,
    double? commission,
    String? paymentType,
    String? status,
    String? smsMessage,
    String? paymentMessage,
    DateTime? createdAt,
    String? userId,
    String? pickupLocation,
    String? dropLocation,
    DateTime? pickupDate,
    int? paxCount,
    bool? surfBoardAvailable,
    int? bagCount,
    String? customNote,
    String? passengerName,
    String? passengerContact,
    String? paxDetails,
  }) {
    return Trip(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      tripDetails: tripDetails ?? this.tripDetails,
      fullPrice: fullPrice ?? this.fullPrice,
      commission: commission ?? this.commission,
      paymentType: paymentType ?? this.paymentType,
      status: status ?? this.status,
      smsMessage: smsMessage ?? this.smsMessage,
      paymentMessage: paymentMessage ?? this.paymentMessage,
      createdAt: createdAt ?? this.createdAt,
      userId: userId ?? this.userId,
      pickupLocation: pickupLocation ?? this.pickupLocation,
      dropLocation: dropLocation ?? this.dropLocation,
      pickupDate: pickupDate ?? this.pickupDate,
      paxCount: paxCount ?? this.paxCount,
      surfBoardAvailable: surfBoardAvailable ?? this.surfBoardAvailable,
      bagCount: bagCount ?? this.bagCount,
      customNote: customNote ?? this.customNote,
      passengerName: passengerName ?? this.passengerName,
      passengerContact: passengerContact ?? this.passengerContact,
      paxDetails: paxDetails ?? this.paxDetails,
      driverPhone: driverPhone ?? this.driverPhone,
    );
  }

  /// Get formatted created date
  String get formattedDate {
    return '${createdAt.year}-${createdAt.month.toString().padLeft(2, '0')}-${createdAt.day.toString().padLeft(2, '0')}';
  }
}
