import 'package:cloud_firestore/cloud_firestore.dart';

/// Customer model for managing taxi customers
class Customer {
  final String id;
  final String name;
  final String email;
  final String contactNumber;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String userId; // User who created this customer

  Customer({
    required this.id,
    required this.name,
    required this.email,
    required this.contactNumber,
    required this.createdAt,
    this.updatedAt,
    required this.userId,
  });

  /// Create Customer from Firestore document
  factory Customer.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Customer(
      id: doc.id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      contactNumber: data['contactNumber'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: data['updatedAt'] != null
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
      userId: data['userId'] ?? '',
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'contactNumber': contactNumber,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'userId': userId,
    };
  }

  /// Create a copy with updated fields
  Customer copyWith({
    String? id,
    String? name,
    String? email,
    String? contactNumber,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? userId,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      contactNumber: contactNumber ?? this.contactNumber,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
    );
  }

  /// Get display name (for UI)
  String get displayName => name;

  /// Get formatted contact number
  String get formattedContact {
    // Format Sri Lankan phone numbers
    final cleaned = contactNumber.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.length == 10 && cleaned.startsWith('0')) {
      return '${cleaned.substring(0, 3)} ${cleaned.substring(3, 6)} ${cleaned.substring(6)}';
    }
    return contactNumber;
  }
}
