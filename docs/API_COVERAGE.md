# API coverage: profiles, activity, lookups, works, bulk preview

Date: 2026-12-08. Source of truth for every schema: `https://mangabaka.org/api.json` (fetch the
JSON, query with jq). Where this doc and the spec disagree, the spec wins.

## Intent

MangaBaka's API grew features the app never picked up: profile banners, bio and links, the
profile block layout, public user profiles, reading activity, badges, stack search, lookups by
external IDs, work and edition detail, and filter-based bulk changes. The goal is parity with
what the website offers through the public API, built to the same standard as the rest of the
app (`ARCHITECTURE.md`, `CONTRIBUTING.md`, `docs/LAYOUT.md`), on phone (portrait and
landscape) and desktop.

## Goals

1. Your profile shows a header: banner, avatar, display name, badges, bio (markdown), links.
2. You can edit your profile in the app: upload, pick from a series image, reframe or remove a
   banner; edit bio and links; edit your public block layout.
3. Other people's profiles open in the app, header plus their website block layout.
4. Your reading activity: a short rail on your profile that opens a full Activity route.
5. Stacks can be searched.
6. A pasted AniList / MyAnimeList / MangaUpdates / Kitsu / Anime-Planet URL in search opens the
   matching MangaBaka series; on Android the same works from the share sheet.
7. Works and editions open a detail page.
8. The library gets a full selection mode with bulk actions, plus "Select all N matching" sent
   as a filter target and previewed with the server's count.

## Non-goals

- v2 library and v2 search (they drop the `genre` and `genre_not` filters the browse screens use).
- `/v2/news` (v1 news carries what the news screens use).
- Internal (`/v0`, `/mod`, `/v1/series/match`, `/v1/collections/{id}`) and app-owner endpoints
  (`/v2/my/apps/{clientId}/...`).
- Filter targets for deletion (the API only deletes by `series_ids`).
- Rendering your own block layout on your own profile tab (decided: your tab keeps the app
  sections; your layout is visible through "View public profile").

## Anti-goals

- Any existing session ends, or any existing feature regresses, because of the new scope.
- A bulk change that writes to a different number of series than the user confirmed.
- A banner of a content rating the user filters out showing anyway.
- Layout jumps: header slots that appear late and push content.

## Constraints

- New scope `profile.write` joins `oauthScopes`. Existing sessions lack it: a refresh never asks
  for it. Edit entry points read the stored granted scopes and show the "sign in again" prompt,
  generalising the Stacks pattern (`stack_auth_gate.dart`, `stack_exceptions.dart`).
- Every call reports through `reportApiOutcome`; 429 retries stay in `ApiClient`.
- No `e.toString()` in UI; errors map through `ErrorMessages`.
- Strings are keys in `assets/lang/en.json` only. Insert new keys next to related keys, never
  appended at the end of the file (parallel branches merge this file).
- Colours from `context.colors`; over cover/banner art use `FixedColors`.
- Desktop UI in `lib/desktop/` behind `DesktopLayout.isActive`, reusing feature controllers.
  New desktop pages join the shell and routes sweeps in `test/responsive/`.
- Phone: text fields never in a bottom sheet; forms are routes. `showAdaptiveSheet` on desktop
  and landscape may hold a short field.
- 300 line limit per file; no comments unless necessary; commit style `[feat] lowercase`.
- Tests use fakes, never the live network or the user's account.

## Approaches

Considered: (a) one shared "profile v2" layer that own and public profiles both render through,
(b) separate own-profile and public-profile stacks, (c) a WebView of `/u/{username}`. Chose (a):
the header shape is identical in `GET /v2/my/profile` and `GET /v2/users/{username}/profile`,
and the block shapes are identical in the public profile and `GET /v2/my/profile/blocks`. (b)
duplicates parsing and widgets; (c) breaks theming, content filtering and the "not a reader,
never a webview" feel of the app.

## Design by part

Each part ships as its own pull request. Public profiles builds on the profile header and
activity; the profile editor builds on public profiles. The others stand alone.

### `feat/profile-header`

- `ProfileV2` models: user (username, display_name, avatar_url), bio, links, banner
  (`source` series|upload|null, image_id, series_id, url, cropped_url, content_rating, width,
  height, series), banner_frame (x, y, zoom). Parse exactly per spec.
