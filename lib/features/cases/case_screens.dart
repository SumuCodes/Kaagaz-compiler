import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../models/beneficiary_case.dart';
import '../../models/government_scheme.dart';
import '../../services/mismatch_detector.dart';
import '../../services/application_readiness_engine.dart';
import '../../services/document_checklist_service.dart';
import '../../services/image_storage_service.dart';
import '../../services/sensitive_data.dart';
import '../../widgets/common.dart';
import '../comparison/mismatch_review_screen.dart';
import '../correction_planner/action_plan_screen.dart';
import 'case_journey_screen.dart';
import '../schemes/government_directory_screen.dart';
import 'location_fields.dart';
import 'pdf_attachment_viewer.dart';

class CaseFormScreen extends StatefulWidget {
  const CaseFormScreen({
    super.key,
    required this.controller,
    this.caseId,
    this.initialScheme,
  });

  final AppController controller;
  final String? caseId;
  final GovernmentScheme? initialScheme;

  @override
  State<CaseFormScreen> createState() => _CaseFormScreenState();
}

class _CaseFormScreenState extends State<CaseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _scheme;
  String? _selectedSchemeId;
  String? _selectedSchemeName;
  late String _preferredLanguage;
  String? _stateId;
  String? _districtId;
  bool _showLocationErrors = false;
  bool _saving = false;
  bool _allowPop = false;
  String _initialName = '';
  late String _initialScheme;
  late String? _initialStateId;
  late String? _initialDistrictId;
  late String _initialLanguage;

  @override
  void initState() {
    super.initState();
    final existing = widget.caseId == null
        ? null
        : widget.controller.caseById(widget.caseId!);
    _name = TextEditingController(
      text: maskSensitiveNumbers(existing?.beneficiaryName ?? ''),
    );
    _initialName = maskSensitiveNumbers(existing?.beneficiaryName ?? '');
    final catalog = widget.controller.locationCatalog;
    _stateId = existing == null
        ? null
        : catalog?.stateById(existing.stateId)?.id;
    if (_stateId == null && existing != null) {
      _stateId = catalog?.stateByName(existing.state)?.id;
    }
    final selectedState = catalog?.stateById(_stateId);
    _districtId =
        selectedState?.districtById(existing?.districtId)?.id ??
        selectedState?.districtByName(existing?.district ?? '')?.id;
    final initialSchemeName = widget.initialScheme?.name(
      widget.controller.language,
    );
    _scheme = TextEditingController(
      text: existing?.scheme ?? initialSchemeName ?? '',
    );
    _selectedSchemeId =
        existing?.schemeId ??
        widget.initialScheme?.id ??
        (existing?.scheme.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'));
    _selectedSchemeName = existing?.scheme ?? initialSchemeName;
    _preferredLanguage =
        existing?.preferredLanguage ?? widget.controller.language;
    _initialScheme = existing?.scheme ?? initialSchemeName ?? '';
    _initialStateId = _stateId;
    _initialDistrictId = _districtId;
    _initialLanguage = _preferredLanguage;
  }

  @override
  void dispose() {
    _name.dispose();
    _scheme.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final catalog = widget.controller.locationCatalog!;
    final selectedState = catalog.stateById(_stateId);
    final selectedDistrict = selectedState?.districtById(_districtId);
    if (selectedState == null || selectedDistrict == null) {
      setState(() => _showLocationErrors = true);
      return;
    }
    final existing = widget.caseId == null
        ? null
        : widget.controller.caseById(widget.caseId!);
    final item = existing == null
        ? BeneficiaryCase(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            beneficiaryName: _name.text.trim(),
            district: selectedDistrict.nameEn,
            state: selectedState.nameEn,
            stateId: selectedState.id,
            districtId: selectedDistrict.id,
            scheme: _scheme.text.trim(),
            schemeId: _resolvedSchemeId(),
            preferredLanguage: _preferredLanguage,
            createdAt: DateTime.now(),
          )
        : existing.copyWith(
            beneficiaryName: _name.text.trim(),
            district: selectedDistrict.nameEn,
            state: selectedState.nameEn,
            stateId: selectedState.id,
            districtId: selectedDistrict.id,
            scheme: _scheme.text.trim(),
            schemeId: _resolvedSchemeId(),
            preferredLanguage: _preferredLanguage,
          );
    setState(() => _saving = true);
    try {
      await widget.controller.saveCase(item);
      if (mounted) {
        setState(() => _allowPop = true);
        if (existing == null) {
          Navigator.of(context).pushReplacement<void, void>(
            MaterialPageRoute<void>(
              builder: (_) => CaseDetailScreen(
                controller: widget.controller,
                caseId: item.id,
              ),
            ),
          );
        } else {
          Navigator.of(context).pop();
        }
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr(context, 'saveFailed'))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseScheme() async {
    final selected = await Navigator.of(context).push<GovernmentScheme>(
      MaterialPageRoute<GovernmentScheme>(
        builder: (_) => GovernmentDirectoryScreen(
          controller: widget.controller,
          initialStateId: _stateId,
          onOpenCases: () => Navigator.of(context).pop(),
          onSelectScheme: (scheme) => Navigator.of(context).pop(scheme),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _scheme.text = selected.name(_preferredLanguage);
      _selectedSchemeId = selected.id;
      _selectedSchemeName = _scheme.text;
      if (selected.stateId != null && selected.stateId != _stateId) {
        _stateId = selected.stateId;
        _districtId = null;
        _showLocationErrors = false;
      }
    });
  }

  String _resolvedSchemeId() {
    final name = _scheme.text.trim();
    if (_selectedSchemeId != null && name == _selectedSchemeName) {
      return _selectedSchemeId!;
    }
    return name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  }

  bool get _dirty =>
      _name.text != _initialName ||
      _scheme.text != _initialScheme ||
      _stateId != _initialStateId ||
      _districtId != _initialDistrictId ||
      _preferredLanguage != _initialLanguage;

  Future<void> _confirmDiscard() async {
    if (!_dirty || _saving || !mounted) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(tr(context, 'discardChanges')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'keepEditing')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'discard')),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: !_dirty || _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.caseId == null
                ? tr(context, 'newCase')
                : tr(context, 'editCase'),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              PageTitle(
                title: tr(context, 'beneficiary'),
                subtitle: tr(context, 'caseSavedLocally'),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(tr(context, 'beneficiary')),
                      const SizedBox(height: 12),
                      _textField(
                        controller: _name,
                        label: tr(context, 'beneficiary'),
                        icon: Icons.person_outline,
                        onChanged: (value) {
                          final masked = maskSensitiveNumbers(value);
                          if (masked != value) {
                            _name.value = TextEditingValue(
                              text: masked,
                              selection: TextSelection.collapsed(
                                offset: masked.length,
                              ),
                            );
                          }
                          setState(() {});
                        },
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? tr(context, 'required')
                            : null,
                      ),
                      const SizedBox(height: 14),
                      LocationFields(
                        states:
                            widget.controller.locationCatalog?.states ??
                            const [],
                        stateId: _stateId,
                        districtId: _districtId,
                        showErrors: _showLocationErrors,
                        onChanged: (selection) => setState(() {
                          _stateId = selection.stateId;
                          _districtId = selection.districtId;
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(tr(context, 'scheme')),
                      const SizedBox(height: 12),
                      _textField(
                        controller: _scheme,
                        label: tr(context, 'scheme'),
                        icon: Icons.account_balance_outlined,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? tr(context, 'required')
                            : null,
                      ),
                      const SizedBox(height: 6),
                      if (_scheme.text.isEmpty)
                        Text(
                          tr(context, 'selectSchemeFirst'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _chooseScheme,
                        icon: const Icon(Icons.explore_outlined),
                        label: Text(tr(context, 'selectSchemeFromDirectory')),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(tr(context, 'language')),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'en', label: Text('English')),
                          ButtonSegment(value: 'hi', label: Text('हिन्दी')),
                        ],
                        selected: {_preferredLanguage},
                        onSelectionChanged: (selection) => setState(
                          () => _preferredLanguage = selection.first,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PrimaryActionButton(
                label: tr(context, 'save'),
                icon: Icons.save_outlined,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String? Function(String?) validator,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      onChanged: onChanged,
      validator: validator,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }
}

class CaseDetailScreen extends StatelessWidget {
  const CaseDetailScreen({
    super.key,
    required this.controller,
    required this.caseId,
  });

  final AppController controller;
  final String caseId;

  @override
  Widget build(BuildContext context) {
    final item = controller.caseById(caseId);
    final checklist = const DocumentChecklistService().forCase(item);
    final comparisons = const MismatchDetector().compareCase(
      item,
      includedTypes: checklist.map((entry) => entry.type).toSet(),
    );
    final readiness = const ApplicationReadinessEngine().assess(
      item,
      comparisons,
    );
    final hasIncompleteDocuments = checklist.any(
      (entry) => item.documents[entry.type]?.isReviewed != true,
    );
    final reviewedDocumentCount = checklist
        .where((entry) => item.documents[entry.type]?.isReviewed == true)
        .length;
    final hasMismatches = comparisons.any(
      (comparison) => comparison.needsAttention,
    );
    final stateName = controller.localizedStateName(
      item.stateId,
      controller.language,
      item.state,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(maskSensitiveNumbers(item.beneficiaryName)),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'edit') {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        CaseFormScreen(controller: controller, caseId: caseId),
                  ),
                );
              } else if (value == 'delete') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: Text(tr(context, 'delete')),
                    content: Text(tr(context, 'deleteCaseDetails')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: Text(tr(context, 'cancel')),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: Text(tr(context, 'delete')),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  try {
                    final clean = await controller.deleteCase(caseId);
                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            tr(
                              context,
                              clean ? 'caseDeleted' : 'caseDeletedFilesRemain',
                            ),
                          ),
                        ),
                      );
                    }
                  } on Object {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr(context, 'deleteFailed'))),
                      );
                    }
                  }
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(tr(context, 'edit'))),
              PopupMenuItem(
                value: 'delete',
                child: Text(tr(context, 'delete')),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: PageTitle(
                  title: maskSensitiveNumbers(item.beneficiaryName),
                  subtitle: '${item.district}, $stateName · ${item.scheme}',
                ),
              ),
              if (item.isDemo) DemoBadge(label: tr(context, 'demo')),
            ],
          ),
          const SizedBox(height: 18),
          if (item.analysisStale || item.actionPlanStale)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                tr(
                  context,
                  item.analysisStale ? 'analysisStale' : 'actionPlanStale',
                ),
              ),
            ),
          _guidedNextAction(
            context,
            item,
            readiness,
            hasIncompleteDocuments: hasIncompleteDocuments,
            hasMismatches: hasMismatches,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(tr(context, 'progress')),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: checklist.isEmpty
                        ? 0
                        : reviewedDocumentCount / checklist.length,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    checklist.isEmpty
                        ? tr(context, 'schemeRequirementsUnavailable')
                        : '$reviewedDocumentCount / ${checklist.length} ${tr(context, 'documents')}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          PrimaryActionButton(
            label: tr(context, 'addDocuments'),
            icon: Icons.description_outlined,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DocumentManagementScreen(
                  controller: controller,
                  caseId: caseId,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    AnalysisScreen(controller: controller, caseId: caseId),
              ),
            ),
            icon: const Icon(Icons.compare_arrows),
            label: Text(tr(context, 'analyze')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ActionPlanScreen(controller: controller, caseId: caseId),
              ),
            ),
            icon: const Icon(Icons.route_outlined),
            label: Text(tr(context, 'viewPlan')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    CaseJourneyScreen(controller: controller, caseId: caseId),
              ),
            ),
            icon: const Icon(Icons.alt_route),
            label: Text(tr(context, 'guidedAssistance')),
          ),
          const SizedBox(height: 18),
          SectionTitle(tr(context, 'documents')),
          const SizedBox(height: 8),
          if (checklist.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr(context, 'noMappedChecklist')),
              ),
            ),
          ...checklist.map((entry) {
            final type = entry.type;
            final doc = item.documents[type];
            final value = doc == null
                ? tr(context, 'notAdded')
                : switch (doc.reviewState) {
                    DocumentReviewState.reviewed => maskSensitiveNumbers(
                      doc.name,
                    ),
                    DocumentReviewState.needsReview => tr(
                      context,
                      'needsReview',
                    ),
                    DocumentReviewState.unavailable => tr(
                      context,
                      'documentUnavailable',
                    ),
                    DocumentReviewState.notApplicable => tr(
                      context,
                      'documentNotApplicable',
                    ),
                    DocumentReviewState.notAdded => tr(context, 'notAdded'),
                  };
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.article_outlined, color: AppTheme.teal),
              title: Text(_documentLabel(context, type)),
              subtitle: Text(value),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DocumentEditorScreen(
                    controller: controller,
                    caseId: caseId,
                    type: type,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _guidedNextAction(
    BuildContext context,
    BeneficiaryCase item,
    ApplicationReadinessReport readiness, {
    required bool hasIncompleteDocuments,
    required bool hasMismatches,
  }) {
    final String label;
    final IconData icon;
    final VoidCallback action;
    final String explanation;
    if (hasIncompleteDocuments) {
      label = tr(context, 'addDocuments');
      icon = Icons.upload_file_outlined;
      explanation = tr(context, 'nextActionUploadDocuments');
      action = () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              DocumentManagementScreen(controller: controller, caseId: caseId),
        ),
      );
    } else if (hasMismatches) {
      label = tr(context, 'reviewMismatches');
      icon = Icons.compare_arrows;
      explanation = tr(context, 'nextActionReviewMismatches');
      action = () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              AnalysisScreen(controller: controller, caseId: caseId),
        ),
      );
    } else if (readiness.canClaimApplicationReadiness) {
      label = tr(context, 'guidedAssistance');
      icon = Icons.verified_outlined;
      explanation = tr(context, 'readinessReady');
      action = () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              CaseJourneyScreen(controller: controller, caseId: caseId),
        ),
      );
    } else {
      label = tr(context, 'analyze');
      icon = Icons.fact_check_outlined;
      explanation = tr(context, 'nextActionFinalVerification');
      action = () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              CaseJourneyScreen(controller: controller, caseId: caseId),
        ),
      );
    }
    return Card(
      color: AppTheme.subtle,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(context, 'nextAction'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Text(explanation),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: action,
                icon: Icon(icon),
                label: Text(label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DocumentManagementScreen extends StatelessWidget {
  const DocumentManagementScreen({
    super.key,
    required this.controller,
    required this.caseId,
  });

  final AppController controller;
  final String caseId;

  @override
  Widget build(BuildContext context) {
    final item = controller.caseById(caseId);
    final checklist = const DocumentChecklistService().forCase(item);
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'documents'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          PageTitle(
            title: tr(context, 'documents'),
            subtitle: tr(context, 'documentSafety'),
          ),
          if (item.isDemo) ...[
            const SizedBox(height: 14),
            DemoBadge(label: tr(context, 'simulatedOcr')),
            const SizedBox(height: 8),
            Text(
              tr(context, 'simulatedOcrNote'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 18),
          if (checklist.isEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr(context, 'noMappedChecklist')),
              ),
            ),
            const SizedBox(height: 14),
          ],
          ...checklist.map((entry) {
            final type = entry.type;
            final record = item.documents[type];
            final status = record?.status ?? DocumentStatus.available;
            final hasName = record?.reviewState == DocumentReviewState.reviewed;
            final hasImage = record?.imagePath != null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DocumentEditorScreen(
                        controller: controller,
                        caseId: caseId,
                        type: type,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF1F5),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.description_outlined,
                            color: AppTheme.navy,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _documentLabel(context, type),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                maskSensitiveNumbers(
                                  record == null
                                      ? tr(context, 'notAdded')
                                      : status != DocumentStatus.available
                                      ? _documentStatusLabel(context, status)
                                      : hasName
                                      ? '${record.name}${hasImage ? ' · ${record.imageName ?? ''}' : ''}'
                                      : tr(context, 'needsReview'),
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          status == DocumentStatus.unavailable
                              ? Icons.help_outline
                              : status == DocumentStatus.notApplicable
                              ? Icons.remove_circle_outline
                              : hasName
                              ? Icons.check_circle
                              : Icons.add_circle_outline,
                          color: hasName ? AppTheme.teal : AppTheme.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          Text(
            tr(context, 'privacyText'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class DocumentEditorScreen extends StatefulWidget {
  const DocumentEditorScreen({
    super.key,
    required this.controller,
    required this.caseId,
    required this.type,
  });

  final AppController controller;
  final String caseId;
  final DocumentType type;

  @override
  State<DocumentEditorScreen> createState() => _DocumentEditorScreenState();
}

class _DocumentEditorScreenState extends State<DocumentEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _name;
  late final TextEditingController _fatherName;
  late final TextEditingController _address;
  late final TextEditingController _correctionAuthority;
  late final TextEditingController _correctionAcknowledgement;
  late final TextEditingController _correctionNotes;
  late DocumentRecord _record;
  DateTime? _correctionDate;
  bool _recordAsCorrection = false;
  bool _confirmed = false;
  bool _saving = false;
  bool _allowPop = false;
  String? _readableAttachmentPath;
  late final DocumentRecord _initialRecord;
  late final String _initialName;
  late final String _initialFatherName;
  late final String _initialAddress;

  @override
  void initState() {
    super.initState();
    _record =
        widget.controller.caseById(widget.caseId).documents[widget.type] ??
        DocumentRecord(type: widget.type);
    _initialRecord = _record;
    _name = TextEditingController(text: maskSensitiveNumbers(_record.name));
    _fatherName = TextEditingController(
      text: maskSensitiveNumbers(_record.fatherName),
    );
    _address = TextEditingController(
      text: maskSensitiveNumbers(_record.address),
    );
    _correctionAuthority = TextEditingController();
    _correctionAcknowledgement = TextEditingController();
    _correctionNotes = TextEditingController();
    _confirmed = _record.confirmed;
    _initialName = _name.text;
    _initialFatherName = _fatherName.text;
    _initialAddress = _address.text;
    _resolveReadableAttachment(_record.imagePath);
  }

  Future<void> _resolveReadableAttachment(String? path) async {
    if (path == null) return;
    try {
      final resolved = await ImageStorageService().readablePath(path);
      if (mounted) setState(() => _readableAttachmentPath = resolved);
    } on Object {
      if (mounted) setState(() => _readableAttachmentPath = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _fatherName.dispose();
    _address.dispose();
    _correctionAuthority.dispose();
    _correctionAcknowledgement.dispose();
    _correctionNotes.dispose();
    super.dispose();
  }

  Future<void> _chooseImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 82,
      );
      if (file == null || !mounted) return;
      final managedPath = await widget.controller.storeDocumentImage(
        widget.caseId,
        widget.type,
        file.path,
        originalName: file.name,
      );
      if (!mounted) return;
      setState(() {
        _record = _record.copyWith(
          imagePath: managedPath,
          imageName: file.name,
        );
      });
      await _resolveReadableAttachment(managedPath);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(context, 'selectImageError'))));
    }
  }

  Future<void> _chooseAttachmentFile() async {
    try {
      final selected = await FilePicker.pickFile(type: FileType.any);
      if (selected == null || !mounted) return;
      final length = await selected.length();
      if (!mounted) return;
      if (length != null && length > 64 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr(context, 'attachmentTooLarge'))),
        );
        return;
      }
      final path = selected.path;
      if (path == null || path.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr(context, 'attachmentUnavailable'))),
        );
        return;
      }
      final managedPath = await widget.controller.storeDocumentImage(
        widget.caseId,
        widget.type,
        path,
        originalName: selected.name,
      );
      if (!mounted) return;
      setState(() {
        _record = _record.copyWith(
          imagePath: managedPath,
          imageName: selected.name,
        );
      });
      await _resolveReadableAttachment(managedPath);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(context, 'attachmentFailed'))));
    }
  }

  Future<void> _previewPdf(String path, String name) async {
    if (!await File(path).exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'attachmentUnavailable'))),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfAttachmentViewer(path: path, title: name),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_record.status == DocumentStatus.available &&
        !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = _record.copyWith(
        name: _name.text.trim(),
        originalName: _record.originalName ?? _name.text.trim(),
        fatherName: _fatherName.text.trim(),
        address: _address.text.trim(),
        confirmed: _confirmed,
        status: _record.status,
      );
      if (_recordAsCorrection) {
        await widget.controller.saveCorrectedDocument(
          widget.caseId,
          updated,
          correctionDate: _correctionDate ?? DateTime.now(),
          authority: _correctionAuthority.text,
          acknowledgement: _correctionAcknowledgement.text,
          notes: _correctionNotes.text,
        );
      } else {
        await widget.controller.saveDocument(widget.caseId, updated);
      }
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr(context, 'saveFailed'))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _dirty =>
      _name.text != _initialName ||
      _fatherName.text != _initialFatherName ||
      _address.text != _initialAddress ||
      _record.status != _initialRecord.status ||
      _record.imagePath != _initialRecord.imagePath ||
      _record.imageName != _initialRecord.imageName ||
      _confirmed != _initialRecord.confirmed ||
      _recordAsCorrection ||
      _correctionAuthority.text.isNotEmpty ||
      _correctionAcknowledgement.text.isNotEmpty ||
      _correctionNotes.text.isNotEmpty;

  Future<void> _confirmDiscard() async {
    if (!_dirty || _saving || !mounted) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(tr(context, 'discardChanges')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'keepEditing')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'discard')),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final document = _documentLabel(context, widget.type);
    final imagePath = _record.imagePath;
    final imageExists = imagePath != null && File(imagePath).existsSync();
    final imagePreviewable = imageExists && _isImageAttachment(imagePath);
    return PopScope<void>(
      canPop: !_dirty || _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(document)),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              PageTitle(
                title: tr(context, 'manualEntry'),
                subtitle: tr(context, 'documentEntryHint'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<DocumentStatus>(
                initialValue: _record.status,
                decoration: InputDecoration(
                  labelText: tr(context, 'documentStatus'),
                ),
                items: DocumentStatus.values
                    .map(
                      (status) => DropdownMenuItem(
                        value: status,
                        child: Text(_documentStatusLabel(context, status)),
                      ),
                    )
                    .toList(),
                onChanged: (status) {
                  if (status != null) {
                    setState(() => _record = _record.copyWith(status: status));
                  }
                },
              ),
              if (_record.status == DocumentStatus.available) ...[
                const SizedBox(height: 20),
                TextFormField(
                  controller: _name,
                  onChanged: (value) {
                    final masked = maskSensitiveNumbers(value);
                    if (masked != value) {
                      _name.value = TextEditingValue(
                        text: masked,
                        selection: TextSelection.collapsed(
                          offset: masked.length,
                        ),
                      );
                    }
                    setState(() {});
                  },
                  textCapitalization: TextCapitalization.words,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? tr(context, 'required')
                      : null,
                  decoration: InputDecoration(
                    labelText: tr(context, 'name'),
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 13),
                TextFormField(
                  controller: _fatherName,
                  onChanged: (value) {
                    final masked = maskSensitiveNumbers(value);
                    if (masked != value) {
                      _fatherName.value = TextEditingValue(
                        text: masked,
                        selection: TextSelection.collapsed(
                          offset: masked.length,
                        ),
                      );
                    }
                    setState(() {});
                  },
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: tr(context, 'fatherName'),
                    prefixIcon: const Icon(Icons.family_restroom_outlined),
                  ),
                ),
                const SizedBox(height: 13),
                TextFormField(
                  controller: _address,
                  onChanged: (value) {
                    final masked = maskSensitiveNumbers(value);
                    if (masked != value) {
                      _address.value = TextEditingValue(
                        text: masked,
                        selection: TextSelection.collapsed(
                          offset: masked.length,
                        ),
                      );
                    }
                    setState(() {});
                  },
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: tr(context, 'address'),
                    prefixIcon: const Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                if (imagePreviewable)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(
                      File(_readableAttachmentPath ?? imagePath),
                      height: 190,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Container(
                    height: 90,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1F5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          imageExists
                              ? Icons.insert_drive_file_outlined
                              : imagePath != null
                              ? Icons.error_outline
                              : Icons.image_outlined,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          imageExists
                              ? _record.imageName ?? tr(context, 'fileAttached')
                              : imagePath != null
                              ? tr(context, 'attachmentUnavailable')
                              : tr(context, 'imageOptional'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                if (imageExists &&
                    imagePath.toLowerCase().endsWith('.pdf')) ...[
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: () => _previewPdf(
                      imagePath,
                      maskSensitiveNumbers(
                        _record.imageName ?? tr(context, 'fileAttached'),
                      ),
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(tr(context, 'previewAttachment')),
                  ),
                ],
                if (_record.extractionNote.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _record.extractionNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (sheetContext) => SafeArea(
                      child: Wrap(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.photo_library_outlined),
                            title: Text(tr(context, 'chooseGallery')),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _chooseImage(ImageSource.gallery);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.camera_alt_outlined),
                            title: Text(tr(context, 'takePhoto')),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _chooseImage(ImageSource.camera);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(tr(context, 'attachImage')),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _chooseAttachmentFile,
                  icon: const Icon(Icons.attach_file),
                  label: Text(tr(context, 'chooseDocumentFile')),
                ),
                if (imagePath != null)
                  TextButton.icon(
                    onPressed: () => setState(
                      () => _record = _record.copyWith(removeImage: true),
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(tr(context, 'removeImage')),
                  ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _confirmed,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(tr(context, 'confirmDetails')),
                  onChanged: (value) =>
                      setState(() => _confirmed = value ?? false),
                ),
                if (_initialRecord.status == DocumentStatus.available &&
                    (_initialRecord.name.isNotEmpty ||
                        _initialRecord.imagePath != null)) ...[
                  const Divider(height: 28),
                  CheckboxListTile(
                    value: _recordAsCorrection,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(tr(context, 'recordCorrectionVersion')),
                    subtitle: Text(tr(context, 'previousVersionPreserved')),
                    onChanged: (value) =>
                        setState(() => _recordAsCorrection = value ?? false),
                  ),
                  if (_recordAsCorrection) ...[
                    TextFormField(
                      controller: _correctionAuthority,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? tr(context, 'required')
                          : null,
                      decoration: InputDecoration(
                        labelText: tr(context, 'correctionAuthority'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: _correctionDate ?? DateTime.now(),
                          firstDate: DateTime(1950),
                          lastDate: DateTime.now(),
                        );
                        if (selected != null && mounted) {
                          setState(() => _correctionDate = selected);
                        }
                      },
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(
                        '${tr(context, 'correctionDate')}: '
                        '${(_correctionDate ?? DateTime.now()).toLocal().toString().split(' ').first}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _correctionAcknowledgement,
                      decoration: InputDecoration(
                        labelText: tr(context, 'acknowledgementReference'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _correctionNotes,
                      minLines: 2,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: tr(context, 'correctionNotes'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(context, 'correctionAwaitingVerification'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                PrimaryActionButton(
                  label: tr(context, 'save'),
                  icon: Icons.save_outlined,
                  onPressed: _save,
                ),
              ] else ...[
                const SizedBox(height: 20),
                Text(
                  _record.status == DocumentStatus.unavailable
                      ? tr(context, 'documentUnavailable')
                      : tr(context, 'documentNotApplicable'),
                ),
                const SizedBox(height: 12),
                PrimaryActionButton(
                  label: tr(context, 'save'),
                  icon: Icons.save_outlined,
                  onPressed: _save,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({
    super.key,
    required this.controller,
    required this.caseId,
  });

  final AppController controller;
  final String caseId;

  @override
  Widget build(BuildContext context) {
    final item = controller.caseById(caseId);
    final comparisons = MismatchDetector().compareCase(item);
    final attention = comparisons.where((item) => item.needsAttention).toList();
    final entered = item.documents.values
        .where(
          (document) =>
              document.status == DocumentStatus.available &&
              document.name.trim().isNotEmpty,
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'analysis'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          PageTitle(
            title: comparisons.isEmpty
                ? tr(context, 'analysis')
                : attention.isEmpty
                ? tr(context, 'consistent')
                : tr(context, 'attention'),
            subtitle: tr(context, 'analysisDisclaimer'),
          ),
          const SizedBox(height: 18),
          if (item.analysisStale)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(tr(context, 'analysisStale')),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(tr(context, 'originalValues')),
                  const SizedBox(height: 8),
                  for (final document in entered)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(_documentLabel(context, document.type)),
                      subtitle: Text(
                        maskSensitiveNumbers(
                          document.originalName ?? document.name,
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  if (entered.isEmpty) Text(tr(context, 'analysisNoDetails')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (comparisons.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr(context, 'noPlan')),
              ),
            )
          else
            ...comparisons.map(
              (comparison) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ComparisonCard(comparison: comparison),
              ),
            ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5E5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${tr(context, 'humanReview')}\n\n${tr(context, 'potentialImplication')}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 18),
          PrimaryActionButton(
            label: tr(context, 'reviewMismatches'),
            icon: Icons.fact_check_outlined,
            onPressed: () async {
              await controller.reconcileMismatchReviews(caseId, comparisons);
              if (!context.mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MismatchReviewScreen(
                    controller: controller,
                    caseId: caseId,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: attention.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ActionPlanScreen(
                        controller: controller,
                        caseId: caseId,
                      ),
                    ),
                  ),
            icon: const Icon(Icons.route_outlined),
            label: Text(tr(context, 'viewPlan')),
          ),
        ],
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.comparison});

  final FieldComparison comparison;

  @override
  Widget build(BuildContext context) {
    final isAttention = comparison.needsAttention;
    final color = isAttention ? const Color(0xFFB87924) : AppTheme.teal;
    final categoryLabel = switch (comparison.category) {
      MatchCategory.exact => tr(context, 'exact'),
      MatchCategory.normalized => tr(context, 'normalized'),
      MatchCategory.possibleVariation => tr(context, 'possibleVariation'),
      MatchCategory.discrepancy => tr(context, 'discrepancy'),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isAttention
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAttention
                        ? tr(context, 'possibleMismatch')
                        : categoryLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${(comparison.similarity * 100).round()}% ${tr(context, 'textSimilarity')}',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${_documentLabel(context, comparison.leftDocument)}: ${maskSensitiveNumbers(comparison.leftValue)}',
            ),
            const SizedBox(height: 4),
            Text(
              '${_documentLabel(context, comparison.rightDocument)}: ${maskSensitiveNumbers(comparison.rightValue)}',
            ),
            const SizedBox(height: 9),
            Text(
              tr(context, switch (comparison.category) {
                MatchCategory.exact => 'exactExplanation',
                MatchCategory.normalized => 'normalizedExplanation',
                MatchCategory.possibleVariation => 'variationExplanation',
                MatchCategory.discrepancy => 'discrepancyExplanation',
              }),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

String _documentLabel(BuildContext context, DocumentType type) {
  final key = switch (type) {
    DocumentType.aadhaar => 'aadhaar',
    DocumentType.bankPassbook => 'bankPassbook',
    DocumentType.khatauni => 'khatauni',
  };
  return tr(context, key);
}

String _documentStatusLabel(BuildContext context, DocumentStatus status) =>
    tr(context, switch (status) {
      DocumentStatus.available => 'documentAvailable',
      DocumentStatus.unavailable => 'documentUnavailable',
      DocumentStatus.notApplicable => 'documentNotApplicable',
    });

bool _isImageAttachment(String? path) {
  if (path == null) return false;
  final extension = path.split('.').last.toLowerCase();
  return const {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'}.contains(extension);
}
