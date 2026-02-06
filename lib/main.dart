import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/customer_provider.dart';
import 'package:taxiapp/providers/invoice_provider.dart';
import 'package:taxiapp/providers/driver_provider.dart';
import 'package:taxiapp/providers/trip_provider.dart';
import 'package:taxiapp/providers/notification_provider.dart';
import 'package:taxiapp/providers/message_template_provider.dart';
import 'package:taxiapp/screens/auth/splash_screen.dart';
import 'package:taxiapp/utils/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => InvoiceProvider()),
        ChangeNotifierProvider(create: (_) => DriverProvider()),
        ChangeNotifierProvider(create: (_) => TripProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => MessageTemplateProvider()),
      ],
      child: MaterialApp(
        title: 'machanTAXI',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,

        // Set initial route to splash screen
        home: const SplashScreen(),

        // Define named routes
        routes: {'/splash': (context) => const SplashScreen()},
      ),
    );
  }
}
