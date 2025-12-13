import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/user_model.dart' as app_models;
import 'package:taxiapp/models/customer_model.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/models/invoice_item_model.dart';

/// Database seeder for creating test data
class DatabaseSeeder {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Test user credentials
  static const String testEmail = 'test@taxiapp.com';
  static const String testPassword = 'password123';
  static const String testName = 'Test Admin';

  /// Seed the database with test data
  Future<Map<String, dynamic>> seedDatabase() async {
    try {
      print('🌱 Starting database seeding...');

      // Step 1: Create test user account
      print('📝 Creating test user account...');
      final userCredential = await _createTestUser();
      final userId = userCredential.user!.uid;
      print('✅ Test user created with ID: $userId');

      // Step 2: Create user document in Firestore
      print('📝 Creating user document...');
      await _createUserDocument(userId);
      print('✅ User document created');

      // Step 3: Create sample customers
      print('📝 Creating sample customers...');
      final customerIds = await _createSampleCustomers(userId);
      print('✅ Created ${customerIds.length} sample customers');

      // Step 4: Create sample invoices
      print('📝 Creating sample invoices...');
      final invoiceIds = await _createSampleInvoices(userId, customerIds);
      print('✅ Created ${invoiceIds.length} sample invoices');

      print('🎉 Database seeding completed successfully!');

      return {
        'success': true,
        'userId': userId,
        'email': testEmail,
        'password': testPassword,
        'customersCreated': customerIds.length,
        'invoicesCreated': invoiceIds.length,
      };
    } catch (e) {
      print('❌ Error seeding database: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Create test user account
  Future<UserCredential> _createTestUser() async {
    try {
      // Try to create new user
      print('🔐 Attempting to create user with $testEmail');
      return await _auth.createUserWithEmailAndPassword(
        email: testEmail,
        password: testPassword,
      );
    } on FirebaseAuthException catch (e) {
      print('🔍 Firebase Auth Exception:');
      print('   Code: ${e.code}');
      print('   Message: ${e.message}');
      print('   Plugin: ${e.plugin}');
      print('   Stack trace: ${e.stackTrace}');

      if (e.code == 'email-already-in-use') {
        print('⚠️  User already exists, signing in instead...');
        return await _auth.signInWithEmailAndPassword(
          email: testEmail,
          password: testPassword,
        );
      }
      rethrow;
    } catch (e, stackTrace) {
      print('🚨 Unexpected error during user creation:');
      print('   Error: $e');
      print('   Type: ${e.runtimeType}');
      print('   Stack: $stackTrace');
      rethrow;
    }
  }

  /// Create user document in Firestore
  Future<void> _createUserDocument(String userId) async {
    final user = app_models.UserModel(
      uid: userId,
      email: testEmail,
      createdAt: DateTime.now(),
    );

    await _firestore.collection('users').doc(userId).set(user.toFirestore());
  }

  /// Create sample customers
  Future<List<String>> _createSampleCustomers(String userId) async {
    final customers = [
      Customer(
        id: '',
        name: 'John Smith',
        email: 'john.smith@example.com',
        contactNumber: '0771234567',
        createdAt: DateTime.now(),
        userId: userId,
      ),
      Customer(
        id: '',
        name: 'Sarah Johnson',
        email: 'sarah.j@example.com',
        contactNumber: '0777654321',
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
        userId: userId,
      ),
      Customer(
        id: '',
        name: 'Mike Williams',
        email: 'mike.w@example.com',
        contactNumber: '0769876543',
        createdAt: DateTime.now().subtract(const Duration(days: 10)),
        userId: userId,
      ),
    ];

    final customerIds = <String>[];
    for (final customer in customers) {
      final docRef = await _firestore
          .collection('customers')
          .add(customer.toFirestore());
      customerIds.add(docRef.id);
    }

    return customerIds;
  }

  /// Create sample invoices
  Future<List<String>> _createSampleInvoices(
    String userId,
    List<String> customerIds,
  ) async {
    if (customerIds.isEmpty) return [];

    final invoices = [
      Invoice(
        id: '',
        invoiceNumber: 'INV-000001',
        customerId: customerIds[0],
        customerName: 'John Smith',
        customerEmail: 'john.smith@example.com',
        userId: userId,
        date: DateTime.now().subtract(const Duration(days: 2)),
        dueDate: DateTime.now().add(const Duration(days: 28)),
        currency: 'LKR',
        items: [
          InvoiceItem(
            id: '1',
            description: 'Airport Transfer',
            quantity: 1,
            unitPrice: 2500.00,
          ),
          InvoiceItem(
            id: '2',
            description: 'City Tour (Full Day)',
            quantity: 1,
            unitPrice: 5000.00,
          ),
        ],
        billingAddress: '123 Main Street, Colombo',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
      Invoice(
        id: '',
        invoiceNumber: 'INV-000002',
        customerId: customerIds[1],
        customerName: 'Sarah Johnson',
        customerEmail: 'sarah.j@example.com',
        userId: userId,
        date: DateTime.now().subtract(const Duration(days: 7)),
        dueDate: DateTime.now().add(const Duration(days: 23)),
        currency: 'USD',
        items: [
          InvoiceItem(
            id: '1',
            description: 'Hotel to Airport',
            quantity: 1,
            unitPrice: 15.00,
          ),
        ],
        createdAt: DateTime.now().subtract(const Duration(days: 7)),
      ),
      Invoice(
        id: '',
        invoiceNumber: 'INV-000003',
        customerId: customerIds[2],
        customerName: 'Mike Williams',
        customerEmail: 'mike.w@example.com',
        userId: userId,
        date: DateTime.now().subtract(const Duration(days: 15)),
        dueDate: DateTime.now().subtract(const Duration(days: 2)), // Overdue
        currency: 'LKR',
        items: [
          InvoiceItem(
            id: '1',
            description: 'Monthly Commute Package',
            quantity: 20,
            unitPrice: 500.00,
          ),
          InvoiceItem(
            id: '2',
            description: 'Weekend Trip',
            quantity: 2,
            unitPrice: 3000.00,
          ),
        ],
        billingAddress: '456 Park Avenue, Kandy',
        createdAt: DateTime.now().subtract(const Duration(days: 15)),
      ),
    ];

    final invoiceIds = <String>[];
    for (final invoice in invoices) {
      final docRef = await _firestore
          .collection('invoices')
          .add(invoice.toFirestore());
      invoiceIds.add(docRef.id);
    }

    return invoiceIds;
  }

  /// Check if test user already exists
  Future<bool> testUserExists() async {
    try {
      final methods = await _auth.fetchSignInMethodsForEmail(testEmail);
      return methods.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Delete all test data (use with caution!)
  Future<void> clearTestData() async {
    try {
      final user = _auth.currentUser;
      if (user != null && user.email == testEmail) {
        // Delete user's customers
        final customers = await _firestore
            .collection('customers')
            .where('userId', isEqualTo: user.uid)
            .get();
        for (final doc in customers.docs) {
          await doc.reference.delete();
        }

        // Delete user's invoices
        final invoices = await _firestore
            .collection('invoices')
            .where('userId', isEqualTo: user.uid)
            .get();
        for (final doc in invoices.docs) {
          await doc.reference.delete();
        }

        // Delete user document
        await _firestore.collection('users').doc(user.uid).delete();

        // Delete auth account
        await user.delete();

        print('✅ Test data cleared successfully');
      }
    } catch (e) {
      print('❌ Error clearing test data: $e');
      rethrow;
    }
  }
}
