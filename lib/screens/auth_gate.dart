import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../auth_service.dart';
import '../l10n.dart';
import 'login_screen.dart';
import 'setup_screen.dart';

/// Non connecté → connexion. Connecté → vérifie le rôle « agent », puis choix du guichet.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return StreamBuilder<User?>(
      stream: auth.userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        return FutureBuilder<Agent>(
          key: ValueKey(user.uid),
          future: auth.loadAgent(user),
          builder: (context, a) {
            if (a.hasData) return SetupScreen(agent: a.data!);
            if (!a.hasError) return const Scaffold(body: Center(child: CircularProgressIndicator()));
            final err = a.error;
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        err is AgentException ? AppText.of(context).notAgentAccount : AppText.of(context).errLoadProfile,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(onPressed: auth.signOut, child: Text(AppText.of(context).signOut)),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
