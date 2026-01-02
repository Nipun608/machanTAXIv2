import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/services/encryption_service.dart';
import 'package:taxiapp/utils/theme.dart';

class SmsSettingsScreen extends StatefulWidget {
  const SmsSettingsScreen({super.key});

  @override
  State<SmsSettingsScreen> createState() => _SmsSettingsScreenState();
}

class _SmsSettingsScreenState extends State<SmsSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _apiTokenController = TextEditingController();
  final _maskController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();

    // 1. Try Local Load
    String? token = prefs.getString('richmo_api_token');

    // If local is missing, try Cloud Fetch
    if (token == null) {
      await _fetchFromCloud(prefs);
    }

    // Load saved settings (whether original or newly synced) or use defaults
    _apiTokenController.text = prefs.getString('richmo_api_token') ?? '';
    _maskController.text = prefs.getString('richmo_mask') ?? '';

    setState(() => _isLoading = false);
  }

  Future<void> _fetchFromCloud(SharedPreferences prefs) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;
      if (userId == null) return;

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('sms')
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final encryption = EncryptionService.instance;

        // Decrypt and Save Local
        await prefs.setString(
          'richmo_api_token',
          encryption.decrypt(data['api_token'] ?? ''),
        );
        await prefs.setString(
          'richmo_mask',
          encryption.decrypt(data['mask'] ?? ''),
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings synced from cloud')),
        );
      }
    } catch (e) {
      print('Cloud fetch failed: $e');
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Save Local
      await prefs.setString(
        'richmo_api_token',
        _apiTokenController.text.trim(),
      );
      await prefs.setString('richmo_mask', _maskController.text.trim());

      // 2. Save to Cloud (Encrypted)
      await _saveToCloud();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('SMS Settings saved & backed up to cloud'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save settings: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveToCloud() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.userId;
    if (userId == null) return;

    final encryption = EncryptionService.instance;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('settings')
        .doc('sms')
        .set({
          'api_token': encryption.encrypt(_apiTokenController.text.trim()),
          'mask': encryption.encrypt(_maskController.text.trim()),
          'updated_at': FieldValue.serverTimestamp(),
        });
  }

  @override
  void dispose() {
    _apiTokenController.dispose();
    _maskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text(
                        'Configure your Richmo SMS API settings here. These credentials will be used to send SMS notifications to drivers.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'Richmo API Credentials',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _apiTokenController,
                    decoration: const InputDecoration(
                      labelText: 'API Token',
                      hintText: 'Enter your Richmo API Token',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.key),
                    ),
                    obscureText: true,
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _maskController,
                    decoration: const InputDecoration(
                      labelText: 'Sender ID / Mask (Optional)',
                      hintText: 'e.g. MyTaxi',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.badge),
                    ),
                  ),

                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _saveSettings,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: AppTheme.primaryColor,
                    ),
                    child: const Text(
                      'SAVE SETTINGS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
  }
}
