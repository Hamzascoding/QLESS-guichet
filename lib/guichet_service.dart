import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Erreur métier avec un message prêt à afficher.
class GuichetException implements Exception {
  GuichetException(this.message);
  final String message;
}

/// Statuts d'un ticket : mêmes valeurs que dans l'application citoyen.
class TicketStatus {
  static const enAttente = 'en_attente';
  static const appele = 'appele';
  static const enService = 'en_service';
  static const termine = 'termine';
  static const annule = 'annule';
  static const absent = 'absent';

  /// Ticket pris en charge par un guichet (appelé ou en service).
  static const auGuichet = [appele, enService];
}

/// États d'un guichet.
class GuichetEtat {
  static const libre = 'libre';
  static const occupe = 'occupe';
  static const ferme = 'ferme';
}

/// Un ticket vu depuis le guichet.
class QueueTicket {
  const QueueTicket({
    required this.id,
    required this.numero,
    required this.prefixe,
    required this.statut,
    required this.serviceId,
    required this.serviceNom,
    this.guichetId,
    this.heureCreation,
  });

  final String id;
  final int numero;
  final String prefixe;
  final String statut;
  final String serviceId;
  final String serviceNom;
  final String? guichetId;
  final DateTime? heureCreation;

  String get label => '$prefixe-${numero.toString().padLeft(3, '0')}';
  bool get appele => statut == TicketStatus.appele;
  bool get enService => statut == TicketStatus.enService;
  bool get auGuichet => TicketStatus.auGuichet.contains(statut);
  bool get enAttente => statut == TicketStatus.enAttente;

  factory QueueTicket.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return QueueTicket(
      id: d.id,
      numero: (m['numero'] as num?)?.toInt() ?? 0,
      prefixe: (m['prefixe'] ?? 'T') as String,
      statut: (m['statut'] ?? '') as String,
      serviceId: (m['serviceId'] ?? '') as String,
      serviceNom: (m['serviceNom'] ?? '') as String,
      guichetId: m['guichetId'] as String?,
      heureCreation: (m['heureCreation'] as Timestamp?)?.toDate(),
    );
  }
}

/// État d'une file vu depuis les tickets réels : personnes en attente
/// et ticket(s) actuellement traité(s) par un guichet (appelé ou en service).
class ServiceQueueSummary {
  const ServiceQueueSummary({this.enAttente = 0, this.auGuichet = const []});

  final int enAttente;
  final List<QueueTicket> auGuichet;

  /// « C-031 » (plusieurs guichets : « C-031, C-032 »), ou null si aucun.
  String? get enCoursLabel => auGuichet.isEmpty ? null : auGuichet.map((t) => t.label).join(', ');

  /// Texte court : « 3 en attente · En cours : C-031 ».
  String get texte {
    final attente = '$enAttente en attente';
    final cours = enCoursLabel;
    return cours == null ? '$attente · Aucun ticket en cours' : '$attente · En cours : $cours';
  }

  /// Résumé par service (id du service → résumé), à partir des tickets actifs.
  static Map<String, ServiceQueueSummary> parService(Iterable<QueueTicket> tickets) {
    final attente = <String, int>{};
    final auGuichet = <String, List<QueueTicket>>{};
    for (final t in tickets) {
      if (t.enAttente) attente[t.serviceId] = (attente[t.serviceId] ?? 0) + 1;
      if (t.auGuichet) (auGuichet[t.serviceId] ??= []).add(t);
    }
    return {
      for (final id in {...attente.keys, ...auGuichet.keys})
        id: ServiceQueueSummary(
          enAttente: attente[id] ?? 0,
          auGuichet: (auGuichet[id] ?? [])..sort((a, b) => a.numero.compareTo(b.numero)),
        ),
    };
  }

  /// Résumé de plusieurs services réunis (les services d'un guichet).
  static ServiceQueueSummary pour(Map<String, ServiceQueueSummary> parService, Iterable<String> serviceIds) {
    var n = 0;
    final cours = <QueueTicket>[];
    for (final id in serviceIds) {
      final s = parService[id];
      if (s == null) continue;
      n += s.enAttente;
      cours.addAll(s.auGuichet);
    }
    return ServiceQueueSummary(enAttente: n, auGuichet: cours);
  }
}

