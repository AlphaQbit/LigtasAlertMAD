# Light/Dark Mode implementation report

## Status
- IMPLEMENTED: centralized themes, Light Mode default, Account switch, global updates and secure preference persistence.
- TESTED: final post-review full suite **503 passed**, exit 0.
- VISUALLY VERIFIED: supported web development target, with browser-only auth/alert fixtures.

## Git baseline and preservation
- Repository: LigtasAlertMAD (the enclosing workspace is a different, empty Git repository).
- Branch: `main`.
- HEAD: `ba41815d2bf232fe190dfd03c4753c2104654760`.
- Initial status: 24 modified tracked files, no staged changes, plus untracked assets, documentation, design components, location/map implementation and tests.
- Initially modified tracked files:
  - `android/app/build.gradle.kts`
  - `android/app/src/main/AndroidManifest.xml`
  - `android/app/src/main/kotlin/com/example/ligtasalert/MainActivity.kt`
  - `ios/Runner/GeneratedPluginRegistrant.m`
  - `lib/account_page.dart`
  - `lib/alert_status_page.dart`
  - `lib/app_shell.dart`
  - `lib/constants.dart`
  - `lib/home_page.dart`
  - `lib/login_page.dart`
  - `lib/main.dart`
  - `lib/services/alert_api.dart`
  - `lib/services/auth_service.dart`
  - `lib/services/token_store.dart`
  - `macos/Flutter/GeneratedPluginRegistrant.swift`
  - `pubspec.lock`
  - `pubspec.yaml`
  - `test/alert_status_page_test.dart`
  - `test/auth_service_test.dart`
  - `test/home_page_test.dart`
  - `test/login_page_test.dart`
  - `test/test_utils.dart`
  - `windows/flutter/generated_plugin_registrant.cc`
  - `windows/flutter/generated_plugins.cmake`
- All 207 original tracked/untracked project files were copied and SHA-256 inventoried before edits outside the repository at:
  `C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-theme-baseline-20261120`.
  `git-status.txt` and `manifest.json` retain the exact initial status and file inventory.
- Final snapshot audit: **207 original files present, 0 missing, 20 intentionally changed, 187 hash-identical**. Unrelated original files retain identical hashes, including authentication storage, dependencies, platform configuration, assets and OSM implementation. Original modifications were retained and targeted theme changes applied on top; nothing was restored from HEAD.
- Final branch/HEAD unchanged; no staged changes. `git diff --check` passed (exit 0).
- No resets, checkouts, restores, deletions, dependency installations, Android/Gradle builds, commits or pushes.
- No WEB/backend/Supabase changes.

## Files inspected
- `pubspec.yaml`, current Git status and relevant pre-existing diffs.
- `lib/main.dart`, `account_page.dart`, `app_shell.dart`, `login_page.dart`, `home_page.dart`, `alert_status_page.dart`, `constants.dart`.
- `lib/design/{tokens,typography,radius,spacing}.dart` and relevant shared design widgets.
- `lib/services/{token_store,auth_service,alert_api}.dart`.
- `lib/pages/location_picker_page.dart`, `lib/widgets/incident_map.dart`.
- Relevant startup/authentication, home/navigation, alert/status, confirmation, branding, design-component, map and regression tests.

## Files modified by this task
Existing files (including previously untracked user files):
- `lib/{main,account_page,app_shell,login_page,home_page,alert_status_page}.dart`.
- `lib/design/widgets/{alert_card,branded_background,form_field,primary_button,secondary_button,status_badge,status_card}.dart`.
- `test/{home_page_test,login_page_test,confirmation_dialog_test,batch3_visual_test,batch4_visual_test,branding_integration_test}.dart`.
- `test/design/widgets/status_badge_test.dart`.

New files:
- `lib/design/app_theme.dart`.
- `lib/services/theme_controller.dart`.
- `test/theme_test.dart`.
- `test/design/widgets/theme_components_test.dart`.
- `docs/superpowers/plans/2026-11-20-theme-system.md`.
- This report.

## Architecture and Account changes
- `LigtasTheme` builds both centralized Material 3 themes from existing brand tokens, including surfaces, text, fields, cards, dialogs, navigation, buttons, system UI and progress indicators.
- `LigtasApp` owns one `ThemeController`; `ThemeScope` exposes it to Account. MaterialApp listens to that same controller and uses an explicit `ThemeMode.light` or `.dark`, never `.system`.
- Startup restores the preference before showing login or the authenticated shell. Authentication restoration remains independent.
- Account retains profile/sign-out and adds an Appearance section with a Material `SwitchListTile`, Dark Mode label and supporting text.
- Changes apply optimistically throughout the existing widget tree. IndexedStack tab/form state and pushed navigation routes remain intact.
- Shared components inherit theme brightness by default while retaining explicit presentation overrides.
- Existing photo/header contrast and red gradients remain branded rather than being inverted. Light-mode status badges keep their original status fills with readable dark text.
- Map controls, fallback text and attribution inherit the theme. OSM tile URLs, interactions, marker selection and GPS behavior are unchanged; map imagery itself remains the original OSM style.

