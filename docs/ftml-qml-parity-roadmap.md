# FTML QML-Parity Evolution Roadmap

This specification defines the staged engineering plan to expand Floria Toolkit Markup Language (`florialib/ftml`: `Floria.FTML.*` and `Floria.Toolkit.FTML*`) toward QML-level declarative UI composition, component encapsulation, data-driven instantiation, and animation support on top of the ES module system and bytecode VM in `floriajs`.

> [!NOTE]
> As of `florialib` `0.5.0-SNAPSHOT` and `floriajs` `0.3.1-SNAPSHOT`, all FTML AST, parser, binding, and engine units (`Floria.FTML.AST`, `Floria.FTML.Parser`, `Floria.FTML.Types`, `Floria.FTML.Binding`, `Floria.FTML.Engine`) reside inside `florialib/ftml` (`floria-ftml`). `floriajs` provides the standalone JavaScript engine, lexer, `TFloriaJSParser` base class, ES module registry, compiler, and bytecode VM.

---

## Current Baseline

The pipeline splits responsibilities between `floriajs` (JavaScript lexer, base parser, ES module execution, compiler, and bytecode VM) and `floria-ftml` (FTML AST/parser, reactive runtime, resource bundling, and widget instantiation):

| Layer | File / Unit | Current Capability | Current Limit |
|---|---|---|---|
| Parser | `floria.ftml.parser.pas` (`TFloriaFTMLParser`: `ParseFTMLComponent`, `ParseFTMLBody`) | Single root component, nested child components, `id`, dotted properties, `property <type> <name>: <expr>`, `on*` / `*.on*` signal blocks, `function` declarations | Historical baseline prior to Phases 1–5; Phases 1–5 are implemented in `florialib/ftml` |
| ES Modules | `floria.js.module.pas`, `floria.js.core.pas` (`SetModuleLoader`, `EvaluateModule`, `TDynamicImporter`, `import.meta`) | ES module records, live bindings, namespace objects, dynamic `import()`, `with` import attributes | Wired into `TFloriaFTMLEngine` in `florialib/ftml` |
| FTML Engine | `floria.ftml.engine.pas` (`TFloriaFTMLEngine`), `floria.ftml.binding.pas` (`TFloriaFTMLBindingManager`) | Bytecode-compiled reactive bindings (`MaxCascadeDepth = 100`), AOT snippets, dependency tracking, `Component.onCompleted`, `<prop>Changed`, semantic `anchors.*` | Implemented in `florialib/ftml` |
| Toolkit Bridge | `floria.toolkit.ftml.pas` (`TFtFTMLHost`, `TFtFTMLWindow`, `TFtFTMLForm`, `TFtFTMLSignalBridge`) | Static tree build in `BuildWidgetTree`, scalar updates in `SyncProperties`, signal forwarding, `FTML_DESIGN_DIR` override | No runtime child widget creation/removal after initial load; no animation loop or JS timer/microtask pump integration |
| Embedder | `floria.toolkit.ftml.embed.pas` (`TFtFTMLEmbedder`), `tools/ftml-embed/src/main/pascal/ftml_embed.pas` | Bundles `.ftml` designs into `.res` archives or Pascal units registered in `Floria.Toolkit.FTML.Res` | Bundles standalone form files via `ReadComponentRes`; does not package or resolve relative `.ftml`/`.js`/`.mjs` module imports |

Real application layouts reflect these limits directly: for example, `configsama/src/main/ftml/configsama.ftml` currently spans `4,318` lines in a single file because repeating settings cards and rows cannot be extracted into parameterized `.ftml` components or generated from JS arrays.

---

## Target Architecture

```
┌────────────────────────────────────────────────────────────────────────┐
│ FTML Document (.ftml)                                                  │
│   import "./SettingCard.ftml"                                          │
│   import * as ThemeLogic from "./theme_logic.mjs"                      │
├─────────────────────────────┬──────────────────────────────────────────┤
│                             ▼                                          │
│              floriajs (Parser, Module Registry, VM)                    │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ TFloriaJSContext + TFloriaJSModuleLoader                         │  │
│  │   • Resolves .js/.mjs modules alongside .ftml component units    │  │
│  │   • Evaluates ES module exports and feeds FTML lexical scopes    │  │
│  │   • Compiles bindings, Component templates, and signal handlers  │  │
│  └──────────────────────────┬───────────────────────────────────────┘  │
│                             ▼                                          │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ TFloriaFTMLEngine + Binding Manager                              │  │
│  │   • Component-scoped IDs, property aliases, custom signals       │  │
│  │   • Incremental child lifecycle (add/remove) for Repeater/Loader │  │
│  │   • State/Transition/Behavior interception on property writes    │  │
│  └──────────────────────────┬───────────────────────────────────────┘  │
├─────────────────────────────┼──────────────────────────────────────────┤
│                             ▼                                          │
│              floria-ftml (Host Bridge & Resource Registry)             │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ TFtFTMLHost + ReadComponentRes / FTML_DESIGN_DIR                 │  │
│  │   • Unified dev/embedded asset loader for .ftml and .js/.mjs     │  │
│  │   • Incremental widget mount/unmount and relayout on mutations   │  │
│  │   • Frame tick integration: JS timers, Promise jobs, animations  │  │
│  └──────────────────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────────────┘
```

