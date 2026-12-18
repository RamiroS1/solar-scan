import '../catalog/equipment.dart';
import '../models.dart';
import 'grid.dart';

/// Inversor elegido para un proyecto y los avisos que lo acompañan.
class InverterChoice {
  final Inverter inverter;
  final bool pinned;
  final List<String> warnings;

  const InverterChoice({
    required this.inverter,
    required this.pinned,
    this.warnings = const [],
  });
}

/// Elige el inversor del proyecto.
///
/// Fijado a mano: manda la copia guardada en el proyecto; sin copia, el
/// catálogo por id. Automático: solo inversores base compatibles con la red;
/// el menor con AC >= 0,95 × kWp, o el de mayor AC si ninguno alcanza.
/// Los equipos propios solo se usan fijados.
InverterChoice chooseInverter({
  required List<Inverter> catalog,
  required double kwp,
  GridType? grid,
  String? pinnedId,
  Inverter? snapshot,
}) {
  final warnings = <String>[];
  if (pinnedId != null) {
    final pinned = snapshot?.id == pinnedId
        ? snapshot
        : catalog.where((i) => i.id == pinnedId).firstOrNull;
    if (pinned != null) {
      if (grid != null) {
        final fits = pinned.gridTypes;
        if (fits == null) {
          warnings.add('Red del inversor sin confirmar.');
        } else if (!fits.contains(grid)) {
          warnings.add('${pinned.name} no sirve para red ${grid.label}.');
        }
      }
      return InverterChoice(inverter: pinned, pinned: true, warnings: warnings);
    }
    warnings.add('El inversor elegido ya no está en el catálogo.');
  }

  final base = catalog.where((i) => !i.isCustom).toList();
  var candidates = base;
  if (grid == null) {
    warnings.add('Falta la red del cliente.');
  } else {
    final fit = base.where((i) => i.gridTypes?.contains(grid) ?? false).toList();
    if (fit.isEmpty) {
      warnings.add('Ningún inversor del catálogo sirve para red ${grid.label}.');
      // Un inversor sin confirmar podría servir; uno revisado ([]) no.
      final unconfirmed = base.where((i) => i.gridTypes == null).toList();
      if (unconfirmed.isNotEmpty) candidates = unconfirmed;
    } else {
      candidates = fit;
    }
  }
  if (candidates.isEmpty) candidates = catalog;
  return InverterChoice(
    inverter: _bySize(candidates, kwp),
    pinned: false,
    warnings: warnings,
  );
}

Inverter _bySize(List<Inverter> candidates, double kwp) {
  final target = kwp * 0.95;
  Inverter? best;
  Inverter largest = candidates.first;
  for (final inv in candidates) {
    if (inv.acKw > largest.acKw) largest = inv;
    if (inv.acKw >= target && (best == null || inv.acKw < best.acKw)) {
      best = inv;
    }
  }
  return best ?? largest;
}

/// Fija [inverter] en el proyecto con su copia. Null vuelve a automático.
void pinInverter(Project p, Inverter? inverter) {
  p.system.inverterId = inverter?.id;
  p.system.inverterSnapshot = inverter;
}
