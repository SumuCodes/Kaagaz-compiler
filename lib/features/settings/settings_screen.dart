import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../services/case_backup_service.dart';
import '../../services/rule_coverage.dart';
import '../../services/rule_validation.dart';
import '../../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _backupBusy = false;

  Future<void> _exportBackup() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    try {
      final bytes = await widget.controller.createCaseBackup();
      final result = await FilePicker.saveFile(
        fileName:
            'kaagaz_backup_${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.kcb',
        bytes: bytes,
        mimeType: 'application/zip',
      );
      if (result != null && mounted) _showMessage('backupCreated');
    } on CaseBackupException catch (error) {
      if (mounted) _showMessage(error.messageKey);
    } on Object {
      if (mounted) _showMessage('backupFailed');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    try {
      final selected = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (selected == null) return;
      final selectedLength = await selected.length();
      if (selectedLength != null && selectedLength > 256 * 1024 * 1024) {
        throw const CaseBackupException('backupTooLarge');
      }
      final bytes = await selected.readAsBytes();
      await widget.controller.restoreCaseBackup(bytes);
      if (mounted) _showMessage('backupRestored');
    } on CaseBackupException catch (error) {
      if (mounted) _showMessage(error.messageKey);
    } on Object {
      if (mounted) _showMessage('invalidBackup');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  void _showMessage(String key) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, key))));
  }

  Future<void> _showRuleDiagnostics() async {
    try {
      final result = await widget.controller.correctionRuleLoadResult;
      if (!mounted) return;
      final report = const RuleCoverageService().audit(
        result.rules,
        result.diagnostics,
      );
      final excluded = result.diagnostics
          .where(
            (diagnostic) =>
                diagnostic.status == RuleDiagnosticStatus.quarantined ||
                diagnostic.status == RuleDiagnosticStatus.rejected,
          )
          .toList(growable: false);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(dialogContext, 'ruleDiagnostics')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${tr(dialogContext, 'ruleAcceptedCount')}: ${result.rules.length}',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${tr(dialogContext, 'ruleExcludedCount')}: ${excluded.length}',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${tr(dialogContext, 'ruleUnsupportedCount')}: ${report.unsupportedStateSchemeCombinations.length}',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${tr(dialogContext, 'ruleMissingProvenanceCount')}: ${report.missingSourceMetadata.length}',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${tr(dialogContext, 'ruleOutdatedCount')}: ${report.outdatedSources.length}',
                  ),
                  if (excluded.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    for (final diagnostic in excluded.take(20))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          '${diagnostic.ruleId ?? 'entry-${diagnostic.index}'} '
                          '[${diagnostic.category.name}] '
                          '${diagnostic.field == null ? '' : '(${diagnostic.field}) '}'
                          '${diagnostic.explanation}',
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr(dialogContext, 'close')),
            ),
          ],
        ),
      );
    } on Object {
      if (mounted) {
        _showMessage('ruleDiagnosticsFailed');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = widget.controller.language;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'settings'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          PageTitle(
            title: tr(context, 'settings'),
            subtitle: tr(context, 'tagline'),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, 'language'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('English')),
                      ButtonSegment(value: 'hi', label: Text('हिन्दी')),
                    ],
                    selected: {language},
                    onSelectionChanged: (selection) =>
                        widget.controller.setLanguage(selection.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.archive_outlined),
                  title: Text(tr(context, 'backupRestore')),
                  subtitle: Text(tr(context, 'backupDescription')),
                ),
                ListTile(
                  enabled: !_backupBusy,
                  leading: _backupBusy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.file_upload_outlined),
                  title: Text(tr(context, 'exportBackup')),
                  onTap: _backupBusy ? null : _exportBackup,
                ),
                ListTile(
                  enabled: !_backupBusy,
                  leading: const Icon(Icons.file_download_outlined),
                  title: Text(tr(context, 'restoreBackup')),
                  onTap: _backupBusy ? null : _restoreBackup,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.rule_folder_outlined),
              title: Text(tr(context, 'ruleDiagnostics')),
              subtitle: Text(tr(context, 'ruleDiagnosticsDescription')),
              onTap: _showRuleDiagnostics,
            ),
          ),
          const SizedBox(height: 12),
          _SettingsInfo(
            icon: Icons.lock_outline,
            title: tr(context, 'privacy'),
            body: tr(context, 'privacyText'),
          ),
          const SizedBox(height: 12),
          _SettingsInfo(
            icon: Icons.info_outline,
            title: tr(context, 'about'),
            body: tr(context, 'aboutText'),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.delete_sweep_outlined,
                color: AppTheme.navy,
              ),
              title: Text(tr(context, 'clearDemo')),
              subtitle: Text(tr(context, 'removeDemoDescription')),
              onTap: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    content: Text(tr(dialogContext, 'clearDemoConfirm')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: Text(tr(dialogContext, 'cancel')),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: Text(tr(dialogContext, 'delete')),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                await widget.controller.clearDemoCases();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(tr(context, 'clearDemoDone'))),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF1F5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              tr(context, 'disclaimer'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsInfo extends StatelessWidget {
  const _SettingsInfo({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.teal),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 7),
                  Text(body, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
