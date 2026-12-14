import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/payment.dart';
import 'formatting.dart';
import 'status_chip.dart';

/// Bezahlung einer gebuchten Fahrt für die Agentur.
/// Testphase: Überweisung per InstaPay oder Wallet, dann „تم الدفع“.
class PaymentCard extends StatelessWidget {
  const PaymentCard({super.key, required this.payment});

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('الدفع', style: theme.textTheme.titleLarge),
                ),
                switch (payment.status) {
                  PaymentStatus.due => const StatusChip(
                    'لم يتم الدفع',
                    tone: StatusTone.wait,
                  ),
                  PaymentStatus.reported => const StatusChip(
                    'في انتظار التأكيد',
                    tone: StatusTone.wait,
                  ),
                  PaymentStatus.confirmed => const StatusChip(
                    'تم استلام المبلغ',
                    tone: StatusTone.good,
                  ),
                },
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'المبلغ: ${formatPrice(payment.amount)}',
              style: theme.textTheme.titleMedium,
            ),
            if (payment.status == PaymentStatus.due) ...[
              const SizedBox(height: 4),
              const Text('الدفع قبل موعد الرحلة.'),
              const SizedBox(height: 12),
              _PayTargets(),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('reportPayment'),
                onPressed: () => _report(context),
                child: const Text('تم الدفع'),
              ),
            ],
            if (payment.status == PaymentStatus.reported)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('سنؤكد الاستلام بعد مراجعة التحويل.'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _report(BuildContext context) async {
    final result = await showModalBottomSheet<(PayMethod, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ReportSheet(),
    );
    if (result == null || !context.mounted) return;
    await AppScope.of(
      context,
    ).reportPayment(payment.requestId, method: result.$1, reference: result.$2);
  }
}

/// InstaPay-Adresse und Wallet-Nummer zum Kopieren.
class _PayTargets extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: AppScope.of(context).payInfo(),
      builder: (context, snap) {
        final info = snap.data;
        if (info == null) return const SizedBox.shrink();
        if (info.isEmpty) {
          return const Text('سنرسل لك بيانات التحويل على واتساب.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if ((info.instapay ?? '').startsWith('http'))
              OutlinedButton.icon(
                key: const Key('instapayLink'),
                icon: const Icon(Icons.open_in_new),
                label: const Text('الدفع عبر إنستاباي'),
                onPressed: () => launchUrl(
                  Uri.parse(info.instapay!),
                  mode: LaunchMode.externalApplication,
                ),
              )
            else if ((info.instapay ?? '').isNotEmpty)
              _CopyRow(label: PayMethod.instapay.label, value: info.instapay!),
            if ((info.wallet ?? '').isNotEmpty)
              _CopyRow(label: PayMethod.wallet.label, value: info.wallet!),
          ],
        );
      },
    );
  }
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(
        value,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.end,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      trailing: IconButton(
        tooltip: 'نسخ',
        icon: const Icon(Icons.copy),
        onPressed: () {
          Clipboard.setData(ClipboardData(text: value));
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('تم النسخ')));
        },
      ),
    );
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  var _method = PayMethod.instapay;
  final _reference = TextEditingController();

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('طريقة الدفع', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SegmentedButton<PayMethod>(
            segments: [
              for (final m in PayMethod.values)
                ButtonSegment(value: m, label: Text(m.label)),
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() => _method = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('paymentReference'),
            controller: _reference,
            decoration: const InputDecoration(
              labelText: 'رقم العملية (اختياري)',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('confirmReport'),
            onPressed: () =>
                Navigator.of(context).pop((_method, _reference.text.trim())),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
  }
}