## Persistence
- Reuses the installed `flutter_secure_storage` package; no new dependency or authentication-store edits.
- Separate device preference key: `ligtasalert.theme_mode`, values `light` / `dark`.
- Missing/invalid values and thrown read failures fall back safely to Light Mode. No pre-existing theme key was found requiring migration.
- Switching saves the preference without restarting. While a write is pending the switch is disabled, preventing overlapping writes.
- Failed writes roll back to the previous theme and Account reports a retryable error rather than pretending the preference was saved.
- Preference is independent of sign-in/sign-out.

## Automated verification
Environment: Flutter 3.47.7, Dart 3.13.5, Windows.

- Pre-change selected auth/alert/login/home/branding/map baseline: **253 passed**.
- Focused post-change theme/navigation/component/branding suite: **119 passed** before review fixes.
- New tests cover: light default on a dark device; Account setting; both switch directions; persistence across controller/app recreation; missing/invalid values; read/write failures; racing saves; disposal during saves; unchanged auth token; retained alert form/tab state; pushed status routes/open dialogs; major-screen surfaces including the location picker; badge text contrast; primary icon and explicit component override regressions.
- Existing fixtures now use the actual app dark theme where they assert branded dark values. App tests mock secure storage's platform boundary; authentication behavior assertions remain.
- `flutter analyze`: exit 1, **0 errors, 0 warnings, 2 existing info-level notices** (`prefer_initializing_formals`, `lib/services/auth_service.dart:91–92`). That file's hash still matches the pre-task snapshot; no unrelated auth cleanup performed.
- `flutter test --concurrency=1`: **503 tests passed**, exit 0, after review fixes.
- Final run logs: `C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-theme-analyze-final.log` and `ligtas-theme-full-tests-final.log`.
- Earlier full run did not pass: dark-only fixtures needed adaptation and overlapping web compilation triggered host/Dart memory exhaustion. Subsequent verification is sequential.

## Visual verification
Supported targets detected: Windows, Chrome, Edge.

Launched `flutter run -d web-server --no-pub --web-hostname=127.0.0.1 --web-port=7351` and inspected the actual Flutter canvas using Chrome at a 430×932 viewport.

Verified:
- Initial launch shows Light Mode.
- Account shows Appearance, Dark Mode switch and supporting copy; OFF in Light, ON in Dark.
- Switching changes backgrounds, cards, text, fields, buttons and navigation immediately.
- Full page reload (new Dart app runtime) restores Dark Mode and its checked Account switch through the real web secure-storage implementation.
- Switching back restores Light Mode.
- Both themes visually inspected on login, Account, alert form, send-confirmation dialog, active alert-status screen and location picker.
- Tab navigation, map open/cancel, status Back and sign-out navigation work.
- OSM tiles loaded in both themes. Original tile imagery remains unchanged; surrounding controls/text follow the theme.
- No obvious unreadable text or unintended dark/light surface mismatch in inspected views.

Authentication and alert API responses were intercepted **only in the isolated browser session** using explicit dummy data. No real account creation or alert submission, backend changes, or persistence substitutes were used. These are UI/controlled-response checks, not a backend end-to-end test. Web theme persistence used the installed plugin, not a mock.

Screenshots were inspected and retained outside the repository under
`C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-*.png`, including:
`light-login`, `dark-login`, `light-account`, `dark-account`, `dark-after-reload`,
`light-account-restored`, `light-alert`, `dark-alert`, `light-alert-selected`,
`dark-alert-selected`, `light-confirmation`, `dark-confirmation`, `light-status`,
`dark-status`, `light-map`, `dark-map`.

The browser and only this task's web-development process were stopped after verification.

## Limitations and review
- Platform keychain/Keystore persistence on physical mobile hardware has not been verified here; mock-backed controller/app recreation is automated coverage, not a real-device restart.
- Existing authentication style notices must not be silently presented as a clean analysis pass.
- Independent read-only review found two readability regressions: inherited muted icon on a primary button, and an explicit light-card override not reaching its badge. Both received tests observed failing before the fixes and then passing.
- Ruling: treat both readability/override regressions as required compatibility fixes rather than defer them as cosmetic issues. Cost: two small component fixes and two tests; no layout change.
- Review exclusions: physical-device/system-bar accessibility and keychain behavior remain unverified; indefinitely stalled storage calls were not reproduced; active polling/in-flight send behavior during a theme change was inspected statically, while automatic route/dialog retention uses a resolved alert fixture. Existing live polling and send regressions remain in the full suite.
- Backend correctness, GPS accuracy and release builds are not certified by this theme task. GPS was unavailable in the browser; successful pin dragging was not visually verified. Existing map/geolocation regression tests supply automated coverage.
