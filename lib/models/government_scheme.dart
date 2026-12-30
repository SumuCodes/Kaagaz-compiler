import 'location.dart';

enum SchemeCategory {
  agriculture,
  business,
  education,
  healthcare,
  housing,
  employment,
  skills,
  financialAssistance,
  financialInclusion,
  socialWelfare,
  pension,
  womenChild,
}

enum SchemeBenefitType {
  directBenefit,
  loan,
  subsidy,
  grant,
  insurance,
  scholarship,
  pension,
  training,
  employment,
  inKindService,
  financialService,
  unspecified,
}

enum SchemeVerificationStatus {
  verified,
  partiallyVerified,
  unverified,
  illustrative,
  outdated,
}

enum SchemeRequirementKind { mandatory, conditional, recommended }

class SchemeDocumentRequirement {
  const SchemeDocumentRequirement({
    required this.id,
    required this.labelEn,
    required this.labelHi,
    required this.kind,
    this.acceptedTypes = const [],
    this.condition = '',
  });

  final String id;
  final String labelEn;
  final String labelHi;
  final SchemeRequirementKind kind;
  final List<String> acceptedTypes;
  final String condition;

  String label(String language) => language == 'hi' ? labelHi : labelEn;

  Map<String, Object?> toJson() => {
    'id': id,
    'labelEn': labelEn,
    'labelHi': labelHi,
    'kind': kind.name,
    'acceptedTypes': acceptedTypes,
    'condition': condition,
  };

  factory SchemeDocumentRequirement.fromJson(Map<String, dynamic> json) {
    final rawKind = json['kind'] as String? ?? 'mandatory';
    final kind = SchemeRequirementKind.values.firstWhere(
      (value) => value.name == rawKind,
      orElse: () => SchemeRequirementKind.mandatory,
    );
    return SchemeDocumentRequirement(
      id: json['id'] as String? ?? '',
      labelEn: json['labelEn'] as String? ?? json['label'] as String? ?? '',
      labelHi: json['labelHi'] as String? ?? json['label'] as String? ?? '',
      kind: kind,
      acceptedTypes: List<String>.from(
        json['acceptedTypes'] as List? ?? const [],
      ),
      condition: json['condition'] as String? ?? '',
    );
  }
}

class GovernmentScheme {
  const GovernmentScheme({
    required this.id,
    required this.category,
    required this.nameEn,
    required this.nameHi,
    required this.summaryEn,
    required this.summaryHi,
    required this.audienceEn,
    required this.audienceHi,
    required this.requirementsEn,
    required this.requirementsHi,
    required this.documentsEn,
    required this.documentsHi,
    required this.preparationSuggestionsEn,
    required this.preparationSuggestionsHi,
    required this.benefitTypes,
    required this.sourceName,
    required this.sourceTitle,
    required this.sourceUrl,
    required this.verificationStatus,
    required this.verificationNoteEn,
    required this.verificationNoteHi,
    required this.lastVerified,
    this.stateId,
    this.informationUrl,
    this.applicationUrl,
    this.requirementVersion = 'legacy-1',
    this.documentRequirements = const [],
    this.comparisonRules = const [],
    this.statusUrl,
    this.grievanceUrl,
  });

  final String id;
  final SchemeCategory category;
  final String? stateId;
  final String nameEn;
  final String nameHi;
  final String summaryEn;
  final String summaryHi;
  final String audienceEn;
  final String audienceHi;
  final List<String> requirementsEn;
  final List<String> requirementsHi;
  final List<String> documentsEn;
  final List<String> documentsHi;
  final List<String> preparationSuggestionsEn;
  final List<String> preparationSuggestionsHi;
  final List<SchemeBenefitType> benefitTypes;
  final Uri? informationUrl;
  final Uri? applicationUrl;
  final String requirementVersion;
  final List<SchemeDocumentRequirement> documentRequirements;
  final List<Map<String, String>> comparisonRules;
  final Uri? statusUrl;
  final Uri? grievanceUrl;
  final String sourceName;
  final String sourceTitle;
  final Uri sourceUrl;
  final SchemeVerificationStatus verificationStatus;
  final String verificationNoteEn;
  final String verificationNoteHi;
  final DateTime lastVerified;

  String name(String language) => language == 'hi' ? nameHi : nameEn;
  String summary(String language) => language == 'hi' ? summaryHi : summaryEn;
  String audience(String language) =>
      language == 'hi' ? audienceHi : audienceEn;
  List<String> requirements(String language) =>
      language == 'hi' ? requirementsHi : requirementsEn;
  List<String> documents(String language) =>
      language == 'hi' ? documentsHi : documentsEn;
  List<String> preparationSuggestions(String language) =>
      language == 'hi' ? preparationSuggestionsHi : preparationSuggestionsEn;
  String verificationNote(String language) =>
      language == 'hi' ? verificationNoteHi : verificationNoteEn;

