# SolarScan — Requerimientos de precisión técnica y planos eléctricos

Noviembre 2026. Especificación de la siguiente etapa de la app Flutter en `RamiroS1/solar-scan`.

El origen es la retroalimentación de un ingeniero que instala sistemas fotovoltaicos en **Colombia**. Una versión anterior del cálculo estaba armada para Costa Rica (regiones, coordenadas de San José, colón). Eso era un error: el país de esta herramienta es Colombia.

## Qué pidió el ingeniero

1. Mediciones fieles a la realidad, y paneles del catálogo que entreguen la potencia que el software dice.
2. Producción según la irradiancia real del sitio en Colombia. 200 m² en Bogotá no producen lo mismo que 200 m² en la costa.
3. Área disponible medida con precisión sobre imagen satelital.
4. Diagrama unifilar del montaje, como función de pago.
5. El contorno del techo se edita después de dibujado: mover puntos, mover y rotar la figura, y ver el área en vivo.
6. Dimensionar por cargas: el usuario lista equipos y la app dice cuántos paneles necesita, no solo cuántos caben.

La medición sobre imagen satelital es lo ideal. El lienzo en blanco editable queda como alternativa.

## Reglas para quien implemente

- La lógica de cálculo vive en `lib/domain/`. No va en pantallas.
- Toda lógica nueva de dominio lleva pruebas en `test/domain/`.
- Un requerimiento por rama y por PR, en el orden de la sección final.
- No inventar fichas técnicas ni valores normativos. Lo que no esté en este documento queda como parámetro configurable, según la tabla de decisiones.
- Si el código y este documento se contradicen, manda el documento.

## Estado del que se parte

App Flutter sin backend, sin persistencia y sin red. Dependencias: `pdf` y `printing`. Flujo: Proyecto → Medición → Diseño → Números → Propuesta (PDF).

Fórmula de producción por faldón y por mes, que el paso 1 no cambia:

```
E_m = P_kWp · H_t,m · d_m · η_fijas · [1 + (γ/100) · (T_c,m − 25)]
```

`H_t` es la irradiación diaria en el plano inclinado (kWh/m²/día). Sale del GHI mensual con fracción difusa por índice de claridad y transposición isotrópica, albedo 0,2.

Las pérdidas fijas son `0,94 × 0,98 × 0,97 × 0,98 × 0,99 × 0,985 = 0,854`. La temperatura de celda usa NOCT de 45 °C y la irradiación diaria dividida por 6 como aproximación de la irradiancia. El coeficiente térmico histórico es −0,35 %/°C para todos los paneles.

## Brechas que explican el cambio de país

| Id | Brecha | Efecto |
|----|--------|--------|
| B1 | Cuatro regiones de Costa Rica. Una dirección colombiana caía en el perfil por defecto | La misma irradiancia para cualquier ciudad de Colombia |
| B2 | Latitud y longitud por defecto 9,93 / −84,14 (San José). Sin geocodificación | La geometría solar usaba una latitud equivocada |
| B3 | Moneda ₡, tarifa 96,4 y costo 840 por Wp; dirección de ejemplo en Escazú | Las cifras no son colombianas |

El resto del diagnóstico (catálogo sin ficha, pérdidas opacas, sin mapa, sin unifilar, sin cuadro de cargas) sigue vigente y se ataca en los pasos 2 a 14. No se adelanta en el paso 1.

## R1. Localización para Colombia

La app funciona con valores colombianos sin tener un país escrito en las fórmulas.

- `lib/domain/locale_config.dart`: moneda, símbolo, tarifa por defecto, costo por Wp por defecto y caja geográfica. Perfil inicial: Colombia, COP.
- Tarifa y costo por Wp son editables por proyecto. No se fijan cifras de mercado en el código: los valores por defecto salen de la configuración. Como este documento no trae una tarifa ni un COP/Wp, el defecto es 0 y el instalador los escribe.
- Sin ubicación resuelta no hay producción. Mientras no exista la irradiancia real (paso 8), el usuario ingresa los 12 GHI a mano. No queda ninguna tabla regional en el código.
- La temperatura de esos meses, hasta tener la serie del sitio, es el ambiente de referencia de NOCT (20 °C), parámetro de `LocaleConfig`, no el clima de una ciudad.
- Si el punto cae fuera de la caja de Colombia, la app avisa y no bloquea.
- Formato de dinero con separador de miles colombiano (punto) y sin decimales.

