# Navegación con píldoras e Inicio tipo tablero — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** barra superior con pestañas tipo píldora (Inicio · Diseño · Números · Propuesta) y un Inicio que es el tablero del proyecto actual.

**Architecture:** `HomeShell` con `IndexedStack` de 4 `Navigator` anidados y un `ShellScope` que expone `go(ShellTab)`. Las pantallas existentes usan `ShellScope.maybeOf` y, sin él, se comportan como hoy. Qué se muestra en Inicio lo decide `HomeBoard` en `lib/domain/`.

**Tech Stack:** Flutter 3 (Android + web), `flutter_test`. Sin dependencias nuevas.

**Spec:** `docs/superpowers/specs/2026-12-18-pill-nav-home-design.md`

## Global Constraints

- Las cifras salen solo de `DashboardSummary.of(p)`: nada de batería, facturas, potencia instantánea ni actividad.
- Un proyecto sin medir o sin paneles no muestra cifras en 0.
- Nada de `BackdropFilter`.
- Sin desborde a 360 × 800. En cada prueba de ancho, `tester.takeException()` es nulo.
- Tema de `lib/core.dart`: activa `T.ink`, inactivas sobre `T.paper`, borde `T.edge`, acento `T.sun`, tarjeta oscura `T.night`.
- Formato numérico igual al de las píldoras actuales de Números: `toStringAsFixed`. Corrige la línea de la spec sobre la «coma decimal», porque la app usa punto. Dinero con `money()` de `lib/domain/finance.dart`.
- Toda lógica nueva de dominio va en `lib/domain/` con pruebas en `test/domain/`.
- Commits en Conventional Commits, con la línea `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Pruebas en silencio: `~/flutter/bin/flutter test 2>&1 | grep -E "(FAIL|Error:|✕|Some tests failed|All tests passed)" -A 5 | head -n 30`.

## Review Focus

1. Cambiar de proyecto en Inicio con Números ya abierto: Números debe mostrar el proyecto nuevo, no el viejo con sus controladores cargados. La prueba va en la tarea 5.
2. Medir el techo dentro de la pestaña Diseño: después de guardar, la pestaña muestra Distribución sin pantalla en blanco ni error de `Navigator`. La prueba va en la tarea 5.
3. Proyecto con faldones y 0 paneles: Inicio muestra «Acomoda los paneles», no 0 kWh. La prueba va en las tareas 1 y 4.
4. 360 px con nombre de cliente largo («Ferretería y Materiales de Construcción Hermanos Villalobos»): sin desborde en el hero. La prueba va en la tarea 4.
5. Sin proyectos: Números y Propuesta no quedan en blanco, sino que muestran el estado vacío con botón a Inicio. La prueba va en la tarea 5.

---

### Task 1: Dominio `HomeBoard` y `AppState.select`

**Files:**
- Create: `lib/domain/home_board.dart`
- Modify: `lib/painters.dart` (agrega `AppState.select`)
- Test: `test/domain/home_board_test.dart`

**Interfaces:**
- Produces:
  - `enum HomeState { empty, unmeasured, unpacked, ready }`
  - `class HomeView { final Project? project; final HomeState state; }`
  - `HomeBoard.resolve(List<Project> projects, Project? current) -> HomeView`
  - `HomeBoard.greeting(DateTime t) -> String`
  - `HomeBoard.heroLabels(DashboardSummary s) -> List<String>`
  - `AppState.select(Project p) -> void`: asigna `current` y llama `notifyListeners()`, sin escribir en la base.

- [ ] **Step 1: Escribir las pruebas que fallan.** `dashboardProject()` (en `test/support/dashboard_project.dart`) sirve como proyecto `ready`.
  - `resolve([], null)` devuelve `HomeView(project: null, state: empty)`.
  - `resolve([a, b], null)` devuelve `a`. `resolve([a, b], b)` devuelve `b`. `resolve([a], other)` devuelve `a`, porque `current` ya no está en la lista.
  - Proyecto sin `facets` da `unmeasured`. Con `facets` y `panels` vacío da `unpacked`. `dashboardProject()` da `ready`.
  - `greeting(DateTime(2026,1,1,4,59))` es `'Buenas noches'`, `5:00` es `'Buenos días'`, `11:59` es `'Buenos días'`, `12:00` es `'Buenas tardes'`, `18:59` es `'Buenas tardes'` y `19:00` es `'Buenas noches'`.
  - Para `heroLabels` se construye un `DashboardSummary` a mano con `kwp: 4.4`, `acKw: 3.6`, `panels: 16`, `shadeOnBeam: 0.04` y lo demás en cero o vacío. Da `['4.40 kWp', '16 paneles', '3.6 kW AC', 'sombra 4 %']`. Con `shadeOnBeam: 0` no hay etiqueta de sombra. Con `panels: 1` dice `'1 panel'`.
  - `AppState(seedExamples: false)`: después de `select(p)`, `current` es `p` y el listener se llamó una vez.
- [ ] **Step 2: Ejecutar y ver el rojo.** `~/flutter/bin/flutter test test/domain/home_board_test.dart`. Falla porque `home_board.dart` no existe.
- [ ] **Step 3: Implementar** `home_board.dart` y `AppState.select`. `shadeOnBeam` es una fracción de 0 a 1 y se muestra como `(s.shadeOnBeam * 100).round()`. La etiqueta solo aparece si ese redondeo da más de 0.
- [ ] **Step 4: Ejecutar y ver el verde.** Mismo comando, todo pasa.
- [ ] **Step 5: Commit.** `feat: decide what the home dashboard shows in the domain`

### Task 2: `ProjectHero` compartido con etiquetas flotantes

**Files:**
- Create: `lib/widgets/project_hero.dart`
- Modify: `lib/screens/numbers.dart` (`_hero` y `_pill` pasan a usar `ProjectHero`)
- Test: `test/widgets/project_hero_test.dart`

**Interfaces:**
- Consumes: `HomeBoard.heroLabels`.
- Produces: `ProjectHero({Key? key, required Project project, required List<String> labels, Widget? overlay, double aspectRatio = 1.3})`.
  - Pinta el `Glass` con el `SceneView` actual (con el mismo degradado y el mismo `archetype` que `_hero`) y hasta 4 etiquetas flotantes.
  - Las etiquetas van con `Align` en estas posiciones: `(-0.92,-0.35)`, `(0.92,-0.55)`, `(-0.85,0.62)` y `(0.88,0.45)`. Cada una es una píldora `T.paper` con un punto `T.sun` de 6 px, texto de 11 px en negrita y dígitos tabulares, y `Key('hero-label-$i')`.
  - `overlay` se dibuja arriba a la izquierda; Inicio lo usa para el saludo y la cifra.
  - El widget no calcula nada, porque recibe `labels` ya hechas.

- [ ] **Step 1: Escribir las pruebas que fallan.**
  - Con `dashboardProject()` y 4 etiquetas a 360 × 800, se ven `find.byKey(Key('hero-label-0'))` a `-3` y `takeException()` es nulo.
  - Con 2 etiquetas no hay `hero-label-2`.
  - `overlay: Text('hola')` se ve.
- [ ] **Step 2: Ejecutar y ver el rojo.** `~/flutter/bin/flutter test test/widgets/project_hero_test.dart`.
- [ ] **Step 3: Implementar `ProjectHero`.** En Números, `_hero(p, s)` devuelve `ProjectHero(key: Key('dashboard-hero'), project: p, labels: HomeBoard.heroLabels(s).take(3).toList())`, para conservar las 3 píldoras de hoy sin la sombra. Se borra `_pill`.
- [ ] **Step 4: Ejecutar** la prueba nueva y además `test/numbers_dashboard_test.dart` y `test/numbers_inverter_test.dart`. Todo en verde.
- [ ] **Step 5: Commit.** `refactor: share the 3D project hero with floating labels`

### Task 3: Barra `PillNav`

**Files:**
- Create: `lib/widgets/pill_nav.dart`
- Test: `test/widgets/pill_nav_test.dart`

**Interfaces:**
- Produces:
  - `enum ShellTab { home, design, numbers, proposal }`, con `label` («Inicio», «Diseño», «Números», «Propuesta») e `icon` (`Icons.home_rounded`, `Icons.architecture_rounded`, `Icons.bar_chart_rounded` y `Icons.description_rounded`).
  - `PillNav({required ShellTab current, required ValueChanged<ShellTab> onSelect, VoidCallback? onAccount})`.
  - Cada píldora lleva `Key('tab-${tab.name}')`. El círculo de cuenta lleva `Key('nav-account')` y el texto `'C'`. Sin `onAccount`, no se puede tocar.

- [ ] **Step 1: Escribir las pruebas que fallan.**
  - A 360 × 800 se ve `find.text('Inicio')`, no se ve `find.text('Números')`, existe `find.byTooltip('Números')` y no hay excepción.
  - A 1280 × 800 se ven los 4 textos.
  - El `DecoratedBox` o `Container` de `tab-home` tiene `color == T.ink` cuando `current: home`. El de `tab-numbers` no lo tiene.
  - Tocar `tab-numbers` llama `onSelect(ShellTab.numbers)`.
  - Tocar `nav-account` llama `onAccount`.
- [ ] **Step 2: Ejecutar y ver el rojo.**
- [ ] **Step 3: Implementar.**
  - Fila: logo a la izquierda (32 px, círculo con `T.gradient` y «S»; desde 600 px se suma el texto «SolarScan»), el grupo centrado y la cuenta a la derecha.
  - El corte de 600 px se mide con `MediaQuery.sizeOf(context).width`.
  - Las píldoras miden 40 px de alto, con `AnimatedContainer` de 200 ms y `AnimatedSize` para el texto.
- [ ] **Step 4: Ejecutar y ver el verde.**
- [ ] **Step 5: Commit.** `feat: add the pill tab bar`

### Task 4: `ProjectList` e Inicio (`HomeScreen`)

**Files:**
- Create: `lib/widgets/project_list.dart`, `lib/screens/home.dart`
- Test: `test/home_screen_test.dart`

**Interfaces:**
- Consumes: `HomeBoard.resolve`, `greeting`, `heroLabels`; `ProjectHero`; `AppState.select`; `CountUp`, `MonthlyBars`, `CoverageRing` de `dashboard_charts.dart`; `money`.
- Produces:
  - `ProjectList({required List<Project> projects, Project? selected, required ValueChanged<Project> onTap})`. Son las filas de la lista de `ProjectsScreen` (de `projects.dart`, líneas 166 a 213) con su color de estado. La fila seleccionada lleva `Glass(border: T.ink)`, y cada fila `Key('project-${p.id}')`.
  - `HomeScreen({VoidCallback? onMeasure, VoidCallback? onNewProject, DateTime Function()? now})`.
    - Por defecto, `onNewProject` abre `NewProjectScreen` en el navegador raíz (`Navigator.of(context, rootNavigator: true)`).
    - `onMeasure` lo pasa la pantalla base (`go(design)`). Si es nulo, el botón queda deshabilitado.
    - `now` existe para que las pruebas fijen el saludo.
  - Claves: `home-empty`, `home-needs-design`, `home-payback`, `home-coverage`, `home-monthly` y `home-savings`.

- [ ] **Step 1: Escribir las pruebas que fallan.** Se monta con `Store` y `MaterialApp(home: HomeScreen(now: () => DateTime(2026,1,1,15)))`.
  - `AppState(seedExamples: false)` muestra `home-empty`, el texto `'Todavía no hay proyectos'` y `'+  Nuevo proyecto'`.
  - Un proyecto sin facetas muestra `home-needs-design` y `'Mide el techo para ver cifras'`, y no muestra `home-payback`.
  - Con facetas pero sin paneles muestra `'Acomoda los paneles para ver cifras'`.
  - `dashboardProject()` a 360 × 800 muestra `'Buenas tardes'`, `'Tablero'` y un texto con `'kWh/año'`. Con `scrollUntilVisible` se llega a `home-payback`, `home-coverage`, `home-monthly` y `home-savings`. Sin excepción.
  - Lo mismo a 1280 × 800, donde `home-payback` y el hero quedan en la misma fila: `tester.getTopLeft(...).dy` difieren en menos de 1.
  - Con `dashboardProject()` de cliente largo (`customer = 'Ferretería y Materiales de Construcción Hermanos Villalobos'`) a 360, no hay excepción.
  - Con dos proyectos, tocar `project-<id del otro>` cambia el nombre que se ve en el hero.
  - Con `consumption: 0`, `home-coverage` muestra `'Sin consumo declarado'`.
- [ ] **Step 2: Ejecutar y ver el rojo.**
- [ ] **Step 3: Implementar.** El orden y la distribución salen de la sección «Inicio» de la spec.
  - Hero: `ProjectHero(labels: heroLabels(s))` con `overlay` que lleva saludo (12 px, `T.ink45`), cliente (17 px, negrita, `maxLines: 1`, con elipsis), `CountUp(annualKwh, unit: 'kWh/año', size: 30)` y el botón de texto «Cambiar».
  - Ámbar: `Glass(color: T.sun)`. Lleva `Label('recuperas la inversión')` y `CountUp(paybackYears, format: toStringAsFixed(1), unit: 'años', size: 40)`. Si `paybackYears` es nulo, va el texto `'No se recupera en ${horizonYears} años'`.
  - Ahorro: `Glass(color: T.night)` con texto blanco, `'Ahorro el primer año'` y `money(firstYearSavings)` con la moneda `p.finance.currency`. Debajo, `'en ${horizonYears} años: ${money(savingsOverHorizon)}'`.
  - El ancho amplio empieza en 840 px, medido con `LayoutBuilder`.
  - «Cambiar» hace `Scrollable.ensureVisible` sobre una `GlobalKey` de la lista.
- [ ] **Step 4: Ejecutar y ver el verde.**
- [ ] **Step 5: Commit.** `feat: turn the home into the current project's dashboard`

