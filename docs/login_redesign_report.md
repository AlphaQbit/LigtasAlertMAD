# Mobile login redesign report

## Status
- IMPLEMENTED: approved WEB-inspired mobile login hero and existing form.
- TESTED: **516 full-suite tests passed** after the final visual refinement; analyzer details below.
- VISUALLY VERIFIED: actual Flutter web canvas in Light/Dark, standard and small viewports, plus reduced-height focused-field checks.

## Initial Git baseline
- Repository: LigtasAlertMAD.
- Branch: `main`.
- HEAD: `ba41815d2bf232fe190dfd03c4753c2104654760`.
- Initial working tree: 24 modified tracked files, no staged changes, plus existing untracked assets, design/theme/location/map implementation, tests and documentation.
- Exact initial status and all 213 pre-task project files were copied and SHA-256 inventoried outside the repo at
  `C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-login-baseline-20261120`
  (`git-status.txt`, `manifest.json` and file contents).

## Audit and reference
- Read the current login form, app initialization, theme controller, shared themes, campus header, branded background, typography, spacing, bundled assets and login/branding/keyboard/theme tests.
- Read-only WEB reference: `LigtasAlertWEB/resources/views/auth.blade.php` and `public/css/auth.css`.
- Used WEB's campus photo treatment, red/navy/white branding, MCC indicator, headline and compact feature indicators—not its desktop split-screen or animations.
- No architectural/authentication conflict was found; the approved visual design did not require authentication behavior changes.

## Files changed
Existing files:
- `lib/login_page.dart`: new login-only hero content and reduced hero-to-form gap.
- `lib/design/widgets/campus_header.dart`: optional `content` slot below the existing logo/wordmark row, with login-hero overlay and readable logo tile when content is supplied. Existing callers without content retain their previous styling and dimensions.

New files:
- `test/login_redesign_test.dart`.
- `docs/superpowers/plans/2026-11-20-login-redesign.md`.
- This report.

No pre-existing tests were changed or removed.

## Assets reused
- `assets/images/school-cover-dark.jpg`: actual MCC campus photograph.
- `assets/images/ligtasLOGO.png`: official shield.
- Existing CampusHeader wordmark, subtle static radar/hazard decoration, typography/spacing tokens and branded background.
- No asset replacements, external imagery/fonts or dependencies.

## Design implemented
- Prominent content-sized campus-photo hero with a dark translucent overlay.
- Official shield on a light tile for legibility, LigtasAlert wordmark and `MCC SYSTEM`.
- Headline: **Stay informed. Respond together.** Explicit sentence break avoids an orphan final word; accessibility retains the complete sentence.
- Concise description: “Timely alerts to keep Mabalacat City College informed, prepared, and connected.”
- Three wrapping icon/label indicators: Real-time alerts, Campus-wide reach, Response team ready.
- Existing rounded theme-aware form immediately below the hero with a 16px gap.
- One existing safe-area scroll view; no fixed hero height, clipped text, extra card, animation or safety-tip section.
- Mobile-first bounded content width remains appropriate for Flutter web.

## Theme/authentication preservation
- Light Mode remains the default. Login consumes the existing inherited theme, including surfaces, field colors and typography.
- Dark Mode remains supported. Photo-overlay text intentionally stays light in both modes.
- Theme controller, secure preference persistence and app initialization are unchanged.
- Existing Full name, Email, Password and registration confirmation fields remain.
- Validators, password toggle, loading/error behavior, registration and Microsoft actions remain.
- Direct comparison confirms the entire existing block from `_canSubmit` through `_openInBrowser` and the State closure is byte-identical to the pre-task snapshot.
- No API contracts, auth/token storage, OAuth callbacks, alert/map behavior or navigation architecture edits.

