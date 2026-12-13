import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'backend/backend.dart';
import 'backend/memory_backend.dart';
import 'backend/supabase_backend.dart';

/// Adresse und öffentlicher Schlüssel der Datenbank.
/// Kommen beim Bauen über --dart-define (siehe GitHub-Workflows).
/// Fehlen sie, läuft die App mit Beispieldaten im Speicher.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_KEY');

/// Startpunkt der App „سياحة“.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Backend backend;
  if (_supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty) {
    await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
    final supa = SupabaseBackend(Supabase.instance.client);
    await supa.restore();
    backend = supa;
  } else {
    backend = MemoryBackend();
  }
  runApp(SiyahaApp(backend: backend));
}
