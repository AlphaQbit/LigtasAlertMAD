# Phase MAD-UI1: Application-Wide UI Consistency Audit

**Status: AUDIT COMPLETE — NO FILES CHANGED.**

This report is read-only. No source, test, asset, dependency, backend, theme, or Git state was changed.

## A. Git Baseline

- Repository: `LigtasAlertMAD`
- Branch: `main`
- HEAD: `ba41815d2bf232fe190dfd03c4753c2104654760`
- Staged files: none
- Modified tracked files: 24
  - android/app/build.gradle.kts
  - android/app/src/main/AndroidManifest.xml
  - android/app/src/main/kotlin/com/example/ligtasalert/MainActivity.kt
  - ios/Runner/GeneratedPluginRegistrant.m
  - lib/account_page.dart
  - lib/alert_status_page.dart
  - lib/app_shell.dart
  - lib/constants.dart
  - lib/home_page.dart
  - lib/login_page.dart
  - lib/main.dart
  - lib/services/alert_api.dart
  - lib/services/auth_service.dart
  - lib/services/token_store.dart
  - macos/Flutter/GeneratedPluginRegistrant.swift
  - pubspec.lock
  - pubspec.yaml
  - test/alert_status_page_test.dart
  - test/auth_service_test.dart
  - test/home_page_test.dart
  - test/login_page_test.dart
  - test/test_utils.dart
  - windows/flutter/generated_plugin_registrant.cc
  - windows/flutter/generated_plugins.cmake
- Untracked areas include assets, docs, design, models, pages, map/location services, widgets, and tests.
- Preservation: existing working-tree modifications and untracked files were retained untouched.

## B. Visual Reference

The redesigned login establishes:

- Primary red: `#E63946` / `LigtasColors.primary`
- Dark navy band: `#070C16` and `#0E1A2E`
- Light canvas: `#F5F6FA`
- Light surfaces: `#FFFFFF`
- Light text: `#141F33`
- Light secondary text: `#6B7686`
- Dark canvas: `#0B1220`
- Dark surface: `#10192A`
- Dark text: `#EEF1F7`
- Dark secondary text: `#A3AEC0`
- Controls: 14px radius
- Cards/panels: 20–26px radius
- Pills: 999px
- Photographic campus hero with a dark translucent overlay
- Official shield and red-accented wordmark
- Compact 8/16/24/32 spacing rhythm
- Shared Material 3 theme with explicit light/dark ThemeData

## C. Screens Audited

### Home / Send Alert

Confirmed consistent areas:
- Uses the global scaffold/color scheme.
- Branded background and campus header are shared.
- Alert type cards use consistent 20px-radius surfaces and red accents.
- Facility and room controls use theme-adaptive fields.
- Confirm dialog is scrollable and has a bounded text layout.
- Send Button retains hold-and-confirm behavior and loading state.

Potential inconsistencies:
- Location status unknown/known colors are built with a mix of semantic status constants and ad-hoc brown/dark foreground values.
- Disabled primary fill differs from disabled secondary fill and is not declared in a centralized semantic disabled-token layer.
- The header-to-location-panel-to-emergency sections use `32px` gaps, while cards inside use `16px/24px`; this is coherent but not normalized as named patterns beyond the existing spacing scale.
- The page is intentionally long and fully scrollable, so essential controls depend on scroll and `ensureVisible` behavior on very small screens.

Relevant files:
- `lib/home_page.dart:103-129`
- `lib/home_page.dart:142-308`
- `lib/home_page.dart:372-439`
- `lib/home_page.dart:441-487`
- `lib/home_page.dart:495-652`
- `lib/home_page.dart:695-795`
- `test/home_page_test.dart:157-196`
- `test/home_page_test.dart:329-405`

### Alert Status

Confirmed consistent areas:
- Uses global scaffold/AppBar/card/button themes.
- Status card, details card and progress card share `LigtasStatusCard`.
- Known status text colors are centralized in status badge dark foreground tokens.
- Polling/loading, warning and access states retain live-region semantics.
- Long facilities/locations have wrapping tests.

Potential inconsistencies:
- The status card, badge and progress step use slightly separate foreground logic.
- Unknown or future backend status strings are preserved verbatim; a very long unknown label may dominate the badge and status card.
- Light-mode badge text is dark ink; Dark Mode badge text is pale status-specific text. This is intentionally adaptive but not represented in `ColorScheme`.
- Warning text uses an ad-hoc brown `#92400E` in Light Mode and a dark status token in Dark Mode.
- The page app bar remains dark navy in both modes, matching login branding but not visually identical to the light theme's other surfaces.

