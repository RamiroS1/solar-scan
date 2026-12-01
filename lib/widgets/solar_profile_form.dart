import 'package:flutter/material.dart';

import '../core.dart';
import '../domain/locale_config.dart';
import '../domain/solar_site.dart';

/// Coordenadas y doce GHI mensuales. Sin ambos, no hay perfil y la
/// producción no se calcula.
class SolarProfileForm extends StatefulWidget {
  final double? latitude;
  final double? longitude;
  final List<double>? ghi;
  final String address;
  final void Function(
    double? latitude,
    double? longitude,
    SolarSiteProfile? profile,
  ) onChanged;

  const SolarProfileForm({
    super.key,
    this.latitude,
    this.longitude,
    this.ghi,
    this.address = '',
    required this.onChanged,
  });

  @override
  State<SolarProfileForm> createState() => _SolarProfileFormState();
}

class _SolarProfileFormState extends State<SolarProfileForm> {
  late final TextEditingController _lat;
  late final TextEditingController _lon;
  late final List<TextEditingController> _ghi;

  @override
  void initState() {
    super.initState();
    _lat = TextEditingController(text: _coord(widget.latitude));
    _lon = TextEditingController(text: _coord(widget.longitude));
    _ghi = List.generate(12, (i) {
      final value = widget.ghi != null && widget.ghi!.length == 12
          ? widget.ghi![i].toString()
          : '';
      return TextEditingController(text: value);
    });
  }

  @override
  void dispose() {
    _lat.dispose();
    _lon.dispose();
    for (final c in _ghi) {
      c.dispose();
    }
    super.dispose();
  }

  String _coord(double? v) => v == null ? '' : v.toString();

  double? _parse(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.'));

  void _emit() {
    final lat = _parse(_lat.text);
    final lon = _parse(_lon.text);
    final ghi = SolarSiteResolver.parseMonthly(_ghi.map((c) => c.text).toList());
    widget.onChanged(
      lat,
      lon,
      SolarSiteResolver.fromManual(
        latitude: lat,
        longitude: lon,
        ghiMonthly: ghi,
        address: widget.address,
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lat = _parse(_lat.text);
    final lon = _parse(_lon.text);
    final outside = lat != null &&
        lon != null &&
        !LocaleConfig.current.contains(lat, lon);
    final ready = SolarSiteResolver.fromManual(
          latitude: lat,
          longitude: lon,
          ghiMonthly:
              SolarSiteResolver.parseMonthly(_ghi.map((c) => c.text).toList()),
          address: widget.address,
        ) !=
        null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('sitio en Colombia'),
        const SizedBox(height: 6),
        Text(
          ready
              ? 'GHI ingresado a mano. La produccion usa estas coordenadas.'
              : 'Sin latitud, longitud y los 12 GHI (kWh/m²/dia) la produccion queda en cero. No hay una ciudad por defecto.',
          style: const TextStyle(fontSize: 11.5, color: T.ink70),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _box('Latitud', _lat, '4.711')),
          const SizedBox(width: 8),
          Expanded(child: _box('Longitud', _lon, '-74.072')),
        ]),
        if (outside) ...[
          const SizedBox(height: 6),
          Text(
            'El punto cae fuera de ${LocaleConfig.current.countryName}. Puedes seguir; el aviso queda en la propuesta.',
            style: const TextStyle(fontSize: 11.5, color: T.clay),
          ),
        ],
        const SizedBox(height: 8),
        const Label('GHI mensual'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < 12; i++)
              SizedBox(width: 74, child: _box(SolarSiteResolver.monthLabels[i], _ghi[i], '5.0')),
          ],
        ),
      ],
    );
  }

  Widget _box(String label, TextEditingController c, String hint) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: T.edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Label(label),
          TextField(
            controller: c,
            onChanged: (_) => _emit(),
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: hint,
              hintStyle: const TextStyle(color: T.ink25, fontSize: 13),
            ),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
