import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../services/sensitive_data.dart';
import '../../widgets/common.dart';
import 'case_screens.dart';

class CasesScreen extends StatelessWidget {
  const CasesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'cases'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CaseFormScreen(controller: controller),
          ),
        ),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'newCase')),
      ),
      body: controller.cases.isEmpty
          ? Center(child: Text(tr(context, 'emptyCases')))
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
                            '${item.documents.values.where((doc) => doc.name.trim().isNotEmpty).length}/${item.documents.length < 3 ? 3 : item.documents.length}  ${tr(context, 'documents')}',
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
}
