import 'dart:ui';

import 'catalog/equipment.dart';
import 'domain/grid.dart';
import 'domain/locale_config.dart';
import 'domain/solar_site.dart';
import 'domain/system_losses.dart';

enum ProjectStatus { draft, sent, approved, installed }

enum PanelOrientation { portrait, landscape }

enum CaptureMode { lidar, photogrammetry, satellite }

/// Modo de captura del contorno del techo.
enum RoofDrawMode { freehand, rectangle }

/// Recibo anual, o lista de equipos.
enum ConsumptionMode { bill, loads }

class LoadItem {
  final String id;
  String name;
  int quantity;
  double watts;
  double hoursPerDay;
  double daysPerWeek;
  String source;

  LoadItem({
    required this.id,
    required this.name,
    this.quantity = 1,
    required this.watts,
    required this.hoursPerDay,
    this.daysPerWeek = 7,
    this.source = 'sin verificar',
  });
}

class PanelModule {
  final String id;
  final String brand;
  final String model;
  final double widthM;
  final double heightM;
  final double wp;
  final double tempCoeff; // %/C de Pmax
  /// Null si la ficha no trae NOCT. El motor usa 45 °C en ese caso.
  final double? noct;
  final double? efficiency;
  final double? voc;
  final double? isc;
  final double? vmp;
  final double? imp;
  final double? tempCoeffVoc;
  final double? tempCoeffIsc;
  final double? powerToleranceW;
  final double? firstYearDegradation;
  final double? annualDegradation;
  final int? cells;
  final double? weightKg;
  final String? datasheetUrl;
  final String? verifiedOn;
  /// "verificado" o "sin verificar".
  final String verification;

  const PanelModule({
    required this.id,
    required this.brand,
    required this.model,
    required this.widthM,
    required this.heightM,
    required this.wp,
    this.tempCoeff = -0.35,
    this.noct,
    this.efficiency,
    this.voc,
    this.isc,
    this.vmp,
    this.imp,
    this.tempCoeffVoc,
    this.tempCoeffIsc,
    this.powerToleranceW,
    this.firstYearDegradation,
    this.annualDegradation,
    this.cells,
    this.weightKg,
    this.datasheetUrl,
    this.verifiedOn,
    this.verification = 'sin verificar',
  });

  double get areaM2 => widthM * heightM;
  String get name => '$brand $model';
  bool get isVerified => verification == 'verificado';

  /// Medidas de la ficha TSM-NEG9R.25 450 W, no del ancho 1,096 m anterior.
  static const trina450 = PanelModule(
    id: 'trina450',
    brand: 'Trina',
    model: 'Vertex S+ 450W',
    widthM: 1.134,
    heightM: 1.762,
    wp: 450,
    tempCoeff: -0.29,
    noct: 43,
    efficiency: 22.5,
    voc: 52.9,
    isc: 10.74,
    vmp: 44.6,
    imp: 10.09,
    verification: 'verificado',
  );

  static List<PanelModule> get catalog => PanelCatalog.items;
}

class PanelCatalog {
  static List<PanelModule>? loaded;
  static List<PanelModule> get items => loaded ?? [PanelModule.trina450];
}

/// Zona de exclusion sobre el techo. Coordenadas en metros, plano horizontal.
class Obstacle {
  final String id;
  final String label;
  final List<Offset> outline;
  final double heightM;
  final double clearanceM;

  const Obstacle({
    required this.id,
    required this.label,
    required this.outline,
    this.heightM = 0.8,
    this.clearanceM = 0.3,
  });
}

/// Un agua del techo. `outline` va en METROS sobre la proyeccion horizontal,
/// con origen arbitrario; el area real se obtiene dividiendo por cos(tilt).
class RoofFacet {
  final String id;
  String name;
  List<Offset> outline;
  double tiltDeg;
  double azimuthDeg; // 0=N, 90=E, 180=S
  List<Obstacle> obstacles;
  CaptureMode mode;

  RoofFacet({
    required this.id,
    required this.name,
    required this.outline,
    this.tiltDeg = 20,
    this.azimuthDeg = 180,
    List<Obstacle>? obstacles,
    this.mode = CaptureMode.lidar,
  }) : obstacles = obstacles ?? [];
}

