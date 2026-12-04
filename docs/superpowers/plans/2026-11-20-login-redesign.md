# Mobile Login Visual Redesign Implementation Plan

> **For agentic workers:** Execute inline with executing-plans and test-driven-development. User approved direct implementation; no extra mockup/approval round, worktree, commits or cleanup.

**Goal:** Adapt the existing WEB campus/emergency identity to a responsive mobile login, without changing authentication behavior or the theme system.

**Architecture:** Extend CampusHeader with optional content below its existing logo row; unchanged callers keep their original presentation. LoginPage supplies the headline, concise description and three wrapping indicators, with the existing form immediately below in the same safe, scrollable layout.

**Tech Stack:** Existing Flutter 3.47.7 / Dart 3.13.5, Material widgets and bundled assets. No dependencies.

**Spec:** User's login redesign request, audited WEB auth.blade.php/auth.css, and explicit approval in this session.

## Global Constraints
- Preserve every existing tracked modification and untracked file.
- Do not touch authentication methods/API contracts, storage/token/OAuth handling, navigation architecture, theme controller/persistence, maps, WEB/backend or Supabase.
- No installs, Android builds, commits, pushes or deletions.
- Keep all existing fields/actions, including the optional Full name field currently present on login.
- Reuse official bundled shield and campus photo; no external image/font downloads.
- Skip safety cards and new animations.

## Review Focus
- Hero must not prevent form discovery or keyboard access on a 320×480 phone.
- Feature indicators and headline must wrap without clipping at large text.
- Shared header's other callers must remain unchanged.
- Both theme surfaces and photograph overlay text must stay readable.
- Errors/loading/password toggle/registration/Microsoft actions must retain their behavior.

## Task 1: Login hero and regression coverage
**Files:** lib/design/widgets/campus_header.dart, lib/login_page.dart, new test/login_redesign_test.dart.
**Interface:** CampusHeader optional Widget? content, rendered below the unchanged logo row. Existing constructor arguments retain their meanings.
- [x] Add a failing test asserting the approved hero copy, indicator labels, official assets and form ordering.
- [x] Run `flutter test --no-pub --concurrency=1 test/login_redesign_test.dart`; observe missing hero behavior.
- [x] Add optional header content and login-specific hero typography/indicators; retain handlers and controllers exactly.
- [x] Put the existing theme-aware form immediately beneath the hero with a modest gap; keep one page scroll and safe area.
- [x] Test light/dark layouts at small, standard, large and wide sizes, with 2× text and keyboard insets; prove every action is reachable and values survive.
- [x] Run login, branding, theme and keyboard regressions.

## Task 2: Review and verification
- [x] Independent read-only review against this task's external snapshot.
- [x] Run `flutter analyze` and `flutter test --concurrency=1` sequentially.
- [x] Launch the supported web target; inspect actual canvas in Light/Dark, small viewport and focused-field viewport/inset conditions.
- [x] Verify login actions through existing automated tests and controlled browser responses; never send real alerts or use real credentials.
- [x] Compare original hashes, preserve theme/auth/WEB/asset contents, check unchanged Git branch/HEAD/index.
- [x] Report IMPLEMENTED, TESTED, VISUALLY VERIFIED separately with limitations.

## Baseline / ledger
- Branch main, HEAD ba41815d2bf232fe190dfd03c4753c2104654760; 24 modified tracked files, no staged changes, existing untracked theme/design/map/tests/docs/assets.
- Full 213-file snapshot + SHA-256 manifest and initial git status:
  C:\Users\kyle\AppData\Local\Temp\opencode\ligtas-login-baseline-20261120.
- Ruling: approved direct implementation in the current dirty tree; no isolation/commit/cleanup machinery, because it would conflict with preservation instructions.
- Pre-flight: login consumes an optional header slot; default null keeps all other header callers unchanged.
- Known existing analysis result from the theme task: two info-level prefer_initializing_formals notices in auth_service.dart; do not alter that unrelated file.
- RED: original login did not contain MCC SYSTEM/hero headline/feature copy. GREEN: approved hero and reused-image/form-order test passes.
- Task 1: 147 focused login/branding/theme/keyboard regressions passed. New suite has 13 cases spanning Light/Dark, 320×480 through 1024×768, 2× text/insets, password visibility, loading and error feedback.
- Ruling: small-viewport tests require the form to be scroll-reachable rather than pinning it above an artificial test-font fold — Flutter's Ahem font wraps the headline into four lines; the approved design explicitly supports scrolling and will be checked with actual browser fonts.
- Preservation check: the complete substring from _canSubmit through _openInBrowser and State closure is byte-identical to the external baseline. No auth behavior change was needed.
- Independent read-only review: no Critical/Important/Minor findings; device/runtime/visual checks excluded from that static verdict.
- First full verification: flutter analyze → zero errors/warnings, two existing auth style infos (exit 1); flutter test --concurrency=1 → 516 passed (exit 0).
- Visual refinement: actual 375px render showed an orphan final word in the headline; break explicitly after the first sentence, preserving the full accessibility label. Final post-refinement checks pending.
- Final visual inspection: Light/Dark at 375×667 and 320×480, reduced 320×290 password-focus viewport, registration/password toggle/reset help, browser-mocked login to shell and Account dark switch/sign-out. Actual native keyboard/OAuth-provider verification not claimed.
- Reviewer exclusions: source-preserved auth execution is covered by the full existing suite; real-device keyboard/screen-reader speech, measured pixel contrast/native OAuth/release builds remain outside this web verification. No code issues were deferred.
- Task 2 complete: final post-refinement full suite 516 passed (exit 0); analyzer zero errors/warnings and two pre-existing auth infos (exit 1).
- Final preservation audit: 213 originals present, 0 missing, 2 intentional source changes, 211 hash-identical; authentication handler block byte-identical, Git diff whitespace clean, branch/HEAD/index unchanged.
- Final report: docs/login_redesign_report.md. Baseline/logs/screenshots retained externally; no file cleanup, dependency installation, builds, commits or pushes.
