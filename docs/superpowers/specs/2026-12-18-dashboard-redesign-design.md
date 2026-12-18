# Rediseño tipo tablero: tema nuevo y pantalla Números

Fecha: 2026-12-18 · Rama: `feat/dashboard-redesign` (desde `origin/main` 7df644a)

## Intención

A Ramiro le gustó el estilo del reel «Solaris» de @buildindex.dev, un panel solar
animado (cuatro capturas compartidas en la conversación). Quiere que SolarScan se
vea así. Lo que se ve en las capturas:

- fondo claro y cálido, tarjetas blancas grandes con esquinas muy redondeadas;
- cifras grandes en negrita (4.25 kW, $142.90) con su unidad pequeña al lado;
- un acento ámbar/amarillo; barras y curvas de área; un anillo de porcentaje;
- una tarjeta oscura que destaca la cifra principal;
- una casa isométrica con etiquetas flotantes como portada;
- pestañas tipo píldora con la activa en negro.

Para qué (lectura nuestra, no corregida por él): que la app y lo que ve el
cliente final luzcan profesionales y modernos.

## Alcance acordado: nivel 2

1. **Estilo nuevo en toda la app** cambiando el tema `T` y sus widgets base en
   `lib/core.dart`. Las seis pantallas cambian de aspecto sin cambiar su orden.
2. **Números como tablero**, con la jerarquía del reel.

### No-objetivos

- Pestañas de navegación (nivel 3). Se sigue navegando con botones.
- Reordenar Proyectos, Captura, Diseño, Propuesta o Cuenta.
- PDF de la propuesta.
- Vistas de batería en vivo, facturas o potencia instantánea: la app no tiene
  esos datos.

### Anti-objetivos (fracaso aunque funcione)

- Mostrar cualquier cifra que no salga del cálculo del proyecto. Nada simulado,
  nada de ejemplo en pantalla.
- Bajar el rendimiento en Android (las tarjetas actuales usan `BackdropFilter`,
  que es caro; las nuevas no lo necesitan).
- Romper en un teléfono de 360 px de ancho.
- Chocar con las ramas pendientes: no reescribir `_dcAcCard` ni el selector de
  inversor de `numbers.dart`, ni los botones de `proposal.dart`.

## Enfoques considerados

| Decisión | Opción | Elegida |
|---|---|---|
| Gráficas | **A.** `CustomPainter` propios, como `BarsPainter` y la escena 3D. Sin dependencias. | **A** — el proyecto ya evita plugins (ver comentario en `scene_view.dart`). |
| | B. `fl_chart`: animaciones listas, una dependencia más y cuesta igualar el look. | |
| Estilo | **A.** Cambiar `T`, `Glass`, `Primary`, `Ghost`, `Readout`, `Label`, `Ambient` en su sitio; las llamadas no cambian. | **A** — todas las pantallas cambian sin tocar cada archivo. |
| | B. Widgets nuevos y migración pantalla a pantalla. | |

Ramiro eligió A y A.

## Diseño

### 1. Tema (`lib/core.dart`)

Se conservan los nombres de tokens y widgets; cambian valores y apariencia.

- **Fondo** (`T.bg`, `Ambient`): crema cálido; las manchas pasan de azul/violeta
  a ámbar suave arriba a la derecha y amarillo pálido abajo a la izquierda.
- **Tarjeta** (`Glass`): blanco casi opaco, radio por defecto 24, borde fino
  `T.hair`, sombra suave y difusa. Sin `BackdropFilter`. Mismos parámetros.
- **Botón principal** (`Primary`): píldora negra (`T.ink`) con texto blanco, como
  la pestaña activa del reel. Se elimina el degradado azul.
- **Botón secundario** (`Ghost`): píldora blanca con borde `T.hair`.
- **Acento**: `T.sun` (ámbar) pasa a ser el acento de datos (barras, anillo,
  curva). `T.go` y `T.clay` siguen para bien/alerta. `T.volt` queda para
  selección y enlaces.
- **Cifras** (`Readout`): sans-serif en negrita (w800) con dígitos tabulares
  (`FontFeature.tabularFigures()`) en vez de monoespaciada, para que los dígitos
  no bailen; la unidad sigue pequeña y gris.
- **Etiquetas** (`Label`): se mantienen pequeñas en mayúsculas espaciadas.
- `ThemeData`: semilla ámbar, superficies blancas, botones e inputs con radio
  acorde.

Valores exactos de color: decisión del constructor, cuidando contraste AA del
texto sobre el fondo.

### 2. Números como tablero (`lib/screens/numbers.dart`)

Orden de arriba abajo en teléfono. Desde 840 px de ancho, las filas marcadas
«(2 col.)» se ponen lado a lado.

