import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/trip_contact.dart';
import 'formatting.dart';
import 'trip_link_button.dart';

/// Kontakt einer gebuchten Fahrt. Agentur: wer fährt, Fahrzeug, Kennzeichen.
/// Anbieter: die Agentur. Telefonnummern erst nach bestätigter Zahlung.
class TripContactCard extends StatelessWidget {
  const TripContactCard({
    super.key,
    required this.requestId,
    this.forProvider = false,
  });

  final String requestId;
  final bool forProvider;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return FutureBuilder<TripContact?>(
      future: backend.tripContact(requestId),
      builder: (context, snap) {
        final c = snap.data;
        if (c == null) return const SizedBox.shrink();
        return forProvider
            ? _Provider(contact: c)
            : Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _Customer(contact: c),
                ),
              );
      },
    );
  }
}

class _Customer extends StatelessWidget {
  const _Customer({required this.contact});

  final TripContact contact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = contact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('السائق', style: theme.textTheme.titleLarge),
        const SizedBox(height: 6),
        if (!c.paid)
          const Text('يظهر اسم السائق ورقمه بعد تأكيد الدفع.')
        else ...[
          Text(c.chauffeurName, style: theme.textTheme.titleMedium),
          Text(
            [
              c.vehicleModel,
              if (c.vehicleYear != null) 'موديل ${c.vehicleYear}',
              if (c.plate.isNotEmpty) 'لوحة ${c.plate}',
            ].join(' · '),
          ),
          if (c.providerName.isNotEmpty) Text('الشركة: ${c.providerName}'),
          _CallRow(phone: c.chauffeurPhone, keyPrefix: 'chauffeur'),
        ],
        _ChangeNote(contact: c),
      ],
    );
  }
}

class _Provider extends StatelessWidget {
  const _Provider({required this.contact});

  final TripContact contact;

  @override
  Widget build(BuildContext context) {
    final c = contact;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!c.paid)
            const Text('يظهر رقم العميل بعد تأكيد الدفع.')
          else ...[
            Text('العميل: ${c.customerName}'),
            _CallRow(phone: c.customerPhone, keyPrefix: 'customer'),
          ],
          _ChangeNote(contact: c),
        ],
      ),
    );
  }
}

/// Anrufen oder WhatsApp öffnen.
class _CallRow extends StatelessWidget {
  const _CallRow({required this.phone, required this.keyPrefix});

  final String phone;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    if (phone.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: Key('$keyPrefix-call'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              icon: const Icon(Icons.call),
              label: Text(westernDigits(phone)),
              onPressed: () => launchUrl(Uri.parse('tel:$phone')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              key: Key('$keyPrefix-whatsapp'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              icon: const Icon(Icons.chat),
              label: const Text('واتساب'),
              onPressed: () => launchUrl(
                Uri.parse('https://wa.me/${TripLinkButton.waNumber(phone)}'),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangeNote extends StatelessWidget {
  const _ChangeNote({required this.contact});

  final TripContact contact;

  @override
  Widget build(BuildContext context) {
    final reason = contact.lastChangeReason;
    final at = contact.lastChangeAt;
    if (reason == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'تم تغيير السيارة أو السائق'
        '${at == null ? '' : ' (${formatDateTime(context, at)})'}: $reason',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
