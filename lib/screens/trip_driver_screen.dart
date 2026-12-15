import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../widgets/formatting.dart';

/// Fahrt über den Link aus WhatsApp, in der App geöffnet.
/// Gleiche Aufgabe wie die Seite fahrt.html: Start, Standort, Ende.
class TripDriverScreen extends StatefulWidget {
  const TripDriverScreen({super.key, required this.token});

  final String token;

  @override
  State<TripDriverScreen> createState() => _TripDriverScreenState();
}

class _TripDriverScreenState extends State<TripDriverScreen> {
  Map<String, dynamic>? _info;
  bool _loading = true;
  bool _running = false;
  bool _ended = false;
  String _status = '';
  StreamSubscription<Position>? _sub;
  DateTime _lastSent = DateTime(2000);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _info == null) _load();
  }

  Future<void> _load() async {
    try {
      final info = await AppScope.of(context).trackInfo(widget.token);
      if (!mounted) return;
      setState(() {
        _info = info;
        _loading = false;
        _ended = info?['ended'] == true;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      if (!mounted) return;
      setState(
        () => _status = 'لم يتم السماح بتحديد الموقع. فعّله من الإعدادات.',
      );
      return;
    }
    if (!mounted) return;
    final backend = AppScope.of(context);
    setState(() {
      _running = true;
      _status = 'جارٍ تحديد الموقع…';
    });
    _sub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 20,
          ),
        ).listen((pos) async {
          final now = DateTime.now();
          if (now.difference(_lastSent) < const Duration(seconds: 10)) return;
          _lastSent = now;
          try {
            await backend.trackUpdate(
              widget.token,
              lat: pos.latitude,
              lng: pos.longitude,
            );
            if (mounted) {
              setState(
                () => _status = 'الرحلة جارية. آخر تحديث ${formatTime(now)}',
              );
            }
          } catch (_) {
            if (mounted) {
              setState(() => _status = 'تعذر الإرسال، سنحاول مرة أخرى.');
            }
          }
        });
  }

  Future<void> _stop() async {
    final backend = AppScope.of(context);
    await _sub?.cancel();
    _sub = null;
    try {
      await backend.trackUpdate(widget.token, end: true);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _running = false;
      _ended = true;
      _status = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الرحلة')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : info == null
          ? const Center(child: Text('الرابط غير صحيح.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'من: ${info['from']}',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          'إلى: ${info['to']}',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          'الموعد: ${formatDateTime(context, DateTime.parse(info['pickup_at'] as String).toLocal())}',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_status.isNotEmpty)
                  Text(_status, style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                if (_ended && !_running)
                  const Text('انتهت هذه الرحلة.')
                else if (!_running)
                  FilledButton(
                    key: const Key('tripStart'),
                    onPressed: _start,
                    child: const Text('بدء الرحلة'),
                  )
                else ...[
                  OutlinedButton(
                    key: const Key('tripEnd'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(64),
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: _stop,
                    child: const Text('إنهاء الرحلة'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'اترك التطبيق مفتوحاً أثناء الرحلة. يتم إرسال موقعك '
                    'للشركة حتى تضغط "إنهاء الرحلة" فقط.',
                  ),
                ],
              ],
            ),
    );
  }
}
