import 'package:flutter/material.dart';

import '../core.dart';

/// Pestañas de la barra superior.
enum ShellTab {
  home('Inicio', Icons.home_rounded),
  design('Diseño', Icons.architecture_rounded),
  numbers('Números', Icons.bar_chart_rounded),
  proposal('Propuesta', Icons.description_rounded);

  final String label;
  final IconData icon;
  const ShellTab(this.label, this.icon);
}

/// Ancho desde el que todas las pestañas llevan texto.
const _wideNav = 600.0;

/// Barra superior: logo, pestañas tipo píldora y acceso a Cuenta. La activa
/// es negra; en teléfono las inactivas solo muestran ícono.
class PillNav extends StatelessWidget {
  final ShellTab current;
  final ValueChanged<ShellTab> onSelect;
  final VoidCallback? onAccount;

  const PillNav({
    super.key,
    required this.current,
    required this.onSelect,
    this.onAccount,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideNav;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(children: [
        _Logo(wide: wide),
        const SizedBox(width: 8),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: T.paper,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: T.edge),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final t in ShellTab.values)
                  _Tab(
                    key: Key('tab-${t.name}'),
                    tab: t,
                    active: t == current,
                    showLabel: wide || t == current,
                    onTap: () => onSelect(t),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Cuenta',
          excludeSemantics: true,
          onTap: onAccount,
          child: GestureDetector(
            key: const Key('nav-account'),
            onTap: onAccount,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                  gradient: T.gradient, shape: BoxShape.circle),
              child: const Text('C',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Tab extends StatelessWidget {
  final ShellTab tab;
  final bool active;
  final bool showLabel;
  final VoidCallback onTap;

  const _Tab({
    super.key,
    required this.tab,
    required this.active,
    required this.showLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : T.ink70;
    final pill = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: showLabel ? 14 : 11),
        decoration: BoxDecoration(
          color: active ? T.ink : T.paper,
          borderRadius: BorderRadius.circular(99),
        ),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(tab.icon, size: 18, color: fg),
            if (showLabel) ...[
              const SizedBox(width: 6),
              Text(tab.label,
                  style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.2)),
            ],
          ]),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      excludeSemantics: true,
      onTap: onTap,
      child: showLabel ? pill : Tooltip(message: tab.label, child: pill),
    );
  }
}

class _Logo extends StatelessWidget {
  final bool wide;
  const _Logo({required this.wide});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration:
                const BoxDecoration(color: T.ink, shape: BoxShape.circle),
            child: const Icon(Icons.wb_sunny_rounded, size: 18, color: T.sun),
          ),
          if (wide) ...[
            const SizedBox(width: 8),
            const Text('SolarScan',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4)),
          ],
        ],
      );
}
