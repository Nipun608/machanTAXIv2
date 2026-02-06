import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Service for handling OnePay payment gateway integration
class OnePayService {
  /// Generate SHA-256 hash for OnePay transaction
  /// Formula: SHA256(app_id + currency + amount + hash_salt)
  String generateHash({
    required String appId,
    required String currency,
    required String amount,
    required String hashSalt,
  }) {
    // Concatenate values in the specified order
    final input = '$appId$currency$amount$hashSalt';

    // Generate SHA-256 hash
    final bytes = utf8.encode(input);
    final hash = sha256.convert(bytes);

    return hash.toString();
  }

  /// Create a payment transaction and get payment URL from OnePay
  Future<String> createTransaction({
    required String invoiceNumber,
    required double amount,
    required String currency,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    DateTime? expiryDate,
  }) async {
    try {
      // Fetch credentials from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final appId = prefs.getString('onepay_app_id');
      final hashSalt = prefs.getString('onepay_salt');
      final appToken = prefs.getString('onepay_token');

      if (appId == null ||
          appId.isEmpty ||
          hashSalt == null ||
          hashSalt.isEmpty ||
          appToken == null ||
          appToken.isEmpty) {
        throw Exception(
          'OnePay is not configured. Please go to Settings > OnePay and enter your credentials.',
        );
      }

      // Format amount to 2 decimal places
      final formattedAmount = amount.toStringAsFixed(2);

      // Generate hash
      final hash = generateHash(
        appId: appId,
        currency: currency,
        amount: formattedAmount,
        hashSalt: hashSalt,
      );

      // OnePay API v3 endpoint
      final url = Uri.parse('https://api.onepay.lk/v3/checkout/link/');

      // Split customer name into first name and last name
      final nameParts = customerName.trim().split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts.first : customerName;
      final lastName = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : 'Customer'; // OnePay requires non-empty last name

      // Ensure phone number is not empty
      final phoneNumber = customerPhone.trim().isEmpty
          ? '0000000000'
          : customerPhone.trim();

      // Prepare API request according to OnePay v3 specification
      final Map<String, dynamic> requestBody = {
        'app_id': appId,
        // app_token removed from body
        'currency': currency,
        'amount': formattedAmount,
        'hash': hash,
        'reference': invoiceNumber,
        'customer_first_name': firstName,
        'customer_last_name': lastName,
        'customer_email': customerEmail,
        'customer_phone_number': phoneNumber,
        'transaction_redirect_url':
            'https://www.machantaxi.com/', // Placeholder URL
      };

      // Add expiry date if provided
      if (expiryDate != null) {
        // Format: yyyy-MM-dd HH:mm:ss
        final formattedExpiry =
            '${expiryDate.year}-${expiryDate.month.toString().padLeft(2, '0')}-${expiryDate.day.toString().padLeft(2, '0')} ${expiryDate.hour.toString().padLeft(2, '0')}:${expiryDate.minute.toString().padLeft(2, '0')}:${expiryDate.second.toString().padLeft(2, '0')}';
        requestBody['expiry_date'] = formattedExpiry;
      }

      print('OnePay Request: ${json.encode(requestBody)}'); // Debug log

      // Make API call
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': appToken, // Token without Bearer
        },
        body: json.encode(requestBody),
      );

      print('OnePay Response Status: ${response.statusCode}'); // Debug log
      print('OnePay Response Body: ${response.body}'); // Debug log

      // Handle response
      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = json.decode(response.body);

        // OnePay v3 returns payment URL nested in data.gateway.redirect_url
        final paymentUrl =
            responseData['data']?['gateway']?['redirect_url'] ??
            responseData['gateway']?['redirect_url'];

        if (paymentUrl != null && paymentUrl.toString().isNotEmpty) {
          return paymentUrl as String;
        } else {
          throw Exception(
            'Payment URL not found in response. Response: ${response.body}',
          );
        }
      } else {
        throw Exception(
          'HTTP ${response.statusCode}: ${response.reasonPhrase}\nBody: ${response.body}',
        );
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Failed to create OnePay transaction: $e');
    }
  }

  /// Verify hash for incoming payment response (for future use)
  bool verifyHash({
    required String receivedHash,
    required String appId,
    required String currency,
    required String amount,
    required String hashSalt,
  }) {
    final expectedHash = generateHash(
      appId: appId,
      currency: currency,
      amount: amount,
      hashSalt: hashSalt,
    );

    return receivedHash == expectedHash;
  }
}
