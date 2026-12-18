# Red del cliente y elección del inversor (PR 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** El proyecto declara la red del cliente; la app propone solo inversores base compatibles, deja fijar uno a mano (con copia en el proyecto) y avisa cuando ninguno sirve.

**Architecture:** `GridType` y la elección (`chooseInverter`) son dominio puro en `lib/domain/`. `SystemQuote.resolveInverter` delega en la elección y sigue devolviendo `Inverter`, así BOM, strings, unifilar y PDF no cambian de firma. Números y Propuesta solo leen `SystemQuote.inverterChoice`.

**Tech Stack:** Flutter 3.50.3 (`export PATH=$HOME/flutter/bin:$PATH`), Dart, flutter_test, paquete `pdf`.

**Spec:** `docs/superpowers/specs/2026-12-18-editable-catalog-design.md` (sección PR 1 y «Decisiones tomadas al revisar el diseño»).

## Global Constraints

- Rama `feat/grid-aware-inverter` desde `main` (7df644a). Conventional Commits; cada commit termina con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Lógica en `lib/domain/` sin widgets; pruebas de dominio en `test/domain/`.
- TDD: cada prueba se ve fallar (por comportamiento, no solo por compilar) antes del código.
- Redes: `mono120` «Monofásica 120 V», `split120_240` «Bifásica 120/240 V», `tri208_120` «Trifásica 208/120 V», `tri220_127` «Trifásica 220/127 V».
- `gridTypes == null` = sin confirmar; `[]` = revisado, no sirve en ninguna.
- Ids con prefijo `custom-` son equipos propios: nunca entran en automático.
- Umbral automático: AC ≥ 0,95 × kWp; si ninguno alcanza, el de mayor AC.
- No inventar datos de ficha: un rango AC que no se lea en la ficha deja `gridTypes` en null.
- Proyectos viejos (sin `gridType`, sin `inverterSnapshot`) abren igual.
- Antes de terminar: `flutter analyze` sin errores, `flutter test` en verde, abrir Números y Propuesta en el navegador y revisar el log.

## Review Focus

1. Proyecto guardado antes del cambio (JSON sin `gridType` ni `inverterSnapshot`) → abre, red «sin definir», mismo inversor que hoy. Prueba en Task 2.
2. Inversor fijado que luego se corrige en el catálogo (mismo id, otros datos) → el proyecto sigue con la copia. Prueba en Task 3.
3. Variante Premium que hereda un inversor fijado → hereda también la copia. Prueba en Task 2.
4. Proyecto con 0 paneles (kWp 0) y red definida → no lanza excepción; elige el menor compatible. Prueba en Task 3.
5. Volver a «Automático» después de fijar → se borran id y copia. Prueba en Task 3.

---

### Task 1: `GridType` y `Inverter.gridTypes` en el codec del catálogo

**Files:**
- Create: `lib/domain/grid.dart`
- Modify: `lib/catalog/equipment.dart`, `lib/catalog/catalog_codec.dart`
- Test: `test/domain/grid_test.dart`

**Interfaces:**
- Produces:
  - `enum GridType { mono120, split120_240, tri208_120, tri220_127 }` with `String get label` (textos de Global Constraints) and `static GridType? fromName(String? name)` (null for unknown/null).
  - `Inverter.gridTypes: List<GridType>?` (constructor param, default null); `bool get isCustom => id.startsWith('custom-')`.
  - `Inverter inverterFromJson(Map<String, dynamic>)` and `Map<String, dynamic> inverterToJson(Inverter)` public in `catalog_codec.dart`. JSON key `gridTypes`: list of enum names; absent → null; `[]` → `[]`. `_inverter` is replaced by `inverterFromJson`.

- [ ] **Step 1: Write the failing tests** in `test/domain/grid_test.dart`:
  - `labels`: `GridType.split120_240.label == 'Bifásica 120/240 V'`, `GridType.tri220_127.label == 'Trifásica 220/127 V'`.
  - `fromName`: `fromName('tri208_120') == GridType.tri208_120`, `fromName('x') == null`, `fromName(null) == null`.
  - `inverter json round trip keeps gridTypes`: an `Inverter` with every field set and `gridTypes: [GridType.split120_240, GridType.tri208_120]` → `inverterFromJson(inverterToJson(inv))` has equal fields (compare each field, including `gridTypes`).
  - `missing gridTypes is null, empty stays empty`: `inverterFromJson({'id':'a','brand':'b','model':'m','acKw':5})!.gridTypes == null`; with `'gridTypes': []` → `isEmpty` and not null.
  - `isCustom`: id `custom-1` → true; `fronius5` → false.
