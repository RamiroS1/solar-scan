import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../account_scope.dart';
import '../core.dart';
import '../domain/home_board.dart';
import '../models.dart';
import '../painters.dart';
import '../widgets/pill_nav.dart';
import 'account.dart';
import 'capture.dart';
import 'design.dart';
import 'home.dart';
import 'numbers.dart';
import 'proposal.dart';
import 'shell_scope.dart';

export '../widgets/pill_nav.dart' show ShellTab;
export 'shell_scope.dart';

/// Pantalla base: barra de píldoras arriba y una pila de pantallas por
/// pestaña, que se construye la primera vez que se visita.
class HomeShell extends StatefulWidget {
  final ShellTab initial;
  const HomeShell({super.key, this.initial = ShellTab.home});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> implements ShellController {
  late ShellTab _current = widget.initial;
  late final Set<ShellTab> _visited = {widget.initial};
  final _keys = {
    for (final t in ShellTab.values) t: GlobalKey<NavigatorState>()
  };
  AppState? _state;
  String? _lastProjectId;

  @override
  ShellTab get current => _current;

  @override
  void go(ShellTab tab) => setState(() {
        _current = tab;
        _visited.add(tab);
      });

  @override
  NavigatorState navigatorFor(ShellTab tab) => _keys[tab]!.currentState!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = Store.of(context);
    if (identical(state, _state)) return;
    _state?.removeListener(_onState);
    _state = state..addListener(_onState);
    _lastProjectId = state.current?.id;
    if (state.current == null) {
      final first = HomeBoard.resolve(state.projects, null).project;
      if (first != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _state?.current == null) _state?.select(first);
        });
      }
    }
  }

  /// Al cambiar de proyecto, las pestañas del proyecto vuelven a su raíz.
  void _onState() {
    final id = _state?.current?.id;
    if (id == _lastProjectId) return;
    _lastProjectId = id;
    for (final t in [ShellTab.design, ShellTab.numbers, ShellTab.proposal]) {
      _keys[t]!.currentState?.popUntil((r) => r.isFirst);
    }
  }

  @override
  void dispose() {
    _state?.removeListener(_onState);
    super.dispose();
  }

  void _back() {
    final nav = _keys[_current]!.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_current != ShellTab.home) {
      go(ShellTab.home);
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = AccountScope.maybeOf(context) != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: ShellScope(
        controller: this,
        current: _current,
        child: Scaffold(
          backgroundColor: T.bg,
          body: Column(children: [
            SafeArea(
              bottom: false,
              child: PillNav(
                current: _current,
                onSelect: go,
                onAccount: accounts
                    ? () => Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                            builder: (_) => const AccountScreen()))
                    : null,
              ),
            ),
            // Contenedor propio: la barrera de las rutas de cada pestaña
            // bloquea la semántica pintada antes y escondería la barra.
            Expanded(
              child: Semantics(
                container: true,
                child: IndexedStack(
                index: _current.index,
                children: [
                  for (final t in ShellTab.values)
                    _visited.contains(t)
                        ? Navigator(
                            key: _keys[t],
                            onGenerateRoute: (_) =>
                                MaterialPageRoute(builder: (_) => _TabRoot(t)),
                          )
                        : const SizedBox.shrink(),
                ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Raíz de cada pestaña; se rehace cuando cambia el proyecto.
class _TabRoot extends StatelessWidget {
  final ShellTab tab;
  const _TabRoot(this.tab);

  @override
  Widget build(BuildContext context) {
    final shell = ShellScope.maybeOf(context)!;
    if (tab == ShellTab.home) {
      return HomeScreen(onMeasure: () => shell.go(ShellTab.design));
    }
    final p = Store.of(context).current;
    if (p == null) return NoProjectView(onHome: () => shell.go(ShellTab.home));
    return switch (tab) {
      ShellTab.design => KeyedSubtree(
          key: ValueKey('design-${p.id}-${p.facets.isEmpty}'),
          child:
              p.facets.isEmpty ? const CaptureScreen() : const DesignScreen(),
        ),
      ShellTab.numbers => KeyedSubtree(
          key: ValueKey('numbers-${p.id}'),
          child: _figuresOr(context, p, shell, const NumbersScreen())),
      _ => KeyedSubtree(
          key: ValueKey('proposal-${p.id}'),
          child: _figuresOr(context, p, shell, const ProposalScreen())),
    };
  }
}

/// Números y Propuesta solo se muestran con paneles: sin ellos todo saldría
/// en cero. Usa la misma regla que Inicio.
Widget _figuresOr(
    BuildContext context, Project p, ShellController shell, Widget screen) {
  final st = HomeBoard.resolve(Store.of(context).projects, p).state;
  if (st == HomeState.ready) return screen;
  return _EmptyTab(
    key: const Key('not-ready'),
    title: st == HomeState.unmeasured
        ? 'Mide el techo para ver cifras'
        : 'Acomoda los paneles para ver cifras',
    action: 'Ir a Diseño',
    onTap: () => shell.go(ShellTab.design),
  );
}

/// Lo que ven Diseño, Números y Propuesta cuando no hay proyecto.
class NoProjectView extends StatelessWidget {
  final VoidCallback onHome;
  const NoProjectView({super.key, required this.onHome});

  @override
  Widget build(BuildContext context) => _EmptyTab(
        key: const Key('no-project'),
        title: 'Elige o crea un proyecto en Inicio',
        action: 'Ir a Inicio',
        onTap: onHome,
      );
}

class _EmptyTab extends StatelessWidget {
  final String title;
  final String action;
  final VoidCallback onTap;
  const _EmptyTab({
    super.key,
    required this.title,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Ambient(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 18),
                  Primary(label: action, onTap: onTap),
                ]),
              ),
            ),
          ),
        ),
      );
}
