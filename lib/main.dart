import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; 
import 'splash.dart'; // ✅ Splash screen
import 'login.dart';
import 'dashboard.dart';
import 'monitor_waste_page.dart';
import 'notifications_page.dart'; // ✅ NEW

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Waste Dashboard',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.green,
      ),

      // Start with SplashScreen
      home: const SplashScreen(),

      // Named routes
      routes: {
        '/login': (context) => const LoginPage(),
        '/dashboard': (context) => const DashboardPage(),
        '/monitor': (context) => const MonitorWastePage(),
        '/notifications': (context) => const NotificationsPage(),
      },
    );
  }
}
