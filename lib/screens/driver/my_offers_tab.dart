import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/offer.dart';
import '../../models/payment.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/rate_trip.dart';
import '../../widgets/request_summary.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/trip_contact_card.dart';
import '../../widgets/trip_link_button.dart';
import 'change_offer_sheet.dart';

class MyOffersTab extends StatelessWidget {
  const MyOffersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<List<Offer>>(
      load: backend.myOffers,
      builder: (context, offers) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _MyRating(),
            if (offers.isEmpty) const EmptyNote('لم ترسل أي عرض بعد.'),
            for (final o in offers)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FutureBuilder(
                    future: backend.requestById(o.requestId),
                    builder: (context, snap) {
                      final r = snap.data;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (r != null)
                            RequestSummary(
                              r,
                              trailing: switch (o.status) {
                                OfferStatus.accepted => const StatusChip(
                                  'تم قبوله',
                                  tone: StatusTone.good,
                                ),
                                OfferStatus.rejected => const StatusChip(
                                  'لم يتم اختياره',
                                ),
                                OfferStatus.pending => const StatusChip(
                                  'في انتظار العميل',
                                  tone: StatusTone.wait,
                                ),
                              },
                            ),
                          const SizedBox(height: 6),
                          Text('سعرك: ${formatPrice(o.driverPrice)}'),
                          if (o.status == OfferStatus.accepted) ...[
                            _PayoutLine(requestId: o.requestId),
                            TripContactCard(
                              requestId: o.requestId,
                              forProvider: true,
                            ),
                            TripLinkButton(offer: o),
                            if (r != null)
                              ChangeOfferButton(offer: o, request: r),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Eigene Bewertung des Fahrers, oben über den Angeboten.
class _MyRating extends StatelessWidget {
  const _MyRating();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: AppScope.of(context).myDriverRating(),
      builder: (context, snap) {
        final r = snap.data;
        if (r == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Row(
            children: [
              const Icon(Icons.star, color: starColor),
              const SizedBox(width: 6),
              Text(
                r.average == null
                    ? 'لا توجد تقييمات بعد'
                    : 'تقييمك ${r.average!.toStringAsFixed(1)} '
                          '(${r.count} تقييم)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Stand der Zahlung für den Fahrer: Agentur gezahlt, an mich ausgezahlt.
class _PayoutLine extends StatelessWidget {
  const _PayoutLine({required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: AppScope.of(context).paymentFor(requestId),
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        final (text, tone) = p.paidOut
            ? ('تم تحويل مستحقاتك', StatusTone.good)
            : p.status == PaymentStatus.confirmed
            ? ('الشركة دفعت، التحويل لك بعد الرحلة', StatusTone.neutral)
            : ('الشركة لم تدفع بعد', StatusTone.wait);
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: StatusChip(text, tone: tone),
          ),
        );
      },
    );
  }
}
