import 'dart:math' as java_math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taxiapp/screens/settings/main_settings_screen.dart';
import 'package:taxiapp/services/email_service.dart';
import 'package:taxiapp/services/encryption_service.dart';
import 'package:taxiapp/utils/theme.dart';

class SecurityCheckScreen extends StatefulWidget {
  const SecurityCheckScreen({super.key});

  @override
  State<SecurityCheckScreen> createState() => _SecurityCheckScreenState();
}

class _SecurityCheckScreenState extends State<SecurityCheckScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorText;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _verifyCredentials() async {
    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      final inputEmail = _emailController.text.trim();
      final inputPassword = _passwordController.text.trim();

      if (inputEmail.isEmpty || inputPassword.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorText = 'Please enter Email and Password';
        });
        return;
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;
      if (userId == null) return;

      // Fetch stored credentials
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('security')
          .get();

      // Default Credentials
      String storedEmail = 'support@machantaxi.com';
      String storedPassword = '@V5l18vz0';

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final encryptedEmail = data['admin_email'] as String?;
        final encryptedPassword = data['admin_password'] as String?;

        if (encryptedEmail != null && encryptedEmail.isNotEmpty) {
          storedEmail = EncryptionService.instance.decrypt(encryptedEmail);
        }
        if (encryptedPassword != null && encryptedPassword.isNotEmpty) {
          storedPassword = EncryptionService.instance.decrypt(
            encryptedPassword,
          );
        }
      }

      if (inputEmail == storedEmail && inputPassword == storedPassword) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const MainSettingsScreen()),
          );
        }
      } else {
        setState(() {
          _errorText = 'Incorrect Email or Password';
        });
      }
    } catch (e) {
      setState(() {
        _errorText = 'Error verifying credentials: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Security Check')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.security, size: 64, color: Colors.grey),
              const SizedBox(height: 24),
              const Text(
                'Admin Access Required',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Please enter admin credentials to access settings.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Admin Email',
                  prefixIcon: const Icon(Icons.email),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Admin Password',
                  prefixIcon: const Icon(Icons.lock),
                  errorText: _errorText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _verifyCredentials(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _verifyCredentials,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: AppTheme.primaryColor,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'UNLOCK SETTINGS',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: _isLoading ? null : _recoverPassword,
                child: const Text('Forgot Password?'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _recoverPassword() async {
    // 1. Request Email Input
    final emailController = TextEditingController();
    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter your registered email address to receive a new password.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                labelText: 'Recovery Email',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('RESET PASSWORD'),
          ),
        ],
      ),
    );

    if (shouldReset != true || emailController.text.trim().isEmpty) return;

    final inputEmail = emailController.text.trim();

    setState(() => _isLoading = true);
    try {
      // 2. Fetch Config & Stored Credentials
      final prefs = await SharedPreferences.getInstance();
      final senderEmail = prefs.getString('smtp_sender_email');

      if (senderEmail == null || senderEmail.isEmpty) {
        throw Exception(
          'Email service is not configured. Please contact support.',
        );
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;
      if (userId == null) return;

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('security')
          .get();

      String storedAdminEmail = 'support@machantaxi.com';

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final encryptedEmail = data['admin_email'] as String?;
        if (encryptedEmail != null && encryptedEmail.isNotEmpty) {
          storedAdminEmail = EncryptionService.instance.decrypt(encryptedEmail);
        }
      }

      // 3. Verify Email Identity
      // Allow reset if they know the stored Admin Email OR the Configured Sender Email (Owner)
      if (inputEmail != storedAdminEmail && inputEmail != senderEmail) {
        throw Exception('Email does not match our records.');
      }

      // 4. Generate New Password
      final newPassword = _generateRandomPassword();

      // 5. Save New Password to Firebase
      final encryption = EncryptionService.instance;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('security')
          .set({
            'admin_password': encryption.encrypt(newPassword),
            // Ensure email is preserved or updated if missing?
            // Better to merge, but we want to ensure fields exist.
            'admin_email': encryption.encrypt(storedAdminEmail),
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      // 6. Send Email
      await EmailService.sendPasswordResetEmail(
        recipientEmail: inputEmail,
        newPassword: newPassword,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('New password sent to $inputEmail'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _generateRandomPassword() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#\$%^&*';
    final rnd = java_math.Random();
    return String.fromCharCodes(
      Iterable.generate(10, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );
  }
}
