import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Datum und Uhrzeit auf Arabisch, z. B. „الثلاثاء، 15 ديسمبر، 9:00 ص“.
String formatDateTime(BuildContext context, DateTime t) {
  final l = MaterialLocalizations.of(context);
  final date = l.formatMediumDate(t);
  final time = l.formatTimeOfDay(TimeOfDay.fromDateTime(t));
  return westernDigits('$date، $time');
}

String formatDate(BuildContext context, DateTime t) =>
    westernDigits(MaterialLocalizations.of(context).formatMediumDate(t));

/// Einheitlich westliche Ziffern (wie bei Preisen und Handynummern).
String westernDigits(String s) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = eastern.indexOf(ch);
    buf.write(i >= 0 ? '$i' : ch);
  }
  return buf.toString();
}

/// Betrag in Pfund, z. B. „1.008 جنيه“.
String formatPrice(int egp) {
  final digits = egp.toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '$buf جنيه';
}

/// Erlaubt westliche und arabische Ziffern und speichert sie westlich.
final digitInput = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp('[0-9\u0660-\u0669]')),
  TextInputFormatter.withFunction(
    (oldValue, newValue) =>
        newValue.copyWith(text: westernDigits(newValue.text)),
  ),
];

/// Uhrzeit als HH:mm mit westlichen Ziffern.
String formatTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
