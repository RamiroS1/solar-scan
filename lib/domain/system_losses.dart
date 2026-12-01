/// Factores que se multiplican para obtener el rendimiento del sistema.
///
/// El código anterior no nombraba cada término. El producto histórico era
/// 0,94 × 0,98 × 0,97 × 0,98 × 0,99 × 0,985. Esos seis números quedan, en ese
/// orden, como suciedad, desajuste, cableado DC, cableado AC, inversor y
/// disponibilidad. La degradación inicial no estaba en el producto: queda en
/// 1 para no cambiar el total de 14,6 %. No son valores de una norma.
class SystemLosses {
  final double soiling;
  final double mismatch;
  final double dcWiring;
  final double acWiring;
  final double inverter;
  final double availability;
  final double initialDegradation;

  const SystemLosses({
    this.soiling = 0.94,
    this.mismatch = 0.98,
    this.dcWiring = 0.97,
    this.acWiring = 0.98,
    this.inverter = 0.99,
    this.availability = 0.985,
    this.initialDegradation = 1,
  });

  static const standard = SystemLosses();

  double get product =>
      soiling *
      mismatch *
      dcWiring *
      acWiring *
      inverter *
      availability *
      initialDegradation;

  /// Fracción que se pierde, no el factor que se conserva.
  double get lossFraction => 1 - product;

  SystemLosses copyWith({
    double? soiling,
    double? mismatch,
    double? dcWiring,
    double? acWiring,
    double? inverter,
    double? availability,
    double? initialDegradation,
  }) =>
      SystemLosses(
        soiling: soiling ?? this.soiling,
        mismatch: mismatch ?? this.mismatch,
        dcWiring: dcWiring ?? this.dcWiring,
        acWiring: acWiring ?? this.acWiring,
        inverter: inverter ?? this.inverter,
        availability: availability ?? this.availability,
        initialDegradation: initialDegradation ?? this.initialDegradation,
      );

  List<({String key, String label, double value})> get entries => [
        (key: 'soiling', label: 'Suciedad', value: soiling),
        (key: 'mismatch', label: 'Desajuste', value: mismatch),
        (key: 'dcWiring', label: 'Cableado DC', value: dcWiring),
        (key: 'acWiring', label: 'Cableado AC', value: acWiring),
        (key: 'inverter', label: 'Inversor', value: inverter),
        (key: 'availability', label: 'Disponibilidad', value: availability),
        (
          key: 'initialDegradation',
          label: 'Degradacion inicial',
          value: initialDegradation,
        ),
      ];

  SystemLosses withKey(String key, double value) => switch (key) {
        'soiling' => copyWith(soiling: value),
        'mismatch' => copyWith(mismatch: value),
        'dcWiring' => copyWith(dcWiring: value),
        'acWiring' => copyWith(acWiring: value),
        'inverter' => copyWith(inverter: value),
        'availability' => copyWith(availability: value),
        'initialDegradation' => copyWith(initialDegradation: value),
        _ => this,
      };
}

/// Ventana de la relación DC/AC. No sale de una norma: es el criterio
/// editable del proyecto. Por defecto avisa fuera de 1,00 a 1,25.
class DcAcWindow {
  final double min;
  final double max;

  const DcAcWindow({this.min = 1, this.max = 1.25});

  bool contains(double ratio) => ratio >= min && ratio <= max;
}
