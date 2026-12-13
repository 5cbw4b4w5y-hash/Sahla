enum UserRole { customer, driver, admin }

class AppUser {
  const AppUser({
    required this.id,
    required this.role,
    required this.name,
    required this.phone,
    this.companyName,
  });

  final String id;
  final UserRole role;
  final String name;
  final String phone;

  /// Nur bei Reiseagenturen.
  final String? companyName;

  String get displayName =>
      companyName?.isNotEmpty == true ? companyName! : name;
}
