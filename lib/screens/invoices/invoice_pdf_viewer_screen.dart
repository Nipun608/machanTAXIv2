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
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/invoice_provider.dart';
import 'package:taxiapp/screens/payments/ipay_payment_screen.dart';
import 'package:taxiapp/screens/payments/marxpay_payment_screen.dart';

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
  Uint8List? _invoiceImage; // Store the rasterized image
  bool _isLoading = true;

  bool _isReceiptMode = false;

  late Invoice _invoice;

  @override
  void initState() {
    super.initState();
    _invoice = widget.invoice;
    // Default to receipt mode if paid, otherwise standard invoice
    _isReceiptMode = _invoice.status == 'paid';
    _initializeInvoice();
  }

  Future<void> _initializeInvoice() async {
    setState(() => _isLoading = true);

    try {
      // 1. Ensure payment link exists if pending (and not HNB)
      if (_invoice.status == 'pending' && _invoice.paymentGateway != 'HNB') {
        // This will reuse existing link or generate/save a new one
        final paymentLink = await Provider.of<InvoiceProvider>(
          context,
          listen: false,
        ).getOrGeneratePaymentLink(_invoice);

        // Update local invoice object with the link so PDF service can use it
        _invoice = _invoice.copyWith(paymentLink: paymentLink);
      }

      // 2. Generate PDF
      await _generatePdf();
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to initialize invoice: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _generatePdf() async {
    // isLoading handled by _initializeInvoice for first load
    // For subsequent calls (e.g. toggle receipt mode), set it true
    // But if we are called from _initializeInvoice, it's already true.
    // We can just set it here to be safe.
    // However, to avoid flickering if already true, we can check.
    // Simple approach: just set it.
    // Wait, if called from init, it is true.

    try {
      final bytes = await _pdfService.generateInvoicePdf(
        _invoice,
        isReceipt: _isReceiptMode,
      );

      // Rasterize the first page of the PDF to an image for smooth display
      Uint8List? imageBytes;
      await for (var page in Printing.raster(bytes, pages: [0], dpi: 72 * 3)) {
        // 3x scale for quality
        imageBytes = await page.toPng();
        break; // Only one page for invoice usually
      }

      if (mounted) {
        setState(() {
          _pdfBytes = bytes;
          _invoiceImage = imageBytes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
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
      final fileName = '${_invoice.customerName}_${_invoice.customerPhone}';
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
      final fileName = '${_invoice.customerName}_${_invoice.customerPhone}.pdf';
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
    // 1. Check if we already have a link (manual or cached)
    // If so, show the dialog to copy/open it regardless of gateway
    if (_invoice.paymentLink != null && _invoice.paymentLink!.isNotEmpty) {
      _showPaymentLinkDialog(_invoice.paymentLink!);
      return;
    }

    // 2. If no link, and it's iPay, create data URL or open WebView
    // (Old flow for iPay if no manual link was provided)
    if (_invoice.paymentGateway == 'IPay') {
      final result = await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => IPayPaymentScreen(invoice: _invoice),
        ),
      );

      if (result == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment completed! Please verify payment status.'),
            backgroundColor: Colors.green,
          ),
        );
      }
      return;
    }

    // 3. For other gateways (OnePay, HNB) or fallback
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
        _showPaymentLinkDialog(paymentUrl);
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

  void _showPaymentLinkDialog(String paymentUrl) {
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
              print(
                'DEBUG_LOG: OPEN_LINK_CLICKED - Gateway: "${widget.invoice.paymentGateway}"',
              );
              if (widget.invoice.paymentGateway == 'MarxPay') {
                print('DEBUG_LOG: STARTING_MARXPAY_FLOW');
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(context);

                navigator.pop(); // Close dialog first

                if (!mounted) return;

                final result = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => MarxPayPaymentScreen(
                      invoice: widget.invoice,
                      paymentUrl: paymentUrl,
                    ),
                  ),
                );

                if (result == true && mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Payment completed successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } else if (result == 'verify' && mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Payment attempt detected. Please verify success in your MarxPay portal or bank account.',
                      ),
                      backgroundColor: Colors.orange,
                      duration: Duration(seconds: 10),
                    ),
                  );
                } else if (result == false && mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Payment was cancelled or failed.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } else {
                final uri = Uri.parse(paymentUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                }
              }
            },
            child: const Text('Open Link'),
          ),
        ],
      ),
    );
  }

  Future<void> _printPdf() async {
    if (_pdfBytes == null) return;
    try {
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => _pdfBytes!,
        name: '${_invoice.customerName}_${_invoice.customerPhone}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to print PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sharePdf() async {
    if (_pdfBytes == null) return;
    try {
      await Printing.sharePdf(
        bytes: _pdfBytes!,
        filename: '${_invoice.customerName}_${_invoice.customerPhone}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to share PDF: $e'),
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Invoice ${_invoice.invoiceNumber}'),
            if (_invoice.status == 'paid')
              Text(
                _isReceiptMode
                    ? 'Viewing: Paid Receipt'
                    : 'Viewing: Original Invoice',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        actions: [
          if (_invoice.status == 'paid')
            IconButton(
              icon: Icon(
                _isReceiptMode ? Icons.receipt_long : Icons.description,
                color: _isReceiptMode ? AppTheme.successColor : null,
              ),
              tooltip: _isReceiptMode
                  ? 'Switch to Original Invoice'
                  : 'Switch to Paid Receipt',
              onPressed: () {
                setState(() {
                  _isReceiptMode = !_isReceiptMode;
                });
                _generatePdf();
              },
            ),
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print',
            onPressed: _printPdf,
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share',
            onPressed: _sharePdf,
          ),
          // Only show edit due date if not paid (or if we want to allow editing paid invoices, but usually not)
          if (_invoice.status != 'paid')
            IconButton(
              icon: const Icon(Icons.edit_calendar),
              tooltip: 'Edit Due Date',
              onPressed: _editDueDate,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _invoiceImage == null
          ? const Center(child: Text('Failed to load PDF'))
          : InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Center(
                child: Image.memory(_invoiceImage!, fit: BoxFit.contain),
              ),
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
                  // Pay with OnePay button removed as per requirements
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
