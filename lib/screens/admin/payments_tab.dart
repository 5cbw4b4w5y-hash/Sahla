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
                  reported ? 'دفع جديد' : 'تحويل للسائق',
                  tone: StatusTone.wait,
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
            const SizedBox(height: 12),
            if (reported)
              FilledButton(
                key: Key('confirm-${p.requestId}'),
                onPressed: () => backend.confirmPayment(p.requestId),
                child: const Text('تم استلام المبلغ'),
              )
            else if (tripDone)
              FilledButton(
                key: Key('payout-${p.requestId}'),
                onPressed: () => backend.markPaidOut(p.requestId),
                child: const Text('تم التحويل للسائق'),
              )
            else
              const Text('التحويل للسائق بعد الرحلة.'),
          ],
        ),
      ),
    );
  }
}
