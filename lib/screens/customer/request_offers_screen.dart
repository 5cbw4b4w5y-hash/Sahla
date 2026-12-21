import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/offer.dart';
import '../../models/payment.dart';
import '../../models/trip_request.dart';
import '../../theme/app_colors.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/issue_button.dart';
import '../../widgets/payment_card.dart';
import '../../widgets/tracking_card.dart';
import '../../widgets/trip_contact_card.dart';
import '../../widgets/vehicle_photos.dart';
import '../../widgets/rate_trip.dart';
import '../../widgets/request_summary.dart';
import '../../widgets/status_chip.dart';

/// Eine Anfrage mit allen Angeboten. Die Agentur wählt eines aus.
class RequestOffersScreen extends StatelessWidget {
  const RequestOffersScreen({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('العروض')),
      body: AsyncView<(TripRequest?, List<Offer>, Payment?)>(
        load: () async => (
          await backend.requestById(requestId),
          await backend.offersFor(requestId),
          await backend.paymentFor(requestId),
        ),
        builder: (context, data) {
          final (request, offers, payment) = data;
          if (request == null) return const EmptyNote('الطلب غير موجود');
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: RequestSummary(request),
                ),
              ),
              const SizedBox(height: 8),
              if (payment != null) PaymentCard(payment: payment),
              if (request.status == RequestStatus.booked)
                TripContactCard(requestId: request.id),
              if (request.status == RequestStatus.booked)
                TrackingCard(requestId: request.id),
              if (payment != null) IssueButton(payment: payment),
              if (offers.isEmpty)
                const EmptyNote('لم تصل عروض بعد. سيظهر هنا كل عرض يرسله سائق.')
              else
                for (final o in offers)
                  _OfferCard(
                    offer: o,
                    canChoose: request.status == RequestStatus.open,
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.canChoose});

  final Offer offer;
  final bool canChoose;

  Future<void> _choose(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحجز'),
        content: Text(
          '${offer.driverName}، ${offer.vehicleModel}\n'
          'السعر: ${formatPrice(offer.customerPrice)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await AppScope.of(context).acceptOffer(offer.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rating = offer.ratingAverage;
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
                    offer.driverName,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Text(
                  formatPrice(offer.customerPrice),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.star, size: 20, color: starColor),
                const SizedBox(width: 4),
                Text(
                  rating == null
                      ? 'لا توجد تقييمات بعد'
                      : '${rating.toStringAsFixed(1)} '
                            '(${offer.ratingCount} تقييم)',
                ),
              ],
            ),
            Text(
              '${offer.vehicleModel} موديل ${offer.vehicleYear}',
              style: theme.textTheme.bodyMedium,
            ),
            VehiclePhotoStrip(paths: offer.vehiclePhotos),
            const SizedBox(height: 12),
            switch (offer.status) {
              OfferStatus.accepted => const Align(
                alignment: AlignmentDirectional.centerStart,
                child: StatusChip('تم اختياره', tone: StatusTone.good),
              ),
              OfferStatus.rejected => const Align(
                alignment: AlignmentDirectional.centerStart,
                child: StatusChip('لم يتم اختياره'),
              ),
              OfferStatus.pending when canChoose => FilledButton(
                key: Key('choose-${offer.id}'),
                onPressed: () => _choose(context),
                child: const Text('اختيار هذا العرض'),
              ),
              OfferStatus.pending => const SizedBox.shrink(),
            },
          ],
        ),
      ),
    );
  }
}
