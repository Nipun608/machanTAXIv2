import 'dart:io';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/utils/constants.dart';

import 'package:shared_preferences/shared_preferences.dart';

class EmailService {
  /// Send invoice email with PDF attachment and HTML "Pay Now" button
  static Future<void> sendInvoiceEmail({
    required String recipientEmail,
    required String subject,
    required String paymentUrl,
    required Invoice invoice,
    required File pdfFile,
  }) async {
    // 1. Configure SMTP Server from Settings
    final prefs = await SharedPreferences.getInstance();

    final String host = prefs.getString('smtp_host') ?? 'smtp.mailersend.net';
    final int port = prefs.getInt('smtp_port') ?? 587;
    final String username =
        prefs.getString('smtp_username') ?? AppConstants.mailerSendUsername;
    final String password =
        prefs.getString('smtp_password') ?? AppConstants.mailerSendPassword;
    final String senderEmail =
        prefs.getString('smtp_sender_email') ?? AppConstants.emailSender;
    final String senderName =
        prefs.getString('smtp_sender_name') ?? AppConstants.companyName;

    final smtpServer = createSmtpServer(host, port, username, password);

    // Build Items Table Rows for HTML
    String itemsRows = '';
    // Build Items List for Plain Text
    String itemsText = '';

    for (var item in invoice.items) {
      itemsRows +=
          '''
      <tr>
        <td style="padding: 8px; border-bottom: 1px solid #eeeeee;">${item.description}</td>
        <td style="padding: 8px; border-bottom: 1px solid #eeeeee; text-align: right;">${AppConstants.currencySymbols[invoice.currency]}${item.total.toStringAsFixed(2)}</td>
      </tr>
      ''';

      itemsText +=
          '- ${item.description}: ${AppConstants.currencySymbols[invoice.currency]}${item.total.toStringAsFixed(2)}\n';
    }

    // Determine Action Section based on status and payment gateway
    String actionSectionHtml = '';
    String actionSectionText = '';
    String greetingText =
        'Please find attached your invoice #${invoice.invoiceNumber} from $senderName.';

    if (invoice.status == 'paid') {
      greetingText =
          'Thank you for your payment. Please find attached your receipt #${invoice.invoiceNumber} from $senderName.';
      actionSectionText = '\nThis invoice has been paid. Thank you!\n';
      actionSectionHtml = '''
         <div class="content" style="text-align: center; margin: 30px 0;">
            <h3 style="color: #10B981;">THANK YOU FOR YOUR PAYMENT</h3>
            <p>This invoice has been fully settled.</p>
         </div>
       ''';
    } else if (invoice.paymentGateway == 'HNB') {
      actionSectionText =
          '\nPlease check your WhatsApp message for a secure online payment link.\n';
      actionSectionHtml = '''
         <div class="content" style="background-color: #F0F9FF; padding: 15px; border-radius: 8px; border: 1px solid #BAE6FD; text-align: center;">
            <p style="color: #1E3A8A; font-weight: bold; margin: 0;">Please check your WhatsApp message for a secure online payment link.</p>
         </div>
       ''';
    } else {
      actionSectionText = '\nYou can pay securely online here:\n$paymentUrl\n';

      // Check if paymentUrl is a data URL (iPay)
      if (paymentUrl.startsWith('data:')) {
        // For iPay data URLs, direct users to the PDF
        actionSectionHtml = '''
  <div class="content" style="background-color: #F0F9FF; padding: 20px; border-radius: 8px; border: 1px solid #BAE6FD; text-align: center;">
    <p style="color: #1E3A8A; font-weight: bold; font-size: 16px; margin: 0 0 10px 0;">📄 Payment Link in PDF</p>
    <p style="color: #374151; margin: 0 0 15px 0;">Please open the attached PDF invoice and click the green <strong>"PAY SECURELY ONLINE"</strong> button to complete your payment.</p>
    <p style="font-size: 12px; color: #6B7280; margin: 0;">The payment button in the PDF will open the secure payment page.</p>
  </div>
       ''';
        actionSectionText =
            '\nPlease open the attached PDF and click the "PAY SECURELY ONLINE" button to complete your payment.\n';
      } else {
        // For regular URLs (OnePay), show clickable button
        actionSectionHtml =
            '''
  <div class="content">
    <p>You can verify and pay your invoice securely online by clicking the button below:</p>
  </div>

  <div class="button-container">
    <a href="$paymentUrl" class="button">PAY SECURELY ONLINE</a>
  </div>
  
  <div class="content">
    <p style="font-size: 12px;">If the button above doesn't work, copy and paste this link into your browser:</p>
    <p class="link-fallback">$paymentUrl</p>
  </div>
       ''';
      }
    }

    // 2. Create the HTML Message with standard headers
    final message = Message()
      ..from =
          Address(senderEmail, senderName) // Use dynamic sender info
      ..recipients.add(recipientEmail)
      ..subject = subject
      // Date header removed
      ..text =
          '''Dear Customer,

$greetingText

Invoice Details:
----------------
Invoice Number: ${invoice.invoiceNumber}
Date: ${invoice.formattedDate}
Total: ${AppConstants.currencySymbols[invoice.currency]}${invoice.subtotal.toStringAsFixed(2)}

Items:
$itemsText
----------------
$actionSectionText
If you have any questions, please reply to this email.

Thank you,
$senderName
${AppConstants.companyWebsite}'''
      ..attachments.add(FileAttachment(pdfFile));

    // Set Reply-To
    message.headers['Reply-To'] = AppConstants.companyEmail;

    // 3. HTML Content with Professional Styling & Action Button
    message.html =
        '''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<style>
  body { font-family: Helvetica, Arial, sans-serif; color: #333333; line-height: 1.6; }
  .container { max-width: 600px; margin: 0 auto; padding: 20px; border: 1px solid #e0e0e0; border-radius: 8px; }
  .header { text-align: center; margin-bottom: 30px; }
  .header h1 { color: #1E3A8A; margin: 0; }
  .content { margin-bottom: 30px; }
  .table-container { width: 100%; border-collapse: collapse; margin-bottom: 20px; }
  .table-header { background-color: #f8f9fa; font-weight: bold; text-align: left; }
  .total-section { text-align: right; margin-top: 10px; font-weight: bold; font-size: 16px; }
  .button-container { text-align: center; margin: 30px 0; }
  .button {
    background-color: #10B981;
    color: #ffffff !important;
    padding: 15px 30px;
    text-decoration: none;
    border-radius: 5px;
    font-weight: bold;
    font-size: 16px;
    display: inline-block;
  }
  .footer { font-size: 12px; color: #888888; text-align: center; margin-top: 30px; border-top: 1px solid #eeeeee; padding-top: 20px; }
  .link-fallback { font-size: 12px; color: #1E3A8A; word-break: break-all; }
</style>
</head>
<body>
<div class="container">
  <div class="header">
    <h1>$senderName</h1>
  </div>
  
  <div class="content">
    <p>Dear Customer,</p>
    <p>$greetingText</p>
  </div>

  <table class="table-container">
    <thead>
      <tr class="table-header">
        <td style="padding: 8px; border-bottom: 2px solid #e0e0e0;">Description</td>
        <td style="padding: 8px; border-bottom: 2px solid #e0e0e0; text-align: right;">Amount</td>
      </tr>
    </thead>
    <tbody>
      $itemsRows
    </tbody>
  </table>

  <div class="total-section">
    TOTAL: ${AppConstants.currencySymbols[invoice.currency]}${invoice.subtotal.toStringAsFixed(2)}
  </div>

  $actionSectionHtml

  <div class="footer">
    <p>
      <strong>$senderName</strong><br>
      ${AppConstants.companyAddress}<br>
      ${AppConstants.companyPhone}<br>
      <a href="mailto:${AppConstants.companyEmail}">${AppConstants.companyEmail}</a><br>
      ${AppConstants.companyWebsite}
    </p>
    <p><em>Autogenerated email. Please do not reply to this message.</em></p>
  </div>
</div>
</body>
</html>
    ''';

    // 4. Send the email
    try {
      final sendReport = await send(message, smtpServer);
      print('Message sent: $sendReport');
    } on MailerException catch (e) {
      print('Message not sent.');
      for (var p in e.problems) {
        print('Problem: \${p.code}: \${p.msg}');
      }
      throw Exception('Failed to send email: \${e.message}');
    }
  }

