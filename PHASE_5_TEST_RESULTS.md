# Phase 5 — Test Results and Device Readiness

## Current workspace snapshot

- Branch: `feature/core-engine`
- HEAD: `cc781c63f06b81bbcddafc3194a32d29f1d7038c`
- Staged changes: none reported.
- Existing modified tracked files:
  - `assets/data/correction_rules.json`
  - `lib/app/app_controller.dart`
  - `lib/app/strings.dart`
  - `lib/features/cases/case_screens.dart`
  - `lib/features/correction_planner/action_plan_screen.dart`
  - `lib/features/settings/settings_screen.dart`
  - `lib/models/location.dart`
  - `lib/services/correction_planner.dart`
  - `lib/services/correction_routes.dart`
  - `test/action_lifecycle_test.dart`
  - `test/correction_planner_test.dart`
- Existing untracked files:
  - `android/build/reports/problems/problems-report.html`
  - `lib/services/rule_coverage.dart`
  - `lib/services/rule_provenance.dart`
  - `lib/services/rule_validation.dart`
  - `test/rule_coverage_test.dart`
  - `test/rule_engine_e2e_test.dart`
- This report and [PHASE_5_QA_CHECKLIST.md](./PHASE_5_QA_CHECKLIST.md) are new QA deliverables. No application source or pre-existing work was changed to prepare them.

## APK and Android configuration

- Debug APK: `H:\Desktop\IIT Jodhpur\Projects\smart_waste\build\app\outputs\flutter-apk\app-debug.apk`
- File size: `197,955,007` bytes (about 188.8 MiB).
- Filesystem timestamp reported during inspection: `29-12-2026 23:49:51`.
- Application label: `Kaagaz Compiler`.
- Android application ID: `com.example.smart_waste` (currently the generic example-style ID in `android/app/build.gradle.kts`).
- Version from `pubspec.yaml`: `1.0.0+1`.
- `minSdk`, `targetSdk`, and `compileSdk` are Flutter-managed values in the Gradle script; the project does not pin numeric values there. They were not resolved from the local Flutter SDK in this read-only inspection.
- The APK is a **debug** build, not a production/release artifact. APK existence does not establish that it is installable on a particular device or that it matches a fresh build of every current source change.

## Automated verification status

These are results reported from the preceding stabilization phase; they were **not rerun for Phase 5**:

| Check | Result | Evidence status |
|---|---|---|
| Full Flutter test suite | **Passed — 94 tests** | Previously reported; not rerun in this phase |
| `flutter analyze --no-pub` | **Passed — no issues found** | Previously reported; not rerun in this phase |
| Android debug APK build | **Passed** | Previously reported; APK exists at the path above; build not rerun |
| Real-device/manual testing | **Manual test pending** | No device tests have been performed or reported |

Repository test inventory inspected: 18 Dart test files, covering onboarding/widget behavior, controller coordination, case safety/repository, backup/restore, image storage, mismatch detection/reviews, location/localization, correction routes/planning, action lifecycle, coverage, and rule-engine end-to-end flows. Automated tests are not a substitute for file-picker, Android lifecycle, real-device rendering, or offline device checks.

## Prioritized observations

1. **Pre-release identity decision required (not a device-test blocker):** the Android application ID is `com.example.smart_waste`, and the Gradle file retains a TODO to specify a unique ID. This is acceptable for a controlled debug test if intended, but should be decided before distributing a release build.
2. **Large debug package:** the observed APK is about 188.8 MiB. This may make transfer/install slower; no performance or size attribution was measured, so it is an observation rather than a confirmed defect.
3. **No confirmed runtime defects found during this read-only preparation.** Device behavior, APK/source correspondence, installability, and real-device stability remain unverified.

## Device test record

Fill this section only after tests are actually run:

- Device/model:
- Android version:
- APK installed (filename and install date):
- Tester:
- Network conditions:
- Checklist items passed:
- Checklist items failed:
- Blocked/not applicable items:
- Crash/log evidence location (redacted):
- Data-loss concerns:

Detailed steps and statuses belong in [PHASE_5_QA_CHECKLIST.md](./PHASE_5_QA_CHECKLIST.md). Until a tester records results, every manual checklist item is **Manual test pending**.

## Installation instructions — user action only

Do **not** install automatically from this session. The APK to install, if you choose to proceed, is:

`H:\Desktop\IIT Jodhpur\Projects\smart_waste\build\app\outputs\flutter-apk\app-debug.apk`

Suggested USB/ADB flow from PowerShell on the development computer:

1. Enable Developer options and USB debugging on the Android phone, connect it by USB, and approve the computer prompt on the phone.
2. In PowerShell, confirm the intended device is connected:

   ```powershell
   adb devices
   ```

3. If the device is correct and you authorize installation, run:

   ```powershell
   adb install -r "H:\Desktop\IIT Jodhpur\Projects\smart_waste\build\app\outputs\flutter-apk\app-debug.apk"
   ```

   This is an instruction for the tester; it was not run here. `-r` requests an update while retaining app data where Android permits. If Android reports a signing conflict, do not uninstall or clear app data as a workaround until any existing data is backed up and removal is explicitly acceptable.

4. Open **Kaagaz Compiler** from the phone's launcher and use only synthetic information. If ADB is unavailable, transfer the APK to the phone through a trusted USB file-transfer path, open it in the Android file manager, and approve installation from that source only if you trust the file and understand the device prompt.

## Crash log capture

Capture logs while reproducing the issue; do not clear the device log buffer first. In a separate PowerShell window:

```powershell
adb logcat -v threadtime > ".\phase5-device-logcat.txt"
```

Reproduce the issue, then stop capture with **Ctrl+C**. Search the captured file locally for relevant entries:

```powershell
Select-String -Path ".\phase5-device-logcat.txt" -Pattern "FATAL EXCEPTION|AndroidRuntime|E/flutter|com.example.smart_waste"
```

If needed, capture Flutter console output separately with:

```powershell
flutter logs
```

Review and redact logs before sharing: logs can contain personal data, file paths, device identifiers, or other sensitive information. Reproduce using synthetic data and share only the relevant redacted excerpt plus the checklist ID and steps.

## Readiness assessment

**Ready for controlled manual QA, not declared production-ready.** The APK is present and prior automated results were reported as passing, but real-device installation, Android permissions/file-picker behavior, persistence across lifecycle events, offline operation, backup restoration on device, and all manual checklist scenarios remain **pending**. No device defect should be assumed until the user supplies actual test results.

