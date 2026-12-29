# Backend de SolarScan

Supabase guarda el catálogo y la caché de irradiancia y geocodificación. Las consultas a PVGIS, NASA POWER y Nominatim salen de Edge Functions, no del navegador.

No hay llaves en este repositorio. `SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY` las inyecta Supabase al desplegar la función. La app, más adelante, solo usará la URL y la llave pública.

## Proyecto desplegado

El proyecto en uso es `unvcomcxmnwvwtqgaxcs` (`https://unvcomcxmnwvwtqgaxcs.supabase.co`), en `us-west-2`. La migración del catálogo y las tres funciones ya están aplicadas ahí. La app no guarda la llave: se pasa al arrancar.

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://unvcomcxmnwvwtqgaxcs.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=LA_LLAVE_PUBLICA \
  --dart-define=SATELLITE_TILE_URL='https://tiles.example/{token}/{z}/{x}/{y}.png' \
  --dart-define=SATELLITE_TILE_TOKEN=EL_TOKEN
```

`SATELLITE_TILE_URL` y `SATELLITE_TILE_TOKEN` son del paso 10. Si la URL no trae `{token}`, el token puede omitirse. Sin URL, la medición usa el lienzo en blanco.

`LA_LLAVE_PUBLICA` es la anon key del dashboard, en Project Settings → API. No es la service role.

Nominatim responde 403 desde las Edge Functions: la política de OSM niega el uso del servidor público desde un hosting. Por eso `geocode` pasa a Photon (komoot), también sobre OpenStreetMap y sin llave, cuando Nominatim falla o no encuentra la dirección; la respuesta dice qué fuente usó en `source`. El 2026-12-28 Photon también respondió 403 a la función desplegada, y la app pasó a consultar Photon desde el dispositivo cuando `geocode` falla (`lib/domain/photon_geocoder.dart`). Con la placa colombiana (`Calle 80 # 70-10`) las dos fuentes ubican la calle pero no el número, así que el instalador ajusta el pin en el mapa.

## Qué hay que ejecutar

Esto no se puede hacer desde el repo: hace falta un proyecto de Supabase.

1. Crea un proyecto en https://supabase.com/dashboard.
2. Instala la CLI: https://supabase.com/docs/guides/cli
3. En la raíz del repo:

```bash
supabase login
supabase link --project-ref EL_ID_DEL_PROYECTO
supabase db push
supabase functions deploy irradiance
supabase functions deploy geocode
supabase functions deploy validate-production
supabase functions deploy proposal-share
```

`EL_ID_DEL_PROYECTO` es el Reference ID del proyecto, en Settings → General.

Las funciones de clima quedan públicas (`verify_jwt = false`). El paso de cuentas no las cierra: lo que se paga es el plano, no la irradiancia. `proposal-share` también es pública: solo entrega la cotización si se conoce el token. Nominatim no usa llave. Hay que llamarlo poco: la función guarda cada dirección.

## Cuentas y saldo del plano

La migración `20261214005421_drawing_accounts.sql` crea `drawing_accounts`. Ya está aplicada en el proyecto `unvcomcxmnwvwtqgaxcs`. Cada persona lee la suya. Solo un administrador cambia el saldo. El administrador es un usuario cuyo `app_metadata` tiene `"role": "admin"`. Eso se pone en Authentication → Users, no en la app, porque `user_metadata` lo puede editar la persona.

Con saldo 0 el PDF del unifilar lleva la marca de agua. Con saldo mayor que cero, no. Esta etapa no resta el saldo ni escribe un precio. No hay pasarela.

```bash
supabase db push
```

## Link web de propuesta

La migración `20261215154902_proposal_shares.sql` crea `proposal_shares`. Ya está aplicada en el proyecto. Quien está autenticado publica un snapshot JSON de la variante activa. La función `proposal-share` sirve una página HTML responsive con ese token (`?t=`). El cliente no necesita la app.

La migración `20261215165650_proposal_signatures.sql` agrega firma, timestamp y estado `approved`. El cliente dibuja en el canvas del link; al firmar, el estado pasa a APROBADO. La app puede leer esa firma (`format=json`) y embeberla en el PDF.

## Funciones

| Función | Entrada | Salida |
|---|---|---|
| `irradiance` | `lat`, `lon` | 12 GHI en kWh/m²/día, 12 temperaturas en °C, fuente y fecha |
| `geocode` | `q` | latitud, longitud y nombre, solo Colombia |
| `validate-production` | JSON `lat`, `lon`, `kwp`, `lossPercent`, `tilt`, `azimuth` | kWh/año de PVcalc |
| `proposal-share` | `t` (token) | HTML de la cotización congelada |

`irradiance` prueba PVGIS 5.3 MRcalc y, si falla, NASA POWER. La caché usa la coordenada redondeada a 0,01°. Ante 429 o 529 espera y reintenta.

El azimut de la app (0 = norte, 180 = sur) se convierte al de PVGIS (0 = sur) antes de llamar a PVcalc.

## Unidades, leídas de una respuesta real

Bogotá, 4,711 / −74,072, el 1 de diciembre de 2026. Los JSON están en `fixtures/`.

- PVGIS `H(h)_m` es kWh/m² **por mes**. Se promedian los años y se divide por los días del mes.
- PVGIS `T2m` ya es °C.
- NASA `ALLSKY_SFC_SW_DWN` ya es kWh/m²/día. `T2M` es °C.
- PVcalc `outputs.totals.fixed.E_y` es kWh/año. En ese punto, 5 kWp, 10° al sur y 14,6 % de pérdidas dieron 6563,51 kWh/año.
- El contraste del paso 9 repite ese sistema en cinco ciudades. El plano inclinado del motor queda a menos de 1 % de `H(i)_y`. La energía queda dentro del 5 % en Bogotá, Medellín, Barranquilla y Valledupar. Cali queda en +5,4 %: PVcalc resta la incidencia y una pérdida térmica que el coeficiente lineal −0,35 %/°C no alcanza. Los números están en `test/fixtures/pvcalc_contrast.json`.
- Nominatim devuelve `lat` y `lon` como texto.

En ese mismo punto NASA dio una temperatura de unos 19 °C y PVGIS, a 2555 m, unos 12 °C. Por eso PVGIS es la fuente principal.

## Pruebas de los parsers

```bash
node --experimental-strip-types --test supabase/functions/_shared/parse.test.ts supabase/functions/_shared/geocode.test.ts
```
