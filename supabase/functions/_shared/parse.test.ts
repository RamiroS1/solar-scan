import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import {
  parseNasaPower,
  parseNominatim,
  parsePvcalcAnnualKwh,
  parsePvgisMrcalc,
  toPvgisAspect,
} from './parse.ts';

const fixtures = new URL('../../fixtures/', import.meta.url);

test('PVGIS monthly irradiation becomes a daily GHI', () => {
  const body = JSON.parse(
    readFileSync(new URL('pvgis-mrcalc.json', fixtures), 'utf8'),
  );
  const series = parsePvgisMrcalc(body);
  assert.equal(series.ghi.length, 12);
  assert.equal(series.temp.length, 12);

  const january = body.outputs.monthly.filter(
    (row: { month: number }) => row.month === 1,
  );
  const monthly = january.reduce(
    (sum: number, row: { 'H(h)_m': number }) => sum + row['H(h)_m'],
    0,
  ) / january.length;
  assert.ok(Math.abs(series.ghi[0] - monthly / 31) < 1e-9);
  assert.ok(series.ghi[0] > 3 && series.ghi[0] < 7);
  assert.ok(series.temp[0] > 5 && series.temp[0] < 20);
});

test('NASA climatology is already a daily value', () => {
  const body = JSON.parse(
    readFileSync(new URL('nasa-power.json', fixtures), 'utf8'),
  );
  const series = parseNasaPower(body);
  assert.equal(series.ghi[0], 4.9236);
  assert.equal(series.temp[0], 19.06);
  assert.equal(series.ghi.length, 12);
});

test('PVcalc annual energy is E_y in kWh/year', () => {
  const body = JSON.parse(
    readFileSync(new URL('pvgis-pvcalc.json', fixtures), 'utf8'),
  );
  assert.equal(parsePvcalcAnnualKwh(body), 6563.51);
});

test('azimuth converts from north-based to PVGIS south-based', () => {
  assert.equal(toPvgisAspect(180), 0);
  assert.equal(toPvgisAspect(90), -90);
  assert.equal(toPvgisAspect(270), 90);
  assert.equal(toPvgisAspect(0), -180);
});

test('Nominatim lat and lon arrive as strings', () => {
  const body = JSON.parse(
    readFileSync(new URL('nominatim.json', fixtures), 'utf8'),
  );
  const hit = parseNominatim(body);
  assert.equal(hit?.latitude, 4.636585);
  assert.equal(hit?.longitude, -74.0650204);
  assert.match(hit?.label ?? '', /Chapinero/);
  assert.equal(parseNominatim([]), null);
});
