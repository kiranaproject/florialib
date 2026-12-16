# GUI Toolkit (`floria-toolkit`)

`floria-toolkit` (`toolkit/`) provides native X11/XCB and EGL/GLES2 desktop windows, widgets, CSS theming, SVG icons, flex/grid layout containers, animations, and common dialogs in Object Pascal without requiring `floria-ftml` or `floriajs`.

---

## 1. Unit Organization

Applications can import the umbrella unit [`Floria.Toolkit`](../toolkit/src/main/pascal/floria.toolkit.pas) or specific subsystem units:

| Layer | Units | Responsibility |
|---|---|---|
| Application & Core Types | `Floria.Toolkit.App`, `Floria.Toolkit.Types`, `Floria.Toolkit.Font`, `Floria.Toolkit.Canvas` | `TFtApp` event loop singleton, X11 display/DPI metrics, typography, canvas bridge |
| Windowing & Backends | `Floria.Toolkit.Window`, `Floria.Toolkit.Backend.X11`, `Floria.Toolkit.Backend.XCB`, `Floria.Toolkit.Backend.EGL`, `Floria.Toolkit.Xdnd`, `Floria.Toolkit.GPU` | `TFtCustomWindow`, software XCB/XSHM and EGL/GLES2 presentation, XDnD drag-and-drop |
| Styling & Icons | `Floria.Toolkit.CSS`, `Floria.Toolkit.Theme`, `Floria.Toolkit.Theme.Data`, `Floria.Toolkit.Icons`, `Floria.Toolkit.Icons.Data` | `TFtStyleSheet` resolved-style cache, theme registry, generated SVG icon and CSS units |
| Widgets & Layouts | `Floria.Toolkit.Widget*` | Base `TFtWidget`, buttons, text inputs/areas, containers, scrollbars, selectors, trees, tables, flex/grid layouts |
| Dialogs & Animation | `Floria.Toolkit.Dialogs`, `Floria.Toolkit.Animation`, `Floria.Toolkit.Camera` | `TFtMessageDialog`, file dialogs, cubic-bezier transitions, timed ticks |

---

## 2. Application Lifecycle & Windows

`FtApp()` returns the global `TFtApp` controller managing X11 connection setup, timers (`SetTimer`), event filters (`RegisterEventFilter`), theme initialization, clipboard text (`ClipboardText`), and main loop execution (`Run()`, `ProcessEvents()`, `Quit()`).

`TFtCustomWindow` (backed by X11/XCB in `Floria.Toolkit.Backend.X11` and optional EGL in `Floria.Toolkit.Backend.EGL`, aliased as `TFtWindow` in `Floria.Toolkit.App`) provides:

- Dirty-rectangle invalidation and repaint coalescing (`Invalidate()`, `InvalidateRect()`, `Repaint()`).
- Window type metadata (`ftwtNormal`, `ftwtDialog`, `ftwtPopupMenu`, `ftwtDropdownMenu`, `ftwtTooltip`, `ftwtUtility`, `ftwtDock`, `ftwtDesktop`).
- Client-area / extended titlebar insets (`WindowControlsInset`, `OnControlsInsetChanged`).
- Drag-and-drop hooks (`OnDropEnter`, `OnDropOver`, `OnDropLeave`, `OnDropData`).

```pascal
program HelloToolkit;

uses
  Floria.Toolkit;

var
  Win: TFtWindow;
  Btn: TFtButton;
begin
  FtApp().Initialize();
  Win := TFtWindow.Create(480, 320, 'floria-toolkit');
  Btn := TFtButton.CreateBoundsWithCaption(Win, 24, 24, 140, 36, 'Close');
  Win.Show();
  FtApp().Run();
  Win := nil;
end.
```

---

## 3. CSS Theming & Bundled Resources

- **Stylesheet & Style Cache**: `TFtStyleSheet` (`Floria.Toolkit.CSS`) wraps `TCSSStyleResolver`, caches `:root` variable blocks across light/dark/state variants, and caches resolved `TFtWidgetStyle` records in an open-addressed hash table keyed by element type, id, classes, pseudo-class, inline CSS, and dark-mode state (`FtGetCssDarkMode()`). Loading or appending rules invalidates cached entries via an epoch bump.
- **Bundled Icons & Themes**: SVG assets and CSS theme files under `toolkit/src/main/resources/` are converted into pure Pascal units (`floria.toolkit.icons.data.pas`, `floria.toolkit.theme.data.pas`) by [`scripts/generate-toolkit-resources.py`](../scripts/generate-toolkit-resources.py) (`./build.sh res`). `TFtIconManager` (`FtIconManager()`) rasterizes SVG icons to `TFloriaImage` on demand via `Floria.SVG.*` and applies outline recoloring for dark mode.

---

## 4. Layout Containers & Batching

`Floria.Toolkit.Widget.Layouts` provides `TFtFlexBox` (`TFtHBox`, `TFtVBox`, `TFtFloatingBar`, `TFtSpacer`), `TFtGrid`, `TFtFormGrid`, and `TFtSizeGroup`:

- Layout-affecting setters on `TFtWidget` (`FlexGrow`, `FlexShrink`, `FlexBasis`, `AlignSelf`, `Margin*`, `GridColumn`, `GridRow`, `GridColSpan`, `GridRowSpan`, `SetGridCell`, `Visible`) notify parents through `MarkLayoutDirty()`.
- When updating multiple properties or adding groups of child widgets, bracket updates with `BeginLayoutUpdate()` and `EndLayoutUpdate()` to coalesce layout passes into one top-down recalculation on exit:

```pascal
Container.BeginLayoutUpdate();
try
  ChildA.FlexGrow := 1.0;
  ChildA.AlignSelf := ftasStretch;
  ChildB.Visible := False;
finally
  Container.EndLayoutUpdate();
end;
```

`TFtFormGrid.AddRow()` / `AddRowWidgets()`, `TFtFlexBox.AddSpacer()` / `AddSplitter()`, and `TFtFTMLHost` FTML property sync passes batch updates internally using this mechanism.

---

## 5. Building & Testing

```bash
# Generate icon/theme units, compile, and install floria-toolkit
pasbuild install -m floria-toolkit --compiler ~/.local/bin/blaise

# Run floria-toolkit unit tests
DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" \
  pasbuild test -m floria-toolkit --compiler ~/.local/bin/blaise
```
