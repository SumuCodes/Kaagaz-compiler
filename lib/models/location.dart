import 'package:flutter/foundation.dart';

class DistrictInfo {
  const DistrictInfo({required this.id, required this.nameEn, this.lgdCode});

  final String id;
  final String nameEn;
  final String? lgdCode;

  factory DistrictInfo.fromJson(Map<String, dynamic> json) => DistrictInfo(
    id: json['id'] as String,
    nameEn: json['nameEn'] as String,
    lgdCode: json['lgdCode'] as String?,
  );
}

class StateInfo {
  const StateInfo({
    required this.id,
    required this.lgdCode,
    required this.nameEn,
    required this.nameHi,
    required this.districts,
  });

  final String id;
  final String lgdCode;
  final String nameEn;
  final String nameHi;
  final List<DistrictInfo> districts;

  String localizedName(String language) => language == 'hi' ? nameHi : nameEn;

  DistrictInfo? districtById(String? districtId) {
    for (final district in districts) {
      if (district.id == districtId) return district;
    }
    return null;
  }

  DistrictInfo? districtByName(String name) {
    for (final district in districts) {
      if (district.nameEn.toLowerCase() == name.trim().toLowerCase()) {
        return district;
      }
    }
    return null;
  }

  factory StateInfo.fromJson(Map<String, dynamic> json) => StateInfo(
    id: json['id'] as String,
    lgdCode: json['lgdCode'] as String,
    nameEn: json['nameEn'] as String,
    nameHi: json['nameHi'] as String,
    districts: (json['districts'] as List<dynamic>)
        .map(
          (district) =>
              DistrictInfo.fromJson(Map<String, dynamic>.from(district as Map)),
        )
        .toList(),
  );
}

class LocationCatalog {
  const LocationCatalog({required this.states});

  final List<StateInfo> states;

  static const Set<String> knownStateIds = {
    'AN',
    'AP',
    'AR',
    'AS',
    'BR',
    'CH',
    'CT',
    'DH',
    'DL',
    'GA',
    'GJ',
    'HR',
    'HP',
    'JK',
    'JH',
    'KA',
    'KL',
    'LA',
    'LD',
    'MP',
    'MH',
    'MN',
    'ML',
    'MZ',
    'NL',
    'OR',
    'PY',
    'PB',
    'RJ',
    'SK',
    'TN',
    'TS',
    'TR',
    'UP',
    'UK',
    'WB',
  };

  static bool isKnownStateId(String stateId) =>
      knownStateIds.contains(stateId.trim().toUpperCase());

  static String canonicalStateId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final direct = trimmed.toUpperCase();
    if (isKnownStateId(direct)) return direct;
    return stateIdForLegacyName(trimmed);
  }

  StateInfo? stateById(String? stateId) {
    for (final state in states) {
      if (state.id == stateId) return state;
    }
    return null;
  }

  StateInfo? stateByName(String name) {
    final normalized = name.trim().toLowerCase();
    for (final state in states) {
      if (state.nameEn.toLowerCase() == normalized) return state;
    }
    return null;
  }

  factory LocationCatalog.fromJson(Map<String, dynamic> json) {
    final states = (json['states'] as List<dynamic>)
        .map(
          (state) =>
              StateInfo.fromJson(Map<String, dynamic>.from(state as Map)),
        )
        .toList();
    final stateIds = states.map((state) => state.id).toSet();
    final districtIds = <String>{};
    for (final state in states) {
      if (state.id.isEmpty || state.nameEn.isEmpty || state.nameHi.isEmpty) {
        throw const FormatException(
          'Location data contains an incomplete state.',
        );
      }
      if (state.districts.isEmpty) {
        throw FormatException('State ${state.id} has no districts.');
      }
      for (final district in state.districts) {
        if (district.id.isEmpty || district.nameEn.isEmpty) {
          throw FormatException(
            'State ${state.id} contains an incomplete district.',
          );
        }
        if (!districtIds.add(district.id)) {
          throw FormatException('Duplicate district ID ${district.id}.');
        }
      }
    }
    if (stateIds.length != states.length) {
      throw const FormatException(
        'Location data contains duplicate state IDs.',
      );
    }
    if (states.length != 36) {
      throw FormatException(
        'Expected 36 Indian states and union territories; found ${states.length}.',
      );
    }
    return LocationCatalog(states: states);
  }

  static String stateIdForLegacyName(String name) {
    const legacyNames = {
      'andaman and nicobar islands': 'AN',
      'andhra pradesh': 'AP',
      'arunachal pradesh': 'AR',
      'assam': 'AS',
      'bihar': 'BR',
      'chandigarh': 'CH',
      'chhattisgarh': 'CT',
      'dadra and nagar haveli and daman and diu': 'DH',
      'delhi': 'DL',
      'goa': 'GA',
      'gujarat': 'GJ',
      'haryana': 'HR',
      'himachal pradesh': 'HP',
      'jammu and kashmir': 'JK',
      'jharkhand': 'JH',
      'karnataka': 'KA',
      'kerala': 'KL',
      'ladakh': 'LA',
      'lakshadweep': 'LD',
      'madhya pradesh': 'MP',
      'maharashtra': 'MH',
      'manipur': 'MN',
      'meghalaya': 'ML',
      'mizoram': 'MZ',
      'nagaland': 'NL',
      'odisha': 'OR',
      'orissa': 'OR',
      'puducherry': 'PY',
      'pondicherry': 'PY',
      'punjab': 'PB',
      'rajasthan': 'RJ',
      'sikkim': 'SK',
      'tamil nadu': 'TN',
      'telangana': 'TS',
      'tripura': 'TR',
      'uttar pradesh': 'UP',
      'uttarakhand': 'UK',
      'uttaranchal': 'UK',
      'west bengal': 'WB',
    };
    return legacyNames[name.trim().toLowerCase()] ?? '';
  }

  @visibleForTesting
  int get totalDistricts =>
      states.fold(0, (total, state) => total + state.districts.length);
}
