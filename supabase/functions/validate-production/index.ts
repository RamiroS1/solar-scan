import { parsePvcalcAnnualKwh, toPvgisAspect } from '../_shared/parse.ts';
import { fetchWithRetry } from '../_shared/retry.ts';
import { APP_USER_AGENT, corsHeaders, json } from '../_shared/http.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    const body = await req.json();
    const lat = Number(body.lat);
    const lon = Number(body.lon);
    const kwp = Number(body.kwp);
    const lossPercent = Number(body.lossPercent);
    const tilt = Number(body.tilt);
    const azimuth = Number(body.azimuth);
    if (![lat, lon, kwp, lossPercent, tilt, azimuth].every(Number.isFinite)) {
      return json(
        { error: 'lat, lon, kwp, lossPercent, tilt y azimuth son obligatorios' },
        400,
      );
    }
    const aspect = toPvgisAspect(azimuth);
    const params = new URLSearchParams({
      lat: String(lat),
      lon: String(lon),
      peakpower: String(kwp),
      loss: String(lossPercent),
      angle: String(tilt),
      aspect: String(aspect),
      outputformat: 'json',
    });
    const response = await fetchWithRetry(
      `https://re.jrc.ec.europa.eu/api/v5_3/PVcalc?${params}`,
      { headers: { 'User-Agent': APP_USER_AGENT, Accept: 'application/json' } },
    );
    if (!response.ok) throw new Error(`PVcalc ${response.status}`);
    const annualKwh = parsePvcalcAnnualKwh(await response.json());
    return json({
      annualKwh,
      aspect,
      source: 'PVGIS 5.3 PVcalc',
      fetchedAt: new Date().toISOString(),
    });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : String(error) }, 502);
  }
});
