import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/beneficiary_case.dart';
import 'secure_payload_codec.dart';

class CaseRepository {
  CaseRepository({this._codec});

  final SecurePayloadCodec? _codec;
  static const _casesKey = 'kaagaz_cases_v1';
  static const _languageKey = 'kaagaz_language_v1';
  static const _onboardingKey = 'kaagaz_onboarding_complete_v1';
  static const _demoInitializedKey = 'kaagaz_demo_initialized_v1';

  Future<List<BeneficiaryCase>> loadCases() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_casesKey);
    if (raw == null) return [];
    final clear = _codec == null ? raw : await _codec.decrypt(raw);
    final decoded = jsonDecode(clear) as List<dynamic>;
    return decoded
        .map(
          (item) =>
              BeneficiaryCase.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<bool> saveCases(List<BeneficiaryCase> cases) async {
    final preferences = await SharedPreferences.getInstance();
    final clear = jsonEncode(cases.map((item) => item.toJson()).toList());
    final value = _codec == null ? clear : await _codec.encrypt(clear);
    return preferences.setString(_casesKey, value);
  }

  Future<String> loadLanguage() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_languageKey) ?? 'en';
  }

  Future<void> saveLanguage(String language) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, language);
  }

  Future<bool> loadOnboardingComplete() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_onboardingKey) ?? false;
  }

  Future<void> saveOnboardingComplete() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_onboardingKey, true);
  }

  Future<bool> demoWasInitialized() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_demoInitializedKey) ?? false;
  }

  Future<void> markDemoInitialized() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_demoInitializedKey, true);
  }
}
