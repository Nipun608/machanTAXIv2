import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:taxiapp/models/driver_model.dart';
import 'package:http/http.dart' as http;

/// Service for generating Driver Profile PDFs
class DriverPdfService {
  /// Generate driver profile PDF
  Future<Uint8List> generateDriverProfilePdf(Driver driver) async {
    final pdf = pw.Document();

    // Load Unicode-compatible font with fallback
    pw.Font font;
    pw.Font boldFont;

    try {
      font = await PdfGoogleFonts.notoSansRegular();
      boldFont = await PdfGoogleFonts.notoSansBold();
    } catch (e) {
      print('Error loading Google Fonts: $e');
      // Fallback to standard fonts (might not support Unicode)
      font = pw.Font.courier();
      boldFont = pw.Font.courierBold();
    }

    // Load images asynchronously
    final profileImage = await _resolveImage(driver.driverSelfieUrl);
    final licenseFront = await _resolveImage(driver.licenseFrontUrl);
    final licenseBack = await _resolveImage(driver.licenseBackUrl);
    final vehicleFront = await _resolveImage(driver.vehicleFrontUrl);
    final vehicleBack = await _resolveImage(driver.vehicleBackUrl);
    final vehicleSide = await _resolveImage(driver.vehicleSideUrl);

    // Load logo from assets
    pw.ImageProvider? logoImage;
    try {
      logoImage = await imageFromAssetBundle('assets/icon/pdf_logo.png');
    } catch (e) {
      print('Error loading logo from assets: $e');
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (context) => [
          _buildHeader(driver, logoImage),
          pw.SizedBox(height: 20),
          _buildInfoSection(driver),
          pw.SizedBox(height: 20),
          _buildPhotoSection('Profile Photo', profileImage, height: 150),
          pw.SizedBox(height: 20),
          pw.Text(
            'License Documents',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildPhotoSection('License Front', licenseFront, width: 200),
              _buildPhotoSection('License Back', licenseBack, width: 200),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Vehicle Photos',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildPhotoSection('Vehicle Front', vehicleFront, width: 150),
              _buildPhotoSection('Vehicle Back', vehicleBack, width: 150),
              _buildPhotoSection('Vehicle Side', vehicleSide, width: 150),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// Helper to resolve network image to memory image
  Future<pw.ImageProvider?> _resolveImage(String? url) async {
    if (url == null || url.isEmpty) return null;
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return pw.MemoryImage(response.bodyBytes);
      }
    } catch (e) {
      // In case of error, just return null so it doesn't break the PDF
      print('Error loading image $url: $e');
    }
    return null;
  }

  pw.Widget _buildHeader(Driver driver, pw.ImageProvider? logoImage) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      // decoration: const pw.BoxDecoration(
      //   border: pw.Border(bottom: pw.BorderSide(color: PdfColors.blue900, width: 2)),
      // ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'DRIVER PROFILE',
                style: pw.TextStyle(
                  fontSize: 28,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue900,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'machanTAXI Service - Official Document',
                style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Contact Support: 0726059000',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue700,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'Email: machantaxisrilanka@gmail.com',
                style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
              ),
            ],
          ),
          // App Logo
          pw.Container(
            width: 80,
            height: 80,
            child: logoImage != null
                ? pw.Image(logoImage, fit: pw.BoxFit.contain)
                : pw.Center(
                    child: pw.Text(
                      'machanTAXI',
                      style: pw.TextStyle(
                        color: PdfColors.blue900,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildInfoSection(Driver driver) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(15),
      decoration: pw.BoxDecoration(
        color: PdfColors.blue50,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: PdfColors.blue100),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Personal & Vehicle Information',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue800,
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Table(
            columnWidths: {
              0: const pw.FixedColumnWidth(120),
              1: const pw.FlexColumnWidth(),
            },
            children: [
              _buildTableRow('Full Name', driver.name),
              _buildTableRow('ID Number', driver.idNumber),
              _buildTableRow('Contact No', driver.contact),
              _buildTableRow('Address', driver.address),
              _buildTableRow(
                'Registration Date',
                driver.createdAt.toString().split(' ')[0],
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.TableRow _buildTableRow(String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          child: pw.Text(value),
        ),
      ],
    );
  }

  pw.Widget _buildPhotoSection(
    String title,
    pw.ImageProvider? image, {
    double? width,
    double? height,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey800,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Container(
          width: width ?? 150,
          height: height ?? 150,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.blue200, width: 1.5),
            borderRadius: pw.BorderRadius.circular(12),
            color: PdfColors.grey100,
          ),
          child: pw.ClipRRect(
            horizontalRadius: 10,
            verticalRadius: 10,
            child: image != null
                ? pw.Image(image, fit: pw.BoxFit.cover)
                : pw.Center(
                    child: pw.Text(
                      'NOT PROVIDED',
                      style: pw.TextStyle(
                        color: PdfColors.grey500,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  /// Save PDF to device storage
  Future<String> savePdfToDevice(Uint8List pdfBytes, String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      // Ensure unique name or overwrite? Let's use name_id
      final file = File('${directory.path}/$fileName.pdf');
      await file.writeAsBytes(pdfBytes);
      return file.path;
    } catch (e) {
      throw Exception('Failed to save PDF: $e');
    }
  }

  /// Share PDF
  Future<void> sharePdf(Uint8List pdfBytes, String fileName) async {
    await Printing.sharePdf(bytes: pdfBytes, filename: '$fileName.pdf');
  }
}