class PanelPlacement {
  final String facetId;
  final Offset centerRoof; // metros, en el plano desdoblado del techo
  final PanelOrientation orientation;
  const PanelPlacement(this.facetId, this.centerRoof, this.orientation);
}

class FinancialInputs {
  double costPerWp;
  double tariffPerKwh;
  double escalation;
  double discountRate;
  double degradation;
  double selfConsumption;
  int horizonYears;
  String currency;
  /// Plazo del credito en meses. 0 = no mostrar cuota.
  int loanTermMonths;
  /// Tasa efectiva anual del credito. La pone el instalador; defecto 0.
  double loanAnnualRate;

  FinancialInputs({
    double? costPerWp,
    double? tariffPerKwh,
    this.escalation = .05,
    this.discountRate = .10,
    this.degradation = .005,
    this.selfConsumption = .75,
    this.horizonYears = 25,
    String? currency,
    this.loanTermMonths = 60,
    this.loanAnnualRate = 0,
  })  : costPerWp = costPerWp ?? LocaleConfig.current.defaultCostPerWp,
        tariffPerKwh = tariffPerKwh ?? LocaleConfig.current.defaultTariffPerKwh,
        currency = currency ?? '${LocaleConfig.current.currencyCode} ';
}

class ProductionResult {
  final List<double> monthly;
  final double annual;
  final double specificYield;

  /// Fracción del haz directo que los obstáculos tapan, ponderada por la
  /// energía de ese haz. Cero cuando no hay obstáculos.
  final double shadeOnBeam;
  final List<String> shadeLines;

  const ProductionResult(
    this.monthly,
    this.annual,
    this.specificYield, {
    this.shadeOnBeam = 0,
    this.shadeLines = const [],
  });
}

/// Linea del desglose economico.
class QuoteLine {
  final String label;
  final double amount;
  final String? detail;
  const QuoteLine(this.label, this.amount, {this.detail});
}

/// Desglose completo de la inversion.
class QuoteBreakdown {
  final List<QuoteLine> lines;
  final double total;
  const QuoteBreakdown({required this.lines, required this.total});
}

/// Item del BOM (lista de materiales).
class BomLineItem {
  final String category;
  final String description;
  final String quantity;
  final bool included;
  const BomLineItem({
    required this.category,
    required this.description,
    required this.quantity,
    this.included = true,
  });
}

class FinancialResult {
  final double capex;
  final double firstYear;
  final double payback;
  final double cumulative;
  final double npv;
  final double? irr;
  final List<double> cumulativeFlow;
  final QuoteBreakdown? breakdown;
  const FinancialResult({
    required this.capex,
    required this.firstYear,
    required this.payback,
    required this.cumulative,
    required this.npv,
    required this.irr,
    required this.cumulativeFlow,
    this.breakdown,
  });
}

/// Participacion de cada rubro sobre el costo base (costPerWp x kWp).
class PricingShares {
  final double panelShare;
  final double inverterShare;
  final double mountingShare;
  final double laborShare;
  final double permitsShare;
  final double monitoringShare;

  const PricingShares({
    this.panelShare = 0.52,
    this.inverterShare = 0.14,
    this.mountingShare = 0.12,
    this.laborShare = 0.16,
    this.permitsShare = 0.04,
    this.monitoringShare = 0.02,
  });
}

/// Opcion comercial sobre el mismo techo. El layout no se duplica.
class ProposalVariant {
  final String id;
  String name;
  int panelCount;
  bool includeBattery;
  String? moduleId;
  double? costPerWp;

  ProposalVariant({
    required this.id,
    required this.name,
    required this.panelCount,
    this.includeBattery = false,
    this.moduleId,
    this.costPerWp,
  });
}

/// Configuracion del sistema contratado (equipos y opciones).
class SystemConfiguration {
  bool includeBattery;
  String? batteryId;
  String? inverterId;
  /// Copia del inversor fijado a mano. Manda sobre el catálogo.
  Inverter? inverterSnapshot;
  /// Temperatura de diseño para Voc. Null: mínimo de la serie mensual de ambiente.
  double? designMinC;
  /// Temperatura de diseño para Vmp e Isc. Null: máximo de la serie mensual de ambiente.
  double? designMaxC;
  PricingShares pricing;