Relevant files:
- `lib/alert_status_page.dart:132-182`
- `lib/alert_status_page.dart:185-308`
- `lib/alert_status_page.dart:308-454`
- `lib/design/widgets/status_badge.dart:28-69`
- `test/alert_status_page_test.dart:95-110`
- `test/batch4_visual_test.dart:180-206`
- `test/batch4_visual_test.dart:236-285`

### Account

Confirmed consistent areas:
- Theme-adaptive scaffold/AppBar/card/background.
- Appearance and Dark Mode switch use existing theme controller state.
- Profile and appearance cards share 20px status-card geometry.
- Sign-out uses the shared secondary button style.
- Missing account values use explicit unavailable text.

Potential inconsistencies:
- Appearance is rendered as a generic status card rather than a visually distinct settings section with stronger heading hierarchy.
- Profile card still starts with a 72px circular avatar and uses `statusCard` geometry; it is consistent as a card but not closely tied to the login card's 26px panel style.
- Switch no-op/disabled state is only active while persistence saves; no dedicated visual disabled treatment is declared.
- Sign-out is the only red emphasis, but logout confirmation is not implemented as a dedicated confirmation dialog in this screen.

Relevant files:
- `lib/account_page.dart:37-88`
- `lib/account_page.dart:91-180`
- `lib/account_page.dart:183-219`
- `test/theme_test.dart:44-51`
- `test/theme_test.dart:129-218`
- `test/batch4_visual_test.dart:209-219`

### Bottom Navigation

Confirmed consistent areas:
- Fixed two-item bottom navigation.
- Theme-adaptive surface and outline.
- Red selected state and theme-adaptive unselected state.
- Safe-area-aware height.
- IndexedStack preserves the alert form and tab position.

Potential inconsistencies:
- Bottom navigation has no additional selected pill, elevated indicator or web-login red/navy visual rhythm beyond the existing label/icon color.
- Shadow/height/label style is slightly independent of the rest of the card system.
- At small height, 26px icons and 11px labels remain readable, but no explicit 390×844 or 320×480 navigation visual test exists.

Relevant files:
- `lib/app_shell.dart:50-78`
- `lib/app_shell.dart:81-140`
- `lib/design/app_theme.dart:85-95`
- `test/home_page_test.dart:203-296`

### Location Picker

Confirmed consistent areas:
- AppBar uses centralized theme.
- Background and bottom controls are inherited from theme or platform defaults.
- Map behavior and GPS/manual selection are isolated from visual presentation.
- Summary text is live-region announced.

Potential inconsistencies:
- The picker uses fewer branded components than the rest of the app.
- It has default `TextButton`, `FilledButton` and app-bar styling rather than the shared secondary/primary components.
- The confirmation area is a scrollable flexible section below the map, but no dedicated card/panel radius or branded map frame is defined.
- The OSM attribution and fallback/loading labels need actual visual verification in each theme.

Relevant files:
- `lib/pages/location_picker_page.dart:89-135`
- `lib/widgets/incident_map.dart:205-306`
- `test/location_picker_test.dart:29-180`

## D. Shared Components

### LigtasStatusCard
- Inherits surface, border, shadow and radius through component logic.
- Does not directly consume `CardTheme` or `ColorScheme.surface`.
- Consistency risk: any future theme palette change must update this class manually.

Relevant files:
- `lib/design/widgets/status_card.dart:38-70`

### LigtasAlertCard
- Has a branded 6px red/status-colored left border.
- Uses a separate dark/light title and badge arrangement.
- Explicit `dark: false` support is now theme-compatible.
- Consistency risk: it duplicates surface logic instead of delegating to theme components.

Relevant files:
- `lib/design/widgets/alert_card.dart:66-145`

### LigtasPrimaryButton
- Red gradient, 14px radius and 54–60px height match login reference intent.
- Disabled/hold state uses direct dark track or light secondary fill.
- Loading spinner is white and visible.
- Hold-to-confirm functionality is partially outside the Material button callback.

Relevant file:
- `lib/design/widgets/primary_button.dart:46-140`

### LigtasSecondaryButton
- Theme-adaptive surface, border and text.
- 54px height and 12–14px radius approximate shared login controls.
- Disabled text uses faint/text-secondary tokens rather than a named disabled state.
- Leading icons inherit button foreground.

Relevant file:
- `lib/design/widgets/secondary_button.dart:51-122`

### LigtasTextField
- Theme-adaptive field fill, border, label, hint and focus ring.
- Password visibility target is 48×48.
- Label field wrapper uses separate semantics and a visible label.
- Error styling is Pink in Dark Mode and primary red in Light Mode.

