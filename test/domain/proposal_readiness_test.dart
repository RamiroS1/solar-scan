import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/proposal_readiness.dart';
import 'package:solarscan/models.dart';

Project _priced() {
  final p = Project(id: 'p', customer: 'Casa', address: 'Chapinero');
  p.finance
    ..tariffPerKwh = 950
    ..costPerWp = 3500;
  return p;
}

void main() {
  test('a new project cannot be proposed: tariff and cost per Wp are zero', () {
    final p = Project(id: 'p', customer: 'Casa', address: 'Chapinero');
    final missing = ProposalReadiness.missing(p, annualKwh: 6000);
    expect(missing, hasLength(2));
    expect(missing.join(' '), contains('tarifa'));
    expect(missing.join(' '), contains('costo por Wp'));
    expect(ProposalReadiness.isReady(p, annualKwh: 6000), isFalse);
  });

  test('zero production blocks the proposal too', () {
    final missing = ProposalReadiness.missing(_priced(), annualKwh: 0);
    expect(missing, hasLength(1));
    expect(missing.single, contains('produccion'));
  });

  test('tariff, cost and production present: ready', () {
    expect(ProposalReadiness.missing(_priced(), annualKwh: 6000), isEmpty);
    expect(ProposalReadiness.isReady(_priced(), annualKwh: 6000), isTrue);
  });
}
