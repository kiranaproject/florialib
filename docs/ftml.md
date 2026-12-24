# FTML Declarative Runtime (`floria-ftml`)

`floria-ftml` (`ftml/`) provides the optional declarative UI layer over `floria-toolkit`, powered by the standalone `floriajs` JavaScript engine. `floria-ftml` owns the complete FTML stack — AST (`Floria.FTML.AST`), parser (`Floria.FTML.Parser`), reactive item/binding runtime (`Floria.FTML.Types`, `Floria.FTML.Binding`, `Floria.FTML.Engine`), and toolkit widget bridge (`Floria.Toolkit.FTML`, `Floria.Toolkit.FTML.Res`). Core `floria-toolkit` applications remain decoupled from `floria-ftml` and do not require `floriajs` unless using FTML.

---

## 1. Units and Tooling

| Component | Path | Responsibility |
|---|---|---|
| `Floria.FTML.AST` | [`ftml/src/main/pascal/floria.ftml.ast.pas`](../ftml/src/main/pascal/floria.ftml.ast.pas) | Declarative component AST (`TFloriaFTMLComponent`, properties, signal declarations/handlers, imports) |
| `Floria.FTML.Parser` | [`ftml/src/main/pascal/floria.ftml.parser.pas`](../ftml/src/main/pascal/floria.ftml.parser.pas) | `TFloriaFTMLParser` (`class(TFloriaJSParser)`) parsing FTML components and header imports |
| `Floria.FTML.Types` | [`ftml/src/main/pascal/floria.ftml.types.pas`](../ftml/src/main/pascal/floria.ftml.types.pas) | `TFloriaFTMLItem` hierarchy, anchors, signals, built-in elements, binding/engine interfaces |
| `Floria.FTML.Binding` | [`ftml/src/main/pascal/floria.ftml.binding.pas`](../ftml/src/main/pascal/floria.ftml.binding.pas) | `TFloriaFTMLBinding`, `TFloriaFTMLBindingManager`, dependency tracking, AOT binding snippets |
| `Floria.FTML.Engine` | [`ftml/src/main/pascal/floria.ftml.engine.pas`](../ftml/src/main/pascal/floria.ftml.engine.pas) | `TFloriaFTMLEngine` document parsing, template imports, instantiation, binding setup, lifecycle |
| `Floria.Toolkit.FTML` | [`ftml/src/main/pascal/floria.toolkit.ftml.pas`](../ftml/src/main/pascal/floria.toolkit.ftml.pas) | `TFtFTMLHost`, `TFtFTMLWindow`, `TFtFTMLForm`, `TFtFTMLSignalBridge`, `ReadComponentRes`, `InitComponentRes`, plus re-exports of public `Floria.FTML.*` types |
| `Floria.Toolkit.FTML.Res` | [`ftml/src/main/pascal/floria.toolkit.ftml.res.pas`](../ftml/src/main/pascal/floria.toolkit.ftml.res.pas) | Process-wide embedded `.ftml` / `.js` / `.mjs` resource registry |
| `Floria.Toolkit.FTML.Embed` | [`tools/ftml-embed/src/main/pascal/floria.toolkit.ftml.embed.pas`](../tools/ftml-embed/src/main/pascal/floria.toolkit.ftml.embed.pas) | `TFtFTMLEmbedder` and `CompileFTMLToUnit()` code generator |
| `ftml_embed` CLI | [`tools/ftml-embed/src/main/pascal/ftml_embed.pas`](../tools/ftml-embed/src/main/pascal/ftml_embed.pas) | Generates Pascal resource units from `.ftml` and script inputs |

For core AST, parser, item, binding, and engine signatures, see [FTML Core API Reference](ftml-api.md).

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
  --bindings src/main/pascal/myapp.ui.pas \
  --bindings-unit MyApp.UI \
  --base-dir src/main/ftml \
  src/main/ftml/main.ftml src/main/ftml/logic.mjs
```

Generated resource units invoke `RegisterFTMLResource()` during `initialization` so `TFtFTMLForm` resolves the embedded bytes via `ReadComponentRes()` / `EmbeddedFTMLSource()`.

### Typed Widget Bindings (`--bindings`) and Published Event Auto-Wiring

Passing `--bindings <file.pas>` (`--bindings-unit <UnitName>`) makes `ftml_embed` parse each `@form` `.ftml` document (including imported `.ftml` component templates) and emit a `TFtFTMLForm` subclass named `<FormName>Base`:

- Overrides `GetDefaultDesignName()` to return the form's `@form` name.
- Declares typed `protected` fields and `public` read-only properties for every uniquely identified widget and `MenuItem` (for example `chkIncludeBlaiseUI: TFtCheckBox`, `pbProgress: TFtProgressBar`).
- Overrides `BindFTMLWidgets()` to populate all fields automatically after `LoadDesign()` / `ReadComponentRes()`, and clears them in `Destroy()`.

After `BindFTMLWidgets()`, `TFtFTMLForm` runs `BindPublishedEvents()` (`Host.BindPublishedEvents(Self)`), which uses Blaise's `MethodAddress` RTTI to connect widget events to `published` methods on the form:

- **Naming convention**: matches `<id><Suffix>`, `<CapitalizedId><Suffix>`, `On<CapitalizedId><Suffix>`, or `Handle<CapitalizedId><Suffix>`, where `<Suffix>` is `Click` (`TFtButton`, `TFtWindowButton`, `TFtMenuItem`), `Toggle` (`TFtToggleButton`), `Change` (`TFtCheckBox`, `TFtSwitch`, `TFtRadioButton`, `TFtTextInput`, `TFtTextArea`, `TFtSlider`, `TFtScrubber`, `TFtComboBox`), `Select` (`TFtSegmentedControl`, `TFtTreeView`, `TFtTable`, `TFtIconView`), `Submit` (`TFtTextInput`, `TFtUrlBar`), or `TabChange` (`TFtNotebook`).
- **Explicit handler property**: setting a string literal such as `onClick: "HandleAction"` or `onChange: "HandleSharedCheck"` in `.ftml` resolves that exact `published` method name (allowing multiple widgets to share one handler while leaving block handlers like `onClicked: { ... }` on the JavaScript runtime).

---

## 5. Building and Evolution

Ensure `floriajs` (`0.3.1-SNAPSHOT` or matching version) is installed in `~/.pasbuild/repository/` before compiling `floria-ftml`:

```bash
pasbuild install -m ftml
pasbuild test-compile -m ftml && DISPLAY=:0 ./ftml/target/TestRunner
```

Language and API details live in [FTML Core API Reference](ftml-api.md), and the QML-parity design specification is documented in [FTML QML-Parity Evolution Roadmap](ftml-qml-parity-roadmap.md).