/// Contenu de la file (`attente`, `actifs`) recalculé depuis les tickets réels.
class FileReconstruite {
  const FileReconstruite({required this.attente, required this.actifs, required this.maxNumero});

  final List<int> attente; // numéros en attente, triés
  final List<String> actifs; // citoyens avec un ticket en attente ou au guichet
  final int maxNumero; // plus grand numéro du jour ou encore actif

  /// [tickets] : données des tickets d'un service. [nowUtc] : maintenant, en UTC.
  /// Numérotation remise à 1 chaque jour (UTC) : pour le maximum, seuls comptent
  /// les tickets du jour et les tickets encore actifs.
  static FileReconstruite depuisTickets(Iterable<Map<String, dynamic>> tickets, DateTime nowUtc) {
    final attente = <int>[];
    final actifs = <String>{};
    var maxNumero = 0;
    for (final m in tickets) {
      final n = (m['numero'] as num?)?.toInt() ?? 0;
      final statut = m['statut'];
      final cree = (m['heureCreation'] as Timestamp?)?.toDate().toUtc();
      final duJour = cree == null ||
          (cree.year == nowUtc.year && cree.month == nowUtc.month && cree.day == nowUtc.day);
      final actif = statut == TicketStatus.enAttente || TicketStatus.auGuichet.contains(statut);
      if ((duJour || actif) && n > maxNumero) maxNumero = n;
      if (statut == TicketStatus.enAttente) attente.add(n);
      if (actif && m['utilisateur'] is String) actifs.add(m['utilisateur'] as String);
    }
    attente.sort();
    return FileReconstruite(attente: attente, actifs: actifs.toList()..sort(), maxNumero: maxNumero);
  }

  /// Vrai si la file n'a pas reçu de nouveau ticket ni d'annulation entre deux lectures.
  static bool memeFile(Map<String, dynamic>? a, Map<String, dynamic>? b) {
    String cle(Map<String, dynamic>? m) =>
        '${m?['dernierNumero']}|${m?['attente']}|${m?['actifs']}|${m?['jour']}';
    return cle(a) == cle(b);
  }
}

/// Un guichet (poste de travail) d'un établissement.
/// Stocké dans establishments/{id}/guichets/{guichetId}.
class Guichet {
  const Guichet({
    required this.id,
    required this.nom,
    required this.numero,
    required this.serviceIds,
    required this.etat,
    this.ticketEnCoursId,
  });

  final String id;
  final String nom;
  final int numero;
  final List<String> serviceIds;
  final String etat;
  final String? ticketEnCoursId;

  bool get ouvert => etat != GuichetEtat.ferme;

  factory Guichet.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Guichet(
      id: d.id,
      nom: (m['nom'] ?? 'Guichet') as String,
      numero: (m['numero'] as num?)?.toInt() ?? 0,
      serviceIds: (m['serviceIds'] as List?)?.whereType<String>().toList() ?? const [],
      etat: (m['etat'] ?? GuichetEtat.ferme) as String,
      ticketEnCoursId: m['ticketEnCoursId'] as String?,
    );
  }
}

/// Actions du travailleur sur son guichet et les files qu'il traite.
class GuichetService {
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _est(String estId) =>
      _db.collection('establishments').doc(estId);

  DocumentReference<Map<String, dynamic>> _queue(String estId, String serviceId) =>
      _est(estId).collection('queues').doc(serviceId);

  DocumentReference<Map<String, dynamic>> _guichet(String estId, String guichetId) =>
      _est(estId).collection('guichets').doc(guichetId);

  /// Services d'un établissement (id → nom, temps moyen), pour le tableau de bord.
  Future<Map<String, (String, int)>> services(String estId) async {
    final snap = await _est(estId).collection('services').get();
    return {
      for (final d in snap.docs)
        d.id: ((d.data()['nom'] ?? '') as String, (d.data()['tempsMoyen'] as num?)?.toInt() ?? 5),
    };
  }

