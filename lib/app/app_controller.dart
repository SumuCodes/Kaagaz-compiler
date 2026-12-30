import 'package:flutter/foundation.dart';

import '../models/beneficiary_case.dart';
import '../models/case_journey.dart';
import '../models/location.dart';
import '../services/case_backup_service.dart';
import '../services/case_repository.dart';
import '../services/correction_planner.dart';
import '../services/correction_routes.dart';
import '../services/field_authority_mapping.dart';
import '../services/image_storage_service.dart';
import '../services/application_readiness_engine.dart';
import '../services/document_file_inspector.dart';
import '../services/document_evidence_verifier.dart';
import '../services/location_repository.dart';
import '../services/mismatch_detector.dart';
import '../services/mismatch_review_service.dart';
import '../services/rule_validation.dart';
import '../services/sensitive_data.dart';
import '../services/secure_payload_codec.dart';

class _ValidatedAction {
  const _ValidatedAction({required this.caseSnapshot, required this.action});

  final BeneficiaryCase caseSnapshot;
  final PlannerAction action;
}

class AppController extends ChangeNotifier {
  AppController({
    CaseRepository? repository,
    LocationRepository? locationRepository,
    ImageStorageService? imageStorageService,
    CorrectionPlanner correctionPlanner = const CorrectionPlanner(),
    Future<List<PlannerAction>> Function()? correctionRulesLoader,
    Future<RuleLoadResult> Function()? correctionRuleLoadResultLoader,
  }) : _repository = repository ?? CaseRepository(codec: SecurePayloadCodec()),
       _locationRepository = locationRepository ?? const LocationRepository(),
       _imageStorageService = imageStorageService ?? ImageStorageService(),
       _correctionPlanner = correctionPlanner,
       _correctionRuleLoadResultLoader =
           correctionRuleLoadResultLoader ??
           (correctionRulesLoader == null
               ? correctionPlanner.loadRulesWithDiagnostics
               : () async => RuleLoadResult(
                   rules: await correctionRulesLoader(),
                   diagnostics: const [],
                 ));

  final CaseRepository _repository;
  final LocationRepository _locationRepository;
  final ImageStorageService _imageStorageService;
  final CorrectionPlanner _correctionPlanner;
  final Future<RuleLoadResult> Function() _correctionRuleLoadResultLoader;
  late final Future<RuleLoadResult> _correctionRuleLoadResult =
      _correctionRuleLoadResultLoader();
  late final Future<List<PlannerAction>> _correctionRules =
      _correctionRuleLoadResult.then((result) => result.rules);
  late final CaseBackupService _backupService = CaseBackupService(
    _imageStorageService,
    codec: SecurePayloadCodec(),
  );
  static const _reviewService = MismatchReviewService();
  List<BeneficiaryCase> cases = [];
  LocationCatalog? locationCatalog;
  String language = 'en';
  bool onboardingComplete = false;
  bool loading = true;
  VoidCallback? _homeHandler;

  Future<List<PlannerAction>> get correctionRules => _correctionRules;
  Future<RuleLoadResult> get correctionRuleLoadResult =>
      _correctionRuleLoadResult;

  Future<void> initialize() async {
    locationCatalog = await _locationRepository.load();
    cases = await _repository.loadCases();
    await _migrateLegacyImagePaths();
    language = await _repository.loadLanguage();
    onboardingComplete = await _repository.loadOnboardingComplete();
    if (cases.isEmpty && !await _repository.demoWasInitialized()) {
      cases = [demoCase()];
      await _repository.saveCases(cases);
      await _repository.markDemoInitialized();
    }
    loading = false;
    notifyListeners();
  }

  BeneficiaryCase demoCase() {
    final demoState = locationCatalog?.stateById('UP');
    final demoDistrict = demoState?.districtByName('Lucknow');
    final documents = <DocumentType, DocumentRecord>{
      DocumentType.aadhaar: const DocumentRecord(
        type: DocumentType.aadhaar,
        name: 'Ramesh Kumar',
        originalName: 'Ramesh Kumar',
        fatherName: 'Mohan Kumar',
        confirmed: true,
      ),
      DocumentType.bankPassbook: const DocumentRecord(
        type: DocumentType.bankPassbook,
        name: 'Ramesh K.',
        originalName: 'Ramesh K.',
        fatherName: 'Mohan Kumar',
        confirmed: true,
      ),
      DocumentType.khatauni: const DocumentRecord(
        type: DocumentType.khatauni,
        name: 'रमेश कुमार',
        originalName: 'रमेश कुमार',
        fatherName: 'मोहन कुमार',
        confirmed: true,
      ),
    };
    return BeneficiaryCase(
      id: 'demo-ramesh-kumar',
      beneficiaryName: 'Ramesh Kumar',
      district: demoDistrict?.nameEn ?? 'Demo district',
      districtId: demoDistrict?.id ?? '',
      stateId: 'UP',
      preferredLanguage: language,
      isDemo: true,
      createdAt: DateTime(2026, 1, 1),
      documents: documents,
    );
  }

