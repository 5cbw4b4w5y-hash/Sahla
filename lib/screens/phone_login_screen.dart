import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../widgets/admin_pin.dart';
import '../widgets/confirm_phone.dart';
import '../widgets/user_pin.dart';
import '../models/app_user.dart';
import '../widgets/formatting.dart';
import 'admin/admin_home_screen.dart';
import 'customer/customer_home_screen.dart';
import 'driver/driver_home_screen.dart';
import 'sign_in_screen.dart';

/// Wer schon ein Konto hat: nur die Nummer eingeben, alles ist wieder da.
class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final phone = westernDigits(_phone.text.trim());
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await confirmPhone(context, phone) || !mounted) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (!await checkUserPin(context, phone) || !mounted) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final backend = AppScope.of(context);
      AppUser? user;
      try {
        user = await backend.signInWithPhone(phone);
      } catch (e) {
        // Verwaltungskonto: erst PIN, dann noch einmal.
        if (!'$e'.contains('pin required') || !mounted) rethrow;
        if (!await askAdminPin(context)) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        user = await backend.signInWithPhone(phone);
      }
      if (!mounted) return;
      if (user == null) {
        setState(() {
          _busy = false;
          _error = 'هذا الرقم غير مسجل. ارجع واختر نوع الحساب للتسجيل.';
        });
        return;
      }
      final home = switch (user.role) {
        UserRole.customer => const CustomerHomeScreen(),
        UserRole.driver => const DriverHomeScreen(),
        UserRole.admin => const AdminHomeScreen(),
      };
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => home),
        (route) => route.isFirst,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'تعذر الدخول. تأكد من الإنترنت وحاول مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دخول')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('أدخل رقم الموبايل الذي سجلت به.'),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('loginPhone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: digitInput,
              decoration: const InputDecoration(labelText: 'رقم الموبايل'),
              validator: validateAnyPhone,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('loginButton'),
              onPressed: _busy ? null : _submit,
              child: const Text('دخول'),
            ),
          ],
        ),
      ),
    );
  }
}
