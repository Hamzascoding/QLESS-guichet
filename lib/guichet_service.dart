import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Lecture sûre des champs Firestore : une valeur absente ou d'un autre type
/// donne la valeur par défaut au lieu de faire planter l'application.
String lireTexte(Object? v, [String defaut = '']) => v is String ? v : defaut;
int lireEntier(Object? v, [int defaut = 0]) => v is num ? v.toInt() : defaut;
DateTime? lireDate(Object? v) => v is Timestamp ? v.toDate() : null;

/// Erreur métier. [code] est traduit à l'affichage par AppText.guichetError.
class GuichetException implements Exception {
  GuichetException(this.code);
  final String code;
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
    this.demo = false,
  });

  final String id;
  final int numero;
  final String prefixe;
  final String statut;
  final String serviceId;
  final String serviceNom;
  final String? guichetId;
  final DateTime? heureCreation;

  /// Ticket de démonstration (champ `demo: true`, posé uniquement depuis la console) :
  /// jamais expiré, pour que les files de démonstration restent visibles.
  final bool demo;

  String get label => '$prefixe-${numero.toString().padLeft(3, '0')}';
  bool get appele => statut == TicketStatus.appele;
  bool get enService => statut == TicketStatus.enService;
  bool get auGuichet => TicketStatus.auGuichet.contains(statut);
  bool get enAttente => statut == TicketStatus.enAttente;

  factory QueueTicket.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return QueueTicket(
      id: d.id,
      numero: lireEntier(m['numero']),
      prefixe: lireTexte(m['prefixe'], 'T'),
      statut: lireTexte(m['statut']),
      serviceId: lireTexte(m['serviceId']),
      serviceNom: lireTexte(m['serviceNom']),
      guichetId: m['guichetId'] is String ? m['guichetId'] as String : null,
      heureCreation: lireDate(m['heureCreation']),
      demo: m['demo'] == true,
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
      final n = lireEntier(m['numero']);
      final statut = m['statut'];
      final cree = lireDate(m['heureCreation'])?.toUtc();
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

  /// Ticket pris un jour (UTC) antérieur à [nowUtc] : il ne sera plus servi.
  /// Même découpage des jours que la numérotation (`jour`). Heure inconnue : pas ancien.
  /// Un ticket de démonstration ([demo]) n'est jamais ancien.
  static bool ticketAncien(DateTime? heureCreation, DateTime nowUtc, {bool demo = false}) {
    if (demo || heureCreation == null) return false;
    final c = heureCreation.toUtc();
    return DateTime.utc(c.year, c.month, c.day).isBefore(DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day));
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
      nom: lireTexte(m['nom'], 'Guichet'),
      numero: lireEntier(m['numero']),
      serviceIds: m['serviceIds'] is List ? (m['serviceIds'] as List).whereType<String>().toList() : const [],
      etat: lireTexte(m['etat'], GuichetEtat.ferme),
      ticketEnCoursId: m['ticketEnCoursId'] is String ? m['ticketEnCoursId'] as String : null,
    );
  }
}

/// Actions du travailleur sur son guichet et les files qu'il traite.
class GuichetService {
  final _db = FirebaseFirestore.instance;

