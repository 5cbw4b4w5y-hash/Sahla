import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Prüft, ob es eine neuere Testversion der Android-App gibt.
///
/// GitHub legt bei jedem Bau neben der APK eine kleine Datei
/// `version.json` ab, z. B. {"build": 12}. Die eigene Nummer bekommt
/// die App beim Bauen über `--dart-define=BUILD_NUMBER=12`.
class UpdateChecker {
  UpdateChecker({http.Client? client}) : _client = client ?? http.Client();

  static const _base =
      'https://github.com/5cbw4b4w5y-hash/Sahla/releases/download/testversion';

  /// Adresse der neuesten APK zum Herunterladen.
  static const downloadUrl = '$_base/siyaha-klein.apk';

  /// Eigene Baunummer; 0 bei lokalen Bauten (dann keine Prüfung).
  static const currentBuild = int.fromEnvironment('BUILD_NUMBER');

  final http.Client _client;

  /// `true`, wenn online eine neuere Version liegt.
  /// Fehler (kein Netz usw.) werden still ignoriert.
  Future<bool> isUpdateAvailable() async {
    if (kIsWeb || currentBuild == 0) return false;
    try {
      final response = await _client
          .get(Uri.parse('$_base/version.json'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return false;
      return isNewer(response.body, currentBuild);
    } catch (_) {
      return false;
    }
  }

  /// Liest {"build": N} und vergleicht mit der eigenen Nummer.
  @visibleForTesting
  static bool isNewer(String json, int current) {
    final data = jsonDecode(json);
    if (data is! Map || data['build'] is! int) return false;
    return (data['build'] as int) > current;
  }
}
