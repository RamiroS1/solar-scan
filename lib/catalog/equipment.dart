/// Catalogo de equipos: inversores y baterias.
/// Punto unico para ampliar marcas/modelos sin tocar la UI.
import '../domain/grid.dart';

class Inverter {
  final String id;
  final String brand;
  final String model;
  /// Potencia AC nominal. Es la que usa [selectForKwp].
  final double acKw;
  final double? acKwMax;
  final double? maxDcVoltage;
  final double? mpptMinV;
  final double? mpptMaxV;
  final double? startupVoltage;
  final double? maxInputCurrentA;
  final int? mpptCount;
  final int? inputsPerMppt;
  final double? efficiency;
  final String? outputVoltage;
  final int? phases;
  final String? datasheetUrl;
  final String? verifiedOn;
  final String verification;
  final int quantity;
  /// Redes colombianas a las que se conecta según su ficha.
  /// Null: sin confirmar. Vacía: revisada, no sirve en ninguna.
  final List<GridType>? gridTypes;

  const Inverter({
    required this.id,
    required this.brand,
    required this.model,
    required this.acKw,
    this.acKwMax,
    this.maxDcVoltage,
    this.mpptMinV,
    this.mpptMaxV,
    this.startupVoltage,
    this.maxInputCurrentA,
    this.mpptCount,
    this.inputsPerMppt,
    this.efficiency,
    this.outputVoltage,
    this.phases,
    this.datasheetUrl,
    this.verifiedOn,
    this.verification = 'sin verificar',
    this.quantity = 1,
    this.gridTypes,
  });

  String get name => '$brand $model';
  /// Equipo que agregó el instalador. Nunca entra en la elección automática.
  bool get isCustom => id.startsWith('custom-');
  bool get isVerified => verification == 'verificado';
  double get acKwForDisplay => acKwMax ?? acKw;

  static List<Inverter>? loaded;
  static const _builtin = <Inverter>[
    Inverter(id: 'fronius5', brand: 'Fronius', model: 'Primo 5.0', acKw: 5.0),
    Inverter(id: 'fronius8', brand: 'Fronius', model: 'Primo 8.2', acKw: 8.2),
    Inverter(id: 'huawei10', brand: 'Huawei', model: 'SUN2000-10KTL', acKw: 10.0),
    Inverter(id: 'huawei15', brand: 'Huawei', model: 'SUN2000-15KTL', acKw: 15.0),
    Inverter(id: 'solaredge12', brand: 'SolarEdge', model: 'SE12.5K', acKw: 12.5),
    Inverter(id: 'solaredge20', brand: 'SolarEdge', model: 'SE20K', acKw: 20.0),
  ];

  static List<Inverter> get catalog => loaded ?? _builtin;

  /// Elige el inversor de menor potencia AC que cubra al menos el 95 % del kWp.
  ///
  /// El comentario viejo decía "10 % de holgura". El factor que sí está en el
  /// código es 0,95: AC >= 0,95 × kWp. Eso admite una relación DC/AC de hasta
  /// cerca de 1,05 cuando un modelo cae justo en el umbral. Si el catálogo
  /// salta a uno más grande, la relación queda menor. Si ninguno alcanza el
  /// umbral, se devuelve el mayor del catálogo.
  static Inverter selectForKwp(double kwp) {
    final target = kwp * 0.95;
    Inverter? best;
    for (final inv in catalog) {
      if (inv.acKw >= target) {
        if (best == null || inv.acKw < best.acKw) best = inv;
      }
    }
    return best ?? catalog.last;
  }
}

class BatteryPack {
  final String id;
  final String brand;
  final String model;
  final double capacityKwh;
  final double price;
  final int quantity;

  const BatteryPack({
    required this.id,
    required this.brand,
    required this.model,
    required this.capacityKwh,
    required this.price,
    this.quantity = 1,
    this.datasheetUrl,
    this.verifiedOn,
    this.verification = 'sin verificar',
  });

  String get name => '$brand $model';
  final String? datasheetUrl;
  final String? verifiedOn;
  final String verification;

  static List<BatteryPack>? loaded;
  static const _builtin = <BatteryPack>[
    BatteryPack(
      id: 'byd10',
      brand: 'BYD',
      model: 'Battery-Box Premium HVS 10.2',
      capacityKwh: 10.2,
      price: 4200000,
    ),
    BatteryPack(
      id: 'tesla13',
      brand: 'Tesla',
      model: 'Powerwall 2',
      capacityKwh: 13.5,
      price: 5800000,
    ),
    BatteryPack(
      id: 'lg16',
      brand: 'LG',
      model: 'RESU16H Prime',
      capacityKwh: 16.0,
      price: 6500000,
    ),
  ];

  static List<BatteryPack> get catalog => loaded ?? _builtin;
}