  factory GovernmentScheme.fromJson(
    Map<String, dynamic> json, {
    required DateTime lastVerified,
  }) {
    final categoryName = json['category'] as String;
    final normalizedCategory = categoryName.replaceAllMapped(
      RegExp(r'_([a-z])'),
      (match) => match[1]!.toUpperCase(),
    );
    final category = SchemeCategory.values.where(
      (value) => value.name == normalizedCategory,
    );
    if (category.isEmpty) {
      throw FormatException('Unknown scheme category: $categoryName.');
    }

    final stateId = json['stateId'] as String?;
    if (stateId != null && !LocationCatalog.isKnownStateId(stateId)) {
      throw FormatException('Unknown scheme state ID: $stateId.');
    }

    final verificationDate = json.containsKey('lastVerified')
        ? _requiredDate('lastVerified', json['lastVerified'])
        : lastVerified;

    final parsedRequirements =
        (json['documentRequirements'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (value) => SchemeDocumentRequirement.fromJson(
                Map<String, dynamic>.from(value),
              ),
            )
            .toList(growable: false);
    return GovernmentScheme(
      id: _requiredString(json, 'id'),
      category: category.first,
      stateId: stateId,
      nameEn: _requiredString(json, 'nameEn'),
      nameHi: _requiredString(json, 'nameHi'),
      summaryEn: _requiredString(json, 'summaryEn'),
      summaryHi: _requiredString(json, 'summaryHi'),
      audienceEn: _requiredString(json, 'audienceEn'),
      audienceHi: _requiredString(json, 'audienceHi'),
      requirementsEn: _stringList(json, 'requirementsEn'),
      requirementsHi: _stringList(json, 'requirementsHi'),
      documentsEn: _stringList(json, 'documentsEn'),
      documentsHi: _stringList(json, 'documentsHi'),
      preparationSuggestionsEn: _optionalStringList(
        json,
        'preparationSuggestionsEn',
      ),
      preparationSuggestionsHi: _optionalStringList(
        json,
        'preparationSuggestionsHi',
      ),
      benefitTypes: _benefitTypes(json),
      informationUrl: _optionalOfficialUrl(json, 'informationUrl'),
      applicationUrl: _optionalOfficialUrl(json, 'applicationUrl'),
      requirementVersion: json['requirementVersion'] as String? ?? 'legacy-1',
      documentRequirements: parsedRequirements.isEmpty
          ? _defaultRequirementsForScheme(_requiredString(json, 'id'))
          : parsedRequirements,
      comparisonRules: (json['comparisonRules'] as List? ?? const [])
          .whereType<Map>()
          .map((value) => Map<String, String>.from(value))
          .toList(growable: false),
      statusUrl: _optionalOfficialUrl(json, 'statusUrl'),
      grievanceUrl: _optionalOfficialUrl(json, 'grievanceUrl'),
      sourceName: _requiredString(json, 'sourceName'),
      sourceTitle: _requiredString(json, 'sourceTitle'),
      sourceUrl: _requiredOfficialUrl(json, 'sourceUrl'),
      verificationStatus: _verificationStatus(json),
      verificationNoteEn: _requiredString(json, 'verificationNoteEn'),
      verificationNoteHi: _requiredString(json, 'verificationNoteHi'),
      lastVerified: verificationDate,
    );
  }
}

List<SchemeDocumentRequirement> _defaultRequirementsForScheme(String id) {
  if (id == 'pm-kisan') {
    return const [
      SchemeDocumentRequirement(
        id: 'aadhaar',
        labelEn: 'Aadhaar or identity proof',
        labelHi: 'आधार या पहचान प्रमाण',
        kind: SchemeRequirementKind.mandatory,
        acceptedTypes: ['aadhaar', 'identity'],
      ),
      SchemeDocumentRequirement(
        id: 'bank_passbook',
        labelEn: 'Bank passbook',
        labelHi: 'बैंक पासबुक',
        kind: SchemeRequirementKind.mandatory,
        acceptedTypes: ['bankPassbook'],
      ),
      SchemeDocumentRequirement(
        id: 'khatauni',
        labelEn: 'Land record',
        labelHi: 'भूमि रिकॉर्ड',
        kind: SchemeRequirementKind.mandatory,
        acceptedTypes: ['khatauni', 'land_record'],
      ),
    ];
  }
  return const [];
}

class StateServicePortal {
  const StateServicePortal({
    required this.stateId,
    required this.nameEn,
    required this.nameHi,
    required this.descriptionEn,
    required this.descriptionHi,
    required this.portalUrl,
    required this.sourceName,
    required this.sourceUrl,
    required this.lastVerified,
  });

  final String stateId;
  final String nameEn;
  final String nameHi;
  final String descriptionEn;
  final String descriptionHi;
  final Uri portalUrl;
  final String sourceName;
  final Uri sourceUrl;
  final DateTime lastVerified;

  String name(String language) => language == 'hi' ? nameHi : nameEn;
  String description(String language) =>
      language == 'hi' ? descriptionHi : descriptionEn;

