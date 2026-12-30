import '../models/beneficiary_case.dart';
import '../models/government_procedure.dart';
import 'correction_routes.dart';
import 'mismatch_detector.dart';

class GovernmentProcedureEngine {
  const GovernmentProcedureEngine({
    this.routeRegistry = const CorrectionRouteRegistry(),
    this.freshnessPolicy = const RouteFreshnessPolicy(),
  });

  final CorrectionRouteRegistry routeRegistry;
  final RouteFreshnessPolicy freshnessPolicy;

  List<GovernmentProcedure> proceduresForComparison(
    FieldComparison comparison,
  ) {
    final routes = routeRegistry.allForComparison(
      field: comparison.field,
      documents: [comparison.leftDocument, comparison.rightDocument],
      stateId: comparison.stateId,
      scheme: comparison.scheme ?? '',
    );
    return routes.map(_fromRoute).toList(growable: false);
  }

  GovernmentProcedure? applicationGuideForScheme(String? scheme) {
    if (scheme == null || scheme.trim().isEmpty) return null;
    if (scheme.trim().toLowerCase() != 'pm-kisan') {
      return GovernmentProcedure(
        id: 'general-application-guide',
        title: 'Preparing an application',
        titleHi: 'आवेदन की तैयारी',
        description:
            'General preparation guidance for $scheme. Use the Schemes directory to find its official portal. This is not a scheme-specific checklist.',
        descriptionHi:
            '$scheme के लिए सामान्य तैयारी मार्गदर्शन। आधिकारिक पोर्टल खोजने के लिए योजना निर्देशिका देखें। यह योजना-विशिष्ट चेकलिस्ट नहीं है।',
        problemCategory: 'application_preparation',
        documentTypes: const [],
        authority: 'The relevant scheme authority',
        serviceName: 'Official scheme portal',
        sourceVerification: ProcedureVerificationStatus.illustrative,
        channel: ProcedureChannel.both,
        steps: const [
          ProcedureStep(
            title: 'Find the official scheme portal',
            titleHi: 'आधिकारिक योजना पोर्टल खोजें',
            description:
                'Use the Schemes directory and check that the portal belongs to the responsible government authority.',
            descriptionHi:
                'योजना निर्देशिका का उपयोग करें और पुष्टि करें कि पोर्टल संबंधित सरकारी प्राधिकरण का है।',
          ),
          ProcedureStep(
            title: 'Confirm current eligibility and documents',
            titleHi: 'मौजूदा पात्रता और दस्तावेज़ की पुष्टि करें',
            description:
                'Review the latest official scheme notice, application dates and document checklist. Kaagaz does not decide eligibility.',
            descriptionHi:
                'नवीनतम आधिकारिक योजना सूचना, आवेदन तिथियाँ और दस्तावेज़ सूची देखें। Kaagaz पात्रता तय नहीं करता।',
          ),
          ProcedureStep(
            title: 'Apply on the official portal or service channel',
            titleHi: 'आधिकारिक पोर्टल या सेवा माध्यम से आवेदन करें',
            description:
                'Complete and submit the application yourself outside Kaagaz. Never share passwords, OTPs, PINs or authentication secrets here.',
            descriptionHi:
                'आवेदन Kaagaz के बाहर स्वयं पूरा कर जमा करें। पासवर्ड, OTP, PIN या प्रमाणीकरण गोपनीय जानकारी यहाँ साझा न करें।',
          ),
          ProcedureStep(
            title: 'Keep the acknowledgement and record your next step',
            titleHi: 'पावती सुरक्षित रखें और अगला कदम दर्ज करें',
            description:
                'Save any acknowledgement privately, return to Kaagaz and record progress in the case. Live status is not retrieved.',
            descriptionHi:
                'पावती सुरक्षित रखें, Kaagaz पर लौटें और मामले में प्रगति दर्ज करें। लाइव स्थिति प्राप्त नहीं होती।',
          ),
        ],
        warnings: const [
          'Use current official instructions; this generic guide does not establish scheme requirements.',
        ],
        warningsHi: const [
          'मौजूदा आधिकारिक निर्देश देखें; यह सामान्य मार्गदर्शन योजना की आवश्यकताएँ तय नहीं करता।',
        ],
        offlineAlternative:
            'If no online application route is listed, ask the scheme authority or an authorized local service centre.',
        offlineAlternativeHi:
            'ऑनलाइन आवेदन माध्यम न हो, तो योजना प्राधिकरण या अधिकृत स्थानीय सेवा केंद्र से पूछें।',
      );
    }
    final routes = routeRegistry.allForComparison(
      field: 'address',
      documents: const [],
      scheme: scheme,
    );
    final route = routes.where((value) => value.id == 'pm_kisan_portal_reference');
    if (route.isEmpty) return null;
    final source = _fromRoute(route.first);
    final sourceLink = source.link;
    final statusRoute = routeRegistry
        .allForComparison(
          field: 'name',
          documents: const [DocumentType.bankPassbook],
          scheme: scheme,
        )
        .where((value) => value.id == 'bank_record_manual_verification');
    final statusLink = statusRoute.isEmpty
        ? null
        : _fromRoute(statusRoute.first).link;
    final applicationLink = sourceLink == null
        ? null
        : OfficialServiceLink(
            name: sourceLink.name,
            type: OfficialLinkType.applicationService,
            destination: sourceLink.destination,
            sourceUrl: sourceLink.sourceUrl,
            verificationStatus: sourceLink.verificationStatus,
            sourceName: sourceLink.sourceName,
            sourceTitle: sourceLink.sourceTitle,
            lastVerified: sourceLink.lastVerified,
          );
    return GovernmentProcedure(
      id: 'pm-kisan-application-guide',
      title: 'PM-Kisan application preparation',
      titleHi: 'PM-Kisan आवेदन की तैयारी',
      description:
          'Use this guide to prepare questions and review official information. Kaagaz does not decide eligibility, submit an application, or retrieve live status.',
      descriptionHi:
          'इस मार्गदर्शन से प्रश्न तैयार करें और आधिकारिक जानकारी देखें। Kaagaz पात्रता तय नहीं करता, आवेदन जमा नहीं करता और लाइव स्थिति प्राप्त नहीं करता।',
      problemCategory: 'application_preparation',
      documentTypes: const [],
      authority: 'Department of Agriculture and Farmers Welfare',
      serviceName: 'PM-Kisan official portal',
      sourceUrl: source.sourceUrl,
      sourceTitle: source.sourceTitle,
      sourceName: source.sourceName,
      lastVerified: source.lastVerified,
      sourceVerification: source.sourceVerification,
      channel: ProcedureChannel.both,
      steps: const [
        ProcedureStep(
          title: 'Review your current beneficiary/status information',
          titleHi: 'अपनी मौजूदा लाभार्थी/स्थिति जानकारी देखें',
          description:
              'Use the official portal and check the options currently available for your record. A portal result is not imported into this app.',
          descriptionHi:
              'आधिकारिक पोर्टल पर अपने रिकॉर्ड के लिए अभी उपलब्ध विकल्प देखें। पोर्टल का परिणाम इस ऐप में आयात नहीं होता।',
        ),
        ProcedureStep(
          title: 'Check current scheme instructions before applying',
          titleHi: 'आवेदन से पहले योजना के मौजूदा निर्देश जाँचें',
          description:
              'Confirm current requirements, exclusions, and the correct route with the scheme authority. The documents saved in Kaagaz are not an official required-document list.',
          descriptionHi:
              'मौजूदा आवश्यकताओं, अपवर्जनों और सही प्रक्रिया की योजना प्राधिकरण से पुष्टि करें। Kaagaz में सहेजे दस्तावेज़ आधिकारिक आवश्यक दस्तावेज़ों की सूची नहीं हैं।',
        ),
        ProcedureStep(
          title: 'If registered, check eKYC status on an authorized channel',
          titleHi: 'पंजीकृत होने पर अधिकृत माध्यम से eKYC स्थिति जाँचें',
          description:
              'The official portal currently states that eKYC is mandatory for registered farmers. Follow only the latest instructions shown by PM-Kisan or an authorized channel.',
          descriptionHi:
              'आधिकारिक पोर्टल वर्तमान में पंजीकृत किसानों के लिए eKYC अनिवार्य बताता है। केवल PM-Kisan या अधिकृत माध्यम के नवीनतम निर्देशों का पालन करें।',
        ),
        ProcedureStep(
          title: 'Keep any acknowledgement and track progress yourself',
          titleHi: 'पावती सुरक्षित रखें और प्रगति स्वयं दर्ज करें',
          description:
              'Keep references outside Kaagaz. After returning from the portal, record only the action you personally completed; the app does not verify it with the government.',
          descriptionHi:
              'संदर्भ Kaagaz के बाहर सुरक्षित रखें। पोर्टल से लौटने पर केवल वही कार्रवाई दर्ज करें जो आपने स्वयं की; ऐप सरकार से इसकी पुष्टि नहीं करता।',
          expectedEvidence: 'Portal acknowledgement, if one is provided',
          expectedEvidenceHi: 'यदि पोर्टल दे तो उसकी पावती',
        ),
      ],
      warnings: const [
        'No scheme-specific required-document checklist is configured.',
      ],
      warningsHi: const [
        'योजना के आवश्यक दस्तावेज़ों की सत्यापित सूची उपलब्ध नहीं है।',
      ],
      offlineAlternative:
          'Use contact information published on the official portal if online guidance is unclear.',
      offlineAlternativeHi:
          'ऑनलाइन जानकारी स्पष्ट न हो तो आधिकारिक पोर्टल पर प्रकाशित संपर्क जानकारी का उपयोग करें।',
      link: applicationLink,
      additionalLinks: [
        if (statusLink != null)
          OfficialServiceLink(
            name: 'PM-Kisan Know Your Status',
            type: OfficialLinkType.statusTracking,
            destination: statusLink.destination,
            sourceUrl: statusLink.sourceUrl,
            verificationStatus: statusLink.verificationStatus,
            sourceName: statusLink.sourceName,
            sourceTitle: statusLink.sourceTitle,
            lastVerified: statusLink.lastVerified,
          ),
      ],
    );
  }

