import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/city.dart';
import '../../data/vehicle_type.dart';
import '../../widgets/formatting.dart';

/// Neue Anfrage: Strecke, Datum, Personen, Fahrzeug.
class NewRequestScreen extends StatefulWidget {
  const NewRequestScreen({super.key});

  @override
  State<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends State<NewRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _notes = TextEditingController();
  City _city = City.luxor;
  DateTime? _pickupAt;
  int _passengers = 2;
  VehicleType? _type = VehicleType.suggestFor(2);
  bool _busy = false;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _setPassengers(int n) {
    setState(() {
      _passengers = n.clamp(1, VehicleType.bus.maxPassengers);
      final type = _type;
      if (type == null || type.maxPassengers < _passengers) {
        _type = VehicleType.suggestFor(_passengers);
      }
    });
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      initialDate: _pickupAt ?? now.add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (time == null) return;
    setState(() {
      _pickupAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_pickupAt == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اختر موعد الرحلة')));
      return;
    }
    setState(() => _busy = true);
    await AppScope.of(context).createRequest(
      city: _city,
      from: _from.text.trim(),
      to: _to.text.trim(),
      pickupAt: _pickupAt!,
      passengers: _passengers,
      vehicleType: _type!,
      notes: _notes.text.trim(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('طلب جديد')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('المدينة', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in City.values)
                  ChoiceChip(
                    label: Text(c.isActive ? c.nameAr : '${c.nameAr} (قريباً)'),
                    selected: c == _city,
                    onSelected: c.isActive
                        ? (_) => setState(() => _city = c)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('from'),
              controller: _from,
              decoration: const InputDecoration(
                labelText: 'من',
                hintText: 'مثلاً: مطار الأقصر',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('to'),
              controller: _to,
              decoration: const InputDecoration(
                labelText: 'إلى',
                hintText: 'مثلاً: فندق سونستا',
              ),
              validator: _required,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('pickDate'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.event),
              label: Text(
                _pickupAt == null
                    ? 'موعد الرحلة'
                    : formatDateTime(context, _pickupAt!),
              ),
              onPressed: _pickDateTime,
            ),
            const SizedBox(height: 16),
            Text('عدد الركاب', style: theme.textTheme.titleLarge),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  key: const Key('minus'),
                  iconSize: 32,
                  icon: const Icon(Icons.remove),
                  onPressed: () => _setPassengers(_passengers - 1),
                ),
                SizedBox(
                  width: 80,
                  child: Text(
                    '$_passengers',
                    key: const Key('passengers'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineLarge,
                  ),
                ),
                IconButton.filledTonal(
                  key: const Key('plus'),
                  iconSize: 32,
                  icon: const Icon(Icons.add),
                  onPressed: () => _setPassengers(_passengers + 1),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('نوع السيارة', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final t in VehicleType.values)
              if (t.maxPassengers >= _passengers)
                Card(
                  child: RadioListTile<VehicleType>(
                    value: t,
                    // ignore: deprecated_member_use
                    groupValue: _type,
                    // ignore: deprecated_member_use
                    onChanged: (v) => setState(() => _type = v),
                    secondary: Icon(t.icon, color: theme.colorScheme.primary),
                    title: Text(t.nameAr),
                    subtitle: Text('حتى ${t.maxPassengers} ركاب'),
                  ),
                ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظات (اختياري)',
                hintText: 'رقم الرحلة، عدد الشنط، طلبات خاصة',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('sendRequest'),
              onPressed: _busy ? null : _submit,
              child: const Text('إرسال الطلب'),
            ),
          ],
        ),
      ),
    );
  }

  static String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'مطلوب' : null;
}
