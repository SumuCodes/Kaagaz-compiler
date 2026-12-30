import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../models/beneficiary_case.dart';
import '../../models/case_journey.dart';
import '../../models/government_procedure.dart';
import '../../services/application_readiness_engine.dart';
import '../../services/document_checklist_service.dart';
import '../../services/government_procedure_engine.dart';
import '../../services/mismatch_detector.dart';
import '../../services/image_storage_service.dart';
import '../../services/rejection_diagnosis_engine.dart';
import '../../services/sensitive_data.dart';
import '../../widgets/common.dart';
import 'pdf_attachment_viewer.dart';
import '../schemes/government_directory_screen.dart';

class CaseJourneyScreen extends StatefulWidget {
  const CaseJourneyScreen({
    super.key,
    required this.controller,
    required this.caseId,
  });

  final AppController controller;
  final String caseId;

  @override
  State<CaseJourneyScreen> createState() => _CaseJourneyScreenState();
}

class _CaseJourneyScreenState extends State<CaseJourneyScreen> {
  final _reason = TextEditingController();
  final _rejectionMessage = TextEditingController();
  final _department = TextEditingController();
  final _reference = TextEditingController();
  final _eventNotes = TextEditingController();
  final _nextAction = TextEditingController();
  RejectionReportStatus _rejectionStatus = RejectionReportStatus.reported;
  JourneyEventType _eventType = JourneyEventType.applicationPrepared;
  DateTime _eventDate = DateTime.now();
  bool _saving = false;
  ExternalPortalHandoff? _pendingPortalReturn;

  @override
  void initState() {
    super.initState();
    final report = widget.controller
        .caseById(widget.caseId)
        .journey
        .rejectionReport;
    _reason.text = report?.reason ?? '';
    _rejectionMessage.text = report?.message ?? '';
    _rejectionStatus = report?.status ?? RejectionReportStatus.reported;
    _pendingPortalReturn = widget.controller
        .caseById(widget.caseId)
        .journey
        .pendingPortalHandoff;
  }

  @override
  void dispose() {
    _reason.dispose();
    _rejectionMessage.dispose();
    _department.dispose();
    _reference.dispose();
    _eventNotes.dispose();
    _nextAction.dispose();
    super.dispose();
  }

