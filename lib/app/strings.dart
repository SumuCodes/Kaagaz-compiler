import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';

String tr(BuildContext context, String key) {
  final strings = AppLocalizations.of(context)!;
  return switch (key) {
    'brand' => strings.brand,
    'tagline' => strings.tagline,
    'welcome' => strings.welcome,
    'dashboard' => strings.dashboard,
    'home' => strings.home,
    'cases' => strings.cases,
    'plans' => strings.plans,
    'settings' => strings.settings,
    'newCase' => strings.newCase,
    'demo' => strings.demo,
    'overview' => strings.overview,
    'documentsReviewed' => strings.documentsReviewed,
    'possibleMismatches' => strings.possibleMismatches,
    'recentCases' => strings.recentCases,
    'progress' => strings.progress,
    'addDocuments' => strings.addDocuments,
    'analyze' => strings.analyze,
    'viewPlan' => strings.viewPlan,
    'beneficiary' => strings.beneficiary,
    'state' => strings.state,
    'district' => strings.district,
    'scheme' => strings.scheme,
    'language' => strings.language,
    'save' => strings.save,
    'cancel' => strings.cancel,
    'edit' => strings.edit,
    'delete' => strings.delete,
    'confirmDelete' => strings.confirmDelete,
    'documents' => strings.documents,
    'aadhaar' => strings.aadhaar,
    'bankPassbook' => strings.bankPassbook,
    'khatauni' => strings.khatauni,
    'name' => strings.name,
    'fatherName' => strings.fatherName,
    'address' => strings.address,
    'attachImage' => strings.attachImage,
    'removeImage' => strings.removeImage,
    'confirmDetails' => strings.confirmDetails,
    'manualEntry' => strings.manualEntry,
    'simulatedOcr' => strings.simulatedOcr,
    'simulatedOcrNote' => strings.simulatedOcrNote,
    'analysis' => strings.analysis,
    'consistent' => strings.consistent,
    'attention' => strings.attention,
    'originalValues' => strings.originalValues,
    'humanReview' => strings.humanReview,
    'potentialImplication' => strings.potentialImplication,
    'possibleMismatch' => strings.possibleMismatch,
    'possibleVariation' => strings.possibleVariation,
    'discrepancy' => strings.discrepancy,
    'exact' => strings.exact,
    'normalized' => strings.normalized,
    'noPlan' => strings.noPlan,
    'illustrative' => strings.illustrative,
    'complete' => strings.complete,
    'completed' => strings.completed,
    'requirements' => strings.requirements,
    'authority' => strings.authority,
    'dependency' => strings.dependency,
    'privacy' => strings.privacy,
    'privacyText' => strings.privacyText,
    'about' => strings.about,
    'aboutText' => strings.aboutText,
    'clearDemo' => strings.clearDemo,
    'clearDemoDone' => strings.clearDemoDone,
    'clearDemoConfirm' => strings.clearDemoConfirm,
    'disclaimer' => strings.disclaimer,
    'onboardingTitle' => strings.onboardingTitle,
    'onboardingText' => strings.onboardingText,
    'continueLabel' => strings.continueLabel,
    'selectLanguage' => strings.selectLanguage,
    'emptyCases' => strings.emptyCases,
    'statusMissing' => strings.statusMissing,
    'analysisDisclaimer' => strings.analysisDisclaimer,
    'editCase' => strings.editCase,
    'required' => strings.required,
    'exactExplanation' => strings.exactExplanation,
    'normalizedExplanation' => strings.normalizedExplanation,
    'variationExplanation' => strings.variationExplanation,
    'discrepancyExplanation' => strings.discrepancyExplanation,
    'completePrerequisite' => strings.completePrerequisite,
    'undoDependent' => strings.undoDependent,
    'selectImageError' => strings.selectImageError,
    'loadError' => strings.loadError,
    'loadRulesError' => strings.loadRulesError,
    'selectState' => strings.selectState,
    'selectDistrict' => strings.selectDistrict,
    'searchStates' => strings.searchStates,
    'searchDistricts' => strings.searchDistricts,
    'search' => strings.search,
    'noSearchResults' => strings.noSearchResults,
    'stateRequired' => strings.stateRequired,
    'districtRequired' => strings.districtRequired,
    'demoDistrict' => strings.demoDistrict,
    'reviewBeforeNextStep' => strings.reviewBeforeNextStep,
    'confirmVariationFirst' => strings.confirmVariationFirst,
    'removeDemoDescription' => strings.removeDemoDescription,
    'chooseGallery' => strings.chooseGallery,
    'takePhoto' => strings.takePhoto,
    'imageOptional' => strings.imageOptional,
    'caseSavedLocally' => strings.caseSavedLocally,
    'documentSafety' => strings.documentSafety,
    'documentEntryHint' => strings.documentEntryHint,
    'analysisNoDetails' => strings.analysisNoDetails,
    'documentAvailable' => strings.documentAvailable,
    'documentUnavailable' => strings.documentUnavailable,
    'documentNotApplicable' => strings.documentNotApplicable,
    'documentStatus' => strings.documentStatus,
    'mismatchReview' => strings.mismatchReview,
    'reviewMismatches' => strings.reviewMismatches,
    'noMismatchesToReview' => strings.noMismatchesToReview,
    'reviewDisclaimer' => strings.reviewDisclaimer,
    'primarySources' => strings.primarySources,
    'authorityCannotChooseRecord' => strings.authorityCannotChooseRecord,
    'variationToConfirm' => strings.variationToConfirm,
    'yourDecision' => strings.yourDecision,
    'acceptVariation' => strings.acceptVariation,
    'needsVerification' => strings.needsVerification,
    'dismiss' => strings.dismiss,
    'reviewNote' => strings.reviewNote,
    'saveNote' => strings.saveNote,
    'aadhaarIssuer' => strings.aadhaarIssuer,
    'bankIssuer' => strings.bankIssuer,
    'landRecordIssuer' => strings.landRecordIssuer,
    'backupRestore' => _backupText(strings.localeName, key),
    'backupDescription' => _backupText(strings.localeName, key),
    'exportBackup' => _backupText(strings.localeName, key),
    'restoreBackup' => _backupText(strings.localeName, key),
    'backupCreated' => _backupText(strings.localeName, key),
    'backupRestored' => _backupText(strings.localeName, key),
    'backupFailed' => _backupText(strings.localeName, key),
    'backupImageMissing' => _backupText(strings.localeName, key),
    'backupTooLarge' => _backupText(strings.localeName, key),
    'invalidBackup' => _backupText(strings.localeName, key),
    'duplicateExistingCaseIds' => _backupText(strings.localeName, key),
    'duplicateBackupCaseIds' => _backupText(strings.localeName, key),
    'restoreFailed' => _backupText(strings.localeName, key),
    'saveFailed' ||
    'deleteFailed' ||
    'deleteCaseDetails' ||
    'discardChanges' ||
    'keepEditing' ||
    'discard' ||
    'caseDeletedFilesRemain' ||
    'caseDeleted' ||
    'analysisStale' ||
    'actionPlanStale' ||
    'historicalDecision' ||
    'unresolved' ||
    'textSimilarity' ||
    'actionField' ||
    'whyItMatters' ||
    'whyValuesDiffer' ||
    'referenceSources' ||
    'referenceCaution' ||
    'manualFallback' ||
    'manualFallbackDetails' ||
    'documentsToReview' ||
    'manualReviewAction' ||
    'suggestedChannel' ||
    'suggestedNotVerified' ||
    'verifiedSourceReference' ||
    'routeInstructions' ||
    'routeOfflineFallback' ||
    'routeVerifiedDate' ||
    'routeOfficialDestination' ||
    'routeSource' ||
    'routeInformational' ||
    'legacyPlanHistory' ||
    'identityReference' ||
    'bankReference' ||
    'pfmsReference' ||
    'landReference' ||
    'notAdded' ||
    'needsReview' ||
    'reviewed' ||
    'documentUnavailable' ||
    'documentNotApplicable' => localizedSafetyText(strings.localeName, key),
    _ => key,
  };
}