  /// Noms des services d'un établissement (id → nom).
  Future<Map<String, String>> serviceNames(String estId) async {
    final snap = await _est(estId).collection('services').get();
    return {for (final d in snap.docs) d.id: (d.data()['nom'] ?? '') as String};
  }

  /// Guichets d'un établissement, triés par numéro, en direct.
  Stream<List<Guichet>> guichets(String estId) {
    return _est(estId).collection('guichets').snapshots().map((s) {
      final list = s.docs.map(Guichet.fromDoc).toList()
        ..sort((a, b) => a.numero.compareTo(b.numero));
      return list;
    });
  }

  /// Un guichet, en direct.
  Stream<Guichet> guichet(String estId, String guichetId) =>
      _guichet(estId, guichetId).snapshots().map(Guichet.fromDoc);

  /// Détection des guichets. L'API des établissements n'existe pas encore :
  /// si l'établissement n'a aucun guichet, on crée un guichet par service actif.
  /// Quand l'API existera, cette méthode importera ses guichets (champ externalId).
  Future<void> detecterGuichets(String estId) async {
    final existing = await _est(estId).collection('guichets').limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final services = await _est(estId).collection('services').get();
    final actifs = services.docs.where((d) => d.data()['actif'] != false).toList();
    final batch = _db.batch();
    for (var i = 0; i < actifs.length; i++) {
      batch.set(_est(estId).collection('guichets').doc(), {
        'nom': 'Guichet ${i + 1}',
        'numero': i + 1,
        'serviceIds': [actifs[i].id],
        'etat': GuichetEtat.ferme,
        'agentUid': null,
        'ticketEnCoursId': null,
        'externalId': null,
        'majLe': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  /// Tickets en attente ou appelés des services du guichet, en direct.
  /// Tri : en attente du plus ancien au plus récent.
  Stream<List<QueueTicket>> tickets(String estId, List<String> serviceIds) {
    if (serviceIds.isEmpty) return Stream.value(const <QueueTicket>[]);
    // Seuls les tickets actifs de l'établissement sont lus (pas l'historique).
    return _db
        .collection('tickets')
        .where('etablissementId', isEqualTo: estId)
        .where('statut', whereIn: [TicketStatus.enAttente, ...TicketStatus.auGuichet])
        .snapshots()
        .map((s) {
          final list = s.docs
              .where((d) => serviceIds.contains(d.data()['serviceId']))
              .map(QueueTicket.fromDoc)
              .toList()
            ..sort(_ordreAppel);
          return list;
        });
  }

  /// Plus ancien d'abord ; à heure égale ou inconnue, plus petit numéro d'abord.
  static int _ordreAppel(QueueTicket a, QueueTicket b) {
    final ha = a.heureCreation, hb = b.heureCreation;
    if (ha != null && hb != null && ha != hb) return ha.compareTo(hb);
    if (ha == null && hb != null) return 1;
    if (ha != null && hb == null) return -1;
    return a.numero.compareTo(b.numero);
  }

  /// État des files des services (id → données de la file), en direct.
  Stream<Map<String, Map<String, dynamic>>> queues(String estId) {
    return _est(estId).collection('queues').snapshots().map(
          (s) => {for (final d in s.docs) d.id: d.data()},
        );
  }

  /// Ouvre le guichet et remet ses files en cohérence avec les tickets réels.
  Future<void> ouvrir(String estId, Guichet g) async {
    for (final s in g.serviceIds) {
      await resynchroniserFile(estId, s);
    }
    await _guichet(estId, g.id).update({
      'etat': g.ticketEnCoursId == null ? GuichetEtat.libre : GuichetEtat.occupe,
      'agentUid': FirebaseAuth.instance.currentUser?.uid,
      'majLe': FieldValue.serverTimestamp(),
    });
  }

  /// Ferme le guichet. Refusé tant qu'un ticket est en cours.
  Future<void> fermer(String estId, String guichetId) async {
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_guichet(estId, guichetId));
      if (snap.data()?['ticketEnCoursId'] != null) {
        throw GuichetException('Clôturez d\'abord le ticket en cours.');
      }
      tx.update(snap.reference, {
        'etat': GuichetEtat.ferme,
        'agentUid': null,
        'majLe': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Reconstruit `attente` (numéros en attente) et `actifs` (citoyens avec un ticket actif)
  /// à partir des tickets réels. Corrige les anciennes données et les files de démonstration.
  ///
  /// Les tickets sont lus hors transaction (une requête ne peut pas y entrer). Pour ne pas
  /// écraser un ticket pris ou annulé pendant ce temps, la file est relue dans la transaction :
  /// si elle a changé depuis la requête, on recommence (chaque prise ou annulation modifie la file).
  Future<void> resynchroniserFile(String estId, String serviceId) async {
    for (var essai = 0; essai < 3; essai++) {
      final avant = (await _queue(estId, serviceId).get()).data();
      // Le filtre sur etablissementId est exigé par les règles de sécurité.
      final snap = await _db
          .collection('tickets')
          .where('etablissementId', isEqualTo: estId)
          .where('serviceId', isEqualTo: serviceId)
          .get();
      final now = DateTime.now().toUtc();
      final file = FileReconstruite.depuisTickets(snap.docs.map((d) => d.data()), now);
      final ok = await _db.runTransaction<bool>((tx) async {
        final q = await tx.get(_queue(estId, serviceId));
        if (!FileReconstruite.memeFile(avant, q.data())) return false;
        final jour = now.year * 10000 + now.month * 100 + now.day;
        final memeJour = (q.data()?['jour'] as num?)?.toInt() == jour;
        final dernier = memeJour ? (q.data()?['dernierNumero'] as num?)?.toInt() ?? 0 : 0;
        tx.set(
          q.reference,
          {
            'attente': file.attente,
            'actifs': file.actifs,
            'dernierNumero': dernier > file.maxNumero ? dernier : file.maxNumero,
          },
          SetOptions(merge: true),
        );
        return true;
      });
      if (ok) return;
    }
    throw GuichetException('La file change trop vite. Réessayez.');
  }

  /// Appelle le prochain ticket pour ce guichet, parmi tous ses services :
  /// le ticket en cours de CE guichet est terminé, le suivant passe à « appelé »
  /// avec le nom du guichet. Les autres guichets ne sont pas touchés.
  Future<void> appelerSuivant(String estId, Guichet g) async {
    if (g.serviceIds.isEmpty) throw GuichetException('Aucun service affecté à ce guichet.');
    final snap = await _db
        .collection('tickets')
        .where('etablissementId', isEqualTo: estId)
        .where('statut', isEqualTo: TicketStatus.enAttente)
        .get();
    final candidats = snap.docs
        .where((d) => g.serviceIds.contains(d.data()['serviceId']))
        .map(QueueTicket.fromDoc)
        .toList()
      ..sort(_ordreAppel);
    if (candidats.isEmpty) throw GuichetException('Aucun ticket en attente.');

    // Si un candidat vient d'être annulé ou appelé ailleurs, on essaie le suivant.
    for (final c in candidats.take(5)) {
      final ok = await _db.runTransaction<bool>((tx) async {
        // Lectures d'abord (règle des transactions Firestore).
        final gSnap = await tx.get(_guichet(estId, g.id));
        final gData = gSnap.data() ?? {};
        if (gData['etat'] == GuichetEtat.ferme) {
          throw GuichetException('Ce guichet est fermé.');
        }
        final ticketRef = _db.collection('tickets').doc(c.id);
        final tSnap = await tx.get(ticketRef);
        if (tSnap.data()?['statut'] != TicketStatus.enAttente) return false;

        final prevId = gData['ticketEnCoursId'] as String?;
        DocumentSnapshot<Map<String, dynamic>>? prevSnap;
        if (prevId != null) prevSnap = await tx.get(_db.collection('tickets').doc(prevId));

        // Écritures.
        if (prevSnap != null && TicketStatus.auGuichet.contains(prevSnap.data()?['statut'])) {
          _terminer(tx, prevSnap);
        }
        tx.update(ticketRef, {
          'statut': TicketStatus.appele,
          'appeleLe': FieldValue.serverTimestamp(),
          'guichetId': g.id,
          'guichetNom': gData['nom'] ?? g.nom,
        });
        tx.set(
          _queue(estId, c.serviceId),
          {
            'ticketEnCours': c.numero,
            'attente': FieldValue.arrayRemove([c.numero]),
          },
          SetOptions(merge: true),
        );
        tx.update(gSnap.reference, {
          'ticketEnCoursId': c.id,
          'etat': GuichetEtat.occupe,
          'majLe': FieldValue.serverTimestamp(),
        });
        return true;
      });
      if (ok) return;
    }
    throw GuichetException('La file vient de changer. Réessayez.');
  }

  /// Le citoyen appelé s'est présenté : son ticket passe « en service ».
  Future<void> commencerService(String estId, String guichetId) async {
    await _db.runTransaction((tx) async {
      final gSnap = await tx.get(_guichet(estId, guichetId));
      final id = gSnap.data()?['ticketEnCoursId'] as String?;
      if (id == null) throw GuichetException('Aucun ticket en cours.');
      final tSnap = await tx.get(_db.collection('tickets').doc(id));
      if (tSnap.data()?['statut'] != TicketStatus.appele) {
        throw GuichetException('Ce ticket n\'est plus à l\'état « appelé ».');
      }
      tx.update(tSnap.reference, {
        'statut': TicketStatus.enService,
        'debutServiceLe': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Termine le ticket en cours de CE guichet uniquement (appelé ou en service).
  Future<void> cloturer(String estId, String guichetId) =>
      _liberer(estId, guichetId, TicketStatus.termine);

  /// Le citoyen appelé ne s'est pas présenté : ticket « absent », le guichet est libéré.
  Future<void> marquerAbsent(String estId, String guichetId) =>
      _liberer(estId, guichetId, TicketStatus.absent);

  Future<void> _liberer(String estId, String guichetId, String statutFinal) async {
    await _db.runTransaction((tx) async {
      final gSnap = await tx.get(_guichet(estId, guichetId));
      final id = gSnap.data()?['ticketEnCoursId'] as String?;
      if (id == null) throw GuichetException('Aucun ticket en cours.');
      final tSnap = await tx.get(_db.collection('tickets').doc(id));
      final statut = tSnap.data()?['statut'];
      if (statutFinal == TicketStatus.absent && statut != TicketStatus.appele) {
        throw GuichetException('Seul un ticket appelé peut être marqué absent.');
      }
      if (TicketStatus.auGuichet.contains(statut)) _terminer(tx, tSnap, statutFinal);
      tx.update(gSnap.reference, {
        'ticketEnCoursId': null,
        'etat': GuichetEtat.libre,
        'majLe': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Passe un ticket du guichet à son statut final (« terminé » ou « absent »)
  /// et libère le citoyen dans sa file (il peut reprendre un ticket).
  void _terminer(Transaction tx, DocumentSnapshot<Map<String, dynamic>> t,
      [String statutFinal = TicketStatus.termine]) {
    final m = t.data()!;
    tx.update(t.reference, {'statut': statutFinal, 'termineLe': FieldValue.serverTimestamp()});
    tx.set(
      _queue(m['etablissementId'] as String, m['serviceId'] as String),
      {'actifs': FieldValue.arrayRemove([m['utilisateur']])},
      SetOptions(merge: true),
    );
  }

  /// Ouvre ou ferme la file d'un service (les citoyens ne peuvent plus prendre de ticket si elle est fermée).
  Future<void> setOuverte(String estId, String serviceId, bool ouverte) {
    return _queue(estId, serviceId).set({'etat': ouverte ? 'ouverte' : 'fermee'}, SetOptions(merge: true));
  }
}
