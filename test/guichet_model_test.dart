import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qless_guichet/guichet_service.dart';

QueueTicket _t(String statut, [int numero = 12, String serviceId = 's']) => QueueTicket(
      id: 'x$numero',
      numero: numero,
      prefixe: 'E',
      statut: statut,
      serviceId: serviceId,
      serviceNom: 'État civil',
    );

void main() {
  test('libellé du ticket sur 3 chiffres', () {
    expect(_t(TicketStatus.enAttente, 7).label, 'E-007');
  });

  test('états au guichet', () {
    expect(_t(TicketStatus.appele).auGuichet, isTrue);
    expect(_t(TicketStatus.enService).auGuichet, isTrue);
    expect(_t(TicketStatus.enAttente).auGuichet, isFalse);
    expect(_t(TicketStatus.absent).auGuichet, isFalse);
  });

  test('mêmes valeurs de statut que l\'application citoyen', () {
    expect(TicketStatus.enAttente, 'en_attente');
    expect(TicketStatus.appele, 'appele');
    expect(TicketStatus.enService, 'en_service');
    expect(TicketStatus.termine, 'termine');
    expect(TicketStatus.annule, 'annule');
    expect(TicketStatus.absent, 'absent');
  });
  group('résumé par service', () {
    final tickets = [
      _t(TicketStatus.enAttente, 3, 'a'),
      _t(TicketStatus.enAttente, 4, 'a'),
      _t(TicketStatus.enService, 2, 'a'),
      _t(TicketStatus.appele, 1, 'a'),
      _t(TicketStatus.enAttente, 9, 'b'),
    ];
    final r = ServiceQueueSummary.parService(tickets);

    test('personnes en attente et tickets au guichet', () {
      expect(r['a']!.enAttente, 2);
      expect(r['a']!.enCoursLabel, 'E-001, E-002');
      expect(r['b']!.enAttente, 1);
      expect(r['b']!.enCoursLabel, isNull);
      expect(r['b']!.texte, '1 en attente · Aucun ticket en cours');
      expect(r.containsKey('c'), isFalse);
    });

    test('services d\'un guichet réunis', () {
      final g = ServiceQueueSummary.pour(r, ['a', 'b', 'c']);
      expect(g.enAttente, 3);
      expect(g.auGuichet.length, 2);
      expect(ServiceQueueSummary.pour(r, ['c']).texte, '0 en attente · Aucun ticket en cours');
    });
  });
  group('reconstruction de la file', () {
    final now = DateTime.utc(2026, 12, 19, 10);
    Map<String, dynamic> t(int n, String statut, String u, DateTime cree) =>
        {'numero': n, 'statut': statut, 'utilisateur': u, 'heureCreation': Timestamp.fromDate(cree)};

    test('attente triée, actifs uniques, terminés et annulés exclus', () {
      final f = FileReconstruite.depuisTickets([
        t(3, TicketStatus.enAttente, 'u3', now),
        t(1, TicketStatus.termine, 'u1', now),
        t(2, TicketStatus.appele, 'u2', now),
        t(4, TicketStatus.annule, 'u4', now),
        t(5, TicketStatus.enAttente, 'u5', now),
      ], now);
      expect(f.attente, [3, 5]);
      expect(f.actifs, ['u2', 'u3', 'u5']);
      expect(f.maxNumero, 5);
    });

    test('un ancien ticket terminé ne compte pas dans la numérotation du jour', () {
      final hier = now.subtract(const Duration(days: 1));
      final f = FileReconstruite.depuisTickets([
        t(40, TicketStatus.termine, 'a', hier),
        t(2, TicketStatus.enAttente, 'b', now),
      ], now);
      expect(f.maxNumero, 2);
      // Un ancien ticket encore en attente reste dans la file et dans le maximum.
      final g = FileReconstruite.depuisTickets([t(40, TicketStatus.enAttente, 'a', hier)], now);
      expect(g.attente, [40]);
      expect(g.maxNumero, 40);
    });

    test('la file a changé entre la requête et la transaction', () {
      final a = {'dernierNumero': 4, 'attente': [3, 4], 'actifs': ['x', 'y']};
      expect(FileReconstruite.memeFile(a, {...a}), isTrue);
      expect(FileReconstruite.memeFile(a, {...a, 'dernierNumero': 5, 'attente': [3, 4, 5]}), isFalse);
      expect(FileReconstruite.memeFile(a, {...a, 'attente': [4]}), isFalse);
      expect(FileReconstruite.memeFile(null, null), isTrue);
    });
  });
}
