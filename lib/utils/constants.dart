/// Application-wide constants for the Taxi Invoice App
class AppConstants {
  // App Information
  static const String appName = 'machanTAXI';
  static const String appVersion = '1.0.0';

  // Branding
  static const String developerName = 'Intera';
  static const String developerFull = 'Powered by Intera';

  // Company Information (Customize these)
  static const String companyName = 'machanTAXI';
  static const String companyAddress = 'Sri Lanka';
  static const String companyPhone = '+94 71 78 00 600';
  static const String companyEmail = 'machantaxisrilanka@gmail.com';
  static const String companyWebsite = 'www.machantaxi.com';

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String customersCollection = 'customers';
  static const String invoicesCollection = 'invoices';

  // Currency Options
  static const String currencyLKR = 'LKR';
  static const String currencyUSD = 'USD';
  static const List<String> currencies = [currencyLKR, currencyUSD];

  // Currency Symbols
  static const Map<String, String> currencySymbols = {
    currencyLKR: 'Rs. ',
    currencyUSD: '\$ ',
  };

  // Invoice Configuration
  static const String invoicePrefix = 'INV';
  static const int invoiceNumberLength = 6;

  // OnePay Configuration
  static const String onePayAppId = '00211189FE2BA361E9BBD';
  static const String onePayAppToken =
      '5137998538bd5afb2d08030e493b29f1107e6788ea2129369348b1d6bdb67d88b6a5f7aa9acc3b6a.I61X1189FE2BA361E9BFE';
  static const String onePayHashSalt = '0VV51189FE2BA361E9BE8';

  // Email Configuration
  // TODO: Replace with your actual Gmail and App Password
  // Gmail Configuration (Legacy/Backup)
  // static const String emailSender = 'machantaxi1@gmail.com';
  // static const String emailAppPassword = 'iyrv lntd mrnh cefp';

  // MailerSend Configuration
  // TODO: Update with your verified Sender Email from MailerSend
  static const String emailSender =
      'MS_hHXkKD@test-vz9dlem5o6q4kj50.mlsender.net';

  // TODO: Update with your MailerSend SMTP Credentials
  static const String mailerSendUsername =
      'MS_hHXkKD@test-vz9dlem5o6q4kj50.mlsender.net';
  static const String mailerSendPassword =
      'mssp.nKKxOSD.7dnvo4dnqd3l5r86.yndoTzN';

  static const String emailSubject = 'Invoice from $companyName';
  static const String emailBodyTemplate =
      '''
Dear Customer,

Thank you for your business. Please find your invoice attached.

If you have any questions, please don't hesitate to contact us.

Best regards,
$companyName
$companyPhone
$companyEmail
''';

  // Date Formats
  static const String dateFormat = 'yyyy-MM-dd';
  static const String dateTimeFormat = 'yyyy-MM-dd HH:mm:ss';
  static const String displayDateFormat = 'MMM dd, yyyy';

  // Validation Messages
  static const String requiredFieldError = 'This field is required';
  static const String invalidEmailError = 'Please enter a valid email';
  static const String invalidPhoneError = 'Please enter a valid phone number';
  static const String passwordTooShortError =
      'Password must be at least 6 characters';

  // Success Messages
  static const String loginSuccess = 'Login successful';
  static const String customerAddedSuccess = 'Customer added successfully';
  static const String customerUpdatedSuccess = 'Customer updated successfully';
  static const String customerDeletedSuccess = 'Customer deleted successfully';
  static const String invoiceCreatedSuccess = 'Invoice created successfully';
  static const String invoiceSavedSuccess = 'Invoice saved to device';
  static const String emailSentSuccess = 'Invoice sent via email';

  // Error Messages
  static const String genericError = 'Something went wrong. Please try again.';
  static const String networkError =
      'Network error. Please check your connection.';
  static const String authError =
      'Authentication failed. Please check your credentials.';
  static const String permissionDeniedError = 'Permission denied';

  // Padding & Spacing
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  static const double paddingXL = 32.0;

  // Border Radius
  static const double borderRadiusSmall = 4.0;
  static const double borderRadiusMedium = 8.0;
  static const double borderRadiusLarge = 12.0;
  static const double borderRadiusXL = 16.0;

  // Icon Sizes
  static const double iconSizeSmall = 16.0;
  static const double iconSizeMedium = 24.0;
  static const double iconSizeLarge = 32.0;

  // Animation Durations
  static const Duration animationDurationShort = Duration(milliseconds: 200);
  static const Duration animationDurationMedium = Duration(milliseconds: 300);
  static const Duration animationDurationLong = Duration(milliseconds: 500);
}