### Aceptación de R1

- Buscar `Costa Rica`, `Escazu` y `₡` en `lib/` no devuelve resultados.
- Un proyecto nuevo muestra valores en COP en Números, Propuesta y PDF.
- Las pruebas existentes siguen pasando.

## R2. Irradiancia por ubicación

Tres entradas, todas terminan en latitud y longitud: dirección geocodificada, coordenadas escritas, pin en el mapa. Fuente principal PVGIS 5.3 `MRcalc`; respaldo NASA POWER; caché por coordenada redondeada a 0,01°. Las consultas salen de un backend, no del navegador; la única excepción es la dirección, cuando el backend no la puede resolver (ver "Geocodificación"). `SizingHints` deja de usar 1.500 kWh/kWp fijos. El usuario puede sobrescribir los 12 GHI y eso se marca como ajuste manual.

Aceptación: Bogotá (4,711 / −74,072) y Valledupar (10,463 / −73,253), con el mismo techo y los mismos paneles, dan GHI anual y kWh/año distintos. Parsers con una respuesta grabada. Sin red se usa la caché; sin caché, los valores a mano. El PDF muestra fuente y fecha.

## R3. Motor de cálculo verificable

Pérdidas desglosadas y editables (`SystemLosses`): suciedad, desajuste, cableado DC, cableado AC, eficiencia del inversor, disponibilidad y degradación inicial. Los factores actuales quedan como predeterminados. NOCT y coeficiente por módulo. Relación DC/AC visible, con aviso fuera de rango. Sombras de obstáculos en un paso posterior. Contraste con PVcalc (azimut PVGIS: 0 = sur; la app: 0 = norte, 180 = sur).

Aceptación: diferencia anual contra PVcalc menor a 5 % en al menos cinco ciudades colombianas, o se documenta la causa. Cambiar una pérdida cambia el kWh/año y el texto del PDF. Hay pruebas de `solar.dart` y `production.dart`.

Contraste del 12 de diciembre de 2026, PVGIS 5.3 ERA5, sistema de 5 kWp a 10° con azimut 180, pérdidas 14,6 %, coeficiente −0,35 %/°C y NOCT 45 °C. Puntos: Bogotá 4,711 / −74,072, Medellín 6,248 / −75,565, Cali 3,452 / −76,532, Barranquilla 10,969 / −74,781 y Valledupar 10,463 / −73,253. El plano inclinado anual del motor queda a menos de 1 % de `H(i)_y` en las cinco. La energía anual queda en +3,6 %, +4,3 %, +0,7 % y +3,6 % en Bogotá, Medellín, Barranquilla y Valledupar. Cali queda en +5,4 %. La causa es el modelo de módulo: PVcalc descuenta la incidencia (cerca de −3 %) y una pérdida térmica y de baja irradiancia mayor que el coeficiente lineal a temperatura templada. No se agrega un factor para forzar el 5 %. La serie y la respuesta de PVcalc están en `test/fixtures/pvcalc_contrast.json`.

Sombras del paso 11: un punto del plano horizontal está sombreado cuando el rayo hacia el sol cruza el obstáculo por debajo de su altura. x es este, y es norte. El sol bajo el horizonte no sombrea, y la huella del obstáculo no cuenta como techo. Cada mes usa el día representativo y las 24 horas solares, ponderadas con el seno de la altura. Esa fracción se aplica solo al haz directo. El paso de muestreo es 0,5 m. Sin obstáculos el kWh no cambia.

## R4. Catálogo con fichas técnicas

Paneles, inversores y baterías salen del código hacia JSON, con copia local. Cada panel lleva los datos STC (Pmax, Voc, Isc, Vmp, Imp, eficiencia, coeficientes, NOCT, tolerancia, degradación, celdas, peso, dimensiones, enlace a la ficha y fecha). Validar eficiencia contra `Pmax / (ancho × alto × 1.000)` dentro de 0,5 puntos, y `Vmp × Imp` contra Pmax dentro de 1 %. Lo que no tenga ficha queda "sin verificar". En Números y en la propuesta se separan kWp STC, kW AC del inversor y kWh/año.

