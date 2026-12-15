import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../backend/backend.dart';

/// Werte aus google-services.json (Firebase-Projekt „siyaha“).
/// Nicht geheim, sie stehen in jeder App. Leer: Push ist aus.
const _apiKey = '';
const _appId = '';
const _senderId = '';
const _projectId = '';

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
      _refresh = messaging.onRegistered.listen((t) {
        _token = t;
        backend.registerPushToken(t);
      });
      await messaging.register();
    } catch (e) {
      _userId = null;
      debugPrint('Push nicht verfügbar: $e');
    }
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
