import '../models.dart';

/// Coherencia de una ficha de panel. La eficiencia va en puntos porcentuales.
class PanelCoherence {
  final double? efficiencyCalculated;
  final double? powerFromIv;
  final List<String> failures;

  const PanelCoherence({
    required this.efficiencyCalculated,
    required this.powerFromIv,
    required this.failures,
  });

  bool get passes => failures.isEmpty;
}

PanelCoherence checkPanel(PanelModule panel) {
  final failures = <String>[];
  double? efficiency;
  if (panel.widthM <= 0 || panel.heightM <= 0 || panel.wp <= 0) {
    failures.add('dimensiones');
  } else {
    efficiency = panel.wp / (panel.widthM * panel.heightM * 1000) * 100;
    if (panel.efficiency == null) {
      failures.add('eficiencia de ficha');
    } else if ((efficiency - panel.efficiency!).abs() > 0.5) {
      failures.add('eficiencia');
    }
  }

  double? fromIv;
  if (panel.vmp == null || panel.imp == null) {
    failures.add('Vmp o Imp');
  } else if (panel.wp <= 0) {
    failures.add('Pmax');
  } else {
    fromIv = panel.vmp! * panel.imp!;
    if ((fromIv - panel.wp).abs() / panel.wp > 0.01) {
      failures.add('Vmp x Imp');
    }
  }

  return PanelCoherence(
    efficiencyCalculated: efficiency,
    powerFromIv: fromIv,
    failures: failures,
  );
}
