import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../models/beneficiary_case.dart';
import '../../services/sensitive_data.dart';
import '../../services/mismatch_detector.dart';

class MismatchReviewScreen extends StatelessWidget {
  const MismatchReviewScreen({
    super.key,
    required this.controller,
    required this.caseId,
  });

  final AppController controller;
  final String caseId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'mismatchReview'))),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final item = controller.caseById(caseId);
          final comparisons = const MismatchDetector()
              .compareCase(item)
              .where((comparison) => comparison.needsAttention)
              .toList();
          if (comparisons.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(context, 'noMismatchesToReview'),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              Text(
                tr(context, 'reviewDisclaimer'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              for (final comparison in comparisons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _MismatchReviewCard(
                    key: ValueKey(comparison.reviewKey),
                    comparison: comparison,
                    review:
                        item.mismatchReviews[comparison.reviewKey] ??
                        const MismatchReview(),
                    onSave: (decision, note) => controller.setMismatchReview(
                      caseId,
                      comparison.reviewKey,
                      decision,
                      note,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MismatchReviewCard extends StatefulWidget {
  const _MismatchReviewCard({
    super.key,
    required this.comparison,
    required this.review,
    required this.onSave,
  });

  final FieldComparison comparison;
  final MismatchReview review;
  final Future<void> Function(MismatchDecision decision, String note) onSave;

  @override
  State<_MismatchReviewCard> createState() => _MismatchReviewCardState();
}

class _MismatchReviewCardState extends State<_MismatchReviewCard> {
  late final TextEditingController _note;
  late MismatchDecision _decision;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(
      text: maskSensitiveNumbers(widget.review.note),
    );
    _decision = widget.review.decision;
  }

  @override
  void didUpdateWidget(covariant _MismatchReviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.review != widget.review) {
      _note.text = maskSensitiveNumbers(widget.review.note);
      _decision = widget.review.decision;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save({MismatchDecision? decision}) async {
    setState(() {
      _saving = true;
      if (decision != null) _decision = decision;
    });
    try {
      await widget.onSave(_decision, _note.text.trim());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final comparison = widget.comparison;
    final possibleVariation =
        comparison.category == MatchCategory.possibleVariation;
    final fieldLabel = tr(context, switch (comparison.field) {
      'fatherName' => 'fatherName',
      'address' => 'address',
      _ => 'name',
    });
    final confidenceLabel = tr(
      context,
      possibleVariation ? 'variationToConfirm' : 'possibleMismatch',
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.compare_arrows, color: AppTheme.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fieldLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  confidenceLabel,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: const Color(0xFF8A5A16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _valueLine(
              context,
              _documentLabel(context, comparison.leftDocument),
              maskSensitiveNumbers(comparison.leftValue),
            ),
            const SizedBox(height: 8),
            Text(
              '${(comparison.similarity * 100).round()}% ${tr(context, 'textSimilarity')}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 8),
            _valueLine(
              context,
              _documentLabel(context, comparison.rightDocument),
              maskSensitiveNumbers(comparison.rightValue),
            ),
            const SizedBox(height: 12),
            Text(
              tr(context, 'authorityCannotChooseRecord'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              tr(context, switch (comparison.category) {
                MatchCategory.possibleVariation => 'variationExplanation',
                MatchCategory.discrepancy => 'discrepancyExplanation',
                MatchCategory.exact => 'exactExplanation',
                MatchCategory.normalized => 'normalizedExplanation',
              }),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            if (widget.review.historicalDecision != null)
              Text(
                '${tr(context, 'historicalDecision')}: ${tr(context, switch (widget.review.historicalDecision!) {
                  MismatchDecision.acceptVariation => 'acceptVariation',
                  MismatchDecision.needsVerification => 'needsVerification',
                  MismatchDecision.dismiss => 'dismiss',
                  MismatchDecision.unresolved => 'unresolved',
                })}',
              ),
            Text(
              tr(context, 'yourDecision'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _decisionChip(
                  context,
                  MismatchDecision.acceptVariation,
                  'acceptVariation',
                ),
                _decisionChip(
                  context,
                  MismatchDecision.needsVerification,
                  'needsVerification',
                ),
                _decisionChip(context, MismatchDecision.dismiss, 'dismiss'),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              onChanged: (value) {
                final masked = maskSensitiveNumbers(value);
                if (masked != value) {
                  _note.value = TextEditingValue(
                    text: masked,
                    selection: TextSelection.collapsed(offset: masked.length),
                  );
                }
              },
              maxLines: 3,
              decoration: InputDecoration(
                labelText: tr(context, 'reviewNote'),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : () => _save(),
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(tr(context, 'saveNote')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _decisionChip(
    BuildContext context,
    MismatchDecision decision,
    String labelKey,
  ) => ChoiceChip(
    label: Text(tr(context, labelKey)),
    selected: _decision == decision,
    onSelected: _saving
        ? null
        : (selected) {
            if (selected) _save(decision: decision);
          },
  );

  Widget _valueLine(BuildContext context, String document, String value) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(document, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 3),
            Text(
              value,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}

String _documentLabel(BuildContext context, DocumentType type) =>
    tr(context, switch (type) {
      DocumentType.aadhaar => 'aadhaar',
      DocumentType.bankPassbook => 'bankPassbook',
      DocumentType.khatauni => 'khatauni',
    });