  /// Avis de l'agent : même collection et même forme que l'application citoyen.
  Future<void> envoyerAvis(String message, String langue) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('feedback').add({
      'utilisateur': uid,
      'message': message.trim(),
      'langue': langue,
      'creeLe': FieldValue.serverTimestamp(),
    });
  }

  DocumentReference<Map<String, dynamic>> _est(String estId) =>
      _db.collection('establishments').doc(estId);

  DocumentReference<Map<String, dynamic>> _queue(String estId, String serviceId) =>
      _est(estId).collection('queues').doc(serviceId);

  DocumentReference<Map<String, dynamic>> _guichet(String estId, String guichetId) =>
      _est(estId).collection('guichets').doc(guichetId);

  /// Services d'un établissement (id → nom, temps moyen), en direct.
  Stream<Map<String, (String, int)>> services(String estId) {
    return _est(estId).collection('services').snapshots().map((snap) => {
          for (final d in snap.docs) d.id: (lireTexte(d.data()['nom']), lireEntier(d.data()['tempsMoyen'], 5)),
        });
  }

  /// Noms des services d'un établissement (id → nom), en direct.
  Stream<Map<String, String>> serviceNames(String estId) =>
      services(estId).map((m) => {for (final e in m.entries) e.key: e.value.$1});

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

  /// Tickets en attente, appelés ou en service de l'établissement (tous ses services), en direct.
  /// Les écrans filtrent par service : un changement de services d'un guichet est pris en compte
  /// sans relancer la requête. Tri : du plus ancien au plus récent.
  Stream<List<QueueTicket>> tickets(String estId) {
    // Seuls les tickets actifs de l'établissement sont lus (pas l'historique).
    return _db
        .collection('tickets')
        .where('etablissementId', isEqualTo: estId)
        .where('statut', whereIn: [TicketStatus.enAttente, ...TicketStatus.auGuichet])
        .snapshots()
        .map((s) => s.docs.map(QueueTicket.fromDoc).toList()..sort(_ordreAppel));
  }

  /// Tickets des jours précédents encore en attente, appelés ou en service : ils ne seront
  /// plus servis. Ils passent « absent » (jamais supprimés ; les tickets de démonstration,
  /// `demo: true`, ne sont pas touchés),
  /// les guichets qui les tiennent sont libérés et les files concernées remises en cohérence.
  /// Appelé à l'ouverture d'un guichet et à l'affichage du guichet ou du tableau de bord.
  Future<void> expirerAnciensTickets(String estId) async {
    final now = DateTime.now().toUtc();
    final snap = await _db
        .collection('tickets')
        .where('etablissementId', isEqualTo: estId)
        .where('statut', whereIn: [TicketStatus.enAttente, ...TicketStatus.auGuichet])
        .get();
    final anciens = snap.docs
        .where((d) => FileReconstruite.ticketAncien(lireDate(d.data()['heureCreation']), now,
            demo: d.data()['demo'] == true))
        .toList();
    if (anciens.isEmpty) return;
    final ids = {for (final d in anciens) d.id};
    final guichets = await _est(estId).collection('guichets').get();
    final writes = <void Function(WriteBatch)>[
      for (final d in anciens)
        (b) => b.update(d.reference, {'statut': TicketStatus.absent, 'termineLe': FieldValue.serverTimestamp()}),
      for (final g in guichets.docs)
        if (ids.contains(g.data()['ticketEnCoursId']))
          (b) => b.update(g.reference, {
                'ticketEnCoursId': null,
                'etat': g.data()['etat'] == GuichetEtat.ferme ? GuichetEtat.ferme : GuichetEtat.libre,
                'majLe': FieldValue.serverTimestamp(),
              }),
    ];
    for (var i = 0; i < writes.length; i += 400) {
      final batch = _db.batch();
      for (final w in writes.skip(i).take(400)) {
        w(batch);
      }
      await batch.commit();
    }
    for (final serviceId in {for (final d in anciens) lireTexte(d.data()['serviceId'])}) {
      if (serviceId.isEmpty) continue;
      await resynchroniserFile(estId, serviceId);
      await _majTicketEnCours(estId, serviceId);
    }
  }

  /// Remet `ticketEnCours` de la file à jour après la fin d'un ticket : numéro du ticket
  /// encore au guichet le plus récemment appelé dans ce service, sinon 0.
  /// [numeroFerme] : seulement si la file affiche encore ce numéro (un appel plus récent n'est pas écrasé).
  Future<void> _majTicketEnCours(String estId, String serviceId, [int? numeroFerme]) async {
    // Même requête que la liste des tickets (pas d'index composite) ; le service est filtré ici.
    final snap = await _db
        .collection('tickets')
        .where('etablissementId', isEqualTo: estId)
        .where('statut', whereIn: TicketStatus.auGuichet)
        .get();
    final encore = snap.docs
        .where((d) => d.data()['serviceId'] == serviceId)
        .map((d) => lireEntier(d.data()['numero']))
        .toList();
    final valeur = encore.isEmpty ? 0 : encore.reduce((a, b) => a > b ? a : b);
    await _db.runTransaction((tx) async {
      final q = await tx.get(_queue(estId, serviceId));
      if (!q.exists) return;
      final actuel = lireEntier(q.data()?['ticketEnCours']);
      if (numeroFerme != null && actuel != numeroFerme) return;
      if (actuel != valeur) tx.update(q.reference, {'ticketEnCours': valeur});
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
    await expirerAnciensTickets(estId);
    for (final s in g.serviceIds) {
      await resynchroniserFile(estId, s);
    }
    // Guichet relu ici : l'expiration ci-dessus a pu libérer le ticket que [g] tenait encore.
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_guichet(estId, g.id));
      tx.update(snap.reference, {
        'etat': snap.data()?['ticketEnCoursId'] == null ? GuichetEtat.libre : GuichetEtat.occupe,
        'agentUid': FirebaseAuth.instance.currentUser?.uid,
        'majLe': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Ferme le guichet. Refusé tant qu'un ticket est en cours.
  Future<void> fermer(String estId, String guichetId) async {
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_guichet(estId, guichetId));
      if (snap.data()?['ticketEnCoursId'] != null) {
        throw GuichetException('close-current-first');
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
    throw GuichetException('queue-busy');
  }

  /// Appelle le prochain ticket pour ce guichet, parmi tous ses services :
  /// le ticket en cours de CE guichet est terminé, le suivant passe à « appelé »
  /// avec le nom du guichet. Les autres guichets ne sont pas touchés.
  Future<void> appelerSuivant(String estId, Guichet g) async {
    if (g.serviceIds.isEmpty) throw GuichetException('no-service');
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
    if (candidats.isEmpty) throw GuichetException('no-waiting');

    // Si un candidat vient d'être annulé ou appelé ailleurs, on essaie le suivant.
    for (final c in candidats.take(5)) {
      (String, int)? fini; // service et numéro du ticket précédent terminé par cet appel
      final ok = await _db.runTransaction<bool>((tx) async {
        fini = null;
        // Lectures d'abord (règle des transactions Firestore).
        final gSnap = await tx.get(_guichet(estId, g.id));
        final gData = gSnap.data() ?? {};
        if (gData['etat'] == GuichetEtat.ferme) {
          throw GuichetException('guichet-closed');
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
          fini = (lireTexte(prevSnap.data()?['serviceId']), lireEntier(prevSnap.data()?['numero']));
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
      if (ok) {
        // Le ticket précédent d'un autre service ne doit plus être affiché « en cours » dans sa file.
        final f = fini;
        if (f != null && f.$1 != c.serviceId && f.$1.isNotEmpty) {
          await _majTicketEnCours(estId, f.$1, f.$2).catchError((_) {});
        }
        return;
      }
    }
    throw GuichetException('queue-changed');
  }

  /// Le citoyen appelé s'est présenté : son ticket passe « en service ».
  Future<void> commencerService(String estId, String guichetId) async {
    await _db.runTransaction((tx) async {
      final gSnap = await tx.get(_guichet(estId, guichetId));
      final id = gSnap.data()?['ticketEnCoursId'] as String?;
      if (id == null) throw GuichetException('no-current');
      final tSnap = await tx.get(_db.collection('tickets').doc(id));
      if (tSnap.data()?['statut'] != TicketStatus.appele) {
        throw GuichetException('not-called');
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
    final fini = await _db.runTransaction<(String, int)?>((tx) async {
      final gSnap = await tx.get(_guichet(estId, guichetId));
      final id = gSnap.data()?['ticketEnCoursId'] as String?;
      if (id == null) throw GuichetException('no-current');
      final tSnap = await tx.get(_db.collection('tickets').doc(id));
      final statut = tSnap.data()?['statut'];
      if (statutFinal == TicketStatus.absent && statut != TicketStatus.appele) {
        throw GuichetException('absent-only-called');
      }
      if (TicketStatus.auGuichet.contains(statut)) _terminer(tx, tSnap, statutFinal);
      tx.update(gSnap.reference, {
        'ticketEnCoursId': null,
        'etat': GuichetEtat.libre,
        'majLe': FieldValue.serverTimestamp(),
      });
      return (lireTexte(tSnap.data()?['serviceId']), lireEntier(tSnap.data()?['numero']));
    });
    // #8 : plus aucun ticket au guichet dans ce service → la file n'affiche plus de ticket « en cours ».
    if (fini != null && fini.$1.isNotEmpty) {
      await _majTicketEnCours(estId, fini.$1, fini.$2).catchError((_) {});
    }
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
