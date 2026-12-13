import 'package:material_ui/material_ui.dart';

/// Alle Farben der App an einer Stelle.
/// Wer hier eine Farbe ändert, ändert sie in der ganzen App.
/// Farbwelt „Metallisches Cyan“ (Sherif, 13.12.2026).
class AppColors {
  AppColors._();

  /// Cyan: Kopfzeile, Hauptknöpfe, Überschriften, Symbole.
  static const primary = Color(0xFF007080);

  /// Kleine Akzente (gleich der Hauptfarbe, keine zweite Farbe).
  static const accent = Color(0xFF007080);

  /// Normale Schrift.
  static const text = Color(0xFF242D30);

  /// Leise Schrift, Hinweise.
  static const textMuted = Color(0xFF5A676B);

  /// Heller Cyan-Ton: zweiter Knopf und Trennlinien.
  static const sand = Color(0xFFCDE6EA);

  /// Hintergrund der Bildschirme.
  static const background = Color(0xFFE7F6F8);

  /// Weiß: Karten.
  static const surface = Color(0xFFFFFFFF);
}
