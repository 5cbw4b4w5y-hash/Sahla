import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

/// Öffnet die App, sobald [load] fertig ist. Klappt das nicht (kein Netz,
/// Datenbank lehnt ab), kommt eine Meldung mit Wiederholen. Ohne sie bliebe
/// der Bildschirm leer, weil nie etwas gezeichnet wird.
Future<void> startApp({
  required Future<void> Function() load,
  required Widget Function() app,
  void Function(Widget) show = runApp,
  Duration timeout = const Duration(seconds: 20),
}) async {
  try {
    await load().timeout(timeout);
  } catch (e) {
    debugPrint('Start fehlgeschlagen: $e');
    show(
      StartProblem(
        // Neuer Schlüssel, damit der Knopf nach jedem Versuch wieder geht.
        key: UniqueKey(),
        onRetry: () =>
            startApp(load: load, app: app, show: show, timeout: timeout),
      ),
    );
    return;
  }
  show(app());
}

/// Meldung beim Start. Bewusst ohne MaterialApp, damit ein Link, mit dem die
/// App geöffnet wurde, für die richtige App erhalten bleibt.
class StartProblem extends StatefulWidget {
  const StartProblem({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<StartProblem> createState() => _StartProblemState();
}

class _StartProblemState extends State<StartProblem> {
  bool _busy = false;

  void _retry() {
    setState(() => _busy = true);
    widget.onRetry();
  }

  @override
  Widget build(BuildContext context) {
    final theme = buildAppTheme();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: theme,
        child: Material(
          color: theme.scaffoldBackgroundColor,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'تعذر فتح التطبيق. تأكد من الإنترنت وحاول مرة أخرى.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'إذا تكررت المشكلة، حدّث التطبيق.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    key: const Key('startRetry'),
                    onPressed: _busy ? null : _retry,
                    child: Text(_busy ? 'لحظة' : 'حاول مرة أخرى'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
