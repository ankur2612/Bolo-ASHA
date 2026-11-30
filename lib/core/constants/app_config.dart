/// Environment-based configuration.
///
/// Values are supplied at build time with
///   flutter run --dart-define-from-file=env/dev.json
/// No secret keys live here: Firebase web/app config values are public
/// identifiers, and AI provider keys exist ONLY in Cloud Functions secrets.
class AppConfig {
  AppConfig._();

  static const String environment =
      String.fromEnvironment('APP_ENV', defaultValue: 'demo');

  // ---- Firebase (public identifiers, not secrets) ----
  static const String firebaseApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String firebaseMessagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String firebaseStorageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const String firebaseAuthDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const String firebaseAndroidAppId =
      String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const String firebaseWebAppId =
      String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const String firebaseMeasurementId =
      String.fromEnvironment('FIREBASE_MEASUREMENT_ID');
  static const String functionsRegion =
      String.fromEnvironment('FUNCTIONS_REGION', defaultValue: 'asia-south1');

  /// reCAPTCHA v3 site key for App Check on web (public).
  static const String appCheckWebSiteKey =
      String.fromEnvironment('APP_CHECK_WEB_SITE_KEY');

  /// When true, connect to the local Firebase Emulator Suite.
  static const bool useEmulators =
      bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static const String emulatorHost =
      String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');

  static bool get firebaseConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseProjectId.isNotEmpty &&
      (firebaseAndroidAppId.isNotEmpty || firebaseWebAppId.isNotEmpty);

  static bool get isProduction => environment == 'prod';
}
