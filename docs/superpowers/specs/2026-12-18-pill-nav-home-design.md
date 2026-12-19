# Navegación con píldoras e Inicio tipo tablero — diseño

Fecha: 2026-12-18 · Rama: `feat/pill-nav-home` · Sigue al PR #60 (tema y tablero de Números).

## Intención

Ramiro quiere que SolarScan se parezca a las capturas del reel «Solaris» (@buildindex.dev).
Lo que más se nota que falta es la barra de pestañas tipo píldora arriba y un inicio que ya sea
el tablero del proyecto: la casa 3D con etiquetas flotantes y cifras grandes en tarjetas. Lo
quiere para que la app se vea como un producto terminado cuando se la muestra a un cliente.

## Objetivos

1. Una barra superior fija con logo, un grupo de pestañas tipo píldora y el acceso a Cuenta.
   Pestañas: **Inicio · Diseño · Números · Propuesta**. La activa es una píldora negra (`T.ink`)
   con texto blanco y las demás van sobre papel (`T.paper`).
2. **Inicio** muestra el tablero del proyecto actual con cifras de `DashboardSummary.of(p)`.
   Debajo van la lista de proyectos y el botón «+ Nuevo proyecto».
3. Funciona a 360 px y en escritorio.

## No objetivos

- Rehacer Captura, Distribución, Números, Propuesta o Cuenta. Conservan su contenido y su
  `AppBar` con título. Solo cambia a dónde llevan sus botones de «siguiente».
- Direcciones por pestaña en web (`/numeros`).
- Modo oscuro.

## Anti-objetivos (fracasa aunque funcione)

- Cualquier cifra que no salga del cálculo del proyecto: nada de batería, facturas, potencia
  instantánea ni «actividad reciente».
- Ceros mostrados como si fueran resultados. Un proyecto sin techo medido no muestra 0 kWh.
- Usar `BackdropFilter`.
- Desbordes o texto cortado a 360 px.

## Enfoques considerados

| Enfoque | Qué da | Qué cuesta |
|---|---|---|
| **A. Pantalla base con `IndexedStack` y un `Navigator` anidado por pestaña** (elegido) | La barra siempre visible, cada pestaña guarda su estado y su pila, cero dependencias, poco cambio por pantalla | En web la URL no cambia por pestaña |
| B. Barra pegada en cada pantalla, `pushReplacement` al tocar | Lo más rápido | Rearma la pantalla en cada cambio, pierde estado y parpadea |
| C. `go_router` con `StatefulShellRoute` | URL por pestaña | Dependencia nueva y rehacer toda la navegación |

Ramiro eligió A.

## Diseño

### Barra superior (`lib/widgets/pill_nav.dart`)

```
escritorio  [☀ SolarScan]      ( ●Inicio )( Diseño )( Números )( Propuesta )      [C]
360 px      [☀]   ( ●⌂ Inicio )( ✎ )( $ )( ▤ )                                   [C]
```

- Contenedor del grupo: píldora `T.paper` con borde `T.edge`. La pestaña activa es una píldora
  `T.ink` con texto e ícono blancos.
- Por debajo de 600 px de ancho, las inactivas solo llevan ícono y la activa lleva ícono y
  texto. Desde 600 px, todas llevan texto. El cambio de ancho se anima con `AnimatedSize`.
- Las inactivas tienen `Tooltip` y `Semantics(label:)` con su nombre, para que se puedan leer y
  tocar sin texto.
- El círculo `C` de la derecha abre `AccountScreen` en el navegador raíz, encima de la barra,
  como hoy. Solo se puede tocar si hay `AccountScope`, igual que ahora.
- Sin `BackdropFilter`. Altura total cerca de 64 px con `SafeArea`.

### Pantalla base (`lib/screens/shell.dart`, `HomeShell`)

- La crea `SplashScreen` en lugar de `ProjectsScreen`.
- Usa `IndexedStack` con 4 `Navigator` anidados, uno por pestaña, cada uno con su `GlobalKey`.
- Expone `ShellScope` (InheritedWidget) con `go(ShellTab)`. Las pantallas lo buscan con
  `ShellScope.maybeOf(context)`. Si es nulo, como en las pruebas que montan una pantalla suelta,
  siguen haciendo `push` como hoy.
- Botón atrás de Android (`PopScope`): primero se cierra lo apilado en la pestaña. Si no hay
  nada, vuelve a Inicio. En Inicio, deja salir.
- Al arrancar, si `state.current` es nulo y hay proyectos, toma el primero. Eso lo decide la
  regla de dominio de abajo.

