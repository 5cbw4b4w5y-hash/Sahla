import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../backend/backend.dart';
import '../../data/service_kind.dart';
import '../../models/chauffeur.dart';
import '../../models/offer.dart';
import '../../models/trip_request.dart';
import '../../models/vehicle.dart';

/// Anbieter: nach der Buchung anderes Fahrzeug oder anderen Fahrer einsetzen.
/// Nur gleiche oder größere Klasse; Lizenz und Führerschein müssen am
/// Fahrttag gültig sein. Die Agentur bekommt eine Nachricht.
class ChangeOfferButton extends StatelessWidget {
  const ChangeOfferButton({
    super.key,
    required this.offer,
    required this.request,
  });

  final Offer offer;
  final TripRequest request;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    if (request.service != ServiceKind.transport ||
        request.pickupAt.isBefore(backend.today())) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton.icon(
        key: Key('changeOffer-${offer.id}'),
        icon: const Icon(Icons.swap_horiz),
        label: const Text('تغيير السيارة أو السائق'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => AppScope(
            backend: backend,
            child: _ChangeSheet(
              backend: backend,
              offer: offer,
              request: request,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChangeSheet extends StatefulWidget {
  const _ChangeSheet({
    required this.backend,
    required this.offer,
    required this.request,
  });

  final Backend backend;
  final Offer offer;
  final TripRequest request;

  @override
  State<_ChangeSheet> createState() => _ChangeSheetState();
}

class _ChangeSheetState extends State<_ChangeSheet> {
  final _reason = TextEditingController();
  late final Future<(List<Vehicle>, List<Chauffeur>)> _data;
  String? _vehicleId;
  String? _chauffeurId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _vehicleId = widget.offer.vehicleId;
    _chauffeurId = widget.offer.chauffeurId;
    _data = _load();
  }

  Future<(List<Vehicle>, List<Chauffeur>)> _load() async =>
      (await widget.backend.myVehicles(), await widget.backend.myChauffeurs());

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    if (_reason.text.trim().isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('اكتب سبب التغيير')));
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.backend.changeOffer(
        widget.request.id,
        vehicleId: _vehicleId,
        chauffeurId: _chauffeurId,
        reason: _reason.text.trim(),
      );
      nav.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('تم التغيير وإبلاغ العميل')),
      );
    } catch (e) {
      final text = e.toString();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            text.contains('downgrade')
                ? 'لا يمكن اختيار سيارة أصغر من المطلوبة'
                : text.contains('started')
                ? 'بدأت الرحلة بالفعل'
                : 'لا يمكن هذا التغيير. تأكد من صلاحية الرخص.',
          ),
        ),
      );
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.request.pickupAt;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: FutureBuilder(
        future: _data,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final (vehicles, chauffeurs) = snap.data!;
          final current = vehicles
              .where((v) => v.id == widget.offer.vehicleId)
              .firstOrNull;
          final minIndex = [
            widget.request.vehicleType?.index ?? 0,
            current?.type.index ?? 0,
          ].reduce((a, b) => a > b ? a : b);
          // Gleiche oder größere Klasse, freigegeben, am Fahrttag gültig.
          final okVehicles = vehicles
              .where((v) => v.type.index >= minIndex && v.canWork(day))
              .toList();
          final vehicle = okVehicles
              .where((v) => v.id == _vehicleId)
              .firstOrNull;
          final okChauffeurs = vehicle == null
              ? <Chauffeur>[]
              : chauffeurs.where((c) => c.canDrive(vehicle.type, day)).toList();
          final chauffeurId = okChauffeurs.any((c) => c.id == _chauffeurId)
              ? _chauffeurId
              : null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تغيير السيارة أو السائق',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text('يمكن اختيار سيارة مماثلة أو أكبر فقط.'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('changeVehicle'),
                initialValue: vehicle?.id,
                decoration: const InputDecoration(labelText: 'السيارة'),
                items: [
                  for (final v in okVehicles)
                    DropdownMenuItem(
                      value: v.id,
                      child: Text('${v.type.nameAr} · ${v.model} · ${v.plate}'),
                    ),
                ],
                onChanged: (id) => setState(() => _vehicleId = id),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('changeChauffeur-$_vehicleId'),
                initialValue: chauffeurId,
                decoration: const InputDecoration(labelText: 'السائق'),
                items: [
                  for (final c in okChauffeurs)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (id) => setState(() => _chauffeurId = id),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('changeReason'),
                controller: _reason,
                decoration: const InputDecoration(
                  labelText: 'سبب التغيير',
                  hintText: 'مثال: عطل في السيارة',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('saveChange'),
                onPressed: _busy || vehicle == null || chauffeurId == null
                    ? null
                    : _save,
                child: const Text('حفظ وإبلاغ العميل'),
              ),
            ],
          );
        },
      ),
    );
  }
}
