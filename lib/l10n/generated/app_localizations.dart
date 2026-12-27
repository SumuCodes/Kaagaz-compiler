import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
  ];

  /// No description provided for @brand.
  ///
  /// In en, this message translates to:
  /// **'Kaagaz Compiler'**
  String get brand;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Clearer records. A more informed next step.'**
  String get tagline;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcome;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get dashboard;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @cases.
  ///
  /// In en, this message translates to:
  /// **'Cases'**
  String get cases;

  /// No description provided for @plans.
  ///
  /// In en, this message translates to:
  /// **'Action plan'**
  String get plans;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @newCase.
  ///
  /// In en, this message translates to:
  /// **'Create new case'**
  String get newCase;

  /// No description provided for @demo.
  ///
  /// In en, this message translates to:
  /// **'DEMO DATA'**
  String get demo;

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Your overview'**
  String get overview;

  /// No description provided for @documentsReviewed.
  ///
  /// In en, this message translates to:
  /// **'Documents reviewed'**
  String get documentsReviewed;

  /// No description provided for @possibleMismatches.
  ///
  /// In en, this message translates to:
  /// **'Possible mismatches'**
  String get possibleMismatches;

  /// No description provided for @recentCases.
  ///
  /// In en, this message translates to:
  /// **'Recent cases'**
  String get recentCases;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Document progress'**
  String get progress;

  /// No description provided for @addDocuments.
  ///
  /// In en, this message translates to:
  /// **'Review documents'**
  String get addDocuments;

  /// No description provided for @analyze.
  ///
  /// In en, this message translates to:
  /// **'Check consistency'**
  String get analyze;

  /// No description provided for @viewPlan.
  ///
  /// In en, this message translates to:
  /// **'View action plan'**
  String get viewPlan;

  /// No description provided for @beneficiary.
  ///
  /// In en, this message translates to:
  /// **'Beneficiary name'**
  String get beneficiary;

  /// No description provided for @state.
  ///
  /// In en, this message translates to:
  /// **'State or union territory'**
  String get state;

  /// No description provided for @district.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get district;

  /// No description provided for @scheme.
  ///
  /// In en, this message translates to:
  /// **'Scheme'**
  String get scheme;

  /// No description provided for @pmKisan.
  ///
  /// In en, this message translates to:
  /// **'PM-Kisan'**
  String get pmKisan;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Preferred language'**
  String get language;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save case'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @confirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete this case from this device?'**
  String get confirmDelete;

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documents;

  /// No description provided for @aadhaar.
  ///
  /// In en, this message translates to:
  /// **'Aadhaar'**
  String get aadhaar;

  /// No description provided for @bankPassbook.
  ///
  /// In en, this message translates to:
  /// **'Bank passbook'**
  String get bankPassbook;

  /// No description provided for @khatauni.
  ///
  /// In en, this message translates to:
  /// **'Khatauni (land record)'**
  String get khatauni;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name as printed'**
  String get name;

  /// No description provided for @fatherName.
  ///
  /// In en, this message translates to:
  /// **'Father\'s name (optional)'**
  String get fatherName;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address (optional)'**
  String get address;

  /// No description provided for @attachImage.
  ///
  /// In en, this message translates to:
  /// **'Choose document image'**
  String get attachImage;

  /// No description provided for @removeImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removeImage;

  /// No description provided for @confirmDetails.
  ///
  /// In en, this message translates to:
  /// **'I reviewed these details'**
  String get confirmDetails;

  /// No description provided for @manualEntry.
  ///
  /// In en, this message translates to:
  /// **'Manual entry'**
  String get manualEntry;

  /// No description provided for @simulatedOcr.
  ///
  /// In en, this message translates to:
  /// **'Simulated OCR demo'**
  String get simulatedOcr;

  /// No description provided for @simulatedOcrNote.
  ///
  /// In en, this message translates to:
  /// **'Demo only: these sample values are pre-filled. This is not real OCR.'**
  String get simulatedOcrNote;

  /// No description provided for @analysis.
  ///
  /// In en, this message translates to:
  /// **'Consistency review'**
  String get analysis;

  /// No description provided for @consistent.
  ///
  /// In en, this message translates to:
  /// **'No name variation detected in entered values'**
  String get consistent;

  /// No description provided for @attention.
  ///
  /// In en, this message translates to:
  /// **'Possible variations need human verification'**
  String get attention;

  /// No description provided for @originalValues.
  ///
  /// In en, this message translates to:
  /// **'Values entered from documents'**
  String get originalValues;

  /// No description provided for @humanReview.
  ///
  /// In en, this message translates to:
  /// **'A similarity is not proof that records belong to the same person.'**
  String get humanReview;

  /// No description provided for @potentialImplication.
  ///
  /// In en, this message translates to:
  /// **'A name difference alone does not predict benefit eligibility, rejection, or payment. Other factors may apply.'**
  String get potentialImplication;

  /// No description provided for @possibleMismatch.
  ///
  /// In en, this message translates to:
  /// **'Possible mismatch'**
  String get possibleMismatch;

  /// No description provided for @possibleVariation.
  ///
  /// In en, this message translates to:
  /// **'Possible variation'**
  String get possibleVariation;

  /// No description provided for @discrepancy.
  ///
  /// In en, this message translates to:
  /// **'Values differ'**
  String get discrepancy;

  /// No description provided for @exact.
  ///
  /// In en, this message translates to:
  /// **'Exact match'**
  String get exact;

  /// No description provided for @normalized.
  ///
  /// In en, this message translates to:
  /// **'Match after normalization'**
  String get normalized;

  /// No description provided for @noPlan.
  ///
  /// In en, this message translates to:
  /// **'No correction route is suggested unless a possible mismatch is marked Needs verification.'**
  String get noPlan;

  /// No description provided for @illustrative.
  ///
  /// In en, this message translates to:
  /// **'Illustrative demo rule — confirm current requirements with the authority.'**
  String get illustrative;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Mark complete'**
  String get complete;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @requirements.
  ///
  /// In en, this message translates to:
  /// **'Preparation'**
  String get requirements;

  /// No description provided for @authority.
  ///
  /// In en, this message translates to:
  /// **'Where to ask'**
  String get authority;

  /// No description provided for @dependency.
  ///
  /// In en, this message translates to:
  /// **'Complete after'**
  String get dependency;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacyText.
  ///
  /// In en, this message translates to:
  /// **'Your case details are stored locally on this device. Documents are not uploaded. Avoid entering Aadhaar or bank account numbers. Delete cases when no longer needed.'**
  String get privacyText;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutText.
  ///
  /// In en, this message translates to:
  /// **'Kaagaz Compiler helps people review differences across records and plan questions to ask. It is not a government application and does not determine eligibility.'**
  String get aboutText;

  /// No description provided for @clearDemo.
  ///
  /// In en, this message translates to:
  /// **'Clear local demo data'**
  String get clearDemo;

  /// No description provided for @clearDemoDone.
  ///
  /// In en, this message translates to:
  /// **'Demo data cleared.'**
  String get clearDemoDone;

  /// No description provided for @clearDemoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove only the synthetic demo case? Other cases and progress will be kept.'**
  String get clearDemoConfirm;

  /// No description provided for @disclaimer.
  ///
  /// In en, this message translates to:
  /// **'Not an official government application. Verify procedures with the relevant authority or a Common Service Centre. No benefit or payment outcome is guaranteed.'**
  String get disclaimer;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Make document differences easier to understand'**
  String get onboardingTitle;

  /// No description provided for @onboardingText.
  ///
  /// In en, this message translates to:
  /// **'Compare details entered from your records, review possible variations, and get an ordered set of questions and next steps.'**
  String get onboardingText;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @selectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get selectLanguage;

  /// No description provided for @emptyCases.
  ///
  /// In en, this message translates to:
  /// **'No beneficiary cases yet.'**
  String get emptyCases;

  /// No description provided for @statusMissing.
  ///
  /// In en, this message translates to:
  /// **'Details not added'**
  String get statusMissing;

  /// No description provided for @analysisDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'This is a review aid, not an eligibility or payment decision.'**
  String get analysisDisclaimer;

  /// No description provided for @editCase.
  ///
  /// In en, this message translates to:
  /// **'Edit case details'**
  String get editCase;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get required;

  /// No description provided for @exactExplanation.
  ///
  /// In en, this message translates to:
  /// **'The entered values match exactly.'**
  String get exactExplanation;

  /// No description provided for @normalizedExplanation.
  ///
  /// In en, this message translates to:
  /// **'The values match after case, spacing, or punctuation normalization.'**
  String get normalizedExplanation;

  /// No description provided for @variationExplanation.
  ///
  /// In en, this message translates to:
  /// **'The name may be abbreviated or spelled differently; verify both original records.'**
  String get variationExplanation;

  /// No description provided for @discrepancyExplanation.
  ///
  /// In en, this message translates to:
  /// **'The values differ; a person should review both original documents.'**
  String get discrepancyExplanation;

  /// No description provided for @completePrerequisite.
  ///
  /// In en, this message translates to:
  /// **'Complete prerequisite actions first.'**
  String get completePrerequisite;

  /// No description provided for @undoDependent.
  ///
  /// In en, this message translates to:
  /// **'Undo dependent actions before this action.'**
  String get undoDependent;

  /// No description provided for @selectImageError.
  ///
  /// In en, this message translates to:
  /// **'Could not select image'**
  String get selectImageError;

  /// No description provided for @loadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load local case data'**
  String get loadError;

  /// No description provided for @loadRulesError.
  ///
  /// In en, this message translates to:
  /// **'Could not load correction rules'**
  String get loadRulesError;

  /// No description provided for @selectState.
  ///
  /// In en, this message translates to:
  /// **'Choose a state or union territory'**
  String get selectState;

  /// No description provided for @selectDistrict.
  ///
  /// In en, this message translates to:
  /// **'Choose a district'**
  String get selectDistrict;

  /// No description provided for @searchStates.
  ///
  /// In en, this message translates to:
  /// **'Search states and union territories'**
  String get searchStates;

  /// No description provided for @searchDistricts.
  ///
  /// In en, this message translates to:
  /// **'Search districts'**
  String get searchDistricts;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @noSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matches found.'**
  String get noSearchResults;

  /// No description provided for @stateRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a state or union territory.'**
  String get stateRequired;

  /// No description provided for @districtRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a district.'**
  String get districtRequired;

  /// No description provided for @demoDistrict.
  ///
  /// In en, this message translates to:
  /// **'Demo district'**
  String get demoDistrict;

  /// No description provided for @reviewBeforeNextStep.
  ///
  /// In en, this message translates to:
  /// **'Review the entered document details before choosing a next step.'**
  String get reviewBeforeNextStep;

  /// No description provided for @confirmVariationFirst.
  ///
  /// In en, this message translates to:
  /// **'Confirm a possible variation with a person before acting.'**
  String get confirmVariationFirst;

  /// No description provided for @removeDemoDescription.
  ///
  /// In en, this message translates to:
  /// **'Remove the synthetic demo case; other cases are kept.'**
  String get removeDemoDescription;

  /// No description provided for @chooseGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseGallery;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @imageOptional.
  ///
  /// In en, this message translates to:
  /// **'A document image is optional'**
  String get imageOptional;

  /// No description provided for @caseSavedLocally.
  ///
  /// In en, this message translates to:
  /// **'Case information is saved on this device only.'**
  String get caseSavedLocally;

  /// No description provided for @documentSafety.
  ///
  /// In en, this message translates to:
  /// **'Enter only the details needed. Do not enter identifier numbers.'**
  String get documentSafety;

  /// No description provided for @documentEntryHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the name and optional details from this document.'**
  String get documentEntryHint;

  /// No description provided for @analysisNoDetails.
  ///
  /// In en, this message translates to:
  /// **'Add document details before comparing records.'**
  String get analysisNoDetails;

  /// No description provided for @documentAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get documentAvailable;

  /// No description provided for @documentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get documentUnavailable;

  /// No description provided for @documentNotApplicable.
  ///
  /// In en, this message translates to:
  /// **'Not applicable'**
  String get documentNotApplicable;

  /// No description provided for @documentStatus.
  ///
  /// In en, this message translates to:
  /// **'Document status'**
  String get documentStatus;

  /// No description provided for @mismatchReview.
  ///
  /// In en, this message translates to:
  /// **'Mismatch review'**
  String get mismatchReview;

  /// No description provided for @reviewMismatches.
  ///
  /// In en, this message translates to:
  /// **'Review possible mismatches'**
  String get reviewMismatches;

  /// No description provided for @noMismatchesToReview.
  ///
  /// In en, this message translates to:
  /// **'No possible mismatches need review in the available document details.'**
  String get noMismatchesToReview;

  /// No description provided for @reviewDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'These are possible differences, not proof that records belong to different people or that any record is wrong. Verify the original documents before deciding.'**
  String get reviewDisclaimer;

  /// No description provided for @primarySources.
  ///
  /// In en, this message translates to:
  /// **'Record sources'**
  String get primarySources;

  /// No description provided for @authorityCannotChooseRecord.
  ///
  /// In en, this message translates to:
  /// **'Check the original records with their issuers; this app cannot decide which record, if any, needs correction.'**
  String get authorityCannotChooseRecord;

  /// No description provided for @variationToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Variation to confirm'**
  String get variationToConfirm;

  /// No description provided for @yourDecision.
  ///
  /// In en, this message translates to:
  /// **'Your decision'**
  String get yourDecision;

  /// No description provided for @acceptVariation.
  ///
  /// In en, this message translates to:
  /// **'Accept as variation'**
  String get acceptVariation;

  /// No description provided for @needsVerification.
  ///
  /// In en, this message translates to:
  /// **'Needs verification'**
  String get needsVerification;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @reviewNote.
  ///
  /// In en, this message translates to:
  /// **'Private note (stored on this device)'**
  String get reviewNote;

  /// No description provided for @saveNote.
  ///
  /// In en, this message translates to:
  /// **'Save note'**
  String get saveNote;

  /// No description provided for @aadhaarIssuer.
  ///
  /// In en, this message translates to:
  /// **'Aadhaar / UIDAI source'**
  String get aadhaarIssuer;

  /// No description provided for @bankIssuer.
  ///
  /// In en, this message translates to:
  /// **'Bank that issued the passbook'**
  String get bankIssuer;

  /// No description provided for @landRecordIssuer.
  ///
  /// In en, this message translates to:
  /// **'State land-records authority'**
  String get landRecordIssuer;

  /// No description provided for @districts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{# district} other{# districts}}'**
  String districts(num count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
