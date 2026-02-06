import 'package:flutter/material.dart';
import 'package:taxiapp/models/trip_model.dart';

/// Reusable trip card widget
class TripCard extends StatelessWidget {
  final Trip trip;
  final VoidCallback onTap;

  const TripCard({super.key, required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with status badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      trip.tripDetails,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusBadge(trip.status, trip.paymentType),
                ],
              ),
              const SizedBox(height: 12),

              // Price Information
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildPriceInfo(
                    'Total',
                    trip.formattedFullPrice,
                    Colors.blue,
                  ),
                  _buildPriceInfo(
                    'Service Fee',
                    trip.formattedCommission,
                    Colors.orange,
                  ),
                  _buildPriceInfo(
                    'Driver Amount',
                    trip.formattedDriverPrice,
                    Colors.green,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Driver Details (if available)
              if (trip.driverName.isNotEmpty) ...[
                Row(
                  children: [
                    const Icon(Icons.person, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        trip.driverName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[800],
                        ),
                      ),
                    ),
                    if (trip.driverPhone != null &&
                        trip.driverPhone!.isNotEmpty) ...[
                      const Icon(Icons.phone, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        trip.driverPhone!,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[800],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // Payment Type and Date
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        trip.paymentType == 'online'
                            ? Icons.credit_card
                            : Icons.money,
                        size: 16,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        trip.paymentType == 'online' ? 'Online' : 'Cash',
                        style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                  Text(
                    trip.formattedDate,
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status, String paymentType) {
    String label;
    Color color;
    Color bgColor;

    switch (status) {
      case 'pending':
        label = 'Pending';
        color = Colors.orange[700]!;
        bgColor = Colors.orange.withOpacity(0.1);
        break;
      case 'done':
        label = 'Complete';
        color = Colors.blue[700]!;
        bgColor = Colors.blue.withOpacity(0.1);
        break;
      case 'payment_received':
        // Differentiate label based on payment type
        label = paymentType == 'online' ? 'Paid' : 'Payment Received';
        color = Colors.green[700]!;
        bgColor = Colors.green.withOpacity(0.1);
        break;
      default:
        label = status;
        color = Colors.grey[700]!;
        bgColor = Colors.grey.withOpacity(0.1);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildPriceInfo(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
