# Kaagaz Compiler

Kaagaz Compiler is an offline-first Flutter MVP for reviewing possible differences in beneficiary document details and planning questions to verify with an appropriate authority.

## MVP coverage

- Uttar Pradesh and PM-Kisan case creation
- Hindi and English interface
- Aadhaar, bank passbook, and Khatauni document details
- Optional local image selection and preview; images are not uploaded
- Local case and action-progress persistence
- Exact, normalized, abbreviation, fuzzy, and selected Hindi/English name comparison
- Dependency-aware action planning using rules in `assets/data/correction_rules.json`
- Synthetic Ramesh Kumar demo data

The comparison is a review aid, not identity proof. Similar names require human verification. The included correction route is explicitly illustrative: it does not claim current government requirements, costs, processing times, eligibility, rejection, or payment outcomes. Confirm procedures with the relevant issuing authority or a Common Service Centre. This is not an official government application.

Do not enter Aadhaar numbers, bank account numbers, or other sensitive identifiers. Case information is stored locally on the device.

## Run and verify

```powershell
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

## Architecture

- `lib/models/`: typed case and document records
- `lib/services/`: local persistence, mismatch detection, and route planning
- `lib/features/`: onboarding, dashboard, case/document workflow, analysis, plans, and settings
- `lib/app/`: controller, theme, and English/Hindi strings
- `assets/data/correction_rules.json`: structured, dependency-linked demo rules
