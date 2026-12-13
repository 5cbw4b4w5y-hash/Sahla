import 'package:material_ui/material_ui.dart';

import 'backend/backend.dart';

/// Macht das Backend überall in der App erreichbar:
/// `AppScope.of(context)`. Bildschirme bauen sich neu, wenn sich Daten ändern.
class AppScope extends InheritedNotifier<Backend> {
  const AppScope({super.key, required Backend backend, required super.child})
    : super(notifier: backend);

  static Backend of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
