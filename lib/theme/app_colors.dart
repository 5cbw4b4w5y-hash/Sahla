import 'package:material_ui/material_ui.dart';

/// Alle Farben der App an einer Stelle.
/// Wer hier eine Farbe ändert, ändert sie in der ganzen App.
class AppColors {
  AppColors._();

  /// Grün: Kopfzeile, Hauptknöpfe, Überschriften, Symbole.
  static const primary = Color(0xFF4D6E47);

  /// Terrakotta: kleine Akzente, sparsam einsetzen.
  static const accent = Color(0xFFA2531C);

  /// Tinte: normale Schrift.
  static const text = Color(0xFF26241F);

  /// Warmgrau: leise Schrift, Hinweise.
  static const textMuted = Color(0xFF6E6A5E);

  /// Sand: Flächen, zweiter Knopf und Trennlinien.
  static const sand = Color(0xFFE4DFD2);

  /// Heller Sand: Hintergrund der Bildschirme.
  static const background = Color(0xFFF3F0E7);

  /// Weiß: Karten.
  static const surface = Color(0xFFFFFFFF);
}
