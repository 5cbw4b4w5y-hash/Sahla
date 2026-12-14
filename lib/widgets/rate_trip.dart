import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';

const starColor = Color(0xFFE0A800);

/// Fünf Sterne unter einer gebuchten Fahrt. Ein Tippen speichert.
class RateTrip extends StatefulWidget {
  const RateTrip({super.key, required this.requestId});

  final String requestId;

  @override
  State<RateTrip> createState() => _RateTripState();
}

class _RateTripState extends State<RateTrip> {
  int? _stars;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    AppScope.of(context).myRatingFor(widget.requestId).then((s) {
      if (mounted) setState(() => _stars = s);
    });
  }

  Future<void> _rate(int stars) async {
    setState(() {
      _stars = stars;
      _saving = true;
    });
    try {
      final messenger = ScaffoldMessenger.of(context);
      await AppScope.of(context).rateTrip(widget.requestId, stars);
      messenger.showSnackBar(const SnackBar(content: Text('تم حفظ التقييم')));
    } catch (_) {
      if (!mounted) return;
      setState(() => _stars = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يتم حفظ التقييم. حاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _stars != null;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            done ? 'تقييمك للرحلة' : 'كيف كانت الرحلة؟',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: Key('star-$i'),
                  iconSize: 36,
                  tooltip: '$i',
                  onPressed: done || _saving ? null : () => _rate(i),
                  icon: Icon(
                    i <= (_stars ?? 0) ? Icons.star : Icons.star_border,
                    color: starColor,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