---

## Phased Feature Roadmap

### Phase 1: Multi-File Imports and JS Module Integration

Enable splitting large FTML layouts into reusable files and importing logic modules through the `floria.js.module.pas` infrastructure.

1. **Header `import` grammar (`floria.js.parser.pas`)**
   - Add `ParseFTMLUnit()` (or extend `ParseFTMLComponent()`) to collect zero or more header `import` statements before the root `ComponentType { ... }` block.
   - Support FTML component imports (`import "./Card.ftml"`, `import "./widgets" as Widgets`) and JS module imports (`import * as Utils from "./utils.js"`, `import { clamp } from "./math.mjs"`).
   - Store parsed `ImportEntries` directly on the FTML document AST node alongside `FRootAST`.

2. **Unified module and component resolution (`floria.ftml.engine.pas`, `floria.toolkit.ftml.pas`)**
   - Expose a resource loader hook on `TFloriaFTMLEngine` mirroring `TFloriaJSModuleLoader` so `.ftml` and `.js`/`.mjs` paths resolve relative to the referring file path.
   - Wire `TFtFTMLHost` to a two-tier resolver: check `FTML_DESIGN_DIR` (or executable directory) first for hot reload during development, then fall back to `Floria.Toolkit.FTML.Res` embedded entries.
   - Route JS `import` entries through `FContext.SetModuleLoader` and `EvaluateModule`, then bind imported identifiers/namespaces in the FTML document root environment (`FRootEnv`) before evaluating property bindings.
   - Extend `TFtFTMLEmbedder` (`floria.toolkit.ftml.embed.pas`) and `ftml_embed` to register relative `.ftml` component templates and `.js`/`.mjs` assets alongside `@form` entrypoints.

3. **File-backed component instantiation (`TFloriaFTMLTemplate`)**
   - Register imported `.ftml` ASTs as instantiated component definitions within the importing document scope so `<Card { title: "Network"; }>` instantiates the subcomponent root, evaluates its internal bindings in its own environment, and exposes root properties to the caller.

---

### Phase 2: Component Encapsulation and Property Model

Prevent ID collisions across multi-file components and give reusable FTML files QML-equivalent public APIs.

1. **Component-scoped IDs (`floria.ftml.engine.pas`)**
   - Isolate `id:` registrations to the owning component definition scope instead of publishing nested subcomponent IDs into `FContext.GlobalEnv`.
   - Preserve document-root `FindItemById` compatibility while preventing two instances of the same imported component from overwriting each other's ID bindings.

2. **`property alias` (`floria.ftml.binding.pas`, `floria.ftml.types.pas`)**
   - Parse `property alias <name>: <targetItem>.<targetProp>` inside `ParseFTMLBody`.
   - Implement getter/setter forwarding and change-notification bridging (`on<Name>Changed`) so reading or binding to an outer component property mirrors the inner child property bidirectionally.

3. **Custom `signal` declarations (`floria.js.parser.pas`, `floria.ftml.types.pas`)**
   - Parse `signal <name>([<type> <argName>, ...])` inside `ParseFTMLBody`.
   - Register a callable JS function on the item (`item.<name>(...)`) that packages positional arguments and calls `EmitSignal`, triggering any attached `on<Name>` handler.

4. **Typed properties, `readonly`, `required`, and `default property`**
   - Retain the parsed `<type>` in `property <type> <name>: <expr>` (`int`, `real`, `bool`, `string`, `color`, `var`, `list`) and perform deterministic coercion on assignment instead of ignoring the type token.
   - Enforce `readonly property` against external writes after initialization and fail `LoadString`/`LoadFile` cleanly via `FLastError` when a `required property` is omitted by the caller.
   - Support `default property` (commonly `default property alias content: container.children`) so child blocks inside `<MyCard> Label { ... } </MyCard>` populate the designated slot automatically.

---

### Phase 3: Data-Driven Instantiation and Dynamic Widget Trees

Replace hand-unrolled repetitive markup with declarative templates, loaders, and model-driven repeaters backed by live widget synchronization.

1. **Incremental widget tree updates (`floria.toolkit.ftml.pas`)**
   - Add child-inserted and child-removed hooks from `TFloriaFTMLItem` into `TFtFTMLHost`.
   - Update `TFtFTMLHost` to call `BuildWidgetTree` on newly instantiated subtrees, dispose removed native `TFtWidget` instances, unregister their `FBindings` / `TFtFTMLSignalBridge` entries, and trigger parent `UpdateLayout()`.

