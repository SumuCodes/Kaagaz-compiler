import '../models/beneficiary_case.dart';

enum CorrectionRouteScope { central, state, scheme }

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
    required this.verifiedOn,
    required this.scope,
    required this.disclaimer,
    required this.disclaimerHi,
    this.destinationUrl,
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
  final DateTime verifiedOn;
  final CorrectionRouteScope scope;
  final String disclaimer;
  final String disclaimerHi;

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

  static final _verifiedOn = DateTime(2026, 12, 27);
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
    instructionsHi: 'यदि पुष्टि हो कि आधार में ही पता बदलना है, तो myAadhaar की आवश्यकताएँ देखें। ऑनलाइन उपयोग के लिए आधार से जुड़ा मोबाइल और मान्य पता प्रमाण चाहिए।',
    offlineFallback: 'If online service is unavailable or unsuitable, ask UIDAI about an Aadhaar Enrolment Centre and required proof.',
    offlineFallbackHi: 'ऑनलाइन सेवा उपलब्ध या उपयुक्त न हो, तो आधार नामांकन केंद्र और आवश्यक प्रमाण के बारे में UIDAI से पूछें।',
    sourceUrl: _uidaiOnlineSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.central,
    disclaimer: 'This is an informational route. It does not establish that Aadhaar is the incorrect record or guarantee an update.',
    disclaimerHi: 'यह केवल जानकारी है। इससे यह तय नहीं होता कि आधार में गलती है और न ही अपडेट की गारंटी मिलती है।',
  );

  static final _aadhaarCentre = CorrectionRoute(
    id: 'aadhaar_demographic_centre',
    field: 'name',
    category: 'identity',
    fixChannel: 'Aadhaar Enrolment/Update Centre',
    fixChannelHi: 'आधार नामांकन/अपडेट केंद्र',
    destinationUrl: 'https://bhuvan-app3.nrsc.gov.in/aadhaar/',
    instructions: 'If Aadhaar itself is confirmed to need a name, date-of-birth or gender update, UIDAI directs residents to an Aadhaar Enrolment Centre. Check the accepted proof and service availability first.',
    instructionsHi: 'यदि पुष्टि हो कि आधार में ही नाम, जन्मतिथि या लिंग बदलना है, तो UIDAI आधार नामांकन केंद्र जाने को कहता है। पहले मान्य प्रमाण और सेवा उपलब्धता जाँचें।',
    offlineFallback: 'Use the official UIDAI centre locator or contact UIDAI for an appropriate centre. A visit does not guarantee approval.',
    offlineFallbackHi: 'आधिकारिक UIDAI केंद्र खोजक देखें या उपयुक्त केंद्र के लिए UIDAI से संपर्क करें। जाने से मंज़ूरी की गारंटी नहीं है।',
    sourceUrl: _uidaiOnlineSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.central,
    disclaimer: 'This route applies only if Aadhaar is the record that needs review; it does not make Aadhaar authoritative for the other record.',
    disclaimerHi: 'यह मार्ग तभी लागू है जब आधार रिकॉर्ड की समीक्षा आवश्यक हो; इससे दूसरे रिकॉर्ड के लिए आधार को सही नहीं माना जाता।',
  );

  static final _pmKisan = CorrectionRoute(
    id: 'pm_kisan_portal_reference',
    field: '*',
    category: 'scheme',
    fixChannel: 'PM-Kisan portal / Farmers Corner',
    fixChannelHi: 'PM-Kisan पोर्टल / Farmers Corner',
    destinationUrl: 'https://pmkisan.gov.in/',
    instructions: 'Farmers Corner lists services such as Edit / Update Self Registration and Update Missing Information. Availability depends on the record and case; this is not a universal field-correction form.',
    instructionsHi: 'Farmers Corner में स्व-पंजीकरण जानकारी बदलने और छूटी जानकारी अपडेट करने जैसी सेवाएँ सूचीबद्ध हैं। उपलब्धता रिकॉर्ड और मामले पर निर्भर है; यह हर फ़ील्ड के लिए एक समान सुधार फ़ॉर्म नहीं है।',
    offlineFallback: 'If the portal does not provide a suitable option, ask the scheme helpdesk or the relevant state scheme contact.',
    offlineFallbackHi: 'पोर्टल पर उपयुक्त विकल्प न हो, तो योजना हेल्पडेस्क या संबंधित राज्य योजना संपर्क से पूछें।',
    sourceUrl: _pmKisanSource,
    verifiedOn: _verifiedOn,
    scope: CorrectionRouteScope.scheme,
    disclaimer: 'This is a scheme reference, not a promise that a beneficiary can edit this field online.',
    disclaimerHi: 'यह योजना संदर्भ है; इससे यह वादा नहीं होता कि लाभार्थी यह फ़ील्ड ऑनलाइन बदल सकता है।',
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
  );

  List<CorrectionRoute> forComparison({
    required String field,
    required Iterable<DocumentType> documents,
  }) {
    final configuredRoutes = this.routes;
    if (configuredRoutes != null) {
      return configuredRoutes
          .where(
            (route) =>
                (route.field == '*' || route.field == field) &&
                route.hasVerifiedDestination,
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
    return routes.where((route) => route.hasVerifiedDestination).toList();
  }
}
