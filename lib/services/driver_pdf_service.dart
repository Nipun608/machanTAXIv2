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
          pw.SizedBox(height: 30),
          _buildTermsAndConditions(),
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
                ? pw.Image(image, fit: pw.BoxFit.contain)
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

  /// Build Terms & Conditions and other details
  pw.Widget _buildTermsAndConditions() {
    // Style for section headers
    final headerStyle = pw.TextStyle(
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      color: PdfColor.fromHex('#1E3A8A'),
    );

    // Style for body text
    final bodyStyle = const pw.TextStyle(fontSize: 7, color: PdfColors.grey700);
    final titleStyle = pw.TextStyle(
      fontSize: 10,
      fontWeight: pw.FontWeight.bold,
      color: PdfColor.fromHex('#1E3A8A'),
    );

    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.symmetric(horizontal: 0, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColor.fromHex('#E5E7EB')),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Driver Terms & Conditions', style: titleStyle),
          pw.SizedBox(height: 8),

          // 1. Definitions
          pw.Text('1. Definitions', style: headerStyle),
          pw.SizedBox(height: 2),
          _buildTcRow(
            'Company / Service —',
            'Machan Taxi Service',
            headerStyle.copyWith(fontSize: 7),
            bodyStyle,
          ),
          _buildTcRow(
            'Driver —',
            'A registered driver/partner with Machan Taxi Service',
            headerStyle.copyWith(fontSize: 7),
            bodyStyle,
          ),
          _buildTcRow(
            'Booking / Ride —',
            'A ride request submitted by a passenger and assigned through the platform',
            headerStyle.copyWith(fontSize: 7),
            bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 2. Driver Obligations
          pw.Text('2. Driver Obligations', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text('Drivers agree that:', style: bodyStyle),
          pw.Text(
            '• They hold a valid driving license, vehicle registration, and valid vehicle insurance which must remain active at all times.',
            style: bodyStyle,
          ),
          pw.Text(
            '• They will arrive on time at the pickup location.',
            style: bodyStyle,
          ),
          pw.Text(
            '• They will maintain a clean, safe, and road-worthy vehicle.',
            style: bodyStyle,
          ),
          pw.Text(
            '• They will treat passengers with respect and professionalism.',
            style: bodyStyle,
          ),
          pw.Text(
            '• They will comply with all Sri Lankan traffic laws and safety regulations.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 3. Ride Acceptance & Execution
          pw.Text('3. Ride Acceptance & Execution', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text(
            '• Drivers must accept assigned rides unless there is a valid reason for cancellation.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers must follow the pickup and drop-off locations specified by the passenger.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Any route changes or extra stops must be approved by the passenger or the platform.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 4. Cancellation & Penalties
          pw.Text('4. Cancellation & Penalties', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text(
            '• Drivers may cancel rides only for valid reasons (e.g., passenger no-show, safety issues, mechanical failure).',
            style: bodyStyle,
          ),
          pw.Text(
            '• Unnecessary or repeated cancellations may result in penalties, temporary suspension, or permanent removal from the platform.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 5. Fares, Payments & Fees
          pw.Text('5. Fares, Payments & Fees', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text('• Fares are determined by the platform.', style: bodyStyle),
          pw.Text(
            '• Drivers must not charge passengers more than the approved fare unless specifically authorized.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers must follow the payment method instructions provided by the platform (cash or online).',
            style: bodyStyle,
          ),
          pw.Text(
            '• If rides are cash-based, passengers pay directly.',
            style: bodyStyle,
          ),
          pw.Text(
            '• For online/digital payments, the platform facilitates settlement.',
            style: bodyStyle,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Platform service fee:',
            style: headerStyle.copyWith(fontSize: 7),
          ),
          pw.Text(
            '• For online payments, the fee will be automatically deducted from the driver\'s earnings at the time specified by Machan Taxi Service.',
            style: bodyStyle,
          ),
          pw.Text(
            '• For cash payments, the driver is required to deposit the applicable service fee into the company\'s bank account as instructed by Machan Taxi Service.',
            style: bodyStyle,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '• Any disputes regarding fares must be reported to the company immediately.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 6. Safety, Liability & Reporting
          pw.Text('6. Safety, Liability & Reporting', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text(
            '• Drivers must immediately report accidents, vehicle issues, safety incidents, or serious passenger complaints to the company.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers are responsible for maintaining safety during the ride.',
            style: bodyStyle,
          ),
          pw.Text(
            '• The company is not liable for personal losses arising from the driver\'s negligence or external factors.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 7. Prohibited Conduct
          pw.Text('7. Prohibited Conduct', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text('Drivers must not:', style: bodyStyle),
          pw.Text(
            '• Harass, discriminate against, or threaten passengers',
            style: bodyStyle,
          ),
          pw.Text('• Transport illegal items', style: bodyStyle),
          pw.Text('• Exceed vehicle capacity limits', style: bodyStyle),
          pw.Text(
            '• Misuse the platform or ride assignment system',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 8. Accident and Vehicle Damage Liability
          pw.Text(
            '8. Accident and Vehicle Damage Liability',
            style: headerStyle,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '• Drivers are solely responsible for any accidents, damages, or losses arising during the course of the ride caused by their negligence, reckless driving, or failure to comply with traffic laws.',
            style: bodyStyle,
          ),
          pw.Text(
            '• In the event of an accident, the driver must take all necessary actions to ensure safety, provide assistance, and report the incident to Machan Taxi Service immediately.',
            style: bodyStyle,
          ),
          pw.Text(
            '• If repairs or compensation are required due to vehicle damage or other losses, the driver is obligated to cover these costs.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Machan Taxi Service and passengers will not be held liable for any damages, losses, or injuries resulting from accidents caused by the driver.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers must cooperate fully with any legal or insurance processes related to the incident.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 9. Passenger Injury and Liability
          pw.Text('9. Passenger Injury and Liability', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text(
            '• Drivers are fully responsible for any injuries sustained by passengers during the ride if caused by the driver\'s negligence, recklessness, or failure to follow traffic laws.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers must take all necessary actions to assist injured passengers and report the incident to Machan Taxi Service immediately.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers are liable for all medical, legal, or compensation costs arising from passenger injuries due to their actions.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Machan Taxi Service will not be held liable for any passenger injuries or death resulting from driver negligence.',
            style: bodyStyle,
          ),
          pw.Text(
            '• Drivers must cooperate fully with any investigations, insurance claims, or legal procedures related to the incident.',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 10. Suspension or Termination
          pw.Text('10. Suspension or Termination', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text(
            'The platform reserves the right to suspend or terminate a driver\'s access if:',
            style: bodyStyle,
          ),
          pw.Text('• Policy violations are repeated', style: bodyStyle),
          pw.Text(
            '• Legal or insurance documents are invalid or expired',
            style: bodyStyle,
          ),
          pw.Text(
            '• Unsafe or unprofessional behavior is reported',
            style: bodyStyle,
          ),

          pw.SizedBox(height: 5),
          // 11. Amendments
          pw.Text('11. Amendments', style: headerStyle),
          pw.SizedBox(height: 2),
          pw.Text(
            'These Terms & Conditions may be updated by Machan Taxi Service at any time. Continued use of the platform implies acceptance of the updated terms.',
            style: bodyStyle,
          ),
        ],
      ),
    );
  }

  pw.Widget _buildTcRow(
    String label,
    String value,
    pw.TextStyle labelStyle,
    pw.TextStyle valueStyle,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: '$label ', style: labelStyle),
            pw.TextSpan(text: value, style: valueStyle),
          ],
        ),
      ),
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