2. **Inline `Component` and `Loader` elements**
   - Implement `Component { ... }` as a deferred template item storing an uninstantiated `TFloriaFTMLComponent` subtree with `createObject(parent, initialProps)`.
   - Implement `Loader { source; sourceComponent; active; item; status; onLoaded: ... }` to load/unload subtrees dynamically (enabling lazy-loaded tabs and conditional sections without allocating hidden widgets upfront).

3. **`Repeater`, `ListModel`, and `ListView` delegates**
   - Implement `Repeater { model: ...; delegate: ... }` accepting an integer count, a JS array, or a `ListModel` (`append`, `insert`, `remove`, `clear`, `setProperty`).
   - Instantiate one delegate subtree per model entry inside a child lexical scope exposing `index` and `modelData` (or role names), and react to array/model updates to add, update, or remove generated children cleanly.
   - Extend `floria.toolkit.ftml.pas` list containers (`TFtTable`, `TFtIconView`, `TFtTreeView`, `TFtFlexBox`) to bind item sources to JS models or FTML delegates.

---

### Phase 4: Timers, Event Loop Integration, and Animations

Connect FTML runtime scheduling with the `floria-toolkit` animation/event loop and `floria.js.timers.pas`.

1. **Event-loop microtask and JS timer pump (`floria.toolkit.ftml.pas`, `floria.toolkit.app.pas`)**
   - Connect `TFtFTMLHost` to a host tick hook (when attached to an ancestor `TFtCustomWindow` / `TFtApp` timer) to drain pending `Promise` microtasks and advance active timers in `floria.js.timers.pas`.
   - Add a declarative `Timer { interval; running; repeat; triggeredOnStart; onTriggered: { ... } }` component wrapping host tick scheduling cleanly with automatic cleanup when destroyed or reloaded.

2. **Declarative animations and `Behavior`**
   - Implement `NumberAnimation`, `ColorAnimation`, `PauseAnimation`, `SequentialAnimation`, and `ParallelAnimation` using interpolation curves in `Floria.Toolkit.Animation`.
   - Support `Behavior on <property> { <Animation> }` so reactive property updates interpolate across frames into the target `TFtWidget` without breaking existing FTML property bindings.

3. **`State`, `PropertyChanges`, and `Transition`**
   - Implement `states: [ State { name: "..."; PropertyChanges { target: ...; ... } } ]` and `transitions: [ Transition { from: ...; to: ...; <Animation> } ]`.
   - Track original property values and suspended bindings when entering a named state, and restore them automatically when returning to the default state (`""`).

---

### Phase 5: Reactive Ergonomics and Two-Way Widget Parity

Close remaining ergonomics gaps between Pascal host code and declarative FTML markup.

1. **`Connections` and conditional `Binding` elements**
   - Add `Connections { target: ...; onSomeSignal: { ... } }` for subscribing to signals emitted by ancestor items, imported controllers, or Pascal host-registered objects (`RegisterFunction` / host singletons).
   - Add `Binding { target: ...; property: ...; value: ...; when: ... }` so conditional overrides restore the underlying expression when `when` becomes `false`, rather than permanently detaching the prior binding.

2. **Bidirectional `TFtWidget` sync completeness**
   - Audit all widget types handled in `TFtFTMLSignalBridge` and `SyncProperties` so user-editable properties (`text`, `checked`, `value`, `currentIndex`, `activeTab`, `splitRatio`, window `width`/`height`) synchronize reliably back to `TFloriaFTMLItem` without feedback loops.
   - Ensure `SetPropertyFromHost` / widget sync preserves active outgoing bindings when appropriate and emits `<prop>Changed` cleanly.

---

## Verification Criteria per Phase

- **Parser, AST, engine, and lifetime tests (`floria-ftml`)**: Unit tests in `florialib/ftml/src/test/pascal/floria.ftml.test.pas` covering `TFloriaFTMLParser`, `import`, `alias`, `signal`, `required`, `default property`, `State`, `Behavior`, `Component`, `Repeater`, `Loader`, and reload/reclamation lifecycles.
- **Toolkit integration & layout tests (`floria-ftml`)**: Tests in `florialib/ftml/src/test/pascal/TestRunner.pas` verifying relative resource resolution (`FTML_DESIGN_DIR` override and `Floria.Toolkit.FTML.Res` fallback), dynamic widget insertion/removal, `Repeater` relayout inside `TFtFlexBox`/`TFtGrid`, and animation tick updates.
- **Application pilot refactoring**: Validate Phase 1–3 by splitting `configsama/src/main/ftml/configsama.ftml` into modular `.ftml` components, JS data models, and `Repeater` cards with identical runtime layout behavior.