  SystemConfiguration({
    this.includeBattery = false,
    this.batteryId,
    this.inverterId,
    this.inverterSnapshot,
    this.designMinC,
    this.designMaxC,
    this.pricing = const PricingShares(),
  });

  BatteryPack? get battery {
    if (!includeBattery) return null;
    final id = batteryId ?? BatteryPack.catalog.first.id;
    return BatteryPack.catalog.firstWhere(
      (b) => b.id == id,
      orElse: () => BatteryPack.catalog.first,
    );
  }
}

class Project {
  final String id;
  String customer;
  String address;
  String phone;
  double? latitude;
  double? longitude;
  List<RoofFacet> facets;
  List<PanelPlacement> panels;
  PanelModule module;
  double annualConsumptionKwh;
  ConsumptionMode consumptionMode;
  List<LoadItem> loads;
  /// 1 = toda la carga podría coincidir. Lo baja el instalador; no es norma.
  double simultaneity;
  /// Tope de paneles pedido a mano. Null = los que quepan.
  int? panelCap;
  SystemLosses losses;
  /// Aviso de relación DC/AC. Criterio del proyecto, no una norma.
  double dcAcMin;
  double dcAcMax;
  ProjectStatus status;
  FinancialInputs finance;
  DateTime createdAt;
  /// Escena 3D que se le muestra al cliente: casa, edificio, parqueadero o barrio.
  int archetypeIndex;
  /// Area REAL objetivo en m² (opcional).
  double? targetAreaM2;
  /// Modo preferido de captura del contorno.
  RoofDrawMode drawMode;
  /// Equipos y opciones del sistema a contratar.
  SystemConfiguration system;
  /// Perfil solar del sitio (resuelto al crear el proyecto).
  SolarSiteProfile? solarSite;
  /// Opciones comerciales sobre el mismo techo (Basico / Estandar / Premium…).
  List<ProposalVariant> variants;
  /// Variante activa en propuesta. Null = cotiza el layout del proyecto.
  String? selectedVariantId;
  /// Token del link publico mas reciente. Sirve para leer la firma del cliente.
  String? shareToken;
  /// Red del cliente. Null = sin definir.
  GridType? gridType;

  Project({
    required this.id,
    required this.customer,
    this.address = '',
    this.phone = '',
    this.latitude,
    this.longitude,
    List<RoofFacet>? facets,
    List<PanelPlacement>? panels,
    this.module = PanelModule.trina450,
    this.annualConsumptionKwh = 18576,
    this.consumptionMode = ConsumptionMode.bill,
    List<LoadItem>? loads,
    this.simultaneity = 1,
    this.panelCap,
    SystemLosses? losses,
    this.dcAcMin = 1,
    this.dcAcMax = 1.25,
    this.status = ProjectStatus.draft,
    FinancialInputs? finance,
    DateTime? createdAt,
    this.archetypeIndex = 0,
    this.targetAreaM2,
    this.drawMode = RoofDrawMode.rectangle,
    SystemConfiguration? system,
    this.solarSite,
    List<ProposalVariant>? variants,
    this.selectedVariantId,
    this.shareToken,
    this.gridType,
  })  : facets = facets ?? [],
        panels = panels ?? [],
        loads = loads ?? [],
        losses = losses ?? SystemLosses.standard,
        finance = finance ?? FinancialInputs(),
        system = system ?? SystemConfiguration(),
        variants = variants ?? [],
        createdAt = createdAt ?? DateTime.now();

  double get kwp => panels.length * module.wp / 1000.0;

  List<PanelPlacement> panelsOf(String facetId) =>
      panels.where((p) => p.facetId == facetId).toList();

  String get statusLabel => switch (status) {
        ProjectStatus.draft => 'BORRADOR',
        ProjectStatus.sent => 'ENVIADA',
        ProjectStatus.approved => 'APROBADO',
        ProjectStatus.installed => 'INSTALADO',
      };
}
