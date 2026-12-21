import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_scope.dart';
import 'backend/backend.dart';
import 'backend/memory_backend.dart';
import 'models/app_user.dart';
import 'screens/admin/admin_home_screen.dart';
import 'screens/customer/customer_home_screen.dart';
import 'screens/driver/driver_home_screen.dart';
import 'screens/sign_in_screen.dart';
import 'screens/trip_driver_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/push.dart';
import 'widgets/user_pin.dart';
import 'services/update_checker.dart';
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

class _SiyahaAppState extends State<SiyahaApp> with WidgetsBindingObserver {
  late final Backend _backend = widget.backend ?? MemoryBackend();
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<String>? _notices;

  bool _updateShown = false;

  /// Auch beim Zurückkehren in die App prüfen, nicht nur beim Kaltstart:
  /// Android hält Apps oft lange im Hintergrund.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_updateShown) _checkForUpdate();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notices = _backend.notices.listen(
      (text) => _messenger.currentState?.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 5)),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
    _backend.addListener(_registerPush);
    _registerPush();
  }

  /// Gerät für Push anmelden, sobald jemand angemeldet ist.
  void _registerPush() {
    Push.register(_backend);
    _ensurePin();
  }

  String? _pinCheckedFor;

  /// Angemeldet, aber noch ohne persönliche PIN: jetzt eine wählen.
  Future<void> _ensurePin() async {
    final user = _backend.currentUser;
    if (user == null) {
      _pinCheckedFor = null;
      return;
    }
    if (!_backend.pinsActive ||
        user.role == UserRole.admin ||
        _pinCheckedFor == user.id) {
      return;
    }
    _pinCheckedFor = user.id;
    if (await _backend.hasPin(user.phone)) return;
    // Erst nach dem Wechsel auf die Startseite zeigen.
    await WidgetsBinding.instance.endOfFrame;
    if (_navigator.currentState == null) {
      _pinCheckedFor = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensurePin());
      return;
    }
    await _navigator.currentState?.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const SetPinScreen(),
      ),
    );
  }

  /// Hinweis auf eine neuere Testversion (nur Android-Testbauten).
  Future<void> _checkForUpdate() async {
    if (!await UpdateChecker().isUpdateAvailable()) return;
    final context = _navigator.currentContext;
    if (context == null || !context.mounted || _updateShown) return;
    _updateShown = true;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تحديث جديد'),
        content: const Text('نسخة أحدث من التطبيق متاحة للتحميل.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('لاحقاً'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: () {
              Navigator.of(context).pop();
              launchUrl(
                Uri.parse(UpdateChecker.downloadUrl),
                mode: LaunchMode.externalApplication,
              );
            },
            child: const Text('تحميل'),
          ),
        ],
      ),
    );
    // Beim nächsten Zurückkehren wieder erinnern.
    _updateShown = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _backend.removeListener(_registerPush);
    _notices?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(backend: _backend, child: _app());
  }

  Widget _app() {
    return MaterialApp(
      navigatorKey: _navigator,
      scaffoldMessengerKey: _messenger,
      title: 'سياحة',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: switch (_backend.currentUser?.role) {
        UserRole.customer => const CustomerHomeScreen(),
        UserRole.driver => const DriverHomeScreen(),
        UserRole.admin => const AdminHomeScreen(),
        null when _adminLink => const SignInScreen(role: UserRole.admin),
        null => const WelcomeScreen(),
      },
      onGenerateRoute: _route,
    );
  }

  /// Web: Adresse mit ?verwaltung öffnet direkt die Anmeldung der Verwaltung,
  /// z. B. https://5cbw4b4w5y-hash.github.io/Sahla/?verwaltung
  static bool get _adminLink =>
      kIsWeb && Uri.base.queryParameters.containsKey('verwaltung');

  /// Link aus WhatsApp: siyaha://app/fahrt?t=TOKEN öffnet die Fahrt.
  Route<void>? _route(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? '');
    final token = uri?.queryParameters['t'];
    if (uri == null || uri.path != '/fahrt' || token == null || token.isEmpty) {
      return null;
    }
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => TripDriverScreen(token: token),
    );
  }
}
