import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/vehicle.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/sign_out_button.dart';
import 'payments_tab.dart';

/// Verwaltung: Fahrzeuge prüfen, Zahlungen bestätigen, Fahrer auszahlen.
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الإدارة'),
          automaticallyImplyLeading: false,
          actions: const [SignOutButton()],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'السيارات'),
              Tab(text: 'المدفوعات'),
            ],
          ),
        ),
        body: const TabBarView(children: [_VehiclesTab(), PaymentsTab()]),
      ),
    );
  }
}

class _VehiclesTab extends StatelessWidget {
  const _VehiclesTab();

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<List<Vehicle>>(
      load: backend.vehiclesToReview,
      builder: (context, vehicles) {
        if (vehicles.isEmpty) {
          return const EmptyNote('لا توجد سيارات تنتظر المراجعة.');
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [for (final v in vehicles) _ReviewCard(v)],
        );
      },
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(this.vehicle);

  final Vehicle vehicle;

  Future<void> _reject(BuildContext context) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('سبب الرفض'),
        content: TextField(
          controller: reason,
          decoration: const InputDecoration(
            hintText: 'مثلاً: الترخيص غير واضح',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await AppScope.of(
        context,
      ).reviewVehicle(vehicle.id, approve: false, reason: reason.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${vehicle.model} ${vehicle.year}',
              style: theme.textTheme.titleLarge,
            ),
            FutureBuilder(
              future: backend.driverName(vehicle.driverId),
              builder: (context, snap) => Text('السائق: ${snap.data ?? ''}'),
            ),
            Text('${vehicle.type.nameAr} · ${vehicle.plate}'),
            Text(
              'الترخيص ساري حتى ${formatDate(context, vehicle.licenseExpires)}',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('approve-${vehicle.id}'),
                    onPressed: () =>
                        backend.reviewVehicle(vehicle.id, approve: true),
                    child: const Text('قبول'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(64),
                    ),
                    onPressed: () => _reject(context),
                    child: const Text('رفض'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
