import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Service for sending SMS messages
class SmsService {
  /// Send an SMS message to a phone number
  /// Uses the url_launcher package to open the device's default SMS app
  Future<void> sendSMS({
    required String phoneNumber,
    required String message,
  }) async {
    try {
      // Clean phone number (remove spaces, dashes, etc.)
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');

      // Create SMS URI
      final Uri smsUri = Uri(
        scheme: 'sms',
        path: cleanNumber,
        queryParameters: {'body': message},
      );

      // Check if SMS can be launched
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
      } else {
        throw Exception('Could not launch SMS app');
      }
    } catch (e) {
      throw Exception('Failed to send SMS: $e');
    }
  }

  /// Share message via WhatsApp
  /// Opens WhatsApp with pre-filled message to a specific number
  Future<void> shareViaWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    try {
      // Clean phone number and ensure it has country code
      String cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');

      // If number doesn't start with +, assume Sri Lanka (+94)
      if (!cleanNumber.startsWith('+')) {
        // Remove leading 0 if present
        if (cleanNumber.startsWith('0')) {
          cleanNumber = cleanNumber.substring(1);
        }
        cleanNumber = '+94$cleanNumber';
      }

      // Encode message for URL
      final encodedMessage = Uri.encodeComponent(message);

      // Create WhatsApp URI (using api.whatsapp.com for cross-platform compatibility)
      final Uri whatsappUri = Uri.parse(
        'https://api.whatsapp.com/send?phone=$cleanNumber&text=$encodedMessage',
      );

      // Launch WhatsApp
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Could not launch WhatsApp');
      }
    } catch (e) {
      throw Exception('Failed to open WhatsApp: $e');
    }
  }

  Future<void> sendRichmoSms({
    required String phoneNumber,
    required String message,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final apiToken = prefs.getString('richmo_api_token');
      final mask = prefs.getString('richmo_mask');

      if (apiToken == null || apiToken.isEmpty) {
        throw Exception('Richmo API Token not found in settings');
      }

      // Richmo API URL
      // Helper to format number for API
      var dest = phoneNumber.replaceAll(RegExp(r'[^\d]'), '');
      if (dest.startsWith('0')) {
        dest = '94${dest.substring(1)}';
      } else if (!dest.startsWith('94')) {
        dest = '94$dest'; // Default to SL
      }

      // Richmo API URL requires GET with parameters (Method 01)
      // Doc: https://portal.richmo.lk/api/sms/send/?dst=...&from=...&msg=...
      final uri = Uri.parse('https://portal.richmo.lk/api/sms/send/').replace(
        queryParameters: {
          'dst': dest, // Changed from destination
          'msg': message, // Changed from message
          if (mask != null && mask.isNotEmpty)
            'from': mask, // Changed from mask
        },
      );

      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $apiToken'},
      );

      if (response.statusCode == 200) {
        print('SMS sent successfully: ${response.body}');
      } else {
        throw Exception(
          'Failed to send SMS: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      print('Error sending Richmo SMS: $e');
      throw e;
    }
  }

  /// Validate phone number format
  bool isValidPhoneNumber(String phoneNumber) {
    // Remove all non-digit characters except +
    final cleaned = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');

    // Check if it's a valid length (at least 10 digits)
    final digitsOnly = cleaned.replaceAll('+', '');
    return digitsOnly.length >= 10;
  }

  /// Format phone number for display
  String formatPhoneNumber(String phoneNumber) {
    // Remove all non-digit characters
    final cleaned = phoneNumber.replaceAll(RegExp(r'\D'), '');

    // Format as XXX-XXX-XXXX or similar
    if (cleaned.length == 10) {
      return '${cleaned.substring(0, 3)}-${cleaned.substring(3, 6)}-${cleaned.substring(6)}';
    } else if (cleaned.length == 11) {
      return '${cleaned.substring(0, 2)}-${cleaned.substring(2, 5)}-${cleaned.substring(5, 8)}-${cleaned.substring(8)}';
    }

    return phoneNumber; // Return original if format unknown
  }
}