  Future<void> _saveRejectionReport() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.saveRejectionReport(
        widget.caseId,
        reason: _reason.text,
        message: _rejectionMessage.text,
        status: _rejectionStatus,
      );
      if (mounted) _showMessage('journeySaved');
    } on Object {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _recordEvent() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.recordJourneyEvent(
        widget.caseId,
        type: _eventType,
        occurredAt: _eventDate,
        department: _department.text,
        referenceNumber: _reference.text,
        notes: _eventNotes.text,
        nextAction: _nextAction.text,
      );
      _reference.clear();
      _eventNotes.clear();
      if (mounted) _showMessage('journeyEventSaved');
    } on Object {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _attachReceipt() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final selected = await FilePicker.pickFile(type: FileType.any);
      if (selected == null || !mounted) return;
      final length = await selected.length();
      if (length != null && length > 64 * 1024 * 1024) {
        _showMessage('attachmentTooLarge');
        return;
      }
      final path = selected.path;
      if (path == null || path.isEmpty) {
        _showMessage('attachmentUnavailable');
        return;
      }
      final attachment = await widget.controller.addJourneyAttachment(
        widget.caseId,
        path,
        category: 'application_evidence',
        originalName: selected.name,
      );
      await widget.controller.recordJourneyEvent(
        widget.caseId,
        type: _eventType,
        occurredAt: _eventDate,
        department: _department.text,
        referenceNumber: _reference.text,
        notes: _eventNotes.text,
        nextAction: _nextAction.text,
        attachmentIds: [attachment.id],
      );
      _reference.clear();
      _eventNotes.clear();
      if (mounted) _showMessage('journeyEventSaved');
    } on Object {
      if (mounted) _showMessage('attachmentFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openLink(OfficialServiceLink link) async {
    if (!link.canOpen) return;
    if (link.type == OfficialLinkType.applicationService) {
      final item = widget.controller.caseById(widget.caseId);
      final comparisons = const MismatchDetector().compareCase(
        item,
        includedTypes: const DocumentChecklistService()
            .forCase(item)
            .map((entry) => entry.type)
            .toSet(),
      );
      final readiness = const ApplicationReadinessEngine().assess(
        item,
        comparisons,
      );
      if (!readiness.canClaimApplicationReadiness) {
        _showMessage('portalRequiresGreenReadiness');
        return;
      }
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(dialogContext, 'externalServiceTitle')),
        content: Text(
          '${tr(dialogContext, 'externalServiceWarning')}\n\n'
          '${link.destination.host}\n\n'
          '${tr(dialogContext, 'neverShareSecrets')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(dialogContext, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(dialogContext, 'openService')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_saving || _pendingPortalReturn != null) return;
    setState(() => _saving = true);
    try {
      final handoff = await widget.controller.beginExternalPortalHandoff(
        widget.caseId,
        serviceName: link.sourceName.isEmpty ? link.name : link.sourceName,
        host: link.destination.host,
      );
      if (mounted) setState(() => _pendingPortalReturn = handoff);
      var opened = false;
      try {
        opened = await launchUrl(
          link.destination,
          mode: LaunchMode.externalApplication,
        );
      } on Object {
        opened = false;
      }
      if (!opened) {
        await widget.controller.dismissExternalPortalHandoff(
          widget.caseId,
          handoff.id,
        );
        if (mounted) {
          setState(() => _pendingPortalReturn = null);
          _showMessage('serviceCouldNotOpen');
        }
      }
    } on Object {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _recordPortalVisit(ExternalPortalHandoff handoff) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.completeExternalPortalHandoff(
        widget.caseId,
        handoff.id,
        notes: tr(context, 'recordedLocallyOnly'),
      );
      if (mounted) {
        setState(() => _pendingPortalReturn = null);
        _showMessage('portalVisitRecorded');
      }
    } on Object {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _dismissPortalReturn(ExternalPortalHandoff handoff) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.dismissExternalPortalHandoff(
        widget.caseId,
        handoff.id,
      );
      if (mounted) setState(() => _pendingPortalReturn = null);
    } on Object {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _markReviewed(CorrectedDocumentRecord correction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(dialogContext, 'markReviewedByMe')),
        content: Text(tr(dialogContext, 'reviewedNotVerifiedWarning')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(dialogContext, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(dialogContext, 'markReviewedByMe')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.controller.markCorrectedDocumentReviewed(
        widget.caseId,
        correction.id,
      );
    } on Object {
      if (mounted) _showMessage('saveFailed');
    }
  }

  void _showMessage(String key) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, key))));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final item = widget.controller.caseById(widget.caseId);
        final comparisons = const MismatchDetector().compareCase(
          item,
          includedTypes: const DocumentChecklistService()
              .forCase(item)
              .map((entry) => entry.type)
              .toSet(),
        );
        final readiness = const ApplicationReadinessEngine().assess(
          item,
          comparisons,
        );
        const procedureEngine = GovernmentProcedureEngine();
        final procedures = [
          for (final comparison in comparisons.where(
            (value) => value.needsAttention,
          ))
            ...procedureEngine.proceduresForComparison(comparison),
        ];
        final applicationGuide = procedureEngine.applicationGuideForScheme(
          item.scheme,
        );
        return Scaffold(
          appBar: AppBar(title: Text(tr(context, 'guidedAssistance'))),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              PageTitle(
                title: tr(context, 'guidedAssistance'),
                subtitle:
                    '${item.district}, ${widget.controller.localizedStateName(item.stateId, widget.controller.language, item.state)} · ${item.scheme}',
              ),
              if (_saving)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Semantics(
                    label: tr(context, 'savingProgress'),
                    child: const LinearProgressIndicator(),
                  ),
                ),
              const SizedBox(height: 12),
              _warning(context, tr(context, 'notEligibilityDecision')),
              const SizedBox(height: 16),
              _sectionTitle(context, 'rejectionDiagnosis'),
              Text(
                tr(context, 'rejectionEntryExplanation'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _reason,
                decoration: InputDecoration(
                  labelText: tr(context, 'rejectionReason'),
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _rejectionMessage,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: tr(context, 'rejectionMessage'),
                  helperText: tr(context, 'rejectionMessagePrivate'),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<RejectionReportStatus>(
                initialValue: _rejectionStatus,
                decoration: InputDecoration(
                  labelText: tr(context, 'rejectionReviewStatus'),
                ),
                items: RejectionReportStatus.values
                    .map(
                      (status) => DropdownMenuItem(
                        value: status,
                        child: Text(tr(context, _rejectionStatusKey(status))),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _rejectionStatus = value);
                },
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _saving ? null : _saveRejectionReport,
                icon: const Icon(Icons.save_outlined),
                label: Text(tr(context, 'saveRejectionReport')),
              ),
              const SizedBox(height: 18),
              _sectionTitle(context, 'possibleFindings'),
              _diagnosisFindings(context, item, comparisons),
              const SizedBox(height: 18),
              _sectionTitle(context, 'documentReadiness'),
              _readiness(context, item, readiness),
              const SizedBox(height: 18),
              _sectionTitle(context, 'procedureGuidance'),
              Text(
                tr(context, 'procedureGuidanceDisclaimer'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (procedures.isEmpty)
                _infoCard(context, 'noProcedureConfigured')
              else
                ...procedures.map((procedure) => _procedureCard(procedure)),
              if (!procedures.any((procedure) => procedure.stateId != null))
                _infoCard(context, 'stateProcedureNotConfigured'),
              if (_pendingPortalReturn != null)
                _portalReturnCard(_pendingPortalReturn!),
              const SizedBox(height: 18),
              _sectionTitle(context, 'schemeApplicationGuide'),
              if (applicationGuide == null)
                _infoCard(context, 'schemeGuideUnavailable')
              else ...[
                _procedureCard(applicationGuide),
                if (applicationGuide.id == 'general-application-guide')
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GovernmentDirectoryScreen(
                          controller: widget.controller,
                          onOpenCases: () => Navigator.of(context).pop(),
                          caseId: widget.caseId,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.explore_outlined),
                    label: Text(tr(context, 'schemeDirectory')),
                  ),
              ],
              const SizedBox(height: 18),
              _sectionTitle(context, 'applicationTracking'),
              Text(
                tr(context, 'manualTrackingNotLive'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              _trackingForm(),
              const SizedBox(height: 12),
              ...item.journey.events.reversed.map(
                (event) => _eventCard(context, item, event),
              ),
              if (item.journey.events.isEmpty)
                _infoCard(context, 'noJourneyEvents'),
              if (item.journey.correctedDocuments.isNotEmpty) ...[
                const SizedBox(height: 18),
                _sectionTitle(context, 'documentCorrectionHistory'),
                ...item.journey.correctedDocuments.reversed.map(
                  (correction) => _correctionCard(item, correction),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _diagnosisFindings(
    BuildContext context,
    BeneficiaryCase item,
    List<FieldComparison> comparisons,
  ) {
    final findings = const RejectionDiagnosisEngine().assess(item, comparisons);
    return Column(
      children: [
        ...findings.map((finding) {
          final evidence =
              finding.status == DiagnosisFindingStatus.informationUnavailable
              ? tr(context, finding.evidence)
              : maskSensitiveNumbers(finding.evidence);
          return Card(
            child: ListTile(
              leading: const Icon(Icons.help_outline, color: AppTheme.teal),
              title: Text(tr(context, finding.titleKey)),
              subtitle: Text(
                [
                  if (finding.fieldKey != null) tr(context, finding.fieldKey!),
                  if (evidence.isNotEmpty) evidence,
                  tr(context, finding.uncertainty),
                ].join('\n'),
              ),
            ),
          );
        }),
        if (item.journey.rejectionReport?.reason.trim().isEmpty == true)
          _infoCard(context, 'rejectionTextNotAutomaticallyInterpreted'),
      ],
    );
  }

  Widget _readiness(
    BuildContext context,
    BeneficiaryCase item,
    ApplicationReadinessReport report,
  ) {
    final summaryKey =
        report.evidenceMismatchedDocuments.isNotEmpty ||
            report.wrongDocumentDocuments.isNotEmpty ||
            report.beneficiaryNameMismatches.isNotEmpty
        ? 'uploadedEvidenceMismatch'
        : report.evidencePendingDocuments.isNotEmpty
        ? 'uploadedEvidencePending'
        : switch (report.state) {
            ReadinessState.preparationRequired =>
              'readinessPreparationRequired',
            ReadinessState.correctionsPending => 'readinessCorrectionsPending',
            ReadinessState.requirementsUnavailable =>
              'readinessRequirementsUnknown',
            ReadinessState.green => 'readinessReady',
            ReadinessState.orange => 'readinessPreparationRequired',
            ReadinessState.grey => 'readinessRequirementsUnknown',
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, summaryKey)),
                const SizedBox(height: 8),
                Text(
                  '${tr(context, 'documentsReviewed')}: '
                  '${report.reviewedDocumentCount}/${report.documentCount}',
                ),
                if (report.unreviewedDocuments.isNotEmpty)
                  Text(
                    '${tr(context, 'documentsToReview')}: '
                    '${report.unreviewedDocuments.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
                if (report.unavailableDocuments.isNotEmpty)
                  Text(
                    '${tr(context, 'documentsUnavailable')}: '
                    '${report.unavailableDocuments.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
                if (report.notApplicableDocuments.isNotEmpty)
                  Text(
                    '${tr(context, 'documentsNotApplicable')}: '
                    '${report.notApplicableDocuments.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
                if (report.unresolvedComparisons.isNotEmpty)
                  Text(
                    '${tr(context, 'possibleMismatches')}: '
                    '${report.unresolvedComparisons.length}',
                  ),
                if (report.awaitingVerificationComparisons.isNotEmpty)
                  Text(
                    '${tr(context, 'awaitingExternalVerification')}: '
                    '${report.awaitingVerificationComparisons.length}',
                  ),
                if (report.evidencePendingDocuments.isNotEmpty)
                  Text(
                    '${tr(context, 'uploadedEvidencePending')}: '
                    '${report.evidencePendingDocuments.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
                if (report.evidenceMismatchedDocuments.isNotEmpty)
                  Text(
                    '${tr(context, 'uploadedEvidenceMismatch')}: '
                    '${report.evidenceMismatchedDocuments.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
                if (report.beneficiaryNameMismatches.isNotEmpty)
                  Text(
                    '${tr(context, 'beneficiaryNameMismatch')}: '
                    '${report.beneficiaryNameMismatches.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
                if (report.wrongDocumentDocuments.isNotEmpty)
                  Text(
                    '${tr(context, 'wrongDocumentUploaded')}: '
                    '${report.wrongDocumentDocuments.map((type) => tr(context, _documentKey(type))).join(', ')}',
                  ),
              ],
            ),
          ),
        ),
        _warning(context, tr(context, 'readinessIsNotEligibility')),
        if (!report.requirementsConfigured)
          _infoCard(context, 'schemeRequirementsUnavailable'),
      ],
    );
  }

  Widget _procedureCard(GovernmentProcedure procedure) {
    final serviceLinks = [
      if (procedure.link != null) procedure.link!,
      ...procedure.additionalLinks,
    ];
    final sourceLink = procedure.sourceUrl == null
        ? null
        : OfficialServiceLink(
            name: procedure.sourceTitle,
            type: OfficialLinkType.information,
            destination: procedure.sourceUrl!,
            sourceUrl: procedure.sourceUrl,
            verificationStatus: procedure.sourceVerification,
            sourceName: procedure.sourceName,
            sourceTitle: procedure.sourceTitle,
            lastVerified: procedure.lastVerified,
          );
    final isHindi = widget.controller.language == 'hi';
    final title = isHindi && procedure.titleHi.isNotEmpty
        ? procedure.titleHi
        : procedure.title;
    final description = isHindi && procedure.descriptionHi.isNotEmpty
        ? procedure.descriptionHi
        : procedure.description;
    final offlineAlternative =
        isHindi && procedure.offlineAlternativeHi.isNotEmpty
        ? procedure.offlineAlternativeHi
        : procedure.offlineAlternative;
    final warnings = isHindi && procedure.warningsHi.isNotEmpty
        ? procedure.warningsHi
        : procedure.warnings;
    final expectedAcknowledgement =
        isHindi && procedure.expectedAcknowledgementHi.isNotEmpty
        ? procedure.expectedAcknowledgementHi
        : procedure.expectedAcknowledgement;
    final verificationInstructions =
        isHindi && procedure.verificationInstructionsHi.isNotEmpty
        ? procedure.verificationInstructionsHi
        : procedure.verificationInstructions;
    final additionalNotes = isHindi && procedure.additionalNotesHi.isNotEmpty
        ? procedure.additionalNotesHi
        : procedure.additionalNotes;
    final freshnessKey = switch (procedure.sourceVerification) {
      ProcedureVerificationStatus.verified => 'sourceConfiguredFresh',
      ProcedureVerificationStatus.unverified => 'sourceNotVerified',
      ProcedureVerificationStatus.illustrative => 'sourceIllustrative',
      ProcedureVerificationStatus.outdated => 'sourceOutdated',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(tr(context, freshnessKey)),
            const SizedBox(height: 8),
            Text(description),
            const SizedBox(height: 8),
            Text(offlineAlternative),
            if (procedure.prerequisites.isNotEmpty)
              Text(
                '${tr(context, 'procedurePrerequisites')}: '
                '${procedure.prerequisites.join(', ')}',
              ),
            if (procedure.requiredDocuments.isNotEmpty)
              Text(
                '${tr(context, 'procedureDocuments')}: '
                '${procedure.requiredDocuments.join(', ')}',
              ),
            if (procedure.sourceName.isNotEmpty ||
                procedure.sourceTitle.isNotEmpty)
              Text(
                '${tr(context, 'routeSource')}: '
                '${procedure.sourceName} · ${procedure.sourceTitle}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (procedure.lastVerified != null)
              Text(
                '${tr(context, 'routeVerifiedDate')}: '
                '${procedure.lastVerified!.toIso8601String().split('T').first}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (procedure.steps.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                tr(context, 'procedureSteps'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (var index = 0; index < procedure.steps.length; index++)
                _procedureStep(procedure.steps[index], index + 1, isHindi),
            ],
            for (final warning in warnings)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  warning,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (expectedAcknowledgement.isNotEmpty)
              Text(
                '${tr(context, 'expectedAcknowledgement')}: '
                '$expectedAcknowledgement',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (verificationInstructions.isNotEmpty)
              Text(
                '${tr(context, 'verificationInstructions')}: '
                '$verificationInstructions',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (additionalNotes.isNotEmpty)
              Text(
                additionalNotes,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (sourceLink != null &&
                serviceLinks.any(
                  (link) => sourceLink.destination != link.destination,
                )) ...[
              const SizedBox(height: 8),
              Text(
                '${sourceLink.destination.host} · ${sourceLink.sourceName}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              OutlinedButton.icon(
                onPressed: sourceLink.canOpen && _pendingPortalReturn == null
                    ? () => _openLink(sourceLink)
                    : null,
                icon: const Icon(Icons.article_outlined),
                label: Text(tr(context, 'openSourceInformation')),
              ),
              if (!sourceLink.canOpen)
                Text(tr(context, 'linkNeedsVerification')),
            ],
            for (final link in serviceLinks) ...[
              const SizedBox(height: 8),
              Text(
                '${link.destination.host} · ${link.sourceName}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              OutlinedButton.icon(
                onPressed: link.canOpen && _pendingPortalReturn == null
                    ? () => _openLink(link)
                    : null,
                icon: const Icon(Icons.open_in_new),
                label: Text(
                  tr(context, switch (link.type) {
                    OfficialLinkType.information => 'openSourceInformation',
                    OfficialLinkType.correctionService =>
                      'openCorrectionService',
                    OfficialLinkType.applicationService =>
                      'openApplicationService',
                    OfficialLinkType.statusTracking => 'openStatusService',
                    OfficialLinkType.grievanceService => 'openGrievanceService',
                    OfficialLinkType.authorityContact => 'openAuthorityLocator',
                  }),
                ),
              ),
              if (!link.canOpen) Text(tr(context, 'linkNeedsVerification')),
            ],
            if (_pendingPortalReturn != null &&
                (sourceLink != null || serviceLinks.isNotEmpty))
              Text(tr(context, 'resolvePortalHandoffFirst')),
          ],
        ),
      ),
    );
  }

  Widget _procedureStep(ProcedureStep step, int number, bool isHindi) {
    final title = isHindi && step.titleHi.isNotEmpty
        ? step.titleHi
        : step.title;
    final description = isHindi && step.descriptionHi.isNotEmpty
        ? step.descriptionHi
        : step.description;
    final expectedEvidence = isHindi && step.expectedEvidenceHi.isNotEmpty
        ? step.expectedEvidenceHi
        : step.expectedEvidence;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(radius: 14, child: Text('$number')),
      title: Text(title),
      subtitle: Text(
        [
          description,
          if (step.prerequisites.isNotEmpty)
            '${tr(context, 'procedurePrerequisites')}: '
                '${step.prerequisites.join(', ')}',
          if (step.requiredDocuments.isNotEmpty)
            '${tr(context, 'procedureDocuments')}: '
                '${step.requiredDocuments.join(', ')}',
          if (expectedEvidence.isNotEmpty)
            '${tr(context, 'recordToKeep')}: $expectedEvidence',
        ].join('\n'),
      ),
    );
  }

  Widget _portalReturnCard(ExternalPortalHandoff handoff) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(context, 'portalReturnReady')),
          Text(
            '${handoff.serviceName} · ${handoff.host}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => _recordPortalVisit(handoff),
                  child: Text(tr(context, 'recordPortalVisit')),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _saving ? null : () => _dismissPortalReturn(handoff),
                child: Text(tr(context, 'dismissPortalReturn')),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _trackingForm() => Column(
    children: [
      DropdownButtonFormField<JourneyEventType>(
        initialValue: _eventType,
        decoration: InputDecoration(labelText: tr(context, 'recordOutcome')),
        items: JourneyEventType.values
            .where((type) => type != JourneyEventType.externalServiceVisited)
            .map(
              (type) => DropdownMenuItem(
                value: type,
                child: Text(tr(context, _eventTypeKey(type))),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _eventType = value);
        },
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () async {
          final selected = await showDatePicker(
            context: context,
            initialDate: _eventDate,
            firstDate: DateTime(1950),
            lastDate: DateTime.now(),
          );
          if (selected != null && mounted) {
            setState(() => _eventDate = selected);
          }
        },
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text(
          '${tr(context, 'eventDate')}: '
          '${_eventDate.toLocal().toString().split(' ').first}',
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _department,
        decoration: InputDecoration(labelText: tr(context, 'department')),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _reference,
        decoration: InputDecoration(
          labelText: tr(context, 'acknowledgementReference'),
          helperText: tr(context, 'referencePrivacy'),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _eventNotes,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: tr(context, 'journeyNotes')),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _nextAction,
        decoration: InputDecoration(labelText: tr(context, 'nextStep')),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _saving ? null : _attachReceipt,
              icon: const Icon(Icons.attach_file),
              label: Text(tr(context, 'attachReceipt')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: _saving ? null : _recordEvent,
              icon: const Icon(Icons.add_task),
              label: Text(tr(context, 'saveOutcome')),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _eventCard(
    BuildContext context,
    BeneficiaryCase item,
    JourneyEvent event,
  ) {
    final attachments = item.journey.attachments.where(
      (attachment) => event.attachmentIds.contains(attachment.id),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(tr(context, _eventTypeKey(event.type))),
              subtitle: Text(
                [
                  if (event.department.isNotEmpty) event.department,
                  if (event.referenceNumber.isNotEmpty)
                    '${tr(context, 'acknowledgementReference')}: ${event.referenceNumber}',
                  if (event.notes.isNotEmpty) event.notes,
                  if (event.nextAction.isNotEmpty)
                    '${tr(context, 'nextStep')}: ${event.nextAction}',
                  event.createdAt.toLocal().toString().split('.').first,
                ].join('\n'),
              ),
            ),
            for (final attachment in attachments)
              _journeyAttachmentRow(attachment),
          ],
        ),
      ),
    );
  }

  Widget _journeyAttachmentRow(JourneyAttachment attachment) => ListTile(
    dense: true,
    leading: const Icon(Icons.attach_file),
    title: Text(maskSensitiveNumbers(attachment.name)),
    subtitle:
        _isPreviewableImage(attachment.path) ||
            _isPreviewablePdf(attachment.path)
        ? null
        : Text(tr(context, 'previewUnavailable')),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_isPreviewableImage(attachment.path) ||
            _isPreviewablePdf(attachment.path))
          IconButton(
            tooltip: tr(context, 'previewAttachment'),
            onPressed: () => _previewAttachment(
              attachment.path,
              maskSensitiveNumbers(attachment.name),
            ),
            icon: const Icon(Icons.visibility_outlined),
          ),
        IconButton(
          tooltip: tr(context, 'removeAttachment'),
          onPressed: _saving
              ? null
              : () => _removeJourneyAttachment(attachment),
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    ),
  );

  Future<void> _removeJourneyAttachment(JourneyAttachment attachment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(dialogContext, 'removeAttachment')),
        content: Text(tr(dialogContext, 'confirmRemoveAttachment')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(dialogContext, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(dialogContext, 'removeAttachment')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final fileRemoved = await widget.controller.removeJourneyAttachment(
        widget.caseId,
        attachment.id,
      );
      if (mounted) {
        _showMessage(
          fileRemoved ? 'attachmentRemoved' : 'attachmentRemovedFileRetained',
        );
      }
    } on Object {
      if (mounted) _showMessage('attachmentFailed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _isPreviewableImage(String path) {
    final lower = path.toLowerCase();
    return [
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.gif',
      '.bmp',
    ].any(lower.endsWith);
  }

  bool _isPreviewablePdf(String path) => path.toLowerCase().endsWith('.pdf');

  Future<void> _previewAttachment(String path, String name) async {
    if (!await File(path).exists()) {
      if (mounted) _showMessage('attachmentUnavailable');
      return;
    }
    if (_isPreviewablePdf(path)) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfAttachmentViewer(path: path, title: name),
        ),
      );
      return;
    }
    await _previewLocalImage(path, name);
  }

  Future<void> _previewLocalImage(String path, String name) async {
    String readablePath;
    try {
      readablePath = await ImageStorageService().readablePath(path);
    } on Object {
      if (mounted) _showMessage('attachmentUnavailable');
      return;
    }
    if (!await File(readablePath).exists()) {
      if (mounted) _showMessage('attachmentUnavailable');
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(name),
              trailing: IconButton(
                tooltip: tr(dialogContext, 'close'),
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close),
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.file(
                  File(readablePath),
                  fit: BoxFit.contain,
                  cacheWidth: 1400,
                  errorBuilder: (context, error, stackTrace) => Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(tr(context, 'imagePreviewFailed')),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _correctionCard(
    BeneficiaryCase item,
    CorrectedDocumentRecord correction,
  ) {
    final current = item.documents[correction.type];
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.history_edu_outlined),
            title: Text(
              '${tr(context, _documentKey(correction.type))} · '
              '${correction.correctionDate.toLocal().toString().split(' ').first}',
            ),
            subtitle: Text(
              '${tr(context, 'previousDocumentValue')}: '
              '${maskSensitiveNumbers(correction.previousVersion.name)}\n'
              '${tr(context, 'updatedDocumentValue')}: '
              '${maskSensitiveNumbers(current?.name ?? '')}\n'
              '${correction.authority}\n'
              '${correction.status == CorrectionVerificationStatus.reviewedByUser ? tr(context, 'reviewedByUserOnly') : tr(context, 'awaitingExternalVerification')}\n'
              '${correction.acknowledgement}\n${correction.notes}',
            ),
            trailing:
                correction.status ==
                    CorrectionVerificationStatus.awaitingExternalVerification
                ? IconButton(
                    tooltip: tr(context, 'markReviewedByMe'),
                    onPressed: () => _markReviewed(correction),
                    icon: const Icon(Icons.fact_check_outlined),
                  )
                : null,
          ),
          _correctionAttachmentRow(
            correction.previousVersion.imagePath,
            correction.previousVersion.imageName,
            'previousDocumentAttachment',
          ),
          _correctionAttachmentRow(
            current?.imagePath,
            current?.imageName,
            'updatedDocumentAttachment',
          ),
        ],
      ),
    );
  }

  Widget _correctionAttachmentRow(String? path, String? name, String label) {
    if (path == null) return const SizedBox.shrink();
    final displayName = maskSensitiveNumbers(
      name ?? File(path).uri.pathSegments.last,
    );
    final previewable = _isPreviewableImage(path) || _isPreviewablePdf(path);
    return ListTile(
      dense: true,
      leading: const Icon(Icons.insert_drive_file_outlined),
      title: Text('${tr(context, label)}: $displayName'),
      subtitle: previewable ? null : Text(tr(context, 'previewUnavailable')),
      trailing: previewable
          ? IconButton(
              tooltip: tr(context, 'previewAttachment'),
              onPressed: () => _previewAttachment(path, displayName),
              icon: const Icon(Icons.visibility_outlined),
            )
          : null,
    );
  }

  Widget _sectionTitle(BuildContext context, String key) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SectionTitle(tr(context, key)),
  );

  Widget _warning(BuildContext context, String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF5E5),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(text),
  );

  Widget _infoCard(BuildContext context, String key, {String? value}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Text(
        value == null ? tr(context, key) : '${tr(context, key)} $value',
      ),
    ),
  );

  String _rejectionStatusKey(RejectionReportStatus status) => switch (status) {
    RejectionReportStatus.reported => 'reportStatusReported',
    RejectionReportStatus.investigating => 'reportStatusInvestigating',
    RejectionReportStatus.awaitingExternalVerification =>
      'reportStatusAwaitingVerification',
    RejectionReportStatus.confirmedByUser => 'reportStatusUserConfirmed',
    RejectionReportStatus.resolved => 'reportStatusResolvedByUser',
  };

  String _eventTypeKey(JourneyEventType type) => switch (type) {
    JourneyEventType.correctionRequested => 'eventCorrectionRequested',
    JourneyEventType.correctionSubmitted => 'eventCorrectionSubmitted',
    JourneyEventType.acknowledgementReceived => 'eventAcknowledgementReceived',
    JourneyEventType.correctionCompleted => 'eventCorrectionCompleted',
    JourneyEventType.updatedDocumentReceived => 'eventUpdatedDocumentReceived',
    JourneyEventType.applicationPrepared => 'eventApplicationPrepared',
    JourneyEventType.applicationSubmitted => 'eventApplicationSubmitted',
    JourneyEventType.applicationUnderReview => 'eventApplicationUnderReview',
    JourneyEventType.additionalInformationRequested =>
      'eventAdditionalInformationRequested',
    JourneyEventType.applicationApproved => 'eventApplicationApproved',
    JourneyEventType.applicationRejected => 'eventApplicationRejected',
    JourneyEventType.needsAssistance => 'eventNeedsAssistance',
    JourneyEventType.externalServiceVisited => 'eventExternalServiceVisited',
  };

  String _documentKey(DocumentType type) => switch (type) {
    DocumentType.aadhaar => 'aadhaar',
    DocumentType.bankPassbook => 'bankPassbook',
    DocumentType.khatauni => 'khatauni',
  };
}
