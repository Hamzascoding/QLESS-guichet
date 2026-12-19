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
}
