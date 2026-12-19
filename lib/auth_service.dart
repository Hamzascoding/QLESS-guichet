import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'l10n.dart';

/// Un travailleur de guichet : compte avec le rôle « agent », rattaché à un établissement.
class Agent {
  const Agent({required this.uid, required this.nom, required this.etablissementId});
  final String uid;
  final String nom;
  final String etablissementId;
}

/// Compte connecté qui n'est pas un compte guichet (texte : AppText.notAgentAccount).
class AgentException implements Exception {}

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
      throw AgentException();
    }
    // Langue enregistrée par l'agent (sélecteur de langue en bas des écrans).
    if (m['langue'] is String) AppSettings.setCode(m['langue']);
    final nom = m['profil'] is String ? m['profil'] as String : (user.email ?? '');
    return Agent(uid: user.uid, nom: nom, etablissementId: etab);
  }

  /// Change la langue affichée et la mémorise dans le profil de l'agent connecté.
  Future<void> setLanguage(String code) async {
    AppSettings.setCode(code);
    final uid = _auth.currentUser?.uid;
    if (uid != null) await _db.collection('users').doc(uid).update({'langue': code});
  }
}