1. **Portada (2 col. con 2)**: tarjeta con la escena 3D del proyecto
   (`SceneView`, mismo arquetipo y paneles que Propuesta, no interactiva) y
   etiquetas flotantes: kWp, kW AC y número de paneles.
2. **Cifras clave**: cuatro tarjetas con número grande que sube al entrar:
   energía (kWh/año), rendimiento (kWh/kWp), retorno (años) y cobertura del
   consumo como anillo ámbar. Si no hay consumo declarado, el anillo muestra
   «sin consumo» en lugar de un porcentaje. Los avisos actuales (sombra sobre el
   haz, panel sin verificar) se conservan junto a la cifra de energía.
3. **Producción mensual**: barras ámbar que crecen al entrar, línea del consumo
   mensual, iniciales de los meses debajo.
4. **Tarjeta oscura «Ahorro a N años»**: cifra grande del ahorro acumulado, curva
   de flujo acumulado (`FinancialResult.cumulativeFlow`) que cruza cero en el
   año de retorno, y debajo inversión, ahorro primer año, VPN y TIR. Reemplaza
   la tarjeta «retorno» actual, que hoy está al final.
5. **Detalle técnico**: las tarjetas que ya existen, en el mismo orden y con el
   mismo contenido (perfil solar, pérdidas, DC/AC, strings, supuestos,
   supuestos de cálculo, desglose, crédito). Toman el estilo nuevo por el tema.

Animaciones: entrada de 600–900 ms con curva suave; se desactivan si
`MediaQuery.disableAnimations` es verdadero. Al cambiar un supuesto, las cifras
pasan del valor anterior al nuevo.

Textos: en Números se corrigen «Numeros», «energia», «produccion», «kWh/ano»,
«anos», «credito», «Inversion», «primer ano». Fuera de Números no se tocan
textos.

### 3. Dominio (`lib/domain/`)

La pantalla no calcula. Un módulo nuevo, `dashboard_summary.dart`, arma desde el
`Project` (usando `Production`, `Finance` y `SystemQuote`, que ya existen) las
cifras del tablero: kWp, kW AC, paneles, energía anual, rendimiento, retorno
(nulo si no hay), cobertura (nula si no hay consumo), serie mensual, consumo
mensual, flujo acumulado y ahorro a N años. También la escala de las gráficas
(máximo del eje redondeado, año de cruce por cero). Pruebas en
`test/domain/dashboard_summary_test.dart`.

### 4. Definiciones (decisiones del constructor, siguiendo lo que la app ya hace)

- **Ahorro a N años** = `FinancialResult.cumulative` (ahorro bruto, igual que el
  renglón actual). La curva muestra `cumulativeFlow` (neto de la inversión) y se
  rotula «flujo acumulado». Si no hay retorno dentro del horizonte
  (`payback < 0`), el retorno se muestra «—» y la curva no marca cruce.
- **Cobertura** = energía anual / `annualConsumptionKwh`, sin tope en el número
  (puede decir 130 %); el anillo se llena hasta 100 %. Consumo 0 → «sin consumo».
- **Consumo mensual** = consumo anual / 12, línea plana, como hoy.
- **Crédito**: la tarjeta «crédito» sigue en Detalle técnico. Si hay crédito, la
  tarjeta oscura suma un renglón «Cuota mensual».
- **Proyecto mostrado**: el mismo `state.current` que usa hoy Números (no se
  cambia cómo se eligen variantes).
- **Portada sin paneles**: se muestra la casa del arquetipo con 0 paneles; las
  etiquetas dicen 0. Las etiquetas van como píldoras sobre la parte baja de la
  escena.
- **Fuera de alcance**: el enlace público de la propuesta y el PDF. Los colores
  fijos (`Colors.white`/`black`) de otras pantallas solo se tocan si al
  revisarlas en el navegador se ven mal sobre el fondo nuevo.

## Restricciones

- Flutter 3.50.3, Android y web; sin dependencias nuevas.
- TDD: primero la prueba que falla (dominio y una prueba de widget que monte
  Números a 360 px y a 1200 px sin desbordes y con «kWh/año»).
- `flutter analyze` sin errores, `flutter test` en verde.
- Abrir en el navegador cada pantalla (el tema las toca todas) y revisar la
  consola.
- Conflictos aceptados con `feat/grid-aware-inverter`: mover la tarjeta de
  retorno y el encabezado de Números puede chocar en el texto cercano; la
  tarjeta DC/AC y el selector de inversor no se reescriben.
- No se puede hacer push: la rama queda local y se entrega el texto del PR.

## Queda para el constructor

- Valores exactos de color, sombras, tamaños de letra y duraciones.
- Si `BarsPainter` se reescribe o se crea uno nuevo (Propuesta también lo usa).
- Cómo pintar las etiquetas flotantes sobre la escena 3D.
