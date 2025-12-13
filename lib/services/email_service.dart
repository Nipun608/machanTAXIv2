import 'dart:io';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/utils/constants.dart';

class EmailService {
  /// Send invoice email with PDF attachment and HTML "Pay Now" button
  static Future<void> sendInvoiceEmail({
    required String recipientEmail,
    required String subject,
    required String paymentUrl,
    required Invoice invoice,
    required File pdfFile,
  }) async {
    // 1. Configure Gmail SMTP Server
    // Note: User must enable "2-Step Verification" and generate an "App Password"
    // 1. Configure MailerSend SMTP Server
    final smtpServer = SmtpServer(
      'smtp.mailersend.net',
      port: 587,
      username: AppConstants.mailerSendUsername,
      password: AppConstants.mailerSendPassword,
    );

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

    // 2. Create the HTML Message with standard headers
    final message = Message()
      ..from = Address(AppConstants.emailSender, AppConstants.companyName)
      ..recipients.add(recipientEmail)
      ..subject = subject
      ..headers =
          {'Date': DateTime.now().toUtc().toIso8601String()} // Add Date header
      ..text =
          '''Dear Customer,

Please find attached your invoice #${invoice.invoiceNumber} from ${AppConstants.companyName}.

Invoice Details:
----------------
Invoice Number: ${invoice.invoiceNumber}
Date: ${invoice.formattedDate}
Total: ${AppConstants.currencySymbols[invoice.currency]}${invoice.subtotal.toStringAsFixed(2)}

Items:
$itemsText
----------------

You can pay securely online here:
$paymentUrl

If you have any questions, please reply to this email.

Thank you,
${AppConstants.companyName}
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
    <h1>${AppConstants.companyName}</h1>
  </div>
  
  <div class="content">
    <p>Dear Customer,</p>
    <p>Thank you for choosing ${AppConstants.companyName}. Please find your invoice <strong>#${invoice.invoiceNumber}</strong> details below and attached to this email.</p>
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

  <div class="footer">
    <p>
      <strong>${AppConstants.companyName}</strong><br>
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
}
