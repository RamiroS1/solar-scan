import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/shade.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

void main() {
  const roof = [
    Offset(0, 0),
    Offset(4, 0),
    Offset(4, 6),
    Offset(0, 6),
  ];
  const tank = Obstacle(
    id: 't',
    label: 'Tanque',
    outline: [Offset(1, 1), Offset(3, 1), Offset(3, 3), Offset(1, 3)],
    heightM: 2,
  );

  test('a point north of an obstacle is shaded when the sun is south', () {
    expect(
      Shade.pointShaded(
        point: const Offset(2, 4),
        obstacle: tank.outline,
        heightM: 2,
        altitudeDeg: 45,
        azimuthDeg: 180,
      ),
      isTrue,
    );
    expect(
      Shade.pointShaded(
        point: const Offset(2, 5.5),
        obstacle: tank.outline,
        heightM: 2,
        altitudeDeg: 45,
        azimuthDeg: 180,
      ),
      isFalse,
    );
  });

  test('the sun below the horizon casts no shadow', () {
    expect(
      Shade.pointShaded(
        point: const Offset(2, 4),
        obstacle: tank.outline,
        heightM: 2,
        altitudeDeg: 0,
        azimuthDeg: 180,
      ),
      isFalse,
    );
  });

  test('the shaded plan outside the footprint is about a fifth', () {
    final fraction = Shade.planFraction(
      roof: roof,
      obstacles: const [tank],
      altitudeDeg: 45,
      azimuthDeg: 180,
      sampleStepM: 0.25,
    );
    expect(fraction, closeTo(0.20, 0.03));
  });

  test('no obstacles leave the beam untouched', () {
    final series = Shade.months(
      latitude: 4.711,
      roof: roof,
      obstacles: const [],
    );
    expect(series.combined, everyElement(0));
    expect(series.labels, isEmpty);
  });

  test('an obstacle lowers annual yield and reports its share of the beam', () {
    final plain = Production.estimate(_project());
    final shaded = Production.estimate(_project(obstacle: tank));
    expect(shaded.annual, lessThan(plain.annual));
    expect(shaded.shadeOnBeam, greaterThan(0));
    expect(shaded.shadeOnBeam, lessThan(1));
    expect(shaded.shadeLines.single, contains('Tanque'));
    expect(plain.shadeOnBeam, 0);
  });
}

Project _project({Obstacle? obstacle}) {
  const module = PanelModule(
    id: 'ref-1kw',
    brand: 'Ref',
    model: '1000W',
    widthM: 2,
    heightM: 1,
    wp: 1000,
    tempCoeff: -0.35,
  );
  final site = SolarSiteResolver.fromManual(
    latitude: 4.711,
    longitude: -74.072,
    ghiMonthly: List<double>.filled(12, 5),
    tempMonthly: List<double>.filled(12, 20),
  );
  final project = Project(
    id: 'shade',
    customer: 'Sombra',
    latitude: 4.711,
    longitude: -74.072,
    module: module,
    solarSite: site,
  );
  project.facets.add(RoofFacet(
    id: 'f1',
    name: 'Agua',
    outline: const [Offset(0, 0), Offset(4, 0), Offset(4, 6), Offset(0, 6)],
    tiltDeg: 10,
    azimuthDeg: 180,
    obstacles: [if (obstacle != null) obstacle],
  ));
  project.panels.add(
    const PanelPlacement('f1', Offset(2, 5), PanelOrientation.portrait),
  );
  return project;
}