  Future<void> setLanguage(String value) async {
    if (value != 'en' && value != 'hi') {
      throw ArgumentError.value(value, 'value', 'Unsupported language.');
    }
    language = value;
    await _repository.saveLanguage(value);
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    onboardingComplete = true;
    await _repository.saveOnboardingComplete();
    notifyListeners();
  }

  Future<void> saveCase(BeneficiaryCase item) async {
    final cleanName = item.beneficiaryName.trim();
    final cleanDistrict = item.district.trim();
    final cleanState = item.state.trim();
    if (item.id.trim().isEmpty ||
        cleanName.isEmpty ||
        cleanDistrict.isEmpty ||
        cleanState.isEmpty) {
      throw StateError('requiredFields');
    }
    final index = cases.indexWhere((existing) => existing.id == item.id);
    final previous = index < 0 ? null : cases[index];
    var candidate = item.copyWith(
      beneficiaryName: maskSensitiveNumbers(cleanName),
      district: cleanDistrict,
      state: cleanState,
      stateId: LocationCatalog.canonicalStateId(item.stateId).isNotEmpty
          ? LocationCatalog.canonicalStateId(item.stateId)
          : LocationCatalog.canonicalStateId(cleanState),
      scheme: item.scheme.trim(),
      schemeId: item.schemeId ?? _schemeIdFromName(item.scheme),
      schemeRequirementVersion: item.schemeRequirementVersion == 'legacy-1'
          ? 'legacy-1'
          : item.schemeRequirementVersion,
      updatedAt: DateTime.now(),
    );
    if (previous != null && previous.schemeId != candidate.schemeId) {
      candidate = candidate.copyWith(
        journey: candidate.journey.copyWith(
          stage: JourneyStage.reviewRequirements,
          completedStages: const {},
          nextAction: 'Review scheme requirements',
        ),
      );
    }
    if (previous != null && _comparisonInputsChanged(previous, candidate)) {
      candidate = candidate.copyWith(
        analysisStale: true,
        actionPlanStale: true,
        readinessStateCode: 'grey',
        readinessReasonCodes: const ['inputs_changed'],
        readinessCalculatedAt: DateTime.now(),
        mismatchReviews: {
          for (final entry in candidate.mismatchReviews.entries)
            entry.key: entry.value.copyWith(isStale: true),
        },
      );
    }
    final updated = [...cases];
    if (index < 0) {
      updated.insert(0, candidate);
    } else {
      updated[index] = candidate;
    }
    await _persistCases(updated);
    cases = updated;
    notifyListeners();
  }

