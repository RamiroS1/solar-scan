import 'dart:convert';
import 'dart:ui';

import '../catalog/catalog_codec.dart';
import '../domain/grid.dart';
import '../domain/solar_site.dart';
import '../domain/system_losses.dart';
import '../models.dart';

String encodeProject(Project project) => jsonEncode(projectToMap(project));

Project decodeProject(String raw) =>
    projectFromMap(jsonDecode(raw) as Map<String, dynamic>);

Map<String, dynamic> projectToMap(Project p) => {
      'id': p.id,
      'customer': p.customer,
      'address': p.address,
      'phone': p.phone,
      'latitude': p.latitude,
      'longitude': p.longitude,
      'facets': p.facets.map(_facetToMap).toList(),
      'panels': p.panels.map(_panelToMap).toList(),
      'module': _moduleToMap(p.module),
      'annualConsumptionKwh': p.annualConsumptionKwh,
      'consumptionMode': p.consumptionMode.name,
      'loads': p.loads.map(_loadToMap).toList(),
      'simultaneity': p.simultaneity,
      'panelCap': p.panelCap,
      'losses': _lossesToMap(p.losses),
      'dcAcMin': p.dcAcMin,
      'dcAcMax': p.dcAcMax,
      'status': p.status.name,
      'finance': _financeToMap(p.finance),
      'createdAtMs': p.createdAt.millisecondsSinceEpoch,
      'archetypeIndex': p.archetypeIndex,
      'targetAreaM2': p.targetAreaM2,
      'drawMode': p.drawMode.name,
      'system': _systemToMap(p.system),
      'solarSite': p.solarSite == null ? null : _siteToMap(p.solarSite!),
      'variants': p.variants.map(_variantToMap).toList(),
      'selectedVariantId': p.selectedVariantId,
      'shareToken': p.shareToken,
      if (p.gridType != null) 'gridType': p.gridType!.name,
    };

Project projectFromMap(Map<String, dynamic> json) => Project(
      id: json['id'] as String,
      customer: json['customer'] as String? ?? '',
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      facets: [
        for (final raw in json['facets'] as List<dynamic>? ?? const [])
          _facetFromMap(raw as Map<String, dynamic>),
      ],
      panels: [
        for (final raw in json['panels'] as List<dynamic>? ?? const [])
          _panelFromMap(raw as Map<String, dynamic>),
      ],
      module: _moduleFromMap(json['module'] as Map<String, dynamic>),
      annualConsumptionKwh:
          (json['annualConsumptionKwh'] as num?)?.toDouble() ?? 0,
      consumptionMode: ConsumptionMode.values.byName(
        json['consumptionMode'] as String? ?? 'bill',
      ),
      loads: [
        for (final raw in json['loads'] as List<dynamic>? ?? const [])
          _loadFromMap(raw as Map<String, dynamic>),
      ],
      simultaneity: (json['simultaneity'] as num?)?.toDouble() ?? 1,
      panelCap: (json['panelCap'] as num?)?.toInt(),
      losses: _lossesFromMap(json['losses'] as Map<String, dynamic>?),
      dcAcMin: (json['dcAcMin'] as num?)?.toDouble() ?? 1,
      dcAcMax: (json['dcAcMax'] as num?)?.toDouble() ?? 1.25,
      status: ProjectStatus.values.byName(json['status'] as String? ?? 'draft'),
      finance: _financeFromMap(json['finance'] as Map<String, dynamic>?),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAtMs'] as num?)?.toInt() ?? 0,
      ),
      archetypeIndex: (json['archetypeIndex'] as num?)?.toInt() ?? 0,
      targetAreaM2: (json['targetAreaM2'] as num?)?.toDouble(),
      drawMode:
          RoofDrawMode.values.byName(json['drawMode'] as String? ?? 'rectangle'),
      system: _systemFromMap(json['system'] as Map<String, dynamic>?),
      solarSite: json['solarSite'] == null
          ? null
          : _siteFromMap(json['solarSite'] as Map<String, dynamic>),
      variants: [
        for (final raw in json['variants'] as List<dynamic>? ?? const [])
          _variantFromMap(raw as Map<String, dynamic>),
      ],
      selectedVariantId: json['selectedVariantId'] as String?,
      shareToken: json['shareToken'] as String?,
      gridType: GridType.fromName(json['gridType'] as String?),
    );

