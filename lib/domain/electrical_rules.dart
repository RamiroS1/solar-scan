/// Reglas del borrador de strings. No son la NTC 2050 ni el RETIE.
///
/// Cada factor que no está citado con artículo queda por confirmar y no
/// entra en la cuenta.
class ElectricalRules {
  static const name = 'Borrador de strings';
  static const version = '2026-12-13';

  static const factors = <ElectricalFactor>[
    ElectricalFactor(
      id: 'voc-temp',
      summary:
          'Voc a la temperatura minima con el coeficiente de Voc de la ficha',
      citation:
          'El factor de tabla de la NTC 2050 seccion 690 queda por confirmar y no se aplica.',
    ),
    ElectricalFactor(
      id: 'vmp-coeff',
      summary:
          'Vmp usa el coeficiente de Pmax porque la ficha no trae coeficiente de Vmp',
      citation: 'por confirmar',
    ),
    ElectricalFactor(
      id: 'isc-factor',
      summary:
          'La corriente comparada es Isc a la temperatura maxima, sin multiplicador',
      citation:
          'El factor de corriente continua de la NTC 2050 seccion 690 queda por confirmar y no se aplica.',
    ),
    ElectricalFactor(
      id: 'mppt-current',
      summary:
          'maxInputCurrentA se toma como limite de un MPPT y los strings se reparten entre los MPPT de la ficha',
      citation: 'por confirmar',
    ),
  ];

  static String get notice =>
      '$name $version. Los factores de la NTC 2050 seccion 690 y del RETIE '
      '(Resolucion 40117 de 2024) que no tienen articulo citado quedan por confirmar.';
}

class ElectricalFactor {
  final String id;
  final String summary;
  final String citation;

  const ElectricalFactor({
    required this.id,
    required this.summary,
    required this.citation,
  });
}
