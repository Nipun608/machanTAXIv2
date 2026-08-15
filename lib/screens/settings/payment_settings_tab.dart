import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/services/encryption_service.dart';
import 'package:taxiapp/utils/theme.dart';

class PaymentSettingsTab extends StatefulWidget {
  const PaymentSettingsTab({super.key});

  @override
  State<PaymentSettingsTab> createState() => _PaymentSettingsTabState();
}

class _PaymentSettingsTabState extends State<PaymentSettingsTab> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // OnePay Controllers
  final _onePayAppIdController = TextEditingController();
  final _onePayTokenController = TextEditingController();
  final _onePaySaltController = TextEditingController();
  final _onePayMonitorPassController =
      TextEditingController(); // Assuming needed?

  // MarxPay Controllers
  final _marxPayApiKeyController = TextEditingController();
  bool _marxPayIsProduction = false;

  // IPay Controllers (Commented out as per user request)
  /*
  final _iPayIntegrationTokenController = TextEditingController();
  final _iPaySecretKeyController = TextEditingController();
  */

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _marxPayApiKeyController.dispose();
    /*
    _iPayIntegrationTokenController.dispose();
    _iPaySecretKeyController.dispose();
    */
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();

    // 1. Try Local Load
    String? onePayAppId = prefs.getString('onepay_app_id');
    if (onePayAppId == null) {
      await _fetchFromCloud(prefs);
    }

    _onePayAppIdController.text = prefs.getString('onepay_app_id') ?? '';
    _onePayTokenController.text = prefs.getString('onepay_token') ?? '';
    _onePaySaltController.text = prefs.getString('onepay_salt') ?? '';

    _marxPayApiKeyController.text = prefs.getString('marxpay_api_key') ?? '';
    _marxPayIsProduction = prefs.getBool('marxpay_is_production') ?? false;

    /*
    _iPayIntegrationTokenController.text =
        prefs.getString('ipay_integration_token') ?? '';
    _iPaySecretKeyController.text = prefs.getString('ipay_secret_key') ?? '';
    */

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
          .doc('payments')
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final encryption = EncryptionService.instance;

        await prefs.setString(
          'onepay_app_id',
          encryption.decrypt(data['onepay_app_id'] ?? ''),
        );
        await prefs.setString(
          'onepay_token',
          encryption.decrypt(data['onepay_token'] ?? ''),
        );
        await prefs.setString(
          'onepay_salt',
          encryption.decrypt(data['onepay_salt'] ?? ''),
        );

        await prefs.setBool(
          'marxpay_is_production',
          data['marxpay_is_production'] ?? false,
        );

        await prefs.setString(
          'marxpay_api_key',
          encryption.decrypt(data['marxpay_api_key'] ?? ''),
        );
        /*
        await prefs.setString(
          'ipay_integration_token',
          encryption.decrypt(data['ipay_integration_token'] ?? ''),
        );
        await prefs.setString(
          'ipay_secret_key',
          encryption.decrypt(data['ipay_secret_key'] ?? ''),
        );
        */

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment settings synced from cloud')),
        );
      }
    } catch (e) {
      print('Payment cloud fetch failed: $e');
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();

      // Save Local
      await prefs.setString(
        'onepay_app_id',
        _onePayAppIdController.text.trim(),
      );
      await prefs.setString('onepay_token', _onePayTokenController.text.trim());
      await prefs.setString('onepay_salt', _onePaySaltController.text.trim());

      await prefs.setBool('marxpay_is_production', _marxPayIsProduction);

      await prefs.setString(
        'marxpay_api_key',
        _marxPayApiKeyController.text.trim(),
      );
      /*
      await prefs.setString(
        'ipay_integration_token',
        _iPayIntegrationTokenController.text.trim(),
      );
      await prefs.setString(
        'ipay_secret_key',
        _iPaySecretKeyController.text.trim(),
      );
      */

      // Save Cloud
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;
      if (userId != null) {
        final encryption = EncryptionService.instance;
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('settings')
            .doc('payments')
            .set({
              'onepay_app_id': encryption.encrypt(
                _onePayAppIdController.text.trim(),
              ),
              'onepay_token': encryption.encrypt(
                _onePayTokenController.text.trim(),
              ),
              'onepay_salt': encryption.encrypt(
                _onePaySaltController.text.trim(),
              ),
              'marxpay_api_key': encryption.encrypt(
                _marxPayApiKeyController.text.trim(),
              ),
              'marxpay_is_production': _marxPayIsProduction,
              /*
              'ipay_integration_token': encryption.encrypt(
                _iPayIntegrationTokenController.text.trim(),
              ),
              'ipay_secret_key': encryption.encrypt(
                _iPaySecretKeyController.text.trim(),
              ),
              */
              'updated_at': FieldValue.serverTimestamp(),
            });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment settings saved'),
            backgroundColor: Colors.green,
          ),
        );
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
                        'Configure Payment Gateways. Credentials are encrypted and stored locally and in the cloud.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // OnePay Section
                  Text(
                    'OnePay Configuration',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _onePayAppIdController,
                    decoration: const InputDecoration(
                      labelText: 'App ID',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _onePayTokenController,
                    decoration: const InputDecoration(
                      labelText: 'Hash/Token',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _onePaySaltController,
                    decoration: const InputDecoration(
                      labelText: 'Hash Salt',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),

                  // MarxPay Section
                  Text(
                    'MarxPay Configuration',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _marxPayApiKeyController,
                    decoration: const InputDecoration(
                      labelText: 'Merchant API Key',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  SwitchListTile(
                    title: const Text('Production Mode'),
                    subtitle: const Text('Enable for live transactions'),
                    value: _marxPayIsProduction,
                    onChanged: (value) {
                      setState(() {
                        _marxPayIsProduction = value;
                      });
                    },
                  ),

                  /*
                  const Divider(height: 48),

                  // IPay Section
                  Text(
                    'IPay Configuration',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _iPayIntegrationTokenController,
                    decoration: const InputDecoration(
                      labelText: 'IPG Integration Token',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _iPaySecretKeyController,
                    decoration: const InputDecoration(
                      labelText: 'Secret Key',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  */
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _saveSettings,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: AppTheme.primaryColor,
                    ),
                    child: const Text(
                      'SAVE PAYMENT SETTINGS',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
  }
}