Relevant file:
- `lib/design/widgets/form_field.dart:127-258`

### Dialog and snackbar components
- Dialog ThemeData is centralized for background, text and radius.
- Individual confirmation dialogs use no custom branded header/separator beyond defaults.
- Sign-out failure snack text uses separate `kTextPrimary` in `main.dart` rather than the snackbar theme.

Relevant files:
- `lib/design/app_theme.dart:164-184`
- `lib/main.dart:108-118`
- `lib/home_page.dart:574-676`

## E. Light/Dark Mode Findings

Confirmed theme-adaptive:
- Login, branded background, fields, cards, Account, bottom navigation and alert status.
- Login and major app surfaces switch surfaces and text with the centralized theme.
- DialogTheme supplies a common dark/light dialog surface.

Hardcoded or bypassing areas:
- Campus header colors remain white/dark-primary regardless of theme where the photo provides context.
- Several status/disabled/warning colors are branch-specific constants.
- Shared cards calculate `dark ?` directly instead of using `ColorScheme` and `CardTheme`.
- The primary and secondary actions use direct token checks for disabled states.
- Test fixtures still use `ThemeData.dark()` in several visual tests rather than the centralized dark ThemeData.

No confirmed unreadable text or incorrect theme surface was found in inspected code or prior actual web screenshots.

## F. Responsive and Accessibility Findings

Confirmed coverage:
- 320×480 login/layout tests.
- 375×667 login/home tests.
- 430×932 alert/status tests.
- 667×320 landscape tests.
- 2× text in login, home, status, account and dialogs.
- Keyboard inset tests.
- Password visibility 48×48 target.
- Live-region semantics on status/location content.
- Send Alert semantics expose tap and long-press in assistive tooling tests.

Gaps:
- 390×844 is not explicitly represented.
- 3× text is not covered.
- Maximum unknown status label plus its badge layout is not explicitly covered.
- Location-picker summary and controls do not have dedicated 320px/2×/keyboard-inset coverage in every theme.
- Bottom navigation selected/unselected touch target and 390px/320px labels are not independently screenshot-tested.
- Test fixtures using raw `ThemeData.dark()` do not always verify production text/theme values.

Physical-device behavior remains outside read-only verification.

## G. Prioritized Issue List

### MEDIUM 1 — Shared components bypass centralized semantic theme roles
- Screen/component: shared cards, buttons and fields
- Exact file: `lib/design/widgets/status_card.dart:38-70`; `lib/design/widgets/alert_card.dart:66-145`; `lib/design/widgets/primary_button.dart:51-69`; `lib/design/widgets/secondary_button.dart:51-95`; `lib/design/widgets/form_field.dart:127-258`
- Issue: direct `Theme.brightness` and constants instead of `ColorScheme`/semantic component roles.
- Why: future palette adjustments require multi-file changes and can drift.
- Light/Dark: both
- Existing functionality risk: low; maintenance risk/visual drift medium.

### MEDIUM 2 — Disabled states use ad-hoc branches
- Screen/component: Send Alert, secondary action buttons, location confirmation
- Exact file: `lib/design/widgets/primary_button.dart:51-69`; `lib/design/widgets/secondary_button.dart:91-119`; `lib/home_page.dart:495-552`
- Issue: no named disabled token or a common disabled-state method.
- Why: Light/Dark contrast and fill hierarchy can diverge.
- Light/Dark: both
- Existing functionality risk: low; no essential behavior change.

### MEDIUM 3 — Status presentation mixes badge and progress logic
- Screen/component: Alert Status
- Exact file: `lib/design/widgets/status_badge.dart:28-69`; `lib/alert_status_page.dart:381-445`
- Issue: status colors and raw future labels are handled separately.
- Why: unknown statuses or long labels may reduce readability and visual consistency.
- Light/Dark: both
- Existing functionality risk: medium; changing raw status labels or polling logic could affect semantics.

### MEDIUM 4 — Location picker has less branded styling
- Screen/component: Location Picker
- Exact file: `lib/pages/location_picker_page.dart:89-135`; `lib/widgets/incident_map.dart:205-306`
- Issue: standard app-bar/button/text styling without the login-inspired card/hero language.
- Why: the map workflow appears visually detached from the alert/home flow.
- Light/Dark: both
- Existing functionality risk: medium if route/map markup is changed; visual-only batch can avoid selection logic.

