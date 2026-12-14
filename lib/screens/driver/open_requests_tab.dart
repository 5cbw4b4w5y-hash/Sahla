import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../backend/memory_backend.dart';
import '../../models/offer.dart';
import '../../models/trip_request.dart';
import '../../models/vehicle.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/request_summary.dart';

/// Offene Anfragen, die zu einem freigegebenen Fahrzeug des Fahrers passen.
class OpenRequestsTab extends StatelessWidget {
  const OpenRequestsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<(List<TripRequest>, List<Vehicle>)>(
      load: () async =>
          (await backend.openRequestsForDriver(), await backend.myVehicles()),
      builder: (context, data) {
        final (requests, vehicles) = data;
        final today = backend.today();
        final working = vehicles.where((v) => v.canWork(today)).toList();
        if (working.isEmpty) {
          return const EmptyNote(
            'لا توجد سيارة جاهزة للعمل. أضف سيارتك من "سياراتي"، '
            'وبعد مراجعتها تظهر لك الطلبات هنا.',
          );
        }
        if (requests.isEmpty) {
          return const EmptyNote('لا توجد طلبات جديدة لسياراتك الآن.');
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final r in requests)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RequestSummary(r),
                      Text(
                        r.customerName,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: Key('offer-${r.id}'),
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => AppScopeBridge(
                            from: context,
                            child: _OfferSheet(
                              request: r,
                              vehicles: working
                                  .where((v) => MemoryBackend.fitsRequest(v, r))
                                  .toList(),
                            ),
                          ),
                        ),
                        child: const Text('تقديم عرض'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Bottom-Sheets liegen außerhalb des AppScope-Baums nicht immer;
/// dieses Widget reicht das Backend sicher weiter.
class AppScopeBridge extends StatelessWidget {
  const AppScopeBridge({super.key, required this.from, required this.child});

  final BuildContext from;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      AppScope(backend: AppScope.of(from), child: child);
}

class _OfferSheet extends StatefulWidget {
  const _OfferSheet({required this.request, required this.vehicles});

  final TripRequest request;
  final List<Vehicle> vehicles;

  @override
  State<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<_OfferSheet> {
  final _price = TextEditingController();
  late Vehicle _vehicle = widget.vehicles.first;
  bool _busy = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  int? get _priceValue => int.tryParse(_price.text);

  Future<void> _send() async {
    final price = _priceValue;
    if (price == null || price <= 0) return;
    setState(() => _busy = true);
    await AppScope.of(context).sendOffer(
      requestId: widget.request.id,
      vehicleId: _vehicle.id,
      driverPrice: price,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price = _priceValue;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('عرضك', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          if (widget.vehicles.length > 1)
            DropdownButtonFormField<Vehicle>(
              initialValue: _vehicle,
              decoration: const InputDecoration(labelText: 'السيارة'),
              items: [
                for (final v in widget.vehicles)
                  DropdownMenuItem(
                    value: v,
                    child: Text('${v.model} ${v.year}'),
                  ),
              ],
              onChanged: (v) => setState(() => _vehicle = v!),
            )
          else
            Text('السيارة: ${_vehicle.model} ${_vehicle.year}'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('price'),
            controller: _price,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: digitInput,
            decoration: const InputDecoration(
              labelText: 'سعرك بالجنيه',
              suffixText: 'جنيه',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          if (price != null && price > 0)
            Text(
              commissionPercent == 0
                  ? 'العميل يرى ${formatPrice(price)}، وتحصل على المبلغ كاملاً.'
                  : 'العميل يرى ${formatPrice(customerPriceFor(price))} '
                        '(شامل عمولة التطبيق $commissionPercent٪). '
                        'أنت تحصل على ${formatPrice(price)}.',
              style: theme.textTheme.bodyMedium,
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('sendOffer'),
            onPressed: _busy || price == null || price <= 0 ? null : _send,
            child: const Text('إرسال العرض'),
          ),
        ],
      ),
    );
  }
}
