import '../models/beneficiary_case.dart';
import '../models/government_procedure.dart';

enum CorrectionRouteScope { central, state, scheme }

enum CorrectionRouteKind {
  information,
  correctionService,
  applicationService,
  statusTracking,
  grievanceService,
  authorityContact,
}

enum RouteSourceFreshness {
  verified,
  missingVerification,
  verificationOutdated,
  unverified,
}

class RouteFreshnessPolicy {
  const RouteFreshnessPolicy({
    this.maximumVerificationAge = const Duration(days: 365),
    this.referenceTime,
  });

  final Duration maximumVerificationAge;
  final DateTime? referenceTime;

  RouteSourceFreshness evaluate(CorrectionRoute route) {
    if (!route.hasVerifiedDestination ||
        route.sourceUrl.trim().isEmpty ||
        route.destinationUrl == null ||
        route.destinationUrl!.trim().isEmpty) {
      return RouteSourceFreshness.unverified;
    }
    final verifiedOn = route.verifiedOn;
    if (verifiedOn == null) return RouteSourceFreshness.missingVerification;
    final now = referenceTime ?? DateTime.now();
    if (verifiedOn.isAfter(now)) return RouteSourceFreshness.unverified;
    return now.difference(verifiedOn) > maximumVerificationAge
        ? RouteSourceFreshness.verificationOutdated
        : RouteSourceFreshness.verified;
  }
}

/// A source-checked destination or manual route. A route describes where to
/// verify a record; it never decides which compared value is correct.
class CorrectionRoute {
  const CorrectionRoute({
    required this.id,
    required this.field,
    required this.category,
    required this.fixChannel,
    required this.fixChannelHi,
    required this.instructions,
    required this.instructionsHi,
    required this.offlineFallback,
    required this.offlineFallbackHi,
    required this.sourceUrl,
    this.verifiedOn,
    required this.scope,
    required this.disclaimer,
    required this.disclaimerHi,
    this.destinationUrl,
    this.kind = CorrectionRouteKind.information,
    this.schemeId,
    this.stateId,
    this.sourceName = '',
    this.sourceTitle = '',
    this.steps = const [],
  });

  final String id;
  final String field;
  final String category;
  final String fixChannel;
  final String fixChannelHi;
  final String instructions;
  final String instructionsHi;
  final String offlineFallback;
  final String offlineFallbackHi;
  final String? destinationUrl;
  final String sourceUrl;
  final DateTime? verifiedOn;
  final CorrectionRouteScope scope;
  final String disclaimer;
  final String disclaimerHi;
  final CorrectionRouteKind kind;
  final String? schemeId;
  final String? stateId;
  final String sourceName;
  final String sourceTitle;
  final List<ProcedureStep> steps;

  bool get hasVerifiedDestination =>
      Uri.tryParse(destinationUrl ?? '')?.hasAbsolutePath == true &&
      Uri.tryParse(destinationUrl ?? '')?.scheme == 'https' &&
      sourceUrl.startsWith('https://');
}

class CorrectionRouteRegistry {
  const CorrectionRouteRegistry({this.routes});

  /// Optional route fixtures for callers that need an isolated registry.
  /// When omitted, [forComparison] uses the built-in route catalog.
  final List<CorrectionRoute>? routes;

