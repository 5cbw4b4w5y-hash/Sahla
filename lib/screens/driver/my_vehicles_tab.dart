import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/vehicle.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/status_chip.dart';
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
    final date = await showDatePicker(
      context: context,
      helpText: 'تاريخ انتهاء الترخيص الجديد',
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 5)),
      initialDate: today.add(const Duration(days: 365)),
    );
    if (date != null && context.mounted) {
      await AppScope.of(context).renewLicense(vehicle.id, date);
    }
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
            Text('${vehicle.type.nameAr} · ${vehicle.plate}'),
            Text(
              'الترخيص ساري حتى ${formatDate(context, vehicle.licenseExpires)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (state == VehicleState.rejected && vehicle.rejectReason != null)
              Text('السبب: ${vehicle.rejectReason}'),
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