## R5. Medición y edición del área

R5A, sin mapa: vértices editables, insertar, borrar (mínimo 3), mover y rotar la figura, flechas de 0,1 m, longitud de lado, área en vivo, snap 0,1 m / 0,5 m / ninguno, deshacer 20 pasos, aviso si el polígono se cruza. Lógica en `lib/domain/outline_editor.dart`. `layout.dart` no cambia.

R5B: `flutter_map` con teselas satelitales. Token y URL por configuración. Vértices geográficos convertidos a metros locales. Calibración por un lado conocido. Varios faldones. Sin red, el lienzo de R5A.

## R6. Unifilar (función de pago)

Strings con Voc a temperatura mínima, Vmp en el rango MPPT y corriente de entrada. Reglas con nombre y versión en `lib/domain/electrical_rules.dart`, orientadas a la NTC 2050 sección 690 y al RETIE (Resolución 40117 de 2024). Cada factor cita el artículo o queda "por confirmar". El paso 12 entrega esa configuración. El paso 13 entrega el plano: una hoja vectorial con el arreglo, el seccionador DC, el inversor, la protección AC, el medidor, el punto de conexión y la rama de cargas. Es un borrador: lo firma un profesional con matrícula. PDF con marca de agua "VISTA PREVIA" hasta que la cuenta tenga saldo. El precio no se escribe en el código. Sin pasarela en esta etapa. Lo que no está en la ficha queda por confirmar; ver Decisiones.

## R7. Dimensionamiento por cargas

Recibo mensual, o cuadro de cargas (equipo, cantidad, W, horas al día, días a la semana). La energía define los paneles; la potencia sumada se muestra aparte y contrasta con el inversor.

```
E_día = Σ n · P · h · (d/7)
P_kWp = E_día · c / (HSP · PR)
N = techo(P_kWp · 1000 / Wp)
```

`c` por defecto 0,90. HSP y PR salen del sitio y de las pérdidas cuando existan. En Diseño: "Necesitas N paneles; en tu techo caben M".

Aceptación: 5 bombillos de 10 W por 5 h y una nevera de 150 W por 8 h dan 1.450 Wh al día. El mismo cuadro pide más paneles donde hay menos horas sol pico. El modo recibo conserva el flujo actual.

## Decisiones

