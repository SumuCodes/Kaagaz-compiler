import 'location.dart';
import 'case_journey.dart';

enum DocumentType { aadhaar, bankPassbook, khatauni }

enum DocumentStatus { available, unavailable, notApplicable }

enum DocumentReviewState {
  notAdded,
  needsReview,
  reviewed,
  unavailable,
  notApplicable,
}

enum MismatchDecision {
  unresolved,
  acceptVariation,
  needsVerification,
  dismiss,
}

class MismatchReview {
  const MismatchReview({
    this.decision = MismatchDecision.unresolved,
    this.note = '',
    this.isStale = false,
    this.historicalDecision,
    this.historicalNote,
  });

  final MismatchDecision decision;
  final String note;
  final bool isStale;
  final MismatchDecision? historicalDecision;
  final String? historicalNote;

  MismatchReview copyWith({bool? isStale}) => MismatchReview(
    decision: decision,
    note: note,
    isStale: isStale ?? this.isStale,
    historicalDecision: historicalDecision ?? historicalDecision,
    historicalNote: historicalNote ?? historicalNote,
  );

  Map<String, Object?> toJson() => {
    'decision': decision.name,
    'note': note,
    'isStale': isStale,
    'historicalDecision': historicalDecision?.name,
    'historicalNote': historicalNote,
  };

  factory MismatchReview.fromJson(Map<String, dynamic> json) => MismatchReview(
    decision: json['decision'] == null
        ? MismatchDecision.unresolved
        : MismatchDecision.values.byName(json['decision'] as String),
    note: json['note'] as String? ?? '',
    isStale: json['isStale'] as bool? ?? false,
    historicalDecision: json['historicalDecision'] == null
        ? null
        : MismatchDecision.values.byName(json['historicalDecision'] as String),
    historicalNote: json['historicalNote'] as String?,
  );
}

extension DocumentTypeLabel on DocumentType {
  String get key => switch (this) {
    DocumentType.aadhaar => 'aadhaar',
    DocumentType.bankPassbook => 'bankPassbook',
    DocumentType.khatauni => 'khatauni',
  };
}

class DocumentRecord {
  const DocumentRecord({
    required this.type,
    this.name = '',
    this.originalName,
    this.fatherName = '',
    this.address = '',
    this.imagePath,
    this.imageName,
    this.confirmed = false,
    this.status = DocumentStatus.available,
    this.versionId = 'legacy-1',
    this.uploadedAt,
    this.extractionStatus = 'manual',
    this.extractionNote = '',
    this.extractedText = '',
    this.extractionConfidence,
  });

  final DocumentType type;
  final String name;
  final String? originalName;
  final String fatherName;
  final String address;
  final String? imagePath;
  final String? imageName;
  final bool confirmed;
  final DocumentStatus status;
  final String versionId;
  final DateTime? uploadedAt;
  final String extractionStatus;
  final String extractionNote;
  final String extractedText;
  final double? extractionConfidence;

  DocumentReviewState get reviewState {
    if (status == DocumentStatus.unavailable) {
      return DocumentReviewState.unavailable;
    }
    if (status == DocumentStatus.notApplicable) {
      return DocumentReviewState.notApplicable;
    }
    return name.trim().isNotEmpty && confirmed
        ? DocumentReviewState.reviewed
        : DocumentReviewState.needsReview;
  }

  bool get isReviewed =>
      reviewState == DocumentReviewState.reviewed ||
      reviewState == DocumentReviewState.unavailable ||
      reviewState == DocumentReviewState.notApplicable;

  DocumentRecord copyWith({
    String? name,
    String? originalName,
    String? fatherName,
    String? address,
    String? imagePath,
    String? imageName,
    bool? confirmed,
    DocumentStatus? status,
    bool removeImage = false,
    String? versionId,
    DateTime? uploadedAt,
    String? extractionStatus,
    String? extractionNote,
    String? extractedText,
    double? extractionConfidence,
  }) {
    return DocumentRecord(
      type: type,
      name: name ?? this.name,
      originalName: originalName ?? this.originalName,
      fatherName: fatherName ?? this.fatherName,
      address: address ?? this.address,
      imagePath: removeImage ? null : imagePath ?? this.imagePath,
      imageName: removeImage ? null : imageName ?? this.imageName,
      confirmed: confirmed ?? this.confirmed,
      status: status ?? this.status,
      versionId: versionId ?? this.versionId,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      extractionStatus: extractionStatus ?? this.extractionStatus,
      extractionNote: extractionNote ?? this.extractionNote,
      extractedText: extractedText ?? this.extractedText,
      extractionConfidence: extractionConfidence ?? this.extractionConfidence,
    );
  }

