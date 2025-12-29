import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/utils/constants.dart';

/// Service for managing invoices in Firestore
class InvoiceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'invoices';

  /// Generate next invoice number
  Future<String> generateInvoiceNumber(String userId) async {
    try {
      // Get the latest invoice number for this user
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        // First invoice
        return '${AppConstants.invoicePrefix}-${1.toString().padLeft(AppConstants.invoiceNumberLength, '0')}';
      }

      // Extract number from last invoice and increment
      final lastInvoice = Invoice.fromFirestore(snapshot.docs.first);
      final lastNumber = lastInvoice.invoiceNumber.split('-').last;
      final nextNumber = (int.tryParse(lastNumber) ?? 0) + 1;

      return '${AppConstants.invoicePrefix}-${nextNumber.toString().padLeft(AppConstants.invoiceNumberLength, '0')}';
    } catch (e) {
      // Fallback to timestamp-based number if there's an error
      return '${AppConstants.invoicePrefix}-${DateTime.now().millisecondsSinceEpoch}';
    }
  }

  /// Add a new invoice
  Future<String> addInvoice(Invoice invoice) async {
    try {
      final docRef = await _firestore
          .collection(_collection)
          .add(invoice.toFirestore());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create invoice: $e');
    }
  }

  /// Update an existing invoice
  Future<void> updateInvoice(Invoice invoice) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(invoice.id)
          .update(invoice.toFirestore());
    } catch (e) {
      throw Exception('Failed to update invoice: $e');
    }
  }

  /// Batch update customer details in all invoices
  Future<void> updateCustomerInInvoices(
    String customerId,
    String customerName,
    String customerEmail,
    String customerPhone,
  ) async {
    try {
      // 1. Get all invoices for this customer
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('customerId', isEqualTo: customerId)
          .get();

      if (querySnapshot.docs.isEmpty) return;

      // 2. Perform updates in batches (limit 500 per batch)
      final totalDocs = querySnapshot.docs.length;
      int batchCount = 0;
      WriteBatch batch = _firestore.batch();

      for (var doc in querySnapshot.docs) {
        batch.update(doc.reference, {
          'customerName': customerName,
          'customerEmail': customerEmail,
          'customerPhone': customerPhone,
        });

        batchCount++;

        // Commit batch when it reaches 500 or is the last document
        if (batchCount % 500 == 0 || batchCount == totalDocs) {
          await batch.commit();
          // Start a new batch if there are more docs
          if (batchCount != totalDocs) {
            batch = _firestore.batch();
          }
        }
      }
    } catch (e) {
      throw Exception('Failed to update customer in invoices: $e');
    }
  }

  /// Delete an invoice
  Future<void> deleteInvoice(String invoiceId) async {
    try {
      await _firestore.collection(_collection).doc(invoiceId).delete();
    } catch (e) {
      throw Exception('Failed to delete invoice: $e');
    }
  }

  /// Delete all invoices for a specific customer (cascade delete)
  Future<void> deleteCustomerInvoices(String customerId) async {
    try {
      // Get all invoices for this customer
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('customerId', isEqualTo: customerId)
          .get();

      if (querySnapshot.docs.isEmpty) return;

      // Perform deletions in batches (limit 500 per batch)
      final totalDocs = querySnapshot.docs.length;
      int batchCount = 0;
      WriteBatch batch = _firestore.batch();

      for (var doc in querySnapshot.docs) {
        batch.delete(doc.reference);
        batchCount++;

        // Commit batch when it reaches 500 or is the last document
        if (batchCount % 500 == 0 || batchCount == totalDocs) {
          await batch.commit();
          // Start a new batch if there are more docs
          if (batchCount != totalDocs) {
            batch = _firestore.batch();
          }
        }
      }
    } catch (e) {
      throw Exception('Failed to delete customer invoices: $e');
    }
  }

  /// Get a single invoice by ID
  Future<Invoice?> getInvoice(String invoiceId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(invoiceId).get();
      if (doc.exists) {
        return Invoice.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get invoice: $e');
    }
  }

  /// Get all invoices for a specific customer
  Stream<List<Invoice>> getCustomerInvoicesStream(String customerId) {
    return _firestore
        .collection(_collection)
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
          // Get invoices and sort by date in app (descending - newest first)
          final invoices = snapshot.docs
              .map((doc) => Invoice.fromFirestore(doc))
              .toList();
          invoices.sort((a, b) => b.date.compareTo(a.date));
          return invoices;
        });
  }

  /// Get all invoices for a specific customer (one-time fetch)
  Future<List<Invoice>> getCustomerInvoices(String customerId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('customerId', isEqualTo: customerId)
          .get();

      // Get invoices and sort by date in app (descending - newest first)
      final invoices = snapshot.docs
          .map((doc) => Invoice.fromFirestore(doc))
          .toList();
      invoices.sort((a, b) => b.date.compareTo(a.date));
      return invoices;
    } catch (e) {
      throw Exception('Failed to get customer invoices: $e');
    }
  }

  /// Get all invoices for a specific user
  Stream<List<Invoice>> getUserInvoicesStream(String userId) {
    return _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          // Get invoices and sort by date in app (descending - newest first)
          final invoices = snapshot.docs
              .map((doc) => Invoice.fromFirestore(doc))
              .toList();
          invoices.sort((a, b) => b.date.compareTo(a.date));
          return invoices;
        });
  }

  /// Get all invoices for a specific user (one-time fetch)
  Future<List<Invoice>> getUserInvoices(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .get();

      // Get invoices and sort by date in app (descending - newest first)
      final invoices = snapshot.docs
          .map((doc) => Invoice.fromFirestore(doc))
          .toList();
      invoices.sort((a, b) => b.date.compareTo(a.date));
      return invoices;
    } catch (e) {
      throw Exception('Failed to get invoices: $e');
    }
  }

  /// Get invoice count for a user
  Future<int> getInvoiceCount(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .count()
          .get();

      return snapshot.count ?? 0;
    } catch (e) {
      throw Exception('Failed to get invoice count: $e');
    }
  }

  /// Get invoice count for a specific customer
  Future<int> getCustomerInvoiceCount(String customerId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('customerId', isEqualTo: customerId)
          .count()
          .get();

      return snapshot.count ?? 0;
    } catch (e) {
      throw Exception('Failed to get customer invoice count: $e');
    }
  }

  /// Get total revenue for a user
  Future<Map<String, double>> getTotalRevenue(String userId) async {
    try {
      final invoices = await getUserInvoices(userId);

      double lkrTotal = 0.0;
      double usdTotal = 0.0;

      for (var invoice in invoices) {
        if (invoice.currency == AppConstants.currencyLKR) {
          lkrTotal += invoice.subtotal;
        } else {
          usdTotal += invoice.subtotal;
        }
      }

      return {
        AppConstants.currencyLKR: lkrTotal,
        AppConstants.currencyUSD: usdTotal,
      };
    } catch (e) {
      throw Exception('Failed to calculate revenue: $e');
    }
  }
}
