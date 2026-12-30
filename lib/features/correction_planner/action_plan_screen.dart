import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../models/beneficiary_case.dart';
import '../../services/correction_planner.dart';
import '../../services/correction_routes.dart';
import '../../services/field_authority_mapping.dart';
import '../../services/sensitive_data.dart';
import '../../services/mismatch_detector.dart';
import '../../widgets/common.dart';
import '../cases/case_journey_screen.dart';

class ActionPlanHomeScreen extends StatelessWidget {
  const ActionPlanHomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'plans'))),
      body: controller.cases.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(context, 'emptyCases'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                PageTitle(
                  title: tr(context, 'plans'),
                  subtitle: tr(context, 'confirmVariationFirst'),
                ),
                const SizedBox(height: 18),
                for (final item in controller.cases) ...[
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: const Icon(
                        Icons.route_outlined,
                        color: AppTheme.teal,
                        size: 30,
                      ),
                      title: Text(maskSensitiveNumbers(item.beneficiaryName)),
                      subtitle: Text(
                        '${item.district}, ${controller.localizedStateName(item.stateId, controller.language, item.state)} · ${item.scheme}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ActionPlanScreen(
                            controller: controller,
                            caseId: item.id,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  tr(context, 'illustrative'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}

class ActionPlanScreen extends StatefulWidget {
  const ActionPlanScreen({
    super.key,
    required this.controller,
    required this.caseId,
  });

  final AppController controller;
  final String caseId;

  @override
  State<ActionPlanScreen> createState() => _ActionPlanScreenState();
}

class _ActionPlanScreenState extends State<ActionPlanScreen> {
  final _planner = const CorrectionPlanner();

  @override
  Widget build(BuildContext context) {
    final language = widget.controller.language;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'plans')),
        actions: [
          IconButton(
            tooltip: tr(context, 'guidedAssistance'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CaseJourneyScreen(
                  controller: widget.controller,
                  caseId: widget.caseId,
                ),
              ),
            ),
            icon: const Icon(Icons.alt_route),
          ),
          IconButton(
            tooltip: tr(context, 'home'),
            onPressed: widget.controller.requestHome,
            icon: const Icon(Icons.home_outlined),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final item = widget.controller.caseById(widget.caseId);
          final comparisons = MismatchDetector().compareCase(item);
          return FutureBuilder<List<PlannerAction>>(
            future: widget.controller.correctionRules,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '${tr(context, 'loadRulesError')}: ${snapshot.error}',
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final actions = _planner.forCase(
                snapshot.data!,
                comparisons,
                needsVerificationKeys:
                    item.analysisStale || item.actionPlanStale
                    ? <String>{}
                    : comparisons
                          .where((comparison) {
                            if (!comparison.needsAttention) return false;
                            final review =
                                item.mismatchReviews[comparison.reviewKey];
                            return review == null ||
                                (!review.isStale &&
                                    (review.decision ==
                                            MismatchDecision.unresolved ||
                                        review.decision ==
                                            MismatchDecision
                                                .needsVerification));
                          })
                          .map((comparison) => comparison.reviewKey)
                          .toSet(),
                notesByComparison: {
                  for (final entry in item.mismatchReviews.entries)
                    if (!entry.value.isStale && entry.value.note.isNotEmpty)
                      entry.key: entry.value.note,
                },
                staleComparisonKeys: {
                  for (final entry in item.mismatchReviews.entries)
                    if (entry.value.isStale) entry.key,
                },
              );
              final currentActions = item.analysisStale || item.actionPlanStale
                  ? const <PlannerAction>[]
                  : actions;
              final completedCount = currentActions
                  .where(
                    (action) => item.completedActionIds.contains(action.id),
                  )
                  .length;
              final currentActionIds = currentActions
                  .map((action) => action.id)
                  .toSet();
              final retainedPreviousCompletion = item.completedActionIds.any(
                (id) => !currentActionIds.contains(id),
              );
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  PageTitle(
                    title: tr(context, 'plans'),
                    subtitle:
                        '${maskSensitiveNumbers(item.beneficiaryName)} · ${item.district}, ${widget.controller.localizedStateName(item.stateId, language, item.state)}',
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5E5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(tr(context, 'illustrative')),
                  ),
                  const SizedBox(height: 16),
                  if (retainedPreviousCompletion ||
                      item.historicalCompletedActionIds.isNotEmpty) ...[
                    Text(tr(context, 'legacyPlanHistory')),
                    const SizedBox(height: 12),
                  ],
                  if (item.analysisStale || item.actionPlanStale) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          tr(
                            context,
                            item.analysisStale
                                ? 'analysisStale'
                                : 'actionPlanStale',
                          ),
                        ),
                      ),
                    ),
                  ] else if (currentActions.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(tr(context, 'noPlan')),
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(child: Text(tr(context, 'progress'))),
                        Text('$completedCount / ${currentActions.length}'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: completedCount / currentActions.length,
                    ),
                    const SizedBox(height: 16),
                    for (var index = 0; index < currentActions.length; index++)
                      _ActionCard(
                        action: currentActions[index],
                        index: index + 1,
                        actions: currentActions,
                        item: item,
                        controller: widget.controller,
                      ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    tr(context, 'disclaimer'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.action,
    required this.index,
    required this.actions,
    required this.item,
    required this.controller,
  });

  final PlannerAction action;
  final int index;
  final List<PlannerAction> actions;
  final BeneficiaryCase item;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final language = controller.language;
    final completed = item.completedActionIds.contains(action.id);
    final description = language == 'hi'
        ? action.descriptionHi.trim()
        : action.description.trim();
    final fallbackDescription = tr(context, 'manualReviewAction');
    final assessment = action.authorityAssessment;
    final comparedValues = action.comparisonField == null
        ? null
        : '${tr(context, action.comparisonField!)}: '
              '${_documentTypeLabel(context, action.leftDocument!)} “${maskSensitiveNumbers(action.leftValue ?? '')}” ↔ '
              '${_documentTypeLabel(context, action.rightDocument!)} “${maskSensitiveNumbers(action.rightValue ?? '')}”';
    final references = assessment == null || assessment.references.isEmpty
        ? tr(context, 'manualFallback')
        : assessment.references
              .map((reference) => _authorityReferenceLabel(context, reference))
              .join(' · ');
    final unmet = action.prerequisites.where(
      (id) => !item.completedActionIds.contains(id),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: completed
                        ? AppTheme.teal
                        : const Color(0xFFEAF1F5),
                    foregroundColor: completed ? Colors.white : AppTheme.navy,
                    child: completed
                        ? const Icon(Icons.check, size: 17)
                        : Text('$index'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      description.isNotEmpty
                          ? description
                          : fallbackDescription,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (comparedValues != null) ...[
                _detailLine(
                  context,
                  Icons.compare_arrows,
                  tr(context, 'actionField'),
                  comparedValues,
                ),
                const SizedBox(height: 10),
                _detailLine(
                  context,
                  Icons.info_outline,
                  tr(context, 'whyItMatters'),
                  tr(context, 'whyValuesDiffer'),
                ),
                const SizedBox(height: 10),
                _detailLine(
                  context,
                  Icons.account_balance_outlined,
                  tr(context, 'referenceSources'),
                  references,
                ),
                const SizedBox(height: 6),
                Text(
                  tr(context, 'referenceCaution'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (action.suggestedChannel != null) ...[
                  const SizedBox(height: 10),
                  _detailLine(
                    context,
                    Icons.place_outlined,
                    tr(context, 'suggestedChannel'),
                    action.suggestedChannel!,
                  ),
                ],
                const SizedBox(height: 10),
                _detailLine(
                  context,
                  Icons.description_outlined,
                  tr(context, 'documentsToReview'),
                  '${_documentTypeLabel(context, action.leftDocument!)} · ${_documentTypeLabel(context, action.rightDocument!)}',
                ),
                const SizedBox(height: 10),
                _detailLine(
                  context,
                  Icons.help_outline,
                  tr(context, 'manualFallback'),
                  tr(context, 'manualFallbackDetails'),
                ),
                if (action.reviewNote?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 10),
                  _detailLine(
                    context,
                    Icons.notes_outlined,
                    tr(context, 'reviewNote'),
                    maskSensitiveNumbers(action.reviewNote!),
                  ),
                ],
                for (final route in action.routes) ...[
                  const SizedBox(height: 14),
                  _detailLine(
                    context,
                    Icons.route_outlined,
                    tr(context, 'suggestedChannel'),
                    language == 'hi' ? route.fixChannelHi : route.fixChannel,
                  ),
                  const SizedBox(height: 8),
                  _detailLine(
                    context,
                    Icons.info_outline,
                    tr(context, 'routeInstructions'),
                    language == 'hi'
                        ? route.instructionsHi
                        : route.instructions,
                  ),
                  const SizedBox(height: 8),
                  _detailLine(
                    context,
                    Icons.help_outline,
                    tr(context, 'routeOfflineFallback'),
                    language == 'hi'
                        ? route.offlineFallbackHi
                        : route.offlineFallback,
                  ),
                  const SizedBox(height: 8),
                  if (route.hasVerifiedDestination) ...[
                    _detailLine(
                      context,
                      Icons.open_in_new,
                      tr(context, 'routeOfficialDestination'),
                      route.destinationUrl!,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (route.verifiedOn != null)
                    _detailLine(
                      context,
                      Icons.verified_outlined,
                      tr(context, 'routeVerifiedDate'),
                      '${route.verifiedOn!.year.toString().padLeft(4, '0')}-'
                      '${route.verifiedOn!.month.toString().padLeft(2, '0')}-'
                      '${route.verifiedOn!.day.toString().padLeft(2, '0')}',
                    ),
                  if (route.verifiedOn == null)
                    Text(
                      tr(context, 'routeVerificationMissing'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (const RouteFreshnessPolicy().evaluate(route) ==
                      RouteSourceFreshness.verificationOutdated)
                    Text(
                      tr(context, 'routeVerificationOutdated'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 8),
                  _detailLine(
                    context,
                    Icons.source_outlined,
                    tr(context, 'routeSource'),
                    route.sourceUrl,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    language == 'hi' ? route.disclaimerHi : route.disclaimer,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (action.routes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr(context, 'routeInformational'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 10),
                if (action.routes.isEmpty)
                  Text(
                    tr(context, 'suggestedNotVerified'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
              _detailLine(
                context,
                Icons.account_balance_outlined,
                tr(context, 'authority'),
                language == 'hi' ? action.officeHi : action.office,
              ),
              const SizedBox(height: 10),
              _detailLine(
                context,
                Icons.checklist_outlined,
                tr(context, 'requirements'),
                language == 'hi' ? action.preparationHi : action.preparation,
              ),
              if (action.prerequisites.isNotEmpty) ...[
                const SizedBox(height: 10),
                _detailLine(
                  context,
                  Icons.link,
                  tr(context, 'dependency'),
                  action.prerequisites
                      .map(
                        (id) => actions
                            .where((candidate) => candidate.id == id)
                            .first,
                      )
                      .map(
                        (dependency) => language == 'hi'
                            ? dependency.descriptionHi
                            : dependency.description,
                      )
                      .join(' '),
                ),
              ],
              const SizedBox(height: 12),
              if (action.verificationStatus == 'verified' &&
                  action.sourceUrl.trim().isNotEmpty)
                Text(
                  '${tr(context, 'verifiedSourceReference')}\n${action.sourceUrl}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: !completed && unmet.isNotEmpty
                      ? null
                      : () async {
                          try {
                            await controller.setActionCompleted(
                              item.id,
                              action,
                              !completed,
                              actions,
                            );
                          } on StateError catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    tr(context, error.message.toString()),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  icon: Icon(
                    completed ? Icons.undo : Icons.check_circle_outline,
                  ),
                  label: Text(
                    completed
                        ? tr(context, 'completed')
                        : tr(context, 'complete'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailLine(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppTheme.teal),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText.rich(
            TextSpan(
              style: Theme.of(context).textTheme.bodySmall,
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _documentTypeLabel(BuildContext context, DocumentType type) =>
    tr(context, switch (type) {
      DocumentType.aadhaar => 'aadhaar',
      DocumentType.bankPassbook => 'bankPassbook',
      DocumentType.khatauni => 'khatauni',
    });

String _authorityReferenceLabel(
  BuildContext context,
  AuthorityReference reference,
) => tr(context, switch (reference) {
  AuthorityReference.aadhaarUidai => 'identityReference',
  AuthorityReference.bankRecords => 'bankReference',
  AuthorityReference.pfms => 'pfmsReference',
  AuthorityReference.stateRevenue => 'landReference',
});
