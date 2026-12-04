# Light/Dark Theme Implementation Plan

> **For agentic workers:** Use executing-plans to implement this approved plan inline. No commits or worktree isolation: preserve the user's existing working tree.

**Goal:** Light by default, persistent global dark-mode switch on Account.

**Architecture:** One app-owned ChangeNotifier controller stores `light` or `dark` under `ligtasalert.theme_mode` using the installed FlutterSecureStorage. MaterialApp owns both ThemeData configurations; pages and shared widgets consume the current theme rather than independent page state.

**Tech Stack:** Flutter 3.47.7, Dart 3.13.5, existing flutter_secure_storage.

**Spec:** User's Light/Dark Mode Implementation request and explicit approval in this session.

## Global Constraints
- Preserve all pre-existing tracked modifications and untracked files.
- No deletes, resets, restores, dependency installs, Android builds, commits, or pushes.
- No WEB, backend, Supabase, authentication storage, or OSM behavior changes.
- Keep red branding, layouts, navigation state, authentication and alert behavior.
- Missing/invalid preferences use Light Mode, never the device theme.

## Review Focus
- Storage read failure must not block startup; fall back to light.
- Storage write failure must be reported and not leave a falsely saved switch.
- Fast toggling must not race persistence writes.
- Changing theme must retain tab, form, pushed route, and alert state.
- Light surfaces need readable text, including disabled controls and status accents.

## Task 1: Persistent controller and application themes
- [x] Write failing tests for default light under a dark device setting, Account switch presence, and persistence behavior.
- [x] Run focused tests and observe the missing-feature failures.
- [x] Add `lib/design/app_theme.dart` with `LigtasTheme.light` and `.dark`.
- [x] Add `lib/services/theme_controller.dart`: app-owned `ThemeController`, restore and save through separate secure-storage key; expose saving state and notify the app.
- [x] Connect controller at `LigtasApp`, preserve auth initialization, load preference before presenting the login/shell; use an inherited notifier for Account access.
- [x] Test missing/invalid values, read/write failures, serialization and recreation.

## Task 2: Theme-aware screens and Account setting
- [x] Add failing coverage of surfaces and theme propagation across navigation and major screens.
- [x] Add Appearance / Dark Mode SwitchListTile and supporting text in Account, keeping profile and sign-out intact.
- [x] Replace fixed dark colors in login, shell, home and alert status with ThemeData/ColorScheme roles.
- [x] Adapt branded background and shared design widgets to inherited brightness, preserving explicit component overrides for existing callers/tests.
- [x] Check location picker/map controls already inherit theme; retain OSM tiles and interaction behavior unchanged.
- [x] Run focused component, account, navigation and alert tests.

## Task 3: Verification and preservation audit
- [x] Run `flutter analyze` (exit 1: two pre-existing auth style infos; zero errors/warnings).
- [x] Run `flutter test --concurrency=1` (503 passed, exit 0).
- [x] Inspect available supported non-Android development targets and visually verify if feasible without installing dependencies or changing configuration.
- [x] Compare all original file hashes with the external baseline; review only intended theme deltas.
- [x] Report implemented vs tested vs visually verified, exact commands/results, and remaining limitations.

## Baseline
Branch `main`, HEAD `ba41815d2bf232fe190dfd03c4753c2104654760`.
24 modified tracked files, no staged files; numerous untracked assets, design, map/location and test files.
Full 207-file content/hash snapshot and initial status retained outside the repo at
`C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-theme-baseline-20261120`.

## Execution ledger
- Ruling: Execute in the approved dirty working tree, without worktrees, commits or cleanup — user explicitly requires preserving this tree; external snapshot provides the review baseline.
- Pre-flight: Task 2 consumes ThemeController/ThemeScope and LigtasTheme from Task 1; names and storage key match.
- Baseline selected auth/alert/login/home/branding/OSM regression tests: 253 passed.
- RED: default-theme and switch-presence tests both failed for missing behavior.
- RED: light-screen surfaces failed because the original pages forced dark backgrounds.
- Task 1: controller/startup/switch implemented; focused theme suite 15/15 passed.
- Task 2: major-screen surfaces and form retention tests passed; broader regressions pending.
- Investigation: one transient Dart optimizing-JIT out-of-memory crash in a focused test run. Isolated reruns and the subsequent 15-test run completed. No runtime/SDK settings changed.
- Analysis preflight: two existing prefer_initializing_formals infos in auth_service.dart; leave authentication code untouched.
- Task 2: focused suite 119 passed; subsequent full suite 501 passed after storage mocks/theme fixtures were updated.
- Final review: independent read-only reviewer used the external snapshot; no critical issues. Two readability/explicit-override regressions identified.
- Final: Ruling: fix both review findings as accessibility/compatibility regressions — unreadable emergency icon and badge should not ship — cost is two small component fixes and two targeted tests.
- Final: primary icon white-on-red and explicit light-card badge cases both observed RED, fixed, then GREEN (2/2). Final full suite pending.
- Visual: web target launched, screenshots inspected in both themes across login, Account, alert, confirmation, status and map. Dark preference survived full page reload using real web secure storage. Backend responses browser-mocked, no real alerts sent.
- Review exclusions retained in docs/theme_implementation_report.md: physical mobile/system bars/keychain, storage stalls, active in-flight theme transition, backend/GPS/release certification. These do not justify altering auth, maps or platform configuration in this task.
- Task 3: complete. Final post-review `flutter test --concurrency=1` → 503 passed, exit 0. `flutter analyze` → two existing info-level auth lints only, exit 1. `git diff --check` → exit 0.
- Preservation: 207 original files present; 0 missing, 20 intentional theme/test modifications, 187 hash-identical. Branch/HEAD unchanged, index empty. No deferred minor code findings remain.
- Final report: docs/theme_implementation_report.md. External baseline, logs and screenshots retained; no cleanup/deletion performed.