  String _schemeIdFromName(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

  Future<void> saveDocument(String caseId, DocumentRecord record) async {
    final item = caseById(caseId);
    final documents = Map<DocumentType, DocumentRecord>.from(item.documents)
      ..[record.type] = record;
    final evidence = await const DocumentEvidenceVerifier().verify(
      record,
      item.beneficiaryName,
    );
    final clean = record.copyWith(
      name: maskSensitiveNumbers(record.name.trim()),
      originalName: record.originalName == null
          ? null
          : maskSensitiveNumbers(record.originalName!.trim()),
      fatherName: maskSensitiveNumbers(record.fatherName.trim()),
      address: maskSensitiveNumbers(record.address.trim()),
      versionId: '${DateTime.now().microsecondsSinceEpoch}',
      uploadedAt: DateTime.now(),
      extractionStatus: evidence.status.name,
      extractionNote: evidence.note,
      extractedText: evidence.extractedText,
      extractionConfidence: evidence.confidence,
    );
    if (clean.status == DocumentStatus.available && clean.name.isEmpty) {
      throw StateError('requiredDocumentName');
    }
    if (clean.confirmed && clean.name.isEmpty) {
      throw StateError('requiredDocumentName');
    }
    documents[record.type] = clean;
    await saveCase(item.copyWith(documents: documents));
  }

  Future<void> setConditionalApplicability(
    String caseId,
    String requirementId,
    bool applies,
  ) async {
    if (requirementId.trim().isEmpty) {
      throw ArgumentError.value(requirementId, 'requirementId');
    }
    final item = caseById(caseId);
    final decisions = Map<String, bool>.from(item.conditionalApplicability)
      ..[requirementId.trim()] = applies;
    await saveCase(
      item.copyWith(
        conditionalApplicability: decisions,
        journey: item.journey.copyWith(
          stage: JourneyStage.uploadDocuments,
          nextAction: 'Upload applicable documents',
        ),
      ),
    );
  }

  Future<void> saveReadinessReport(
    String caseId,
    ApplicationReadinessReport report,
  ) async {
    final item = caseById(caseId);
    await saveCase(
      item.copyWith(
        readinessStateCode: report.state.name,
        readinessReasonCodes: report.reasonCodes,
        readinessCalculatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> saveCorrectedDocument(
    String caseId,
    DocumentRecord record, {
    required DateTime correctionDate,
    required String authority,
    String acknowledgement = '',
    String notes = '',
  }) async {
    final item = caseById(caseId);
    final previous = item.documents[record.type];
    if (previous == null ||
        previous.status != DocumentStatus.available ||
        previous.name.trim().isEmpty) {
      throw StateError('previousDocumentRequired');
    }
    if (record.status != DocumentStatus.available ||
        record.name.trim().isEmpty ||
        !record.confirmed) {
      throw StateError('correctedDocumentReviewRequired');
    }
    if (authority.trim().isEmpty) {
      throw StateError('correctionAuthorityRequired');
    }
    final evidence = await const DocumentEvidenceVerifier().verify(
      record,
      item.beneficiaryName,
    );
    final cleaned = _cleanDocumentRecord(record).copyWith(
      extractionStatus: evidence.status.name,
      extractionNote: evidence.note,
      extractedText: evidence.extractedText,
      extractionConfidence: evidence.confidence,
      versionId: '${DateTime.now().microsecondsSinceEpoch}',
      uploadedAt: DateTime.now(),
    );
    final documents = Map<DocumentType, DocumentRecord>.from(item.documents)
      ..[record.type] = cleaned;
    final history = [
      ...item.journey.correctedDocuments,
      CorrectedDocumentRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        type: record.type,
        previousVersion: previous,
        correctionDate: correctionDate,
        authority: maskSensitiveNumbers(authority.trim()),
        status: CorrectionVerificationStatus.awaitingExternalVerification,
        createdAt: DateTime.now(),
        acknowledgement: maskSensitiveNumbers(acknowledgement.trim()),
        notes: maskSensitiveNumbers(notes.trim()),
      ),
    ];
    await saveCase(
      item.copyWith(
        documents: documents,
        journey: item.journey.copyWith(correctedDocuments: history),
      ),
    );
  }

  Future<void> saveRejectionReport(
    String caseId, {
    required String reason,
    required String message,
    required RejectionReportStatus status,
  }) async {
    final item = caseById(caseId);
    if (reason.trim().isEmpty && message.trim().isEmpty) {
      await saveCase(
        item.copyWith(
          journey: item.journey.copyWith(removeRejectionReport: true),
        ),
      );
      return;
    }
    await saveCase(
      item.copyWith(
        journey: item.journey.copyWith(
          rejectionReport: RejectionReport(
            reason: maskSensitiveNumbers(reason.trim()),
            message: maskSensitiveNumbers(message.trim()),
            status: status,
            updatedAt: DateTime.now(),
          ),
        ),
      ),
    );
  }

  Future<void> recordJourneyEvent(
    String caseId, {
    required JourneyEventType type,
    DateTime? occurredAt,
    String department = '',
    String referenceNumber = '',
    String notes = '',
    String nextAction = '',
    List<String> attachmentIds = const [],
  }) async {
    final item = caseById(caseId);
    final events = [
      ...item.journey.events,
      JourneyEvent(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        type: type,
        createdAt: occurredAt ?? DateTime.now(),
        department: maskSensitiveNumbers(department.trim()),
        referenceNumber: maskSensitiveNumbers(referenceNumber.trim()),
        notes: maskSensitiveNumbers(notes.trim()),
        nextAction: maskSensitiveNumbers(nextAction.trim()),
        attachmentIds: attachmentIds,
      ),
    ];
    await saveCase(
      item.copyWith(journey: item.journey.copyWith(events: events)),
    );
  }

  Future<JourneyAttachment> addJourneyAttachment(
    String caseId,
    String sourcePath, {
    required String category,
    String? originalName,
  }) async {
    final item = caseById(caseId);
    final inspection = await const DocumentFileInspector().inspect(
      sourcePath,
      originalName: originalName,
    );
    if (!inspection.canProcess) {
      throw StateError('documentFile${inspection.status.name}');
    }
    final storedPath = await _imageStorageService.storeCaseAttachment(
      sourcePath,
      caseId: caseId,
      category: category,
      originalName: originalName,
    );
    final attachment = JourneyAttachment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: maskSensitiveNumbers(
        originalName ?? sourcePath.split(RegExp(r'[/\\]')).last,
      ),
      path: storedPath,
      category: category,
      createdAt: DateTime.now(),
    );
    try {
      await saveCase(
        item.copyWith(
          journey: item.journey.copyWith(
            attachments: [...item.journey.attachments, attachment],
          ),
        ),
      );
    } on Object {
      await _imageStorageService.deleteIfUnreferenced(storedPath, cases);
      rethrow;
    }
    return attachment;
  }

  Future<bool> removeJourneyAttachment(
    String caseId,
    String attachmentId,
  ) async {
    final item = caseById(caseId);
    final attachmentIndex = item.journey.attachments.indexWhere(
      (value) => value.id == attachmentId,
    );
    if (attachmentIndex < 0) throw StateError('attachmentUnavailable');
    final attachment = item.journey.attachments[attachmentIndex];
    final attachments = item.journey.attachments
        .where((value) => value.id != attachmentId)
        .toList(growable: false);
    final events = item.journey.events
        .map(
          (event) => event.copyWith(
            attachmentIds: event.attachmentIds
                .where((id) => id != attachmentId)
                .toList(growable: false),
          ),
        )
        .toList(growable: false);
    await saveCase(
      item.copyWith(
        journey: item.journey.copyWith(
          attachments: attachments,
          events: events,
        ),
      ),
    );
    return _imageStorageService.deleteIfUnreferenced(attachment.path, cases);
  }

  Future<ExternalPortalHandoff> beginExternalPortalHandoff(
    String caseId, {
    required String serviceName,
    required String host,
  }) async {
    final item = caseById(caseId);
    if (serviceName.trim().isEmpty || host.trim().isEmpty) {
      throw ArgumentError('An external service name and host are required.');
    }
    if (item.journey.pendingPortalHandoff != null) {
      throw StateError('portalHandoffAlreadyPending');
    }
    final handoff = ExternalPortalHandoff(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      serviceName: maskSensitiveNumbers(serviceName.trim()),
      host: host.trim().toLowerCase(),
      startedAt: DateTime.now(),
    );
    await saveCase(
      item.copyWith(
        journey: item.journey.copyWith(pendingPortalHandoff: handoff),
      ),
    );
    return handoff;
  }

  Future<void> completeExternalPortalHandoff(
    String caseId,
    String handoffId, {
    required String notes,
  }) async {
    final item = caseById(caseId);
    final handoff = item.journey.pendingPortalHandoff;
    if (handoff == null || handoff.id != handoffId) {
      throw StateError('portalHandoffOutOfDate');
    }
    final events = [
      ...item.journey.events,
      JourneyEvent(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        type: JourneyEventType.externalServiceVisited,
        createdAt: DateTime.now(),
        department: handoff.serviceName,
        notes: maskSensitiveNumbers(notes.trim()),
      ),
    ];
    await saveCase(
      item.copyWith(
        journey: item.journey.copyWith(
          removePendingPortalHandoff: true,
          events: events,
        ),
      ),
    );
  }

  Future<void> dismissExternalPortalHandoff(
    String caseId,
    String handoffId,
  ) async {
    final item = caseById(caseId);
    if (item.journey.pendingPortalHandoff?.id != handoffId) {
      throw StateError('portalHandoffOutOfDate');
    }
    await saveCase(
      item.copyWith(
        journey: item.journey.copyWith(removePendingPortalHandoff: true),
      ),
    );
  }

  Future<void> markCorrectedDocumentReviewed(
    String caseId,
    String correctionId,
  ) async {
    final item = caseById(caseId);
    final records = item.journey.correctedDocuments;
    final index = records.indexWhere((record) => record.id == correctionId);
    if (index < 0) throw StateError('correctionRecordOutOfDate');
    final correction = records[index];
    final updated = [...records];
    updated[index] = CorrectedDocumentRecord(
      id: correction.id,
      type: correction.type,
      previousVersion: correction.previousVersion,
      correctionDate: correction.correctionDate,
      authority: correction.authority,
      status: CorrectionVerificationStatus.reviewedByUser,
      createdAt: correction.createdAt,
      acknowledgement: correction.acknowledgement,
      notes: correction.notes,
    );
    await saveCase(
      item.copyWith(
        journey: item.journey.copyWith(correctedDocuments: updated),
      ),
    );
  }

  DocumentRecord _cleanDocumentRecord(DocumentRecord record) => record.copyWith(
    name: maskSensitiveNumbers(record.name.trim()),
    originalName: record.originalName == null
        ? null
        : maskSensitiveNumbers(record.originalName!.trim()),
    fatherName: maskSensitiveNumbers(record.fatherName.trim()),
    address: maskSensitiveNumbers(record.address.trim()),
  );

  Future<String> storeDocumentImage(
    String caseId,
    DocumentType type,
    String sourcePath, {
    String? originalName,
  }) async {
    final inspection = await const DocumentFileInspector().inspect(
      sourcePath,
      originalName: originalName,
    );
    if (!inspection.canProcess) {
      throw StateError('documentFile${inspection.status.name}');
    }
    return _imageStorageService.storeImage(
      sourcePath,
      caseId: caseId,
      type: type,
      originalName: originalName,
    );
  }

  Future<Uint8List> createCaseBackup() => _backupService.createBackup(cases);

  Future<int> restoreCaseBackup(List<int> bytes) async {
    final prepared = await _backupService.validateBackupAsync(bytes);
    final existingIds = cases.map((item) => item.id).toSet();
    if (prepared.cases.any((item) => existingIds.contains(item.id))) {
      throw const CaseBackupException('duplicateExistingCaseIds');
    }

    late final List<BeneficiaryCase> restored;
    try {
      restored = await _backupService.storeAttachments(prepared);
    } on CaseBackupException {
      rethrow;
    } on Object {
      throw const CaseBackupException('restoreFailed');
    }
    final updatedCases = [...cases, ...restored];
    try {
      if (!await _repository.saveCases(updatedCases)) {
        throw const CaseBackupException('restoreFailed');
      }
    } on CaseBackupException {
      rethrow;
    } on Object {
      throw const CaseBackupException('restoreFailed');
    }

    cases = updatedCases;
    notifyListeners();
    return restored.length;
  }

  Future<void> _migrateLegacyImagePaths() async {
    var migratedAny = false;
    final migratedCases = <BeneficiaryCase>[];
    for (final item in cases) {
      final documents = Map<DocumentType, DocumentRecord>.from(item.documents);
      var migratedCase = false;
      for (final entry in item.documents.entries) {
        final oldPath = entry.value.imagePath;
        if (oldPath == null || oldPath.isEmpty) continue;
        try {
          if (await _imageStorageService.isManagedImage(oldPath) ||
              !await _imageStorageService.imageExists(oldPath)) {
            continue;
          }
          final managedPath = await _imageStorageService.storeImage(
            oldPath,
            caseId: item.id,
            type: entry.key,
            originalName: entry.value.imageName ?? oldPath,
          );
          if (await _imageStorageService.imageExists(managedPath)) {
            documents[entry.key] = entry.value.copyWith(imagePath: managedPath);
            migratedCase = true;
          }
        } on Object {
          // Keep the original record and path when migration is unavailable.
        }
      }
      migratedAny = migratedAny || migratedCase;
      migratedCases.add(
        migratedCase ? item.copyWith(documents: documents) : item,
      );
    }

    if (!migratedAny) return;
    try {
      // Only switch in-memory references after the complete updated case list
      // has been persisted. The original files are intentionally retained.
      if (await _repository.saveCases(migratedCases)) {
        cases = migratedCases;
      }
    } on Object {
      // A failed save leaves the old references intact and usable.
    }
  }

  Future<void> reconcileMismatchReviews(
    String caseId,
    List<FieldComparison> comparisons,
  ) async {
    final item = caseById(caseId);
    final reviews = _reviewService.reconcile(item.mismatchReviews, comparisons);
    final historical = <String>{...item.historicalCompletedActionIds};
    var completed = Set<String>.from(item.completedActionIds);
    if (item.actionPlanStale) {
      historical.addAll(completed);
      completed = <String>{};
    } else {
      final rules = await _correctionRules;
      final oldPlan = _regenerateActionPlan(
        item,
        rules,
        comparisons,
        item.mismatchReviews,
      );
      final reconciledItem = item.copyWith(mismatchReviews: reviews);
      final newPlan = _regenerateActionPlan(
        reconciledItem,
        rules,
        comparisons,
        reviews,
      );
      final oldIds = oldPlan.map((action) => action.id).toSet();
      final newIds = newPlan.map((action) => action.id).toSet();
      final noLongerApplicable = oldIds.difference(newIds);
      historical.addAll(completed.intersection(noLongerApplicable));
      completed.removeAll(noLongerApplicable);
    }
    await saveCase(
      item.copyWith(
        mismatchReviews: reviews,
        analysisCheckedAt: DateTime.now(),
        analysisStale: false,
        actionPlanStale: false,
        completedActionIds: completed,
        historicalCompletedActionIds: historical,
      ),
    );
  }

  Future<void> setMismatchReview(
    String caseId,
    String comparisonKey,
    MismatchDecision decision,
    String note,
  ) async {
    final item = caseById(caseId);
    final reviews = Map<String, MismatchReview>.from(item.mismatchReviews);
    if (!reviews.containsKey(comparisonKey)) {
      throw StateError(
        'Mismatch review is out of date. Run consistency check again.',
      );
    }
    reviews[comparisonKey] = MismatchReview(
      decision: decision,
      note: maskSensitiveNumbers(note.trim()),
    );
    final comparisons = const MismatchDetector().compareCase(item);
    final rules = await _correctionRules;
    final oldPlan = _regenerateActionPlan(
      item,
      rules,
      comparisons,
      item.mismatchReviews,
    );
    final updatedItem = item.copyWith(mismatchReviews: reviews);
    final newPlan = _regenerateActionPlan(
      updatedItem,
      rules,
      comparisons,
      reviews,
    );
    final oldIds = oldPlan.map((action) => action.id).toSet();
    final newIds = newPlan.map((action) => action.id).toSet();
    final noLongerApplicable = oldIds.difference(newIds);
    final completed = Set<String>.from(item.completedActionIds)
      ..removeAll(noLongerApplicable);
    final historical = <String>{...item.historicalCompletedActionIds}
      ..addAll(item.completedActionIds.intersection(noLongerApplicable));
    await saveCase(
      updatedItem.copyWith(
        completedActionIds: completed,
        historicalCompletedActionIds: historical,
      ),
    );
  }

  List<PlannerAction> _regenerateActionPlan(
    BeneficiaryCase item,
    List<PlannerAction> rules,
    List<FieldComparison> comparisons,
    Map<String, MismatchReview> reviews,
  ) {
    final needsVerificationKeys = comparisons
        .where((comparison) {
          if (!comparison.needsAttention) return false;
          final review = reviews[comparison.reviewKey];
          return review == null ||
              (!review.isStale &&
                  (review.decision == MismatchDecision.unresolved ||
                      review.decision == MismatchDecision.needsVerification));
        })
        .map((comparison) => comparison.reviewKey)
        .toSet();
    final notesByComparison = {
      for (final entry in reviews.entries)
        if (!entry.value.isStale && entry.value.note.isNotEmpty)
          entry.key: entry.value.note,
    };
    final staleComparisonKeys = {
      for (final entry in reviews.entries)
        if (entry.value.isStale) entry.key,
    };
    final plan = _correctionPlanner.forCase(
      rules,
      comparisons,
      needsVerificationKeys: needsVerificationKeys,
      notesByComparison: notesByComparison,
      staleComparisonKeys: staleComparisonKeys,
    );
    _correctionPlanner.validateDependencies(plan);
    return plan;
  }

  Future<void> setActionCompleted(
    String caseId,
    PlannerAction action,
    bool completed,
    List<PlannerAction> allActions,
  ) async {
    final initialItem = caseById(caseId);
    if (initialItem.analysisStale || initialItem.actionPlanStale) {
      throw StateError('actionPlanStale');
    }
    final validated = await _currentAction(caseId, action, allActions);
    final item = caseById(caseId);
    if (!identical(item, validated.caseSnapshot) ||
        item.analysisStale ||
        item.actionPlanStale) {
      throw StateError('actionPlanStale');
    }
    final currentAction = validated.action;
    if (completed) {
      final completedIds = item.completedActionIds;
      final unmet = currentAction.prerequisites.where(
        (id) => !completedIds.contains(id),
      );
      if (unmet.isNotEmpty) {
        throw StateError('completePrerequisite');
      }
    } else {
      final dependentDone = allActions.any(
        (candidate) =>
            candidate.prerequisites.contains(currentAction.id) &&
            item.completedActionIds.contains(candidate.id),
      );
      if (dependentDone) {
        throw StateError('undoDependent');
      }
    }
    final completedIds = Set<String>.from(item.completedActionIds);
    completed
        ? completedIds.add(currentAction.id)
        : completedIds.remove(currentAction.id);
    await saveCase(item.copyWith(completedActionIds: completedIds));
  }

  Future<_ValidatedAction> _currentAction(
    String caseId,
    PlannerAction requested,
    List<PlannerAction> allActions,
  ) async {
    final rules = await _correctionRules;
    final item = caseById(caseId);
    if (item.analysisStale || item.actionPlanStale) {
      throw StateError('actionPlanStale');
    }
    final comparisons = const MismatchDetector().compareCase(item);
    final needsVerificationKeys = comparisons
        .where((comparison) {
          if (!comparison.needsAttention) return false;
          final review = item.mismatchReviews[comparison.reviewKey];
          return review == null ||
              (!review.isStale &&
                  (review.decision == MismatchDecision.unresolved ||
                      review.decision == MismatchDecision.needsVerification));
        })
        .map((comparison) => comparison.reviewKey)
        .toSet();
    final notesByComparison = {
      for (final entry in item.mismatchReviews.entries)
        if (!entry.value.isStale && entry.value.note.isNotEmpty)
          entry.key: entry.value.note,
    };
    final staleComparisonKeys = {
      for (final entry in item.mismatchReviews.entries)
        if (entry.value.isStale) entry.key,
    };

    late final List<PlannerAction> currentPlan;
    try {
      _correctionPlanner.validateDependencies(allActions);
      currentPlan = _correctionPlanner.forCase(
        rules,
        comparisons,
        needsVerificationKeys: needsVerificationKeys,
        notesByComparison: notesByComparison,
        staleComparisonKeys: staleComparisonKeys,
      );
      _correctionPlanner.validateDependencies(currentPlan);
    } on FormatException {
      throw StateError('actionPlanStale');
    }
    if (!_sameActionList(allActions, currentPlan)) {
      throw StateError('actionPlanStale');
    }
    final matches = currentPlan.where((action) => action.id == requested.id);
    if (matches.length != 1 ||
        !_sameActionDefinition(requested, matches.single)) {
      throw StateError('actionPlanStale');
    }
    return _ValidatedAction(caseSnapshot: item, action: matches.single);
  }

  bool _sameActionList(List<PlannerAction> left, List<PlannerAction> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (!_sameActionDefinition(left[index], right[index])) return false;
    }
    return true;
  }

  bool _sameActionDefinition(PlannerAction left, PlannerAction right) {
    bool sameList<T>(List<T> a, List<T> b) {
      if (a.length != b.length) return false;
      for (var index = 0; index < a.length; index++) {
        if (a[index] != b[index]) return false;
      }
      return true;
    }

    bool sameAssessment(
      FieldAuthorityAssessment? a,
      FieldAuthorityAssessment? b,
    ) {
      if (a == null || b == null) return a == b;
      return a.field == b.field &&
          a.domain == b.domain &&
          a.supportedInApp == b.supportedInApp &&
          sameList(a.references, b.references);
    }

    return left.id == right.id &&
        left.description == right.description &&
        left.descriptionHi == right.descriptionHi &&
        left.jurisdiction == right.jurisdiction &&
        left.scheme == right.scheme &&
        left.relevantDocument == right.relevantDocument &&
        sameList(left.prerequisites, right.prerequisites) &&
        left.office == right.office &&
        left.officeHi == right.officeHi &&
        left.preparation == right.preparation &&
        left.preparationHi == right.preparationHi &&
        left.sourceUrl == right.sourceUrl &&
        left.verificationStatus == right.verificationStatus &&
        left.effectiveDate == right.effectiveDate &&
        left.lastVerified == right.lastVerified &&
        left.priority == right.priority &&
        left.comparisonKey == right.comparisonKey &&
        left.comparisonField == right.comparisonField &&
        left.leftDocument == right.leftDocument &&
        left.rightDocument == right.rightDocument &&
        left.leftValue == right.leftValue &&
        left.rightValue == right.rightValue &&
        sameAssessment(left.authorityAssessment, right.authorityAssessment) &&
        left.whyItMatters == right.whyItMatters &&
        left.manualFallback == right.manualFallback &&
        left.reviewNote == right.reviewNote &&
        left.suggestedChannel == right.suggestedChannel &&
        left.sourceName == right.sourceName &&
        left.ruleVersion == right.ruleVersion &&
        left.sourceDisclaimer == right.sourceDisclaimer &&
        left.sourceFreshness == right.sourceFreshness &&
        left.sourceVerificationStatus == right.sourceVerificationStatus &&
        sameList(left.applicableRuleIds, right.applicableRuleIds) &&
        left.routes.length == right.routes.length &&
        List.generate(
          left.routes.length,
          (index) => index,
        ).every((index) => _sameRoute(left.routes[index], right.routes[index]));
  }

  bool _sameRoute(CorrectionRoute left, CorrectionRoute right) {
    if (left.id != right.id ||
        left.field != right.field ||
        left.category != right.category ||
        left.fixChannel != right.fixChannel ||
        left.fixChannelHi != right.fixChannelHi ||
        left.instructions != right.instructions ||
        left.instructionsHi != right.instructionsHi ||
        left.offlineFallback != right.offlineFallback ||
        left.offlineFallbackHi != right.offlineFallbackHi ||
        left.destinationUrl != right.destinationUrl ||
        left.sourceUrl != right.sourceUrl ||
        left.verifiedOn != right.verifiedOn ||
        left.scope != right.scope ||
        left.kind != right.kind ||
        left.schemeId != right.schemeId ||
        left.stateId != right.stateId ||
        left.sourceName != right.sourceName ||
        left.sourceTitle != right.sourceTitle ||
        left.disclaimer != right.disclaimer ||
        left.disclaimerHi != right.disclaimerHi ||
        left.steps.length != right.steps.length) {
      return false;
    }

    for (var index = 0; index < left.steps.length; index++) {
      final a = left.steps[index];
      final b = right.steps[index];
      if (a.title != b.title ||
          a.titleHi != b.titleHi ||
          a.description != b.description ||
          a.descriptionHi != b.descriptionHi ||
          a.expectedEvidence != b.expectedEvidence ||
          a.expectedEvidenceHi != b.expectedEvidenceHi ||
          !_sameStringList(a.prerequisites, b.prerequisites) ||
          !_sameStringList(a.requiredDocuments, b.requiredDocuments)) {
        return false;
      }
    }
    return true;
  }

  bool _sameStringList(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }

  BeneficiaryCase caseById(String id) {
    return cases.firstWhere((item) => item.id == id);
  }

  String localizedStateName(String stateId, String language, String fallback) {
    return locationCatalog?.stateById(stateId)?.localizedName(language) ??
        fallback;
  }

  String districtName(String stateId, String districtId, String fallback) {
    return locationCatalog
            ?.stateById(stateId)
            ?.districtById(districtId)
            ?.nameEn ??
        fallback;
  }

  void setHomeHandler(VoidCallback? handler) {
    _homeHandler = handler;
  }

  void requestHome() {
    _homeHandler?.call();
  }

  Future<bool> deleteCase(String id) async {
    final removed = cases.where((item) => item.id == id).toList();
    if (removed.isEmpty) return true;
    final updated = cases.where((item) => item.id != id).toList();
    await _persistCases(updated);
    cases = updated;
    notifyListeners();
    var cleanupSucceeded = true;
    final attachmentPaths = removed
        .expand((item) => item.documents.values)
        .map((record) => record.imagePath)
        .whereType<String>()
        .toSet();
    for (final item in removed) {
      attachmentPaths
        ..addAll(
          item.journey.correctedDocuments
              .map((record) => record.previousVersion.imagePath)
              .whereType<String>(),
        )
        ..addAll(item.journey.attachments.map((attachment) => attachment.path));
    }
    for (final path in attachmentPaths) {
      if (!await _imageStorageService.deleteIfUnreferenced(path, updated)) {
        cleanupSucceeded = false;
      }
    }
    return cleanupSucceeded;
  }

  Future<void> clearDemoCases() async {
    final removed = cases.where((item) => item.isDemo).toList();
    final updated = cases.where((item) => !item.isDemo).toList();
    await _persistCases(updated);
    cases = updated;
    await _repository.markDemoInitialized();
    notifyListeners();
    final paths = removed
        .expand((item) => item.documents.values)
        .map((record) => record.imagePath)
        .whereType<String>()
        .toSet();
    for (final item in removed) {
      paths
        ..addAll(
          item.journey.correctedDocuments
              .map((record) => record.previousVersion.imagePath)
              .whereType<String>(),
        )
        ..addAll(item.journey.attachments.map((attachment) => attachment.path));
    }
    for (final path in paths) {
      await _imageStorageService.deleteIfUnreferenced(path, updated);
    }
  }

  Future<void> _persistCases(List<BeneficiaryCase> candidate) async {
    try {
      if (!await _repository.saveCases(candidate)) {
        throw StateError('saveFailed');
      }
    } on Object {
      throw StateError('saveFailed');
    }
  }

  bool _comparisonInputsChanged(BeneficiaryCase before, BeneficiaryCase after) {
    if (before.beneficiaryName != after.beneficiaryName ||
        before.stateId != after.stateId ||
        before.districtId != after.districtId ||
        before.scheme != after.scheme) {
      return true;
    }
    for (final type in DocumentType.values) {
      final a = before.documents[type];
      final b = after.documents[type];
      if (a?.status != b?.status ||
          a?.name != b?.name ||
          a?.fatherName != b?.fatherName ||
          a?.address != b?.address ||
          a?.imagePath != b?.imagePath ||
          a?.imageName != b?.imageName ||
          a?.confirmed != b?.confirmed ||
          a?.versionId != b?.versionId ||
          a?.extractionStatus != b?.extractionStatus ||
          a?.extractionConfidence != b?.extractionConfidence) {
        return true;
      }
    }
    return false;
  }
}
