import 'package:flutter/foundation.dart';

import '../models/beneficiary_case.dart';
import '../models/location.dart';
import '../services/case_backup_service.dart';
import '../services/case_repository.dart';
import '../services/correction_planner.dart';
import '../services/correction_routes.dart';
import '../services/field_authority_mapping.dart';
import '../services/image_storage_service.dart';
import '../services/location_repository.dart';
import '../services/mismatch_detector.dart';
import '../services/mismatch_review_service.dart';
import '../services/sensitive_data.dart';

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
  }) : _repository = repository ?? CaseRepository(),
       _locationRepository = locationRepository ?? const LocationRepository(),
       _imageStorageService = imageStorageService ?? ImageStorageService(),
       _correctionPlanner = correctionPlanner,
       _correctionRulesLoader =
           correctionRulesLoader ?? correctionPlanner.loadRules;

  final CaseRepository _repository;
  final LocationRepository _locationRepository;
  final ImageStorageService _imageStorageService;
  final CorrectionPlanner _correctionPlanner;
  final Future<List<PlannerAction>> Function() _correctionRulesLoader;
  late final Future<List<PlannerAction>> _correctionRules =
      _correctionRulesLoader();
  late final CaseBackupService _backupService = CaseBackupService(
    _imageStorageService,
  );
  static const _reviewService = MismatchReviewService();
  List<BeneficiaryCase> cases = [];
  LocationCatalog? locationCatalog;
  String language = 'en';
  bool onboardingComplete = false;
  bool loading = true;
  VoidCallback? _homeHandler;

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
      scheme: item.scheme.trim(),
      updatedAt: DateTime.now(),
    );
    if (previous != null && _comparisonInputsChanged(previous, candidate)) {
      candidate = candidate.copyWith(
        analysisStale: true,
        actionPlanStale: true,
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

  Future<void> saveDocument(String caseId, DocumentRecord record) async {
    final item = caseById(caseId);
    final documents = Map<DocumentType, DocumentRecord>.from(item.documents)
      ..[record.type] = record;
    final clean = record.copyWith(
      name: maskSensitiveNumbers(record.name.trim()),
      originalName: record.originalName == null
          ? null
          : maskSensitiveNumbers(record.originalName!.trim()),
      fatherName: maskSensitiveNumbers(record.fatherName.trim()),
      address: maskSensitiveNumbers(record.address.trim()),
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

  Future<String> storeDocumentImage(
    String caseId,
    DocumentType type,
    String sourcePath, {
    String? originalName,
  }) => _imageStorageService.storeImage(
    sourcePath,
    caseId: caseId,
    type: type,
    originalName: originalName,
  );

  Future<Uint8List> createCaseBackup() => _backupService.createBackup(cases);

  Future<int> restoreCaseBackup(List<int> bytes) async {
    final prepared = _backupService.validateBackup(bytes);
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
        sameList(left.applicableRuleIds, right.applicableRuleIds) &&
        left.routes.length == right.routes.length &&
        List.generate(
          left.routes.length,
          (index) => index,
        ).every((index) => _sameRoute(left.routes[index], right.routes[index]));
  }

  bool _sameRoute(CorrectionRoute left, CorrectionRoute right) =>
      left.id == right.id &&
      left.field == right.field &&
      left.category == right.category &&
      left.fixChannel == right.fixChannel &&
      left.fixChannelHi == right.fixChannelHi &&
      left.instructions == right.instructions &&
      left.instructionsHi == right.instructionsHi &&
      left.offlineFallback == right.offlineFallback &&
      left.offlineFallbackHi == right.offlineFallbackHi &&
      left.destinationUrl == right.destinationUrl &&
      left.sourceUrl == right.sourceUrl &&
      left.verifiedOn == right.verifiedOn &&
      left.scope == right.scope &&
      left.disclaimer == right.disclaimer &&
      left.disclaimerHi == right.disclaimerHi;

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
          a?.address != b?.address) {
        return true;
      }
    }
    return false;
  }
}
