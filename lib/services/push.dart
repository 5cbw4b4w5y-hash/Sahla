import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../backend/backend.dart';

/// Werte aus google-services.json (Firebase im Cloud-Projekt siyaha-play).
/// Nicht geheim, sie stehen in jeder App. Leer: Push ist aus.
const _apiKey = 'AIzaSyCyaNJxNxr20xso7zO4ccRJ673vP0XgYBU';
const _appId = '1:847352318174:android:e0bb32eb7f09a4a991da4f';
const _senderId = '847352318174';
const _projectId = 'vernal-tiger-518522-v4';

/// Push-Benachrichtigungen über Firebase Cloud Messaging.
/// Ist die App offen, zeigt sie Hinweise schon selbst (Realtime),
/// deshalb werden Nachrichten im Vordergrund hier nicht angezeigt.
class Push {
  Push._();

  static bool get available =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _apiKey.isNotEmpty;

  static String? _token;
  static String? _userId;
  static StreamSubscription<String>? _refresh;

  /// Nach dem Anmelden aufrufen; meldet das Gerät für den Nutzer an.
  static Future<void> register(Backend backend) async {
    final user = backend.currentUser;
    if (!available || user == null || _userId == user.id) return;
    _userId = user.id;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: _apiKey,
            appId: _appId,
            messagingSenderId: _senderId,
            projectId: _projectId,
          ),
        );
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await _refresh?.cancel();
      // register() bräuchte einen Schalter im AndroidManifest, der in den
      // ausgelieferten Versionen (bis 104) fehlt. getToken geht ohne.
      // ignore: deprecated_member_use
      _refresh = messaging.onTokenRefresh.listen(
        (t) => _save(backend, t).catchError(
          (Object e) => debugPrint('Push-Token nicht gespeichert: $e'),
        ),
      );
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null) await _save(backend, token);
    } catch (e) {
      _userId = null;
      debugPrint('Push nicht verfügbar: $e');
    }
  }

  static Future<void> _save(Backend backend, String token) async {
    _token = token;
    await backend.registerPushToken(token);
  }

  /// Vor dem Abmelden: dieses Gerät bekommt keine Nachrichten mehr.
  static Future<void> unregister(Backend backend) async {
    final t = _token;
    _userId = null;
    if (t == null) return;
    try {
      await backend.removePushToken(t);
    } catch (_) {}
  }
}
