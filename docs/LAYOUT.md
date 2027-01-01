# Layout

How the app adapts to phone portrait, phone landscape, tablets and desktop windows. Enforced by `layout_guard_test` and `responsive_guard_test` ([docs/TESTING.md](TESTING.md#guard-tests)) and exercised by the smoke sweep at every form factor.

**Planned, not there yet:** a `lib/core/layout/` folder with a `WidthClass` (compact under 600, wide from there), one `Breakpoints` file for the numbers below, and a width-based replacement for `prefersDialogSheet`. `DesktopLayout` moves there from `lib/desktop/`. The layout guard's message already names them. This page describes what the code has today. Code that still breaks a rule is listed in the guard baselines.

## Width classes

Layout is decided by **width, never orientation**. A phone turned sideways and a tablet held upright are about as wide as each other, and a desktop window is always "landscape", so orientation says nothing useful about how much room there is.

| Layout | Width | Typical device |
|---|---|---|
| Compact | under 600 | Phone in portrait |
| Wide | 600 and up | Phone in landscape, foldable, tablet in either orientation |
| Desktop layer | desktop OS and 1000 or wider | Windows, macOS, Linux window |

- When a widget's **own available width** decides its structure (a card, a grid, a body), use `DerivedLayoutBuilder` and compare with a named constant. This is the default.
- Only app chrome looks at the **window**: bottom navigation bar or rail, sheet or dialog.
- New code doesn't read the orientation (`MediaQuery.orientationOf`, `OrientationBuilder`). About a dozen older files still do, among them Library, News, Mix, the settings and the sheet or dialog decision.
- Tablets are mobile devices: they get the wide phone layout, never the desktop layer.

## Breakpoints

A width that changes a layout is a named constant next to the widget that uses it. A width of 300 or more written as a number in a comparison fails the layout guard. The main ones:

| Width | Where | Decides |
|---|---|---|
| 600 | `_tabletWidth` in `main_screen.dart` | navigation rail from here, if the user hasn't put the bar at the bottom |
| 1000 | `DesktopLayout.minWidth` | desktop layer on a desktop OS |
| 1100 | `_railMinWidth`, `_asideMinWidth` | desktop Home and News show their side column when the page beside the sidebar is this wide |
| 1180 | `DesktopTokens.sidebarAutoCollapseWidth` | desktop sidebar collapses below this |
| 560 | `showAdaptiveSheet` | max width of an adaptive dialog |
| 800 | `WidgetUtils.responsiveConstraint` | default max width of a list or form on a wide layout |
| 1400 | `_maxContentWidth` in the series detail | max width of a detail page |

- Prefer measuring over a threshold. `BesideOrBelow` puts a label and its control side by side when they fit, and `FitOrElse` swaps a control for a compact one when it doesn't. Neither needs a number.
- Sizes are not breakpoints: how wide a desktop panel or sidebar is stays in `DesktopTokens`.

## Screen structure

A screen with more than one layout is split by responsibility, as Activity is:

```text
features/activity/screens/activity_screen.dart        route, controller, state; picks a body
features/activity/widgets/activity_feed_view.dart     phone and tablet
desktop/screens/activity/desktop_activity_page.dart   desktop layer
```

```dart
@override
Widget build(BuildContext context) {
  if (DesktopLayout.isActive(context)) {
    return DesktopActivityPage(controller: _controller, title: title);
  }
  return Scaffold(body: ActivityFeedView(controller: _controller));
}
```

- **The screen owns all state.** Turning a phone or resizing a window switches bodies, so anything that must survive (controllers, text, selection, scroll position) lives in the screen or its controller, never in a body.
- **Bodies never fetch.** They render what the controller holds and call its methods. Phone and desktop share one controller, so loading, paging and error handling exist once.
- **No separate wide body is needed** when the wide layout is just the compact one with more room. It then sits centred inside `WidgetUtils.responsiveConstraint` and doesn't stretch edge to edge.
- **A wide body is for real structure**: two panes, a side column, a grid that gains columns.

## Desktop layer

- `DesktopLayout.isActive(context)` is true on a desktop OS when the window is at least 1000 wide. Below `DesktopLayoutScope` it only notifies when that answer flips.
- The main window can't get smaller than 1000×700 on Windows and 1064×700 on macOS and Linux.
- `DesktopShell` hosts the top-level pages through `ActivePageStack`. Pushed routes are feature screens that pick a desktop body.
- Desktop pages and bodies live in `lib/desktop/`. They reuse feature controllers, services and widgets, and never copy them.
- Desktop list rows and their header share `DesktopSeriesTable` sizing; change both or neither.
- A new desktop page or route joins the shell and routes sweeps in `test/responsive/`.

## Sheets, dialogs and forms

- `prefersDialogSheet(context)` is the one decision: a dialog in the desktop layer and in landscape, a sheet or page otherwise. `showAdaptiveSheet` and `showAdaptiveForm` use it; new code doesn't decide this itself.
- `showAdaptiveSheet` opens a bottom sheet or a dialog of at most 560 wide. A sheet holds choices, toggles and links.
- On a phone held upright, a text field never goes in a bottom sheet, because the keyboard resizes the viewport the sheet is anchored to. `showAdaptiveForm` opens the form as its own route there and as a dialog otherwise. With `tall: true`, for a multi-line field, it is a page in phone landscape too.
- A toolbar or field that appears on selection floats over the content. It never pushes the list down.

## Insets

- A phone in landscape has its notch on one side. Wide layouts keep content and the navigation rail inside `SafeArea` on the left and right too.
- The `Scaffold` strips the keyboard inset from its body's `MediaQuery`. A widget below it that must clear the keyboard reads the view's insets.

## Resize rules

Windows can't finish a resize step until Flutter draws a frame at the new size, so per-frame build and layout cost is felt directly as lag. `responsive_guard_test` enforces these over all of `lib/`:

| Don't | Do | Why |
|---|---|---|
| `IndexedStack`, `Offstage` | `ActivePageStack` | hidden children are laid out every frame |
| `LayoutBuilder`, `SliverLayoutBuilder` | `DerivedLayoutBuilder` / `DerivedSliverLayoutBuilder` | rebuilds its subtree every frame of a resize; the derived builder rebuilds only when its decision changes |
| `MediaQuery.of(context)` | `MediaQuery.sizeOf`, `paddingOf`, `textScalerOf`, `devicePixelRatioOf` | depends on every aspect of the window |
| `memCacheWidth` from a live width | `WidgetUtils.decodeWidth` or a fixed width | re-decodes the image whenever the width moves |
| `ImageFiltered`, `BackdropFilter` | a downsampled image | re-rasterised every frame the area resizes |
| `IntrinsicHeight`, `IntrinsicWidth` | a real size budget | lays the subtree out twice |
| `shrinkWrap: true` | slivers | lays out every item of the list |
| `AnimatedContainer` with a computed size | a `SizedBox` outside it | animates on every frame the size follows the window |
| `AnimatedSize` | change the size at once | animates on every frame its child follows the window |

- Nothing overflows at the 1000×700 minimum window.
- After a layout change on desktop, check `test/responsive/resize_budget_test.dart`.
- `ClipRect` around a `Flex` does not stop its overflow error; only a real size budget or a `Flexible` does.

## Excusing a guard hit

A justified exception carries a comment within three code lines above the hit, naming the rule and the reason:

```dart
// responsive-ok: one-off measurement of a fixed-size dialog, never resized
```

Layout rules use `// layout-ok: <why>`. An exception is agreed in the pull request, not added to get CI green.
