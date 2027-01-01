Looking to report a bug or request a feature? Open an [issue](https://github.com/Oazzies/MangaBaka-App/issues/new/choose). Found a security problem? See [SECURITY.md](SECURITY.md) instead.

---

Thanks for your interest in contributing to the MangaBaka app!

# Code contributions

## Before you start

- Pull requests are welcome. If you take on [an open issue](https://github.com/Oazzies/MangaBaka-App/issues), comment on it so others know. You don't need permission or an assignment. For a larger change, open an issue first.
- You need to know [Flutter](https://flutter.dev/) and [Dart](https://dart.dev/). Existing contributors won't teach them.
- The app is a tracker, not a reader. It never links to or hosts reading content.
- AI tools are fine, but their instruction files (`CLAUDE.md`, `AGENTS.md`, `.cursor/` and the like) stay on your machine; `.gitignore` already ignores them. You are responsible for every line you submit.
- Read [ARCHITECTURE.md](ARCHITECTURE.md) and [docs/LAYOUT.md](docs/LAYOUT.md) before your first change.

## Setup

- Flutter **3.44.3** stable, the version CI uses.
- An emulator or a phone with developer options, or a desktop OS for the desktop layout.
- The app bundles a `.env` file as an asset, but the file itself is gitignored. Create it on a fresh clone; the example is enough unless you need OAuth login:

  ```sh
  cp .env.example .env
  ```

  Without it, `flutter build`, `flutter run` and `flutter test` fail with `No file or variants found for asset: .env`. The file ships inside the app binary, so it never holds a real secret.

- Linux desktop needs the native libraries:

  ```sh
  sudo apt update
  sudo apt install -y ninja-build cmake clang pkg-config \
    libgtk-3-dev libblkid-dev liblzma-dev libsecret-1-dev libjsoncpp-dev
  ```

- Then:

  ```sh
  flutter pub get --enforce-lockfile
  ```

## Branches

Branch from `main` as `<type>/<short-kebab-summary>`, for example `fix/home-offline-retry` or `feat/list-sharing`. The types are the commit types below.

## Commits

Every commit message is `[type] lowercase summary`:

| Type | For |
|---|---|
| `feat` | A user-visible addition |
| `fix` | A bug fix |
| `perf` | A performance change with no behaviour change |
| `refactor` | A code change with no behaviour change |
| `chore` | Build, CI, dependencies, tooling |
| `docs` | Documentation only |

- Lowercase after the type, at most 72 characters, no trailing period. Examples: `[feat] tag matching filter`, `[fix] home refresh bar and library tab gap`.
- A body is optional and says why, not what.
- One concern per commit.
- A dependency change commits its `pubspec.lock` in the same commit.

## Pull requests

- Everything reaches `main` through a pull request, which the maintainer merges once CI passes. It lands with a merge commit, so your own commits end up on `main` and each follows the format above.
- The PR title uses the commit format and describes the whole change.
- One concern per PR. Keep mechanical moves and renames apart from behaviour changes.
- Fill in the template: what, why, how you verified it, and the risk (database migration, writes to a MangaBaka account, new OAuth scope, new permission).
- A UI change includes screenshots at phone portrait, phone landscape and desktop width (1000px or more), in a dark and a light theme.
- A bug fix includes a test that fails without the fix.
- Bot PRs (Weblate, workflow bots) are retitled to the commit format by the maintainer before merging. PRs opened by GitHub Actions don't trigger CI; close and reopen them to run the checks.

## Local checks

Run what CI runs before you push:

```sh
flutter pub get --enforce-lockfile
flutter analyze --fatal-warnings --fatal-infos
flutter test
```

A plain `flutter analyze` passes infos that CI rejects. Run one `flutter test` at a time; on Windows two processes fight over the bundled sqlite library.

Format only the files you created (`dart format path/to/new_file.dart`). Never run `dart format` on a directory: the repository was never formatted as a whole, and formatting `lib/` rewrites every file.

## CI

Every pull request runs:

- **PR title**: the `[type] lowercase summary` format.
- **Analyze and test**: the locked dependencies, `flutter analyze --fatal-warnings --fatal-infos`, a format check on files the PR adds, and `flutter test`, which includes the guard tests and the smoke sweep ([docs/TESTING.md](docs/TESTING.md)).
- **Builds**: Android, Windows and Linux debug builds.

A failing guard test names the rule, the file and line, and the doc section that explains it. Guard baselines list old violations and only shrink; a PR never adds to one without the maintainer's agreement.

Workflows follow the same rules as code: actions are pinned to a commit SHA, each job declares the least `permissions` it needs, `pull_request_target` is never used, secrets are never echoed, and no workflow builds a release with the debug signing key.

## Git hooks

Optional, and recommended:

```sh
git config core.hooksPath tool/git-hooks
```

`commit-msg` checks the commit format. `pre-push` runs the analyzer with CI flags and the guard tests.

## Testing

[docs/TESTING.md](docs/TESTING.md) has the details. In short:

- Tests mirror `lib/` (`test/core/`, `test/features/<feature>/`, `test/desktop/`) and use fakes, never the live network.
- A new controller or service comes with its test.
- A new screen joins the smoke route table.

## Translations

- Strings live in `assets/lang/<code>.json`. Code reads them by key (`l10n.translate('key')`); a user-visible string is never hard-coded.
- A PR adds new keys to `assets/lang/en.json` only. Every other language is translated on [Weblate](https://hosted.weblate.org/engage/mangabaka-app/) and falls back to English until then. Don't edit other language files in a PR.
- A sentence is one key with placeholders, never pieces glued together, so translators can reorder it.
- `assets/languages.json` lists each language and its translators. A new language starts on Weblate, and its file and its `languages.json` entry arrive together.

## Getting help

Join [the Discord server](https://mangabaka.org/discord) for help and questions while developing.

# Forks

Forks are allowed as long as they follow [the project's LICENSE](LICENSE).

When you create a fork:

- To avoid confusion with the main app:
    - Change the display name "MangaBaka" in `AppConstants`, the Android manifest, the iOS `Info.plist`, the macOS `AppInfo.xcconfig`, the Windows and Linux runners, `windows_installer.iss` and `msix_config` in `pubspec.yaml`. Leave `name` in `pubspec.yaml` alone: every import uses it.
    - Change the app icon, in [assets/](assets) (updated with the [flutter_launcher_icons](https://pub.dev/packages/flutter_launcher_icons) package if you use it).
- To avoid installation conflicts:
    - Android: change the `applicationId` in [android/app/build.gradle.kts](android/app/build.gradle.kts).
    - iOS: change `PRODUCT_BUNDLE_IDENTIFIER` in [ios/Runner.xcodeproj/project.pbxproj](ios/Runner.xcodeproj/project.pbxproj), or in Xcode.
    - macOS: change `PRODUCT_BUNDLE_IDENTIFIER` in [macos/Runner/Configs/AppInfo.xcconfig](macos/Runner/Configs/AppInfo.xcconfig).
    - Linux: change `APPLICATION_ID` in [linux/CMakeLists.txt](linux/CMakeLists.txt).
- To stop it from installing this project's releases as updates: change `githubOwner` and `githubRepo` in `AppConstants`, and pin your own key in `UpdateSigningKey`.
- So API requests don't name this project as the contact: change `userAgent` in `AppConstants`.
