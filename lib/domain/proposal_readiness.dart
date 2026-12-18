import '../models.dart';

/// Datos sin los que la propuesta saldría con cifras vacías: capex 0,
/// ahorro 0 o retorno de 0 años. La tarifa y el costo por Wp vienen en 0
/// por defecto (no hay cifra de mercado en el código), así que el
/// instalador tiene que escribirlos antes de enviar nada al cliente.
class ProposalReadiness {
  static List<String> missing(Project quoted, {required double annualKwh}) => [
        if (quoted.finance.tariffPerKwh <= 0)
          'Falta la tarifa (${quoted.finance.currency.trim()} por kWh).',
        if (quoted.finance.costPerWp <= 0) 'Falta el costo por Wp del sistema.',
        if (annualKwh <= 0)
          'Sin produccion estimada: falta el sitio o los paneles.',
      ];

  static bool isReady(Project quoted, {required double annualKwh}) =>
      missing(quoted, annualKwh: annualKwh).isEmpty;
}
