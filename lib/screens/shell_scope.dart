import 'package:flutter/widgets.dart';

import '../widgets/pill_nav.dart';

/// Lo que las pantallas pueden pedirle a la pantalla base de pestañas.
abstract class ShellController {
  ShellTab get current;
  void go(ShellTab tab);
  NavigatorState navigatorFor(ShellTab tab);
}

/// Da acceso a la pantalla base. Fuera de ella (pruebas que montan una
/// pantalla suelta) [maybeOf] es nulo y las pantallas navegan como antes.
class ShellScope extends InheritedWidget {
  final ShellController controller;
  final ShellTab current;

  const ShellScope({
    super.key,
    required this.controller,
    required this.current,
    required super.child,
  });

  /// Sin dependencia: sirve dentro de callbacks.
  static ShellController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>()?.controller;

  @override
  bool updateShouldNotify(ShellScope old) => old.current != current;
}
