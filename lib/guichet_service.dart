import 'package:cloud_firestore/cloud_firestore.dart';

/// Erreur métier avec un message prêt à afficher.
class GuichetException implements Exception {
  GuichetException(this.message);
  final String message;
}

/// Un ticket vu depuis le guichet.
class QueueTicket {
  const QueueTicket({required this.id, required this.numero, required this.prefixe, required this.statut});

  final String id;
  final int numero;
  final String prefixe;
  final String statut;

  String get label => '$prefixe-${numero.toString().padLeft(3, '0')}';
  bool get appele => statut == 'appele';
}

/// Actions du travailleur sur la file d'un service.
class GuichetService {
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _queue(String estId, String serviceId) =>
      _db.collection('establishments').doc(estId).collection('queues').doc(serviceId);

  /// Tickets en attente ou appelés d'un service, triés par numéro, en direct.
  Stream<List<QueueTicket>> tickets(String estId, String serviceId) {
    return _db.collection('tickets').where('serviceId', isEqualTo: serviceId).snapshots().map((s) {
      final list = s.docs
          .where((d) => d.data()['etablissementId'] == estId)
          .where((d) => d.data()['statut'] == 'en_attente' || d.data()['statut'] == 'appele')
          .map((d) {
        final m = d.data();
        return QueueTicket(
          id: d.id,
          numero: (m['numero'] as num?)?.toInt() ?? 0,
          prefixe: (m['prefixe'] ?? 'T') as String,
          statut: (m['statut'] ?? '') as String,
        );
      }).toList();
      list.sort((a, b) => a.numero.compareTo(b.numero));
      return list;
    });
  }

  /// État de la file (etat, ticketEnCours, dernierNumero), en direct.
  Stream<Map<String, dynamic>> queue(String estId, String serviceId) {
    return _queue(estId, serviceId).snapshots().map((d) => d.data() ?? {});
  }

  /// Appelle le prochain ticket : il passe à « appelé », la file avance,
  /// et le ticket précédemment appelé est terminé.
  Future<void> appelerSuivant(String estId, String serviceId) async {
    final snap = await _db.collection('tickets').where('serviceId', isEqualTo: serviceId).get();
    final docs = snap.docs.where((d) => d.data()['etablissementId'] == estId).toList();

    final waiting = docs.where((d) => d.data()['statut'] == 'en_attente').toList()
      ..sort((a, b) => (a.data()['numero'] as num).compareTo(b.data()['numero'] as num));
    if (waiting.isEmpty) throw GuichetException('Aucun ticket en attente.');
    final next = waiting.first;
    final previous = docs.where((d) => d.data()['statut'] == 'appele').toList();

    await _db.runTransaction((tx) async {
      final fresh = await tx.get(next.reference);
      if (fresh.data()?['statut'] != 'en_attente') {
        throw GuichetException('Ce ticket vient d\'être annulé. Réessayez.');
      }
      tx.set(_queue(estId, serviceId), {'ticketEnCours': next.data()['numero']}, SetOptions(merge: true));
      tx.update(next.reference, {'statut': 'appele', 'appeleLe': FieldValue.serverTimestamp()});
      for (final p in previous) {
        tx.update(p.reference, {'statut': 'termine'});
      }
    });
  }

  /// Termine le ticket actuellement appelé.
  Future<void> cloturer(String estId, String serviceId) async {
    final snap = await _db.collection('tickets').where('serviceId', isEqualTo: serviceId).get();
    final batch = _db.batch();
    for (final d in snap.docs) {
      if (d.data()['etablissementId'] == estId && d.data()['statut'] == 'appele') {
        batch.update(d.reference, {'statut': 'termine'});
      }
    }
    await batch.commit();
  }

  /// Ouvre ou ferme la file (les citoyens ne peuvent plus prendre de ticket si elle est fermée).
  Future<void> setOuverte(String estId, String serviceId, bool ouverte) {
    return _queue(estId, serviceId).set({'etat': ouverte ? 'ouverte' : 'fermee'}, SetOptions(merge: true));
  }
}