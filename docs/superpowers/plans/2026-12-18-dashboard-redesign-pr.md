# feat: restyle the app and turn Numbers into a dashboard

## Qué

- Tema nuevo para toda la app, con los mismos nombres en `lib/core.dart`: fondo crema, tarjetas blancas opacas de radio 24 y sin `BackdropFilter`, botón principal negro tipo píldora, acento ámbar y cifras en negrita con dígitos tabulares.
- Números como tablero:
  - portada con la escena 3D y píldoras de kWp, kW AC y paneles;
  - cuatro cifras clave que suben al entrar (energía, rendimiento, retorno y anillo de cobertura);
  - barras de producción mensual;
  - tarjeta oscura «Ahorro a N años» con la curva de flujo acumulado.
  
  Debajo, el detalle técnico sin cambios. Desde 840 px se arma en dos columnas.
- `DashboardSummary` en `lib/domain/` calcula las cifras a partir de `Production`, `Finance`, `SystemQuote` y `LoanQuote`. No muestra datos simulados.
- Gráficas propias (`lib/widgets/dashboard_charts.dart`), sin dependencias nuevas. Respetan `disableAnimations`.
- Tildes corregidas en Números: «Números», «kWh/año», «años», «crédito», «Inversión».

## Por qué

Ramiro quiere el estilo del reel «Solaris» de @buildindex.dev: tarjetas blancas, cifras grandes, acento ámbar y gráficas. Diseño: `docs/superpowers/specs/2026-12-18-dashboard-redesign-design.md`.

## Cómo probar

```bash
export PATH=$HOME/flutter/bin:$PATH
flutter analyze   # sin errores; los avisos ya estaban en main
flutter test      # 136 en verde
flutter build web --release
```

Después, abrir Proyectos → Captura → Diseño → Números → Propuesta → Cuenta, a 360 px y en escritorio.

## Notas

- El retorno se muestra «—» si no hay inversión o no hay producción. `Finance` devolvía 1 año con un flujo todo en cero.
- `T.edge` pasa de blanco al 92 % a una línea fina oscura, porque sobre tarjetas blancas no se veía.
- Puede chocar con `feat/grid-aware-inverter` en el `build` de `numbers.dart`. La tarjeta DC/AC y el selector de inversor no se reescribieron.
- Pendientes menores: Números calcula producción y finanzas dos veces por cada `build`; las animaciones se repiten al volver de un scroll largo; los botones e inputs de Material no tienen tema de radio.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