  /// Send recovery email with Admin Credentials
  static Future<void> sendRecoveryEmail({
    required String recipientEmail,
    required String adminEmail,
    required String adminPassword,
  }) async {
    // 1. Configure SMTP Server from Settings
    final prefs = await SharedPreferences.getInstance();

    final String host = prefs.getString('smtp_host') ?? 'smtp.mailersend.net';
    final int port = prefs.getInt('smtp_port') ?? 587;
    final String username =
        prefs.getString('smtp_username') ?? AppConstants.mailerSendUsername;
    final String password =
        prefs.getString('smtp_password') ?? AppConstants.mailerSendPassword;
    final String senderName =
        prefs.getString('smtp_sender_name') ?? AppConstants.companyName;
    final String senderEmail =
        prefs.getString('smtp_sender_email') ?? AppConstants.emailSender;

    final smtpServer = createSmtpServer(host, port, username, password);

    // 2. Create the Message
    final message = Message()
      ..from = Address(senderEmail, senderName)
      ..recipients.add(recipientEmail)
      ..subject = 'Admin Credentials Recovery - $senderName'
      // Date header removed
      ..text =
          '''
Admin Access Recovery

Here are your requested credentials for accessing Settings:

Admin Email: $adminEmail
Admin Password: $adminPassword

Please keep these credentials safe.

$senderName
''';

    // 3. Send the email
    try {
      final sendReport = await send(message, smtpServer);
      print('Recovery email sent: $sendReport');
    } on MailerException catch (e) {
      print('Recovery email failed.');
      for (var p in e.problems) {
        print('Problem: ${p.code}: ${p.msg}');
      }
      throw Exception('Failed to send recovery email: ${e.message}');
    }
  }