- `ProfileApi` service: `GET /v2/my/profile` (scope `profile`, every session has it) and
  `GET /v2/users/{username}/profile` (header part; blocks parsed by public profiles from the same response,
  so expose the raw `blocks` list and `layout_mode`). Pass the user's content preferences as
  `content_rating`, as other services do.
- Scopes: add `profile.write` and `badges` to `oauthScopes` here, together, so existing users get
  one "sign in again" prompt, never two. Generalise the Stacks scope gate (`stack_auth_gate.dart`,
  `stack_exceptions.dart`) into a shared gate that the profile editor and badges use. A session without `badges`
  shows no badges and no error; the header offers the sign-in-again prompt only from the edit
  entry point (the profile editor), not on every profile view.
- Badges: `GET /v1/my/profile` returns `badges` only for tokens with the `badges` scope;
  `GET /v2/badges` is the catalog (label, description, tiers with light/dark SVG images and
  lapsed images). Render the official artwork with `flutter_svg` (decided: new dependency;
  commit the `pubspec.lock` change with it, resolved on Flutter 3.44.3). Pick the dark or light
  image from the theme brightness; lapsed badges use the lapsed image. Tooltip/long-press shows
  label and description. Other people's profiles carry no badge data in the API, so public profiles show none.
- `ProfileHeader` widget shared by own and public profiles: banner at 4:1 using `cropped_url`
  sized with `WidgetUtils.decodeWidth`, a reserved banner slot even when loading or absent
  (fallback surface, never a remount), avatar overlapping, name, badges, bio (markdown via
  `flutter_markdown_plus`, collapsed with more/less), links as chips opening externally.
  Banner whose content_rating the user filters out is not shown.
- Phone `profile_screen.dart`: header above the existing sections. Desktop profile header card
  gains the banner. Both brightnesses, phone portrait, landscape, desktop ≥1000px.

### `feat/activity`

- Models and service for `GET /v2/my/activity` (scope `library.read`) and
  `GET /v2/users/{username}/activity`: cards of `kind` series and bulk, cursor pagination with
  the same `window` and filters on every cursor, skip unknown kinds. Read the guide
  `https://mangabaka.org/developers/guides/show-reading-activity` for card fields and windows.
- Widgets: activity card (series card: cover, title, what changed in the session, time range;
  bulk card: action and count), a horizontal rail, and a paged full list. These widgets are
  reused by public profiles for the `activity_feed` block, so take card data, not services.
- Own profile: a recent activity rail section that opens a full Activity route (phone route;
  desktop page in the shell). Keep previous results visible while loading more.

### `feat/stack-search`

- `GET /v2/stacks/search` with its params per spec. Search field in the stacks hub (phone and
  desktop), debounced with `AppConstants.debounceDelay`, results in the existing paged stacks
  views and filter bar; clearing returns to the hub without remounting it.

### `feat/source-lookup`

- Service for `/v1/source/{anilist|my-anime-list|manga-updates|kitsu|anime-planet}/{id}`.
  URL parser for each site's series URL shapes (anilist.co/manga/{id}, myanimelist.net/manga/{id},
  mangaupdates.com/series/{id} (base36 id) and its legacy `?id=`, kitsu.app/kitsu.io manga/{slug or id},
  anime-planet.com/manga/{slug}); verify each shape the endpoint accepts with live GETs
  (public, read-only).
- Browse search: a pasted recognised URL shows a single "Open series" result row (or navigates
  directly on submit) instead of a text search. Unmatched or unknown series gets a localized
  message.
- Android share target: `ACTION_SEND` text/plain intent filter; extract the URL from shared text
  and route through the same resolver. Prefer extending the existing deep-link plumbing
  (`app_links`, `lib/features/deeplinks/`) or a small platform channel over a new dependency; a
  new dependency must commit its `pubspec.lock` change and be named in the report.

### `feat/work-edition-detail`

- `GET /v1/works/{id}/full` and `GET /v1/editions/{id}`: detail pages (cover, title, number,
  release dates, ISBNs/identifiers, price, page count, publisher, links, whatever the spec
  returns and is meaningful). Entry points: items in the series Works tab, collection works
  lists, publisher/collections editions lists. Phone route; desktop page or adaptive layout.
- Deep links for `mangabaka.org` work and edition URLs if the site has them (check live).