### Raíz de cada pestaña

| Pestaña | Raíz |
|---|---|
| Inicio | `HomeScreen` (nuevo) |
| Diseño | `CaptureScreen` si `p.facets` está vacío, `DesignScreen` si no; se vuelve a evaluar con `Store` |
| Números | `NumbersScreen` |
| Propuesta | `ProposalScreen` |

Si no hay proyecto, Diseño, Números y Propuesta muestran un estado vacío con el texto «Elige o
crea un proyecto en Inicio» y un botón que lleva a Inicio. No quedan en blanco como hoy
(`Scaffold(body: SizedBox())`).

### Cambios de navegación en las pantallas existentes

Decisiones del constructor tras la revisión (marcadas como tales):

- *(decisión)* `ProjectsScreen` desaparece. Su lista pasa a un widget compartido
  `ProjectList` (`lib/widgets/project_list.dart`) que usa Inicio. `NewProjectScreen` se queda en
  `projects.dart`. `SplashScreen` hace `pushReplacement(HomeShell)` en el navegador raíz de
  `MaterialApp`, que sigue existiendo para Cuenta y el alta.
- *(decisión)* El alta de proyecto se abre en el navegador raíz, a pantalla completa y sin barra.
  Al crear: `state.create(p)`, `pop` del alta y después `go(ShellTab.design)`.
- *(decisión)* La raíz de Diseño lleva una `ValueKey` por `facets.isEmpty`, así que el cambio de
  Captura a Distribución reemplaza el widget limpio. El aviso «El acomodo de paneles se
  recalculó» usa el `ScaffoldMessenger` raíz y sobrevive al cambio.
- *(decisión)* Al cambiar de proyecto (`select` o `create`), Diseño, Números y Propuesta se
  cierran hasta su raíz y sus raíces llevan `ValueKey(p.id)`. Así no queda estado del proyecto
  anterior, como los controladores que Números carga una vez. Las ediciones de esas pantallas
  ya se guardan al cambiar (`state.touch`), así que no se pierde nada.
- *(decisión)* Botón atrás de Android: primero se cierra lo apilado en la pestaña actual. Si
  no es Inicio, vuelve a Inicio. En Inicio, deja salir. El alta y Cuenta viven en el navegador
  raíz y se cierran antes que todo.

- Captura, al guardar el techo: dentro de la pantalla base, hace `pop` si la pestaña tiene algo
  apilado (llegó desde «Volver a medir»). Si no, no hace nada y la raíz pasa sola a Distribución
  porque ya hay faldones. Fuera de la pantalla base hace `push(DesignScreen)` como hoy.
- Distribución: «Ver produccion» va a `go(ShellTab.numbers)`. Se agrega el botón secundario
  «Volver a medir», que apila `CaptureScreen` en la pestaña Diseño.
- Números: «Armar propuesta» va a `go(ShellTab.proposal)`.
- Alta de proyecto: después de `state.create(p)`, cierra el alta y va a `go(ShellTab.design)`.
- `AppState.select(p)`: nuevo método que asigna `current` y notifica. Tocar un proyecto en la
  lista de Inicio lo usa, y el tablero cambia a ese proyecto.

### Inicio (`lib/screens/home.dart`)

**Ancho ≥ 840 px:**
```
┌ hero (flex 7) ─────────────────────────────┐┌ ámbar (flex 4) ─────────┐
│ Buenas tardes · Casa Villalobos [Cambiar]  ││ Recuperas la inversión   │
│ 6.240 kWh/año     ┌4,40 kWp┐               ││ 5,8 años                 │
│            ┌16 paneles┐ 🏠  ┌3,6 kW AC┐     │└──────────────────────────┘
│                   └sombra 4 %┘             │┌ cobertura ◯ 92 % ───────┐
└────────────────────────────────────────────┘└──────────────────────────┘
┌ producción mensual (MonthlyBars) ┐┌ ahorro, tarjeta oscura T.night ┐
┌ Proyectos (lista) ─────────────────────────────────── + Nuevo proyecto ┐
```
**Ancho < 840 px:** una columna en este orden: hero, fila de 2 tarjetas (ámbar y cobertura),
barras, ahorro y proyectos.