## Automated verification
Environment: existing Flutter 3.47.7, Dart 3.13.5, Windows.
- RED: original login failed the approved hero-presence test.
- GREEN: 13 new tests cover official images/copy/form ordering, Light/Dark at 320×480 / 375×667 / 430×932 / 1024×768, keyboard insets and safe areas at 2× text, password visibility, pending-login loading and error feedback.
- Focused command covering new tests plus existing login, branding, keyboard, theme and batch3 regressions: **147 passed**.
- Existing login coverage includes credential submission/validation, registration/password confirmation, Microsoft URL/callback wiring, errors, loading, session restoration, sign-out and navigation.
- `flutter analyze`: zero errors/warnings, two pre-existing info-level `prefer_initializing_formals` notices in `lib/services/auth_service.dart:91–92`, exit 1. Authentication code is intentionally not reformatted to suppress unrelated notices.
- Final `flutter test --concurrency=1`: **516 passed**, exit 0 (after the headline refinement).
- Final logs: `C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-login-analyze.log` and `ligtas-login-full-tests.log`.

## Visual verification
Launched the existing supported target:
`flutter run -d web-server --no-pub --web-hostname=127.0.0.1 --web-port=7351`.

Inspected actual rendered Flutter screenshots in isolated Chrome:
- Light and Dark at **375×667** and **320×480**.
- Existing campus photograph remains prominent; official shield is legible on its small light tile; wordmark, MCC SYSTEM and headline hierarchy are clear.
- Headline now breaks after the first sentence; feature indicators wrap into two rows on the standard phone and three on the smaller phone.
- Existing theme-aware form begins immediately after the hero and is visibly discoverable on both phone sizes.
- No obvious horizontal overflow, clipped hero text or mismatched surfaces in inspected views.
- Actual typing/password focus at **320×290 reduced-height viewport** leaves the focused password field, visibility control and Log In action visible in both themes.
- Password visibility toggle, registration/back-to-login and reset-help dialog were exercised in the browser; registration fields/actions were also screenshot-inspected.
- A browser-only mocked login response reached the unchanged shell. Existing Account switch selected Dark Mode, and sign-out returned to the redesigned dark login; no theme code or persistence substitution was used.

Comparison to the read-only WEB reference: retains the same campus photograph/overlay, white-and-red wordmark, MCC indicator, headline/copy and compact feature treatment, adapted to a single mobile column instead of a desktop split panel. The form continues using the existing shared themed controls.

Screenshots inspected and retained outside the repo:
`C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-login-redesign-*.png`
(light-375, light-320, dark-375, dark-320, light-keyboard, dark-keyboard, registration).

Keyboard limitation: desktop Chrome does not provide a physical Android soft keyboard. The reduced browser viewport is a visual approximation; widget tests separately set real Flutter `viewInsets`/safe padding at 2× text. No claim of physical-device keyboard verification.

Mocked responses used dummy credentials only in the isolated browser session. No live account creation, real alert submission, backend edits or OAuth-provider interaction. Existing automated tests cover registration/Microsoft success, failure, validation and URL/callback wiring.

The task browser and this task's web-development process were stopped after inspection.

## Preservation audit and constraints
- SHA-256 audit: **213 original files present, 0 missing, 2 intentionally changed, 211 hash-identical**. Prior theme changes, authentication services/storage, dependencies, original assets, map implementation and existing tests are intact.
- `git diff --check` passes; no staged changes.
- Final branch and HEAD remain `main` / `ba41815d2bf232fe190dfd03c4753c2104654760`. All original modifications/untracked files remain, with only the two intended source edits layered on top.
- Independent read-only review found no Critical, Important or Minor findings. Its runtime/visual exclusions remain subject to the checks above.
- No WEB/backend/Supabase edits, dependency installations, Android/Gradle builds, commits, pushes, destructive Git operations or file deletions.

## Remaining verification limits
- Physical Android/iOS keyboard behavior, screen-reader speech, native OAuth-provider integration and release packaging are not certified by widget tests or a web visual inspection.
- Live authentication is not necessary for this visual-only task; existing HTTP-boundary tests verify contracts without real credentials.
