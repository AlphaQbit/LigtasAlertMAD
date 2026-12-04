# MAD-UI2.1 — Batch 1 Regression Investigation

## Status
- Investigation complete.
- All three original failures were outdated test fixtures.
- No genuine Batch 1 component regression was found.
- No unrelated UI or application behavior was changed.

## Git Baseline
- Repository: `LigtasAlertMAD`
- Branch: `main`
- HEAD: `ba41815d2bf232fe190dfd03c4654760`
- Working tree remained dirty as originally audited: 24 modified tracked files, no staged changes, extensive untracked files.
- No reset, restore, checkout, deletion, dependency installation, Android build, Gradle task, commit or push.

Note: the request supplied HEAD as `ba41815d2bf232fe190dfd03c4654760`; the actual repository currently reports `ba41815d2bf232fe190dfd03c4753c2104654760`. This investigation used the live repository baseline.

## Original Failures

### 1. `login fields and actions use dark WEB surfaces`
- Location: `test/batch3_visual_test.dart:64-82`
- Failure: fixture created `LoginPage` under raw `ThemeData.dark()`, then asserted `LigtasColors.darkFieldBackground` and `LigtasColors.darkTextPrimary`.
- Exact mismatch: the raw theme value differed from the production `LigtasTheme.dark` field/text values.
- Root cause: outdated fixture theme.
- Classification: **Fixture problem**.
- Remediation: changed the fixture to `MaterialApp(theme: LigtasTheme.dark, ...)`.

### 2. `shared widgets retain light defaults and support dark opt-in`
- Location: `test/batch3_visual_test.dart:157-186`
- Failure: the light first half used a bare `MaterialApp`, while the dark second half used explicit `dark: true` components.
- Root cause: mixed theme fixture; it compared component behavior against fixed tokens without an actual production theme.
- Classification: **Fixture problem**.
- Remediation: light half now uses `LigtasTheme.light`; dark half uses `LigtasTheme.dark` while preserving explicit dark opt-in component calls.

### 3. `shared alert cards and badges preserve light defaults with dark opt-in`
- Location: `test/batch4_visual_test.dart:85-105`
- Failure: default `LigtasAlertCard(title: 'Light', ...)` ran under a bare `MaterialApp`, not `LigtasTheme.light`; explicit dark card/badge assertions were also mixed with a raw default theme.
- Root cause: outdated fixture and invalid theme assumption.
- Classification: **Fixture problem**.
- Remediation: the fixture now uses `LigtasTheme.light`; the explicit `dark: true` card/badge remains intact.

## Files Modified
- `test/batch3_visual_test.dart`
- `test/batch4_visual_test.dart`

No production component or unrelated test file was changed for this investigation.

## Genuine Regressions
- No genuine UI/component regression was found among the three failures.
- The isolated reruns showed each failure independently reproduces with the outdated fixture assumptions.
- Component behavior remained consistent with the production LigtasTheme values.

## Tests Before and After
Before fixture remediation:
- `flutter test --concurrency=1`: 519 passed, 3 failed.

After fixture remediation:
- Three isolated failing tests: 3/3 passed.
- Full suite: 522 passed, 0 failed.

Component-focused suite remains green: 45/45.

## Flutter Analyze
- 0 errors.
- 0 warnings.
- 2 existing info notices:
  - `lib/services/auth_service.dart:91`
  - `lib/services/auth_service.dart:92`
- Exit: 1 due to existing info-level findings.

## Git Diff Check
- `git diff --check`: passed.

## Preservation
- Existing modified tracked/untracked files preserved.
- No authentication, API, maps, location, theme persistence, alert, navigation or outside-scope UI code changed.
- No Batch 2 work started.

## Remaining Visual Verification Limitations
- No claim of physical Android/iOS visual verification.
- No claim of live browser screenshot verification for this investigation.
- Automated full-suite and fixture assertions now verify the production theme paths; rendered-device confirmation remains a separate task.