| Tema | Decisión |
|------|----------|
| País | Colombia. Nada de Costa Rica en el dominio |
| Irradiancia | PVGIS 5.3 principal, NASA POWER respaldo. Hasta ese paso, GHI manual |
| Precisión | Menos de 5 % contra PVcalc, o se documenta la causa. El contraste de diciembre de 2026 deja a Cali en +5,4 % por incidencia y temperatura; ver R3 |
| Pérdidas | Las actuales (14,6 %), luego desglosadas y editables |
| Tarifa y COP/Wp | Parámetros del proyecto. Defecto 0, no una cifra de mercado inventada |
| Crédito | Plazo en meses (defecto 60) y tasa efectiva anual (defecto 0). La tasa la escribe el instalador; no hay una cifra de mercado inventada. Cuota = sistema francés. Con tasa 0, el principal se reparte en cuotas iguales |
| Catálogo | Los equipos actuales, verificados contra ficha o marcados "sin verificar" |
| Mapas | `flutter_map`. URL en `SATELLITE_TILE_URL` y token en `SATELLITE_TILE_TOKEN`. Si la URL trae `{token}`, se sustituye. Sin URL, el lienzo de R5A |
| Metros locales | Radio ecuatorial WGS84, 6.378.137 m. Origen: latitud y longitud del proyecto. x al este, y al norte |
| Calibración | Un lado conocido escala toda la figura. El vértice inicial de ese lado queda fijo |
| Sombras | Haz directo, plano horizontal, paso 0,5 m. Ver R3. La altura del obstáculo la escribe el instalador; el defecto al dibujarlo es 1 m |
| Geocodificación | Nominatim detrás del backend, limitado a Colombia. Si Nominatim responde error (403 desde las Edge Functions) o sin resultados, Photon (komoot) con la caja de Colombia. Photon también responde 403 a las Edge Functions, así que, si el backend falla, la app consulta Photon desde el dispositivo, una vez por toque de «Buscar dirección» y sin enviar la llave del backend. Las dos fuentes son OpenStreetMap y no resuelven bien la placa colombiana (`Calle 80 # 70-10`): el pin en el mapa es el ajuste final |
| Backend | Supabase: Postgres, Auth y Edge Functions, en `supabase/` |
| Plataformas | Android y web |
| Sistema | Solo conectado a red |
| Strings | Voc con el coeficiente de la ficha a la temperatura mínima. Vmp usa el coeficiente de Pmax (por confirmar: la ficha no trae coeficiente de Vmp). Isc a la temperatura máxima, sin el factor de la NTC 2050 sección 690 (por confirmar; no se aplica). `maxInputCurrentA` se toma como límite de un MPPT y los strings se reparten entre los MPPT de la ficha (por confirmar). La temperatura mínima y la máxima las escribe el instalador; si faltan, se usan el mínimo y el máximo de la serie mensual de ambiente y se dice que no son temperatura de celda. Reglas: Borrador de strings 2026-12-13 |
| Unifilar | PDF vectorial de una hoja. Cadena: arreglo FV, seccionador DC, inversor, protección AC, medidor y punto de conexión, más la rama de cargas (y la batería solo si el proyecto la incluye). Símbolos orientados a IEC 60617, sin número de símbolo citado. Seccionador, protección, medidor, tensión de red, puesta a tierra, limitador de inyección y acoplamiento de la batería quedan por confirmar: no se inventan calibres. Marca de agua VISTA PREVIA mientras la cuenta no tenga saldo. El precio del plano no está en el código |
| Cobro del plano | Saldo entero por cuenta, en `drawing_accounts`. La persona entra con correo y clave. Al crearse, el saldo es 0 y el unifilar lleva marca de agua. Un administrador (`app_metadata.role = admin`, asignado en el dashboard de Auth, no en `user_metadata`) puede subirlo. La app no descuenta el saldo y no escribe un precio. Sin pasarela. Irradiancia y geocodificación siguen con la llave pública |

## Orden de implementación

| Paso | Entrega | Requerimiento | Depende de |
|------|---------|---------------|------------|
| 1 | Localización a Colombia y pruebas del motor | R1 y las pruebas de R3 | nada |
| 2 | Editor de contorno | R5A | 1 |
| 3 | Dimensionamiento por cargas | R7 | 1 |
| 4 | Pérdidas editables, temperatura por módulo, DC/AC | R3, sin sombras ni PVcalc | 1 |
| 5 | Catálogo como datos y validaciones | R4 | 1 |
| 6 | Persistencia local con drift | base, E1.1 | 5 |
| 7 | Backend Supabase: geocode, irradiancia, catálogo, PVcalc | R2 y R4 | 5 |
| 8 | Ubicación e irradiancia real en la app | R2 | 6 y 7 |
| 9 | Contraste con PVcalc | R3 | 8 |
| 10 | Imagen satelital, calibración, varios faldones | R5B | 2 y 8 |
| 11 | Sombras de obstáculos | R3, E4.1 | 10 |
| 12 | Configuración de strings | R6, E11.1 | 5 |
| 13 | Unifilar en PDF | R6 | 3 y 12 |
| 14 | Cuentas y saldo del plano | R6 | 7 y 13 |

Los pasos 1 a 6 no necesitan backend ni llaves. Antes del 7 hace falta el proyecto de Supabase. Antes del 10, el token de teselas.

## Fuentes

Código de partida: `RamiroS1/solar-scan`, rama `main`, commit `044ee29`.

PVGIS 5.3 (`MRcalc`, `PVcalc`), NASA POWER, Resolución 40117 de 2024 (RETIE) y el concepto CREG sobre el diagrama unifilar de un autogenerador a pequeña escala. Las referencias normativas no reemplazan la norma ni el criterio de un ingeniero matriculado.
