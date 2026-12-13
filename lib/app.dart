import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'backend/backend.dart';
import 'backend/memory_backend.dart';
import 'screens/welcome_screen.dart';
import 'theme/app_theme.dart';

/// Die App ist nur auf Arabisch. Durch `locale: ar` dreht Flutter
/// automatisch das ganze Layout von rechts nach links.
class SiyahaApp extends StatefulWidget {
  const SiyahaApp({super.key, this.backend});

  /// Für Tests austauschbar. Standard: Beispieldaten im Speicher.
  final Backend? backend;

  @override
  State<SiyahaApp> createState() => _SiyahaAppState();
}

class _SiyahaAppState extends State<SiyahaApp> {
  late final Backend _backend = widget.backend ?? MemoryBackend();

  @override
  Widget build(BuildContext context) {
    return AppScope(backend: _backend, child: _app());
  }

  Widget _app() {
    return MaterialApp(
      title: 'سياحة',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const WelcomeScreen(),
    );
  }
}
