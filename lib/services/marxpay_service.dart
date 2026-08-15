import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Service for handling MarxPay IPG integration
class MarxPayService {
  // Sandbox: https://payment.api.dev.marxpos.com/api/v4/ipg/orders
  // Production: https://payment.v4.api.marx.lk/api/v4/ipg/orders
  static const String _devBaseUrl =
      'https://payment.api.dev.marxpos.com/api/v4/ipg/orders';
  static const String _prodBaseUrl =
      'https://payment.v4.api.marx.lk/api/v4/ipg/orders';

  /// Create a payment transaction and get payment URL from MarxPay
  Future<String> createTransaction({
    required String invoiceNumber,
    required double amount,
    required String currency,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    String? orderSummary,
    DateTime? expiryDate,
  }) async {
    try {
      // Fetch credentials from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final apiKey = prefs.getString('marxpay_api_key');

      if (apiKey == null || apiKey.isEmpty) {
        throw Exception(
          'MarxPay is not configured. Please go to Settings > Payments and enter your Merchant API Key.',
        );
      }

      // Format amount to 2 decimal places
      final formattedAmount = double.parse(amount.toStringAsFixed(2));

      // Return URL - Points to the new PHP script on machantaxi.com to handle the confirmation and display result
      const returnUrl = 'https://www.machantaxi.com/marxpay-callback.php';

      // Check if we should use production
      final isProduction = prefs.getBool('marxpay_is_production') ?? false;
      final baseUrl = isProduction ? _prodBaseUrl : _devBaseUrl;

      print(
        'MarxPay: Environment - ${isProduction ? "PRODUCTION" : "SANDBOX"}',
      );
      print('MarxPay: Target API URL - $baseUrl');

      // Ensure customer mobile is in correct format (starts with +94 followed by 9 digits)
      String digitsOnly = customerPhone
          .replaceAll(RegExp(r'[^0-9]'), '')
          .trim();
      String formattedMobile;

      if (digitsOnly.length >= 9) {
        // Take the last 9 digits and prepend +94
        formattedMobile = '+94${digitsOnly.substring(digitsOnly.length - 9)}';
      } else {
        // Fallback for too short numbers, though +94 + digits is still the goal
        formattedMobile = '+94$digitsOnly';
      }

      // Use a unique merchantRID for each attempt to avoid "Duplicate order" errors,
      // while still including the original invoice number for reference.
      final uniqueMerchantRID =
          '${invoiceNumber}_${DateTime.now().millisecondsSinceEpoch}';

      // Compute link validity (whole hours) from the invoice due date,
      // defaulting to 2 hours when no due date is provided.
      int validTimeLimit;
      if (expiryDate == null) {
        validTimeLimit = 2;
      } else {
        final remaining = expiryDate.difference(DateTime.now());
        validTimeLimit = (remaining.inMinutes / 60).ceil();
        if (validTimeLimit < 1) validTimeLimit = 1;
      }

      // Prepare API request according to MarxPay v4.0.1 documentation
      final Map<String, dynamic> requestPayload = {
        'merchantRID': uniqueMerchantRID,
        'amount': formattedAmount,
        'validTimeLimit': validTimeLimit,
        'returnUrl': returnUrl,
        'customerMail': customerEmail,
        'customerMobile': formattedMobile,
        'orderSummary': (orderSummary == null || orderSummary.isEmpty)
            ? 'Invoice Payment - $invoiceNumber'
            : orderSummary,
        'customerReference': invoiceNumber,
        'paymentMethod': currency == 'USD' ? 'OTHER_USD' : 'OTHER',
      };

      print(
        'MarxPay v4 Flat Request (target: $baseUrl): ${json.encode(requestPayload)}',
      );

      // Make API call
      final response = await http.post(
        Uri.parse(baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'merchant-api-key': apiKey,
        },
        body: json.encode(requestPayload),
      );

      print('MarxPay Response Status: ${response.statusCode}');
      print('MarxPay Response Body: ${response.body}');

      // Handle response
      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = json.decode(response.body);

        if (responseData['status'] == 0 && responseData['data'] != null) {
          final paymentUrl = responseData['data']['payUrl'];
          if (paymentUrl != null && paymentUrl.toString().isNotEmpty) {
            return paymentUrl as String;
          }
        }

        throw Exception(
          'MarxPay API error: ${responseData['message'] ?? 'Unknown error'}',
        );
      } else {
        throw Exception(
          'HTTP ${response.statusCode}: ${response.reasonPhrase}\nBody: ${response.body}',
        );
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Failed to create MarxPay transaction: $e');
    }
  }

  /// Confirm a payment transaction after user completes the bank flow
  /// This corresponds to the mandatory PUT request to /orders/{trId}
  Future<bool> confirmTransaction({
    required String trId,
    required String merchantRID,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final apiKey = prefs.getString('marxpay_api_key');

      if (apiKey == null || apiKey.isEmpty) {
        throw Exception('MarxPay API key is missing.');
      }

      final isProduction = prefs.getBool('marxpay_is_production') ?? false;
      final baseUrl = isProduction ? _prodBaseUrl : _devBaseUrl;
      final endpoint = '$baseUrl/$trId';

      print('MarxPay: Confirming transaction $trId (RID: $merchantRID)');
      print('MarxPay: PUT Endpoint - $endpoint');

      final Map<String, dynamic> requestPayload = {'merchantRID': merchantRID};

      final response = await http.put(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'merchant-api-key': apiKey,
        },
        body: json.encode(requestPayload),
      );

      print('MarxPay Confirmation Status: ${response.statusCode}');
      print('MarxPay Confirmation Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = json.decode(response.body);
        // Status 0 usually means success in Marx IPG
        return responseData['status'] == 0;
      } else {
        print('MarxPay Confirmation Failed: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Error confirming MarxPay transaction: $e');
      return false;
    }
  }
}