Map<String, dynamic> _offset(Offset p) => {'x': p.dx, 'y': p.dy};

Offset _readOffset(Map<String, dynamic> json) => Offset(
      (json['x'] as num).toDouble(),
      (json['y'] as num).toDouble(),
    );

Map<String, dynamic> _facetToMap(RoofFacet facet) => {
      'id': facet.id,
      'name': facet.name,
      'outline': facet.outline.map(_offset).toList(),
      'tiltDeg': facet.tiltDeg,
      'azimuthDeg': facet.azimuthDeg,
      'mode': facet.mode.name,
      'obstacles': facet.obstacles.map(_obstacleToMap).toList(),
    };

RoofFacet _facetFromMap(Map<String, dynamic> json) => RoofFacet(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      outline: [
        for (final raw in json['outline'] as List<dynamic>? ?? const [])
          _readOffset(raw as Map<String, dynamic>),
      ],
      tiltDeg: (json['tiltDeg'] as num?)?.toDouble() ?? 20,
      azimuthDeg: (json['azimuthDeg'] as num?)?.toDouble() ?? 180,
      mode: CaptureMode.values.byName(json['mode'] as String? ?? 'lidar'),
      obstacles: [
        for (final raw in json['obstacles'] as List<dynamic>? ?? const [])
          _obstacleFromMap(raw as Map<String, dynamic>),
      ],
    );

Map<String, dynamic> _obstacleToMap(Obstacle obstacle) => {
      'id': obstacle.id,
      'label': obstacle.label,
      'outline': obstacle.outline.map(_offset).toList(),
      'heightM': obstacle.heightM,
      'clearanceM': obstacle.clearanceM,
    };

Obstacle _obstacleFromMap(Map<String, dynamic> json) => Obstacle(
      id: json['id'] as String,
      label: json['label'] as String? ?? '',
      outline: [
        for (final raw in json['outline'] as List<dynamic>? ?? const [])
          _readOffset(raw as Map<String, dynamic>),
      ],
      heightM: (json['heightM'] as num?)?.toDouble() ?? 0.8,
      clearanceM: (json['clearanceM'] as num?)?.toDouble() ?? 0.3,
    );

Map<String, dynamic> _panelToMap(PanelPlacement panel) => {
      'facetId': panel.facetId,
      'x': panel.centerRoof.dx,
      'y': panel.centerRoof.dy,
      'orientation': panel.orientation.name,
    };

PanelPlacement _panelFromMap(Map<String, dynamic> json) => PanelPlacement(
      json['facetId'] as String,
      Offset((json['x'] as num).toDouble(), (json['y'] as num).toDouble()),
      PanelOrientation.values.byName(json['orientation'] as String),
    );

Map<String, dynamic> _moduleToMap(PanelModule module) => {
      'id': module.id,
      'brand': module.brand,
      'model': module.model,
      'widthM': module.widthM,
      'heightM': module.heightM,
      'wp': module.wp,
      'tempCoeff': module.tempCoeff,
      'noct': module.noct,
      'efficiency': module.efficiency,
      'voc': module.voc,
      'isc': module.isc,
      'vmp': module.vmp,
      'imp': module.imp,
      'tempCoeffVoc': module.tempCoeffVoc,
      'tempCoeffIsc': module.tempCoeffIsc,
      'powerToleranceW': module.powerToleranceW,
      'firstYearDegradation': module.firstYearDegradation,
      'annualDegradation': module.annualDegradation,
      'cells': module.cells,
      'weightKg': module.weightKg,
      'datasheetUrl': module.datasheetUrl,
      'verifiedOn': module.verifiedOn,
      'verification': module.verification,
    };

