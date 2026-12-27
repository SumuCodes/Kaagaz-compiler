import '../models/beneficiary_case.dart';
import 'mismatch_detector.dart';

class MismatchReviewService {
  const MismatchReviewService();

  Map<String, MismatchReview> reconcile(
    Map<String, MismatchReview> existing,
    List<FieldComparison> comparisons,
  ) {
    final currentKeys = comparisons
        .where((item) => item.needsAttention)
        .map((item) => item.reviewKey)
        .toSet();
    final reviews = <String, MismatchReview>{
      for (final entry in existing.entries)
        entry.key: currentKeys.contains(entry.key)
            ? entry.value
            : entry.value.copyWith(isStale: true),
    };
    for (final comparison in comparisons.where((item) => item.needsAttention)) {
      final old = existing[comparison.reviewKey];
      reviews[comparison.reviewKey] = old == null
          ? const MismatchReview()
          : old.isStale
          ? MismatchReview(
              historicalDecision: old.decision,
              historicalNote: old.note,
            )
          : old;
    }
    return reviews;
  }

  Set<String> needsVerificationKeys(Map<String, MismatchReview> reviews) =>
      reviews.entries
          .where(
            (entry) =>
                (entry.value.decision == MismatchDecision.unresolved ||
                    entry.value.decision ==
                        MismatchDecision.needsVerification) &&
                !entry.value.isStale,
          )
          .map((entry) => entry.key)
          .toSet();
}
