import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/invoice_provider.dart';
import 'package:taxiapp/screens/invoices/invoice_pdf_viewer_screen.dart';
import 'package:taxiapp/utils/theme.dart';

/// Screen showing all pending invoices across all customers
class AllPendingInvoicesScreen extends StatefulWidget {
  const AllPendingInvoicesScreen({super.key});

  @override
  State<AllPendingInvoicesScreen> createState() =>
      _AllPendingInvoicesScreenState();
}

class _AllPendingInvoicesScreenState extends State<AllPendingInvoicesScreen> {
  @override
  void initState() {
    super.initState();
    // Load invoices immediately to ensure data is available on first navigation
    Future.microtask(() => _loadInvoices());
  }

  Future<void> _loadInvoices() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final invoiceProvider = Provider.of<InvoiceProvider>(
      context,
      listen: false,
    );

    if (authProvider.userId != null) {
      await invoiceProvider.loadAllUserInvoices(authProvider.userId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All Pending Invoices')),
      body: Consumer<InvoiceProvider>(
        builder: (context, invoiceProvider, child) {
          if (invoiceProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          // Filter and sort pending invoices
          final pendingInvoices =
              invoiceProvider.invoices
                  .where((inv) => inv.status != 'paid')
                  .toList()
                ..sort((a, b) {
                  // Handle null due dates - put them at the end
                  if (a.dueDate == null && b.dueDate == null) return 0;
                  if (a.dueDate == null) return 1;
                  if (b.dueDate == null) return -1;
                  // Sort by closest date first
                  return a.dueDate!.compareTo(b.dueDate!);
                });

          if (pendingInvoices.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 80,
                    color: AppTheme.successColor.withOpacity(0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Pending Invoices',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All invoices are paid!',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            );
          }

          return SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadInvoices,
              child: ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: pendingInvoices.length,
                itemBuilder: (context, index) {
                  final invoice = pendingInvoices[index];
                  return _buildInvoiceCard(invoice);
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInvoiceCard(Invoice invoice) {
    final isOverdue = invoice.isOverdue;
    final hasDateToday =
        invoice.dueDate != null &&
        invoice.dueDate!.year == DateTime.now().year &&
        invoice.dueDate!.month == DateTime.now().month &&
        invoice.dueDate!.day == DateTime.now().day;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isOverdue
              ? AppTheme.errorColor
              : hasDateToday
              ? Colors.orange
              : AppTheme.primaryColor.withOpacity(0.3),
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => InvoicePdfViewerScreen(invoice: invoice),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isOverdue
                  ? [
                      AppTheme.errorColor.withOpacity(0.1),
                      AppTheme.errorColor.withOpacity(0.05),
                    ]
                  : hasDateToday
                  ? [
                      Colors.orange.withOpacity(0.15),
                      Colors.orange.withOpacity(0.05),
                    ]
                  : [AppTheme.primaryLight.withOpacity(0.15), Colors.white],
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Customer Name
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Customer',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          invoice.customerName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor,
                                fontSize: 16,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  // Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isOverdue
                          ? AppTheme.errorColor
                          : hasDateToday
                          ? Colors.orange
                          : AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (isOverdue
                                      ? AppTheme.errorColor
                                      : hasDateToday
                                      ? Colors.orange
                                      : AppTheme.primaryColor)
                                  .withOpacity(0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      isOverdue
                          ? 'OVERDUE'
                          : hasDateToday
                          ? 'DUE TODAY'
                          : 'PENDING',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Invoice Details Row
              Row(
                children: [
                  // Invoice Number
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice Number',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          invoice.invoiceNumber,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.accentColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Due Date
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Due Date',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          invoice.formattedDueDate ?? 'No due date',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isOverdue
                                ? AppTheme.errorColor
                                : hasDateToday
                                ? Colors.orange[700]
                                : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Amount Row
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.accentColor.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Amount',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    Text(
                      invoice.formattedSubtotal,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Mark as Paid Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Mark as Paid'),
                        content: const Text(
                          'Are you sure you want to mark this invoice as paid?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text('Confirm'),
                          ),
                        ],
                      ),
                    );

                    if (confirmed == true) {
                      final success = await Provider.of<InvoiceProvider>(
                        context,
                        listen: false,
                      ).markAsPaid(invoice);

                      if (mounted && success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Invoice marked as paid'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Mark as Paid'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
