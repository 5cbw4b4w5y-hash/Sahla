import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'backend/memory_backend.dart';
import 'backend/supabase_backend.dart';
import 'start.dart';

/// Adresse und öffentlicher Schlüssel der Datenbank.
/// Kommen beim Bauen über --dart-define (siehe GitHub-Workflows).
/// Fehlen sie, läuft die App mit Beispieldaten im Speicher.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_KEY');

/// Startpunkt der App „سياحة“.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty) {
    await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
    final supa = SupabaseBackend(Supabase.instance.client);
    await startApp(
      load: supa.restore,
      app: () => SiyahaApp(backend: supa),
    );
  } else {
    runApp(SiyahaApp(backend: MemoryBackend()));
  }
}
