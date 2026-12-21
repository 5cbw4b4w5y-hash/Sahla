import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/vehicle_type.dart';
import '../../widgets/formatting.dart';
import '../../widgets/license_photo_picker.dart';
import '../../widgets/vehicle_photos.dart';

/// Fahrzeug eintragen. Danach prüft das App-Team und gibt frei.
/// Pflicht: Klasse, Modell, Baujahr, Kennzeichen, Farbe, Halter laut Lizenz,
/// Ablaufdatum, Lizenzfoto, vier Fahrzeugfotos. Freiwillig: Sitzplätze, Fahrgestellnummer.
class AddVehicleScreen extends StatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> {
  static const _otherModel = 'أخرى';

  final _form = GlobalKey<FormState>();
  final _plate = TextEditingController();
  final _year = TextEditingController();
  final _otherModelText = TextEditingController();
  final _color = TextEditingController();
  final _owner = TextEditingController();
  final _seats = TextEditingController();
  final _chassis = TextEditingController();
  VehicleType _type = VehicleType.van16;
  String? _model;
  DateTime? _licenseExpires;
  Uint8List? _photo;
  List<Uint8List?> _carPhotos = VehiclePhotosPicker.empty();
  bool _busy = false;

  @override
  void dispose() {
    _plate.dispose();
    _year.dispose();
    _otherModelText.dispose();
    _color.dispose();
    _owner.dispose();
    _seats.dispose();
    _chassis.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      helpText: 'تاريخ انتهاء الترخيص',
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 5)),
      initialDate: now.add(const Duration(days: 180)),
    );
    if (date != null) setState(() => _licenseExpires = date);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_licenseExpires == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر تاريخ انتهاء الترخيص')),
      );
      return;
    }
    if (_photo == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('أضف صورة الترخيص')));
      return;
    }
    if (!VehiclePhotosPicker.complete(_carPhotos)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف صور السيارة الأربع المطلوبة')),
      );
      return;
    }
    setState(() => _busy = true);
    await AppScope.of(context).addVehicle(
      type: _type,
      model: _model == _otherModel ? _otherModelText.text.trim() : _model!,
      plate: westernDigits(_plate.text.trim()),
      year: int.parse(_year.text),
      licenseExpires: _licenseExpires!,
      licensePhoto: _photo,
      color: _color.text.trim(),
      ownerName: _owner.text.trim(),
      seats: int.tryParse(westernDigits(_seats.text.trim())),
      chassisNo: westernDigits(_chassis.text.trim()).toUpperCase(),
      photos: _carPhotos.whereType<Uint8List>().toList(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    return Scaffold(
      appBar: AppBar(title: const Text('إضافة سيارة')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<VehicleType>(
              key: const Key('type'),
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'نوع السيارة'),
              items: [
                for (final t in VehicleType.values)
                  DropdownMenuItem(
                    value: t,
                    child: Text('${t.nameAr} (حتى ${t.maxPassengers} ركاب)'),
                  ),
              ],
              onChanged: (t) => setState(() {
                _type = t!;
                _model = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('model-${_type.name}'),
              initialValue: _model,
              decoration: const InputDecoration(labelText: 'الموديل'),
              items: [
                for (final m in [..._type.models, _otherModel])
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
              validator: (v) => v == null ? 'مطلوب' : null,
              onChanged: (m) => setState(() => _model = m),
            ),
            if (_model == _otherModel) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _otherModelText,
                decoration: const InputDecoration(labelText: 'اسم الموديل'),
                validator: _required,
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('plate'),
              controller: _plate,
              decoration: const InputDecoration(
                labelText: 'رقم اللوحة',
                hintText: 'الأرقام والحروف كما في اللوحة',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('color'),
              controller: _color,
              decoration: const InputDecoration(labelText: 'لون السيارة'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('owner'),
              controller: _owner,
              decoration: const InputDecoration(
                labelText: 'اسم المالك كما في الرخصة',
                hintText: 'اسم الشركة أو الشخص',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('year'),
              controller: _year,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'سنة الصنع'),
              validator: (v) {
                final y = int.tryParse(v ?? '');
                if (y == null || y < 1990 || y > thisYear + 1) {
                  return 'سنة غير صحيحة';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('seats'),
              controller: _seats,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'عدد الركاب في الرخصة (اختياري)',
              ),
              validator: (v) {
                final t = westernDigits((v ?? '').trim());
                if (t.isEmpty) return null;
                final n = int.tryParse(t);
                return (n == null || n < 1 || n > 80) ? 'رقم غير صحيح' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('chassis'),
              controller: _chassis,
              decoration: const InputDecoration(
                labelText: 'رقم الشاسيه (اختياري)',
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('pickExpiry'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.event),
              label: Text(
                _licenseExpires == null
                    ? 'تاريخ انتهاء الترخيص'
                    : 'الترخيص ساري حتى ${formatDate(context, _licenseExpires!)}',
              ),
              onPressed: _pickExpiry,
            ),
            const SizedBox(height: 12),
            LicensePhotoPicker(
              photo: _photo,
              onChanged: (p) => setState(() => _photo = p),
            ),
            const SizedBox(height: 24),
            VehiclePhotosPicker(
              photos: _carPhotos,
              onChanged: (p) => setState(() => _carPhotos = p),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('saveVehicle'),
              onPressed: _busy ? null : _submit,
              child: const Text('إرسال للمراجعة'),
            ),
          ],
        ),
      ),
    );
  }

  static String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'مطلوب' : null;
}