  GovernmentProcedure _fromRoute(CorrectionRoute route) {
    final freshness = freshnessPolicy.evaluate(route);
    final destination = Uri.tryParse(route.destinationUrl ?? '');
    final source = Uri.tryParse(route.sourceUrl);
    final domainsVerified =
        destination != null &&
        OfficialServiceLink(
          name: route.fixChannel,
          type: OfficialLinkType.information,
          destination: destination,
          sourceUrl: source,
          verificationStatus: ProcedureVerificationStatus.verified,
        ).canOpen;
    final verification = switch (freshness) {
      RouteSourceFreshness.verified when domainsVerified =>
        ProcedureVerificationStatus.verified,
      RouteSourceFreshness.verified => ProcedureVerificationStatus.unverified,
      RouteSourceFreshness.verificationOutdated =>
        ProcedureVerificationStatus.outdated,
      RouteSourceFreshness.unverified ||
      RouteSourceFreshness.missingVerification =>
        ProcedureVerificationStatus.unverified,
    };
    final kind = switch (route.kind) {
      CorrectionRouteKind.information => OfficialLinkType.information,
      CorrectionRouteKind.correctionService =>
        OfficialLinkType.correctionService,
      CorrectionRouteKind.applicationService =>
        OfficialLinkType.applicationService,
      CorrectionRouteKind.statusTracking => OfficialLinkType.statusTracking,
      CorrectionRouteKind.grievanceService => OfficialLinkType.grievanceService,
      CorrectionRouteKind.authorityContact => OfficialLinkType.authorityContact,
    };
    final link = destination == null || destination.host.isEmpty
        ? null
        : OfficialServiceLink(
            name: route.fixChannel,
            type: kind,
            destination: destination,
            sourceUrl: source,
            verificationStatus: verification,
            sourceName: route.sourceName,
            sourceTitle: route.sourceTitle,
            lastVerified: route.verifiedOn,
          );
    return GovernmentProcedure(
      id: route.id,
      title: route.fixChannel,
      titleHi: route.fixChannelHi,
      description: route.instructions,
      descriptionHi: route.instructionsHi,
      stateId: route.stateId,
      schemeId: route.schemeId,
      problemCategory: route.category,
      documentTypes: const [],
      authority: route.fixChannel,
      serviceName: route.fixChannel,
      sourceUrl: source,
      sourceTitle: route.sourceTitle,
      sourceName: route.sourceName,
      lastVerified: route.verifiedOn,
      sourceVerification: verification,
      channel: route.destinationUrl == null
          ? ProcedureChannel.offline
          : ProcedureChannel.both,
      steps: route.steps.isEmpty
          ? [
              ProcedureStep(
                title: route.fixChannel,
                titleHi: route.fixChannelHi,
                description: route.instructions,
                descriptionHi: route.instructionsHi,
                expectedEvidence: route.offlineFallback,
                expectedEvidenceHi: route.offlineFallbackHi,
              ),
            ]
          : route.steps,
      expectedAcknowledgement:
          'If the authority accepts a request, ask whether an acknowledgement is available.',
      expectedAcknowledgementHi:
          'अनुरोध स्वीकार होने पर कार्यालय से पावती उपलब्ध है या नहीं पूछें।',
      verificationInstructions:
          'Confirm any outcome directly with the authority or the official service.',
      verificationInstructionsHi:
          'किसी भी परिणाम की पुष्टि सीधे संबंधित कार्यालय या आधिकारिक सेवा से करें।',
      offlineAlternative: route.offlineFallback,
      offlineAlternativeHi: route.offlineFallbackHi,
      warnings: [route.disclaimer],
      warningsHi: [route.disclaimerHi],
      link: link,
    );
  }
}
