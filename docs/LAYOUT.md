# Layout

How the app adapts to phone portrait, phone landscape, tablets and desktop windows. Enforced by `layout_guard_test` and `responsive_guard_test` ([docs/TESTING.md](TESTING.md#guard-tests)) and exercised by the smoke sweep at every form factor.

`lib/core/layout/` (`Breakpoints`, `WidthClass`, `prefersDialog`, and `DesktopLayout` moved from `lib/desktop/`) arrives with the layout refactor. Until then, code that predates these rules is listed in the guard baselines.

## Width classes

Layout is decided by **width, never orientation**. A phone turned sideways and a tablet held upright are about as wide as each other, and a desktop window is always "landscape", so orientation says nothing useful about how much room there is.

| Class | Width | Typical device |
|---|---|---|
| `WidthClass.compact` | under 600 | Phone in portrait |
| `WidthClass.wide` | 600 and up | Phone in landscape, foldable, tablet in either orientation |
| Desktop layer | desktop OS and 1000 or wider | Windows, macOS, Linux window (the minimum window is 1000×700) |

- `WidthClass.fromWidth(double)` classifies a width. Use it inside `DerivedLayoutBuilder` when a widget's **own available width** decides its structure: a card, a grid, a body. This is the default.
- `WidthClass.of(context)` classifies the **window**. Only app chrome uses it: bottom navigation bar or rail, sheet or dialog.
- Orientation (`MediaQuery.orientationOf`, `OrientationBuilder`) is not read outside `lib/core/layout/`.
- Tablets are mobile devices: they get the wide phone layout, never the desktop layer.

## Breakpoints

Every width that changes a layout is a named constant in `lib/core/layout/breakpoints.dart`, with its reason. A width literal in a comparison anywhere else fails the layout guard.

| Constant | Value | Decides |
|---|---|---|
| `Breakpoints.compact` | 600 | compact below, wide from here |
| `Breakpoints.desktop` | 1000 | desktop layer on a desktop OS |
| `Breakpoints.sidebarCollapse` | 1180 | desktop sidebar collapses below this |
| `Breakpoints.desktopAside` | 1100 | a desktop page shows its side column from here |
| `Breakpoints.contentList` | 800 | max width of a list or form on a wide layout |
| `Breakpoints.contentDetail` | 1400 | max width of a detail page |
| `Breakpoints.dialog` | 560 | max width of an adaptive dialog |

- Prefer measuring over a threshold. `BesideOrBelow` puts a label and its control side by side when they fit, and `FitOrElse` swaps a control for a compact one when it doesn't. Neither needs a number.
- A component that really needs its own threshold gets a named constant here, such as `Breakpoints.stackEditorSplit`, not a literal in the widget.
- Sizes are not breakpoints: how wide a panel or sidebar is stays in `DesktopTokens`.

## Screen structure

A screen with more than one layout is split by responsibility:

```text
features/browse/screens/mix_screen.dart             route, controller, state; picks a body
features/browse/widgets/mix/mix_compact_body.dart   phone portrait
features/browse/widgets/mix/mix_wide_body.dart      only if the wide layout differs structurally
desktop/screens/browse/desktop_mix_body.dart        only if desktop differs from wide
```

```dart
@override
Widget build(BuildContext context) {
  if (DesktopLayout.isActive(context)) {
    return DesktopMixBody(controller: _controller);
  }
  return DerivedLayoutBuilder<WidthClass>(
    derive: (constraints) => WidthClass.fromWidth(constraints.maxWidth),
    builder: (context, widthClass) => switch (widthClass) {
      WidthClass.compact => MixCompactBody(controller: _controller),
      WidthClass.wide => MixWideBody(controller: _controller),
    },
  );
}
```

- **The screen owns all state.** Turning a phone switches between compact and wide, so anything that must survive (controllers, text, selection, scroll position) lives in the screen or its controller, never in a body.
- **Bodies never fetch.** They render what the controller holds and call its methods. Phone and desktop share one controller, so loading, paging and error handling exist once.
- **No wide body is needed** when the wide layout is just the compact one with more room. The compact body then sits centred inside `Breakpoints.contentList` or `Breakpoints.contentDetail`, and doesn't stretch edge to edge.
- **Wide bodies are for real structure**: two panes, a side column, a grid that gains columns.

## Desktop layer

- `DesktopLayout.isActive(context)` is true on a desktop OS when the window is at least 1000 wide. Below `DesktopLayoutScope` it only notifies when that answer flips.
- `DesktopShell` hosts the top-level pages through `ActivePageStack`. Pushed routes are feature screens that pick a desktop body.
- Desktop pages and bodies live in `lib/desktop/`. They reuse feature controllers, services and widgets, and never copy them.
- Desktop list rows and their header share `DesktopSeriesTable` sizing; change both or neither.
- A new desktop page or route joins the shell and routes sweeps in `test/responsive/`.

## Sheets, dialogs and forms

- `prefersDialog(context)` (desktop layer or a wide window) is the one decision. `showAdaptiveSheet` and `showAdaptiveForm` use it; nothing re-derives it locally.
- `showAdaptiveSheet` opens a bottom sheet on compact and a dialog (at most `Breakpoints.dialog` wide) otherwise. A sheet holds choices, toggles and links.
- On compact, a text field never goes in a bottom sheet, because the keyboard resizes the viewport the sheet is anchored to. `showAdaptiveForm` opens the form as its own route on compact and as a dialog otherwise, where a short field is fine.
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

- Nothing overflows at the 1000×700 minimum window.
- After a layout change on desktop, check `test/responsive/resize_budget_test.dart`.
- `ClipRect` around a `Flex` does not stop its overflow error; only a real size budget or a `Flexible` does.

## Excusing a guard hit

A justified exception carries a comment within three code lines above the hit, naming the rule and the reason:

```dart
// responsive-ok: one-off measurement of a fixed-size dialog, never resized
```

Layout rules use `// layout-ok: <why>`. An exception is agreed in the pull request, not added to get CI green.
