import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/domain/climate_client.dart';
import 'package:solarscan/domain/dashboard_summary.dart';
import 'package:solarscan/widgets/solar_profile_form.dart';

import '../support/dashboard_project.dart';

void main() {
  testWidgets('searching an address fills the figures with the backend down',
      (tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final photon = File('supabase/fixtures/photon.json').readAsStringSync();
    final irradiance =
        File('test/fixtures/irradiance_valledupar.json').readAsStringSync();
    final project = dashboardProject(withSite: false);
    expect(DashboardSummary.of(project).annualKwh, 0);

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SolarProfileForm(
            address: 'Valledupar',
            client: ClimateClient(
              baseUrl: 'https://example.supabase.co',
              apiKey: 'anon',
              get: (uri, {headers}) async {
                if (uri.host == 'photon.komoot.io') {
                  return ClimateResponse(200, photon);
                }
                return uri.path.endsWith('/irradiance')
                    ? ClimateResponse(200, irradiance)
                    : const ClimateResponse(
                        502, '{"error":"Nominatim 403 y Photon 403"}');
              },
            ),
            onChanged: (lat, lon, profile) => project
              ..latitude = lat
              ..longitude = lon
              ..solarSite = profile,
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buscar dirección'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('Nominatim'), findsNothing);
    expect(find.textContaining('PVGIS 5.3 MRcalc'), findsOneWidget);
    expect(project.latitude, closeTo(10.4651733, 1e-6));
    expect(DashboardSummary.of(project).annualKwh, greaterThan(0));
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
  });
}
