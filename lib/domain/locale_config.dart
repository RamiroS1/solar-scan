/// Configuración regional de la app. El dominio no nombra un país en las
/// fórmulas: moneda, tarifa inicial, costo por Wp y la caja geográfica salen
/// de aquí. El perfil activo es Colombia.
class LocaleConfig {
  final String countryName;
  final String countryCode;
  final String currencyCode;
  final String currencySymbol;
  final String thousandsSeparator;
  final int moneyDecimals;

  /// No son cifras de mercado. Cero obliga a escribirlas en el proyecto;
  /// no se publica una tarifa ni un COP/Wp inventados.
  final double defaultTariffPerKwh;
  final double defaultCostPerWp;

  /// Ambiente de referencia (°C) mientras no haya serie climática del sitio.
  /// 20 °C es la temperatura ambiente de la definición de NOCT, no el clima
  /// de una ciudad.
  final double referenceAmbientC;

  final GeoBox bounds;

  const LocaleConfig({
    required this.countryName,
    required this.countryCode,
    required this.currencyCode,
    required this.currencySymbol,
    required this.thousandsSeparator,
    required this.moneyDecimals,
    required this.defaultTariffPerKwh,
    required this.defaultCostPerWp,
    required this.referenceAmbientC,
    required this.bounds,
  });

  static const colombia = LocaleConfig(
    countryName: 'Colombia',
    countryCode: 'CO',
    currencyCode: 'COP',
    currencySymbol: r'$',
    thousandsSeparator: '.',
    moneyDecimals: 0,
    defaultTariffPerKwh: 0,
    defaultCostPerWp: 0,
    referenceAmbientC: 20,
    // Territorio continental y San Andrés, con un margen pequeño.
    bounds: GeoBox(
      minLat: -4.3,
      maxLat: 13.5,
      minLon: -81.8,
      maxLon: -66.8,
    ),
  );

  static const current = colombia;

  bool contains(double latitude, double longitude) =>
      bounds.contains(latitude, longitude);
}

class GeoBox {
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  const GeoBox({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });

  bool contains(double latitude, double longitude) =>
      latitude >= minLat &&
      latitude <= maxLat &&
      longitude >= minLon &&
      longitude <= maxLon;
}
