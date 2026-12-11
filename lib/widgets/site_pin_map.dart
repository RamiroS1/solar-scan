import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core.dart';

/// Pin de ubicación sobre teselas de calles. La imagen satelital del techo
/// es un paso posterior y no vive aquí.
class SitePinMap extends StatefulWidget {
  final double? latitude;
  final double? longitude;
  final ValueChanged<LatLng> onPick;

  const SitePinMap({
    super.key,
    this.latitude,
    this.longitude,
    required this.onPick,
  });

  @override
  State<SitePinMap> createState() => _SitePinMapState();
}

class _SitePinMapState extends State<SitePinMap> {
  final _map = MapController();
  bool _ready = false;

  LatLng get _center {
    final lat = widget.latitude;
    final lon = widget.longitude;
    if (lat == null || lon == null) return const LatLng(4.6, -74.1);
    return LatLng(lat, lon);
  }

  @override
  void didUpdateWidget(SitePinMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_ready) return;
    if (widget.latitude != oldWidget.latitude ||
        widget.longitude != oldWidget.longitude) {
      _map.move(_center, _map.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinned = widget.latitude != null && widget.longitude != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 180,
        child: FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _center,
            initialZoom: pinned ? 14 : 6,
            onMapReady: () => _ready = true,
            onTap: (_, point) => widget.onPick(point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'solarscan',
            ),
            if (pinned)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _center,
                    width: 32,
                    height: 32,
                    child: const Icon(Icons.place, color: T.clay, size: 32),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
