import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/driver_provider.dart';
import 'package:taxiapp/providers/trip_provider.dart';
import 'package:taxiapp/screens/drivers/add_edit_driver_screen.dart';
import 'package:taxiapp/screens/drivers/driver_details_screen.dart';
import 'package:taxiapp/screens/home/home_selection_screen.dart';
import 'package:taxiapp/screens/settings/security_check_screen.dart';
import 'package:taxiapp/services/backup_service.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:taxiapp/widgets/driver_card.dart';
import 'package:taxiapp/utils/theme.dart';
import 'package:taxiapp/screens/common/send_any_message_screen.dart';

import 'package:taxiapp/screens/trips/all_trips_screen.dart';

/// Main screen showing list of drivers with search
class DriverListScreen extends StatefulWidget {
  const DriverListScreen({super.key});

  @override
  State<DriverListScreen> createState() => _DriverListScreenState();
}

class _DriverListScreenState extends State<DriverListScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Schedule loading after the first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDrivers();
    });
  }

  Future<void> _loadDrivers() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final driverProvider = Provider.of<DriverProvider>(context, listen: false);

    if (authProvider.userId != null) {
      await driverProvider.loadDrivers(authProvider.userId!);
      // Also load all trips to enable searching drivers by passenger contact
      await Provider.of<TripProvider>(context, listen: false)
          .loadAllTrips(authProvider.userId!);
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
        expectedType: 'driver',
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
        _loadDrivers();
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
        title: const Text('Drivers'),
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
                hintText: 'Search drivers...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          Provider.of<DriverProvider>(
                            context,
                            listen: false,
                          ).clearSearch();
                        },
                      )
                    : null,
              ),
              onChanged: (value) {
                final allTrips = Provider.of<TripProvider>(context, listen: false).trips;
                Provider.of<DriverProvider>(
                  context,
                  listen: false,
                ).searchDrivers(value, allTrips: allTrips);
              },
            ),
          ),

          // Driver List
          Expanded(
            child: Consumer<DriverProvider>(
              builder: (context, driverProvider, child) {
                if (driverProvider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (driverProvider.drivers.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.local_taxi,
                          size: 80,
                          color: AppTheme.textLight,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          driverProvider.searchQuery.isNotEmpty
                              ? 'No drivers found'
                              : 'No drivers yet',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          driverProvider.searchQuery.isNotEmpty
                              ? 'Try a different search'
                              : 'Tap the + button to add your first driver',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _loadDrivers,
                  child: ListView.builder(
                    itemCount: driverProvider.drivers.length,
                    itemBuilder: (context, index) {
                      final driver = driverProvider.drivers[index];
                      return DriverCard(
                        driver: driver,
                        onTap: () {
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      DriverDetailsScreen(driver: driver),
                                ),
                              )
                              .then((_) => _loadDrivers());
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
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'tripStatus',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const AllTripsScreen()),
              );
            },
            backgroundColor: Colors.amber,
            child: const Icon(Icons.assignment, color: Colors.black),
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            heroTag: 'sendMessage',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const SendAnyMessageScreen(),
                ),
              );
            },
            backgroundColor: AppTheme.primaryColor,
            child: const Icon(Icons.message, color: Colors.white),
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            heroTag: 'addDriver',
            onPressed: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) => const AddEditDriverScreen(),
                    ),
                  )
                  .then((_) => _loadDrivers());
            },
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