  static final _verifiedOn = DateTime(2026, 12, 30);
  static const _uidaiOnlineSource =
      'https://www.uidai.gov.in/en/aadhaar-online-services';
  static const _pmKisanSource = 'https://pmkisan.gov.in/';
  static final _aadhaarAddress = CorrectionRoute(
    id: 'aadhaar_address_online',
    field: 'address',
    category: 'identity',
    fixChannel: 'myAadhaar online address update',
    fixChannelHi: 'myAadhaar पर ऑनलाइन पता अपडेट',
    destinationUrl: 'https://myaadhaar.uidai.gov.in/',
    instructions: 'If Aadhaar itself is confirmed to need an address update, check myAadhaar requirements. Online access requires the Aadhaar-registered mobile and valid supporting proof.',
    instructionsHi: 'यदि पुष्टि हो कि आधार में ही पता बदलना है, तो myAadhaar की मौजूदा आवश्यकताएँ देखें। ऑनलाइन सेवा के लिए आधार से जुड़ा मोबाइल और UIDAI द्वारा मान्य पता प्रमाण चाहिए।',
    offlineFallback: 'If online service is unavailable or unsuitable, ask UIDAI about an Aadhaar Enrolment Centre and required proof.',
    offlineFallbackHi: 'ऑनलाइन सेवा उपलब्ध या उपयुक्त न हो, तो आधार नामांकन केंद्र और आवश्यक प्रमाण के बारे में UIDAI से पूछें।',
    sourceUrl: _uidaiOnlineSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.central,
    disclaimer: 'This is an informational route. It does not establish that Aadhaar is the incorrect record or guarantee an update.',
    disclaimerHi: 'यह केवल जानकारी है। इससे यह तय नहीं होता कि आधार में गलती है और न ही अपडेट की गारंटी मिलती है।',
    kind: CorrectionRouteKind.correctionService,
    sourceName: 'UIDAI',
    sourceTitle: 'Aadhaar Online Services',
    steps: [
      ProcedureStep(
        title: 'Confirm which record needs a change',
        titleHi: 'पुष्टि करें कि किस रिकॉर्ड में बदलाव चाहिए',
        description:
            'Compare the original records first. This app cannot determine which record is correct.',
        descriptionHi:
            'पहले मूल रिकॉर्ड की तुलना करें। यह ऐप तय नहीं करता कि कौन-सा रिकॉर्ड सही है।',
      ),
      ProcedureStep(
        title: 'Check the current online service',
        titleHi: 'मौजूदा ऑनलाइन सेवा जाँचें',
        description:
            'UIDAI lists online address and document update services. Online services require the mobile number registered with Aadhaar.',
        descriptionHi:
            'UIDAI ऑनलाइन पता और दस्तावेज़ अपडेट सेवाएँ सूचीबद्ध करता है। ऑनलाइन सेवा के लिए आधार से जुड़ा मोबाइल नंबर चाहिए।',
      ),
      ProcedureStep(
        title: 'Review proof requirements before uploading',
        titleHi: 'अपलोड से पहले प्रमाण की आवश्यकताएँ जाँचें',
        description:
            'Use a currently accepted proof of address. UIDAI says the proof should be in the Aadhaar holder’s name, match the entered address, and be a clear colour scan of the original.',
        descriptionHi:
            'वर्तमान में मान्य पता प्रमाण ही उपयोग करें। UIDAI के अनुसार प्रमाण आधार धारक के नाम पर हो, दर्ज पते से मेल खाए और मूल दस्तावेज़ का स्पष्ट रंगीन स्कैन हो।',
      ),
      ProcedureStep(
        title: 'Submit on myAadhaar and keep the acknowledgement',
        titleHi: 'myAadhaar पर भेजें और पावती सुरक्षित रखें',
        description:
            'Continue only on the official portal. UIDAI says a submitted online address request receives an SRN and invoice for tracking. Do not enter that reference or identity secrets in Kaagaz.',
        descriptionHi:
            'केवल आधिकारिक पोर्टल पर आगे बढ़ें। UIDAI के अनुसार ऑनलाइन पता अनुरोध के बाद ट्रैकिंग के लिए SRN और इनवॉइस मिलता है। यह संदर्भ या पहचान संबंधी गोपनीय जानकारी Kaagaz में न भरें।',
        expectedEvidence: 'SRN or invoice, kept by you outside Kaagaz',
        expectedEvidenceHi: 'SRN या इनवॉइस — Kaagaz के बाहर अपने पास सुरक्षित रखें',
      ),
    ],
  );

