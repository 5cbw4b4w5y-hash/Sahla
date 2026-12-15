import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/payment.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/status_chip.dart';

/// Verwaltung: gemeldete Zahlungen bestätigen, nach der Fahrt den Fahrer
/// auszahlen und abhaken.
class PaymentsTab extends StatelessWidget {
  const PaymentsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<List<Payment>>(
      load: backend.openPayments,
      builder: (context, payments) {
        if (payments.isEmpty) {
          return const EmptyNote('لا توجد مدفوعات تحتاج إجراء.');
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [for (final p in payments) _PaymentCard(p)],
        );
      },
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard(this.payment);

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    final theme = Theme.of(context);
    final p = payment;
    final reported = p.status == PaymentStatus.reported;
    final now = backend.today();
    final tripDone =
        p.pickupAt == null || !p.pickupAt!.isAfter(backend.today());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.customerName,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                StatusChip(
                  reported
                      ? 'دفع جديد'
                      : p.issue != null
                      ? 'مشكلة'
                      : p.readyForPayout(now)
                      ? 'جاهز للتحويل'
                      : 'في الانتظار',
                  tone: p.issue != null
                      ? StatusTone.bad
                      : p.readyForPayout(now)
                      ? StatusTone.good
                      : StatusTone.wait,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('المبلغ: ${formatPrice(p.amount)}'),
            if (p.method != null) Text('الطريقة: ${p.method!.label}'),
            if ((p.reference ?? '').isNotEmpty)
              Text('رقم العملية: ${p.reference}'),
            if (p.pickupAt != null)
              Text('موعد الرحلة: ${formatDateTime(context, p.pickupAt!)}'),
            const Divider(height: 20),
            Text('السائق: ${p.driverName} (${p.driverPhone})'),
            Text('مستحق للسائق: ${formatPrice(p.driverAmount)}'),
            const SizedBox(height: 8),
            _TripProof(p),
            const SizedBox(height: 12),
            if (reported)
              FilledButton(
                key: Key('confirm-${p.requestId}'),
                onPressed: () => backend.confirmPayment(p.requestId),
                child: const Text('تم استلام المبلغ'),
              )
            else if (p.issue != null) ...[
              Text(
                'الشركة أبلغت عن مشكلة: ${p.issue}',
                style: TextStyle(color: theme.colorScheme.error),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: Key('payoutAnyway-${p.requestId}'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () => backend.markPaidOut(p.requestId),
                child: const Text('تم حل المشكلة والتحويل للسائق'),
              ),
            ] else if (p.readyForPayout(now))
              FilledButton(
                key: Key('payout-${p.requestId}'),
                onPressed: () => backend.markPaidOut(p.requestId),
                child: const Text('تم التحويل للسائق'),
              )
            else if (p.releaseAt != null)
              Text(
                'جاهز للتحويل ${formatDateTime(context, p.releaseAt!)} '
                'إذا لم تبلغ الشركة عن مشكلة.',
              )
            else if (tripDone) ...[
              const Text('لم يتم تسجيل بداية ونهاية الرحلة عبر الرابط.'),
              const SizedBox(height: 8),
              OutlinedButton(
                key: Key('payoutManual-${p.requestId}'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () => backend.markPaidOut(p.requestId),
                child: const Text('تأكدت من الرحلة، تم التحويل'),
              ),
            ] else
              const Text('التحويل للسائق بعد الرحلة.'),
          ],
        ),
      ),
    );
  }
}

/// Nachweis der Fahrt aus dem Link des Fahrers.
class _TripProof extends StatelessWidget {
  const _TripProof(this.payment);

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    if (p.tripStartedAt == null) {
      return const Text('الرحلة: لم تبدأ عبر الرابط بعد.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('بدأت: ${formatDateTime(context, p.tripStartedAt!)}'),
        Text(
          p.tripEndedAt == null
              ? 'لم تنته بعد'
              : 'انتهت: ${formatDateTime(context, p.tripEndedAt!)}',
        ),
        Text('نقاط المسار المسجلة: ${p.routePoints}'),
      ],
    );
  }
}
