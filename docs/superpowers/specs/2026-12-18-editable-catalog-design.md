# Catálogo editable e inversores para la red colombiana — diseño

Fecha: 2026-12-18. Rama base: `main` (7df644a).

## Intención

El instalador en campo necesita dos cosas que hoy no tiene:

1. Que la propuesta lleve un inversor que se pueda conectar a la red del
   cliente. Hoy la app elige sola entre 6 inversores por kWp
   (`Inverter.selectForKwp`, umbral AC ≥ 0,95 × kWp). Por encima de ~8 kW
   elige Huawei o SolarEdge de 220/380–230/400 V, que no sirven en las redes
   de baja tensión colombianas (120 V, 120/240 V, 208/120 V). El instalador
   no puede cambiarlo: ninguna pantalla escribe `system.inverterId`.
2. Cotizar con sus propios equipos (los que compra a su distribuidor), no
   solo con los del catálogo base.

Los equipos propios viven solo en el dispositivo (decisión del usuario):
sin cuenta, sin sincronización entre teléfonos.

## Metas

- El proyecto declara la red del cliente; la app propone solo inversores
  compatibles con ella y avisa cuando ninguno sirve.
- El instalador puede fijar el inversor a mano entre los compatibles.
- El catálogo base incluye inversores para 120/240 V y 208/120 V con datos
  de ficha oficial (enlace y fecha).
- Pantalla «Mis equipos»: agregar, editar y borrar paneles e inversores
  propios, con la validación R4 en vivo.
- Borrar o editar un equipo propio no cambia en silencio un proyecto ya
  cotizado.

## No metas

- Sincronizar equipos entre teléfonos o con Supabase.
- Precio por equipo (el costo sigue siendo `costPerWp`).
- Baterías propias.
- Editar el catálogo base desde la app.
- Llenar la «tensión de red» del unifilar con la red del cliente (sigue «por
  confirmar»; es otro paso).

## Anti-metas (fallaría aunque funcione)

- Que un proyecto con red definida muestre un inversor incompatible sin un
  aviso visible en Números y en Propuesta.
- Datos de ficha inventados: lo que no tenga fuente queda «sin verificar» o
  no entra (regla del proyecto).
- Que un proyecto guardado antes de este cambio no abra o cambie de
  inversor.

## Enfoques considerados

**Compatibilidad de red**

- **A — elegido.** Campo estructurado `gridTypes` en cada inversor: la
  lista de redes colombianas a las que se puede conectar según su ficha.
  Explícito, se compara contra la ficha y el instalador lo marca con
  casillas en su formulario.
- B — deducir la red del texto `outputVoltage` («380/400 V»). Sin cambio de
  catálogo, pero se rompe con lo que escriba el usuario («220V»,
  «208-240»). Descartado.

**Almacenamiento de equipos propios**

- **Una tabla drift nueva — elegido.** La app ya guarda proyectos con drift
  en Android y web; la migración v1→v2 se prueba. Mismo formato JSON que
  `assets/data/catalog.json`.
- Archivo JSON o `shared_preferences`: segundo mecanismo de persistencia
  sin ganancia. Descartado.

## Entrega: tres ramas, tres PR, en este orden

### PR 1 — `feat/grid-aware-inverter`: red del cliente y elección del inversor

**Red del cliente.** Enum `GridType` en `lib/domain/grid.dart`:

| Valor | Etiqueta |
|---|---|
| `mono120` | Monofásica 120 V |
| `split120_240` | Bifásica 120/240 V |
| `tri208_120` | Trifásica 208/120 V |
| `tri220_127` | Trifásica 220/127 V |

La lista vive en un solo lugar para poder ampliarla. `tri220_127` lo
confirmó el usuario al aprobar el diseño (2026-12-18).

- `Project.gridType: GridType?`. Null = «sin definir»; los proyectos viejos
  decodifican null. Se guarda en `project_codec` y se copia a las variantes.
- Se elige en Números, en la tarjeta del inversor (ver abajo), con un
  selector. Sin definir, la app se comporta como hoy y muestra «Falta la red
  del cliente».
- El PDF muestra «Red: Bifásica 120/240 V» en el resumen técnico, o «Red:
  sin definir».

**Compatibilidad del inversor.** `Inverter.gridTypes: List<GridType>?`.

- `null` = sin confirmar (la ficha no se revisó).
- `[]` = revisado y no sirve en ninguna red colombiana de la tabla.
- Los 6 inversores actuales se llenan en `catalog.json` leyendo el rango de
  tensión AC de su ficha (enlace ya presente). Un monofásico conectado entre
  dos fases es compatible con una red si su rango de operación AC cubre la
  tensión entre fases de esa red (240 V en 120/240; 208 V en 208/120; 220 V
  en 220/127) y con `mono120` solo si cubre 120 V. Los trifásicos 380/400 V
  quedan `[]`. Si el rango de una ficha no se puede confirmar, queda `null`.
  El ejemplo de pantalla de abajo es ilustrativo: qué inversor sale depende
  de lo que digan las fichas. Mientras no llegue el PR 2, es esperable que
  muchos proyectos con red definida muestren avisos.