  factory StateServicePortal.fromJson(Map<String, dynamic> json) {
    final stateId = _requiredString(json, 'stateId');
    if (!LocationCatalog.isKnownStateId(stateId)) {
      throw FormatException('Unknown state service ID: $stateId.');
    }
    return StateServicePortal(
      stateId: stateId,
      nameEn: _requiredString(json, 'nameEn'),
      nameHi: _requiredString(json, 'nameHi'),
      descriptionEn: _requiredString(json, 'descriptionEn'),
      descriptionHi: _requiredString(json, 'descriptionHi'),
      portalUrl: _requiredOfficialUrl(json, 'portalUrl'),
      sourceName: _requiredString(json, 'sourceName'),
      sourceUrl: _requiredOfficialUrl(json, 'sourceUrl'),
      lastVerified: _requiredDate('lastVerified', json['lastVerified']),
    );
  }
}

class GovernmentDirectory {
  const GovernmentDirectory({
    required this.schemes,
    required this.stateServices,
    required this.verifiedOn,
  });

  final List<GovernmentScheme> schemes;
  final List<StateServicePortal> stateServices;
  final DateTime verifiedOn;

  factory GovernmentDirectory.fromJson(Map<String, dynamic> json) {
    final rawSchemes = json['schemes'];
    final rawStateServices = json['stateServices'];
    if (rawSchemes is! List || rawStateServices is! List) {
      throw const FormatException('Government directory lists are missing.');
    }

    final verifiedOn = _requiredDate('verifiedOn', json['verifiedOn']);
    final schemes = rawSchemes
        .map(
          (value) => GovernmentScheme.fromJson(
            Map<String, dynamic>.from(value as Map),
            lastVerified: verifiedOn,
          ),
        )
        .toList(growable: false);
    final ids = schemes.map((value) => value.id).toSet();
    if (ids.length != schemes.length) {
      throw const FormatException('Government directory has duplicate IDs.');
    }
    if (schemes.length < 25 || schemes.length > 30) {
      throw FormatException(
        'Expected 25 to 30 curated schemes; found ${schemes.length}.',
      );
    }

    return GovernmentDirectory(
      schemes: schemes,
      stateServices: rawStateServices
          .map(
            (value) => StateServicePortal.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
          )
          .toList(growable: false),
      verifiedOn: verifiedOn,
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Government directory field "$key" is missing.');
  }
  return value.trim();
}

List<String> _stringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List || value.any((item) => item is! String)) {
    throw FormatException('Government directory field "$key" is invalid.');
  }
  return value.cast<String>().toList(growable: false);
}

List<String> _optionalStringList(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key)) return const [];
  return _stringList(json, key);
}

List<SchemeBenefitType> _benefitTypes(Map<String, dynamic> json) {
  final rawTypes = json['benefitTypes'];
  if (rawTypes is! List ||
      rawTypes.isEmpty ||
      rawTypes.any((value) => value is! String)) {
    throw const FormatException(
      'Government directory benefit types are invalid.',
    );
  }
  return rawTypes
      .map((rawType) {
        final normalized = (rawType as String).replaceAllMapped(
          RegExp(r'_([a-z])'),
          (match) => match[1]!.toUpperCase(),
        );
        return SchemeBenefitType.values.firstWhere(
          (value) => value.name == normalized,
          orElse: () => throw FormatException(
            'Unknown government directory benefit type: $rawType.',
          ),
        );
      })
      .toList(growable: false);
}

SchemeVerificationStatus _verificationStatus(Map<String, dynamic> json) {
  final rawStatus = _requiredString(json, 'verificationStatus');
  final normalized = rawStatus.replaceAllMapped(
    RegExp(r'_([a-z])'),
    (match) => match[1]!.toUpperCase(),
  );
  return SchemeVerificationStatus.values.firstWhere(
    (value) => value.name == normalized,
    orElse: () => throw FormatException(
      'Unknown government directory verification status: $rawStatus.',
    ),
  );
}

Uri? _optionalOfficialUrl(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Government directory URL "$key" is invalid.');
  }
  return _parseOfficialUrl(value, key);
}

Uri _requiredOfficialUrl(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Government directory URL "$key" is missing.');
  }
  return _parseOfficialUrl(value, key);
}

Uri _parseOfficialUrl(String value, String key) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      !(_isGovernmentHost(uri.host) || _isMudraHost(uri.host))) {
    throw FormatException(
      'Government directory URL "$key" is not an approved HTTPS government host.',
    );
  }
  return uri;
}

bool _isGovernmentHost(String host) {
  final normalized = host.toLowerCase();
  return normalized.endsWith('.gov.in') || normalized.endsWith('.nic.in');
}

bool _isMudraHost(String host) {
  final normalized = host.toLowerCase();
  return normalized == 'mudra.org.in' || normalized.endsWith('.mudra.org.in');
}

DateTime _requiredDate(String key, Object? value) {
  final parsed = value is String ? DateTime.tryParse(value) : null;
  if (parsed == null) {
    throw FormatException('Government directory date "$key" is invalid.');
  }
  return parsed;
}
