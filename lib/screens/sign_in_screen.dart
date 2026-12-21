import 'dart:math' as math;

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

/// Anmeldung mit Name und Handynummer.
/// Der Bestätigungscode per SMS kommt, sobald die Datenbank verbunden ist.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.role});

  final UserRole role;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _company = TextEditingController();
  final _nationalId = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _company.dispose();
    _nationalId.dispose();
    super.dispose();
  }

  bool get _isDriver => widget.role == UserRole.driver;

  String get _title => switch (widget.role) {
    UserRole.customer => 'دخول شركات السياحة',
    UserRole.driver => 'دخول السائقين',
    UserRole.admin => 'دخول الإدارة',
  };

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final phone = westernDigits(_phone.text.trim());
    final backend = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await confirmPhone(context, phone) || !mounted) return _done();
      if (!await checkUserPin(context, phone) || !mounted) return _done();
      if (widget.role == UserRole.admin && !await askAdminPin(context)) {
        return _done();
      }
      if (!mounted) return;
      await backend.signIn(
        role: widget.role,
        name: _name.text.trim(),
        phone: phone,
        companyName: _isDriver ? _company.text.trim() : null,
        nationalId: _isDriver ? westernDigits(_nationalId.text.trim()) : null,
      );
    } catch (_) {
      _done(error: 'تعذر الدخول. تأكد من الإنترنت وحاول مرة أخرى.');
      return;
    }
    if (!mounted) return;
    final home = switch (widget.role) {
      UserRole.customer => const CustomerHomeScreen(),
      UserRole.driver => const DriverHomeScreen(),
      UserRole.admin => const AdminHomeScreen(),
    };
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => home),
      (route) => route.isFirst,
    );
  }

  void _done({String? error}) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: Form(
        key: _form,
        child: ListView(
          // Am Rechner nicht über die ganze Breite.
          padding: EdgeInsets.symmetric(
            horizontal: math.max(
              16,
              (MediaQuery.sizeOf(context).width - 560) / 2,
            ),
            vertical: 16,
          ),
          children: [
            TextFormField(
              key: const Key('name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'الاسم'),
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              inputFormatters: digitInput,
              decoration: const InputDecoration(
                labelText: 'رقم الموبايل',
                hintText: '01xxxxxxxxx',
              ),
              // Verwaltung darf auch ausländische Nummern nutzen.
              validator: widget.role == UserRole.admin
                  ? validateAnyPhone
                  : validateEgyptPhone,
            ),
            if (_isDriver) ...[
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('nationalId'),
                controller: _nationalId,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                inputFormatters: digitInput,
                decoration: const InputDecoration(
                  labelText: 'الرقم القومي',
                  hintText: '14 رقم',
                ),
                validator: validateNationalId,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('company'),
                controller: _company,
                decoration: const InputDecoration(
                  labelText: 'اسم الشركة المسجلة عليها الرخصة',
                  hintText: 'اتركه فارغاً إذا كانت الرخصة باسمك',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                key: const Key('signInError'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('signIn'),
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'جارٍ الدخول…' : 'دخول'),
            ),
          ],
        ),
      ),
    );
  }

  static String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'مطلوب' : null;
}

/// Ägyptische Handynummer: 11 Ziffern, beginnt mit 010, 011, 012 oder 015.
String? validateEgyptPhone(String? v) {
  final s = westernDigits(v?.trim() ?? '');
  if (!RegExp(r'^01[0125]\d{8}$').hasMatch(s)) {
    return 'رقم موبايل مصري من 11 رقم';
  }
  return null;
}

/// Beliebige Handynummer mit 8 bis 15 Ziffern (nur Verwaltung).
String? validateAnyPhone(String? v) {
  final s = westernDigits(v?.trim() ?? '');
  if (!RegExp(r'^\d{8,15}$').hasMatch(s)) return 'رقم غير صحيح';
  return null;
}

/// Ägyptische Personalausweisnummer: 14 Ziffern, beginnt mit 2 oder 3.
String? validateNationalId(String? v) {
  final s = westernDigits(v?.trim() ?? '');
  if (!RegExp(r'^[23]\d{13}$').hasMatch(s)) return 'الرقم القومي 14 رقم';
  return null;
}