### Task 5: `HomeShell`, `ShellScope` y la navegación de las pantallas

**Files:**
- Create: `lib/screens/shell.dart`
- Modify:
  - `lib/screens/projects.dart`: `SplashScreen` va a `HomeShell`. Se borra `ProjectsScreen`. El alta, al crear, hace `pop` y `go(design)`.
  - `lib/screens/capture.dart`: al guardar.
  - `lib/screens/design.dart`: «Ver produccion» y el botón nuevo «Volver a medir».
  - `lib/screens/numbers.dart`: «Armar propuesta».
- Test: `test/home_shell_test.dart`

**Interfaces:**
- Consumes: `PillNav`, `ShellTab`, `HomeScreen`, `AppState.select`.
- Produces:
  - `HomeShell({Key? key, ShellTab initial = ShellTab.home})`.
  - `ShellScope.maybeOf(BuildContext) -> ShellController?`, con:
    - `go(ShellTab)`;
    - `ShellTab get current`;
    - `NavigatorState navigatorFor(ShellTab)`.
  - `NoProjectView({required VoidCallback onHome})`, con `Key('no-project')` y el texto `'Elige o crea un proyecto en Inicio'`.

- [ ] **Step 1: Escribir las pruebas que fallan.** Se monta `Store` + `MaterialApp(home: HomeShell())`.
  - Arranca en Inicio con `dashboardProject()` creado y se ve `tab-home`.
  - Tocar `tab-numbers` muestra `NumbersScreen` (`find.byType`) y `tab-home` sigue visible.
  - En Números, `scrollUntilVisible` hasta `'Armar propuesta'`. Al tocarlo se ve `ProposalScreen` y no hay ruta apilada: `navigatorFor(numbers).canPop()` es falso.
  - Con `AppState(seedExamples: false)`, tocar `tab-numbers` muestra `no-project`. Tocar su botón vuelve a Inicio.
  - Review Focus 1: hay dos proyectos con distinto `customer` y la pestaña Números ya fue visitada. Se vuelve a Inicio, se toca `project-<otro>` y se va a Números. El `ValueKey` de la raíz de Números es el id del otro proyecto: `find.byKey(ValueKey('numbers-${otro.id}'))`.
  - Review Focus 2: con un proyecto sin facetas, `tab-design` muestra `CaptureScreen`. Se agregan facetas con `state.touch()` y, tras `pumpAndSettle`, se ve `DesignScreen` sin excepción.
  - Un proyecto con facetas en `tab-design` muestra `DesignScreen`. Tocar `'Volver a medir'` apila `CaptureScreen` y `navigatorFor(design).canPop()` es verdadero.
  - A 360 × 800, recorrer las 4 pestañas no da excepción.
  - Las pruebas de pantallas sueltas siguen sin cambios.
