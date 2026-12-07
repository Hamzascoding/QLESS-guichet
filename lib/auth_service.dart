import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Un travailleur de guichet : compte avec le rôle « agent », rattaché à un établissement.
class Agent {
  const Agent({required this.uid, required this.nom, required this.etablissementId});
  final String uid;
  final String nom;
  final String etablissementId;
}

class AgentException implements Exception {
  AgentException(this.message);
  final String message;
}

/// Connexion du travailleur et lecture de son profil (users/{uid}).
class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  Stream<User?> get userChanges => _auth.authStateChanges();

  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> signOut() => _auth.signOut();

  /// Profil de l'agent connecté. Refuse les comptes sans rôle « agent » ou sans établissement.
  Future<Agent> loadAgent(User user) async {
    final doc = await _db.collection('users').doc(user.uid).get();
    final m = doc.data() ?? {};
    final etab = m['etablissementId'];
    if (m['role'] != 'agent' || etab is! String || etab.isEmpty) {
      throw AgentException('Ce compte n\'est pas un compte guichet.');
    }
    return Agent(uid: user.uid, nom: (m['profil'] ?? user.email ?? '') as String, etablissementId: etab);
  }

  static String message(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'E-mail ou mot de passe incorrect.';
      case 'invalid-email':
        return 'Adresse e-mail invalide.';
      case 'network-request-failed':
        return 'Pas de connexion internet. Réessayez.';
      case 'too-many-requests':
        return 'Trop de tentatives. Patientez un instant.';
      default:
        return 'Une erreur est survenue ($code).';
    }
  }
}
