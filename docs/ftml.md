# FTML Declarative Runtime (`floria-ftml`)

`floria-ftml` (`ftml/`) provides an optional declarative UI layer over `floria-toolkit` powered by the external `floriajs` engine (`TFloriaFTMLEngine`, `TFloriaFTMLItem`). Core `floria-toolkit` applications remain decoupled from `floria-ftml` and do not require `floriajs` unless using FTML.

---

## 1. Units & Tooling

| Component | Path | Responsibility |
|---|---|---|
| `Floria.Toolkit.FTML` | [`ftml/src/main/pascal/floria.toolkit.ftml.pas`](../ftml/src/main/pascal/floria.toolkit.ftml.pas) | `TFtFTMLHost`, `TFtFTMLWindow`, `TFtFTMLForm`, `TFtFTMLSignalBridge`, `ReadComponentRes`, `InitComponentRes` |
| `Floria.Toolkit.FTML.Res` | [`ftml/src/main/pascal/floria.toolkit.ftml.res.pas`](../ftml/src/main/pascal/floria.toolkit.ftml.res.pas) | Process-wide embedded `.ftml` / `.js` / `.mjs` resource registry |
| `Floria.Toolkit.FTML.Embed` | [`tools/ftml-embed/src/main/pascal/floria.toolkit.ftml.embed.pas`](../tools/ftml-embed/src/main/pascal/floria.toolkit.ftml.embed.pas) | `TFtFTMLEmbedder` and `CompileFTMLToUnit()` code generator |
| `ftml_embed` CLI | [`tools/ftml-embed/src/main/pascal/ftml_embed.pas`](../tools/ftml-embed/src/main/pascal/ftml_embed.pas) | Generates Pascal resource units from `.ftml` and script inputs |

---

## 2. Host, Window, and Form Classes

- **`TFtFTMLHost` (`TFtContainer`)**: Embeddable widget container owning a `TFloriaFTMLEngine` instance. Calls `BuildWidgetTree` to instantiate native `Floria.Toolkit` widgets from parsed `TFloriaFTMLItem` trees, bridges widget events (`onClicked`, `onChanged`, etc.) into JS handlers via `TFtFTMLSignalBridge`, and synchronizes JS/FTML property changes in `SyncProperties()`.
- **`TFtFTMLWindow` (`TFtEGLWindow`)**: Window hosting a `TFtFTMLHost`, forwarding resize events (`SyncHostBounds`) and window-controls insets (`DoControlsInsetChanged`), and exposing `LoadString()`, `LoadFile()`, `Evaluate()`, `FindItem()`, `FindWidget()`, `FindMenuItem()`, `RegisterFunction()`, and `SyncProperties()`.
- **`TFtFTMLForm` (`TFtFTMLWindow`)**: Form class bound to a named `.ftml` design (`DesignName`), loading automatically via `AfterConstruction()` / `LoadDesign()`.

`BuildWidgetTree`, `FinishLoad`, and `SyncProperties` bracket container layout changes with `BeginLayoutUpdate()` / `EndLayoutUpdate()` and track scalar state (`LastText`, `LastX/Y/W/H`, `LastVisible`, `LastChecked`, `LastValue`, including `selectedIndex` on `TFtSegmentedControl`) to avoid redundant widget updates.

---

## 3. Design Resolution & Live Reload

`TFtFTMLForm.ResolveDesign` searches for design documents in this order:

1. Directory referenced by the `FTML_DESIGN_DIR` environment variable (useful for editing `.ftml` layouts without recompiling).
2. The executable directory (`<app>/<design>.ftml` or `<app>/design/<design>.ftml`).
3. Embedded documents registered in `Floria.Toolkit.FTML.Res` (`EmbeddedFTMLSource` / `EmbeddedFTMLSourceByPath`).

---

## 4. Resource Embedding (`tools/ftml-embed`)

Under Blaise, `.ftml` and script files are embedded as Pascal units rather than FPC `.res` files (`ftml_embed --res` exits with status `2` and instructs callers to emit a `.pas` unit). Applications either generate a Pascal resource unit with `ftml_embed` or use Blaise compile-time `{$EMBED}` / `{$EMBEDSTR}` directives directly:

```bash
ftml_embed --out src/main/pascal/myapp.res.pas \
  --unit MyApp.Res \
  --base-dir src/main/ftml \
  src/main/ftml/main.ftml src/main/ftml/logic.mjs
```

Generated units invoke `RegisterFTMLResource()` during `initialization` so `TFtFTMLForm` resolves the embedded bytes via `ReadComponentRes()` / `EmbeddedFTMLSource()`.

---

## 5. Building & Evolution

Ensure `floriajs` (`0.3.1-SNAPSHOT` or matching version) is installed in `~/.pasbuild/repository/` before compiling `floria-ftml`:

```bash
pasbuild install -m floria-ftml --compiler ~/.local/bin/blaise
DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" \
  pasbuild test -m floria-ftml --compiler ~/.local/bin/blaise
```

Planned component imports, repeaters, and animation extensions are specified in [FTML QML-Parity Evolution Roadmap](ftml-qml-parity-roadmap.md).
