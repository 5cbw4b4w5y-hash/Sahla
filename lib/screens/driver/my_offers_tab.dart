import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/offer.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/request_summary.dart';
import '../../widgets/status_chip.dart';

class MyOffersTab extends StatelessWidget {
  const MyOffersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<List<Offer>>(
      load: backend.myOffers,
      builder: (context, offers) {
        if (offers.isEmpty) {
          return const EmptyNote('لم ترسل أي عرض بعد.');
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
