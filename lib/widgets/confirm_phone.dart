import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import 'formatting.dart';

/// Schickt einen Code per WhatsApp und lässt ihn eingeben.
/// true: Nummer bestätigt oder kein Code nötig.
Future<bool> confirmPhone(BuildContext context, String phone) async {
  final backend = AppScope.of(context);
  if (!await backend.codeRequired()) return true;
  if (!context.mounted) return false;
  final ok = await Navigator.of(context)
      .push<bool>(MaterialPageRoute(builder: (_) => _CodeScreen(phone: phone)));
  return ok ?? false;
}

class _CodeScreen extends StatefulWidget {
  const _CodeScreen({required this.phone});

  final String phone;

  @override
  State<_CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<_CodeScreen> {
  final _code = TextEditingController();
  String? _info;
  String? _error;
  bool _busy = false;
  int _wait = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _send());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _error = null;
      _info = 'جارٍ إرسال الكود…';
    });
    String result;
    try {
      result = await AppScope.of(context).requestCode(widget.phone);
    } catch (_) {
      result = 'error';
    }
    if (!mounted) return;
    setState(() {
      _info = null;
      switch (result) {
        case 'sent':
          _info = 'أرسلنا كوداً من 6 أرقام على واتساب إلى ${widget.phone}';
        case 'wait':
          _error = 'انتظر دقيقة قبل طلب كود جديد.';
        case 'limit':
          _error = 'طلبات كثيرة لهذا الرقم. حاول بعد ساعة.';
        case 'phone':
          _error = 'رقم الموبايل غير صحيح.';
        default:
          _error = 'تعذر إرسال الكود. تأكد من الإنترنت.';
      }
    });
    _startWait();
  }

  void _startWait() {
    _timer?.cancel();
    setState(() => _wait = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _wait <= 1) {
        t.cancel();
        if (mounted) setState(() => _wait = 0);
        return;
      }
      setState(() => _wait--);
    });
  }

  Future<void> _check() async {
    final code = westernDigits(_code.text.trim());
    if (code.length != 6) {
      setState(() => _error = 'الكود 6 أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    bool ok;
    try {
      ok = await AppScope.of(context).verifyCode(widget.phone, code);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = 'الكود غير صحيح أو انتهت صلاحيته.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('تأكيد الرقم')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_info != null) Text(_info!, style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          TextField(
            key: const Key('otpCode'),
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              ...digitInput,
              LengthLimitingTextInputFormatter(6),
            ],
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 8),
            decoration: const InputDecoration(labelText: 'الكود'),
            onSubmitted: (_) => _check(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('otpConfirm'),
            onPressed: _busy ? null : _check,
            child: const Text('تأكيد'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _wait > 0 ? null : _send,
            child: Text(
              _wait > 0
                  ? 'إعادة الإرسال بعد $_wait ثانية'
                  : 'إعادة إرسال الكود',
            ),
          ),
        ],
      ),
    );
  }
}
