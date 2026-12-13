import 'package:material_ui/material_ui.dart';

import '../models/trip_request.dart';
import 'formatting.dart';

/// Eckdaten einer Anfrage: Strecke, Zeit, Personen, Fahrzeug.
class RequestSummary extends StatelessWidget {
  const RequestSummary(this.request, {super.key, this.trailing});

  final TripRequest request;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${request.from} ← ${request.to}',
                style: theme.textTheme.titleLarge,
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 6),
        Text(formatDateTime(context, request.pickupAt)),
        Text(
          '${request.city.nameAr} · ${request.vehicleType.nameAr} · '
          '${request.passengers} ركاب',
          style: theme.textTheme.bodyMedium,
        ),
        if (request.notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(request.notes, style: theme.textTheme.bodyMedium),
          ),
      ],
    );
  }
}
