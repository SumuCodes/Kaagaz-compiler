# Phase 5 — Real-Device QA Checklist

## Test safeguards

- Use synthetic names, addresses, documents, and attachment images only. Never enter real Aadhaar numbers, bank details, or other sensitive personal information.
- Do not treat a detected difference as proof that a document is wrong. The app is a review and correction-planning assistant, not an eligibility decision system or official government portal.
- Record each result as **Manual test passed**, **Failed**, **Blocked**, **Not applicable**, or **Manual test pending**. Include device/OS, steps, observed behavior, and redacted evidence for failures.
- Do not install over an existing app containing data unless its owner has backed up the data and authorized the update.

## Test session details

- Tester:
- Date/time:
- Device/model:
- Android version:
- Available storage:
- APK filename/build:
- Network state:
- Existing app/data on device:

## A. Onboarding and localization

- [ ] A1 — Fresh launch presents onboarding and completes without a crash.
- [ ] A2 — Select/use English; verify the onboarding and main navigation labels are readable.
- [ ] A3 — Select/use Hindi; verify the main screens and action descriptions use Hindi where available and do not show broken/missing text.
- [ ] A4 — Complete onboarding, force-close/reopen, and confirm the selected language and onboarding completion persist.
- [ ] A5 — Navigate forward/back through the app; confirm the back button does not unexpectedly exit or lose unsaved work.

## B. Case management

- [ ] B1 — Create a case using synthetic beneficiary name and details.
- [ ] B2 — Select a state, district, and scheme; save and reopen the case and confirm each value is retained.
- [ ] B3 — Edit the case details and confirm changes persist after navigating away and reopening.
- [ ] B4 — Change state or scheme and confirm the UI does not retain an outdated correction plan as current.
- [ ] B5 — Delete a disposable synthetic case; verify confirmation and that only the intended case is removed.

## C. Documents and attachments

- [ ] C1 — Add synthetic document information and attach a synthetic image using the system picker.
- [ ] C2 — Preview the attachment and confirm it is the selected image.
- [ ] C3 — Remove an attachment and confirm the document record behaves correctly.
- [ ] C4 — Reopen the case and verify attached images remain available.
- [ ] C5 — Mark a document unavailable or not applicable; confirm it is not treated as an entered value.
- [ ] C6 — Cancel the file picker; confirm the app remains usable and does not create a broken attachment.
- [ ] C7 — Exercise any file/media permission denial path; confirm the app explains the failure and offers a safe recovery path.

## D. Mismatch review

- [ ] D1 — Enter a synthetic value in two applicable documents and inspect the comparison.
- [ ] D2 — Leave a field unavailable in one document; confirm this alone does not produce a false mismatch.
- [ ] D3 — Review a suggested mismatch and confirm it is presented as a possible discrepancy, not proof of an error.
- [ ] D4 — Accept a suggestion; navigate away/reopen and verify the decision persists.
- [ ] D5 — Dismiss a suggestion with a synthetic note; verify both decision and note persist.
- [ ] D6 — Request verification with a synthetic note; verify the review history and resulting plan behavior.
- [ ] D7 — Change compared data after a review and confirm stale review/plan status is communicated appropriately.

## E. Correction planner

- [ ] E1 — For a supported synthetic state/scheme context, inspect generated actions and confirm descriptions are meaningful in English and Hindi.
- [ ] E2 — Inspect each action's source/provenance and verification/freshness presentation; do not treat illustrative or outdated guidance as verified.
- [ ] E3 — Confirm prerequisites are visible and dependent actions cannot be completed before prerequisites.
- [ ] E4 — Complete an eligible action; confirm completion persists after reopening the case.
- [ ] E5 — Attempt an invalid completion (for example, a blocked dependent action); confirm it is rejected or unavailable.
- [ ] E6 — Change comparison data or case context; confirm the old plan is marked stale and regeneration does not silently discard completed-action history.
- [ ] E7 — Use an unsupported synthetic state/scheme combination; confirm manual review/fallback remains available.
- [ ] E8 — Confirm no action from an unrelated state or scheme appears in the plan.

## F. Settings and rule diagnostics

- [ ] F1 — Open Settings and inspect rule coverage for the selected state/scheme.
- [ ] F2 — Inspect accepted, excluded, invalid, and quarantined rule diagnostics when available.
- [ ] F3 — Confirm missing provenance, outdated verification, and illustrative guidance are clearly distinguished from verified guidance.
- [ ] F4 — Confirm technical diagnostics are maintainer-facing and do not overwhelm ordinary case screens.
- [ ] F5 — Try a context with no applicable rules; confirm the app communicates the limitation and offers manual fallback rather than implying full coverage.

## G. Persistence and backups

- [ ] G1 — Force-close/reopen the app; confirm case details, selected language, reviews, plans, and attachments persist.
- [ ] G2 — Export a backup containing only synthetic data and verify the export completes.
- [ ] G3 — Restore that backup in a safe test state; verify cases, review notes, completed actions, and attachment previews.
- [ ] G4 — Attempt to restore an invalid/corrupted backup; confirm a clear error and that existing cases remain unchanged.
- [ ] G5 — Restore a backup whose case IDs already exist; confirm duplicate cases are not silently created or existing cases overwritten.
- [ ] G6 — Confirm the restore flow explains whether restore adds, replaces, or rejects colliding data before proceeding.

## H. Offline behavior

- [ ] H1 — Disable Wi-Fi and mobile data, then launch the app and complete core case/document/review/planning flows.
- [ ] H2 — Confirm rule loading, persistence, and backup creation do not unexpectedly require network access.
- [ ] H3 — Record any screen or operation that fails offline and whether the app gives a clear explanation.

## I. Navigation and lifecycle

- [ ] I1 — Use Android Back on onboarding, case details, comparison, plan, and Settings screens.
- [ ] I2 — Background the app during a case, resume it, and confirm no entered data is unexpectedly lost.
- [ ] I3 — Force-stop/reopen after saving; confirm persisted data is intact.
- [ ] I4 — Rotate the device or change system font/display scaling if supported; check for clipped controls or inaccessible actions.
- [ ] I5 — Observe repeated navigation and basic case operations for crashes, freezes, or obvious resource problems; record evidence without claiming measured performance.

## Failure report template

For each failure, record:

1. Checklist ID and status.
2. Device/model, Android version, app language, and network state.
3. Synthetic setup and exact reproduction steps.
4. Expected result and actual result.
5. Whether the issue is repeatable.
6. Screenshot/video and a redacted logcat excerpt, if available.
7. Whether any user data may have been lost or altered.