  Map<String, Object?> toJson() => {
    'type': type.name,
    'name': name,
    'originalName': originalName,
    'fatherName': fatherName,
    'address': address,
    'imagePath': imagePath,
    'imageName': imageName,
    'confirmed': confirmed,
    'status': status.name,
    'versionId': versionId,
    'uploadedAt': uploadedAt?.toIso8601String(),
    'extractionStatus': extractionStatus,
    'extractionNote': extractionNote,
    'extractedText': extractedText,
    'extractionConfidence': extractionConfidence,
  };

  factory DocumentRecord.fromJson(Map<String, dynamic> json) {
    return DocumentRecord(
      type: DocumentType.values.byName(json['type'] as String),
      name: json['name'] as String? ?? '',
      originalName: json['originalName'] as String?,
      fatherName: json['fatherName'] as String? ?? '',
      address: json['address'] as String? ?? '',
      imagePath: json['imagePath'] as String?,
      imageName: json['imageName'] as String?,
      confirmed: json['confirmed'] as bool? ?? false,
      status: json['status'] == null
          ? DocumentStatus.available
          : DocumentStatus.values.byName(json['status'] as String),
      versionId: json['versionId'] as String? ?? 'legacy-1',
      uploadedAt: json['uploadedAt'] == null
          ? null
          : DateTime.tryParse(json['uploadedAt'] as String),
      extractionStatus: json['extractionStatus'] as String? ?? 'manual',
      extractionNote: json['extractionNote'] as String? ?? '',
      extractedText: json['extractedText'] as String? ?? '',
      extractionConfidence: (json['extractionConfidence'] as num?)?.toDouble(),
    );
  }
}

class BeneficiaryCase {
  const BeneficiaryCase({
    required this.id,
    required this.beneficiaryName,
    required this.district,
    this.state = 'Uttar Pradesh',
    this.stateId = 'UP',
    this.districtId = '',
    this.scheme = 'PM-Kisan',
    this.schemeId,
    this.schemeRequirementVersion = 'legacy-1',
    this.conditionalApplicability = const {},
    this.readinessStateCode,
    this.readinessReasonCodes = const [],
    this.readinessCalculatedAt,
    this.preferredLanguage = 'en',
    this.isDemo = false,
    required this.createdAt,
    this.documents = const {},
    this.completedActionIds = const {},
    this.mismatchReviews = const {},
    this.updatedAt,
    this.analysisCheckedAt,
    this.analysisStale = false,
    this.actionPlanStale = false,
    this.historicalCompletedActionIds = const {},
    this.journey = const CaseJourney(),
  });

  final String id;
  final String beneficiaryName;
  final String district;
  final String state;
  final String stateId;
  final String districtId;
  final String scheme;
  final String? schemeId;
  final String schemeRequirementVersion;
  final Map<String, bool> conditionalApplicability;
  final String? readinessStateCode;
  final List<String> readinessReasonCodes;
  final DateTime? readinessCalculatedAt;
  final String preferredLanguage;
  final bool isDemo;
  final DateTime createdAt;
  final Map<DocumentType, DocumentRecord> documents;
  final Set<String> completedActionIds;
  final Map<String, MismatchReview> mismatchReviews;
  final DateTime? updatedAt;
  final DateTime? analysisCheckedAt;
  final bool analysisStale;
  final bool actionPlanStale;
  final Set<String> historicalCompletedActionIds;
  final CaseJourney journey;

  double get documentProgress {
    if (documents.isEmpty) return 0;
    return documents.values.where((document) => document.isReviewed).length /
        documents.length;
  }