- Las pruebas del dominio usan inversores de prueba propios, no el catálogo
  real.

**Elección.** Función pura `chooseInverter(catalog, kwp, grid, pinnedId,
snapshot)` en `lib/domain/inverter_choice.dart`, que devuelve
`InverterChoice { Inverter inverter; bool pinned; List<String> warnings }`:

1. Si hay inversor fijado, **manda la copia guardada en el proyecto**
   (igual que el panel): editar o corregir el equipo en el catálogo no
   cambia un proyecto cotizado. Volver a elegirlo en el selector refresca la
   copia. Sin copia (dato viejo) se busca por id en el catálogo; si tampoco
   está, se vuelve a automático con el aviso «El inversor elegido ya no está
   en el catálogo».
2. Automático: candidatos = inversores **del catálogo base** con
   `grid ∈ gridTypes`; si el proyecto no tiene red, todos los base (como
   hoy). Los equipos propios (PR 3) solo se usan fijados a mano: un dato sin
   verificar nunca entra solo en una cotización. Entre candidatos, el menor
   con AC ≥ 0,95 × kWp; si ninguno alcanza, el de mayor AC (no el último de
   la lista, que cambia al agregar equipos).
3. Si no hay ningún candidato compatible: se elige entre los inversores
   base «sin confirmar» (`gridTypes == null`), que podrían servir; nunca uno
   revisado que no sirve (`[]`), salvo que el catálogo base no tenga otros.
   Se agrega el aviso «Ningún inversor del catálogo sirve para red
   <etiqueta>». Siempre hay un inversor, para no romper BOM, strings y
   unifilar.
4. Un inversor con `gridTypes == null` nunca entra en automático cuando hay
   red definida; a mano se puede elegir, con el aviso «Red del inversor sin
   confirmar».
5. Un inversor fijado a mano que no es compatible con la red definida lleva
   el aviso «<inversor> no sirve para red <etiqueta>».

`SystemQuote.resolveInverter(p)` pasa a delegar en `chooseInverter` y sigue
devolviendo `Inverter`, así que BOM, `dc_ac`, `stringing`, `single_line` y
PDF no cambian de firma. Los avisos se leen con
`SystemQuote.inverterChoice(p)`.

**Fijar a mano.** En Números, la tarjeta del inversor (donde hoy está el
texto «El inversor es el menor del catálogo…») muestra:

```
Red del cliente   [Bifásica 120/240 V ▾]
Inversor          [Automático: Fronius Primo 5.0 ▾]
                   Automático (recomendado)
                   Fronius Primo 5.0 · 5 kW
                   …solo compatibles con la red; los «sin confirmar» al final, marcados
⚠ <avisos de InverterChoice>
```

Elegir un inversor guarda `system.inverterId` y una copia completa
(`system.inverterSnapshot`, mismo JSON que `catalog.json`). Elegir
«Automático» borra ambos. Las variantes Básico/Estándar/Premium heredan el
fijado (como hoy heredan `inverterId`); en automático cada variante elige
según su propio kWp.

**Codec.** `catalog_codec.dart` expone `inverterFromJson` / `inverterToJson`
(hoy solo hay lectura privada), con `gridTypes`. Se reutiliza para la copia
del proyecto y para los equipos propios del PR 3.

**Avisos visibles.** En Números (tarjeta del inversor) y en Propuesta
(encima de los botones, en `T.clay`). Bloquear el envío cuando ningún
inversor sirve queda para cuando `fix/require-tariff-and-cost`
(`ProposalReadiness`) esté en `main`; entonces se agrega una línea a
`missing`.

### PR 2 — `feat/colombian-grid-inverters`: inversores base para 120/240 V y 208/120 V

- Agregar a `assets/data/catalog.json` inversores conectados a red con
  ficha oficial que declare 208 V y/o 240 V AC (versiones para mercado
  americano, que son las que se consiguen para estas redes).
- Criterio: marcas con distribución en Colombia; cubrir de ~3 a ~10 kW
  monofásico 240/208 V y al menos un trifásico 208 V por encima de 10 kW.
- Mantener el orden del archivo no importa: el automático elige por AC.
- Cada uno con `datasheetUrl`, `verifiedOn` (fecha de consulta),
  `gridTypes` y todos los campos que usa `stringing` (Vdc máx., rango MPPT,
  corriente de entrada, MPPT × entradas). Si un campo no está en la ficha,
  queda null y el inversor «sin verificar»; no se estima.
- La lista concreta de modelos sale de la investigación de ese PR y se
  lista en su descripción.