- **Hero:** el `SceneView` del `_hero` de Números, que se extrae a un widget compartido
  `ProjectHero` (`lib/widgets/project_hero.dart`) para que Números y Inicio usen el mismo.
  Encima, el saludo y el nombre del cliente arriba a la izquierda, y la cifra grande
  `CountUp(annualKwh)` kWh/año. Las etiquetas flotantes son píldoras blancas con un punto ámbar,
  en posiciones fijas relativas (`Align`) alrededor de la casa.
  - A 360 px no se pisan: van como máximo 4, dos arriba y dos abajo, y el texto es de 11 px.
- **Tarjeta ámbar** (`T.sun`): «Recuperas la inversión», con `paybackYears` en años. Si es nulo,
  dice «No se recupera en {horizonYears} años» sin cifra grande.
- **Cobertura:** `CoverageRing(coverage)`. Si es nula, dice «Sin consumo declarado».
- **Barras:** `MonthlyBars(monthlyKwh, reference: monthlyConsumptionKwh)`.
- **Ahorro:** tarjeta `T.night` con «Ahorro el primer año» `firstYearSavings` y, en pequeño,
  «en {horizonYears} años» `savingsOverHorizon`, en la moneda del proyecto.
- **Proyectos:** las mismas filas de la lista de hoy (cliente, estado, dirección, resumen), con
  la actual marcada con borde `T.ink`. Tocar una la selecciona.
- «Cambiar» en el hero baja hasta la lista con `Scrollable.ensureVisible`.

**Estados**, que decide el dominio:

| Estado | Cuándo | Qué se ve |
|---|---|---|
| `empty` | no hay proyectos | ilustración del logo, «Todavía no hay proyectos», `Primary('+ Nuevo proyecto')` |
| `unmeasured` | proyecto actual sin faldones (`facets` vacío) | hero con casa sin paneles, saludo, «Mide el techo para ver cifras» y `Primary('Medir techo')` → `go(design)` (abre Captura); sin tarjetas de cifras; lista de proyectos debajo |
| `unpacked` | con faldones pero 0 paneles | igual, con «Acomoda los paneles para ver cifras» y `Primary('Acomodar paneles')` → `go(design)` (abre Distribución) |
| `ready` | proyecto con paneles | tablero completo |

### Dominio (`lib/domain/home_board.dart`, pruebas en `test/domain/home_board_test.dart`)

- `HomeBoard.resolve(projects, current)` devuelve el proyecto que se muestra (`current`, o el
  primero si `current` es nulo o ya no está en la lista) y el estado (`empty`, `unmeasured`,
  `unpacked` o `ready`). Usa la misma regla que la raíz de Diseño (`facets` vacío = sin medir). Así queda fuera de los widgets.
- `HomeBoard.greeting(DateTime)` (hora local del dispositivo): «Buenos días» de 5:00 a 11:59, «Buenas tardes» de 12:00 a
  18:59, «Buenas noches» el resto.
- `HomeBoard.heroLabels(DashboardSummary)`: lista ordenada de etiquetas (`kWp`, `paneles`,
  `kW AC`, `sombra %`). La de sombra solo aparece si `shadeOnBeam > 0` y va en porcentaje entero
  redondeado. Formato colombiano con
  coma decimal, como el resto de la app.

### Pruebas (TDD, rojo primero)

- `test/domain/home_board_test.dart`: `resolve`, `greeting` y `heroLabels`.
- `test/widgets/pill_nav_test.dart`: la activa pinta `T.ink`; a 360 px las inactivas no
  muestran texto y no hay desborde; al tocar, avisa el índice.
- `test/home_shell_test.dart`, que monta `HomeShell` con `Store`:
  - arranca en Inicio con el proyecto de muestra;
  - tocar Números muestra `NumbersScreen` y la barra sigue;
  - «Armar propuesta» cambia a la pestaña Propuesta;
  - sin proyectos, Inicio muestra el estado vacío;
  - sin proyecto, Números muestra el estado vacío y no queda en blanco;
  - a 360 px no hay excepciones de desborde.
- Las pruebas que ya montan pantallas sueltas siguen pasando sin cambios, porque el camino sin
  `ShellScope` es el de hoy.

## Restricciones

- Flutter (Android y web), sin dependencias nuevas.
- Tema existente en `lib/core.dart` (`T`, `Glass`, `Primary`, `Readout`, `Label`).
- Reutilizar `lib/widgets/dashboard_charts.dart`.
- `flutter analyze` sin errores nuevos (hay 4 avisos previos en main) y `flutter test` en verde.

## Decisiones que quedan al constructor

- Íconos exactos de cada pestaña (Material Icons).
- Las posiciones fijas de las etiquetas flotantes, siempre que no se pisen a 360 px.
- Duraciones de animación.
