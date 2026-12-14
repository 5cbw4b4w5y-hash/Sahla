import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/payment.dart';
import '../../models/trip_request.dart';
import '../../widgets/async_view.dart';
import '../../widgets/rate_trip.dart';
import '../../widgets/request_summary.dart';
import '../../widgets/sign_out_button.dart';
import '../../widgets/status_chip.dart';
import 'new_request_screen.dart';
import 'request_offers_screen.dart';

/// Startseite der Reiseagentur: eigene Anfragen und „طلب جديد“.
class CustomerHomeScreen extends StatelessWidget {
  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('طلباتي'),
        automaticallyImplyLeading: false,
        actions: const [SignOutButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('newRequest'),
        icon: const Icon(Icons.add),
        label: const Text('طلب جديد'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NewRequestScreen()),
        ),
      ),
      body: AsyncView<List<TripRequest>>(
        load: backend.myRequests,
        builder: (context, requests) {
          if (requests.isEmpty) {
            return const EmptyNote(
              'لا توجد طلبات بعد. اضغط "طلب جديد" واكتب تفاصيل الرحلة، '
              'وسيرسل لك السائقون عروضهم.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [for (final r in requests) _RequestCard(request: r)],
          );
        },
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request});

  final TripRequest request;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RequestOffersScreen(requestId: request.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RequestSummary(
                request,
                trailing: switch (request.status) {
                  RequestStatus.booked => FutureBuilder(
                    future: backend.paymentFor(request.id),
                    builder: (context, snap) =>
                        snap.data?.status == PaymentStatus.due
                        ? const StatusChip('ادفع الآن', tone: StatusTone.wait)
                        : const StatusChip('تم الحجز', tone: StatusTone.good),
                  ),
                  RequestStatus.cancelled => const StatusChip(
                    'ملغي',
                    tone: StatusTone.bad,
                  ),
                  RequestStatus.open => FutureBuilder(
                    future: backend.offersFor(request.id),
                    builder: (context, snap) {
                      final n = snap.data?.length ?? 0;
                      return StatusChip(
                        n == 0 ? 'في انتظار العروض' : 'عروض: $n',
                        tone: n == 0 ? StatusTone.wait : StatusTone.neutral,
                      );
                    },
                  ),
                },
              ),
              if (request.status == RequestStatus.booked &&
                  !request.pickupAt.isAfter(backend.today()))
                RateTrip(requestId: request.id),
            ],
          ),
        ),
      ),
    );
  }
}
