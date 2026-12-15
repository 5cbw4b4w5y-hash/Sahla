/// Letzte Position einer laufenden Fahrt (Live-Karte).
class TripPosition {
  const TripPosition({
    required this.started,
    required this.ended,
    this.lat,
    this.lng,
    this.updatedAt,
    this.startedAt,
  });

  final DateTime? startedAt;

  final bool started;
  final bool ended;
  final double? lat;
  final double? lng;
  final DateTime? updatedAt;

  bool get hasPosition => lat != null && lng != null;
  bool get running => started && !ended;
}

/// Seite für den Fahrer (GitHub Pages, ohne Konto).
const trackingPageUrl = 'https://5cbw4b4w5y-hash.github.io/Sahla/fahrt.html';
