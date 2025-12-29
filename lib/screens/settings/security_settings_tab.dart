import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/services/encryption_service.dart';
import 'package:taxiapp/utils/theme.dart';

class SecuritySettingsTab extends StatefulWidget {
  const SecuritySettingsTab({super.key});

  @override
  State<SecuritySettingsTab> createState() => _SecuritySettingsTabState();
}

class _SecuritySettingsTabState extends State<SecuritySettingsTab> {
  final _formKey = GlobalKey<FormState>();

  // Verification
  final _oldEmailController = TextEditingController();
  final _oldPasswordController = TextEditingController();

  // New Credentials
  final _newEmailController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmNewPasswordController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _oldEmailController.dispose();
    _oldPasswordController.dispose();
    _newEmailController.dispose();
    _newPasswordController.dispose();
    _confirmNewPasswordController.dispose();
    super.dispose();
  }

  Future<void> _changeCredentials() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;
      if (userId == null) return;

      final encryption = EncryptionService.instance;

      // 1. Verify Old Credentials from Cloud (Source of Truth)
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('security')
          .get();

      String storedEmail = 'support@machantaxi.com';
      String storedPassword = '@V5l18vz0';

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final encryptedEmail = data['admin_email'] as String?;
        final encryptedPassword = data['admin_password'] as String?;

        if (encryptedEmail != null) {
          storedEmail = encryption.decrypt(encryptedEmail);
        }
        if (encryptedPassword != null) {
          storedPassword = encryption.decrypt(encryptedPassword);
        }
      }

      if (_oldEmailController.text.trim() != storedEmail ||
          _oldPasswordController.text.trim() != storedPassword) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Incorrect Old Email or Password'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // 2. Save New Credentials
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('security')
          .set({
            'admin_email': encryption.encrypt(_newEmailController.text.trim()),
            'admin_password': encryption.encrypt(
              _newPasswordController.text.trim(),
            ),
            'updated_at': FieldValue.serverTimestamp(),
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Admin Credentials Updated Successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _oldEmailController.clear();
        _oldPasswordController.clear();
        _newEmailController.clear();
        _newPasswordController.clear();
        _confirmNewPasswordController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Update the admin credentials required to access these settings.',
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Verification Section
            Text(
              'Current Credentials',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _oldEmailController,
              decoration: const InputDecoration(
                labelText: 'Current Email',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email),
              ),
              validator: (v) => v!.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _oldPasswordController,
              decoration: const InputDecoration(
                labelText: 'Current Password',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
              obscureText: true,
              validator: (v) => v!.isEmpty ? 'Required' : null,
            ),
            const Divider(height: 48),

            // New Credentials Section
            Text(
              'New Credentials',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _newEmailController,
              decoration: const InputDecoration(
                labelText: 'New Email',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (!v.contains('@')) return 'Invalid email';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _newPasswordController,
              decoration: const InputDecoration(
                labelText: 'New Password',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock_outline),
              ),
              obscureText: true,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (v.length < 6) return 'Min 6 characters';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmNewPasswordController,
              decoration: const InputDecoration(
                labelText: 'Confirm New Password',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock_outline),
              ),
              obscureText: true,
              validator: (v) {
                if (v != _newPasswordController.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
            ),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _changeCredentials,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: AppTheme.primaryColor,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'UPDATE CREDENTIALS',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
