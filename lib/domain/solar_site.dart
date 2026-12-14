import 'locale_config.dart';
import 'system_losses.dart';

/// Perfil solar de un sitio. La serie llega del backend o la escribe el usuario.
/// No hay tablas regionales en el código.
class SolarSiteProfile {
  final double latitude;
  final double longitude;
  final String regionLabel;
  final List<double> ghi;
  final List<double> temp;
  final String source;
  final bool outsideCountry;
  final DateTime? fetchedAt;

  const SolarSiteProfile({
    required this.latitude,
    required this.longitude,
    required this.regionLabel,
    required this.ghi,
    required this.temp,
    required this.source,
    this.outsideCountry = false,
    this.fetchedAt,
  });

  SolarSiteProfile copyWith({
    double? latitude,
    double? longitude,
    String? regionLabel,
    List<double>? ghi,
    List<double>? temp,
    String? source,
    bool? outsideCountry,
    DateTime? fetchedAt,
  }) =>
      SolarSiteProfile(
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        regionLabel: regionLabel ?? this.regionLabel,
        ghi: ghi ?? this.ghi,
        temp: temp ?? this.temp,
        source: source ?? this.source,
        outsideCountry: outsideCountry ?? this.outsideCountry,
        fetchedAt: fetchedAt ?? this.fetchedAt,
      );

  /// El usuario cambió los 12 GHI. La fuente deja de ser la del servicio.
  SolarSiteProfile asManualAdjustment({List<double>? ghi}) => SolarSiteProfile(
        latitude: latitude,
        longitude: longitude,
        regionLabel: regionLabel,
        ghi: ghi ?? this.ghi,
        temp: temp,
        source: 'Ajuste manual',
        outsideCountry: outsideCountry,
        fetchedAt: fetchedAt,
      );
}

/// Arma un perfil solo cuando hay coordenadas y doce GHI positivos.
class SolarSiteResolver {
  static const monthLabels = [
    'Ene',
    'Feb',
    'Mar',
    'Abr',
    'May',
    'Jun',
    'Jul',
    'Ago',
    'Sep',
    'Oct',
    'Nov',
    'Dic',
  ];

  static List<double>? parseMonthly(List<String> raw) {
    if (raw.length != 12) return null;
    final out = <double>[];
    for (final entry in raw) {
      final v = double.tryParse(entry.trim().replaceAll(',', '.'));
      if (v == null || v <= 0) return null;
      out.add(v);
    }
    return out;
  }

  static SolarSiteProfile? fromManual({
    required double? latitude,
    required double? longitude,
    required List<double>? ghiMonthly,
    List<double>? tempMonthly,
    String address = '',
  }) {
    if (latitude == null || longitude == null) return null;
    if (ghiMonthly == null || ghiMonthly.length != 12) return null;
    if (ghiMonthly.any((g) => g <= 0)) return null;

    const locale = LocaleConfig.current;
    final temp = (tempMonthly != null && tempMonthly.length == 12)
        ? List<double>.from(tempMonthly)
        : List<double>.filled(12, locale.referenceAmbientC);
    final label = address.trim().isEmpty
        ? 'Coordenadas ${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)}'
        : address.trim();

    return SolarSiteProfile(
      latitude: latitude,
      longitude: longitude,
      regionLabel: label,
      ghi: List<double>.from(ghiMonthly),
      temp: temp,
      source: 'Ajuste manual',
      outsideCountry: !locale.contains(latitude, longitude),
    );
  }

  /// Serie traída del backend. [source] y [fetchedAt] salen de la respuesta.
  static SolarSiteProfile fromFetched({
    required double latitude,
    required double longitude,
    required List<double> ghiMonthly,
    required List<double> tempMonthly,
    required String source,
    required DateTime fetchedAt,
    String address = '',
  }) {
    if (ghiMonthly.length != 12 || tempMonthly.length != 12) {
      throw ArgumentError('La serie del sitio tiene que traer 12 meses');
    }
    if (ghiMonthly.any((g) => g <= 0)) {
      throw ArgumentError('El GHI mensual tiene que ser positivo');
    }
    const locale = LocaleConfig.current;
    final label = address.trim().isEmpty
        ? 'Coordenadas ${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)}'
        : address.trim();
    return SolarSiteProfile(
      latitude: latitude,
      longitude: longitude,
      regionLabel: label,
      ghi: List<double>.from(ghiMonthly),
      temp: List<double>.from(tempMonthly),
      source: source,
      fetchedAt: fetchedAt.toUtc(),
      outsideCountry: !locale.contains(latitude, longitude),
    );
  }

  static List<String> assumptionLines(
    SolarSiteProfile? site,
    ProjectFinanceHints hints, {
    SystemLosses losses = SystemLosses.standard,
    List<String> shadeLines = const [],
  }) {
    final money = LocaleConfig.current.currencyCode;
    final lossPct = (losses.lossFraction * 100).toStringAsFixed(1);
    final shared = [
      'Moneda: $money',
      'Autoconsumo: ${(hints.selfConsumption * 100).round()} %',
      'Degradacion anual: ${(hints.degradation * 100).toStringAsFixed(1)} %',
      'Perdidas del sistema: $lossPct %',
    ];
    if (site == null) {
      return [
        'Ubicacion: sin resolver',
        'Irradiancia: faltan latitud, longitud y los 12 GHI mensuales',
        ...shared,
      ];
    }
    final ambient = LocaleConfig.current.referenceAmbientC;
    final usesReferenceTemp = site.temp.every((t) => (t - ambient).abs() < 0.05);
    final fetched = site.fetchedAt?.toUtc();
    final fetchedLabel = fetched == null
        ? null
        : '${fetched.year.toString().padLeft(4, '0')}-'
            '${fetched.month.toString().padLeft(2, '0')}-'
            '${fetched.day.toString().padLeft(2, '0')}';
    return [
      'Ubicacion: ${site.regionLabel}',
      'Latitud: ${site.latitude.toStringAsFixed(2)}°',
      'Longitud: ${site.longitude.toStringAsFixed(2)}°',
      if (site.outsideCountry)
        'Aviso: el punto esta fuera de ${LocaleConfig.current.countryName}. El calculo no se bloquea.',
      'Irradiancia: ${site.source}',
      if (fetchedLabel != null) 'Fecha de la irradiancia: $fetchedLabel',
      if (usesReferenceTemp)
        'Temperatura de referencia: ${ambient.toStringAsFixed(0)} °C en los 12 meses, hasta tener la serie del sitio'
      else
        'Temperatura: serie mensual de ${site.source}',
      ...shared,
      ...shadeLines,
    ];
  }
}

/// Evita acoplar el perfil solar a [FinancialInputs].
class ProjectFinanceHints {
  final double selfConsumption;
  final double degradation;
  const ProjectFinanceHints({
    this.selfConsumption = 0.75,
    this.degradation = 0.005,
  });
}
