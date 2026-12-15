import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/trip_position.dart';
import '../theme/app_colors.dart';
import 'formatting.dart';

/// Agentur: wo ist das Auto? Lädt alle 15 Sekunden neu, solange offen.
class TrackingCard extends StatefulWidget {
  const TrackingCard({super.key, required this.requestId});

  final String requestId;

  @override
  State<TrackingCard> createState() => _TrackingCardState();
}

class _TrackingCardState extends State<TrackingCard> {
  TripPosition? _pos;
  Timer? _timer;
  final _map = MapController();
  bool _mapReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null) return;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await AppScope.of(context).tripPosition(widget.requestId);
      if (!mounted) return;
      setState(() => _pos = p);
      if (_mapReady && p != null && p.hasPosition) {
        _map.move(LatLng(p.lat!, p.lng!), _map.camera.zoom);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = _pos;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('مكان السيارة', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            if (p == null || !p.started)
              const Text('ستظهر السيارة على الخريطة عندما يبدأ السائق الرحلة.')
            else if (p.ended)
              const Text('انتهت الرحلة.')
            else if (!p.hasPosition)
              const Text('بدأت الرحلة. في انتظار أول موقع.')
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 260,
                  child: FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: LatLng(p.lat!, p.lng!),
                      initialZoom: 15,
                      onMapReady: () => _mapReady = true,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.siyaha.app',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(p.lat!, p.lng!),
                            width: 44,
                            height: 44,
                            child: const Icon(
                              Icons.directions_car,
                              color: AppColors.primary,
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                      SimpleAttributionLayer(
                        builder: (_) => const Text('© OpenStreetMap'),
                      ),
                    ],
                  ),
                ),
              ),
              if (p.updatedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'آخر تحديث ${formatDateTime(context, p.updatedAt!)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
