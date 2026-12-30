import 'beneficiary_case.dart';

enum JourneyStage {
  selectScheme,
  reviewRequirements,
  uploadDocuments,
  reviewDocuments,
  verifyConsistency,
  resolveCorrections,
  finalVerification,
  ready,
}

enum RejectionReportStatus {
  reported,
  investigating,
  awaitingExternalVerification,
  confirmedByUser,
  resolved,
}

enum JourneyEventType {
  correctionRequested,
  correctionSubmitted,
  acknowledgementReceived,
  correctionCompleted,
  updatedDocumentReceived,
  applicationPrepared,
  applicationSubmitted,
  applicationUnderReview,
  additionalInformationRequested,
  applicationApproved,
  applicationRejected,
  needsAssistance,
  externalServiceVisited,
}

enum CorrectionVerificationStatus {
  awaitingExternalVerification,
  reviewedByUser,
}

class RejectionReport {
  const RejectionReport({
    required this.reason,
    required this.message,
    required this.status,
    required this.updatedAt,
  });

  final String reason;
  final String message;
  final RejectionReportStatus status;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'reason': reason,
    'message': message,
    'status': status.name,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory RejectionReport.fromJson(Map<String, dynamic> json) =>
      RejectionReport(
        reason: json['reason'] as String? ?? '',
        message: json['message'] as String? ?? '',
        status: _enumValue(
          RejectionReportStatus.values,
          json['status'],
          RejectionReportStatus.reported,
        ),
        updatedAt:
            DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class JourneyAttachment {
  const JourneyAttachment({
    required this.id,
    required this.name,
    required this.path,
    required this.category,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String path;
  final String category;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'category': category,
    'createdAt': createdAt.toIso8601String(),
  };

  factory JourneyAttachment.fromJson(Map<String, dynamic> json) =>
      JourneyAttachment(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        path: json['path'] as String? ?? '',
        category: json['category'] as String? ?? 'evidence',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class ExternalPortalHandoff {
  const ExternalPortalHandoff({
    required this.id,
    required this.serviceName,
    required this.host,
    required this.startedAt,
  });

  final String id;
  final String serviceName;
  final String host;
  final DateTime startedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'serviceName': serviceName,
    'host': host,
    'startedAt': startedAt.toIso8601String(),
  };

  factory ExternalPortalHandoff.fromJson(Map<String, dynamic> json) =>
      ExternalPortalHandoff(
        id: json['id'] as String? ?? '',
        serviceName: json['serviceName'] as String? ?? '',
        host: json['host'] as String? ?? '',
        startedAt:
            DateTime.tryParse(json['startedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class JourneyEvent {
  const JourneyEvent({
    required this.id,
    required this.type,
    required this.createdAt,
    this.department = '',
    this.referenceNumber = '',
    this.notes = '',
    this.nextAction = '',
    this.attachmentIds = const [],
  });

  final String id;
  final JourneyEventType type;
  final DateTime createdAt;
  final String department;
  final String referenceNumber;
  final String notes;
  final String nextAction;
  final List<String> attachmentIds;

  JourneyEvent copyWith({List<String>? attachmentIds}) => JourneyEvent(
    id: id,
    type: type,
    createdAt: createdAt,
    department: department,
    referenceNumber: referenceNumber,
    notes: notes,
    nextAction: nextAction,
    attachmentIds: attachmentIds ?? this.attachmentIds,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'createdAt': createdAt.toIso8601String(),
    'department': department,
    'referenceNumber': referenceNumber,
    'notes': notes,
    'nextAction': nextAction,
    'attachmentIds': attachmentIds,
  };

  factory JourneyEvent.fromJson(Map<String, dynamic> json) => JourneyEvent(
    id: json['id'] as String? ?? '',
    type: _enumValue(
      JourneyEventType.values,
      json['type'],
      JourneyEventType.needsAssistance,
    ),
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    department: json['department'] as String? ?? '',
    referenceNumber: json['referenceNumber'] as String? ?? '',
    notes: json['notes'] as String? ?? '',
    nextAction: json['nextAction'] as String? ?? '',
    attachmentIds: List<String>.from(
      json['attachmentIds'] as List<dynamic>? ?? const [],
    ),
  );
}

class CorrectedDocumentRecord {
  const CorrectedDocumentRecord({
    required this.id,
    required this.type,
    required this.previousVersion,
    required this.correctionDate,
    required this.authority,
    required this.status,
    required this.createdAt,
    this.acknowledgement = '',
    this.notes = '',
  });

  final String id;
  final DocumentType type;
  final DocumentRecord previousVersion;
  final DateTime correctionDate;
  final String authority;
  final CorrectionVerificationStatus status;
  final DateTime createdAt;
  final String acknowledgement;
  final String notes;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'previousVersion': previousVersion.toJson(),
    'correctionDate': correctionDate.toIso8601String(),
    'authority': authority,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'acknowledgement': acknowledgement,
    'notes': notes,
  };

  factory CorrectedDocumentRecord.fromJson(Map<String, dynamic> json) {
    final type = _enumValue(
      DocumentType.values,
      json['type'],
      DocumentType.aadhaar,
    );
    final rawPreviousVersion = json['previousVersion'];
    final previousVersionJson = rawPreviousVersion is Map
        ? Map<String, dynamic>.from(rawPreviousVersion)
        : <String, dynamic>{};
    final previousType = previousVersionJson['type'];
    if (previousType is! String ||
        !DocumentType.values.any((value) => value.name == previousType)) {
      previousVersionJson['type'] = type.name;
    }
    return CorrectedDocumentRecord(
      id: json['id'] as String? ?? '',
      type: type,
      previousVersion: DocumentRecord.fromJson(previousVersionJson),
      correctionDate:
          DateTime.tryParse(json['correctionDate'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      authority: json['authority'] as String? ?? '',
      status: _enumValue(
        CorrectionVerificationStatus.values,
        json['status'],
        CorrectionVerificationStatus.awaitingExternalVerification,
      ),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      acknowledgement: json['acknowledgement'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
    );
  }
}

class CaseJourney {
  const CaseJourney({
    this.stage = JourneyStage.selectScheme,
    this.completedStages = const {},
    this.nextAction = '',
    this.rejectionReport,
    this.pendingPortalHandoff,
    this.events = const [],
    this.attachments = const [],
    this.correctedDocuments = const [],
  });

  final JourneyStage stage;
  final Set<JourneyStage> completedStages;
  final String nextAction;

  final RejectionReport? rejectionReport;
  final ExternalPortalHandoff? pendingPortalHandoff;
  final List<JourneyEvent> events;
  final List<JourneyAttachment> attachments;
  final List<CorrectedDocumentRecord> correctedDocuments;

  CaseJourney copyWith({
    JourneyStage? stage,
    Set<JourneyStage>? completedStages,
    String? nextAction,
    RejectionReport? rejectionReport,
    bool removeRejectionReport = false,
    ExternalPortalHandoff? pendingPortalHandoff,
    bool removePendingPortalHandoff = false,
    List<JourneyEvent>? events,
    List<JourneyAttachment>? attachments,
    List<CorrectedDocumentRecord>? correctedDocuments,
  }) => CaseJourney(
    stage: stage ?? this.stage,
    completedStages: completedStages ?? this.completedStages,
    nextAction: nextAction ?? this.nextAction,
    rejectionReport: removeRejectionReport
        ? null
        : rejectionReport ?? this.rejectionReport,
    pendingPortalHandoff: removePendingPortalHandoff
        ? null
        : pendingPortalHandoff ?? this.pendingPortalHandoff,
    events: events ?? this.events,
    attachments: attachments ?? this.attachments,
    correctedDocuments: correctedDocuments ?? this.correctedDocuments,
  );

  Map<String, Object?> toJson() => {
    'stage': stage.name,
    'completedStages': completedStages.map((value) => value.name).toList(),
    'nextAction': nextAction,
    'rejectionReport': rejectionReport?.toJson(),
    'pendingPortalHandoff': pendingPortalHandoff?.toJson(),
    'events': events.map((event) => event.toJson()).toList(),
    'attachments': attachments
        .map((attachment) => attachment.toJson())
        .toList(),
    'correctedDocuments': correctedDocuments
        .map((record) => record.toJson())
        .toList(),
  };

  factory CaseJourney.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CaseJourney();
    final rawReport = json['rejectionReport'];
    final rawHandoff = json['pendingPortalHandoff'];
    return CaseJourney(
      stage: _enumValue(
        JourneyStage.values,
        json['stage'],
        JourneyStage.selectScheme,
      ),
      completedStages: (json['completedStages'] as List? ?? const [])
          .whereType<String>()
          .map(
            (value) => _enumValue(
              JourneyStage.values,
              value,
              JourneyStage.selectScheme,
            ),
          )
          .toSet(),
      nextAction: json['nextAction'] as String? ?? '',
      rejectionReport: rawReport is Map
          ? RejectionReport.fromJson(Map<String, dynamic>.from(rawReport))
          : null,
      pendingPortalHandoff: rawHandoff is Map
          ? ExternalPortalHandoff.fromJson(
              Map<String, dynamic>.from(rawHandoff),
            )
          : null,
      events: _parseList(json['events'], JourneyEvent.fromJson),
      attachments: _parseList(json['attachments'], JourneyAttachment.fromJson),
      correctedDocuments: _parseList(
        json['correctedDocuments'],
        CorrectedDocumentRecord.fromJson,
      ),
    );
  }
}

List<T> _parseList<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((entry) => parse(Map<String, dynamic>.from(entry)))
      .toList(growable: false);
}

T _enumValue<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}
