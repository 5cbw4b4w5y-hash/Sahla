import 'package:material_ui/material_ui.dart';

import 'screens/welcome_screen.dart';
import 'theme/app_theme.dart';

/// Die App ist nur auf Arabisch. Durch `locale: ar` dreht Flutter
/// automatisch das ganze Layout von rechts nach links.
class SiyahaApp extends StatelessWidget {
  const SiyahaApp({super.key});

  @override
  Widget build(BuildContext context) {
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
