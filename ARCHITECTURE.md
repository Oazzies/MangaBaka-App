# Architecture

MangaBaka App is **feature first**, built on native Flutter state primitives (`ChangeNotifier`, `ValueNotifier`, `ListenableBuilder`, `ValueListenableBuilder`) and `get_it` for dependency injection. Data comes from `api.mangabaka.org`, the user's library is mirrored in a local Drift database, and sign in is OAuth with PKCE.

Most rules below are enforced by guard tests in `test/guards/`, which scan the source and name the rule they enforce ([docs/TESTING.md](docs/TESTING.md#guard-tests)). Code written before a rule existed is listed in that guard's baseline and is being moved over; new code follows the rule.

## Directory layout

```text
lib/
├── main.dart          # Entry point and the app widget
├── core/
│   ├── app_bootstrap.dart  # What runs before the first frame
│   ├── constants/     # App-wide constants and endpoints
│   ├── database/      # Drift database, tables and DAOs
│   ├── di/            # The service locator
│   ├── exceptions/    # Typed AppException hierarchy, ErrorMessages
│   ├── localization/  # LocalizationService and language loading
│   ├── logging/       # LoggingService and LogRedactor
│   ├── motion/        # Shared animation durations and curves
│   ├── navigation/    # ExternalLinks
│   ├── network/       # ApiClient, retry and rate-limit policy, backend health
│   ├── settings/      # SettingsManager and persisted preferences
│   ├── theme/         # Palettes, colour tokens, ThemeController (see its README)
│   ├── utils/         # Helpers and formatters
│   └── widgets/       # Design-system primitives (Mb*, adaptive sheet and form, layout primitives)
├── features/
│   └── <feature>/     # activity, appearance, browse, collections, deeplinks, home, home_widget,
│       │              # library, lists, navigation, news, profile, publisher, reminders, series,
│       │              # series_review, source_lookup, stacks, staff, transfer, updates
│       ├── controllers/
│       ├── models/
│       ├── screens/
│       ├── services/
│       └── widgets/
├── desktop/
│   ├── desktop_layout.dart  # The DesktopLayout gate
│   ├── screens/       # Desktop pages and bodies
│   ├── shell/         # Sidebar and page stack
│   └── widgets/
└── shared/            # Route transitions, keyboard and pointer listeners
```

**Planned, not there yet:** the app widget, the service locator and the bootstrap move to `lib/app/`, `DesktopLayout` moves to a new `lib/core/layout/`, and `lib/shared/` is folded into `lib/core/`. The rules and guards below already use the new names; what today's places import against them is in the baseline, or excused in the file.

## Dependency direction

```text
core  ←  features  ←  desktop  ←  app
```

- `lib/core/` and `lib/shared/` import none of the others. They hold what every layer needs and know nothing about features.
- A feature may import `core` and other features' public models, services and widgets.
- Inside a feature, only `screens/` may import `lib/desktop/`, to hand a route to its desktop body. Widgets, controllers and services never do.
- `lib/desktop/` imports features to reuse their controllers, services and widgets. It never forks them.
- The composition root may import everything.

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

- Services and repositories are registered as singletons in the service locator: lazy, unless the app needs them at startup.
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

New layouts are decided by width and named breakpoints, never orientation. See [docs/LAYOUT.md](docs/LAYOUT.md), which also says what is still planned.

## Testing

Unit, widget, guard and smoke tests, the shared fake harness, and the screenshot harness are described in [docs/TESTING.md](docs/TESTING.md).

## Home screen widget (Android)

- Android draws the widget and keeps what it shows: `WidgetSnapshots` publishes a snapshot, and the Kotlin code in `android/app/src/main/kotlin/.../widget/` shows it and counts the taps. It never reads the database or the session.
- About ten seconds after the last tap `WidgetJob` hands the taps to Dart: to the running app, or to an engine of its own that runs `homeWidgetMain` in `lib/main.dart` and ends after one save. It is an expedited job that waits by itself: newer Android versions hold a job with a delay back for up to half an hour.
- **Only one engine at a time uses the session and the database**, because two that renew the same refresh token sign the user out. `WidgetBridge` decides which. An app that starts waits in `HomeWidgetChannel.attach` until the other one is gone, so nothing may read the session or the database before that call.
- A change made away from the app goes through `LibraryService.raiseLibraryEntryProgress`: saved like any other edit, but sent only after the number in the account was looked up, and never to lower it.
- `ReadingWidget` keeps its class name and package. Android ties the widgets on people's home screens to it.

## Local database

- A schema change is a `schemaVersion` bump plus an `onUpgrade` step, verified by opening a database created with the previous schema.
- A write that spans several rows runs in one transaction.
- A change to a library entry goes through `LibraryService.updateLibraryEntry…`. It is saved in `library_entries_table` and, field by field, in `unsent_edits_table` before it is sent, so it survives a closed app. The call completes when the server has it or when it has to wait, and throws only when the server refused it. A new field needs a value in `EntryEdit`. `EditSender` sends, `UnsentEdits` settles with the changes feed, and `WaitingEdits` decides when to try again.
- A persisted key (settings, secure storage, file names) never changes without a migration.
