# Architecture

MangaBaka App is **feature first**, built on native Flutter state primitives (`ChangeNotifier`, `ValueNotifier`, `ListenableBuilder`, `ValueListenableBuilder`) and `get_it` for dependency injection. Data comes from `api.mangabaka.org`, the user's library is mirrored in a local Drift database, and sign in is OAuth (PKCE on desktop).

Most rules below are enforced by guard tests in `test/guards/`, which scan the source and name the rule they enforce ([docs/TESTING.md](docs/TESTING.md#guard-tests)). Code written before a rule existed is listed in that guard's baseline and is being moved over; new code follows the rule.

## Directory layout

```text
lib/
├── app/               # Composition root: the app widget, service locator and bootstrap
├── core/
│   ├── constants/     # App-wide constants and endpoints
│   ├── database/      # Drift database, tables and DAOs
│   ├── exceptions/    # Typed AppException hierarchy, ErrorMessages
│   ├── layout/        # Breakpoints, WidthClass, the DesktopLayout gate
│   ├── localization/  # LocalizationService and language loading
│   ├── logging/       # LoggingService and LogRedactor
│   ├── motion/        # Shared animation durations and curves
│   ├── network/       # ApiClient, retry and rate-limit policy, backend health
│   ├── settings/      # SettingsManager and persisted preferences
│   ├── theme/         # Palettes, colour tokens, ThemeController (see its README)
│   ├── utils/         # Pure helpers and formatters
│   └── widgets/       # Design-system primitives (Mb*, adaptive sheet and form, layout primitives)
├── features/
│   └── <feature>/     # appearance, browse, collections, deeplinks, home, library, lists,
│       │              # navigation, news, profile, publisher, series, stacks, staff, transfer,
│       │              # updates
│       ├── controllers/
│       ├── models/
│       ├── screens/
│       ├── services/
│       └── widgets/
├── desktop/           # Desktop shell, pages and widgets
└── main.dart          # Entry point; hands over to lib/app/
```

`lib/app/` and `lib/core/layout/` arrive with the structure and layout refactors. Until then the app widget lives in `main.dart`, the service locator in `lib/core/di/`, the bootstrap in `lib/core/app_bootstrap.dart`, and `DesktopLayout` in `lib/desktop/`. `lib/shared/` (transitions and pointer listeners) is being folded into `lib/core/`.

## Dependency direction

```text
core  ←  features  ←  desktop  ←  app
```

- `lib/core/` imports none of the others. It holds what every layer needs and knows nothing about features.
- A feature may import `core` and other features' public models, services and widgets.
- Inside a feature, only `screens/` may import `lib/desktop/`, to hand a route to its desktop body. Widgets, controllers and services never do.
- `lib/desktop/` imports features to reuse their controllers, services and widgets. It never forks them.
- `lib/app/` is the composition root and may import everything.

## Feature folders

A feature has exactly these folders at its root, and no loose files:

| Folder | Holds |
|---|---|
| `controllers/` | `ChangeNotifier` controllers and their mixins |
| `models/` | Data models, DTOs, enums, constants that describe data |
| `screens/` | Route-level widgets, one per route, each picking its body |
| `services/` | API and database access, repositories, parsers, import and export |
| `widgets/` | Everything else the feature renders, including screen bodies |

Subfolders inside these are fine (`widgets/filters/`, `services/import/`). A `utils/`, `helpers/` or `mixins/` folder at the feature root is not.

## Dependency injection

- Services and repositories are registered as lazy singletons in the service locator.
- `getIt<T>()` is called only in the service locator, the bootstrap, `main.dart`, feature `screens/` and `lib/desktop/screens/`. Everything below a screen receives its dependencies through constructors, so it can be tested with fakes.
- A service takes the services it needs as constructor parameters.
- `LocalizationService`, `SettingsManager` and `ThemeController` are ambient singletons reachable from anywhere. No new ones are added.

## State

- Controllers extend `ChangeNotifier` or expose `ValueNotifier`s, listened to narrowly with `ListenableBuilder` / `ValueListenableBuilder` so rebuilds stay small.
- Whoever creates a controller, `TextEditingController`, `ScrollController`, `AnimationController`, `FocusNode` or stream subscription disposes it.
- Async callbacks check `mounted` before calling `setState` or using a `BuildContext`.
- Sorting or filtering never unmounts what is on screen: the previous results stay visible while the next ones load.

## Errors and logging

- Network, auth, parsing and database failures map to typed `AppException` subclasses (`lib/core/exceptions/`).
- The UI never shows `e.toString()`. Errors map through `ErrorMessages.keyFor` / `describe` to a localized string.
- All logs go through `LoggingService.logger`, never `print` or `debugPrint`. `LogRedactor` strips bearer tokens, JWTs, keyed secrets, OAuth codes and email addresses before anything is written.
- Some catch-all handlers are deliberate: boundary translators, per-item parse skips, handlers that must clear a loading state. A catch never swallows silently; it logs or surfaces the failure.

## Security

- **Secrets** never enter the repository or the logs. `.env` is bundled into the app binary as an asset, so it holds only public values: the OAuth client id and redirect URI.
- **Tokens** live only in `AuthStorage`, backed by the platform's secure storage. Release builds never fall back to plain preferences.
- **External URLs** open only through `ExternalLinks.open`, which allows http and https and nothing else. A URL from the API, a deep link or user content is never passed to `launchUrl` directly.
- **Deep links** are parsed only by `DeepLinkTarget.parse`, an allowlist of known routes. A deep link never triggers a write to the user's account by itself.
- **Network**: no certificate overrides, no `HttpOverrides` in `lib/`, no WebView.
- **Updates**: `UpdateService` refuses to install a download without a sha256 digest from GitHub. On Windows and Linux that digest must also be listed in the release's Ed25519-signed manifest, checked against the key pinned in `UpdateSigningKey`.
- **Permissions**: a new Android permission, macOS entitlement or OAuth scope is a reviewed decision, called out in the PR. A feature needing a new scope prompts the user to sign in again rather than asking for it on refresh.
- **CI** rules are in [CONTRIBUTING.md](CONTRIBUTING.md#ci).

Report vulnerabilities privately, see [SECURITY.md](SECURITY.md).

## File size

- Every human-written `.dart` file in `lib/` and `test/` stays at or under **300 lines**. Generated files (`*.g.dart`) are excluded.
- A library together with its `part` files stays at or under **600 lines**. Splitting a file into parts to get under 300 doesn't make it smaller.
- When a file grows past the limit, extract a widget or class into its own file with a constructor API. A new `part` is the last resort.

## Layout

Phone portrait, phone landscape, tablets and desktop are handled by width classes and named breakpoints, never orientation. See [docs/LAYOUT.md](docs/LAYOUT.md).

## Testing

Unit, widget, guard and smoke tests, the shared fake harness, and the screenshot harness are described in [docs/TESTING.md](docs/TESTING.md).

## Local database

- A schema change is a `schemaVersion` bump plus an `onUpgrade` step, verified by opening a database created with the previous schema.
- A write that spans several rows runs in one transaction.
- A persisted key (settings, secure storage, file names) never changes without a migration.
