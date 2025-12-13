import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/services/encryption_service.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:taxiapp/utils/theme.dart';

class MailboxSettingsScreen extends StatefulWidget {
  const MailboxSettingsScreen({super.key});

  @override
  State<MailboxSettingsScreen> createState() => _MailboxSettingsScreenState();
}

class _MailboxSettingsScreenState extends State<MailboxSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _hostController = TextEditingController();
  final _portController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _senderEmailController = TextEditingController();
  final _senderNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();

    // 1. Try Local Load
    String? host = prefs.getString('smtp_host');

    // If local is missing, try Cloud Fetch
    if (host == null) {
      await _fetchFromCloud(prefs);
    }

    // Load saved settings (whether original or newly synced) or use defaults
    _hostController.text =
        prefs.getString('smtp_host') ?? 'smtp.mailersend.net';
    _portController.text = (prefs.getInt('smtp_port') ?? 587).toString();
    _usernameController.text =
        prefs.getString('smtp_username') ?? AppConstants.mailerSendUsername;
    _passwordController.text =
        prefs.getString('smtp_password') ?? AppConstants.mailerSendPassword;
    _senderEmailController.text =
        prefs.getString('smtp_sender_email') ?? AppConstants.emailSender;
    _senderNameController.text =
        prefs.getString('smtp_sender_name') ?? AppConstants.companyName;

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
          .doc('mailbox')
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final encryption = EncryptionService.instance;

        // Decrypt and Save Local
        await prefs.setString(
          'smtp_host',
          encryption.decrypt(data['host'] ?? ''),
        );
        await prefs.setInt('smtp_port', data['port'] ?? 587);
        await prefs.setString(
          'smtp_username',
          encryption.decrypt(data['username'] ?? ''),
        );
        await prefs.setString(
          'smtp_password',
          encryption.decrypt(data['password'] ?? ''),
        );
        await prefs.setString(
          'smtp_sender_email',
          encryption.decrypt(data['sender_email'] ?? ''),
        );
        await prefs.setString(
          'smtp_sender_name',
          encryption.decrypt(data['sender_name'] ?? ''),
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
      await prefs.setString('smtp_host', _hostController.text.trim());
      await prefs.setInt('smtp_port', int.parse(_portController.text.trim()));
      await prefs.setString('smtp_username', _usernameController.text.trim());
      await prefs.setString('smtp_password', _passwordController.text.trim());
      await prefs.setString(
        'smtp_sender_email',
        _senderEmailController.text.trim(),
      );
      await prefs.setString(
        'smtp_sender_name',
        _senderNameController.text.trim(),
      );

      // 2. Save to Cloud (Encrypted)
      await _saveToCloud();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings saved & backed up to cloud'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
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
        .doc('mailbox')
        .set({
          'host': encryption.encrypt(_hostController.text.trim()),
          'port': int.parse(_portController.text.trim()),
          'username': encryption.encrypt(_usernameController.text.trim()),
          'password': encryption.encrypt(_passwordController.text.trim()),
          'sender_email': encryption.encrypt(
            _senderEmailController.text.trim(),
          ),
          'sender_name': encryption.encrypt(_senderNameController.text.trim()),
          'updated_at': FieldValue.serverTimestamp(),
        });
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _senderEmailController.dispose();
    _senderNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Scaffold/AppBar removed to fit into MainSettingsScreen tabs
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
                        'Configure your SMTP email settings here. These credentials will be used to send invoices to your customers.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'SMTP Server',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _hostController,
                    decoration: const InputDecoration(
                      labelText: 'SMTP Host',
                      hintText: 'e.g. smtp.mailersend.net',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.dns),
                    ),
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _portController,
                    decoration: const InputDecoration(
                      labelText: 'SMTP Port',
                      hintText: 'e.g. 587',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.numbers),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value?.isEmpty ?? true) return 'Required';
                      if (int.tryParse(value!) == null) return 'Invalid port';
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),
                  Text(
                    'Authentication',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Password / App Password',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.lock),
                    ),
                    obscureText: true,
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
                  ),

                  const SizedBox(height: 24),
                  Text(
                    'Sender Info',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _senderEmailController,
                    decoration: const InputDecoration(
                      labelText: 'Sender Email',
                      hintText: 'Must match verified sender',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _senderNameController,
                    decoration: const InputDecoration(
                      labelText: 'Sender Name',
                      hintText: 'e.g. My Taxi Company',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.badge),
                    ),
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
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
