import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import 'formatting.dart';

/// Fragt die PIN der Verwaltung ab und schaltet die Anmeldung frei.
Future<bool> askAdminPin(BuildContext context) async {
  final backend = AppScope.of(context);
  final pin = TextEditingController();
  final entered = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('رمز الإدارة'),
      content: TextField(
        key: const Key('adminPin'),
        controller: pin,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        inputFormatters: [...digitInput, LengthLimitingTextInputFormatter(12)],
        decoration: const InputDecoration(labelText: 'الرمز'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('رجوع'),
        ),
        FilledButton(
          key: const Key('adminPinOk'),
          onPressed: () => Navigator.of(context).pop(pin.text),
          child: const Text('دخول'),
        ),
      ],
    ),
  );
  if (entered == null || entered.isEmpty) return false;
  final ok = await backend.adminUnlock(westernDigits(entered));
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('الرمز غير صحيح.')));
  }
  return ok;
}
