import 'dart:async';

import 'package:flutter/material.dart';

import '../core.dart';
import '../data/http_climate.dart';
import '../domain/climate_client.dart';
import '../domain/locale_config.dart';
import '../domain/solar_site.dart';
import 'site_pin_map.dart';

/// Dirección, coordenadas o un pin. Con red, el backend llena los 12 GHI.
/// Si el usuario los edita, la fuente pasa a ajuste manual.
class SolarProfileForm extends StatefulWidget {
  static final ClimateCache sharedCache = ClimateCache();

  final double? latitude;
  final double? longitude;
  final List<double>? ghi;
  final String address;
  final TextEditingController? addressController;
  final ClimateClient? client;
  final void Function(
    double? latitude,
    double? longitude,
    SolarSiteProfile? profile,
  ) onChanged;
  final ValueChanged<String>? onAddress;

  const SolarProfileForm({
    super.key,
    this.latitude,
    this.longitude,
    this.ghi,
    this.address = '',
    this.addressController,
    this.client,
    this.onAddress,
    required this.onChanged,
  });

  @override
  State<SolarProfileForm> createState() => _SolarProfileFormState();
}

class _SolarProfileFormState extends State<SolarProfileForm> {
  late final TextEditingController _address;
  late final bool _ownsAddress;
  late final TextEditingController _lat;
  late final TextEditingController _lon;
  late final List<TextEditingController> _ghi;
  late final ClimateClient _client;
  FileClimateCacheStore? _store;

