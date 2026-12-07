import 'package:flutter_test/flutter_test.dart';
import 'package:qless_guichet/guichet_service.dart';

QueueTicket _t(String statut, [int numero = 12]) => QueueTicket(
      id: 'x',
      numero: numero,
      prefixe: 'E',
      statut: statut,
      serviceId: 's',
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
}
