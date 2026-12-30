import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../services/sensitive_data.dart';
import '../../services/document_checklist_service.dart';
import '../../widgets/common.dart';
import 'case_screens.dart';

class CasesScreen extends StatelessWidget {
  const CasesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'cases'))),
      floatingActionButton: controller.cases.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CaseFormScreen(controller: controller),
                ),
              ),
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'newCase')),
            ),
      body: controller.cases.isEmpty
          ? _emptyState(context)
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 90),
              itemCount: controller.cases.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = controller.cases[index];
                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CaseDetailScreen(
                          controller: controller,
                          caseId: item.id,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: const Color(0xFFEAF1F5),
                                foregroundColor: AppTheme.navy,
                                child: Text(
                                  item.beneficiaryName.isEmpty
                                      ? '?'
                                      : maskSensitiveNumbers(
                                          item.beneficiaryName,
                                        )[0].toUpperCase(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      maskSensitiveNumbers(
                                        item.beneficiaryName,
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      '${item.district}, ${controller.localizedStateName(item.stateId, controller.language, item.state)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (item.isDemo)
                                DemoBadge(label: tr(context, 'demo')),
                            ],
                          ),
                          const SizedBox(height: 14),
                          LinearProgressIndicator(value: item.documentProgress),
                          const SizedBox(height: 8),
                          Text(
                            '${const DocumentChecklistService().forCase(item).where((entry) => item.documents[entry.type]?.isReviewed == true).length}/${const DocumentChecklistService().forCase(item).length}  ${tr(context, 'documents')}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _emptyState(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: AppTheme.subtle,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.folder_open_outlined,
              color: AppTheme.teal,
              size: 34,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            tr(context, 'emptyCases'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 260,
            child: PrimaryActionButton(
              label: tr(context, 'newCase'),
              icon: Icons.add,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CaseFormScreen(controller: controller),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