  SolarSiteProfile? _fetched;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ownsAddress = widget.addressController == null;
    _address = widget.addressController ??
        TextEditingController(text: widget.address);
    _lat = TextEditingController(text: _coord(widget.latitude));
    _lon = TextEditingController(text: _coord(widget.longitude));
    _ghi = List.generate(12, (i) {
      final value = widget.ghi != null && widget.ghi!.length == 12
          ? widget.ghi![i].toString()
          : '';
      return TextEditingController(text: value);
    });
    if (widget.client != null) {
      _client = widget.client!;
    } else {
      _store = FileClimateCacheStore();
      _client = ClimateClient(
        baseUrl: ClimateClient.urlFromEnv,
        apiKey: ClimateClient.keyFromEnv,
        get: httpClimateGet,
        cache: SolarProfileForm.sharedCache,
      );
      unawaited(_store!.load(_client.cache));
    }
  }

  @override
  void dispose() {
    if (_ownsAddress) _address.dispose();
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

  bool _sameSeries(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 0.0001) return false;
    }
    return true;
  }

  bool _coordsMatch(SolarSiteProfile site) {
    final lat = _parse(_lat.text);
    final lon = _parse(_lon.text);
    if (lat == null || lon == null) return false;
    return (lat - site.latitude).abs() < 1e-6 &&
        (lon - site.longitude).abs() < 1e-6;
  }

  void _emit({bool ghiEdited = false}) {
    final lat = _parse(_lat.text);
    final lon = _parse(_lon.text);
    final ghi = SolarSiteResolver.parseMonthly(_ghi.map((c) => c.text).toList());
    final fetched = _fetched;
    SolarSiteProfile? profile;
    if (fetched != null && _coordsMatch(fetched) && ghi != null) {
      profile = ghiEdited && !_sameSeries(ghi, fetched.ghi)
          ? fetched.asManualAdjustment(ghi: ghi)
          : fetched;
    } else {
      profile = SolarSiteResolver.fromManual(
        latitude: lat,
        longitude: lon,
        ghiMonthly: ghi,
        address: _address.text,
      );
    }
    widget.onChanged(lat, lon, profile);
    setState(() {});
  }

  Future<void> _persist() async {
    final store = _store;
    if (store == null) return;
    await store.save(_client.cache);
  }

  void _apply(SolarSiteProfile profile) {
    _fetched = profile;
    _lat.text = profile.latitude.toString();
    _lon.text = profile.longitude.toString();
    for (var i = 0; i < 12; i++) {
      _ghi[i].text = profile.ghi[i].toString();
    }
    _error = null;
    _emit();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ClimateException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lookupAddress() => _run(() async {
        final hit = await _client.geocode(_address.text);
        if (!mounted) return;
        widget.onAddress?.call(hit.label);
        final profile = await _client.irradiance(
          latitude: hit.latitude,
          longitude: hit.longitude,
          label: hit.label,
        );
        if (!mounted) return;
        _apply(profile);
        await _persist();
      });

  Future<void> _lookupPoint(double latitude, double longitude) =>
      _run(() async {
        final profile = await _client.irradiance(
          latitude: latitude,
          longitude: longitude,
          label: _address.text,
        );
        if (!mounted) return;
        _apply(profile);
        await _persist();
      });

  @override
  Widget build(BuildContext context) {
    final lat = _parse(_lat.text);
    final lon = _parse(_lon.text);
    final outside = lat != null &&
        lon != null &&
        !LocaleConfig.current.contains(lat, lon);
    final profile = _currentProfile(lat, lon);
    final ready = profile != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('sitio en Colombia'),
        const SizedBox(height: 6),
        Text(
          _status(ready, profile),
          style: const TextStyle(fontSize: 11.5, color: T.ink70),
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(_error!, style: const TextStyle(fontSize: 11.5, color: T.clay)),
        ],
        const SizedBox(height: 8),
        if (_ownsAddress) ...[
          _box('Dirección', _address, 'Bogotá'),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy ? null : _lookupAddress,
            child: Text(_busy ? 'Consultando…' : 'Buscar dirección'),
          ),
        ),
        Row(children: [
          Expanded(child: _box('Latitud', _lat, '4.711')),
          const SizedBox(width: 8),
          Expanded(child: _box('Longitud', _lon, '-74.072')),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy || lat == null || lon == null
                ? null
                : () => _lookupPoint(lat, lon),
            child: const Text('Traer irradiancia de este punto'),
          ),
        ),
        const SizedBox(height: 8),
        SitePinMap(
          latitude: lat,
          longitude: lon,
          onPick: (point) => _lookupPoint(point.latitude, point.longitude),
        ),
        const SizedBox(height: 6),
        const Text(
          'Toca el mapa para dejar el pin. Las teselas son de calles; la foto satelital del techo viene después. Mapa y direcciones © OpenStreetMap.',
          style: TextStyle(fontSize: 11.5, color: T.ink70),
        ),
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
              SizedBox(
                width: 74,
                child: _box(
                  SolarSiteResolver.monthLabels[i],
                  _ghi[i],
                  '5.0',
                  onChanged: () => _emit(ghiEdited: true),
                ),
              ),
          ],
        ),
      ],
    );
  }

  SolarSiteProfile? _currentProfile(double? lat, double? lon) {
    final ghi = SolarSiteResolver.parseMonthly(_ghi.map((c) => c.text).toList());
    final fetched = _fetched;
    if (fetched != null && lat != null && lon != null && ghi != null && _coordsMatch(fetched)) {
      return _sameSeries(ghi, fetched.ghi)
          ? fetched
          : fetched.asManualAdjustment(ghi: ghi);
    }
    return SolarSiteResolver.fromManual(
      latitude: lat,
      longitude: lon,
      ghiMonthly: ghi,
      address: _address.text,
    );
  }

  String _status(bool ready, SolarSiteProfile? profile) {
    if (!ready || profile == null) {
      return 'Sin latitud, longitud y los 12 GHI (kWh/m²/dia) la produccion queda en cero. No hay una ciudad por defecto.';
    }
    final date = profile.fetchedAt?.toUtc();
    final when = date == null
        ? ''
        : ' · ${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return '${profile.source}$when. La produccion usa estas coordenadas.';
  }

  Widget _box(String label, TextEditingController c, String hint,
      {VoidCallback? onChanged}) {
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
            onChanged: (_) => (onChanged ?? _emit)(),
            keyboardType: label == 'Dirección'
                ? TextInputType.streetAddress
                : const TextInputType.numberWithOptions(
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