### `feat/bulk-select-all`

Today series can only be selected inside a list scope (phone `library_list_detail_view.dart`,
desktop `desktop_library_main_part.dart` gates long press on `scoped != null`), and the only
action is "Remove from list". Decided: build a full selection mode.

- Selection mode on the main Library tabs (phone) and the unscoped desktop library, entered by
  long press (and a toolbar action on desktop), reusing the existing list-scope selection state
  and visuals rather than forking them. Rows/grid items and `DesktopSeriesTable` stay in sync.
- A floating contextual action bar (overlaid, never pushing the list): change status (with
  Completed + fill progress, `set_progress`), add to / remove from lists, change visibility
  (private/public), remove from library (confirm; ids only). Selected ids go out with
  `POST /v2/my/library/bulk` `series_ids` (≤100 per call; chunk larger selections, each chunk
  all-or-nothing, report partial failure clearly). Existing list-scope "Remove from list" keeps
  working and gains the same actions.
- "Select all N matching": offered only when every active local filter maps exactly to a
  `GET /v2/my/library/bulk/summary` / bulk filter param (type, status, content rating, state,
  list, priority, progress ranges, and whatever else maps one to one after reading
  `LibraryFilterHelper` against the spec). Never offered with a text search, publisher, genre or
  any other filter that does not map one to one. The user's content preferences are always sent.
  If the server's `matched` differs from the locally visible count, the action is hidden.
- A filter-target change sends `expected_count`; 409 shows "your library changed" and recounts.
  Delete is never sent with a filter target. After any write, trigger the normal library sync.
- The filter translation is decided from the spec and unit tested, never by probing an account.

### `feat/public-profiles`

- Public profile route for `/u/{username}`: `ProfileHeader` + block renderer for
  `stats_overview`, `activity_heatmap`, `activity_feed` (the activity widgets), `library_row`, `text`
  (markdown), `stack` (existing stack widgets), `split` (columns; stacked on phone portrait,
  side by side on landscape/desktop when width allows). Unknown block keys and non-ready states
  are skipped. Respect `layout_mode`.
- Entry points: stack author byline (`stacks_by`), deep link `mangabaka.org/u/{username}`
  (add to `deep_link_target.dart`), "View public profile" on your own profile header (renders
  your blocks from `GET /v2/my/profile/blocks`, including non-ready blocks with their state).

### `feat/profile-editor`

- Uses the `profile.write` scope and shared gate added with the profile header.
- Edit profile route (phone) / dialog or page (desktop), opened from your profile header:
  - Banner: upload (`file_picker`, PNG/JPEG/WebP/GIF/AVIF ≤15 MB, check size before upload,
    multipart `PUT /v2/my/profile/banner`), pick from a series' images (series search, then
    `/v1/series/{id}/images` grid; sends `banner_image_id`), reframe (4:1 frame editor with drag
    and zoom 10 to 300 writing `banner_frame` x/y/zoom), remove (`DELETE`, confirm first).
  - Bio (markdown, ≤2000, preview like the note editor) and links (≤5, http/https, ≤500 each).
  - Layout: list, add, remove, reorder blocks (≤20) using the catalog from
    `GET /v2/my/profile/blocks`, with per-type config forms driven by that catalog; saved with
    `PATCH /v2/my/profile` `layout` (replaces all blocks).
  - Save sends only changed fields; discard confirmation on leaving with changes.

## Account writes

Tests use fakes, and live checks during development are read-only GETs against public
endpoints. Every write the app makes is started by the user:

- `PATCH /v2/my/profile`, `PUT/DELETE /v2/my/profile/banner`: the profile only, one save at a
  time. An uploaded banner is gone once replaced or removed, so removal confirms first.
- `POST /v2/my/library/bulk` by `series_ids` (≤100 per call, chunked): status, lists,
  visibility, or removal (removal confirms and deletes progress, rating, notes and dates).
- `POST /v2/my/library/bulk` by filter target: up to 2500 entries, status/lists/visibility only,
  confirmed against the server count, refused with 409 if the count moved.

There is no undo API. Status, list and visibility changes are reversed by another bulk change;
a removal is not reversible, which is why it confirms with the count.

## Not fixed by this design

Widget structure, file splits, naming, exact copy (following the copy rules) and test layout.
Existing primitives are reused, never forked.