### MEDIUM 5 — Account and bottom navigation hierarchy can be stronger
- Screen/component: Account and Navigation
- Exact file: `lib/account_page.dart:91-180`; `lib/app_shell.dart:94-140`
- Issue: Account cards do not have a more distinct login-inspired section hierarchy; bottom navigation has minimal selected-state weight.
- Why: noticeable style gap compared with redesigned login and emergency screens.
- Light/Dark: both
- Existing functionality risk: low.

### LOW 6 — Compact campus header behavior varies by context
- Screen/component: Login and non-login headers
- Exact file: `lib/design/widgets/campus_header.dart:68-123`
- Issue: login hero gets an opaque logo tile and extra content; compact callers use translucent/normal header geometry.
- Why: intentional login context but visibly a context-specific component branch.
- Light/Dark: both
- Existing functionality risk: low.

### LOW 7 — Visual tests use raw ThemeData in some fixtures
- Screen/component: test coverage
- Exact file: `test/batch3_visual_test.dart:64-80`; `test/batch4_visual_test.dart:135-148`; `test/final_regression_audit_test.dart:71-101`
- Issue: tests do not always use `LigtasTheme.light/dark`.
- Why: they may miss production-only theme drift.
- Light/Dark: test-only
- Existing functionality risk: low.

### LOW 8 — Representative dimensions and extreme text are incomplete
- Screen/component: app-wide
- Exact file: test suites named above
- Issue: 390×844 and 3× text are not explicit; location picker and bottom nav need dedicated visual checks.
- Why: edge layouts may remain hidden.
- Light/Dark: both
- Existing functionality risk: low to medium for layout-only findings.

## H. Recommended Remediation Batches

### Batch 1 — Semantic Theme and Disabled State Cleanup
Likely files:
- `lib/design/app_theme.dart`
- `lib/design/widgets/status_card.dart`
- `lib/design/widgets/alert_card.dart`
- `lib/design/widgets/primary_button.dart`
- `lib/design/widgets/secondary_button.dart`
- `lib/design/widgets/form_field.dart`

Addresses: theme bypasses and disabled-state inconsistency.
Expected improvement: fewer direct palette branches and a consistent login-aligned component language.
Regression risk: low to medium; verify button callbacks/loading and text-field focus/error states.
Tests: theme_test, component tests, login, home, account and dialog suites.

### Batch 2 — Status Consistency
Likely files:
- `lib/design/widgets/status_badge.dart`
- `lib/alert_status_page.dart`
- `lib/constants.dart`

Addresses: status foreground/background, unknown labels and progress alignment.
Expected improvement: predictable status cards and readable future/backend states.
Regression risk: medium; do not modify raw status values or polling transitions.
Tests: status-page tests, batch4 visual tests and theme tests.

### Batch 3 — Account and Navigation Refinement
Likely files:
- `lib/account_page.dart`
- `lib/app_shell.dart`
- `lib/design/widgets/campus_header.dart`

Addresses: Appearance hierarchy, selected nav state and compact header consistency.
Expected improvement: account/navigation align more closely with login branding.
Regression risk: low; preserve tab state and sign-out callback.
Tests: theme_test, home_page_test and batch4 visual tests.

### Batch 4 — Location Picker Consistency
Likely files:
- `lib/pages/location_picker_page.dart`
- `lib/widgets/incident_map.dart`
- `lib/design/app_theme.dart`

Addresses: map page controls, summary panel and theme fallback.
Expected improvement: location workflow visually belongs to alert flow.
Regression risk: medium if route/map logic is touched; batch should style shells and leave selection/GPS/OSM logic intact.
Tests: location_picker_test, incident_map_test, campus-geofence widget tests and 2× text tests.

### Batch 5 — Visual Test Fidelity
Likely files:
- `test/batch3_visual_test.dart`
- `test/batch4_visual_test.dart`
- `test/final_regression_audit_test.dart`
- `test/theme_test.dart`
- `test/login_redesign_test.dart`
- relevant page tests

Addresses: production ThemeData, 390×844, 3× text, unknown status labels, location picker and bottom navigation.
Expected improvement: catches hidden visual drift instead of A/B component-only differences.
Regression risk: low; test-only edits.

## I. Verification Results

- `flutter analyze`: 2 info-level existing auth notices, no errors, no warnings; exit 1.
- `flutter test --concurrency=1`: 516 tests passed; exit 0.
- Read-only checks covered source and existing tests.
- No actual physical-device, native keyboard, 390×844 or 3× text visual verification was performed in this audit.
- No assets or replacement files were generated.

## J. Preservation Confirmation

**Confirmed: no files were modified.**

No commit, push, reset, checkout, restore, deletion, dependency install, Android build or Gradle task was run.