- [ ] **Step 2: Run** `flutter test test/domain/grid_test.dart 2>&1 | tail -n 15` → FAIL (missing symbols; then add empty stubs returning null/`{}` so it fails on assertions).
- [ ] **Step 3: Implement** the Interfaces above. `inverterToJson` omits null fields.
- [ ] **Step 4: Run** the test → PASS; `flutter test 2>&1 | tail -n 3` → all green.
- [ ] **Step 5: Commit** `feat: describe which Colombian grids each inverter fits`.

### Task 2: Red del cliente y copia del inversor en el proyecto

**Files:**
- Modify: `lib/models.dart` (`Project`, `SystemConfiguration`), `lib/data/project_codec.dart`, `lib/domain/proposal_variant.dart`
- Test: `test/data/project_grid_codec_test.dart`

**Interfaces:**
- Consumes: `GridType`, `inverterFromJson`, `inverterToJson` (Task 1).
- Produces: `Project.gridType: GridType?` (constructor param, default null); `SystemConfiguration.inverterSnapshot: Inverter?` (default null). JSON: project key `gridType` (enum name), system key `inverterSnapshot` (map from `inverterToJson`), both omitted when null.

- [ ] **Step 1: Write the failing tests:**
  - `round trip keeps grid and snapshot`: project with `gridType: GridType.tri208_120`, `system.inverterId: 'x'`, `system.inverterSnapshot: Inverter(id:'x', brand:'B', model:'M', acKw: 7.6, gridTypes:[GridType.split120_240])` → decode(encode) keeps `gridType`, snapshot `acKw == 7.6` and its `gridTypes`. Use the same encode/decode entry points `test/data/project_store_test.dart` uses.
  - `legacy json without grid opens`: decode a project map with no `gridType` and a system without `inverterSnapshot` → `gridType == null`, `inverterSnapshot == null`.
  - `variant inherits grid and snapshot` (Review Focus 3): base with grid + snapshot → the project built for a variant (same function `proposal_variant.dart` uses today) has the same `gridType` and `inverterSnapshot!.id`.
- [ ] **Step 2: Run** `flutter test test/data/project_grid_codec_test.dart 2>&1 | tail -n 15` → FAIL on assertions.
- [ ] **Step 3: Implement** fields, codec keys and the copy in `proposal_variant.dart` (next to `inverterId: base.system.inverterId`, and `gridType: base.gridType` on the project).
- [ ] **Step 4: Run** the test → PASS; full suite green.
- [ ] **Step 5: Commit** `feat: store the customer's grid and a copy of the pinned inverter`.

### Task 3: `chooseInverter` y `SystemQuote` que delega

**Files:**
- Create: `lib/domain/inverter_choice.dart`
- Modify: `lib/domain/system_quote.dart`, `lib/catalog/equipment.dart` (`selectForKwp` delega)
- Test: `test/domain/inverter_choice_test.dart`

**Interfaces:**
- Consumes: Tasks 1–2.
- Produces:
  - `class InverterChoice { final Inverter inverter; final bool pinned; final List<String> warnings; }`
  - `InverterChoice chooseInverter({required List<Inverter> catalog, required double kwp, GridType? grid, String? pinnedId, Inverter? snapshot})`
  - `void pinInverter(Project p, Inverter? inverter)`: null → borra `inverterId` e `inverterSnapshot`; si no, guarda `inverter.id` e `inverter` como copia.
  - `SystemQuote.inverterChoice(Project p) => chooseInverter(catalog: Inverter.catalog, kwp: p.kwp, grid: p.gridType, pinnedId: p.system.inverterId, snapshot: p.system.inverterSnapshot)`; `resolveInverter(p) => inverterChoice(p).inverter`.
  - `Inverter.selectForKwp(kwp) => chooseInverter(catalog: catalog, kwp: kwp).inverter`.

Rules (copy exact, warnings in this order):

