import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/trip_provider.dart';
import 'package:taxiapp/providers/driver_provider.dart';
import 'package:taxiapp/screens/trips/add_edit_trip_screen.dart';
import 'package:taxiapp/widgets/trip_card.dart';

class AllTripsScreen extends StatefulWidget {
  const AllTripsScreen({super.key});

  @override
  State<AllTripsScreen> createState() => _AllTripsScreenState();
}

class _AllTripsScreenState extends State<AllTripsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final tripProvider = Provider.of<TripProvider>(context, listen: false);
    final driverProvider = Provider.of<DriverProvider>(context, listen: false);

    if (authProvider.userId != null) {
      await Future.wait([
        tripProvider.loadAllTrips(authProvider.userId!),
        driverProvider.loadDrivers(authProvider.userId!),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All Trip Status')),
      body: Column(
        children: [
          // Filter section
          _buildFilterChips(),

          // Trips list
          Expanded(
            child: Consumer<TripProvider>(
              builder: (context, tripProvider, child) {
                if (tripProvider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (tripProvider.trips.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.assignment_outlined,
                          size: 80,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No trips found',
                          style: TextStyle(fontSize: 18),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView.builder(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 16,
                      bottom: 100, // Extra padding for bottom nav/FAB
                    ),
                    itemCount: tripProvider.trips.length,
                    itemBuilder: (context, index) {
                      final trip = tripProvider.trips[index];
                      return TripCard(
                        trip: trip,
                        onTap: () {
                          // Find driver for this trip
                          final driverProvider = Provider.of<DriverProvider>(
                            context,
                            listen: false,
                          );
                          try {
                            final driver = driverProvider.drivers.firstWhere(
                              (d) => d.id == trip.driverId,
                            );

                            Navigator.of(context)
                                .push(
                                  MaterialPageRoute(
                                    builder: (context) => AddEditTripScreen(
                                      driver: driver,
                                      trip: trip,
                                    ),
                                  ),
                                )
                                .then((_) => _loadData());
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Driver not found for this trip'),
                              ),
                            );
                          }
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
    );
  }

  Widget _buildFilterChips() {
    return Consumer<TripProvider>(
      builder: (context, tripProvider, child) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              _filterChip(tripProvider, 'all', 'All'),
              const SizedBox(width: 8),
              _filterChip(tripProvider, 'pending', 'Pending'),
              const SizedBox(width: 8),
              _filterChip(tripProvider, 'pending', 'Ongoing'),
              const SizedBox(width: 8),
              _filterChip(tripProvider, 'done', 'Complete'),
              const SizedBox(width: 8),
              _filterChip(tripProvider, 'payment_received', 'Payment Received'),
              const SizedBox(width: 8),
              _filterChip(tripProvider, 'paid', 'Paid'),
            ],
          ),
        );
      },
    );
  }

  Widget _filterChip(TripProvider provider, String value, String label) {
    bool isSelected = provider.statusFilter == value;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          provider.filterByStatus(value);
        }
      },
    );
  }
}
