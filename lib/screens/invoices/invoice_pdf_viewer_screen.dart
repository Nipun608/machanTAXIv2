import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/services/email_service.dart';
import 'package:taxiapp/services/pdf_service.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:taxiapp/utils/theme.dart';
import 'package:taxiapp/services/invoice_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Screen to view and interact with invoice PDF
class InvoicePdfViewerScreen extends StatefulWidget {
  final Invoice invoice;

  const InvoicePdfViewerScreen({super.key, required this.invoice});

  @override
  State<InvoicePdfViewerScreen> createState() => _InvoicePdfViewerScreenState();
}

class _InvoicePdfViewerScreenState extends State<InvoicePdfViewerScreen> {
  final PdfService _pdfService = PdfService();
  Uint8List? _pdfBytes;
  bool _isLoading = true;

  late Invoice _invoice;

  @override
  void initState() {
    super.initState();
    _invoice = widget.invoice;
    _generatePdf();
  }

  Future<void> _generatePdf() async {
    setState(() => _isLoading = true);

    try {
      final bytes = await _pdfService.generateInvoicePdf(_invoice);
      setState(() {
        _pdfBytes = bytes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Edit Due Date Logic
  Future<void> _editDueDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _invoice.dueDate ?? DateTime.now(),
      firstDate: _invoice.date, // Cannot be before invoice date
      lastDate: DateTime(2100),
    );

    if (picked != null && picked != _invoice.dueDate) {
      if (!mounted) return;
      setState(() => _isLoading = true);

      try {
        final updatedInvoice = _invoice.copyWith(dueDate: picked);
        await InvoiceService().updateInvoice(updatedInvoice);

        if (!mounted) return;

        setState(() {
          _invoice = updatedInvoice;
        });

        await _generatePdf(); // This sets isLoading = false in its logic

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Due date updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update due date: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Re-writing the replacement content for the block including initState and _generatePdf and _saveInvoice and _sendEmail
  // This is a large block.

  Future<void> _saveInvoice() async {
    if (_pdfBytes == null) return;

    try {
      final fileName = 'Invoice_${_invoice.invoiceNumber}';
      final path = await _pdfService.savePdfToDevice(_pdfBytes!, fileName);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Invoice saved to: $path'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save invoice: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sendEmail() async {
    if (_pdfBytes == null) return;

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // 1. Generate Payment URL
      final paymentUrl = await _invoice.generatePaymentUrl();

      // 2. Save PDF to temporary file
      final fileName = 'Invoice_${_invoice.invoiceNumber}.pdf';
      final path = await _pdfService.savePdfToDevice(
        _pdfBytes!,
        fileName.replaceAll('.pdf', ''),
      );
      final pdfFile = File(path);

      // 3. Send Email using EmailService
      await EmailService.sendInvoiceEmail(
        recipientEmail: _invoice.customerEmail,
        subject:
            'Invoice ${_invoice.invoiceNumber} from ${AppConstants.companyName}',
        paymentUrl: paymentUrl,
        invoice: _invoice,
        pdfFile: pdfFile,
      );

      // Close loading
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email sent successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      // Close loading
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send email: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _copyPaymentLink() async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final paymentUrl = await _invoice.generatePaymentUrl();

      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      // Show payment URL dialog
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Payment Link'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Payment link:'),
                const SizedBox(height: 8),
                SelectableText(
                  paymentUrl,
                  style: const TextStyle(fontSize: 12, color: Colors.blue),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final uri = Uri.parse(paymentUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
                child: const Text('Open Link'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      // Show error
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate payment link: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Invoice ${_invoice.invoiceNumber}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_calendar),
            tooltip: 'Edit Due Date',
            onPressed: _editDueDate,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _pdfBytes == null
          ? const Center(child: Text('Failed to load PDF'))
          : PdfPreview(
              build: (format) => _pdfBytes!,
              canChangePageFormat: false,
              canDebug: false,
              canChangeOrientation: false,
            ),
      bottomNavigationBar: _pdfBytes != null
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pay with OnePay button (prominent)
                  ElevatedButton.icon(
                    onPressed: () async {
                      // Show loading
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (context) =>
                            const Center(child: CircularProgressIndicator()),
                      );

                      try {
                        final paymentUrl = await _invoice.generatePaymentUrl();

                        // Close loading
                        if (mounted) Navigator.of(context).pop();

                        // Launch payment URL
                        final uri = Uri.parse(paymentUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.platformDefault,
                          );
                        } else {
                          throw Exception('Could not launch payment URL');
                        }
                      } catch (e) {
                        // Close loading
                        if (mounted) Navigator.of(context).pop();

                        // Show error
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to open payment: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.payment, size: 24),
                    label: const Text(
                      'PAY WITH ONEPAY',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(56),
                      elevation: 4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _saveInvoice,
                          icon: const Icon(Icons.save),
                          label: const Text('Save Invoice'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _sendEmail,
                          icon: const Icon(Icons.email),
                          label: const Text('Send Email'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _copyPaymentLink,
                    icon: const Icon(Icons.link),
                    label: const Text('Copy Payment Link'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}