  /// Send Password Reset email with New Password
  static Future<void> sendPasswordResetEmail({
    required String recipientEmail,
    required String newPassword,
  }) async {
    // 1. Configure SMTP Server from Settings
    final prefs = await SharedPreferences.getInstance();

    final String host = prefs.getString('smtp_host') ?? 'smtp.mailersend.net';
    final int port = prefs.getInt('smtp_port') ?? 587;
    final String username =
        prefs.getString('smtp_username') ?? AppConstants.mailerSendUsername;
    final String password =
        prefs.getString('smtp_password') ?? AppConstants.mailerSendPassword;
    final String senderName =
        prefs.getString('smtp_sender_name') ?? AppConstants.companyName;
    final String senderEmail =
        prefs.getString('smtp_sender_email') ?? AppConstants.emailSender;

    final smtpServer = createSmtpServer(host, port, username, password);

    // 2. Create the Message
    final message = Message()
      ..from = Address(senderEmail, senderName)
      ..recipients.add(recipientEmail)
      ..subject = 'Security Alert: Password Reset - $senderName'
      // Date header removed
      ..text =
          '''
Password Reset Successful

Your Admin Password for Settings has been reset as requested.

New Password: $newPassword

Please use this password to log in and change it immediately to something memorable.

$senderName
''';

    // 3. Send the email
    try {
      final sendReport = await send(message, smtpServer);
      print('Reset email sent: $sendReport');
    } on MailerException catch (e) {
      print('Reset email failed.');
      for (var p in e.problems) {
        print('Problem: ${p.code}: ${p.msg}');
      }
      throw Exception('Failed to send reset email: ${e.message}');
    }
  }

  /// Helper to create SMTP Server with correct SSL/TLS settings
  static SmtpServer createSmtpServer(
    String host,
    int port,
    String username,
    String password,
  ) {
    return SmtpServer(
      host,
      port: port,
      username: username,
      password: password,
      ssl: port == 465, // Explicit SSL for port 465
      ignoreBadCertificate: true, // Allow self-signed or incomplete cert chains
    );
  }
}
