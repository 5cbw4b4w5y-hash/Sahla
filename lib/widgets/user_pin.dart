import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import 'formatting.dart';

List<TextInputFormatter> get _pinInput => [
  ...digitInput,
  LengthLimitingTextInputFormatter(4),
];

/// Vor dem Anmelden mit einer Nummer, die schon eine PIN hat.
/// true: weiter (PIN richtig oder keine PIN nötig).
Future<bool> checkUserPin(BuildContext context, String phone) async {
  final backend = AppScope.of(context);
  if (!backend.pinsActive || !await backend.hasPin(phone)) return true;
  if (!context.mounted) return false;
  final pin = TextEditingController();
  final entered = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('الرمز السري'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('أدخل الرمز المكون من 4 أرقام الذي اخترته عند التسجيل.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('userPin'),
            controller: pin,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: _pinInput,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text('نسيت الرمز؟ تواصل مع إدارة التطبيق.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('رجوع'),
        ),
        FilledButton(
          key: const Key('userPinOk'),
          onPressed: () => Navigator.of(context).pop(pin.text),
          child: const Text('دخول'),
        ),
      ],
    ),
  );
  if (entered == null || entered.isEmpty) return false;
  String result;
  try {
    result = await backend.verifyPin(phone, westernDigits(entered));
  } catch (_) {
    result = 'error';
  }
  if (result == 'ok' || result == 'none') return true;
  if (context.mounted) {
    final text = switch (result) {
      'locked' => 'محاولات كثيرة. حاول بعد 15 دقيقة.',
      'wrong' => 'الرمز غير صحيح.',
      _ => 'تعذر التحقق. تأكد من الإنترنت.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
  return false;
}

/// Nach der Anmeldung: Wer noch keine PIN hat, wählt jetzt eine.
class SetPinScreen extends StatefulWidget {
  const SetPinScreen({super.key});

  @override
  State<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends State<SetPinScreen> {
  final _pin = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pin = westernDigits(_pin.text);
    if (pin.length != 4) {
      setState(() => _error = 'الرمز 4 أرقام.');
      return;
    }
    if (pin != westernDigits(_again.text)) {
      setState(() => _error = 'الرمزان غير متطابقين.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    bool ok;
    try {
      ok = await AppScope.of(context).setMyPin(pin);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = 'تعذر الحفظ. تأكد من الإنترنت وحاول مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('رمز سري لحسابك'),
          automaticallyImplyLeading: false,
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'اختر رمزاً من 4 أرقام. ستحتاجه عند الدخول برقمك من جديد، '
              'حتى لا يدخل أحد غيرك إلى حسابك.',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('newPin'),
              controller: _pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: _pinInput,
              decoration: const InputDecoration(labelText: 'الرمز'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('newPinAgain'),
              controller: _again,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: _pinInput,
              decoration: const InputDecoration(labelText: 'الرمز مرة أخرى'),
              onSubmitted: (_) => _save(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('savePin'),
              onPressed: _busy ? null : _save,
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}