  BeneficiaryCase copyWith({
    String? beneficiaryName,
    String? district,
    String? districtId,
    String? state,
    String? stateId,
    String? scheme,
    String? schemeId,
    String? schemeRequirementVersion,
    Map<String, bool>? conditionalApplicability,
    String? readinessStateCode,
    List<String>? readinessReasonCodes,
    DateTime? readinessCalculatedAt,
    String? preferredLanguage,
    Map<DocumentType, DocumentRecord>? documents,
    Set<String>? completedActionIds,
    Map<String, MismatchReview>? mismatchReviews,
    DateTime? updatedAt,
    DateTime? analysisCheckedAt,
    bool? analysisStale,
    bool? actionPlanStale,
    Set<String>? historicalCompletedActionIds,
    CaseJourney? journey,
  }) {
    return BeneficiaryCase(
      id: id,
      beneficiaryName: beneficiaryName ?? this.beneficiaryName,
      district: district ?? this.district,
      districtId: districtId ?? this.districtId,
      state: state ?? this.state,
      stateId: stateId ?? this.stateId,
      scheme: scheme ?? this.scheme,
      schemeId: schemeId ?? this.schemeId,
      schemeRequirementVersion:
          schemeRequirementVersion ?? this.schemeRequirementVersion,
      conditionalApplicability:
          conditionalApplicability ?? this.conditionalApplicability,
      readinessStateCode: readinessStateCode ?? this.readinessStateCode,
      readinessReasonCodes: readinessReasonCodes ?? this.readinessReasonCodes,
      readinessCalculatedAt:
          readinessCalculatedAt ?? this.readinessCalculatedAt,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      isDemo: isDemo,
      createdAt: createdAt,
      documents: documents ?? this.documents,
      completedActionIds: completedActionIds ?? this.completedActionIds,
      mismatchReviews: mismatchReviews ?? this.mismatchReviews,
      updatedAt: updatedAt ?? this.updatedAt,
      analysisCheckedAt: analysisCheckedAt ?? this.analysisCheckedAt,
      analysisStale: analysisStale ?? this.analysisStale,
      actionPlanStale: actionPlanStale ?? this.actionPlanStale,
      historicalCompletedActionIds:
          historicalCompletedActionIds ?? this.historicalCompletedActionIds,
      journey: journey ?? this.journey,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'beneficiaryName': beneficiaryName,
    'district': district,
    'districtId': districtId,
    'state': state,
    'stateId': stateId,
    'scheme': scheme,
    'schemeId': schemeId,
    'schemeRequirementVersion': schemeRequirementVersion,
    'conditionalApplicability': conditionalApplicability,
    'readinessStateCode': readinessStateCode,
    'readinessReasonCodes': readinessReasonCodes,
    'readinessCalculatedAt': readinessCalculatedAt?.toIso8601String(),
    'preferredLanguage': preferredLanguage,
    'isDemo': isDemo,
    'createdAt': createdAt.toIso8601String(),
    'documents': documents.map(
      (type, record) => MapEntry(type.name, record.toJson()),
    ),
    'completedActionIds': completedActionIds.toList(),
    'mismatchReviews': mismatchReviews.map(
      (key, review) => MapEntry(key, review.toJson()),
    ),
    'updatedAt': updatedAt?.toIso8601String(),
    'analysisCheckedAt': analysisCheckedAt?.toIso8601String(),
    'analysisStale': analysisStale,
    'actionPlanStale': actionPlanStale,
    'historicalCompletedActionIds': historicalCompletedActionIds.toList(),
    'journey': journey.toJson(),
  };

  factory BeneficiaryCase.fromJson(Map<String, dynamic> json) {
    final rawDocuments = json['documents'] as Map<String, dynamic>? ?? {};
    final rawMismatchReviews =
        json['mismatchReviews'] as Map<String, dynamic>? ?? {};
    final stateName = json['state'] as String? ?? 'Uttar Pradesh';
    return BeneficiaryCase(
      id: json['id'] as String,
      beneficiaryName: json['beneficiaryName'] as String,
      district: json['district'] as String? ?? '',
      state: stateName,
      stateId:
          json['stateId'] as String? ??
          LocationCatalog.stateIdForLegacyName(stateName),
      districtId: json['districtId'] as String? ?? '',
      scheme: json['scheme'] as String? ?? 'PM-Kisan',
      schemeId: json['schemeId'] as String?,
      schemeRequirementVersion:
          json['schemeRequirementVersion'] as String? ?? 'legacy-1',
      conditionalApplicability: Map<String, bool>.from(
        (json['conditionalApplicability'] as Map?) ?? const {},
      ),
      readinessStateCode: json['readinessStateCode'] as String?,
      readinessReasonCodes: List<String>.from(
        json['readinessReasonCodes'] as List<dynamic>? ?? const [],
      ),
      readinessCalculatedAt: json['readinessCalculatedAt'] == null
          ? null
          : DateTime.tryParse(json['readinessCalculatedAt'] as String),
      preferredLanguage: json['preferredLanguage'] as String? ?? 'en',
      isDemo: json['isDemo'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
      documents: rawDocuments.map((key, value) {
        final record = DocumentRecord.fromJson(
          Map<String, dynamic>.from(value as Map),
        );
        return MapEntry(DocumentType.values.byName(key), record);
      }),
      completedActionIds: Set<String>.from(
        json['completedActionIds'] as List<dynamic>? ?? const [],
      ),
      mismatchReviews: rawMismatchReviews.map(
        (key, value) => MapEntry(
          key,
          MismatchReview.fromJson(Map<String, dynamic>.from(value as Map)),
        ),
      ),
      updatedAt: json['updatedAt'] == null
          ? null
          : DateTime.parse(json['updatedAt'] as String),
      analysisCheckedAt: json['analysisCheckedAt'] == null
          ? null
          : DateTime.parse(json['analysisCheckedAt'] as String),
      analysisStale: json['analysisStale'] as bool? ?? false,
      actionPlanStale: json['actionPlanStale'] as bool? ?? false,
      historicalCompletedActionIds: Set<String>.from(
        json['historicalCompletedActionIds'] as List<dynamic>? ?? const [],
      ),
      journey: CaseJourney.fromJson(
        json['journey'] is Map
            ? Map<String, dynamic>.from(json['journey'] as Map)
            : null,
      ),
    );
  }
}
