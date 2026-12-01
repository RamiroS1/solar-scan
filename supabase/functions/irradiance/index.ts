import { createClient } from 'jsr:@supabase/supabase-js@2';
import { fetchWithRetry } from '../_shared/retry.ts';
import {
  parseNasaPower,
  parsePvgisMrcalc,
  roundCoord,
} from '../_shared/parse.ts';
import { APP_USER_AGENT, corsHeaders, json } from '../_shared/http.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    const url = new URL(req.url);
    const lat = Number(url.searchParams.get('lat'));
    const lon = Number(url.searchParams.get('lon'));
    if (!Number.isFinite(lat) || !Number.isFinite(lon)) {
      return json({ error: 'lat y lon son obligatorios' }, 400);
    }
    const key = `${roundCoord(lat)},${roundCoord(lon)}`;
    const db = client();
    const cached = await db
      .from('irradiance_cache')
      .select('ghi,temp,source,fetched_at')
      .eq('key', key)
      .maybeSingle();
    if (cached.data) {
      return json({ ...cached.data, cached: true });
    }

    const fetchedAt = new Date().toISOString();
    let series;
    let source: string;
    try {
      series = parsePvgisMrcalc(await getJson(pvgisUrl(lat, lon)));
      source = 'PVGIS 5.3 MRcalc';
    } catch {
      series = parseNasaPower(await getJson(nasaUrl(lat, lon)));
      source = 'NASA POWER';
    }

    const row = {
      key,
      ghi: series.ghi,
      temp: series.temp,
      source,
      fetched_at: fetchedAt,
    };
    const saved = await db.from('irradiance_cache').upsert(row);
    if (saved.error) throw new Error(saved.error.message);
    return json({ ...row, cached: false });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : String(error) }, 502);
  }
});

function client() {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) throw new Error('Falta SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY');
  return createClient(url, key);
}

function pvgisUrl(lat: number, lon: number): string {
  const params = new URLSearchParams({
    lat: String(lat),
    lon: String(lon),
    horirrad: '1',
    avtemp: '1',
    outputformat: 'json',
  });
  return `https://re.jrc.ec.europa.eu/api/v5_3/MRcalc?${params}`;
}

function nasaUrl(lat: number, lon: number): string {
  const params = new URLSearchParams({
    parameters: 'ALLSKY_SFC_SW_DWN,T2M',
    community: 'RE',
    latitude: String(lat),
    longitude: String(lon),
    format: 'JSON',
  });
  return `https://power.larc.nasa.gov/api/temporal/climatology/point?${params}`;
}

async function getJson(url: string): Promise<unknown> {
  const response = await fetchWithRetry(url, {
    headers: { 'User-Agent': APP_USER_AGENT, Accept: 'application/json' },
  });
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return response.json();
}
