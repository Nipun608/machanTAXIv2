import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Service for handling iPay payment gateway integration
/// iPay uses HTML form-based POST API (no REST API available)
class IPayService {
  // Use sandbox for development, live for production
  static const bool _useSandbox = false;

  static String get _checkoutUrl => _useSandbox
      ? 'https://sandbox.ipay.lk/ipg/checkout'
      : 'https://ipay.lk/ipg/checkout';

  /// Generate HMAC-SHA256 checksum for additional security (optional)
  /// Formula: HMAC-SHA256(secretKey, merchantWebToken + orderId + totalAmount)
  String generateChecksum({
    required String secretKey,
    required String merchantWebToken,
    required String orderId,
    required String totalAmount,
  }) {
    // Concatenate values in the specified order
    final message = '$merchantWebToken$orderId$totalAmount';

    // Generate HMAC-SHA256 hash
    final key = utf8.encode(secretKey);
    final bytes = utf8.encode(message);
    final hmac = Hmac(sha256, key);
    final digest = hmac.convert(bytes);

    // Return base64 encoded
    return base64.encode(digest.bytes);
  }

  /// Generate iPay checkout HTML form that auto-submits
  /// Returns HTML content to be loaded in WebView
  Future<String> createTransaction({
    required String invoiceNumber,
    required double amount,
    required String currency,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
  }) async {
    try {
      // Fetch credentials from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final merchantWebToken = prefs.getString('ipay_integration_token');
      final secretKey = prefs.getString('ipay_secret_key');

      if (merchantWebToken == null || merchantWebToken.isEmpty) {
        throw Exception(
          'iPay is not configured. Please go to Settings > Payments and enter your Integration Token.',
        );
      }

      // Format amount to 2 decimal places
      final formattedAmount = amount.toStringAsFixed(2);

      // Generate checksum for additional security (if secret key is provided)
      String? checksum;
      if (secretKey != null && secretKey.isNotEmpty) {
        checksum = generateChecksum(
          secretKey: secretKey,
          merchantWebToken: merchantWebToken,
          orderId: invoiceNumber,
          totalAmount: formattedAmount,
        );
      }

      // Return and cancel URLs
      const returnUrl = 'https://www.machantaxi.com/';
      const cancelUrl = 'https://www.machantaxi.com/';

      // Generate HTML form with auto-submit
      final html = _generateCheckoutHtml(
        merchantWebToken: merchantWebToken,
        orderId: invoiceNumber,
        totalAmount: formattedAmount,
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone,
        returnUrl: returnUrl,
        cancelUrl: cancelUrl,
        checksum: checksum,
      );

      // Return HTML content (not a file path)
      return html;
    } catch (e) {
      throw Exception('Failed to create iPay transaction: $e');
    }
  }

  /// Generate data URL for PDF embedding
  /// This creates a clickable link that can be embedded in PDFs and emails
  Future<String> createPaymentDataUrl({
    required String invoiceNumber,
    required double amount,
    required String currency,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
  }) async {
    try {
      // Get the HTML content
      final html = await createTransaction(
        invoiceNumber: invoiceNumber,
        amount: amount,
        currency: currency,
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone,
      );

      // Encode HTML as base64 data URL
      final bytes = utf8.encode(html);
      final base64Html = base64.encode(bytes);

      // Create data URL
      return 'data:text/html;base64,$base64Html';
    } catch (e) {
      throw Exception('Failed to create iPay payment URL: $e');
    }
  }

  /// HTML escape special characters
  String _htmlEscape(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }

  /// Generate HTML form according to iPay documentation
  String _generateCheckoutHtml({
    required String merchantWebToken,
    required String orderId,
    required String totalAmount,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    required String returnUrl,
    required String cancelUrl,
    String? checksum,
  }) {
    // HTML-escape all values
    final escapedToken = _htmlEscape(merchantWebToken);
    final escapedOrderId = _htmlEscape(orderId);
    final escapedAmount = _htmlEscape(totalAmount);
    final escapedCustomerName = _htmlEscape(customerName);
    final escapedCustomerEmail = _htmlEscape(customerEmail);
    final escapedCustomerPhone = _htmlEscape(customerPhone);
    final escapedReturnUrl = _htmlEscape(returnUrl);
    final escapedCancelUrl = _htmlEscape(cancelUrl);

    // Build checksum input if provided
    final checksumField = checksum != null
        ? '<input type="hidden" name="checksum" value="${_htmlEscape(checksum)}">'
        : '';

    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Redirecting to iPay Payment Gateway...</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            display: flex;
            justify-content: center;
            align-items: center;
            min-height: 100vh;
            margin: 0;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
        }
        .container {
            text-align: center;
            padding: 2rem;
            background: rgba(255, 255, 255, 0.1);
            border-radius: 10px;
            backdrop-filter: blur(10px);
        }
        .spinner {
            border: 4px solid rgba(255, 255, 255, 0.3);
            border-top: 4px solid white;
            border-radius: 50%;
            width: 40px;
            height: 40px;
            animation: spin 1s linear infinite;
            margin: 20px auto;
        }
        @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
        }
        h2 { margin: 0 0 10px 0; }
        p { margin: 5px 0; opacity: 0.9; }
    </style>
</head>
<body>
    <div class="container">
        <h2>Processing Payment</h2>
        <div class="spinner"></div>
        <p>Redirecting to iPay Payment Gateway...</p>
        <p>Please wait...</p>
    </div>
    
    <form id="ipayForm" method="POST" action="$_checkoutUrl">
        <input type="hidden" name="merchantWebToken" value="$escapedToken">
        <input type="hidden" name="orderId" value="$escapedOrderId">
        <input type="hidden" name="totalAmount" value="$escapedAmount">
        <input type="hidden" name="orderDescription" value="Invoice Payment - $escapedOrderId">
        <input type="hidden" name="returnUrl" value="$escapedReturnUrl">
        <input type="hidden" name="cancelUrl" value="$escapedCancelUrl">
        <input type="hidden" name="customerName" value="$escapedCustomerName">
        <input type="hidden" name="customerEmail" value="$escapedCustomerEmail">
        <input type="hidden" name="customerPhone" value="$escapedCustomerPhone">
        $checksumField
    </form>
    
    <script>
        // Auto-submit form immediately
        window.onload = function() {
            setTimeout(function() {
                document.getElementById('ipayForm').submit();
            }, 1000);
        };
    </script>
</body>
</html>
''';
  }
}
