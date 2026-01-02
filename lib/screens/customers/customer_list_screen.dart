import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/screens/home/home_selection_screen.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/customer_provider.dart';
import 'package:taxiapp/screens/customers/add_edit_customer_screen.dart';
import 'package:taxiapp/screens/customers/customer_details_screen.dart';
import 'package:taxiapp/screens/invoices/all_pending_invoices_screen.dart';
import 'package:taxiapp/widgets/customer_card.dart';
import 'package:taxiapp/utils/theme.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:taxiapp/services/backup_service.dart';
import 'package:taxiapp/screens/settings/security_check_screen.dart';

/// Main screen showing list of customers with search
class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({super.key});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Schedule loading after the first frame to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCustomers();
    });
  }

  Future<void> _loadCustomers() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final customerProvider = Provider.of<CustomerProvider>(
      context,
      listen: false,
    );

    if (authProvider.userId != null) {
      await customerProvider.loadCustomers(authProvider.userId!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRestore() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore Data'),
        content: const Text(
          'This will overwrite existing data with the backup file. Are you sure you want to proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Proceed'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    if (!mounted) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.userId == null) return;

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final success = await BackupService().restoreData(
        authProvider.userId!,
        expectedType: 'invoice',
      );

      if (!mounted) return;
      Navigator.of(context).pop(); // Hide loading

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Data restored successfully! Please restart the app.',
            ),
          ),
        );
        // Reload data
        _loadCustomers();
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // Hide loading

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restore failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: AppTheme.primaryColor),
            SizedBox(width: 12),
            Text('About'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'machanTAXI',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'Version ${AppConstants.appVersion}',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            const Text('Developed by:'),
            const SizedBox(height: 4),
            const Text(
              'Intera',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 4),
            const Text('Contact: labs.intera@gmail.com'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => const HomeSelectionScreen(),
              ),
            );
          },
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'restore') {
                await _handleRestore();
              } else if (value == 'settings') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const SecurityCheckScreen(),
                  ),
                );
              } else if (value == 'about') {
                _showAboutDialog();
              }
            },
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings, color: Colors.black54),
                      SizedBox(width: 8),
                      Text('Settings'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'restore',
                  child: Row(
                    children: [
                      Icon(Icons.restore, color: Colors.black54),
                      SizedBox(width: 8),
                      Text('Restore Data'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'about',
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.black54),
                      SizedBox(width: 8),
                      Text('About'),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search customers...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          Provider.of<CustomerProvider>(
                            context,
                            listen: false,
                          ).clearSearch();
                        },
                      )
                    : null,
              ),
              onChanged: (value) {
                Provider.of<CustomerProvider>(
                  context,
                  listen: false,
                ).searchCustomers(value);
              },
            ),
          ),

          // Customer List
          Expanded(
            child: Consumer<CustomerProvider>(
              builder: (context, customerProvider, child) {
                if (customerProvider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (customerProvider.customers.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.people_outline,
                          size: 80,
                          color: AppTheme.textLight,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          customerProvider.searchQuery.isNotEmpty
                              ? 'No customers found'
                              : 'No customers yet',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          customerProvider.searchQuery.isNotEmpty
                              ? 'Try a different search'
                              : 'Tap the + button to add your first customer',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _loadCustomers,
                  child: ListView.builder(
                    itemCount: customerProvider.customers.length,
                    itemBuilder: (context, index) {
                      final customer = customerProvider.customers[index];
                      return CustomerCard(
                        customer: customer,
                        onTap: () {
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      CustomerDetailsScreen(customer: customer),
                                ),
                              )
                              .then((_) => _loadCustomers());
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // View All Pending Invoices Button
          FloatingActionButton.extended(
            heroTag: 'viewPendingInvoices',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const AllPendingInvoicesScreen(),
                ),
              );
            },
            icon: const Icon(Icons.pending_actions),
            label: const Text('Pending'),
            backgroundColor: Colors.orange,
          ),
          const SizedBox(height: 12),
          // Add Customer Button
          FloatingActionButton(
            heroTag: 'addCustomer',
            onPressed: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) => const AddEditCustomerScreen(),
                    ),
                  )
                  .then((_) => _loadCustomers());
            },
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