  static final _aadhaarCentre = CorrectionRoute(
    id: 'aadhaar_demographic_centre',
    field: 'name',
    category: 'identity',
    fixChannel: 'Aadhaar Enrolment/Update Centre',
    fixChannelHi: 'आधार नामांकन/अपडेट केंद्र',
    destinationUrl: 'https://bhuvan.nrsc.gov.in/aadhaar/',
    instructions: 'If Aadhaar itself is confirmed to need a name, date-of-birth or gender update, UIDAI directs residents to an Aadhaar Enrolment Centre. Check the accepted proof and service availability first.',
    instructionsHi: 'यदि पुष्टि हो कि आधार में ही नाम, जन्मतिथि या लिंग बदलना है, तो UIDAI आधार नामांकन केंद्र जाने को कहता है। पहले मान्य प्रमाण और सेवा उपलब्धता जाँचें।',
    offlineFallback: 'Use the official UIDAI centre locator or contact UIDAI for an appropriate centre. A visit does not guarantee approval.',
    offlineFallbackHi: 'आधिकारिक UIDAI केंद्र खोजक देखें या उपयुक्त केंद्र के लिए UIDAI से संपर्क करें। जाने से मंज़ूरी की गारंटी नहीं है।',
    sourceUrl: _uidaiOnlineSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.central,
    disclaimer: 'This route applies only if Aadhaar is the record that needs review; it does not make Aadhaar authoritative for the other record.',
    disclaimerHi: 'यह मार्ग तभी लागू है जब आधार रिकॉर्ड की समीक्षा आवश्यक हो; इससे दूसरे रिकॉर्ड के लिए आधार को सही नहीं माना जाता।',
    kind: CorrectionRouteKind.authorityContact,
    sourceName: 'UIDAI',
    sourceTitle: 'Aadhaar Enrolment Centre locator',
    steps: [
      ProcedureStep(
        title: 'Confirm Aadhaar is the record to review',
        titleHi: 'पुष्टि करें कि आधार रिकॉर्ड की समीक्षा चाहिए',
        description:
            'A difference between records is not proof that Aadhaar is wrong. Decide which issuer should be contacted before requesting a change.',
        descriptionHi:
            'रिकॉर्डों में अंतर इस बात का प्रमाण नहीं कि आधार गलत है। बदलाव माँगने से पहले तय करें कि किस जारीकर्ता से संपर्क करना है।',
      ),
      ProcedureStep(
        title: 'Find an enrolment centre using UIDAI’s linked locator',
        titleHi: 'UIDAI के लिंक किए केंद्र खोजक से केंद्र देखें',
        description:
            'UIDAI directs residents to its enrolment-centre locator for demographic updates that need a centre visit.',
        descriptionHi:
            'UIDAI उन जनसांख्यिकीय अपडेट के लिए नामांकन केंद्र खोजक बताता है जिनमें केंद्र जाना आवश्यक है।',
      ),
      ProcedureStep(
        title: 'Check service details with the centre',
        titleHi: 'केंद्र से सेवा का विवरण जाँचें',
        description:
            'Before travelling, confirm the required proof, available service, appointment and any applicable fee through current UIDAI information or the centre.',
        descriptionHi:
            'जाने से पहले वर्तमान UIDAI जानकारी या केंद्र से आवश्यक प्रमाण, उपलब्ध सेवा, अपॉइंटमेंट और लागू शुल्क की पुष्टि करें।',
      ),
      ProcedureStep(
        title: 'Keep any acknowledgement and record your own follow-up',
        titleHi: 'पावती सुरक्षित रखें और अपनी अगली कार्रवाई दर्ज करें',
        description:
            'A visit does not guarantee approval. Return to Kaagaz and record only the outcome you personally received.',
        descriptionHi:
            'केंद्र जाने से मंज़ूरी की गारंटी नहीं मिलती। Kaagaz पर लौटकर केवल वही परिणाम दर्ज करें जो आपको स्वयं मिला।',
      ),
    ],
  );

