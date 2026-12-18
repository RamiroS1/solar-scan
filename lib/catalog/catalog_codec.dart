import 'dart:convert';

import '../domain/catalog_validation.dart';
import '../domain/grid.dart';
import '../models.dart';
import 'equipment.dart';

/// Carga el catálogo desde JSON. Un panel que no pasa la coherencia queda
/// "sin verificar" aunque el archivo lo marque de otra forma.
void applyCatalogJson(String raw) {
  final data = jsonDecode(raw) as Map<String, dynamic>;
  PanelCatalog.loaded = [
    for (final entry in data['panels'] as List<dynamic>)
      _panel(entry as Map<String, dynamic>),
  ];
  Inverter.loaded = [
    for (final entry in data['inverters'] as List<dynamic>)
      inverterFromJson(entry as Map<String, dynamic>),
  ];
  BatteryPack.loaded = [
    for (final entry in data['batteries'] as List<dynamic>)
      _battery(entry as Map<String, dynamic>),
  ];
}

PanelModule _panel(Map<String, dynamic> json) {
  final panel = PanelModule(
    id: json['id'] as String,
    brand: json['brand'] as String,
    model: json['model'] as String,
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
  if (!checkPanel(panel).passes) {
    return PanelModule(
      id: panel.id,
      brand: panel.brand,
      model: panel.model,
      widthM: panel.widthM,
      heightM: panel.heightM,
      wp: panel.wp,
      tempCoeff: panel.tempCoeff,
      noct: panel.noct,
      efficiency: panel.efficiency,
      voc: panel.voc,
      isc: panel.isc,
      vmp: panel.vmp,
      imp: panel.imp,
      tempCoeffVoc: panel.tempCoeffVoc,
      tempCoeffIsc: panel.tempCoeffIsc,
      powerToleranceW: panel.powerToleranceW,
      firstYearDegradation: panel.firstYearDegradation,
      annualDegradation: panel.annualDegradation,
      cells: panel.cells,
      weightKg: panel.weightKg,
      datasheetUrl: panel.datasheetUrl,
      verifiedOn: panel.verifiedOn,
      verification: 'sin verificar',
    );
  }
  return panel;
}

Map<String, dynamic> inverterToJson(Inverter inv) => {
      'id': inv.id,
      'brand': inv.brand,
      'model': inv.model,
      'acKw': inv.acKw,
      if (inv.acKwMax != null) 'acKwMax': inv.acKwMax,
      if (inv.maxDcVoltage != null) 'maxDcVoltage': inv.maxDcVoltage,
      if (inv.mpptMinV != null) 'mpptMinV': inv.mpptMinV,
      if (inv.mpptMaxV != null) 'mpptMaxV': inv.mpptMaxV,
      if (inv.startupVoltage != null) 'startupVoltage': inv.startupVoltage,
      if (inv.maxInputCurrentA != null) 'maxInputCurrentA': inv.maxInputCurrentA,
      if (inv.mpptCount != null) 'mpptCount': inv.mpptCount,
      if (inv.inputsPerMppt != null) 'inputsPerMppt': inv.inputsPerMppt,
      if (inv.efficiency != null) 'efficiency': inv.efficiency,
      if (inv.outputVoltage != null) 'outputVoltage': inv.outputVoltage,
      if (inv.phases != null) 'phases': inv.phases,
      if (inv.datasheetUrl != null) 'datasheetUrl': inv.datasheetUrl,
      if (inv.verifiedOn != null) 'verifiedOn': inv.verifiedOn,
      'verification': inv.verification,
      if (inv.gridTypes != null)
        'gridTypes': [for (final g in inv.gridTypes!) g.name],
    };

Inverter inverterFromJson(Map<String, dynamic> json) => Inverter(
      id: json['id'] as String,
      brand: json['brand'] as String,
      model: json['model'] as String,
      acKw: (json['acKw'] as num).toDouble(),
      acKwMax: (json['acKwMax'] as num?)?.toDouble(),
      maxDcVoltage: (json['maxDcVoltage'] as num?)?.toDouble(),
      mpptMinV: (json['mpptMinV'] as num?)?.toDouble(),
      mpptMaxV: (json['mpptMaxV'] as num?)?.toDouble(),
      startupVoltage: (json['startupVoltage'] as num?)?.toDouble(),
      maxInputCurrentA: (json['maxInputCurrentA'] as num?)?.toDouble(),
      mpptCount: (json['mpptCount'] as num?)?.toInt(),
      inputsPerMppt: (json['inputsPerMppt'] as num?)?.toInt(),
      efficiency: (json['efficiency'] as num?)?.toDouble(),
      outputVoltage: json['outputVoltage'] as String?,
      phases: (json['phases'] as num?)?.toInt(),
      datasheetUrl: json['datasheetUrl'] as String?,
      verifiedOn: json['verifiedOn'] as String?,
      verification: json['verification'] as String? ?? 'sin verificar',
      gridTypes: _gridTypes(json['gridTypes']),
    );

/// Null si la ficha no se revisó; nombres desconocidos se ignoran.
List<GridType>? _gridTypes(Object? raw) {
  if (raw is! List) return null;
  return [
    for (final name in raw)
      if (GridType.fromName(name as String?) case final g?) g,
  ];
}

BatteryPack _battery(Map<String, dynamic> json) => BatteryPack(
      id: json['id'] as String,
      brand: json['brand'] as String,
      model: json['model'] as String,
      capacityKwh: (json['capacityKwh'] as num).toDouble(),
      price: (json['price'] as num).toDouble(),
      datasheetUrl: json['datasheetUrl'] as String?,
      verifiedOn: json['verifiedOn'] as String?,
      verification: json['verification'] as String? ?? 'sin verificar',
    );
