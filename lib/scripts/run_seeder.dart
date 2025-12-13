import 'package:firebase_core/firebase_core.dart';
import 'package:taxiapp/utils/database_seeder.dart';

/// Standalone script to run database seeder
/// Run with: flutter run lib/scripts/run_seeder.dart
Future<void> main() async {
  print('🚀 Starting database seeder...\n');

  // Initialize Firebase
  print('📱 Initializing Firebase...');
  await Firebase.initializeApp();
  print('✅ Firebase initialized\n');

  // Create seeder instance
  final seeder = DatabaseSeeder();

  // Run the seeder
  final result = await seeder.seedDatabase();

  // Display results
  print('\n${'=' * 50}');
  if (result['success'] == true) {
    print('✅ SUCCESS!');
    print('=' * 50);
    print('\n📊 Summary:');
    print('   • Customers created: ${result['customersCreated']}');
    print('   • Invoices created: ${result['invoicesCreated']}');
    print('\n🔐 Login Credentials:');
    print('   • Email: ${result['email']}');
    print('   • Password: ${result['password']}');
    print('\n✨ You can now login to the app with these credentials!');
  } else {
    print('❌ FAILED!');
    print('=' * 50);
    print('\n⚠️  Error: ${result['error']}');
  }
  print('=' * 50 + '\n');
}
