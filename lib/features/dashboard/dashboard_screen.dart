import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../services/sensitive_data.dart';
import '../../models/beneficiary_case.dart';
import '../../services/mismatch_detector.dart';
import '../../widgets/common.dart';
import '../cases/case_screens.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenCases,
    required this.onOpenSchemes,
  });

  final AppController controller;
  final VoidCallback onOpenCases;
  final VoidCallback onOpenSchemes;

  @override
  Widget build(BuildContext context) {
    final documentsReviewed = controller.cases.fold<int>(
      0,
      (total, item) =>
          total +
          item.documents.values.where((document) => document.isReviewed).length,
    );
    final detector = MismatchDetector();
    final mismatches = controller.cases
        .expand(detector.compareCase)
        .where((comparison) => comparison.needsAttention)
        .length;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, 'welcome'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr(context, 'brand'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.subtle,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.fact_check_outlined,
                  color: AppTheme.teal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          PageTitle(
            title: tr(context, 'overview'),
            subtitle: tr(context, 'tagline'),
          ),
          const SizedBox(height: 18),
          PrimaryActionButton(
            label: tr(context, 'newCase'),
            icon: Icons.add,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CaseFormScreen(controller: controller),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onOpenSchemes,
            icon: const Icon(Icons.explore_outlined),
            label: Text(tr(context, 'schemeDirectory')),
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
          const SizedBox(height: 24),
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
          const SizedBox(height: 14),
          Card(
            color: AppTheme.navy,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.route_outlined,
                        color: Color(0xFF84D6C9),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr(context, 'progress'),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr(context, 'reviewBeforeNextStep'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: controller.cases.isEmpty
                        ? 0
                        : controller.cases
                                  .map((item) => item.documentProgress)
                                  .reduce((a, b) => a + b) /
                              controller.cases.length,
                    backgroundColor: Colors.white24,
                    color: const Color(0xFF84D6C9),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CaseSummaryCard extends StatelessWidget {
  const _CaseSummaryCard({
    required this.item,
    required this.stateName,
    required this.onTap,
  });

  final BeneficiaryCase item;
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
              LinearProgressIndicator(value: item.documentProgress),
            ],
          ),
        ),
      ),
    );
  }
}
