/// Städte, in denen die App laufen soll.
/// Zum Start ist nur Luxor freigeschaltet (Testphase).
enum City {
  luxor(nameAr: 'الأقصر', isActive: true),
  aswan(nameAr: 'أسوان', isActive: false),
  hurghada(nameAr: 'الغردقة', isActive: false),
  cairo(nameAr: 'القاهرة', isActive: false),
  sharmElSheikh(nameAr: 'شرم الشيخ', isActive: false);

  const City({required this.nameAr, required this.isActive});

  final String nameAr;
  final bool isActive;
}