String localizedSafetyText(String localeName, String key) {
  final hindi = localeName.startsWith('hi');
  const en = {
    'saveFailed': 'Could not save changes. Your existing data was preserved.',
    'deleteFailed': 'Could not delete this case. Your data was preserved.',
    'deleteCaseDetails': 'This permanently deletes this case, its documents, reviews and action progress.',
    'discardChanges': 'You have unsaved changes. Discard them?',
    'keepEditing': 'Keep editing',
    'discard': 'Discard changes',
    'caseDeletedFilesRemain':
        'Case deleted. Some unused image files could not be removed.',
    'caseDeleted': 'Case deleted.',
    'analysisStale': 'Documents or case details changed. Run a new consistency check before using earlier review results.',
    'actionPlanStale': 'This plan may be out of date. Run a new consistency check to refresh it.',
    'historicalDecision': 'Earlier decision',
    'unresolved': 'Unresolved',
    'textSimilarity': 'text similarity',
    'actionField': 'Compared values',
    'whyItMatters': 'Why it matters',
    'whyValuesDiffer': 'The same field has different recorded values. Confirm whether this affects the case before requesting any change.',
    'referenceSources': 'Relevant references',
    'referenceCaution': 'These references do not prove which record is correct. Verify which record, if any, needs a change.',
    'manualFallback': 'Manual verification',
    'manualFallbackDetails': 'If the relevant source or correction route is unclear, pause and confirm directly with the record issuers. This plan does not verify a government procedure.',
    'documentsToReview': 'Original documents to review',
    'manualReviewAction': 'Review this difference before changing any record',
    'suggestedChannel': 'Suggested channel',
    'suggestedNotVerified':
        'This is a suggested review step, not a verified official procedure.',
    'identityReference': 'Aadhaar / UIDAI scheme identity reference',
    'bankReference': 'Bank records',
    'pfmsReference': 'PFMS payment validation reference',
    'landReference': 'State revenue records',
    'routeInstructions': 'Suggested next step',
    'routeOfflineFallback': 'Offline option',
    'routeVerifiedDate': 'Source checked',
    'routeOfficialDestination': 'Official destination',
    'routeSource': 'Source for this guidance',
    'routeInformational': 'Informational guidance only; this is not a government decision or guarantee.',
    'notAdded': 'Not added',
    'needsReview': 'Needs review',
    'reviewed': 'Reviewed',
    'documentUnavailable': 'Unavailable',
    'documentNotApplicable': 'Not applicable',
  };
  const hi = {
    'saveFailed': 'बदलाव सहेजे नहीं जा सके। आपका मौजूदा डेटा सुरक्षित है।',
    'deleteFailed': 'मामला हटाया नहीं जा सका। आपका डेटा सुरक्षित है।',
    'deleteCaseDetails': 'इससे यह मामला, इसके दस्तावेज़, समीक्षाएँ और कार्य प्रगति स्थायी रूप से हट जाएँगे।',
    'discardChanges':
        'आपके बदलाव अभी सहेजे नहीं गए हैं। क्या उन्हें छोड़ना है?',
    'keepEditing': 'संपादन जारी रखें',
    'discard': 'बदलाव छोड़ें',
    'caseDeletedFilesRemain':
        'मामला हट गया। कुछ अप्रयुक्त तस्वीरें नहीं हटाई जा सकीं।',
    'caseDeleted': 'मामला हटा दिया गया।',
    'analysisStale': 'दस्तावेज़ या मामले का विवरण बदला है। पुराने समीक्षा परिणाम इस्तेमाल करने से पहले फिर से जाँच करें।',
    'historicalDecision': 'पिछला निर्णय',
    'unresolved': 'अनिर्णीत',
    'textSimilarity': 'पाठ समानता',
    'actionField': 'तुलना किए गए मान',
    'whyItMatters': 'यह क्यों महत्वपूर्ण है',
    'whyValuesDiffer': 'एक ही फ़ील्ड के लिए रिकॉर्ड में अलग-अलग मान हैं। कोई बदलाव माँगने से पहले पुष्टि करें कि इसका मामले पर असर है या नहीं।',
    'referenceSources': 'संबंधित संदर्भ',
    'referenceCaution': 'ये संदर्भ यह साबित नहीं करते कि कौन-सा रिकॉर्ड सही है। पुष्टि करें कि किस रिकॉर्ड में बदलाव चाहिए, यदि कोई हो।',
    'manualFallback': 'मैन्युअल पुष्टि',
    'manualFallbackDetails': 'यदि संबंधित स्रोत या सुधार का माध्यम स्पष्ट न हो, तो रुकें और रिकॉर्ड जारी करने वालों से सीधे पुष्टि करें। यह योजना किसी सरकारी प्रक्रिया को सत्यापित नहीं करती।',
    'documentsToReview': 'जाँचने के लिए मूल दस्तावेज़',
    'manualReviewAction':
        'किसी रिकॉर्ड में बदलाव से पहले इस अंतर की समीक्षा करें',
    'suggestedChannel': 'सुझाया गया माध्यम',
    'suggestedNotVerified':
        'यह समीक्षा का सुझाव है, सत्यापित आधिकारिक प्रक्रिया नहीं।',
    'identityReference': 'योजना पहचान के लिए आधार / यूआईडीएआई संदर्भ',
    'bankReference': 'बैंक रिकॉर्ड',
    'pfmsReference': 'पीएफएमएस भुगतान सत्यापन संदर्भ',
    'landReference': 'राज्य राजस्व रिकॉर्ड',
    'verifiedSourceReference': 'सत्यापित संदर्भ',
    'legacyPlanHistory': 'पुरानी योजना का पूर्णता इतिहास सुरक्षित है। यह नए चरणों को पूर्ण नहीं मानता।',
    'actionPlanStale':
        'यह योजना पुरानी हो सकती है। इसे ताज़ा करने के लिए फिर से जाँच करें।',
    'routeInstructions': 'सुझाया गया अगला कदम',
    'routeOfflineFallback': 'ऑफ़लाइन विकल्प',
    'routeVerifiedDate': 'स्रोत जाँच की तारीख',
    'routeOfficialDestination': 'आधिकारिक गंतव्य',
    'routeSource': 'इस मार्गदर्शन का स्रोत',
    'routeInformational':
        'यह केवल जानकारी है; यह सरकारी निर्णय या गारंटी नहीं है।',
    'notAdded': 'जोड़ा नहीं गया',
    'needsReview': 'समीक्षा आवश्यक',
    'reviewed': 'समीक्षित',
    'documentUnavailable': 'उपलब्ध नहीं',
    'documentNotApplicable': 'लागू नहीं',
  };
  return (hindi ? hi : en)[key] ?? key;
}

