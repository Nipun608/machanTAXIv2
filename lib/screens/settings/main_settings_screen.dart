import 'package:flutter/material.dart';
import 'package:taxiapp/screens/settings/mailbox_settings_screen.dart';
import 'package:taxiapp/screens/settings/payment_settings_tab.dart';
import 'package:taxiapp/screens/settings/sms_settings_screen.dart';
import 'package:taxiapp/screens/settings/security_settings_tab.dart';
import 'package:taxiapp/utils/theme.dart';

class MainSettingsScreen extends StatefulWidget {
  const MainSettingsScreen({super.key});

  @override
  State<MainSettingsScreen> createState() => _MainSettingsScreenState();
}

class _MainSettingsScreenState extends State<MainSettingsScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = [
    const MailboxSettingsScreen(),
    const PaymentSettingsTab(),
    const SmsSettingsScreen(),
    const SecuritySettingsTab(),
  ];

  final List<String> _titles = ['Mailbox', 'Payments', 'SMS', 'Security'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${_titles[_currentIndex]} Settings')),
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: AppTheme.primaryColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed, // To show labels for >3 items
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.email), label: 'Mailbox'),
          BottomNavigationBarItem(icon: Icon(Icons.payment), label: 'Payments'),
          BottomNavigationBarItem(icon: Icon(Icons.sms), label: 'SMS'),
          BottomNavigationBarItem(
            icon: Icon(Icons.security),
            label: 'Security',
          ),
        ],
      ),
    );
  }
}
