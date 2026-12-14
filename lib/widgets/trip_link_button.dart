import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/offer.dart';

/// Anbieter: Link zur Live-Verfolgung. Fährt er selbst, öffnet er die Seite
/// direkt; sonst geht der Link per WhatsApp an den gewählten Fahrer.
class TripLinkButton extends StatelessWidget {
  const TripLinkButton({super.key, required this.offer});

  final Offer offer;

  /// 01xxxxxxxxx → 201xxxxxxxxx für wa.me.
  static String waNumber(String phone) =>
      phone.startsWith('0') ? '20${phone.substring(1)}' : phone;

  Future<void> _go(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final link = await AppScope.of(context).trackingLink(offer.requestId);
      final Uri uri;
      if (offer.chauffeurIsSelf || offer.chauffeurPhone.isEmpty) {
        uri = Uri.parse(link);
      } else {
        final text =
            'رابط الرحلة من تطبيق سياحة. افتحه قبل التحرك واضغط "بدء الرحلة":\n'
            '$link';
        uri = Uri.parse(
          'https://wa.me/${waNumber(offer.chauffeurPhone)}'
          '?text=${Uri.encodeComponent(text)}',
        );
      }
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('تعذر إنشاء الرابط. حاول مرة أخرى.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final self = offer.chauffeurIsSelf || offer.chauffeurPhone.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        key: Key('tripLink-${offer.id}'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        icon: Icon(self ? Icons.navigation : Icons.send),
        label: Text(
          self
              ? 'بدء تتبع الرحلة'
              : 'إرسال رابط الرحلة إلى ${offer.chauffeurName}',
        ),
        onPressed: () => _go(context),
      ),
    );
  }
}
