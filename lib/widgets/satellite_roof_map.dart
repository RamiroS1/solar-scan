import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core.dart';
import '../domain/local_frame.dart';

/// Trazado del faldón sobre teselas. Los toques entran en metros locales.
class SatelliteRoofMap extends StatelessWidget {
  final String urlTemplate;
  final double originLat;
  final double originLon;
  final List<Offset> vertices;
  final ValueChanged<Offset>? onTapMeters;

  const SatelliteRoofMap({
    super.key,
    required this.urlTemplate,
    required this.originLat,
    required this.originLon,
    required this.vertices,
    this.onTapMeters,
  });

  @override
  Widget build(BuildContext context) {
    final frame = LocalFrame(originLat, originLon);
    final points = vertices.map((vertex) {
      final geo = frame.toLatLon(vertex);
      return LatLng(geo.$1, geo.$2);
    }).toList();
    return FlutterMap(
      options: MapOptions(
        initialCenter: LatLng(originLat, originLon),
        initialZoom: 19,
        onTap: onTapMeters == null
            ? null
            : (_, point) {
                onTapMeters!(
                  frame.toMeters(point.latitude, point.longitude),
                );
              },
      ),
      children: [
        TileLayer(
          urlTemplate: urlTemplate,
          userAgentPackageName: 'solarscan',
        ),
        if (points.length >= 3)
          PolygonLayer(
            polygons: [
              Polygon(
                points: points,
                color: T.volt.withValues(alpha: 0.28),
                borderColor: T.volt,
                borderStrokeWidth: 2,
              ),
            ],
          )
        else if (points.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(points: points, color: T.volt, strokeWidth: 2),
            ],
          ),
        MarkerLayer(
          markers: [
            for (final point in points)
              Marker(
                point: point,
                width: 14,
                height: 14,
                child: Container(
                  decoration: BoxDecoration(
                    color: T.volt,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