- [ ] **Step 2: Ejecutar y ver el rojo.**
- [ ] **Step 3: Implementar.**
  - Raíces de las pestañas:
    - Diseño se arma con un builder que escucha `Store`. Si hay proyecto, devuelve `KeyedSubtree(key: ValueKey('design-${p.id}-${p.facets.isEmpty}'))` con `CaptureScreen` o `DesignScreen`.
    - Números y Propuesta llevan `ValueKey('numbers-${p.id}')` y `ValueKey('proposal-${p.id}')`.
    - Sin proyecto, las tres muestran `NoProjectView`.
  - Al cambiar `current` (se guarda el último id visto en el estado del shell), se hace `popUntil(isFirst)` en Diseño, Números y Propuesta.
  - `PopScope(canPop: false)` y `onPopInvokedWithResult` con este orden: si la pestaña puede hacer `pop`, lo hace; si no es Inicio, va a Inicio; si es Inicio, `SystemNavigator.pop()`.
  - Al arrancar, si `current` es nulo y `HomeBoard.resolve` devuelve un proyecto, se llama `select` en un `postFrameCallback`.
  - Captura, al guardar con `ShellScope`: si `Navigator.of(context).canPop()`, hace `pop`; si no, nada. Sin `ShellScope`, hace el `push` de hoy.
  - Distribución, con `ShellScope`, muestra el `Ghost('Volver a medir')` sobre `Primary('Ver produccion')`, que hace `go(numbers)`.
  - Números, con `ShellScope`, usa «Armar propuesta» para `go(proposal)`.
  - Cuenta se abre con `Navigator.of(context, rootNavigator: true).push(AccountScreen)`, solo si `AccountScope.maybeOf(context) != null`.
- [ ] **Step 4: Ejecutar toda la suite y ver el verde.** También `~/flutter/bin/flutter analyze 2>&1 | tail -n 8`: 0 errores y solo los 4 avisos previos.
- [ ] **Step 5: Commit.** `feat: navigate the app with pill tabs`

### Task 6: Verificación en navegador y PR

- [ ] **Step 1: Build web.** `~/flutter/bin/flutter build web --release` en segundo plano. Se sirve `build/web` con `.claude/launch.json` (`python3 -m http.server 8092 -d build/web`).
- [ ] **Step 2: Revisar en el navegador** a 360 × 800 y en escritorio: Inicio, Diseño, Números, Propuesta y Cuenta.
  - Se revisa con `read_page` y `read_console_messages` (solo errores), sin capturas en el contexto.
  - Si el panel está oculto, se le pide a Ramiro que lo muestre.
- [ ] **Step 3: Revisión final** de la rama completa con un subagente.
- [ ] **Step 4: Push y PR** contra `main` con la descripción de `docs/PROCESS.md`, con `gh` y la cuenta RamiroS1. No se fusiona.