1. `pinnedId != null`: inverter = `snapshot` if its id == pinnedId; else catalog by id; else go to automatic and add `'El inversor elegido ya no está en el catálogo.'`. When pinned and `grid != null`: `gridTypes == null` → `'Red del inversor sin confirmar.'`; `!gridTypes.contains(grid)` → `'${inv.name} no sirve para red ${grid.label}.'`.
2. Automatic: base = catalog without `isCustom`. `grid == null` → candidates = base and warning `'Falta la red del cliente.'`. Else candidates = base where `gridTypes?.contains(grid) == true`; if empty → choose over all base and warning `'Ningún inversor del catálogo sirve para red ${grid.label}.'`. Pick the smallest `acKw >= 0.95 * kwp`; none → largest `acKw`.

- [ ] **Step 1: Write the failing tests** with a fixture catalog (no real catalog): `a5` 5 kW [split, tri208], `a8` 8.2 kW [split], `t10` 10 kW `[]`, `u6` 6 kW null, `custom-9` 9 kW [split].
  - `no grid behaves like today`: kwp 7 → `a8`, warnings `['Falta la red del cliente.']`.
  - `grid filters`: kwp 9, split → `a8` (largest compatible, `custom-9` and `t10` excluded), no warnings.
  - `kwp zero` (Review Focus 4): kwp 0, tri208 → `a5`, no exception.
  - `none compatible`: grid `mono120`, kwp 9 → `t10` and warning `'Ningún inversor del catálogo sirve para red Monofásica 120 V.'`.
  - `unconfirmed never auto`: grid tri208, kwp 5.8 → `a5` (not `u6`).
  - `pinned snapshot wins` (Review Focus 2): catalog `a8` with acKw 8.2, snapshot id `a8` acKw 7.0 → `inverter.acKw == 7.0`, `pinned == true`.
  - `pinned missing without snapshot`: pinnedId `gone` → automatic result + warning `'El inversor elegido ya no está en el catálogo.'`.
  - `pinned incompatible`: pinned `t10`, grid split → warning `'Huawei … no sirve para red Bifásica 120/240 V.'` (use the fixture's `name`).
  - `pinned unconfirmed`: pinned `u6`, grid split → `'Red del inversor sin confirmar.'`.
  - `pinned custom allowed`: pinned `custom-9`, grid split → `custom-9`, no warnings.
  - `pinInverter back to automatic` (Review Focus 5): pin `a8` then `pinInverter(p, null)` → `inverterId == null && inverterSnapshot == null`.
- [ ] **Step 2: Run** `flutter test test/domain/inverter_choice_test.dart 2>&1 | tail -n 15` → FAIL on assertions (stub returns `catalog.first`).
- [ ] **Step 3: Implement** the rules; switch `SystemQuote.resolveInverter` and `selectForKwp`.
- [ ] **Step 4: Run** the test → PASS; full suite green (`system_quote_test`, `stringing_test`, `single_line_test` unchanged).
- [ ] **Step 5: Commit** `feat: pick inverters that fit the customer's grid`.

### Task 4: `gridTypes` de los 6 inversores del catálogo, desde su ficha

**Files:**
- Modify: `assets/data/catalog.json`
- Test: `test/domain/catalog_grid_test.dart`

**Interfaces:**
- Consumes: `inverterFromJson` (Task 1).

- [ ] **Step 1: Read each datasheet** (URLs already in `catalog.json`; use the web-fetch agent, one call per URL, short answer): AC operating voltage range and connection (single-phase L-N or L-L / three-phase). Rule from the spec: a single-phase inverter fits a grid if its range covers that grid's line-to-line voltage (240 / 208 / 220 V) and fits `mono120` only if it covers 120 V. Three-phase 380/400 V → `[]`. Range not readable → leave null and note it.
- [ ] **Step 2: Write the failing test** `catalog gridTypes come from datasheets`: load the real `assets/data/catalog.json` with `applyCatalogJson`; assert `huawei10`, `huawei15`, `solaredge12`, `solaredge20` have `gridTypes` equal to `[]` (or null if the sheet could not be read), and the two Fronius have exactly the lists found in Step 1.
- [ ] **Step 3: Run** → FAIL (key missing).
- [ ] **Step 4: Edit** `catalog.json` adding `gridTypes` (and keep `verifiedOn` as is; if a datasheet was re-read, update `verifiedOn` to `2026-12-18`).
- [ ] **Step 5: Run** → PASS; full suite green.
- [ ] **Step 6: Commit** `feat: mark which grids the catalog inverters fit, from their datasheets`.

### Task 5: Números: red del cliente, inversor y avisos

**Files:**
- Modify: `lib/screens/numbers.dart` (`_dcAcCard` and its caller)
- Test: `test/numbers_inverter_test.dart`

**Interfaces:**
- Consumes: `GridType`, `SystemQuote.inverterChoice`, `pinInverter`.

UI in the DC/AC card, replacing the text «El inversor es el menor del catalogo…» (keep the DC/AC range sentence):
- `DropdownButton<GridType?>` with key `Key('gridType')`: items «Sin definir» (null) + the 4 labels. On change: `p.gridType = v; state.touch()`.
- `DropdownButton<String>` with key `Key('inverterPick')`: first item `'auto'` labeled `'Automático: ${choice.inverter.name}'` when not pinned; then compatible base inverters (`gridTypes?.contains(grid)`, or all base when grid is null), then custom ones, then ones with `gridTypes == null` labeled `'${name} · red sin confirmar'`. Incompatible inverters are not listed. If the pinned id is not among the items, add the pinned inverter itself (avoids the `value` not in `items` assertion). On change: `pinInverter(p, v == 'auto' ? null : inverter)`; `state.touch()`.
- Each warning in `choice.warnings` as a `Text` in `T.clay`.

- [ ] **Step 1: Write the failing widget test**, mounting the screen the way the app does (`Store(state: AppState()..create(project), child: MaterialApp(theme: T.theme(), home: const NumbersScreen()))`, view 1400×4000) with the fixture catalog from Task 3 assigned to `Inverter.loaded` (restore in `tearDown`):
  - `shows missing grid`: project without grid → finds `'Falta la red del cliente.'`.
  - `no fit warning`: `gridType = GridType.mono120` → finds the `'Ningún inversor…Monofásica 120 V.'` text.
  - `picking pins`: open `Key('inverterPick')`, tap `a5`'s item → `project.system.inverterId == 'a5'` and `inverterSnapshot!.id == 'a5'`.
- [ ] **Step 2: Run** `flutter test test/numbers_inverter_test.dart 2>&1 | tail -n 20` → FAIL (texts/keys missing).
- [ ] **Step 3: Implement** the UI.
- [ ] **Step 4: Run** → PASS; full suite green.
- [ ] **Step 5: Commit** `feat: choose the customer's grid and the inverter in Numbers`.

### Task 6: Propuesta y PDF muestran red y avisos

**Files:**
- Modify: `lib/screens/proposal.dart`, `lib/proposal_pdf.dart`
- Test: `test/proposal_grid_test.dart`

**Interfaces:**
- Consumes: `SystemQuote.inverterChoice`, `GridType.label`.

- Proposal screen: above the button row, each `inverterChoice(quoted).warnings` line in `T.clay`.
- PDF «Resumen tecnico»: a row `('Red', p.gridType?.label ?? 'sin definir')` right before «Inversor propuesto».

- [ ] **Step 1: Write the failing tests:**
  - `proposal screen shows grid warning`: mount `ProposalScreen` like Task 5 with grid `mono120` and the fixture catalog → finds `'Ningún inversor del catálogo sirve para red Monofásica 120 V.'`.
  - `pdf shows grid`: build the PDF bytes the way `test/loan_pdf_test.dart` does, with grid `split120_240`, decode as Latin-1 and assert it contains `'(Bifásica 120/240 V)'` (adjust to how the existing tests match text).
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** → PASS; full suite green; `flutter analyze 2>&1 | grep -E "error|warning" | head` empty.
- [ ] **Step 5: Commit** `feat: show the customer's grid and inverter warnings in the proposal`.

### Task 7: Verificación en la app y revisión

- [ ] Build web (`flutter build web` with the same flags as before) and open Números and Propuesta in the browser; change grid and inverter; check console and server log for `⨯`/`Error`.
- [ ] One review subagent over the whole branch diff (`git diff main...HEAD`), short report.
- [ ] Handoff ≤ 10 lines.