- Prueba: el catálogo carga, cada nuevo inversor pasa las reglas de
  coherencia, y un proyecto de 7 kWp en red 120/240 V y uno de 15 kWp en
  208/120 V reciben un inversor compatible sin avisos.

### PR 3 — `feat/my-equipment`: «Mis equipos»

**Almacenamiento.** Tabla drift `CustomEquipment` (`id` texto PK, `kind`
'panel' | 'inverter', `payload` JSON, `updatedAtMs`). `schemaVersion` 1→2
con `createTable` en `onUpgrade`. Ids con prefijo `custom-`.

**Carga.** Al arrancar, después de `applyCatalogJson`, se leen los equipos
propios y se suman: `PanelCatalog.loaded = base + propios`,
`Inverter.loaded = base + propios`. Al guardar o borrar en la pantalla se
recalcula igual. Los propios llevan `verification = 'sin verificar'`
siempre (el texto lo escribió el instalador).

**Pantalla.** Icono «Mis equipos» en la barra de la lista de proyectos.
Dos pestañas: Paneles e Inversores.

- Base: solo lectura, con su estado (verificado / sin verificar) y una
  acción «Duplicar como propio» para partir de un equipo existente.
- Propios: editar y borrar (con confirmación).
- «Agregar» abre el formulario.

**Formulario de panel.** Marca, modelo, Pmax, Voc, Isc, Vmp, Imp,
eficiencia, ancho, alto, coeficientes de temperatura, NOCT, enlace a ficha.
La coherencia R4 (`PanelCoherence`: eficiencia contra
Pmax / (ancho × alto × 1000) dentro de 0,5 puntos; Vmp × Imp contra Pmax
dentro de 1 %) se muestra en vivo. **Guardar se bloquea si falla**: un panel
incoherente produce kWh falsos.

**Formulario de inversor.** Marca, modelo, kW AC, kW AC máx., Vdc máx.,
MPPT mín./máx., tensión de arranque, corriente de entrada, número de MPPT y
entradas por MPPT, eficiencia, fases y casillas de red (`gridTypes`).
Validación: MPPT mín. < MPPT máx. ≤ Vdc máx.; kW AC máx. ≥ kW AC;
eficiencia entre 0,80 y 1,00. Guardar se bloquea si falla. Sin casillas
marcadas, el inversor queda con `gridTypes == null` (sin confirmar).

**Robustez.**
- Los proyectos ya guardan una copia del panel; el inversor fijado tiene su
  copia desde el PR 1. Borrar un equipo propio no rompe proyectos.
- `design.dart`: el selector de panel agrega `p.module` a la lista cuando no
  está en el catálogo (hoy pondría un `value` que no está en `items` y
  Flutter falla la aserción).

## Pruebas (TDD, rojo antes de verde)

- PR 1: `test/domain/inverter_choice_test.dart` (compatibles, ninguno,
  fijado, fijado borrado con y sin copia, `null` vs `[]`); codec del
  proyecto con `gridType` y copia (y proyecto viejo sin ellos); widget test
  de Números que monta la pantalla y comprueba el aviso y que elegir un
  inversor lo fija.
- PR 2: prueba de carga del catálogo real y de los dos proyectos tipo.
- PR 3: migración v1→v2 con una base en memoria que ya tenía proyectos;
  repositorio de equipos propios; widget test del formulario (guardar
  deshabilitado con datos incoherentes, habilitado con datos de una ficha
  real); widget test de Diseño con un panel que ya no está en el catálogo.
- Antes de cada PR: `flutter analyze` y `flutter test`; abrir en el navegador
  las pantallas tocadas.

## Decisiones tomadas al revisar el diseño

- **Proyectos sin red y en automático** siguen el catálogo vigente, como
  hoy: si el PR 2 agrega un inversor que encaja mejor, el automático puede
  cambiar. Lo que no cambia en silencio es un inversor fijado (manda su
  copia). El PR 2 lleva una prueba que deja escrito qué pasa con un
  proyecto de 7 kWp sin red.
- **Inversor fijado sub o sobredimensionado** (por ejemplo, el mismo
  inversor heredado por Premium): no lo avisa `InverterChoice`; ya lo avisa
  la relación DC/AC de `dc_ac`.
- **Ramas apiladas:** el PR 2 sale de la rama del PR 1 y el PR 3 de la del
  PR 2, porque nada se puede fusionar en `main` desde esta cuenta (solo
  lectura). Cada PR se revisa por separado en orden.
- **Fichas:** se consultan en línea; un modelo cuya ficha no se pueda leer
  no entra al catálogo base del PR 2. Si quedan menos modelos, la
  descripción del PR lo dice y la prueba de «sin avisos» usa los que sí
  entraron.

## Decisiones que deja este diseño al constructor

- Nombres exactos de clases, archivos y textos menores.
- Orden de los campos en los formularios.
- Cómo se ve la marca «sin confirmar» en el selector.
