import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/driver_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/driver_provider.dart';
import 'package:taxiapp/providers/trip_provider.dart';
import 'package:taxiapp/screens/drivers/add_edit_driver_screen.dart';
import 'package:taxiapp/screens/trips/add_edit_trip_screen.dart';
import 'package:taxiapp/widgets/trip_card.dart';
import 'package:taxiapp/utils/theme.dart';
import 'package:taxiapp/services/driver_pdf_service.dart';

/// Screen showing driver details and their trips
class DriverDetailsScreen extends StatefulWidget {
  final Driver driver;

  const DriverDetailsScreen({super.key, required this.driver});

  @override
  State<DriverDetailsScreen> createState() => _DriverDetailsScreenState();
}

class _DriverDetailsScreenState extends State<DriverDetailsScreen> {
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTrips();
    });
  }

  Future<void> _loadTrips() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final tripProvider = Provider.of<TripProvider>(context, listen: false);

    if (authProvider.userId != null) {
      await tripProvider.loadTripsForDriver(
        widget.driver.id,
        authProvider.userId!,
      );
    }
  }

  Future<void> _exportPdf() async {
    try {
      final pdfService = DriverPdfService(); // You might need to import this
      final pdfBytes = await pdfService.generateDriverProfilePdf(widget.driver);

      // Share or Save? Let's use share as it's more flexible on mobile/desktop
      // But we can also save. Let's do share for now as per "add a option to save... showing pdf" usually implies view/share.
      // Actually Printing.sharePdf is good.
      await pdfService.sharePdf(
        pdfBytes,
        'Driver_${widget.driver.name.replaceAll(' ', '_')}',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error generating PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _deleteDriver() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Driver'),
        content: const Text(
          'Are you sure you want to delete this driver? This will also delete all associated trips.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final driverProvider = Provider.of<DriverProvider>(
        context,
        listen: false,
      );

      if (authProvider.userId != null) {
        await driverProvider.deleteDriver(
          widget.driver.id,
          authProvider.userId!,
        );

        if (!mounted) return;
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Driver deleted'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showPhotoDialog(String? photoUrl, String title) {
    if (photoUrl == null) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.network(
                  photoUrl,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Failed to load image'),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
            onPressed: _exportPdf,
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) =>
                          AddEditDriverScreen(driver: widget.driver),
                    ),
                  )
                  .then((_) => setState(() {}));
            },
          ),
          IconButton(icon: const Icon(Icons.delete), onPressed: _deleteDriver),
        ],
      ),
      body: Column(
        children: [
          // Driver Info Card
          Card(
            margin: const EdgeInsets.all(16),
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name and Photo
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => _showPhotoDialog(
                          widget.driver.driverSelfieUrl,
                          'Driver Photo',
                        ),
                        child: CircleAvatar(
                          radius: 40,
                          backgroundImage: widget.driver.driverSelfieUrl != null
                              ? NetworkImage(widget.driver.driverSelfieUrl!)
                              : null,
                          backgroundColor: AppTheme.primaryColor.withOpacity(
                            0.1,
                          ),
                          child: widget.driver.driverSelfieUrl == null
                              ? Text(
                                  widget.driver.initials,
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.driver.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ID: ${widget.driver.idNumber}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 4),
                            InkWell(
                              onLongPress: () {
                                Clipboard.setData(
                                  ClipboardData(text: widget.driver.contact),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Copied ${widget.driver.contact} to clipboard',
                                    ),
                                  ),
                                );
                              },
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.phone,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    widget.driver.contact,
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  // Address
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(widget.driver.address)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Photos
                  const Text(
                    'Documents & Vehicle',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildPhotoThumbnail(
                          'License Front',
                          widget.driver.licenseFrontUrl,
                        ),
                        const SizedBox(width: 8),
                        _buildPhotoThumbnail(
                          'License Back',
                          widget.driver.licenseBackUrl,
                        ),
                        const SizedBox(width: 8),
                        _buildPhotoThumbnail(
                          'Vehicle Front',
                          widget.driver.vehicleFrontUrl,
                        ),
                        const SizedBox(width: 8),
                        _buildPhotoThumbnail(
                          'Vehicle Back',
                          widget.driver.vehicleBackUrl,
                        ),
                        const SizedBox(width: 8),
                        _buildPhotoThumbnail(
                          'Vehicle Side',
                          widget.driver.vehicleSideUrl,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Status Filter
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text(
                  'Status:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: _statusFilter == 'all',
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _statusFilter = 'all');
                              Provider.of<TripProvider>(
                                context,
                                listen: false,
                              ).filterByStatus('all');
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Ongoing'),
                          selected: _statusFilter == 'pending',
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _statusFilter = 'pending');
                              Provider.of<TripProvider>(
                                context,
                                listen: false,
                              ).filterByStatus('pending');
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Complete'),
                          selected: _statusFilter == 'done',
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _statusFilter = 'done');
                              Provider.of<TripProvider>(
                                context,
                                listen: false,
                              ).filterByStatus('done');
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Payment Received'),
                          selected: _statusFilter == 'payment_received',
                          onSelected: (selected) {
                            if (selected) {
                              setState(
                                () => _statusFilter = 'payment_received',
                              );
                              Provider.of<TripProvider>(
                                context,
                                listen: false,
                              ).filterByStatus('payment_received');
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Paid'),
                          selected: _statusFilter == 'paid',
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _statusFilter = 'paid');
                              Provider.of<TripProvider>(
                                context,
                                listen: false,
                              ).filterByStatus('paid');
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Trips List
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
                  onRefresh: _loadTrips,
                  child: ListView.builder(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 16,
                      bottom: 80, // Added padding to avoid FAB/Nav overlap
                    ),
                    itemCount: tripProvider.trips.length,
                    itemBuilder: (context, index) {
                      final trip = tripProvider.trips[index];
                      return TripCard(
                        trip: trip,
                        onTap: () {
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) => AddEditTripScreen(
                                    driver: widget.driver,
                                    trip: trip,
                                  ),
                                ),
                              )
                              .then((_) => _loadTrips());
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
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addTrip',
        onPressed: () {
          Navigator.of(context)
              .push(
                MaterialPageRoute(
                  builder: (context) =>
                      AddEditTripScreen(driver: widget.driver),
                ),
              )
              .then((_) => _loadTrips());
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Trip'),
      ),
    );
  }

  Widget _buildPhotoThumbnail(String label, String? photoUrl) {
    return GestureDetector(
      onTap: () => _showPhotoDialog(photoUrl, label),
      child: Column(
        children: [
          Container(
            height: 60,
            width: 80, // Fixed width
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(8),
            ),
            child: photoUrl != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(photoUrl, fit: BoxFit.cover),
                  )
                : const Icon(Icons.image, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