  static final _pmKisan = CorrectionRoute(
    id: 'pm_kisan_portal_reference',
    field: '*',
    category: 'scheme',
    fixChannel: 'PM-Kisan portal / Farmers Corner',
    fixChannelHi: 'PM-Kisan पोर्टल / Farmers Corner',
    destinationUrl: 'https://pmkisan.gov.in/',
    instructions: 'Use only the options currently shown on the official PM-Kisan portal. Availability depends on the record and case; the portal is not a universal field-correction form.',
    instructionsHi: 'केवल आधिकारिक PM-Kisan पोर्टल पर वर्तमान में दिखने वाले विकल्पों का उपयोग करें। उपलब्धता रिकॉर्ड और मामले पर निर्भर है; पोर्टल हर फ़ील्ड के लिए एक समान सुधार फ़ॉर्म नहीं है।',
    offlineFallback: 'If the portal does not provide a suitable option, ask the scheme helpdesk or the relevant state scheme contact.',
    offlineFallbackHi: 'पोर्टल पर उपयुक्त विकल्प न हो, तो योजना हेल्पडेस्क या संबंधित राज्य योजना संपर्क से पूछें।',
    sourceUrl: _pmKisanSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.scheme,
    disclaimer: 'This is a scheme reference, not a promise that a beneficiary can edit this field online.',
    disclaimerHi: 'यह योजना संदर्भ है; इससे यह वादा नहीं होता कि लाभार्थी यह फ़ील्ड ऑनलाइन बदल सकता है।',
    kind: CorrectionRouteKind.information,
    schemeId: 'PM-Kisan',
    sourceName: 'PM-Kisan',
    sourceTitle: 'PM-Kisan portal information',
    steps: [
      ProcedureStep(
        title: 'Check the official portal for current case information',
        titleHi: 'मामले की मौजूदा जानकारी आधिकारिक पोर्टल पर जाँचें',
        description:
            'Use the PM-Kisan portal to review the current beneficiary/status information and the options available for your record.',
        descriptionHi:
            'PM-Kisan पोर्टल पर अपने रिकॉर्ड के लिए मौजूदा लाभार्थी/स्थिति जानकारी और उपलब्ध विकल्प देखें।',
      ),
      ProcedureStep(
        title: 'Review current official instructions before applying',
        titleHi: 'आवेदन से पहले मौजूदा आधिकारिक निर्देश पढ़ें',
        description:
            'Do not assume that a document difference is the reason for a benefit issue. Confirm any applicable requirement with the scheme authority.',
        descriptionHi:
            'यह न मानें कि दस्तावेज़ों का अंतर लाभ संबंधी समस्या का कारण है। लागू आवश्यकता की योजना प्राधिकरण से पुष्टि करें।',
      ),
      ProcedureStep(
        title: 'For registered farmers, check eKYC status',
        titleHi: 'पंजीकृत किसानों के लिए eKYC स्थिति जाँचें',
        description:
            'The official portal currently states that eKYC is mandatory for registered farmers. Follow only the current instructions on the portal or an authorized channel.',
        descriptionHi:
            'आधिकारिक पोर्टल वर्तमान में पंजीकृत किसानों के लिए eKYC अनिवार्य बताता है। केवल पोर्टल या अधिकृत माध्यम के मौजूदा निर्देशों का पालन करें।',
      ),
      ProcedureStep(
        title: 'Keep any acknowledgement and record your own follow-up',
        titleHi: 'पावती सुरक्षित रखें और अपनी अगली कार्रवाई दर्ज करें',
        description:
            'If you submit a request, keep the acknowledgement outside Kaagaz. This app does not submit forms or retrieve application status.',
        descriptionHi:
            'यदि अनुरोध भेजें, तो पावती Kaagaz के बाहर सुरक्षित रखें। यह ऐप फ़ॉर्म जमा नहीं करता और आवेदन की स्थिति प्राप्त नहीं करता।',
        expectedEvidence: 'Acknowledgement or reference, if the portal provides one',
        expectedEvidenceHi: 'यदि पोर्टल दे, तो पावती या संदर्भ संख्या',
      ),
    ],
  );

