import 'package:flutter_test/flutter_test.dart';
import 'package:taxiapp/utils/validators.dart';

void main() {
  group('Validators Phone Number Tests', () {
    test('validatePhoneNumber accepts valid Sri Lankan numbers', () {
      expect(Validators.validatePhoneNumber('0771234567'), null);
      expect(Validators.validatePhoneNumber('+94771234567'), null);
      expect(Validators.validatePhoneNumber('94771234567'), null);
    });

    test(
      'validatePhoneNumber should currently fail for international numbers (expected to match new requirement)',
      () {
        // This test expects the NEW requirement to pass, but logic might fail currently
        // We accept 10+ digits.
        // The CURRENT logic only accepts SL formats, so +15551234567 would fail.
        // We will verify this failure first or just write the test for the desired state.
        // Let's write for DESIRED state.
        expect(
          Validators.validatePhoneNumber('+15551234567'),
          null,
          reason: 'Should accept international numbers',
        );
        expect(
          Validators.validatePhoneNumber('1234567890'),
          null,
          reason: 'Should accept 10 digit numbers',
        );
        expect(
          Validators.validatePhoneNumber('123456789012345'),
          null,
          reason: 'Should accept long numbers',
        );
      },
    );

    test('validatePhoneNumber rejects invalid numbers', () {
      expect(Validators.validatePhoneNumber(''), 'Phone number is required');
      expect(
        Validators.validatePhoneNumber('123'),
        'Please enter a valid phone number',
      ); // Too short
      expect(
        Validators.validatePhoneNumber('abcdefghij'),
        'Please enter a valid phone number',
      ); // Non-numeric
    });
  });
}
