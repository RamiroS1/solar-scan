import { createClient } from 'jsr:@supabase/supabase-js@2';
import { parseNominatim } from '../_shared/parse.ts';
import { fetchWithRetry } from '../_shared/retry.ts';
import { APP_USER_AGENT, corsHeaders, json } from '../_shared/http.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    const url = new URL(req.url);
    const address = (url.searchParams.get('q') ?? '').trim();
    if (!address) return json({ error: 'q es obligatorio' }, 400);
    const query = address.toLowerCase();
    const db = client();
    const cached = await db
      .from('geocode_cache')
      .select('latitude,longitude,label,fetched_at')
      .eq('query', query)
      .maybeSingle();
    if (cached.data) return json({ ...cached.data, cached: true });

    const params = new URLSearchParams({
      q: address,
      format: 'jsonv2',
      countrycodes: 'co',
      limit: '1',
    });
    const response = await fetchWithRetry(
      `https://nominatim.openstreetmap.org/search?${params}`,
      {
        headers: {
          'User-Agent': APP_USER_AGENT,
          Accept: 'application/json',
          'Accept-Language': 'es',
          Referer: 'https://github.com/RamiroS1/solar-scan',
        },
      },
    );
    if (!response.ok) {
      const detail = (await response.text()).replace(/\s+/g, ' ').slice(0, 180);
      throw new Error(`Nominatim ${response.status}${detail ? `: ${detail}` : ''}`);
    }
    const hit = parseNominatim(await response.json());
    if (!hit) return json({ error: 'Sin resultados en Colombia' }, 404);

    const row = {
      query,
      latitude: hit.latitude,
      longitude: hit.longitude,
      label: hit.label,
      fetched_at: new Date().toISOString(),
    };
    const saved = await db.from('geocode_cache').upsert(row);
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
