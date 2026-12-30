import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../services/sensitive_data.dart';
import '../../models/beneficiary_case.dart';
import '../../services/document_checklist_service.dart';
import '../../services/mismatch_detector.dart';
import '../../widgets/common.dart';
import '../cases/case_screens.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onNewCase,
    required this.onOpenCases,
    required this.onOpenSchemes,
  });

  final AppController controller;
  final VoidCallback onNewCase;
  final VoidCallback onOpenCases;
  final VoidCallback onOpenSchemes;

  @override
  Widget build(BuildContext context) {
    const checklistService = DocumentChecklistService();
    final documentsReviewed = controller.cases.fold<int>(0, (total, item) {
      final checklist = checklistService.forCase(item);
      return total +
          checklist
              .where((entry) => item.documents[entry.type]?.isReviewed == true)
              .length;
    });
    final detector = MismatchDetector();
    final mismatches = controller.cases.fold<int>(0, (total, item) {
      final includedTypes = checklistService
          .forCase(item)
          .map((entry) => entry.type)
          .toSet();
      return total +
          detector
              .compareCase(item, includedTypes: includedTypes)
              .where((comparison) => comparison.needsAttention)
              .length;
    });
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.navy, Color(0xFF20566A)],
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.fact_check_outlined,
                        color: Color(0xFF9BE1D5),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context, 'welcome'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr(context, 'brand'),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  tr(context, 'overview'),
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(color: Colors.white, fontSize: 26),
                ),
                const SizedBox(height: 7),
                Text(
                  tr(context, 'tagline'),
                  style: const TextStyle(color: Colors.white70, height: 1.4),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: onNewCase,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.navy,
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(tr(context, 'newCase')),
                    ),
                    OutlinedButton.icon(
                      onPressed: onOpenSchemes,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                      ),
                      icon: const Icon(Icons.explore_outlined),
                      label: Text(tr(context, 'schemeDirectory')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionTitle(
            tr(context, 'recentCases'),
            action: TextButton(
              onPressed: onOpenCases,
              child: Text(tr(context, 'cases')),
            ),
          ),
          const SizedBox(height: 10),
          if (controller.cases.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr(context, 'emptyCases')),
              ),
            )
          else
            ...controller.cases
                .take(3)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CaseSummaryCard(
                      item: item,
                      checklist: const DocumentChecklistService().forCase(item),
                      stateName: controller.localizedStateName(
                        item.stateId,
                        controller.language,
                        item.state,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CaseDetailScreen(
                            controller: controller,
                            caseId: item.id,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: tr(context, 'documentsReviewed'),
                  value: '$documentsReviewed',
                  icon: Icons.description_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MetricTile(
                  label: tr(context, 'possibleMismatches'),
                  value: '$mismatches',
                  icon: Icons.rule_outlined,
                  accent: const Color(0xFFB87924),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaseSummaryCard extends StatelessWidget {
  const _CaseSummaryCard({
    required this.item,
    required this.checklist,
    required this.stateName,
    required this.onTap,
  });

  final BeneficiaryCase item;
  final List<DocumentChecklistItem> checklist;
  final String stateName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      maskSensitiveNumbers(item.beneficiaryName),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (item.isDemo) DemoBadge(label: tr(context, 'demo')),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, color: AppTheme.muted),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                '${item.district}, $stateName  ·  ${item.scheme}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 13),
              LinearProgressIndicator(
                value: checklist.isEmpty
                    ? 0
                    : checklist
                              .where(
                                (entry) =>
                                    item.documents[entry.type]?.isReviewed ==
                                    true,
                              )
                              .length /
                          checklist.length,
              ),
              const SizedBox(height: 7),
              Text(
                checklist.isEmpty
                    ? tr(context, 'schemeRequirementsUnavailable')
                    : '${checklist.where((entry) => item.documents[entry.type]?.isReviewed == true).length}/${checklist.length} ${tr(context, 'documents')}',
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
