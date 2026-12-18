import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { geocodeAddress, parsePhoton } from './geocode.ts';

const fixtures = new URL('../../fixtures/', import.meta.url);
const read = (name: string) =>
  JSON.parse(readFileSync(new URL(name, fixtures), 'utf8'));

type Call = string;

function fakeFetch(
  routes: Record<string, { status: number; body: unknown }>,
  calls: Call[],
): typeof fetch {
  return (async (input: string | URL | Request) => {
    const url = String(input);
    calls.push(url);
    const host = new URL(url).host;
    const route = routes[host];
    if (!route) throw new Error(`sin ruta para ${host}`);
    return new Response(JSON.stringify(route.body), { status: route.status });
  }) as typeof fetch;
}

test('Photon response becomes a hit inside Colombia', () => {
  const hit = parsePhoton(read('photon.json'));
  assert.ok(hit);
  assert.ok(Math.abs(hit.latitude - 10.465) < 0.05);
  assert.ok(Math.abs(hit.longitude + 73.253) < 0.05);
  assert.match(hit.label, /Valledupar/);
});

test('Photon features outside Colombia are ignored', () => {
  const body = read('photon.json');
  body.features[0].properties.countrycode = 'VE';
  assert.equal(parsePhoton(body), null);
});

test('Nominatim answers: Photon is not called', async () => {
  const calls: Call[] = [];
  const result = await geocodeAddress(
    'Bogota',
    fakeFetch(
      { 'nominatim.openstreetmap.org': { status: 200, body: read('nominatim.json') } },
      calls,
    ),
  );
  assert.equal(result.source, 'Nominatim');
  assert.equal(calls.length, 1);
});

test('Nominatim 403 falls back to Photon', async () => {
  const calls: Call[] = [];
  const result = await geocodeAddress(
    'Valledupar',
    fakeFetch(
      {
        'nominatim.openstreetmap.org': { status: 403, body: 'Access denied' },
        'photon.komoot.io': { status: 200, body: read('photon.json') },
      },
      calls,
    ),
  );
  assert.equal(result.source, 'Photon');
  assert.ok(result.hit);
  assert.match(result.hit.label, /Valledupar/);
  assert.equal(calls.length, 2);
  assert.match(calls[1], /bbox=-81\.8%2C-4\.3%2C-66\.8%2C13\.5/);
});

test('Nominatim without results also asks Photon', async () => {
  const calls: Call[] = [];
  const result = await geocodeAddress(
    'Valledupar',
    fakeFetch(
      {
        'nominatim.openstreetmap.org': { status: 200, body: [] },
        'photon.komoot.io': { status: 200, body: read('photon.json') },
      },
      calls,
    ),
  );
  assert.equal(result.source, 'Photon');
});

test('both providers failing reports both statuses', async () => {
  await assert.rejects(
    geocodeAddress(
      'Bogota',
      fakeFetch(
        {
          'nominatim.openstreetmap.org': { status: 403, body: 'Access denied' },
          'photon.komoot.io': { status: 503, body: 'down' },
        },
        [],
      ),
    ),
    /Nominatim 403.*Photon 503/,
  );
});

test('no provider finds the address: hit is null, not an error', async () => {
  const result = await geocodeAddress(
    'zzzz',
    fakeFetch(
      {
        'nominatim.openstreetmap.org': { status: 200, body: [] },
        'photon.komoot.io': { status: 200, body: { features: [] } },
      },
      [],
    ),
  );
  assert.equal(result.hit, null);
});
