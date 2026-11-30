import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_config.dart';

/// Initialises Firebase only when configuration is supplied through
/// --dart-define(-from-file). Without it the app runs in fully local DEMO
/// mode — it never pretends to be connected.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool isReady = false;
  static String? error;

  static Future<void> init() async {
    if (!AppConfig.firebaseConfigured) return;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: AppConfig.firebaseApiKey,
          appId: kIsWeb ? AppConfig.firebaseWebAppId : AppConfig.firebaseAndroidAppId,
          messagingSenderId: AppConfig.firebaseMessagingSenderId,
          projectId: AppConfig.firebaseProjectId,
          storageBucket:
              AppConfig.firebaseStorageBucket.isEmpty ? null : AppConfig.firebaseStorageBucket,
          authDomain: AppConfig.firebaseAuthDomain.isEmpty ? null : AppConfig.firebaseAuthDomain,
          measurementId:
              AppConfig.firebaseMeasurementId.isEmpty ? null : AppConfig.firebaseMeasurementId,
        ),
      );

      if (AppConfig.useEmulators) {
        final h = AppConfig.emulatorHost;
        await FirebaseAuth.instance.useAuthEmulator(h, 9099);
        FirebaseFirestore.instance.useFirestoreEmulator(h, 8080);
        FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion)
            .useFunctionsEmulator(h, 5001);
        await FirebaseStorage.instance.useStorageEmulator(h, 9199);
      }

      // Offline persistence: cached beneficiaries + queued writes survive
      // restarts. (Our own Hive queue is the source of truth for unsynced
      // confirmed visits; this is a second safety net.)
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: 40 * 1024 * 1024,
      );

      if (!AppConfig.useEmulators) {
        await FirebaseAppCheck.instance.activate(
          providerAndroid:
              kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
          providerWeb: AppConfig.appCheckWebSiteKey.isNotEmpty
              ? ReCaptchaV3Provider(AppConfig.appCheckWebSiteKey)
              : null,
        );
      }

      if (!kIsWeb) {
        FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
        PlatformDispatcher.instance.onError = (e, s) {
          FirebaseCrashlytics.instance.recordError(e, s, fatal: true);
          return true;
        };
      }
      isReady = true;
    } catch (e) {
      error = '$e';
      isReady = false;
      debugPrint('Firebase init failed, continuing in local mode: $e');
    }
  }

  /// Analytics events carry NO health data and NO names — only coarse,
  /// non-identifying usage counters.
  static Future<void> logEvent(String name, [Map<String, Object>? params]) async {
    if (!isReady) return;
    try {
      await FirebaseAnalytics.instance.logEvent(name: name, parameters: params);
    } catch (_) {}
  }

  /// Registers this device for ANM alerts (FCM). Token stored on the user doc.
  static Future<void> registerMessaging(String uid) async {
    if (!isReady) return;
    try {
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      // getToken is deprecated in favour of FID-based register(); FCM
      // tokens remain supported by Admin SDK sendEachForMulticast.
      // ignore: deprecated_member_use
      final token = await m.getToken();
      if (token != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'fcm_tokens': FieldValue.arrayUnion([token]),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('FCM registration skipped: $e');
    }
  }
}
