import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/customer_model.dart';

/// Service for managing customers in Firestore
class CustomerService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'customers';

  /// Add a new customer
  Future<String> addCustomer(Customer customer) async {
    try {
      await _checkDuplicate(
        customer.userId,
        customer.email,
        customer.contactNumber,
      );

      final docRef = await _firestore
          .collection(_collection)
          .add(customer.toFirestore());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to add customer: $e');
    }
  }

  /// Update an existing customer
  Future<void> updateCustomer(Customer customer) async {
    try {
      await _checkDuplicate(
        customer.userId,
        customer.email,
        customer.contactNumber,
        excludeId: customer.id,
      );

      await _firestore
          .collection(_collection)
          .doc(customer.id)
          .update(customer.copyWith(updatedAt: DateTime.now()).toFirestore());
    } catch (e) {
      throw Exception('Failed to update customer: $e');
    }
  }

  /// Delete a customer
  Future<void> deleteCustomer(String customerId) async {
    try {
      await _firestore.collection(_collection).doc(customerId).delete();
    } catch (e) {
      throw Exception('Failed to delete customer: $e');
    }
  }

  /// Get a single customer by ID
  Future<Customer?> getCustomer(String customerId) async {
    try {
      final doc = await _firestore
          .collection(_collection)
          .doc(customerId)
          .get();
      if (doc.exists) {
        return Customer.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get customer: $e');
    }
  }

  /// Get all customers for a specific user
  Stream<List<Customer>> getCustomersStream(String userId) {
    return _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Customer.fromFirestore(doc))
              .toList();
        });
  }

  /// Get all customers for a specific user (one-time fetch)
  Future<List<Customer>> getCustomers(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => Customer.fromFirestore(doc)).toList();
    } catch (e) {
      throw Exception('Failed to get customers: $e');
    }
  }

  /// Search customers by name, email, or contact number
  Future<List<Customer>> searchCustomers(String userId, String query) async {
    try {
      // Get all customers for the user
      final customers = await getCustomers(userId);

      // Filter locally (Firestore doesn't support complex text search)
      final lowerQuery = query.toLowerCase();
      return customers.where((customer) {
        return customer.name.toLowerCase().contains(lowerQuery) ||
            customer.email.toLowerCase().contains(lowerQuery) ||
            customer.contactNumber.contains(query);
      }).toList();
    } catch (e) {
      throw Exception('Failed to search customers: $e');
    }
  }

  /// Check if a customer with the given email already exists for this user
  Future<bool> customerExistsByEmail(String userId, String email) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      return snapshot.docs.isNotEmpty;
    } catch (e) {
      throw Exception('Failed to check customer existence: $e');
    }
  }

  /// Get customer count for a user
  Future<int> getCustomerCount(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .count()
          .get();

      return snapshot.count ?? 0;
    } catch (e) {
      throw Exception('Failed to get customer count: $e');
    }
  }

  /// Check for duplicates (Email or Phone)
  Future<void> _checkDuplicate(
    String userId,
    String email,
    String phone, {
    String? excludeId,
  }) async {
    // 1. Check Email
    final emailQuery = await _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .where('email', isEqualTo: email)
        .get();

    for (var doc in emailQuery.docs) {
      if (excludeId != null && doc.id == excludeId) continue;
      throw Exception('A customer with this email already exists.');
    }

    // 2. Check Phone
    final phoneQuery = await _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .where('contactNumber', isEqualTo: phone)
        .get();

    for (var doc in phoneQuery.docs) {
      if (excludeId != null && doc.id == excludeId) continue;
      throw Exception('A customer with this phone number already exists.');
    }
  }
}
