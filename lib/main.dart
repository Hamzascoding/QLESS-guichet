import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_colors.dart';
import 'firebase_options.dart';
import 'l10n.dart';
import 'screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppSettings.initFromDevice(WidgetsBinding.instance.platformDispatcher.locale);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const GuichetApp());
}

class GuichetApp extends StatelessWidget {
  const GuichetApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Toute l'application se reconstruit quand la langue change ; en arabe, Flutter passe
    // automatiquement l'interface de droite à gauche (RTL).
    return ValueListenableBuilder<Locale>(
      valueListenable: AppSettings.locale,
      builder: (context, locale, _) => MaterialApp(
      title: 'QLESS Guichet',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppSettings.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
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
      ),
    );
  }
}
