import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/chauffeur.dart';
import '../../models/vehicle.dart';
import '../../widgets/vehicle_photos.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/account_menu.dart';
import '../../widgets/status_chip.dart';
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
          actions: const [AccountMenu()],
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
    return AsyncView<(List<Vehicle>, List<Vehicle>, List<Chauffeur>)>(
      load: () async => (
        await backend.vehiclesToReview(),
        await backend.allVehicles(),
        await backend.chauffeursToReview(),
      ),
      builder: (context, data) {
        final (pending, all, drivers) = data;
        final today = backend.today();
        final others = all.where((v) => !pending.any((p) => p.id == v.id));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final c in drivers) _ChauffeurReviewCard(c),
            if (pending.isEmpty && drivers.isEmpty)
              const EmptyNote('لا توجد سيارات أو سائقون في انتظار المراجعة.')
            else
              for (final v in pending) _ReviewCard(v),
            if (others.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'كل السيارات',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final v in others) _VehicleRow(v, today: today),
            ],
          ],
        );
      },
    );
  }
}

/// Fahrzeug in der Übersicht. Zum Testen der Sperre kann die Verwaltung
/// die Lizenz auf gestern setzen.
class _VehicleRow extends StatelessWidget {
  const _VehicleRow(this.vehicle, {required this.today});

  final Vehicle vehicle;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final state = vehicle.stateOn(today);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    return Card(
      child: ListTile(
        title: Text('${vehicle.model} ${vehicle.year} · ${vehicle.plate}'),
        subtitle: Text(
          'الترخيص حتى ${formatDate(context, vehicle.licenseExpires)}',
        ),
        trailing: switch (state) {
          VehicleState.frozen => const StatusChip(
            'موقوفة',
            tone: StatusTone.bad,
          ),
          VehicleState.rejected => const StatusChip(
            'مرفوضة',
            tone: StatusTone.bad,
          ),
          _ => PopupMenuButton<void>(
            key: Key('vehicleMenu-${vehicle.id}'),
            itemBuilder: (_) => [
              PopupMenuItem(
                key: Key('expire-${vehicle.id}'),
                onTap: () =>
                    AppScope.of(context)
                        .setLicenseExpiry(vehicle.id, yesterday),
                child: const Text('إنهاء الترخيص (تجربة)'),
              ),
            ],
          ),
        },
      ),
    );
  }
}

/// Führerschein eines Fahrers prüfen.
class _ChauffeurReviewCard extends StatelessWidget {
  const _ChauffeurReviewCard(this.chauffeur);

  final Chauffeur chauffeur;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    final c = chauffeur;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'سائق: ${c.name}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('${c.phone} · ${c.grade.nameAr}'),
            Text('الرخصة سارية حتى ${formatDate(context, c.licenseExpires)}'),
            FutureBuilder(
              future: backend.driverName(c.providerId),
              builder: (context, snap) =>
                  Text('صاحب الحساب: ${snap.data ?? ''}'),
            ),
            const SizedBox(height: 8),
            _PhotoView(load: () => backend.chauffeurPhotoOf(c)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('approveChauffeur-${c.id}'),
                    onPressed: () =>
                        backend.reviewChauffeur(c.id, approve: true),
                    child: const Text('قبول'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(64),
                    ),
                    onPressed: () async {
                      final reason = await askRejectReason(context);
                      if (reason != null) {
                        await backend.reviewChauffeur(
                          c.id,
                          approve: false,
                          reason: reason,
                        );
                      }
                    },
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

/// Fragt nach dem Ablehnungsgrund; null = abgebrochen.
Future<String?> askRejectReason(BuildContext context) async {
  final reason = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('سبب الرفض'),
      content: TextField(
        controller: reason,
        decoration: const InputDecoration(hintText: 'مثلاً: الصورة غير واضحة'),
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
  return ok == true ? reason.text.trim() : null;
}

/// Foto der Lizenz; Tippen zeigt es groß.
class LicensePhotoView extends StatelessWidget {
  const LicensePhotoView(this.vehicle, {super.key});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    if (vehicle.licensePhoto == null) {
      return const Text('لا توجد صورة للترخيص.');
    }
    return _PhotoView(load: () => AppScope.of(context).licensePhotoOf(vehicle));
  }
}

class _PhotoView extends StatefulWidget {
  const _PhotoView({required this.load});

  final Future<Uint8List?> Function() load;

  @override
  State<_PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<_PhotoView> {
  late final Future<Uint8List?> _future = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        final bytes = snap.data;
        if (snap.connectionState == ConnectionState.done && bytes == null) {
          return const Text('لا توجد صورة.');
        }
        if (bytes == null) {
          return const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('صورة الترخيص')),
                body: InteractiveViewer(
                  child: Center(child: Image.memory(bytes)),
                ),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(bytes, height: 200, fit: BoxFit.cover),
          ),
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
            if (vehicle.color.isNotEmpty) Text('اللون: ${vehicle.color}'),
            if (vehicle.ownerName.isNotEmpty)
              Text('المالك في الرخصة: ${vehicle.ownerName}'),
            if (vehicle.seats != null)
              Text('عدد الركاب في الرخصة: ${vehicle.seats}'),
            if (vehicle.chassisNo.isNotEmpty)
              Text('رقم الشاسيه: ${vehicle.chassisNo}'),
            Text(
              'الترخيص ساري حتى ${formatDate(context, vehicle.licenseExpires)}',
            ),
            const SizedBox(height: 8),
            LicensePhotoView(vehicle),
            VehiclePhotoStrip(paths: vehicle.photos),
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
