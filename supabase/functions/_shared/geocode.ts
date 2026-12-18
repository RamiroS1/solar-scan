import { type GeocodeHit, parseNominatim } from './parse.ts';
import { APP_USER_AGENT } from './http.ts';

/** Caja de Colombia, la misma de `LocaleConfig` en la app. */
const COLOMBIA_BBOX = '-81.8,-4.3,-66.8,13.5';

const headers = {
  'User-Agent': APP_USER_AGENT,
  Accept: 'application/json',
  'Accept-Language': 'es',
  Referer: 'https://github.com/RamiroS1/solar-scan',
};

export type GeocodeSource = 'Nominatim' | 'Photon';

export interface GeocodeResult {
  hit: GeocodeHit | null;
  source: GeocodeSource | null;
}

/** Primer resultado de Photon que cae en Colombia. */
export function parsePhoton(body: unknown): GeocodeHit | null {
  const features = (body as { features?: unknown })?.features;
  if (!Array.isArray(features)) return null;
  for (const feature of features) {
    const props = feature?.properties ?? {};
    if (String(props.countrycode ?? '').toUpperCase() !== 'CO') continue;
    const [longitude, latitude] = feature?.geometry?.coordinates ?? [];
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) continue;
    const street = [props.street, props.housenumber].filter(Boolean).join(' ');
    const label = [props.name, street, props.city, props.state, props.country]
      .filter((part, i, all) => part && all.indexOf(part) === i)
      .join(', ');
    return { latitude, longitude, label };
  }
  return null;
}

/**
 * Nominatim primero. Si responde con error (Supabase sale por IPs que
 * Nominatim bloquea con 403) o sin resultados, se pregunta a Photon.
 * Los dos usan datos de OpenStreetMap; la dirección es una aproximación
 * y el instalador ajusta el pin en el mapa.
 */
export async function geocodeAddress(
  address: string,
  fetcher: typeof fetch = fetch,
): Promise<GeocodeResult> {
  const failures: string[] = [];

  const nominatim = await fetcher(
    `https://nominatim.openstreetmap.org/search?${new URLSearchParams({
      q: address,
      format: 'jsonv2',
      countrycodes: 'co',
      limit: '1',
    })}`,
    { headers },
  );
  if (nominatim.ok) {
    const hit = parseNominatim(await nominatim.json());
    if (hit) return { hit, source: 'Nominatim' };
  } else {
    failures.push(`Nominatim ${nominatim.status}`);
    await nominatim.body?.cancel();
  }

  const photon = await fetcher(
    `https://photon.komoot.io/api/?${new URLSearchParams({
      q: address,
      limit: '5',
      bbox: COLOMBIA_BBOX,
    })}`,
    { headers },
  );
  if (photon.ok) {
    const hit = parsePhoton(await photon.json());
    return { hit, source: hit ? 'Photon' : null };
  }
  failures.push(`Photon ${photon.status}`);
  await photon.body?.cancel();
  if (failures.length === 1) {
    // Nominatim respondió sin resultados y Photon falló: no hay dirección.
    throw new Error(failures[0]);
  }
  throw new Error(failures.join(' y '));
}
