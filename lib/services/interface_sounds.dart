import 'package:flutter/widgets.dart';

/// Makes the device's sound preference available to Bingo stories.
class InterfaceSounds extends InheritedWidget {
  const InterfaceSounds({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool enabledOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<InterfaceSounds>()?.enabled ??
      false;

  @override
  bool updateShouldNotify(InterfaceSounds oldWidget) =>
      enabled != oldWidget.enabled;
}