String _backupText(String localeName, String key) {
  final hindi = localeName.startsWith('hi');
  const english = {
    'backupRestore': 'Case backup and restore',
    'backupDescription': 'Export or restore cases and attached images in an offline ZIP file. Backup files are not encrypted; keep them private.',
    'exportBackup': 'Export backup',
    'restoreBackup': 'Restore from backup',
    'backupCreated': 'Backup saved successfully.',
    'backupRestored': 'Backup restored successfully. Existing cases were kept.',
    'backupFailed': 'The backup could not be created or restored.',
    'backupImageMissing':
        'A saved attachment is missing. The backup was not created.',
    'backupTooLarge': 'This backup is too large to process safely.',
    'invalidBackup': 'This file is not a valid Kaagaz Compiler backup.',
    'duplicateExistingCaseIds': 'Restore stopped because a case ID already exists. Existing cases were kept.',
    'duplicateBackupCaseIds':
        'This backup contains duplicate case IDs and cannot be restored.',
    'restoreFailed': 'Restore failed. Existing cases were kept.',
  };
  const hindiStrings = {
    'backupRestore': 'मामलों का बैकअप और पुनर्स्थापन',
    'backupDescription': 'मामलों और संलग्न तस्वीरों को ऑफलाइन ZIP फ़ाइल में सहेजें या पुनर्स्थापित करें। बैकअप एन्क्रिप्टेड नहीं है; इसे सुरक्षित रखें।',
    'exportBackup': 'बैकअप निर्यात करें',
    'restoreBackup': 'बैकअप से पुनर्स्थापित करें',
    'backupCreated': 'बैकअप सफलतापूर्वक सहेजा गया।',
    'backupRestored':
        'बैकअप सफलतापूर्वक पुनर्स्थापित हुआ। मौजूदा मामले सुरक्षित रखे गए।',
    'backupFailed': 'बैकअप बनाया या पुनर्स्थापित नहीं किया जा सका।',
    'backupImageMissing': 'एक सहेजी गई तस्वीर नहीं मिली। बैकअप नहीं बनाया गया।',
    'backupTooLarge':
        'यह बैकअप सुरक्षित रूप से संसाधित करने के लिए बहुत बड़ा है।',
    'invalidBackup': 'यह Kaagaz Compiler का मान्य बैकअप नहीं है।',
    'duplicateExistingCaseIds': 'मामले की आईडी पहले से मौजूद है, इसलिए पुनर्स्थापन रोक दिया गया। मौजूदा मामले सुरक्षित रखे गए।',
    'duplicateBackupCaseIds': 'इस बैकअप में दोहराई गई मामले की आईडी हैं; इसे पुनर्स्थापित नहीं किया जा सकता।',
    'restoreFailed': 'पुनर्स्थापन विफल हुआ। मौजूदा मामले सुरक्षित रखे गए।',
  };
  return (hindi ? hindiStrings : english)[key] ?? key;
}
