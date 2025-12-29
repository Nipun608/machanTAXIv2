import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:url_launcher/url_launcher.dart';

/// Service for generating and managing invoice PDFs
class PdfService {
  /// Generate invoice PDF
  Future<Uint8List> generateInvoicePdf(
    Invoice invoice, {
    bool isReceipt = false,
  }) async {
    final pdf = pw.Document();

    // Generate payment URL first (async operation)
    // Only needed if NOT a receipt and status is pending (or user just wants links)
    String paymentUrl = '';
    if (!isReceipt && invoice.paymentGateway != 'HNB') {
      try {
        if (invoice.paymentLink != null && invoice.paymentLink!.isNotEmpty) {
          paymentUrl = invoice.paymentLink!;
        } else {
          // Fallback if link is missing (shouldn't happen with new logic, but safe to keep)
          paymentUrl = await invoice.generatePaymentUrl();
        }
      } catch (e) {
        paymentUrl = 'Payment URL generation failed: $e';
      }
    }

    // Add page to PDF
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          _buildHeader(isReceipt: isReceipt),
          pw.SizedBox(height: 20),
          _buildCombinedInfo(invoice, isReceipt: isReceipt),
          pw.SizedBox(height: 30),
          _buildItemsTable(invoice),
          pw.SizedBox(height: 20),
          _buildTotalSection(invoice),
          pw.SizedBox(height: 20),
          _buildNoteSection(invoice),
          pw.SizedBox(height: 30),
          isReceipt
              ? _buildPaidStamp(invoice)
              : _buildPaymentInfo(invoice, paymentUrl),
          _buildTermsAndConditions(invoice),
        ],
        footer: (context) => _buildFooter(context),
      ),
    );

    return pdf.save();
  }

  /// Build Paid Stamp
  pw.Widget _buildPaidStamp(Invoice invoice) {
    return pw.Container(
      width: double.infinity,
      alignment: pw.Alignment.center,
      padding: const pw.EdgeInsets.all(20),
      margin: const pw.EdgeInsets.symmetric(vertical: 20),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.green, width: 2),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            'PAID',
            style: pw.TextStyle(
              fontSize: 40,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green,
            ),
          ),
          pw.SizedBox(height: 6),
          if (invoice.status == 'paid')
            pw.Text(
              'Thank you for your business!',
              style: pw.TextStyle(
                fontSize: 12,
                color: PdfColors.green,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  /// Build Note Section
  pw.Widget _buildNoteSection(Invoice invoice) {
    if (invoice.note == null || invoice.note!.isEmpty) {
      return pw.Container();
    }

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F3F4F6'),
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColor.fromHex('#E5E7EB')),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'NOTE:',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#6B7280'),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            invoice.note!,
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.black),
          ),
        ],
      ),
    );
  }

  /// Build PDF header with company info
  pw.Widget _buildHeader({bool isReceipt = false}) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColor.fromHex('#1E3A8A'), width: 2),
        ),
      ),
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                AppConstants.companyName,
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#1E3A8A'),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                AppConstants.companyAddress,
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                AppConstants.companyPhone,
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                AppConstants.companyEmail,
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                AppConstants.companyWebsite,
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
          pw.Text(
            isReceipt ? 'RECEIPT' : 'INVOICE',
            style: pw.TextStyle(
              fontSize: 32,
              fontWeight: pw.FontWeight.bold,
              color: isReceipt ? PdfColors.green : PdfColor.fromHex('#1E3A8A'),
            ),
          ),
        ],
      ),
    );
  }

  /// Build combined customer and invoice info section
  pw.Widget _buildCombinedInfo(Invoice invoice, {bool isReceipt = false}) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // LEFT: Bill To
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'BILL TO',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#6B7280'),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                invoice.customerName,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (invoice.billingAddress != null &&
                  invoice.billingAddress!.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  invoice.billingAddress!,
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
              pw.SizedBox(height: 4),
              pw.Text(
                invoice.customerEmail,
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        // RIGHT: Invoice Details
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.only(left: 20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  isReceipt ? 'RECEIPT DETAILS' : 'INVOICE DETAILS',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#6B7280'),
                  ),
                ),
                pw.SizedBox(height: 8),
                _buildInfoRow('Invoice Number:', invoice.invoiceNumber),
                pw.SizedBox(height: 4),
                _buildInfoRow('Invoice Date:', invoice.formattedDate),
                if (invoice.formattedDueDate != null && !isReceipt) ...[
                  pw.SizedBox(height: 4),
                  _buildInfoRow('Due Date:', invoice.formattedDueDate!),
                ],
                if (isReceipt) ...[
                  pw.SizedBox(height: 4),
                  _buildInfoRow('Payment Method:', invoice.paymentGateway),
                  pw.SizedBox(height: 4),
                  _buildInfoRow(
                    'Status:',
                    'PAID',
                  ), // Explicitly show status on receipt
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Build items table
  /// Build items table (without Quantity and Unit Price)
  pw.Widget _buildItemsTable(Invoice invoice) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColor.fromHex('#E5E7EB')),
      children: [
        // Header row
        pw.TableRow(
          decoration: pw.BoxDecoration(color: PdfColor.fromHex('#1E3A8A')),
          children: [
            _buildTableCell('Description', isHeader: true),
            _buildTableCell('Price', isHeader: true),
          ],
        ),
        // Item rows
        ...invoice.items.map((item) {
          final symbol = AppConstants.currencySymbols[invoice.currency] ?? '';
          return pw.TableRow(
            children: [
              _buildTableCell(item.description),
              _buildTableCell(
                '$symbol${item.total.toStringAsFixed(2)}',
                align: pw.TextAlign.right,
              ),
            ],
          );
        }),
      ],
    );
  }

  /// Build total section
  pw.Widget _buildTotalSection(Invoice invoice) {
    final symbol = AppConstants.currencySymbols[invoice.currency] ?? '';

    return pw.Container(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        // Removed fixed width: 200 to allow expansion
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#1E3A8A'),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        padding: const pw.EdgeInsets.all(12),
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min, // shrink to fit children
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'TOTAL (${invoice.currency}):',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
            pw.SizedBox(width: 16), // Add some spacing
            pw.Text(
              '$symbol${invoice.subtotal.toStringAsFixed(2)}',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build payment information section
  pw.Widget _buildPaymentInfo(Invoice invoice, String paymentUrl) {
    if (invoice.paymentGateway == 'HNB') {
      return pw.Container(
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#F0F9FF'), // Very light blue
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: PdfColor.fromHex('#BAE6FD')),
        ),
        child: pw.Center(
          child: pw.Text(
            'Please check your WhatsApp message for a secure online payment link.',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1E3A8A'),
            ),
            textAlign: pw.TextAlign.center,
          ),
        ),
      );
    }

    // Check if it's a valid URL (http/https, file, or data URL)
    final isValidUrl =
        paymentUrl.startsWith('http') ||
        paymentUrl.startsWith('file://') ||
        paymentUrl.startsWith('data:');

    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F0F9FF'), // Very light blue
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColor.fromHex('#BAE6FD')),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            'PAYMENT METHOD',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1E3A8A'),
              letterSpacing: 1.5,
            ),
          ),
          pw.SizedBox(height: 12),

          // Centered Action Button
          pw.Center(
            child: isValidUrl
                ? pw.UrlLink(
                    destination: paymentUrl,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 12,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('#10B981'), // Green for action
                        borderRadius: pw.BorderRadius.circular(
                          4,
                        ), // Standard button radius
                        boxShadow: const [
                          pw.BoxShadow(
                            color: PdfColors.grey300,
                            blurRadius: 4,
                            offset: PdfPoint(0, 2),
                          ),
                        ],
                      ),
                      child: pw.Text(
                        'PAY SECURELY ONLINE',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  )
                : pw.Text(
                    paymentUrl, // Show error if not a valid URL
                    style: const pw.TextStyle(
                      color: PdfColors.red,
                      fontSize: 10,
                    ),
                  ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Click button above to pay via ${invoice.paymentGateway}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
          ),
          pw.SizedBox(height: 4),
          // Show clickable link only for http URLs, hide data URLs (too long)
          if (paymentUrl.startsWith('http'))
            pw.UrlLink(
              destination: paymentUrl,
              child: pw.Text(
                paymentUrl,
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.blue,
                  decoration: pw.TextDecoration.underline,
                ),
              ),
            )
          else if (paymentUrl.startsWith('data:'))
            pw.Text(
              'Payment link is embedded in the button above',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
            )
          else
            pw.Text(
              paymentUrl,
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.blue),
            ),
        ],
      ),
    );
  }

  /// Build footer
  pw.Widget _buildFooter(pw.Context context) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 20),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            'This is a system-generated invoice. No signature or stamp required.',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(
              fontSize: 10,
              color: PdfColor.fromHex('#6B7280'),
            ),
          ),
        ],
      ),
    );
  }

  /// Helper method to build table cells
  pw.Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 11 : 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColors.black,
        ),
        textAlign: align,
      ),
    );
  }

  /// Helper method to build info rows
  pw.Widget _buildInfoRow(String label, String value) {
    return pw.Row(
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(width: 8),
        pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
      ],
    );
  }

  /// Save PDF to device storage
  Future<String> savePdfToDevice(Uint8List pdfBytes, String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$fileName.pdf');
      await file.writeAsBytes(pdfBytes);
      return file.path;
    } catch (e) {
      throw Exception('Failed to save PDF: $e');
    }
  }

  /// Print or share PDF
  Future<void> printPdf(Uint8List pdfBytes, String title) async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: title,
    );
  }

  /// Share PDF
  Future<void> sharePdf(Uint8List pdfBytes, String fileName) async {
    await Printing.sharePdf(bytes: pdfBytes, filename: '$fileName.pdf');
  }

  /// Send PDF via email
  Future<void> sendPdfViaEmail({
    required String recipientEmail,
    required String subject,
    required String body,
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    try {
      // Save PDF temporarily
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$fileName.pdf');
      await file.writeAsBytes(pdfBytes);

      // Create mailto URL with attachment
      final Uri emailUri = Uri(
        scheme: 'mailto',
        path: recipientEmail,
        query: _encodeQueryParameters({
          'subject': subject,
          'body': body,
          'attachment': file.path,
        }),
      );

      if (await canLaunchUrl(emailUri)) {
        await launchUrl(emailUri);
      } else {
        throw Exception('Could not launch email client');
      }
    } catch (e) {
      throw Exception('Failed to send email: $e');
    }
  }

  /// Build Terms & Conditions and other details
  pw.Widget _buildTermsAndConditions(Invoice invoice) {
    // Style for section headers
    final headerStyle = pw.TextStyle(
      fontSize: 10,
      fontWeight: pw.FontWeight.bold,
      color: PdfColor.fromHex('#1E3A8A'),
    );

    // Style for body text
    final bodyStyle = const pw.TextStyle(fontSize: 8, color: PdfColors.grey700);

    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 20),
      padding: const pw.EdgeInsets.symmetric(horizontal: 0, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColor.fromHex('#E5E7EB')),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Terms & Conditions',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1E3A8A'),
            ),
          ),
          pw.SizedBox(height: 10),

          // Payment
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 100,
                child: pw.Text('Payment:', style: headerStyle),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Manual bullet for alignment
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          margin: const pw.EdgeInsets.only(top: 4, right: 8),
                          width: 4,
                          height: 4,
                          decoration: const pw.BoxDecoration(
                            color: PdfColors.black,
                            shape: pw.BoxShape.circle,
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            'Payment to the driver in cash at the end of the trip',
                            style: bodyStyle,
                          ),
                        ),
                      ],
                    ),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          margin: const pw.EdgeInsets.only(top: 4, right: 8),
                          width: 4,
                          height: 4,
                          decoration: const pw.BoxDecoration(
                            color: PdfColors.black,
                            shape: pw.BoxShape.circle,
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            'We accept secure online card payments.',
                            style: bodyStyle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),

          // Cancellation & Refund
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 100,
                child: pw.Text('Cancellation & Refund:', style: headerStyle),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Text(
                          '48 hours before the trip',
                          style: bodyStyle.copyWith(
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(' -> Full refund.', style: bodyStyle),
                      ],
                    ),
                    pw.Row(
                      children: [
                        pw.Text(
                          '24-48 hours before the trip',
                          style: bodyStyle.copyWith(
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(' -> 50% refund.', style: bodyStyle),
                      ],
                    ),
                    pw.Row(
                      children: [
                        pw.Text(
                          'less than 24 hours before the trip',
                          style: bodyStyle.copyWith(
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(' -> No refund.', style: bodyStyle),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),

          // Liability
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 100,
                child: pw.Text('Liability:', style: headerStyle),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'machanTAXI is not responsible for delays due to flight issues, traffic, or weather conditions, and not liable for any injuries, damages, or losses caused by road accidents.',
                      style: bodyStyle,
                    ),
                    pw.Text(
                      'Clients are responsible for their personal belongings.',
                      style: bodyStyle,
                    ),
                    pw.UrlLink(
                      child: pw.Text(
                        'For full details, see Terms & Conditions',
                        style: bodyStyle.copyWith(
                          color: PdfColors.blue,
                          decoration: pw.TextDecoration.underline,
                        ),
                      ),
                      destination: 'https://www.machantaxi.com/tos.html',
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),

          // Booking Confirmation
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F3F4F6'),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              children: [
                pw.Text('Booking Confirmation: ', style: headerStyle),
                pw.Expanded(
                  child: pw.Text(
                    'By confirming this booking, the client agrees to all Terms & Conditions of machanTAXI.',
                    style: bodyStyle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Encode query parameters for mailto
  String _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map(
          (e) =>
              '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
        )
        .join('&');
  }
}
