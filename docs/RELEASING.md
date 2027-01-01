# Releasing

For the maintainer. A release goes from a version bump on `main`, through a tag and a drafted GitHub release, to the stores.

## Version bump

- The version lives only in `pubspec.yaml`: `version: X.Y.Z+N`. Raise both the name and the build number `N`. Android refuses an update whose build number did not grow.
- `AppConstants.appVersion` is read from the bundled `pubspec.yaml` at startup (`app_version_test` checks it). Never turn it back into a constant.
- The bump lands through its own pull request, `[chore] version bump to X.Y.Z`.
- Merge the pending Weblate translations pull request first.

## Tag

- The tag is `v` plus the pubspec version name, without the build number: `version: 0.5.0+20` is tagged `v0.5.0`. The release workflow fails on a mismatch.
- Tag the merge commit on `main` and push the tag:

  ```sh
  git tag v0.5.0
  git push origin v0.5.0
  ```

- There are no pre-release tags. A beta is a normal tag whose GitHub release is marked as a pre-release (see below).

## Release flow

Pushing the tag (or running **Build and Draft Release** by hand) runs `.github/workflows/release.yml`:

1. Analyze and test, with the same flags as CI.
2. Android: `flutter build apk --release --split-per-abi`, signed with the release keystore from the repository secrets.
3. Windows: `flutter build windows --release`, packaged by Inno Setup from `windows_installer.iss`.
4. The Windows installer is hashed into `mangabaka-update-manifest.txt`, signed with the `UPDATE_SIGNING_KEY` secret into `mangabaka-update-manifest.txt.sig`.
5. A **draft** GitHub release `MangaBaka App vX.Y.Z` with the APKs, the installer, the signed manifest and generated notes.

The macOS, iOS and Linux jobs are in the workflow but commented out.

Rewrite the generated notes for users, in the form of the earlier releases: short bullets under **Features**, **Improvements** and **Fixes**. Then publish the draft:

- Tick **Set as a pre-release** for a beta. Store publishing then uses the testing track, and the in-app updater doesn't offer it: it only looks at the latest release without that mark.
- Leave it unticked for a stable release. Store publishing then uses the production track.

Google Play gets only the first 500 characters of the notes, so the most important change comes first.

## Store publishing

Publishing the release runs `.github/workflows/publish-test.yml`. It builds from the tag and uploads to Google Play (the fastlane `publish_to_testing` or `publish_to_production` lane), and to the Microsoft Store, the App Store and the Mac App Store where their credentials are configured. Platforms without credentials are skipped; Android fails loudly instead.

Run it by hand (**Publish Release to App Stores**) to republish a tag, pick a track, or limit the platforms.

A stable release also runs **Update Sideloading Source**, which does nothing as long as no release contains an iOS build.

## Signing

- Release APKs are signed with the release keystore. CI decodes it from `ANDROID_KEYSTORE_BASE64`. A local release build needs `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` in the environment, and fails without them.
- `MANGABAKA_ALLOW_DEBUG_SIGNING=true` lets a local test build sign with the debug key. Such a build can't install over a real release, and the variable never goes into a workflow.
- The keystore, its passwords and `android/key.properties` never enter the repository.
- Desktop updates are signed with an Ed25519 key, the `UPDATE_SIGNING_KEY` secret (PEM). Its raw public key, base64, is pinned in `UpdateSigningKey.publicKeyBase64`. The in-app updater on Windows and Linux refuses a release whose manifest is missing or not signed by that key, and the release workflow fails when the secret is missing or does not match the pinned key.
- Changing the signing key strands every installed version on the old key: they refuse the next update and must be updated by hand.

## Release checklist

Before publishing the draft, on the release build itself:

**Android** (a phone or emulator):

1. Install the previous release, sign in, and let the library sync.
2. Install the new APK over it. It launches, you are still signed in, and the library is intact. This is the database migration check.
3. Uninstall, then do a fresh install. Onboarding shows, sign in returns to the app, and the library loads.
4. Turn the phone to landscape on home, library, a series and settings. Nothing overflows and nothing hides behind the notch.
5. Open `https://mangabaka.org/series/<id>` from another app. It opens that series.

**Windows**:

1. Run the installer over the previous version. The app launches signed in.
2. Sign out and sign in again through the browser.
3. Resize the window down to its 1000×700 minimum. Nothing overflows.

**After publishing**, unless it is marked as a pre-release: the previous version offers the update, and the download installs.
