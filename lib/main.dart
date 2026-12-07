import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const GuichetApp());
}

class GuichetApp extends StatelessWidget {
  const GuichetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QLESS Guichet',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.accent,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
        ),
      ),
      home: const AuthGate(),
    );
  }
}
