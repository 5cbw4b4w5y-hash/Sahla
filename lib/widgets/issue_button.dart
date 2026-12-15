import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/payment.dart';

/// Agentur: Problem mit der Fahrt melden. Hält die Auszahlung an.
/// Möglich ab der Abholzeit bis 24 Stunden nach dem Ende der Fahrt.
class IssueButton extends StatelessWidget {
  const IssueButton({super.key, required this.payment});

  final Payment payment;

  Future<void> _report(BuildContext context) async {
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الإبلاغ عن مشكلة'),
        content: TextField(
          key: const Key('issueText'),
          controller: text,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'مثلاً: السائق لم يحضر'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            key: const Key('sendIssue'),
            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await AppScope.of(context).reportIssue(payment.requestId, text.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    final now = backend.today();
    final p = payment;
    if (p.issue != null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('أبلغت عن مشكلة. سنتواصل معك.'),
      );
    }
    final started =
        p.tripStartedAt != null ||
        (p.pickupAt != null && !p.pickupAt!.isAfter(now));
    if (p.status != PaymentStatus.confirmed ||
        !started ||
        !p.canReportIssue(now)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton.icon(
        key: const Key('reportIssue'),
        icon: const Icon(Icons.report_problem_outlined),
        label: const Text('الإبلاغ عن مشكلة في الرحلة'),
        onPressed: () => _report(context),
      ),
    );
  }
}
