enum RuleVerificationStatus {
  verified,
  illustrativeDemo,
  syntheticFixture,
  manualReview,
  unverified,
}

enum RuleSourceFreshness {
  verified,
  illustrative,
  unverified,
  missingSource,
  verificationOutdated,
}

class RuleFreshnessPolicy {
  const RuleFreshnessPolicy({
    this.maximumVerificationAge = const Duration(days: 365),
    this.referenceTime,
  });

  final Duration maximumVerificationAge;
  final DateTime? referenceTime;

  RuleSourceFreshness evaluate({
    required String verificationStatus,
    required String sourceName,
    required String sourceUrl,
    required String? lastVerified,
    String ruleVersion = '',
    String sourceDisclaimer = '',
  }) {
    final status =
        RuleVerificationStatusJson.tryParse(verificationStatus) ??
        RuleVerificationStatus.unverified;
    if (status == RuleVerificationStatus.verified) {
      if (sourceName.trim().isEmpty ||
          sourceUrl.trim().isEmpty ||
          Uri.tryParse(sourceUrl)?.scheme != 'https' ||
          Uri.tryParse(sourceUrl)?.host.isNotEmpty != true ||
          ruleVersion.trim().isEmpty ||
          sourceDisclaimer.trim().isEmpty ||
          lastVerified == null ||
          lastVerified.trim().isEmpty) {
        return RuleSourceFreshness.missingSource;
      }
      final verifiedOn = DateTime.tryParse(lastVerified);
      if (verifiedOn == null) return RuleSourceFreshness.unverified;
      final now = referenceTime ?? DateTime.now();
      if (verifiedOn.isAfter(now)) return RuleSourceFreshness.unverified;
      return now.difference(verifiedOn) > maximumVerificationAge
          ? RuleSourceFreshness.verificationOutdated
          : RuleSourceFreshness.verified;
    }
    if (status == RuleVerificationStatus.illustrativeDemo ||
        status == RuleVerificationStatus.syntheticFixture ||
        status == RuleVerificationStatus.manualReview) {
      return RuleSourceFreshness.illustrative;
    }
    return RuleSourceFreshness.unverified;
  }
}

extension RuleVerificationStatusJson on RuleVerificationStatus {
  static RuleVerificationStatus? tryParse(String value) {
    return switch (value.trim()) {
      'verified' => RuleVerificationStatus.verified,
      'illustrative_demo' => RuleVerificationStatus.illustrativeDemo,
      'synthetic_fixture' => RuleVerificationStatus.syntheticFixture,
      'manual_review' => RuleVerificationStatus.manualReview,
      'unverified' => RuleVerificationStatus.unverified,
      _ => null,
    };
  }

  static RuleVerificationStatus fromJson(String value) =>
      tryParse(value) ?? RuleVerificationStatus.unverified;
}
