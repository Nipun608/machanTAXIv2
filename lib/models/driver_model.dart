import 'package:cloud_firestore/cloud_firestore.dart';

/// Driver model for managing driver information
class Driver {
  final String id;
  final String name;
  final String address;
  final String contact;
  final String idNumber;
  final String? driverSelfieUrl;
  final String? licenseFrontUrl;
  final String? licenseBackUrl;
  final String? vehicleFrontUrl;
  final String? vehicleBackUrl;
  final String? vehicleSideUrl;
  final DateTime createdAt;
  final String userId; // User who created this driver

  Driver({
    required this.id,
    required this.name,
    required this.address,
    required this.contact,
    required this.idNumber,
    this.driverSelfieUrl,
    this.licenseFrontUrl,
    this.licenseBackUrl,
    this.vehicleFrontUrl,
    this.vehicleBackUrl,
    this.vehicleSideUrl,
    required this.createdAt,
    required this.userId,
  });

  /// Create Driver from Firestore document
  factory Driver.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return Driver(
      id: doc.id,
      name: data['name'] ?? '',
      address: data['address'] ?? '',
      contact: data['contact'] ?? '',
      idNumber: data['idNumber'] ?? '',
      driverSelfieUrl:
          data['driverSelfieUrl'] ??
          data['driverPhoto1Url'], // Fallback for old data
      licenseFrontUrl: data['licenseFrontUrl'],
      licenseBackUrl: data['licenseBackUrl'],
      vehicleFrontUrl: data['vehicleFrontUrl'],
      vehicleBackUrl: data['vehicleBackUrl'],
      vehicleSideUrl: data['vehicleSideUrl'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      userId: data['userId'] ?? '',
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'address': address,
      'contact': contact,
      'idNumber': idNumber,
      'driverSelfieUrl': driverSelfieUrl,
      'licenseFrontUrl': licenseFrontUrl,
      'licenseBackUrl': licenseBackUrl,
      'vehicleFrontUrl': vehicleFrontUrl,
      'vehicleBackUrl': vehicleBackUrl,
      'vehicleSideUrl': vehicleSideUrl,
      'createdAt': Timestamp.fromDate(createdAt),
      'userId': userId,
    };
  }

  /// Create a copy with updated fields
  Driver copyWith({
    String? id,
    String? name,
    String? address,
    String? contact,
    String? idNumber,
    String? driverSelfieUrl,
    String? licenseFrontUrl,
    String? licenseBackUrl,
    String? vehicleFrontUrl,
    String? vehicleBackUrl,
    String? vehicleSideUrl,
    DateTime? createdAt,
    String? userId,
  }) {
    return Driver(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      contact: contact ?? this.contact,
      idNumber: idNumber ?? this.idNumber,
      driverSelfieUrl: driverSelfieUrl ?? this.driverSelfieUrl,
      licenseFrontUrl: licenseFrontUrl ?? this.licenseFrontUrl,
      licenseBackUrl: licenseBackUrl ?? this.licenseBackUrl,
      vehicleFrontUrl: vehicleFrontUrl ?? this.vehicleFrontUrl,
      vehicleBackUrl: vehicleBackUrl ?? this.vehicleBackUrl,
      vehicleSideUrl: vehicleSideUrl ?? this.vehicleSideUrl,
      createdAt: createdAt ?? this.createdAt,
      userId: userId ?? this.userId,
    );
  }

  /// Get initials for avatar
  String get initials {
    final names = name.split(' ');
    if (names.length >= 2) {
      return '${names[0][0]}${names[1][0]}'.toUpperCase();
    } else if (names.isNotEmpty) {
      return names[0].substring(0, 1).toUpperCase();
    }
    return 'D';
  }
}
