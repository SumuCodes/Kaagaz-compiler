// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get brand => 'Kaagaz Compiler';

  @override
  String get tagline => 'Clearer records. A more informed next step.';

  @override
  String get welcome => 'Welcome';

  @override
  String get dashboard => 'Home';

  @override
  String get home => 'Home';

  @override
  String get cases => 'Cases';

  @override
  String get plans => 'Action plan';

  @override
  String get settings => 'Settings';

  @override
  String get newCase => 'Create new case';

  @override
  String get demo => 'DEMO DATA';

  @override
  String get overview => 'Your overview';

  @override
  String get documentsReviewed => 'Documents reviewed';

  @override
  String get possibleMismatches => 'Possible mismatches';

  @override
  String get recentCases => 'Recent cases';

  @override
  String get progress => 'Document progress';

  @override
  String get addDocuments => 'Review documents';

  @override
  String get analyze => 'Check consistency';

  @override
  String get viewPlan => 'View action plan';

  @override
  String get beneficiary => 'Beneficiary name';

  @override
  String get state => 'State or union territory';

  @override
  String get district => 'District';

  @override
  String get scheme => 'Scheme';

  @override
  String get pmKisan => 'PM-Kisan';

  @override
  String get language => 'Preferred language';

  @override
  String get save => 'Save case';

  @override
  String get cancel => 'Cancel';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get confirmDelete => 'Delete this case from this device?';

  @override
  String get documents => 'Documents';

  @override
  String get aadhaar => 'Aadhaar';

  @override
  String get bankPassbook => 'Bank passbook';

  @override
  String get khatauni => 'Khatauni (land record)';

  @override
  String get name => 'Name as printed';

  @override
  String get fatherName => 'Father\'s name (optional)';

  @override
  String get address => 'Address (optional)';

  @override
  String get attachImage => 'Choose document image';

  @override
  String get removeImage => 'Remove image';

  @override
  String get confirmDetails => 'I reviewed these details';

  @override
  String get manualEntry => 'Manual entry';

  @override
  String get simulatedOcr => 'Simulated OCR demo';

  @override
  String get simulatedOcrNote =>
      'Demo only: these sample values are pre-filled. This is not real OCR.';

  @override
  String get analysis => 'Consistency review';

  @override
  String get consistent => 'No name variation detected in entered values';

  @override
  String get attention => 'Possible variations need human verification';

  @override
  String get originalValues => 'Values entered from documents';

  @override
  String get humanReview =>
      'A similarity is not proof that records belong to the same person.';

  @override
  String get potentialImplication =>
      'A name difference alone does not predict benefit eligibility, rejection, or payment. Other factors may apply.';

  @override
  String get possibleMismatch => 'Possible mismatch';

  @override
  String get possibleVariation => 'Possible variation';

  @override
  String get discrepancy => 'Values differ';

  @override
  String get exact => 'Exact match';

  @override
  String get normalized => 'Match after normalization';

  @override
  String get noPlan =>
      'No correction route is suggested unless a possible mismatch is marked Needs verification.';

  @override
  String get illustrative =>
      'Illustrative demo rule — confirm current requirements with the authority.';

  @override
  String get complete => 'Mark complete';

  @override
  String get completed => 'Completed';

  @override
  String get requirements => 'Preparation';

  @override
  String get authority => 'Where to ask';

  @override
  String get dependency => 'Complete after';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyText =>
      'Your case details are stored locally on this device. Documents are not uploaded. Avoid entering Aadhaar or bank account numbers. Delete cases when no longer needed.';

  @override
  String get about => 'About';

  @override
  String get aboutText =>
      'Kaagaz Compiler helps people review differences across records and plan questions to ask. It is not a government application and does not determine eligibility.';

  @override
  String get clearDemo => 'Clear local demo data';

  @override
  String get clearDemoDone => 'Demo data cleared.';

  @override
  String get clearDemoConfirm =>
      'Remove only the synthetic demo case? Other cases and progress will be kept.';

  @override
  String get disclaimer =>
      'Not an official government application. Verify procedures with the relevant authority or a Common Service Centre. No benefit or payment outcome is guaranteed.';

  @override
  String get onboardingTitle =>
      'Make document differences easier to understand';

  @override
  String get onboardingText =>
      'Compare details entered from your records, review possible variations, and get an ordered set of questions and next steps.';

  @override
  String get continueLabel => 'Continue';

  @override
  String get selectLanguage => 'Choose your language';

  @override
  String get emptyCases => 'No beneficiary cases yet.';

  @override
  String get statusMissing => 'Details not added';

  @override
  String get analysisDisclaimer =>
      'This is a review aid, not an eligibility or payment decision.';

  @override
  String get editCase => 'Edit case details';

  @override
  String get required => 'This field is required.';

  @override
  String get exactExplanation => 'The entered values match exactly.';

  @override
  String get normalizedExplanation =>
      'The values match after case, spacing, or punctuation normalization.';

  @override
  String get variationExplanation =>
      'The name may be abbreviated or spelled differently; verify both original records.';

  @override
  String get discrepancyExplanation =>
      'The values differ; a person should review both original documents.';

  @override
  String get completePrerequisite => 'Complete prerequisite actions first.';

  @override
  String get undoDependent => 'Undo dependent actions before this action.';

  @override
  String get selectImageError => 'Could not select image';

  @override
  String get loadError => 'Could not load local case data';

  @override
  String get loadRulesError => 'Could not load correction rules';

  @override
  String get selectState => 'Choose a state or union territory';

  @override
  String get selectDistrict => 'Choose a district';

  @override
  String get searchStates => 'Search states and union territories';

  @override
  String get searchDistricts => 'Search districts';

  @override
  String get search => 'Search';

  @override
  String get noSearchResults => 'No matches found.';

  @override
  String get stateRequired => 'Choose a state or union territory.';

  @override
  String get districtRequired => 'Choose a district.';

  @override
  String get demoDistrict => 'Demo district';

  @override
  String get reviewBeforeNextStep =>
      'Review the entered document details before choosing a next step.';

  @override
  String get confirmVariationFirst =>
      'Confirm a possible variation with a person before acting.';

  @override
  String get removeDemoDescription =>
      'Remove the synthetic demo case; other cases are kept.';

  @override
  String get chooseGallery => 'Choose from gallery';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get imageOptional => 'A document image is optional';

  @override
  String get caseSavedLocally =>
      'Case information is saved on this device only.';

  @override
  String get documentSafety =>
      'Enter only the details needed. Do not enter identifier numbers.';

  @override
  String get documentEntryHint =>
      'Enter the name and optional details from this document.';

  @override
  String get analysisNoDetails =>
      'Add document details before comparing records.';

  @override
  String get documentAvailable => 'Available';

  @override
  String get documentUnavailable => 'Unavailable';

  @override
  String get documentNotApplicable => 'Not applicable';

  @override
  String get documentStatus => 'Document status';

  @override
  String get mismatchReview => 'Mismatch review';

  @override
  String get reviewMismatches => 'Review possible mismatches';

  @override
  String get noMismatchesToReview =>
      'No possible mismatches need review in the available document details.';

  @override
  String get reviewDisclaimer =>
      'These are possible differences, not proof that records belong to different people or that any record is wrong. Verify the original documents before deciding.';

  @override
  String get primarySources => 'Record sources';

  @override
  String get authorityCannotChooseRecord =>
      'Check the original records with their issuers; this app cannot decide which record, if any, needs correction.';

  @override
  String get variationToConfirm => 'Variation to confirm';

  @override
  String get yourDecision => 'Your decision';

  @override
  String get acceptVariation => 'Accept as variation';

  @override
  String get needsVerification => 'Needs verification';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get reviewNote => 'Private note (stored on this device)';

  @override
  String get saveNote => 'Save note';

  @override
  String get aadhaarIssuer => 'Aadhaar / UIDAI source';

  @override
  String get bankIssuer => 'Bank that issued the passbook';

  @override
  String get landRecordIssuer => 'State land-records authority';

  @override
  String districts(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '# districts',
      one: '# district',
    );
    return '$_temp0';
  }
}
