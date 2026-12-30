import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../models/case_journey.dart';
import '../../models/government_scheme.dart';
import '../../services/government_directory_repository.dart';
import '../../services/application_readiness_engine.dart';
import '../../services/mismatch_detector.dart';
import '../../services/document_checklist_service.dart';
import '../../widgets/common.dart';

class GovernmentDirectoryScreen extends StatefulWidget {
  const GovernmentDirectoryScreen({
    super.key,
    required this.controller,
    required this.onOpenCases,
    this.caseId,
    this.initialStateId,
    this.onSelectScheme,
  });

  final AppController controller;
  final VoidCallback onOpenCases;
  final String? caseId;
  final String? initialStateId;
  final ValueChanged<GovernmentScheme>? onSelectScheme;

  @override
  State<GovernmentDirectoryScreen> createState() =>
      _GovernmentDirectoryScreenState();
}

class _GovernmentDirectoryScreenState extends State<GovernmentDirectoryScreen> {
  late Future<GovernmentDirectory> _directory;
  final _search = TextEditingController();
  SchemeCategory? _category;
  String? _stateId;
  String? _selectingSchemeId;
  ExternalPortalHandoff? _pendingPortalReturn;
  bool _handoffBusy = false;

  @override
  void initState() {
    super.initState();
    _directory = const GovernmentDirectoryRepository().load();
    _stateId = widget.initialStateId;
    final id = widget.caseId;
    if (id != null) {
      final item = widget.controller.caseById(id);
      _stateId = item.stateId;
      _pendingPortalReturn = item.journey.pendingPortalHandoff;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openOfficial(
    Uri destination,
    String title, {
    bool requiresGreenReadiness = false,
  }) async {
    if (!_isOfficial(destination)) return;
    if (requiresGreenReadiness && widget.caseId == null) {
      _showMessage('chooseCaseBeforeApply');
      return;
    }
    if (requiresGreenReadiness) {
      final item = widget.controller.caseById(widget.caseId!);
      final checklist = const DocumentChecklistService().forCase(item);
      final readiness = const ApplicationReadinessEngine().assess(
        item,
        const MismatchDetector().compareCase(
          item,
          includedTypes: checklist.map((entry) => entry.type).toSet(),
        ),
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
          '${tr(dialogContext, 'directoryExternalLinkWarning')}\n\n'
          '$title\n'
          '${destination.host}',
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
    if (_handoffBusy) return;
    if (_pendingPortalReturn != null) {
      _showMessage('resolvePortalHandoffFirst');
      return;
    }
    ExternalPortalHandoff? handoff;
    setState(() => _handoffBusy = true);
    try {
      final id = widget.caseId;
      if (id != null) {
        handoff = await widget.controller.beginExternalPortalHandoff(
          id,
          serviceName: title,
          host: destination.host,
        );
        if (mounted) setState(() => _pendingPortalReturn = handoff);
      }
      final opened = await launchUrl(
        destination,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        await _discardHandoff(handoff);
        if (mounted) _showMessage('serviceCouldNotOpen');
      }
    } on PlatformException {
      try {
        await _discardHandoff(handoff);
      } on Exception {
        if (mounted) _showMessage('saveFailed');
        return;
      }
      if (mounted) _showMessage('serviceCouldNotOpen');
    } on Exception {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _handoffBusy = false);
    }
  }

  Future<void> _discardHandoff(ExternalPortalHandoff? handoff) async {
    final id = widget.caseId;
    if (handoff == null || id == null) return;
    await widget.controller.dismissExternalPortalHandoff(id, handoff.id);
    if (mounted) setState(() => _pendingPortalReturn = null);
  }

  Future<void> _recordPortalVisit() async {
    final handoff = _pendingPortalReturn;
    final id = widget.caseId;
    if (handoff == null || id == null || _handoffBusy) return;
    setState(() => _handoffBusy = true);
    try {
      await widget.controller.completeExternalPortalHandoff(
        id,
        handoff.id,
        notes: tr(context, 'recordedLocallyOnly'),
      );
      if (mounted) {
        setState(() => _pendingPortalReturn = null);
        _showMessage('portalVisitRecorded');
      }
    } on Exception {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _handoffBusy = false);
    }
  }

  Future<void> _dismissPortalReturn() async {
    if (_handoffBusy) return;
    setState(() => _handoffBusy = true);
    try {
      await _discardHandoff(_pendingPortalReturn);
    } on Exception {
      if (mounted) _showMessage('saveFailed');
    } finally {
      if (mounted) setState(() => _handoffBusy = false);
    }
  }

  void _showMessage(String key) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, key))));
  }

  Future<void> _selectScheme(GovernmentScheme scheme) async {
    if (_selectingSchemeId != null) return;
    setState(() => _selectingSchemeId = scheme.id);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    widget.onSelectScheme?.call(scheme);
  }

  bool _isOfficial(Uri uri) =>
      uri.scheme == 'https' &&
      (uri.host.endsWith('.gov.in') ||
          uri.host.endsWith('.nic.in') ||
          uri.host == 'mudra.org.in' ||
          uri.host.endsWith('.mudra.org.in'));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'schemeDirectory'))),
      body: FutureBuilder<GovernmentDirectory>(
        future: _directory,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: Semantics(
                label: tr(context, 'directoryLoading'),
                child: const CircularProgressIndicator(),
              ),
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _DirectoryError(
              error: snapshot.error,
              onRetry: () {
                setState(
                  () =>
                      _directory = const GovernmentDirectoryRepository().load(),
                );
              },
            );
          }
          return _directoryContent(snapshot.data!);
        },
      ),
    );
  }

  Widget _directoryContent(GovernmentDirectory directory) {
    final language = widget.controller.language;
    final query = _search.text.trim().toLowerCase();
    final schemes = directory.schemes
        .where((scheme) {
          final stateMatches =
              scheme.stateId == null || scheme.stateId == _stateId;
          final categoryMatches =
              _category == null || scheme.category == _category;
          final searchMatches =
              query.isEmpty ||
              scheme.name(language).toLowerCase().contains(query) ||
              scheme.summary(language).toLowerCase().contains(query) ||
              scheme.audience(language).toLowerCase().contains(query);
          return stateMatches && categoryMatches && searchMatches;
        })
        .toList(growable: false);
    final stateServices = directory.stateServices
        .where((service) => service.stateId == _stateId)
        .toList(growable: false);
    final selectedState = widget.controller.locationCatalog?.stateById(
      _stateId,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(
          tr(context, 'schemeDirectorySubtitle'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        _applicationPreparationCard(),
        if (_pendingPortalReturn != null) ...[
          const SizedBox(height: 12),
          _portalReturnCard(),
        ],
        const SizedBox(height: 20),
        SectionTitle(tr(context, 'chooseState')),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: _stateId,
          decoration: InputDecoration(
            labelText: tr(context, 'directoryStateSelection'),
            prefixIcon: const Icon(Icons.location_on_outlined),
          ),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(tr(context, 'allIndia')),
            ),
            for (final state
                in widget.controller.locationCatalog?.states ?? const [])
              DropdownMenuItem<String?>(
                value: state.id,
                child: Text(state.localizedName(language)),
              ),
          ],
          onChanged: (value) => setState(() => _stateId = value),
        ),
        if (_stateId != null) ...[
          const SizedBox(height: 14),
          SectionTitle(
            selectedState == null
                ? tr(context, 'stateServices')
                : '${tr(context, 'stateServices')} · '
                      '${selectedState.localizedName(language)}',
          ),
          const SizedBox(height: 8),
          if (stateServices.isEmpty)
            _emptyCard(context, 'stateServicesUnavailable')
          else
            ...stateServices.map(
              (service) => _stateServiceCard(service, language),
            ),
        ],
        const SizedBox(height: 20),
        SectionTitle(tr(context, 'browseSchemes')),
        const SizedBox(height: 10),
        Text(
          '${schemes.length} ${tr(context, 'schemeProfilesAvailable')}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: tr(context, 'searchSchemes'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr(context, 'clearSearch'),
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _categoryChip(null),
            for (final category in SchemeCategory.values)
              _categoryChip(category),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          tr(context, 'directorySourceDisclaimer'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        if (schemes.isEmpty)
          _emptyCard(context, 'noMatchingSchemes')
        else
          ...schemes.map(
            (scheme) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _schemeCard(scheme, language),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: widget.onOpenCases,
          icon: const Icon(Icons.fact_check_outlined),
          label: Text(tr(context, 'recordProgressInCase')),
        ),
      ],
    );
  }

  Widget _applicationPreparationCard() {
    return Card(
      color: const Color(0xFFEAF4F2),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.assignment_turned_in_outlined,
                  color: AppTheme.teal,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(context, 'prepareBeforeApplying'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < 4; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}.',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr(context, 'applicationPreparationStep${index + 1}'),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              tr(context, 'neverEnterSecretsInKaagaz'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _portalReturnCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(context, 'portalReturnReady')),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _handoffBusy ? null : _recordPortalVisit,
                child: Text(tr(context, 'recordPortalVisit')),
              ),
              TextButton(
                onPressed: _handoffBusy ? null : _dismissPortalReturn,
                child: Text(tr(context, 'dismissPortalReturn')),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _categoryChip(SchemeCategory? category) {
    final selected = _category == category;
    return FilterChip(
      label: Text(
        tr(
          context,
          category == null ? 'allCategories' : _categoryKey(category),
        ),
      ),
      selected: selected,
      onSelected: (_) => setState(() => _category = selected ? null : category),
    );
  }

  Widget _schemeCard(GovernmentScheme scheme, String language) {
    final infoUri = scheme.informationUrl;
    final applicationUri = scheme.applicationUrl;
    final statusUri = scheme.statusUrl;
    final grievanceUri = scheme.grievanceUrl;
    final links = <Widget>[
      if (applicationUri != null)
        _openButton(
          applicationUri,
          tr(
            context,
            statusUri == applicationUri
                ? 'officialApplicationAndStatusLink'
                : 'officialApplicationLink',
          ),
          requiresGreenReadiness: true,
        ),
      if (infoUri != null && infoUri != applicationUri)
        _openButton(infoUri, tr(context, 'officialInformationLink')),
      if (statusUri != null &&
          statusUri != applicationUri &&
          statusUri != infoUri)
        _openButton(statusUri, tr(context, 'officialStatusLink')),
      if (grievanceUri != null)
        _openButton(grievanceUri, tr(context, 'officialGrievanceLink')),
    ];

    return Card(
      child: ExpansionTile(
        leading: Icon(_categoryIcon(scheme.category), color: AppTheme.teal),
        title: Text(
          scheme.name(language),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(scheme.summary(language)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: scheme.benefitTypes
                    .map(
                      (type) => Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(tr(context, _benefitKey(type))),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _detailLabel(context, 'intendedAudience'),
          Text(scheme.audience(language)),
          const SizedBox(height: 12),
          _detailLabel(context, 'schemeVerificationStatus'),
          Chip(
            avatar: Icon(
              scheme.verificationStatus == SchemeVerificationStatus.verified
                  ? Icons.verified_outlined
                  : Icons.info_outline,
              size: 18,
            ),
            label: Text(
              tr(context, _verificationKey(scheme.verificationStatus)),
            ),
          ),
          const SizedBox(height: 8),
          _detailLabel(context, 'officiallyReportedRequirements'),
          if (scheme.requirements(language).isEmpty)
            Text(tr(context, 'noVerifiedRequirements'))
          else
            ...scheme.requirements(language).map(_bullet),
          const SizedBox(height: 12),
          _detailLabel(context, 'documentsToKeepReady'),
          if (scheme.documents(language).isEmpty)
            Text(
              tr(context, 'noVerifiedDocumentList'),
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            ...scheme.documents(language).map(_bullet),
          if (scheme.preparationSuggestions(language).isNotEmpty) ...[
            const SizedBox(height: 12),
            _detailLabel(context, 'generalPreparationSuggestions'),
            ...scheme.preparationSuggestions(language).map(_bullet),
          ],
          const SizedBox(height: 12),
          _detailLabel(context, 'sourceAndVerification'),
          Text('${scheme.sourceName} · ${scheme.sourceTitle}'),
          Text(
            '${scheme.lastVerified.toLocal().toString().split(' ').first} · '
            '${scheme.verificationNote(language)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (widget.onSelectScheme != null) ...[
            AnimatedScale(
              scale: _selectingSchemeId == scheme.id ? 1.025 : 1,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: FilledButton.icon(
                onPressed: _selectingSchemeId == scheme.id
                    ? null
                    : () => _selectScheme(scheme),
                style: FilledButton.styleFrom(
                  backgroundColor: _selectingSchemeId == scheme.id
                      ? AppTheme.teal
                      : null,
                ),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    _selectingSchemeId == scheme.id
                        ? Icons.check_circle
                        : Icons.check_circle_outline,
                    key: ValueKey(_selectingSchemeId == scheme.id),
                  ),
                ),
                label: Text(tr(context, 'useSchemeForCase')),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (links.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: links)
          else
            Text(
              tr(context, 'noDirectApplicationLink'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          _openButton(
            scheme.sourceUrl,
            tr(context, 'openSchemeSource'),
            icon: Icons.source_outlined,
          ),
        ],
      ),
    );
  }

  Widget _stateServiceCard(StateServicePortal service, String language) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.account_balance_outlined,
                color: AppTheme.teal,
              ),
              title: Text(service.name(language)),
              subtitle: Text(
                '${service.description(language)}\n'
                '${service.sourceName} · ${tr(context, 'sourceCheckedOn')} '
                '${service.lastVerified.toLocal().toString().split(' ').first}',
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.open_in_new),
              onTap: () =>
                  _openOfficial(service.portalUrl, service.name(language)),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _openButton(service.portalUrl, tr(context, 'openService')),
                if (service.sourceUrl != service.portalUrl)
                  _openButton(
                    service.sourceUrl,
                    tr(context, 'openSchemeSource'),
                    icon: Icons.source_outlined,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _openButton(
    Uri uri,
    String label, {
    IconData? icon,
    bool requiresGreenReadiness = false,
  }) => OutlinedButton.icon(
    onPressed: _isOfficial(uri)
        ? () => _openOfficial(
            uri,
            label,
            requiresGreenReadiness: requiresGreenReadiness,
          )
        : null,
    icon: Icon(icon ?? Icons.open_in_new, size: 18),
    label: Text(label),
  );

  Widget _bullet(String text) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('•  '),
        Expanded(child: Text(text)),
      ],
    ),
  );

  Widget _detailLabel(BuildContext context, String key) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 4),
    child: Text(
      tr(context, key),
      style: Theme.of(context).textTheme.labelLarge,
    ),
  );

  Widget _emptyCard(BuildContext context, String key) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(tr(context, key)),
    ),
  );

  String _categoryKey(SchemeCategory category) => switch (category) {
    SchemeCategory.agriculture => 'categoryAgriculture',
    SchemeCategory.business => 'categoryBusiness',
    SchemeCategory.education => 'categoryEducation',
    SchemeCategory.healthcare => 'categoryHealthcare',
    SchemeCategory.housing => 'categoryHousing',
    SchemeCategory.employment => 'categoryEmployment',
    SchemeCategory.skills => 'categorySkills',
    SchemeCategory.financialAssistance => 'categoryFinance',
    SchemeCategory.financialInclusion => 'categoryFinancialInclusion',
    SchemeCategory.socialWelfare => 'categorySocialWelfare',
    SchemeCategory.pension => 'categoryPension',
    SchemeCategory.womenChild => 'categoryWomenChild',
  };

  String _benefitKey(SchemeBenefitType type) => switch (type) {
    SchemeBenefitType.directBenefit => 'schemeBenefitDirectBenefit',
    SchemeBenefitType.loan => 'schemeBenefitLoan',
    SchemeBenefitType.subsidy => 'schemeBenefitSubsidy',
    SchemeBenefitType.grant => 'schemeBenefitGrant',
    SchemeBenefitType.insurance => 'schemeBenefitInsurance',
    SchemeBenefitType.scholarship => 'schemeBenefitScholarship',
    SchemeBenefitType.pension => 'schemeBenefitPension',
    SchemeBenefitType.training => 'schemeBenefitTraining',
    SchemeBenefitType.employment => 'schemeBenefitEmployment',
    SchemeBenefitType.inKindService => 'schemeBenefitInKindService',
    SchemeBenefitType.financialService => 'schemeBenefitFinancialService',
    SchemeBenefitType.unspecified => 'schemeBenefitUnspecified',
  };

  String _verificationKey(SchemeVerificationStatus status) => switch (status) {
    SchemeVerificationStatus.verified => 'schemeStatusVerified',
    SchemeVerificationStatus.partiallyVerified =>
      'schemeStatusPartiallyVerified',
    SchemeVerificationStatus.unverified => 'schemeStatusUnverified',
    SchemeVerificationStatus.illustrative => 'schemeStatusIllustrative',
    SchemeVerificationStatus.outdated => 'schemeStatusOutdated',
  };

  IconData _categoryIcon(SchemeCategory category) => switch (category) {
    SchemeCategory.agriculture => Icons.agriculture_outlined,
    SchemeCategory.business => Icons.storefront_outlined,
    SchemeCategory.education => Icons.school_outlined,
    SchemeCategory.healthcare => Icons.health_and_safety_outlined,
    SchemeCategory.housing => Icons.home_work_outlined,
    SchemeCategory.employment => Icons.work_outline,
    SchemeCategory.skills => Icons.construction_outlined,
    SchemeCategory.financialAssistance => Icons.account_balance_wallet_outlined,
    SchemeCategory.financialInclusion => Icons.account_balance_outlined,
    SchemeCategory.socialWelfare => Icons.volunteer_activism_outlined,
    SchemeCategory.pension => Icons.elderly_outlined,
    SchemeCategory.womenChild => Icons.family_restroom_outlined,
  };
}

class _DirectoryError extends StatelessWidget {
  const _DirectoryError({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40, color: AppTheme.muted),
          const SizedBox(height: 12),
          Text(tr(context, 'directoryLoadError')),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(tr(context, 'retry')),
          ),
        ],
      ),
    ),
  );
}
