enum ProcedureVerificationStatus {
  verified,
  unverified,
  illustrative,
  outdated,
}

enum OfficialLinkType {
  information,
  correctionService,
  applicationService,
  statusTracking,
  grievanceService,
  authorityContact,
}

enum ProcedureChannel { online, offline, both }

class ProcedureStep {
  const ProcedureStep({
    required this.title,
    required this.description,
    this.titleHi = '',
    this.descriptionHi = '',
    this.prerequisites = const [],
    this.requiredDocuments = const [],
    this.expectedEvidence = '',
    this.expectedEvidenceHi = '',
  });

  final String title;
  final String titleHi;
  final String description;
  final String descriptionHi;
  final List<String> prerequisites;
  final List<String> requiredDocuments;
  final String expectedEvidence;
  final String expectedEvidenceHi;
}

class OfficialServiceLink {
  const OfficialServiceLink({
    required this.name,
    required this.type,
    required this.destination,
    required this.sourceUrl,
    required this.verificationStatus,
    this.sourceName = '',
    this.sourceTitle = '',
    this.lastVerified,
  });

  final String name;
  final OfficialLinkType type;
  final Uri destination;
  final Uri? sourceUrl;
  final ProcedureVerificationStatus verificationStatus;
  final String sourceName;
  final String sourceTitle;
  final DateTime? lastVerified;

  bool get canOpen =>
      verificationStatus == ProcedureVerificationStatus.verified &&
      destination.scheme == 'https' &&
      _isGovernmentHost(destination.host) &&
      sourceUrl != null &&
      sourceUrl!.scheme == 'https' &&
      _isGovernmentHost(sourceUrl!.host);

  bool _isGovernmentHost(String host) =>
      host.toLowerCase().endsWith('.gov.in') ||
      host.toLowerCase().endsWith('.nic.in');
}

class GovernmentProcedure {
  const GovernmentProcedure({
    required this.id,
    required this.title,
    required this.description,
    required this.problemCategory,
    required this.documentTypes,
    required this.authority,
    required this.serviceName,
    required this.sourceVerification,
    required this.channel,
    required this.steps,
    required this.warnings,
    required this.offlineAlternative,
    this.titleHi = '',
    this.descriptionHi = '',
    this.warningsHi = const [],
    this.offlineAlternativeHi = '',
    this.prerequisites = const [],
    this.stateId,
    this.schemeId,
    this.requiredDocuments = const [],
    this.sourceUrl,
    this.sourceTitle = '',
    this.sourceName = '',
    this.lastVerified,
    this.availableLanguages = const ['en', 'hi'],
    this.expectedAcknowledgement = '',
    this.expectedAcknowledgementHi = '',
    this.verificationInstructions = '',
    this.verificationInstructionsHi = '',
    this.additionalNotes = '',
    this.additionalNotesHi = '',
    this.link,
    this.additionalLinks = const [],
  });

  final String id;
  final String title;
  final String titleHi;
  final String description;
  final String descriptionHi;
  final String? stateId;
  final String? schemeId;
  final String problemCategory;
  final List<String> documentTypes;
  final String authority;
  final String serviceName;
  final Uri? sourceUrl;
  final String sourceTitle;
  final String sourceName;
  final DateTime? lastVerified;
  final ProcedureVerificationStatus sourceVerification;
  final List<String> availableLanguages;
  final ProcedureChannel channel;
  final List<String> requiredDocuments;
  final List<String> prerequisites;
  final List<ProcedureStep> steps;
  final String expectedAcknowledgement;
  final String expectedAcknowledgementHi;
  final String verificationInstructions;
  final String verificationInstructionsHi;
  final String offlineAlternative;
  final List<String> warnings;
  final List<String> warningsHi;
  final String additionalNotes;
  final String additionalNotesHi;
  final String offlineAlternativeHi;
  final OfficialServiceLink? link;
  final List<OfficialServiceLink> additionalLinks;

  bool appliesTo(String? caseStateId, String? caseSchemeId) {
    final requiredStateId = stateId;
    final requiredSchemeId = schemeId;
    final stateMatches =
        requiredStateId == null ||
        (caseStateId != null &&
            requiredStateId.toUpperCase() == caseStateId.toUpperCase());
    final schemeMatches =
        requiredSchemeId == null ||
        (caseSchemeId != null &&
            requiredSchemeId.trim().toLowerCase() ==
                caseSchemeId.trim().toLowerCase());
    return stateMatches && schemeMatches;
  }
}
