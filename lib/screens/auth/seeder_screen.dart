import 'package:flutter/material.dart';
import 'package:taxiapp/utils/database_seeder.dart';
import 'package:taxiapp/screens/home/home_selection_screen.dart';
import 'package:taxiapp/utils/theme.dart';

/// Screen to run database seeder for testing
class SeederScreen extends StatefulWidget {
  const SeederScreen({super.key});

  @override
  State<SeederScreen> createState() => _SeederScreenState();
}

class _SeederScreenState extends State<SeederScreen> {
  final DatabaseSeeder _seeder = DatabaseSeeder();
  bool _isSeeding = false;
  Map<String, dynamic>? _result;

  Future<void> _runSeeder() async {
    setState(() {
      _isSeeding = true;
      _result = null;
    });

    try {
      final result = await _seeder.seedDatabase();

      if (mounted) {
        setState(() {
          _isSeeding = false;
          _result = result;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSeeding = false;
          _result = {'success': false, 'error': e.toString()};
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error seeding database: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  Future<void> _clearTestData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Test Data'),
        content: const Text(
          'Are you sure you want to delete all test data? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _seeder.clearTestData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test data cleared successfully'),
            backgroundColor: Colors.green,
          ),
        );
        setState(() => _result = null);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Database Seeder')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Info Card
            Card(
              color: AppTheme.infoColor.withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: AppTheme.infoColor),
                        const SizedBox(width: 8),
                        Text(
                          'Test Database Seeder',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: AppTheme.infoColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'This will create test data in Firebase for development and testing purposes.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'What will be created:',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    _buildInfoItem('Test user account'),
                    _buildInfoItem('3 sample customers'),
                    _buildInfoItem('3 sample invoices'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Credentials Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Test User Credentials',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    _buildCredentialRow('Email', DatabaseSeeder.testEmail),
                    const SizedBox(height: 8),
                    _buildCredentialRow(
                      'Password',
                      DatabaseSeeder.testPassword,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Run Seeder Button
            ElevatedButton.icon(
              onPressed: _isSeeding ? null : _runSeeder,
              icon: _isSeeding
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.play_arrow),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  _isSeeding ? 'Seeding Database...' : 'Run Database Seeder',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
              ),
            ),
            const SizedBox(height: 12),

            // Clear Test Data Button
            OutlinedButton.icon(
              onPressed: _isSeeding ? null : _clearTestData,
              icon: const Icon(Icons.delete_outline),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Clear Test Data'),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.errorColor,
              ),
            ),

            // Result Card
            if (_result != null) ...[
              const SizedBox(height: 24),
              Card(
                color: _result!['success'] == true
                    ? AppTheme.successColor.withOpacity(0.1)
                    : AppTheme.errorColor.withOpacity(0.1),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _result!['success'] == true
                                ? Icons.check_circle_outline
                                : Icons.error_outline,
                            color: _result!['success'] == true
                                ? AppTheme.successColor
                                : AppTheme.errorColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _result!['success'] == true ? 'Success!' : 'Error',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: _result!['success'] == true
                                      ? AppTheme.successColor
                                      : AppTheme.errorColor,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_result!['success'] == true) ...[
                        Text(
                          'Database seeded successfully!',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 12),
                        _buildResultItem(
                          'Customers created',
                          '${_result!['customersCreated']}',
                        ),
                        _buildResultItem(
                          'Invoices created',
                          '${_result!['invoicesCreated']}',
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (context) =>
                                    const HomeSelectionScreen(),
                              ),
                            );
                          },
                          child: const Text('Go to Login'),
                        ),
                      ] else ...[
                        Text(
                          'Error: ${_result!['error']}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 4),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 16, color: AppTheme.successColor),
          const SizedBox(width: 8),
          Text(text),
        ],
      ),
    );
  }

  Widget _buildCredentialRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('$label:', style: Theme.of(context).textTheme.bodySmall),
        SelectableText(
          value,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildResultItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
