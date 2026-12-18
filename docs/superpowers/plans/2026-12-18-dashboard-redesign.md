# Rediseño tipo tablero — Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tema nuevo (tarjetas blancas, píldoras negras, acento ámbar, cifras en negrita) en toda la app y la pantalla Números como tablero con portada 3D, cifras clave, barras mensuales y tarjeta oscura de ahorro.

**Architecture:** Las cifras salen de un módulo de dominio nuevo (`DashboardSummary.of(Project)`) que reúsa `Production`, `Finance` y `SystemQuote`. Las gráficas son `CustomPainter` propios en `lib/widgets/dashboard_charts.dart`. El estilo cambia en sitio en `lib/core.dart`, sin cambiar nombres ni parámetros.

**Tech Stack:** Flutter 3.50.3 (`export PATH=$HOME/flutter/bin:$PATH`), Dart, flutter_test. Sin dependencias nuevas.

**Spec:** `docs/superpowers/specs/2026-12-18-dashboard-redesign-design.md`

## Global Constraints

- Sin dependencias nuevas en `pubspec.yaml`.
- Ninguna cifra en pantalla que no salga del cálculo del proyecto.
- `Glass` sin `BackdropFilter`; radio por defecto 24.
- Debe verse sin desbordes a 360 px de ancho; dos columnas desde 840 px.
- Animaciones de entrada 600–900 ms; apagadas si `MediaQuery.disableAnimations`.
- No reescribir `_dcAcCard`, `_stringsCard` ni el selector de inversor de `numbers.dart`; no tocar `proposal.dart` ni `proposal_pdf.dart`.
- Textos en Números con tildes: «Números», «energía», «kWh/año», «años», «crédito», «Inversión».
- Commits Conventional Commits terminados en `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Proyecto sin perfil solar (`solarSite == null`): todo 0, retorno «—», sin NaN. → Task 1 `no site gives finite zeros`.
2. Proyecto sin paneles (kWp 0): rendimiento y cobertura finitos. → Task 1 `no panels stays finite`.
3. Cifras en COP (millones) en tarjetas de 360 px: no desbordan. → Task 4 prueba a 360 px con supuestos por defecto.
4. Animaciones apagadas: la cifra final se ve sin esperar. → Task 3 `count up shows the final value when animations are off`.
5. Cobertura sobre 100 %: el texto dice 130 %, el anillo se llena solo hasta 1. → Task 1 y Task 3.

---

### Task 1: Cifras del tablero en el dominio

**Files:**
- Create: `lib/domain/dashboard_summary.dart`
- Create: `test/support/dashboard_project.dart`
- Test: `test/domain/dashboard_summary_test.dart`

**Interfaces:**
- Produces:
  ```dart
  class DashboardSummary {
    final double kwp, acKw, annualKwh, specificYield, shadeOnBeam;
    final int panels, horizonYears;
    final double? paybackYears;   // null si Finance.payback < 0
    final double? coverage;       // energía / consumo anual; null si consumo <= 0; sin tope
    final List<double> monthlyKwh;          // 12
    final double monthlyConsumptionKwh;     // consumo anual / 12
    final List<double> cumulativeFlow;      // FinancialResult.cumulativeFlow
    final double savingsOverHorizon;        // FinancialResult.cumulative
    final double capex, firstYearSavings, npv;
    final double? irr;
    final double? loanMonthlyPayment;       // LoanQuote.of(...)?.monthlyPayment
    static DashboardSummary of(Project p);
  }
  double niceAxisMax(double v); // menor de {1, 2, 2.5, 5} × 10^n que sea >= v; v <= 0 → 1
  ```
  Fixture: `Project dashboardProject({double consumption = 6000, bool withSite = true, int panels = 4})` en `test/support/dashboard_project.dart` (módulo 1000 Wp, GHI 5, 20 °C, Bogotá, faceta 10×10 inclinada 10° al sur, como `_reference` de `production_test.dart`).

- [ ] **Step 1: Escribir las pruebas que fallan** en `dashboard_summary_test.dart`:
  - `matches Production and Finance`: `annualKwh == Production.estimate(p).annual`, `savingsOverHorizon == Finance.analyze(...).cumulative`, `monthlyKwh.length == 12`, `panels == 4`, `kwp == 4.0`.
  - `coverage is uncapped`: con consumo = annual/1.3 → `coverage` ≈ 1.3 (`closeTo(1.3, 1e-9)`).
  - `no consumption gives null coverage`: consumo 0 → `coverage == null`, `monthlyConsumptionKwh == 0`.
  - `no site gives finite zeros`: `withSite: false` → `annualKwh == 0`, `paybackYears == null`, todos los campos `double` finitos.
  - `no panels stays finite`: `panels: 0` → `specificYield.isFinite`, `kwp == 0`.
  - `nice axis`: `niceAxisMax(0) == 1`, `(7) == 10`, `(120) == 200`, `(260) == 500`, `(2400) == 2500`, `(1000) == 1000`.
- [ ] **Step 2:** `flutter test test/domain/dashboard_summary_test.dart 2>&1 | grep -E "(FAIL|Error:|✕)" -A 5 | head -n 30` → falla por archivo inexistente.
- [ ] **Step 3:** Implementar en `lib/domain/dashboard_summary.dart` (sin `package:flutter/widgets`). Guardar `specificYield` como 0 si no es finito.
- [ ] **Step 4:** Misma orden → pasa.
- [ ] **Step 5:** Commit `feat: compute the dashboard figures for Numbers`.

### Task 2: Tema nuevo en `lib/core.dart`

**Files:**
- Modify: `lib/core.dart` (`T`, `T.theme()`, `Ambient`, `Glass`, `Primary`, `Ghost`, `Readout`)
- Test: `test/core_theme_test.dart`

**Interfaces:**
- Produces: mismos nombres y parámetros que hoy. Nuevo token `T.night` (color de la tarjeta oscura) y `T.paper` (blanco de tarjeta). `Glass` gana parámetro opcional `Color? color` (fondo; por defecto `T.paper`).

- [ ] **Step 1: Pruebas que fallan:**
  - `glass has no blur and radius 24`: `find.byType(BackdropFilter)` → `findsNothing` dentro de `Glass(child: Text('x'))`; el `BoxDecoration` tiene `BorderRadius.circular(24)`.
  - `primary is a black pill`: el `BoxDecoration` de `Primary` tiene `color == T.ink`, `gradient == null` y radio ≥ `height / 2`.
  - `readout uses tabular sans figures`: el `TextStyle` de la cifra tiene `fontFamily != T.mono`, `fontWeight == FontWeight.w800` y `fontFeatures` contiene `FontFeature.tabularFigures()`.
- [ ] **Step 2:** Correr → fallan.
- [ ] **Step 3:** Implementar: fondo crema (`T.bg`), manchas ámbar/amarillo en `Ambient`, `Glass` opaco con borde `T.hair` y sombra suave, `Primary` píldora `T.ink`, `Ghost` píldora blanca con borde `T.hair`, `ColorScheme.fromSeed(seedColor: T.sun)`. Colores exactos a criterio, contraste AA del texto.
- [ ] **Step 4:** `flutter test` completo → todo pasa (las pruebas de Captura no deben romperse).
- [ ] **Step 5:** Commit `feat: restyle the app with white cards, black pills and amber accents`.

### Task 3: Gráficas animadas

**Files:**
- Create: `lib/widgets/dashboard_charts.dart`
- Test: `test/widgets/dashboard_charts_test.dart`

**Interfaces:**
- Consumes: `niceAxisMax` (Task 1), tokens de Task 2.
- Produces:
  ```dart
  class CountUp extends StatelessWidget { const CountUp(this.value, {required String Function(double) format, String? unit, double size = 30, Color? color}); }
  class MonthlyBars extends StatelessWidget { const MonthlyBars({required List<double> monthly, double reference = 0}); } // barras ámbar + línea de referencia + iniciales E F M A M J J A S O N D
  class FlowCurve extends StatelessWidget { const FlowCurve({required List<double> cumulative, double? payback}); } // área, línea en cero, punto en payback si no es null
  class CoverageRing extends StatelessWidget { const CoverageRing({required double? coverage}); }
  double ringFill(double? coverage); // clamp(0, 1); null → 0
  ```
  Todas usan `TweenAnimationBuilder` (750 ms, `Curves.easeOutCubic`) y duración cero si `MediaQuery.disableAnimationsOf(context)`.

- [ ] **Step 1: Pruebas que fallan:**
  - `count up shows the final value when animations are off`: `MediaQuery(data: MediaQueryData(disableAnimations: true))` + `CountUp(6120, format: (v) => v.round().toString(), unit: 'kWh/año')`, un solo `pump()` → `find.text('6120')` y `find.text('kWh/año')`.
  - `count up lands on the value`: con animaciones, `pumpAndSettle()` → `find.text('6120')`.
  - `ring text is uncapped, fill is capped`: `CoverageRing(coverage: 1.3)` → `find.text('130 %')`; `ringFill(1.3) == 1`, `ringFill(null) == 0`.
  - `ring without consumption`: `CoverageRing(coverage: null)` → `find.text('sin consumo')`.
  - `month initials`: `MonthlyBars(monthly: List.filled(12, 100.0))` → `find.text('D')` encuentra al menos uno.
- [ ] **Step 2:** Correr → fallan.
- [ ] **Step 3:** Implementar.
- [ ] **Step 4:** Correr → pasan.
- [ ] **Step 5:** Commit `feat: add animated bars, flow curve and coverage ring`.

### Task 4: Números como tablero

**Files:**
- Modify: `lib/screens/numbers.dart` (solo el `build` y textos; `_dcAcCard`, `_stringsCard` y los campos quedan como están)
- Test: `test/numbers_dashboard_test.dart`

**Interfaces:**
- Consumes: `DashboardSummary.of` (Task 1), `CountUp`, `MonthlyBars`, `FlowCurve`, `CoverageRing` (Task 3), `SceneView(archetype:, panels:, interactive: false)` y `Archetype.values[p.archetypeIndex.clamp(...)]` con `panels.clamp(0, archetype.maxPanels)` como en `proposal.dart:202`.

- [ ] **Step 1: Pruebas que fallan** (montan `Store(state, MaterialApp(theme: T.theme(), home: NumbersScreen()))` con `dashboardProject()`, `tester.view.physicalSize` y `devicePixelRatio = 1`):
  - `phone width renders the dashboard`: 360×800, `pumpAndSettle` → `tester.takeException() == null`; `find.text('Números')`; `find.text('kWh/año')`; `find.textContaining('Ahorro a 25 años')`; `find.byType(MonthlyBars)`, `FlowCurve`, `CoverageRing` uno cada uno; `find.textContaining(RegExp(r'\banos?\b'))` → `findsNothing`.
  - `wide layout puts the hero beside the figures`: 1200×900 → sin excepción; el `Offset` superior de la portada y el de la tarjeta de energía tienen la misma `dy` (±1).
  - `loan adds the monthly payment`: con `p.finance.loanTermMonths = 60` → `find.text('Cuota mensual')` dentro de la tarjeta oscura (`find.descendant` de la tarjeta con `T.night`).
- [ ] **Step 2:** Correr → fallan.
- [ ] **Step 3:** Reordenar el `build`: portada (escena + píldoras kWp, kW AC, paneles) | cifras clave (energía con avisos de sombra y panel sin verificar, rendimiento, retorno, anillo) → producción mensual → tarjeta oscura `Glass(color: T.night)` con «Ahorro a N años», `FlowCurve`, inversión, ahorro primer año, VPN, TIR y cuota mensual si hay crédito → etiqueta «Detalle técnico» → tarjetas existentes en su orden actual, sin la tarjeta «retorno». `LayoutBuilder` con corte en 840.
- [ ] **Step 4:** `flutter test` completo → todo pasa.
- [ ] **Step 5:** Commit `feat: turn Numbers into a dashboard`.

### Task 5: Verificación de punta a punta

- [ ] `flutter analyze` → `No issues found!` (o sin errores; avisos previos de `main` se listan aparte).
- [ ] `flutter test 2>&1 | tail -n 3` → `All tests passed!`.
- [ ] `flutter build web --release` y `preview_start {name: "solar-scan-web"}`; recorrer Proyectos → Nuevo → Captura → Diseño → Números → Propuesta → Cuenta; en cada una `read_console_messages {onlyErrors: true}` vacío y `read_page` sin textos rotos. Revisar contraste de colores fijos sobre el fondo nuevo; arreglar solo lo que se vea mal.
- [ ] Repetir Números con `resize_window {preset: "mobile"}`, luego `preset: "desktop"`.
- [ ] Revisión final de la rama con un subagente; escribir la descripción del PR (qué, por qué, cómo probar) en `docs/superpowers/plans/2026-12-18-dashboard-redesign-pr.md` porque no se puede hacer push.
