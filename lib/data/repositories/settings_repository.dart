import '../../domain/models.dart';
import '../db/database.dart';

/// App-wide preferences (defaults for new loans, language, lock options).
class AppSettingsData {
  final RateMode defaultRateMode;
  final InterestType defaultInterestType;
  final CompoundFrequency defaultCompoundFrequency;
  final bool defaultCompoundExemption;
  final Rounding defaultRounding;

  /// 'en' or 'hi'.
  final String language;
  final bool biometricEnabled;

  const AppSettingsData({
    this.defaultRateMode = RateMode.monthlyRupees,
    this.defaultInterestType = InterestType.simple,
    this.defaultCompoundFrequency = CompoundFrequency.yearly,
    this.defaultCompoundExemption = false,
    this.defaultRounding = Rounding.none,
    this.language = 'en',
    this.biometricEnabled = false,
  });

  static const keyRateMode = 'default_rate_mode';
  static const keyInterestType = 'default_interest_type';
  static const keyFrequency = 'default_compound_frequency';
  static const keyExemption = 'default_compound_exemption';
  static const keyRounding = 'default_rounding';
  static const keyLanguage = 'language';
  static const keyBiometric = 'biometric_enabled';

  static const allKeys = [
    keyRateMode,
    keyInterestType,
    keyFrequency,
    keyExemption,
    keyRounding,
    keyLanguage,
    keyBiometric,
  ];

  factory AppSettingsData.fromMap(Map<String, String> m) {
    T parse<T>(String key, T Function(String) f, T fallback) {
      final v = m[key];
      if (v == null) return fallback;
      try {
        return f(v);
      } catch (_) {
        return fallback;
      }
    }

    const d = AppSettingsData();
    return AppSettingsData(
      defaultRateMode: parse(keyRateMode, RateMode.fromCode, d.defaultRateMode),
      defaultInterestType: parse(keyInterestType, InterestType.fromCode, d.defaultInterestType),
      defaultCompoundFrequency: parse(keyFrequency, CompoundFrequency.fromCode, d.defaultCompoundFrequency),
      defaultCompoundExemption: m[keyExemption] == 'true',
      defaultRounding: parse(keyRounding, Rounding.fromCode, d.defaultRounding),
      language: m[keyLanguage] == 'hi' ? 'hi' : 'en',
      biometricEnabled: m[keyBiometric] == 'true',
    );
  }

  Map<String, String> toMap() => {
        keyRateMode: defaultRateMode.code,
        keyInterestType: defaultInterestType.code,
        keyFrequency: defaultCompoundFrequency.code,
        keyExemption: '$defaultCompoundExemption',
        keyRounding: defaultRounding.code,
        keyLanguage: language,
        keyBiometric: '$biometricEnabled',
      };
}

class SettingsRepository {
  final AppDatabase db;
  SettingsRepository(this.db);

  Future<Map<String, String>> loadMap() async {
    final rows = await db.select(db.appSettings).get();
    return {for (final r in rows) r.key: r.value};
  }

  Future<AppSettingsData> load() async => AppSettingsData.fromMap(await loadMap());

  Stream<AppSettingsData> watch() => db
      .select(db.appSettings)
      .watch()
      .map((rows) => AppSettingsData.fromMap({for (final r in rows) r.key: r.value}));

  Future<void> set(String key, String value) =>
      db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));

  Future<void> setRateMode(RateMode v) => set(AppSettingsData.keyRateMode, v.code);
  Future<void> setInterestType(InterestType v) => set(AppSettingsData.keyInterestType, v.code);
  Future<void> setFrequency(CompoundFrequency v) => set(AppSettingsData.keyFrequency, v.code);
  Future<void> setExemption(bool v) => set(AppSettingsData.keyExemption, '$v');
  Future<void> setRounding(Rounding v) => set(AppSettingsData.keyRounding, v.code);
  Future<void> setLanguage(String v) => set(AppSettingsData.keyLanguage, v == 'hi' ? 'hi' : 'en');
  Future<void> setBiometric(bool v) => set(AppSettingsData.keyBiometric, '$v');

  Future<void> replaceAll(Map<String, String> values) async {
    await db.transaction(() async {
      await db.delete(db.appSettings).go();
      for (final e in values.entries) {
        await set(e.key, e.value);
      }
    });
  }
}
