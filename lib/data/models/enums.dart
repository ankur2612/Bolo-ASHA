enum AppLanguage {
  hi('hi', 'hi-IN', 'hi_IN', 'हिंदी', 'Hindi'),
  kn('kn', 'kn-IN', 'kn_IN', 'ಕನ್ನಡ', 'Kannada'),
  mr('mr', 'mr-IN', 'mr_IN', 'मराठी', 'Marathi');

  const AppLanguage(
      this.code, this.ttsLocale, this.sttLocale, this.nativeName, this.englishName);
  final String code;
  final String ttsLocale;
  final String sttLocale;
  final String nativeName;
  final String englishName;

  static AppLanguage fromCode(String? code) =>
      AppLanguage.values.firstWhere((l) => l.code == code, orElse: () => AppLanguage.hi);
}

enum UserRole {
  asha,
  anm;

  static UserRole fromName(String? n) =>
      UserRole.values.firstWhere((r) => r.name == n, orElse: () => UserRole.asha);
}

enum BeneficiaryCategory {
  pregnancy,
  newborn,
  tb;

  static BeneficiaryCategory fromName(String? n) => BeneficiaryCategory.values
      .firstWhere((c) => c.name == n, orElse: () => BeneficiaryCategory.pregnancy);
}

enum VisitType {
  pregnancy,
  newborn,
  tb,
  vaccination,
  general;

  static VisitType fromName(String? n) =>
      VisitType.values.firstWhere((c) => c.name == n, orElse: () => VisitType.general);

  static VisitType forCategory(BeneficiaryCategory c) => switch (c) {
        BeneficiaryCategory.pregnancy => VisitType.pregnancy,
        BeneficiaryCategory.newborn => VisitType.newborn,
        BeneficiaryCategory.tb => VisitType.tb,
      };
}

enum SyncStatus {
  /// Saved on device, waiting for connectivity / backend.
  pending,

  /// Written to Cloud Firestore and acknowledged by the server.
  synced,

  /// Last attempt failed; will retry.
  failed,

  /// Demo mode without Firebase: record lives on this device only.
  demoLocal;

  static SyncStatus fromName(String? n) =>
      SyncStatus.values.firstWhere((c) => c.name == n, orElse: () => SyncStatus.pending);
}

enum RiskStatus {
  normal,
  high;

  static RiskStatus fromName(String? n) =>
      RiskStatus.values.firstWhere((c) => c.name == n, orElse: () => RiskStatus.normal);
}

/// Ordered lifecycle: index order is used for conflict resolution
/// (the more advanced status wins).
enum FollowupStatus {
  newCase,
  awaitingReview,
  acknowledged,
  scheduled,
  completed;

  static FollowupStatus fromName(String? n) => FollowupStatus.values
      .firstWhere((c) => c.name == n, orElse: () => FollowupStatus.newCase);

  bool get isOpen => this != FollowupStatus.completed;
}

/// Delivery of the ANM notification for an alert. We never claim
/// "delivered" unless the backend confirmed it.
enum DeliveryStatus {
  pending,
  delivered,
  failed,
  demoSimulated;

  static DeliveryStatus fromName(String? n) => DeliveryStatus.values
      .firstWhere((c) => c.name == n, orElse: () => DeliveryStatus.pending);
}

enum ConfirmationMethod { voice, tap }
