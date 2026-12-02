# Testing

`flutter test` runs everything below, locally and in CI. Run one `flutter test` process at a time.

## Layers

| Layer | Where | Proves |
|---|---|---|
| Unit | `test/core/`, `test/features/<feature>/` | services, controllers, parsers and models behave |
| Widget | next to the unit tests | a widget renders and reacts to input |
| Guard | `test/guards/` | the source follows the project's rules |
| Smoke | `test/smoke/` | the real app boots and every route renders at every form factor |
| Responsive | `test/responsive/` | desktop pages survive every window size and stay cheap to resize |
| Screenshots | `test/screenshots/` | renders PNGs for the README and for visual review |

## Writing tests

- A bug fix starts with a test that fails without the fix.
- Tests never touch the live network or a real account. The shared harness in `test/support/` provides `setUpEnvironment()` with a fake API served through `HttpOverrides.global` (fixtures in `test/support/fixtures.dart`), fake auth, a fake library and an in-memory Drift database.
- Fakes are hand-written. Feature-specific fakes live next to their tests, such as `test/features/stacks/fake_stack_service.dart`.
- `flutter_test`'s default surface is 800×600, and a wider `SizedBox` is silently clamped. Set `tester.view.physicalSize` and `devicePixelRatio`, and reset them in `addTearDown`.
- The fake clock completes a route animation on the first frame after a `tap`, so a transition gate always reads as settled. Per-frame build cost measured in a test is trustworthy; frame timing is not.
- `pumpAndSettle` never returns while a shimmer or another repeating animation is on screen. Pump a bounded number of frames instead.
- A widget that starts a `Timer` fails every test with "A Timer is still pending". Animation delays are `Interval`s.
- Headings render in uppercase display caps, and `find.text` is case sensitive.

## Guard tests

Guards read the source files and fail with the rule, the file and line, and the doc section that explains it.

| Guard | Enforces |
|---|---|
| `file_size_guard_test` | 300 lines per file, 600 per library with its parts ([ARCHITECTURE.md](../ARCHITECTURE.md#file-size)) |
| `import_direction_guard_test` | `core ← features ← desktop ← app` ([ARCHITECTURE.md](../ARCHITECTURE.md#dependency-direction)) |
| `feature_folders_guard_test` | the five folders per feature ([ARCHITECTURE.md](../ARCHITECTURE.md#feature-folders)) |
| `di_guard_test` | where `getIt` may be called, no new singletons ([ARCHITECTURE.md](../ARCHITECTURE.md#dependency-injection)) |
| `layout_guard_test` | no orientation, no width literals, no platform checks in UI ([LAYOUT.md](LAYOUT.md#width-classes)) |
| `responsive_guard_test` | the resize rules ([LAYOUT.md](LAYOUT.md#resize-rules)) |
| `theme_guard_test` | colours only from tokens (`lib/core/theme/README.md`) |
| `security_guard_test` | URL launching, certificate and HTTP overrides, process calls, `.env` keys ([ARCHITECTURE.md](../ARCHITECTURE.md#security)) |
| `l10n_guard_test` | every used key exists in `en.json`, no literal UI text, locale-aware dates ([CONTRIBUTING.md](../CONTRIBUTING.md#translations)) |
| `workflow_guard_test` | pinned actions, per-job permissions, no `pull_request_target` ([CONTRIBUTING.md](../CONTRIBUTING.md#ci)) |
| `test_mirror_guard_test` | every controller and service has a test ([below](#test-mirroring)) |
| `smoke_coverage_guard_test` | every screen is in the smoke route table ([below](#smoke-sweep)) |

**Baselines.** A guard added after the code it checks starts with a baseline file in `test/guards/baseline/`, listing the violations that existed then. The guard fails on any violation not in its baseline, and on any baseline entry that no longer violates. So a baseline only shrinks: fixing a violation means deleting its line, and nothing is ever added to one without the maintainer's agreement.

**Excuses.** A justified exception carries `// <rule>-ok: <why>` within three code lines above the hit (for example `// responsive-ok:`). It is agreed in the pull request.

Each guard has a fixture test that feeds it one violating snippet and one excused snippet, so a guard that stops catching anything fails too.

## Smoke sweep

`test/smoke/` boots the real app on the shared fakes:

- `app_boot_smoke_test` runs the bootstrap's preparation step and pumps the app signed out (onboarding) and signed in (the main shell).
- `route_smoke_test` (tag `smoke`) opens every route in the route table at these sizes:

| Form factor | Logical size | Notes |
|---|---|---|
| Phone portrait | 390×844 | text scale 1.0 and 1.3 |
| Phone landscape | 844×390 | 47px side inset for the notch, text scale 1.0 and 1.3 |
| Tablet portrait | 820×1180 | mobile platform |
| Tablet landscape | 1180×820 | mobile platform, so the wide phone layout |
| Desktop minimum | 1000×700 | desktop layer |
| Desktop large | 1920×1080 | desktop layer |

A route fails the sweep on any exception or overflow. A route that fails today sits on the sweep's skip list with a reason, and that list only shrinks. A new screen joins the route table; `smoke_coverage_guard_test` fails when a `*Screen` class is missing from both.

Run just the sweep with `flutter test --tags smoke`.

## Test mirroring

Every file in a `controllers/` or `services/` folder has a test of the same name in the matching test folder: `lib/features/browse/controllers/mix_controller.dart` is tested by `test/features/browse/mix_controller_test.dart`. A test for `lib/features/<feature>/` lives anywhere under `test/features/<feature>/`, one for `lib/core/` under `test/core/`, one for `lib/desktop/` under `test/desktop/`. New tests mirror the `lib/` path. `test_mirror_guard_test` enforces this, with a baseline for older files.

## Responsive sweeps

`test/responsive/` (tag `responsive`, 10× timeout) renders the desktop shell and every desktop route across window sizes from 1000×700 to 3840×2160, device pixel ratios 1 and 2, and text scales 1.3 and 1.5, in English and German (the longest locale). `resize_budget_test` caps rebuilds per resize frame.

```sh
flutter test test/responsive
RESPONSIVE_EXHAUSTIVE=1 flutter test test/responsive   # dense grid, much slower
```

## Screenshots

`test/screenshots/generate_readme_screenshots_test.dart` renders screens at phone size on the fakes. It writes PNGs only with `GENERATE_SCREENSHOTS=1`. The same setup renders a single screen in about eight seconds, which is the way to show a visual change: phone portrait, phone landscape and desktop, in a dark and a light theme. Render single screens; a full-shell render with settling can hang.

## Windows gotchas

- Two `flutter test` processes at once fight over `build/native_assets/windows/sqlite3.dll`. A test left running also blocks `flutter run`.
- Frame and DPI behaviour of the Windows runner is verified by measurement (DPI-aware screenshots, `SetWindowPos`), not in widget tests.
