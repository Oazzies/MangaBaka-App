# API coverage

Which parts of the public MangaBaka API the app uses, what it writes to an account, and what it leaves alone on purpose. The source of truth for every schema is `https://mangabaka.org/api.json`. Where this page and the spec disagree, the spec wins.

## Endpoints in use

Versions are per endpoint. `AppConstants.baseApiUrl` is `/v1`, `baseApiUrlV2` is `/v2`.

| Area | `/v1` | `/v2` |
|---|---|---|
| Browse | `series/search`, `series/mix`, `series/mix/seeds`, `genres`, `tags` | |
| Barcode and tracker links | `works/identifiers`, `source/{site}/{id}` | |
| Home | `works/upcoming`, `my/series/recommendations` and its `status`, `my/series/discover/top-genres` | `series/search`, `series/batch`, `series/discover/rising`, `series/discover/hidden-gems` |
| Series | `series/{id}` and its `links`, `images`, `news`, `collections`, `works`, `relationships` and `similar`; `series/batch` | `series/{id}/readers-also-like` |
| Works, editions, collections | `works/{id}/full`, `editions/all`, `editions/{id}`, `collections/{id}/works`, `publishers/{id}/collections` | |
| Publishers | | `publishers`, `publishers/{id}` and its `stats` and `similar` |
| News | | `news` |
| Library | `my/library/{series_id}`, `my/library/batch` | `my/library/changes` (the sync), `my/library/bulk` and its `summary`, `my/library/lists` with `{id}` and `bulk`, `my/library/{series_id}/lists/{list_id}` |
| Release reminders | `works/upcoming` | |
| Import | `source/{site}/{id}`, `series/batch`, `my/library/batch` | `series/match`, `my/library/lists`, `my/library/bulk` for undo |
| Stacks | | `stacks`, `stacks/search`, `stacks/{id}`, `series/{id}/stacks`, `my/series/{id}/stacks`, `users/{username}/stacks`, `my/stacks` and everything below it |
| Profile | `my/profile` (account and badges), `my/library` (the series strips), `my/library/batch` (which series are public, for the shared year in review) | `my/profile`, its `banner` and `blocks`, `users/{username}/profile`, `badges` |
| Activity | `my/library/{series_id}` (start and finish dates in a series' history) | `my/activity`, also for one series, `users/{username}/activity` |

A link from AniList, MyAnimeList, MangaUpdates, Kitsu or Anime-Planet opens its series when it is pasted into the search or, on Android, shared to the app (`SourceLinkParser`). `mangabaka.org` and `mangabaka://` links open their page (`DeepLinkTarget`).

## Scopes

- A sign-in asks for everything in `AppConstants.oauthScopes`: the base scopes, `stack.read`, `stack.write`, `profile.write` and `badges`.
- A refresh asks only for the scopes the session already has. A session from before a scope existed keeps working; the feature that needs it shows a "sign in again" prompt through `ScopeGate` or `ensureScopeAccess`.
- A session without `badges` shows no badges and no error.

## Writes to the account

Every write is started by the user.

- **One series**: add, change or remove it, and put it in or take it out of a list.
- **A change that could not be sent**: chapter, volume, status, rating, priority and note wait on the device and go out later through `my/library/{series_id}`, only while the app is open. `my/library/changes` is read first. Only fields the user changed are sent, and a series that left the library on the website is dropped. When the website changed the same field, the newest change wins, except that waiting progress never lowers the website's and two different notes are joined. Everything else still needs a connection.
- **A +1 on the home screen widget**: the chapter or volume of one series through `my/library/{series_id}`, about ten seconds after the last tap, also while the app is closed. The entry is read first, and nothing is sent when the account holds the same number or a higher one. With "Auto-Complete Series Status" on Always the last one also marks the series as completed, as in the app.
- **Selected series**: `my/library/bulk` with at most 100 ids per call. A failed call doesn't stop the next one, and the result is reported. Removal confirms first, because it also deletes progress, rating, notes and dates.
- **Everything that matches**: `my/library/bulk` with a filter, at most 2500 entries, for status, lists and visibility only. The action is offered only when every active filter means the same on the server and both counts agree (`LibraryBulkFilterTranslator`). The expected count goes along, and the server refuses with 409 if it has changed.
- **Import**: `my/library/batch`, after a backup on the device. An import can be undone from that backup.
- **Merged and removed series**: an entry moves to the series it was merged into, is combined with the one already there, or is removed. `my/library/batch` writes the new entry, and the old one is deleted only after the account was read back with everything on the new one. A backup comes first. The server takes no entry for a merged or removed series, so the old entry can't be put back; only what combining changed can be undone.
- **Lists and stacks**: create, edit and delete your own; vote for, save and follow the stacks of others.
- **Profile**: banner, bio, links and block layout. Only changed fields are sent. Replacing or removing an uploaded banner can't be undone, so removing it confirms first.

The API itself has no undo.

## Left out on purpose

- **v2 search in Browse and the v2 library listing**: they lack the `genre` and `genre_not` filters the app offers.
- **Deleting by filter**: the API deletes only by `series_ids`.
- **Internal and app-owner endpoints**: `/v0`, `/mod` and `/v2/my/apps/{clientId}/...`.
- **A WebView** for profiles or anything else. Profiles are drawn by the app, so themes and content preferences apply.
- **Your own block layout on your profile tab**: the tab keeps the app's sections, and "View public profile" shows the layout.
- **Badges on other people's profiles**: the API doesn't return them.
