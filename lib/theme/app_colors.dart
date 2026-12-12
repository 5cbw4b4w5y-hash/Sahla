import 'package:material_ui/material_ui.dart';

/// Alle Farben der App an einer Stelle.
/// Wer hier eine Farbe ändert, ändert sie in der ganzen App.
///
/// VORLÄUFIG: Diese Farben sind Platzhalter, bis die genauen
/// Farbwerte (Hex-Codes) feststehen.
class AppColors {
  AppColors._();

  /// Hauptfarbe: Kopfzeile, große Knöpfe.
  static const primary = Color(0xFF0E5E6F);

  /// Akzentfarbe: Hervorhebungen, zweiter Knopf.
  static const accent = Color(0xFFC9A227);

  /// Hintergrund der Bildschirme.
  static const background = Color(0xFFFAF7F0);

  /// Karten und Flächen.
  static const surface = Color(0xFFFFFFFF);

  /// Normale Schrift.
  static const text = Color(0xFF1F2A2E);

  /// Leise Schrift, z. B. Hinweise.
  static const textMuted = Color(0xFF5F6B70);
}
