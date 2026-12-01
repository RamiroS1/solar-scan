import '../models.dart';
import 'system_quote.dart';

/// Relación entre la potencia DC instalada y la potencia AC del inversor.
class DcAc {
  static double ratio({required double kwp, required double acKw}) =>
      acKw <= 0 ? 0 : kwp / acKw;

  static String describe(Project project) {
    final check = of(project);
    if (project.kwp <= 0 || check.acKw <= 0) {
      return 'Relacion DC/AC: sin arreglo';
    }
    final range =
        '${project.dcAcMin.toStringAsFixed(2)}–${project.dcAcMax.toStringAsFixed(2)}';
    final flag = check.outside ? ' · fuera de $range' : '';
    return 'Relacion DC/AC: ${check.ratio.toStringAsFixed(2)} '
        '(${check.inverter}, ${check.acKw.toStringAsFixed(1)} kW AC)$flag';
  }

  static ({double ratio, double acKw, String inverter, bool outside}) of(
      Project project) {
    final inverter = SystemQuote.resolveInverter(project);
    final acKw = inverter.acKw * inverter.quantity;
    final value = ratio(kwp: project.kwp, acKw: acKw);
    return (
      ratio: value,
      acKw: acKw,
      inverter: inverter.name,
      outside: project.kwp > 0 &&
          acKw > 0 &&
          (value < project.dcAcMin || value > project.dcAcMax),
    );
  }
}