PanelModule _moduleFromMap(Map<String, dynamic> json) => PanelModule(
      id: json['id'] as String,
      brand: json['brand'] as String? ?? '',
      model: json['model'] as String? ?? '',
      widthM: (json['widthM'] as num).toDouble(),
      heightM: (json['heightM'] as num).toDouble(),
      wp: (json['wp'] as num).toDouble(),
      tempCoeff: (json['tempCoeff'] as num?)?.toDouble() ?? -0.35,
      noct: (json['noct'] as num?)?.toDouble(),
      efficiency: (json['efficiency'] as num?)?.toDouble(),
      voc: (json['voc'] as num?)?.toDouble(),
      isc: (json['isc'] as num?)?.toDouble(),
      vmp: (json['vmp'] as num?)?.toDouble(),
      imp: (json['imp'] as num?)?.toDouble(),
      tempCoeffVoc: (json['tempCoeffVoc'] as num?)?.toDouble(),
      tempCoeffIsc: (json['tempCoeffIsc'] as num?)?.toDouble(),
      powerToleranceW: (json['powerToleranceW'] as num?)?.toDouble(),
      firstYearDegradation: (json['firstYearDegradation'] as num?)?.toDouble(),
      annualDegradation: (json['annualDegradation'] as num?)?.toDouble(),
      cells: (json['cells'] as num?)?.toInt(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      datasheetUrl: json['datasheetUrl'] as String?,
      verifiedOn: json['verifiedOn'] as String?,
      verification: json['verification'] as String? ?? 'sin verificar',
    );

Map<String, dynamic> _loadToMap(LoadItem item) => {
      'id': item.id,
      'name': item.name,
      'quantity': item.quantity,
      'watts': item.watts,
      'hoursPerDay': item.hoursPerDay,
      'daysPerWeek': item.daysPerWeek,
      'source': item.source,
    };

LoadItem _loadFromMap(Map<String, dynamic> json) => LoadItem(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      watts: (json['watts'] as num?)?.toDouble() ?? 0,
      hoursPerDay: (json['hoursPerDay'] as num?)?.toDouble() ?? 0,
      daysPerWeek: (json['daysPerWeek'] as num?)?.toDouble() ?? 7,
      source: json['source'] as String? ?? 'sin verificar',
    );

Map<String, dynamic> _lossesToMap(SystemLosses losses) => {
      'soiling': losses.soiling,
      'mismatch': losses.mismatch,
      'dcWiring': losses.dcWiring,
      'acWiring': losses.acWiring,
      'inverter': losses.inverter,
      'availability': losses.availability,
      'initialDegradation': losses.initialDegradation,
    };

SystemLosses _lossesFromMap(Map<String, dynamic>? json) {
  if (json == null) return SystemLosses.standard;
  return SystemLosses(
    soiling: (json['soiling'] as num?)?.toDouble() ?? 0.94,
    mismatch: (json['mismatch'] as num?)?.toDouble() ?? 0.98,
    dcWiring: (json['dcWiring'] as num?)?.toDouble() ?? 0.97,
    acWiring: (json['acWiring'] as num?)?.toDouble() ?? 0.98,
    inverter: (json['inverter'] as num?)?.toDouble() ?? 0.99,
    availability: (json['availability'] as num?)?.toDouble() ?? 0.985,
    initialDegradation: (json['initialDegradation'] as num?)?.toDouble() ?? 1,
  );
}

Map<String, dynamic> _financeToMap(FinancialInputs finance) => {
      'costPerWp': finance.costPerWp,
      'tariffPerKwh': finance.tariffPerKwh,
      'escalation': finance.escalation,
      'discountRate': finance.discountRate,
      'degradation': finance.degradation,
      'selfConsumption': finance.selfConsumption,
      'horizonYears': finance.horizonYears,
      'currency': finance.currency,
      'loanTermMonths': finance.loanTermMonths,
      'loanAnnualRate': finance.loanAnnualRate,
    };

FinancialInputs _financeFromMap(Map<String, dynamic>? json) {
  final finance = FinancialInputs();
  if (json == null) return finance;
  finance
    ..costPerWp = (json['costPerWp'] as num?)?.toDouble() ?? finance.costPerWp
    ..tariffPerKwh =
        (json['tariffPerKwh'] as num?)?.toDouble() ?? finance.tariffPerKwh
    ..escalation = (json['escalation'] as num?)?.toDouble() ?? finance.escalation
    ..discountRate =
        (json['discountRate'] as num?)?.toDouble() ?? finance.discountRate
    ..degradation = (json['degradation'] as num?)?.toDouble() ?? finance.degradation
    ..selfConsumption = (json['selfConsumption'] as num?)?.toDouble() ??
        finance.selfConsumption
    ..horizonYears = (json['horizonYears'] as num?)?.toInt() ?? finance.horizonYears
    ..currency = json['currency'] as String? ?? finance.currency
    ..loanTermMonths =
        (json['loanTermMonths'] as num?)?.toInt() ?? finance.loanTermMonths
    ..loanAnnualRate =
        (json['loanAnnualRate'] as num?)?.toDouble() ?? finance.loanAnnualRate;
  return finance;
}

Map<String, dynamic> _systemToMap(SystemConfiguration system) => {
      'includeBattery': system.includeBattery,
      'batteryId': system.batteryId,
      'inverterId': system.inverterId,
      if (system.inverterSnapshot != null)
        'inverterSnapshot': inverterToJson(system.inverterSnapshot!),
      if (system.designMinC != null) 'designMinC': system.designMinC,
      if (system.designMaxC != null) 'designMaxC': system.designMaxC,
      'panelShare': system.pricing.panelShare,
      'inverterShare': system.pricing.inverterShare,
      'mountingShare': system.pricing.mountingShare,
      'laborShare': system.pricing.laborShare,
      'permitsShare': system.pricing.permitsShare,
      'monitoringShare': system.pricing.monitoringShare,
    };

SystemConfiguration _systemFromMap(Map<String, dynamic>? json) {
  if (json == null) return SystemConfiguration();
  return SystemConfiguration(
    includeBattery: json['includeBattery'] as bool? ?? false,
    batteryId: json['batteryId'] as String?,
    inverterId: json['inverterId'] as String?,
    inverterSnapshot: json['inverterSnapshot'] is Map<String, dynamic>
        ? inverterFromJson(json['inverterSnapshot'] as Map<String, dynamic>)
        : null,
    designMinC: (json['designMinC'] as num?)?.toDouble(),
    designMaxC: (json['designMaxC'] as num?)?.toDouble(),
    pricing: PricingShares(
      panelShare: (json['panelShare'] as num?)?.toDouble() ?? 0.52,
      inverterShare: (json['inverterShare'] as num?)?.toDouble() ?? 0.14,
      mountingShare: (json['mountingShare'] as num?)?.toDouble() ?? 0.12,
      laborShare: (json['laborShare'] as num?)?.toDouble() ?? 0.16,
      permitsShare: (json['permitsShare'] as num?)?.toDouble() ?? 0.04,
      monitoringShare: (json['monitoringShare'] as num?)?.toDouble() ?? 0.02,
    ),
  );
}

Map<String, dynamic> _siteToMap(SolarSiteProfile site) => {
      'latitude': site.latitude,
      'longitude': site.longitude,
      'regionLabel': site.regionLabel,
      'ghi': site.ghi,
      'temp': site.temp,
      'source': site.source,
      'outsideCountry': site.outsideCountry,
      if (site.fetchedAt != null)
        'fetchedAt': site.fetchedAt!.toUtc().toIso8601String(),
    };

SolarSiteProfile _siteFromMap(Map<String, dynamic> json) => SolarSiteProfile(
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      regionLabel: json['regionLabel'] as String? ?? '',
      ghi: [
        for (final value in json['ghi'] as List<dynamic>)
          (value as num).toDouble(),
      ],
      temp: [
        for (final value in json['temp'] as List<dynamic>)
          (value as num).toDouble(),
      ],
      source: json['source'] as String? ?? '',
      outsideCountry: json['outsideCountry'] as bool? ?? false,
      fetchedAt: json['fetchedAt'] == null
          ? null
          : DateTime.parse(json['fetchedAt'] as String),
    );

Map<String, dynamic> _variantToMap(ProposalVariant variant) => {
      'id': variant.id,
      'name': variant.name,
      'panelCount': variant.panelCount,
      'includeBattery': variant.includeBattery,
      if (variant.moduleId != null) 'moduleId': variant.moduleId,
      if (variant.costPerWp != null) 'costPerWp': variant.costPerWp,
    };

ProposalVariant _variantFromMap(Map<String, dynamic> json) => ProposalVariant(
      id: json['id'] as String? ?? 'variant',
      name: json['name'] as String? ?? 'Opcion',
      panelCount: (json['panelCount'] as num?)?.toInt() ?? 0,
      includeBattery: json['includeBattery'] as bool? ?? false,
      moduleId: json['moduleId'] as String?,
      costPerWp: (json['costPerWp'] as num?)?.toDouble(),
    );
