import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/vehicle.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/license_photo_picker.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/vehicle_photos.dart';
import 'add_vehicle_screen.dart';

/// Fahrzeuge des Fahrers mit Status. Abgelaufene Lizenz = gesperrt,
/// bis eine neue Lizenz eingetragen und geprüft ist.
class MyVehiclesTab extends StatelessWidget {
  const MyVehiclesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return Stack(
      children: [
        AsyncView<List<Vehicle>>(
          load: backend.myVehicles,
          builder: (context, vehicles) {
            if (vehicles.isEmpty) {
              return const EmptyNote(
                'أضف سيارتك وبيانات الترخيص. بعد المراجعة يمكنك '
                'استقبال الطلبات وتقديم العروض.',
              );
            }
            final today = backend.today();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                for (final v in vehicles) _VehicleCard(v, today: today),
              ],
            );
          },
        ),
        PositionedDirectional(
          start: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            key: const Key('addVehicle'),
            icon: const Icon(Icons.add),
            label: const Text('إضافة سيارة'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AddVehicleScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard(this.vehicle, {required this.today});

  final Vehicle vehicle;
  final DateTime today;

  Future<void> _renew(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RenewLicenseScreen(vehicle: vehicle, today: today),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = vehicle.stateOn(today);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(vehicle.type.icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${vehicle.model} ${vehicle.year}',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                switch (state) {
                  VehicleState.approved => const StatusChip(
                    'تعمل',
                    tone: StatusTone.good,
                  ),
                  VehicleState.pending => const StatusChip(
                    'قيد المراجعة',
                    tone: StatusTone.wait,
                  ),
                  VehicleState.rejected => const StatusChip(
                    'مرفوضة',
                    tone: StatusTone.bad,
                  ),
                  VehicleState.frozen => const StatusChip(
                    'موقوفة',
                    tone: StatusTone.bad,
                  ),
                },
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                vehicle.type.nameAr,
                if (vehicle.color.isNotEmpty) vehicle.color,
                vehicle.plate,
              ].join(' · '),
            ),
            Text(
              'الترخيص ساري حتى ${formatDate(context, vehicle.licenseExpires)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (state == VehicleState.rejected && vehicle.rejectReason != null)
              Text('السبب: ${vehicle.rejectReason}'),
            VehiclePhotoStrip(paths: vehicle.photos),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: Key('carPhotos-${vehicle.id}'),
                icon: const Icon(Icons.photo_camera),
                label: Text(
                  vehicle.photos.isEmpty ? 'أضف صور السيارة' : 'تغيير الصور',
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => VehiclePhotosScreen(vehicle: vehicle),
                  ),
                ),
              ),
            ),
            if (state == VehicleState.frozen) ...[
              const SizedBox(height: 8),
              const Text(
                'انتهى الترخيص. السيارة لا تستقبل طلبات حتى تسجّل '
                'الترخيص الجديد وتتم مراجعته.',
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: Key('renew-${vehicle.id}'),
                onPressed: () => _renew(context),
                child: const Text('تسجيل الترخيص الجديد'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Neue Lizenz: Ablaufdatum und Foto, danach Prüfung durch die Verwaltung.
class RenewLicenseScreen extends StatefulWidget {
  const RenewLicenseScreen({
    super.key,
    required this.vehicle,
    required this.today,
  });

  final Vehicle vehicle;
  final DateTime today;

  @override
  State<RenewLicenseScreen> createState() => _RenewLicenseScreenState();
}

class _RenewLicenseScreenState extends State<RenewLicenseScreen> {
  DateTime? _date;
  Uint8List? _photo;
  bool _busy = false;

  Future<void> _pickDate() async {
    final today = widget.today;
    final date = await showDatePicker(
      context: context,
      helpText: 'تاريخ انتهاء الترخيص الجديد',
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 5)),
      initialDate: today.add(const Duration(days: 365)),
    );
    if (date != null) setState(() => _date = date);
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await AppScope.of(context)
          .renewLicense(widget.vehicle.id, _date!, licensePhoto: _photo);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يتم الإرسال. حاول مرة أخرى.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _date != null && _photo != null && !_busy;
    return Scaffold(
      appBar: AppBar(title: const Text('الترخيص الجديد')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${widget.vehicle.model} ${widget.vehicle.year} · '
            '${widget.vehicle.plate}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('renewDate'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.event),
            label: Text(
              _date == null
                  ? 'تاريخ انتهاء الترخيص الجديد'
                  : 'ساري حتى ${formatDate(context, _date!)}',
            ),
            onPressed: _pickDate,
          ),
          const SizedBox(height: 12),
          LicensePhotoPicker(
            photo: _photo,
            onChanged: (p) => setState(() => _photo = p),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('sendRenewal'),
            onPressed: ready ? _send : null,
            child: const Text('إرسال للمراجعة'),
          ),
        ],
      ),
    );
  }
}
