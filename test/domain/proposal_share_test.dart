import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/account_client.dart';
import 'package:solarscan/domain/finance.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/proposal_share.dart';
import 'package:solarscan/domain/proposal_variant.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

void main() {
  test('el snapshot congela kWp, energia, capex y BOM de la variante', () {
    final project = _project();
    ProposalVariants.ensureDefaults(project);
    project.selectedVariantId = 'basico';
    final quoted = ProposalVariants.selectedProject(project);
    final prod = Production.estimate(quoted);
    final fin = Finance.analyze(
      annualKwh: prod.annual,
      kwp: quoted.kwp,
      i: quoted.finance,
      project: quoted,
    );

    final snap = ProposalShareSnapshot.of(
      project: project,
      quoted: quoted,
      production: prod,
      financial: fin,
    );

    expect(snap.variantName, 'Basico');
    expect(snap.panelCount, quoted.panels.length);
    expect(snap.kwp, quoted.kwp);
    expect(snap.annualKwh, prod.annual);
    expect(snap.capex, fin.capex);
    expect(snap.bom, isNotEmpty);
    expect(snap.bom.first['category'], 'Modulos PV');
    expect(snap.toJson()['customer'], 'Casa');
  });

  test('fromJson recupera el snapshot sin inventar montos', () {
    final original = ProposalShareSnapshot(
      customer: 'Casa',
      address: 'Chapinero',
      variantName: 'Estandar',
      moduleName: 'Trina Vertex S+ 450W',
      panelCount: 4,
      kwp: 1.8,
      annualKwh: 2500,
      capex: 5000000,
      firstYear: 800000,
      paybackYears: 6.2,
      currency: 'COP ',
      bom: const [
        {'category': 'Modulos PV', 'description': 'Trina', 'quantity': '4 uds'},
      ],
      breakdown: const [
        {'label': 'Modulos', 'amount': 4000000},
      ],
    );
    final roundTrip = ProposalShareSnapshot.fromJson(original.toJson());
    expect(roundTrip.capex, 5000000);
    expect(roundTrip.bom.single['quantity'], '4 uds');
    expect(roundTrip.paybackYears, 6.2);
  });

  test('la URL publica apunta a la funcion con el token', () {
    final uri = ProposalShareClient.publicUrl(
      baseUrl: 'https://example.supabase.co',
      token: 'abc-123',
    );
    expect(
      uri.toString(),
      'https://example.supabase.co/functions/v1/proposal-share?t=abc-123',
    );
  });

  test('publish manda el payload y devuelve la URL con el token', () async {
    final calls = <String>[];
    final client = ProposalShareClient(
      baseUrl: 'https://example.supabase.co',
      apiKey: 'anon',
      send: (method, uri, {headers, body}) async {
        calls.add('$method ${uri.path}');
        expect(method, 'POST');
        expect(uri.path, '/rest/v1/proposal_shares');
        expect(headers!['Authorization'], 'Bearer access');
        expect(body, contains('"customer":"Casa"'));
        return const AccountResponse(
          201,
          '[{"token":"tok-9","id":"row-1"}]',
        );
      },
    );

    final url = await client.publish(
      accessToken: 'access',
      snapshot: ProposalShareSnapshot(
        customer: 'Casa',
        address: '',
        variantName: 'Basico',
        moduleName: 'M',
        panelCount: 2,
        kwp: 0.9,
        annualKwh: 1000,
        capex: 1,
        firstYear: 1,
        paybackYears: 1,
        currency: 'COP ',
        bom: const [],
        breakdown: const [],
      ),
    );

    expect(url.toString(), contains('t=tok-9'));
    expect(calls, ['POST /rest/v1/proposal_shares']);
  });
}

Project _project() {
  final project = Project(
    id: 'p',
    customer: 'Casa',
    address: 'Chapinero',
    facets: [
      RoofFacet(
        id: 'f',
        name: 'Sur',
        outline: const [
          Offset(0, 0),
          Offset(20, 0),
          Offset(20, 10),
          Offset(0, 10),
        ],
        tiltDeg: 10,
        azimuthDeg: 180,
      ),
    ],
    panels: [
      for (var i = 0; i < 10; i++)
        PanelPlacement('f', Offset(1.0 + i, 2), PanelOrientation.portrait),
    ],
    solarSite: const SolarSiteProfile(
      latitude: 4.711,
      longitude: -74.072,
      regionLabel: 'Bogota',
      ghi: [4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5],
      temp: [14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14],
      source: 'Prueba',
    ),
  );
  project.finance.costPerWp = 3000;
  return project;
}