  static final _bank = CorrectionRoute(
    id: 'bank_record_manual_verification',
    field: '*',
    category: 'payment',
    fixChannel: 'Bank record verification; PM-Kisan status reference',
    fixChannelHi: 'बैंक रिकॉर्ड जाँच; PM-Kisan स्थिति संदर्भ',
    destinationUrl: 'https://www.pmkisan.gov.in/beneficiarystatus_new.aspx',
    instructions: 'Verify bank-record details directly with the bank that maintains the account. PM-Kisan Know Your Status can be used as a scheme-level payment reference; it does not correct bank records or bank seeding.',
    instructionsHi: 'खाते का विवरण सीधे संबंधित बैंक से जाँचें। PM-Kisan की लाभार्थी स्थिति योजना-स्तर पर भुगतान संदर्भ दे सकती है; यह बैंक रिकॉर्ड या बैंक सीडिंग में सुधार नहीं करती।',
    offlineFallback: 'Contact the bank using contact details from its passbook or official materials. For scheme status questions, use PM-Kisan’s official helpdesk.',
    offlineFallbackHi: 'पासबुक या बैंक की आधिकारिक सामग्री में दिए संपर्क से बैंक से बात करें। योजना स्थिति के प्रश्नों के लिए PM-Kisan के आधिकारिक हेल्पडेस्क का उपयोग करें।',
    sourceUrl: _pmKisanSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.scheme,
    disclaimer: 'No universal PFMS or bank-seeding correction destination is provided here.',
    disclaimerHi: 'यहाँ PFMS या बैंक सीडिंग सुधार के लिए कोई सार्वभौमिक गंतव्य नहीं दिया गया है।',
    kind: CorrectionRouteKind.statusTracking,
    schemeId: 'PM-Kisan',
    sourceName: 'PM-Kisan',
    sourceTitle: 'Beneficiary status reference',
    steps: [
      ProcedureStep(
        title: 'Verify account details directly with the bank',
        titleHi: 'खाते का विवरण सीधे बैंक से जाँचें',
        description:
            'Use the bank’s own records and contact channels. Do not change bank information based only on a document comparison.',
        descriptionHi:
            'बैंक के अपने रिकॉर्ड और संपर्क माध्यम का उपयोग करें। केवल दस्तावेज़ तुलना के आधार पर बैंक जानकारी न बदलें।',
      ),
      ProcedureStep(
        title: 'Use PM-Kisan status only as a scheme-level reference',
        titleHi: 'PM-Kisan स्थिति को केवल योजना संदर्भ मानें',
        description:
            'The official status page may show scheme payment information; it does not correct a bank record or confirm bank seeding.',
        descriptionHi:
            'आधिकारिक स्थिति पृष्ठ योजना भुगतान की जानकारी दिखा सकता है; यह बैंक रिकॉर्ड में सुधार या बैंक सीडिंग की पुष्टि नहीं करता।',
      ),
    ],
  );

  List<CorrectionRoute> forComparison({
    required String field,
    required Iterable<DocumentType> documents,
    String? stateId,
    String? scheme,
  }) => allForComparison(
    field: field,
    documents: documents,
    stateId: stateId,
    scheme: scheme,
  ).where((route) => const RouteFreshnessPolicy().evaluate(route) ==
      RouteSourceFreshness.verified).toList(growable: false);

  List<CorrectionRoute> allForComparison({
    required String field,
    required Iterable<DocumentType> documents,
    String? stateId,
    String? scheme,
  }) {
    final configuredRoutes = this.routes;
    if (configuredRoutes != null) {
      return configuredRoutes
          .where(
            (route) =>
                (route.field == '*' || route.field == field) &&
                _contextMatches(
                  route,
                  stateId: stateId,
                  scheme: scheme,
                ),
          )
          .toList(growable: false);
    }

    final compared = documents.toSet();
    final routes = <CorrectionRoute>[];
    if (compared.contains(DocumentType.aadhaar)) {
      if (field == 'address') routes.add(_aadhaarAddress);
      if (field == 'name') routes.add(_aadhaarCentre);
    }
    if (compared.contains(DocumentType.bankPassbook)) routes.add(_bank);
    if (field == 'name' || field == 'fatherName' || field == 'address') {
      routes.add(_pmKisan);
    }
    return routes
        .where((route) => _contextMatches(route, stateId: stateId, scheme: scheme))
        .toList();
  }

  bool _contextMatches(
    CorrectionRoute route, {
    required String? stateId,
    required String? scheme,
  }) {
    if (route.scope == CorrectionRouteScope.state && route.stateId == null) {
      return false;
    }
    if (route.scope == CorrectionRouteScope.scheme && route.schemeId == null) {
      return false;
    }
    if (route.schemeId != null &&
        scheme != null &&
        route.schemeId!.trim().toLowerCase() != scheme.trim().toLowerCase()) {
      return false;
    }
    if (route.stateId != null) {
      if (stateId == null ||
          route.stateId!.trim().toUpperCase() != stateId.trim().toUpperCase()) {
        return false;
      }
    }
    return true;
  }
}
