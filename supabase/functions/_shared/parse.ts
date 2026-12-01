/** Days used to turn PVGIS monthly kWh/m² into a daily value. February is 28. */
export const DAYS_IN_MONTH = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

const NASA_MONTHS = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
] as const;

export interface IrradianceSeries {
  ghi: number[];
  temp: number[];
}

interface PvgisMonth {
  year: number;
  month: number;
  'H(h)_m': number;
  T2m: number;
}

/**
 * PVGIS MRcalc: `H(h)_m` is kWh/m² per month (confirmed on the Bogotá
 * response, meta.outputs.monthly.variables). Average every year of that
 * month, then divide by the days in the month.
 * `T2m` is already a daily mean in °C.
 */
export function parsePvgisMrcalc(body: unknown): IrradianceSeries {
  const monthly = (body as { outputs?: { monthly?: PvgisMonth[] } }).outputs
    ?.monthly;
  if (!Array.isArray(monthly) || monthly.length === 0) {
    throw new Error('PVGIS MRcalc sin serie mensual');
  }
  const irradiation: number[][] = Array.from({ length: 12 }, () => []);
  const temperature: number[][] = Array.from({ length: 12 }, () => []);
  for (const row of monthly) {
    const index = row.month - 1;
    if (index < 0 || index > 11) continue;
    irradiation[index].push(row['H(h)_m']);
    temperature[index].push(row.T2m);
  }
  return {
    ghi: irradiation.map((values, index) => avg(values) / DAYS_IN_MONTH[index]),
    temp: temperature.map((values) => avg(values)),
  };
}

/**
 * NASA POWER climatology: `ALLSKY_SFC_SW_DWN` is already kWh/m²/day.
 * `T2M` is °C. Both are on `properties.parameter`.
 */
export function parseNasaPower(body: unknown): IrradianceSeries {
  const parameter = (
    body as {
      properties?: {
        parameter?: {
          ALLSKY_SFC_SW_DWN?: Record<string, number>;
          T2M?: Record<string, number>;
        };
      };
    }
  ).properties?.parameter;
  const sw = parameter?.ALLSKY_SFC_SW_DWN;
  const temp = parameter?.T2M;
  if (!sw || !temp) throw new Error('NASA POWER sin ALLSKY_SFC_SW_DWN o T2M');
  return {
    ghi: NASA_MONTHS.map((month) => readNasa(sw, month)),
    temp: NASA_MONTHS.map((month) => readNasa(temp, month)),
  };
}

/** PVcalc `outputs.totals.fixed.E_y` is kWh/year. */
export function parsePvcalcAnnualKwh(body: unknown): number {
  const annual = (
    body as { outputs?: { totals?: { fixed?: { E_y?: number } } } }
  ).outputs?.totals?.fixed?.E_y;
  if (typeof annual !== 'number') throw new Error('PVcalc sin E_y');
  return annual;
}

/**
 * App azimuth: 0 = north, 180 = south.
 * PVGIS aspect: 0 = south, 90 = west, -90 = east.
 */
export function toPvgisAspect(azimuthFromNorth: number): number {
  let aspect = azimuthFromNorth - 180;
  while (aspect > 180) aspect -= 360;
  while (aspect < -180) aspect += 360;
  return aspect;
}

export function roundCoord(value: number): number {
  return Math.round(value * 100) / 100;
}

export interface GeocodeHit {
  latitude: number;
  longitude: number;
  label: string;
}

/** Nominatim returns lat/lon as strings. */
export function parseNominatim(body: unknown): GeocodeHit | null {
  const rows = body as Array<{ lat?: string; lon?: string; display_name?: string }>;
  if (!Array.isArray(rows) || rows.length === 0) return null;
  const first = rows[0];
  const latitude = Number(first.lat);
  const longitude = Number(first.lon);
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return null;
  return {
    latitude,
    longitude,
    label: first.display_name ?? '',
  };
}

function avg(values: number[]): number {
  if (values.length === 0) throw new Error('Mes sin datos');
  return values.reduce((sum, value) => sum + value, 0) / values.length;
}

function readNasa(series: Record<string, number>, month: string): number {
  const value = series[month];
  if (typeof value !== 'number' || value <= -999) {
    throw new Error(`NASA POWER sin ${month}`);
  }
  return value;
}
