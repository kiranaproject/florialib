# FTML Core API Reference

The core FTML runtime in `floria-ftml` spans five units built on top of `floriajs`:

| Unit | Path | Contents |
| :--- | :--- | :--- |
| `Floria.FTML.AST` | [`ftml/src/main/pascal/floria.ftml.ast.pas`](../ftml/src/main/pascal/floria.ftml.ast.pas) | `TFloriaFTMLComponent`, `TFloriaFTMLProperty`, `TFloriaFTMLPropFlags`, `TFloriaFTMLSignal`, `TFloriaFTMLSignalDecl`, `TFloriaFTMLImportEntry` |
| `Floria.FTML.Parser` | [`ftml/src/main/pascal/floria.ftml.parser.pas`](../ftml/src/main/pascal/floria.ftml.parser.pas) | `TFloriaFTMLParser` (`class(TFloriaJSParser)`), `ParseFTMLComponent()` |
| `Floria.FTML.Types` | [`ftml/src/main/pascal/floria.ftml.types.pas`](../ftml/src/main/pascal/floria.ftml.types.pas) | `TFloriaFTMLItem` hierarchy, properties, anchors, anchor lines, signals, built-in elements, binding/engine interfaces |
| `Floria.FTML.Binding` | [`ftml/src/main/pascal/floria.ftml.binding.pas`](../ftml/src/main/pascal/floria.ftml.binding.pas) | `TFloriaFTMLBinding`, `TFloriaFTMLBindingManager`, AOT snippet fast path |
| `Floria.FTML.Engine` | [`ftml/src/main/pascal/floria.ftml.engine.pas`](../ftml/src/main/pascal/floria.ftml.engine.pas) | `TFloriaFTMLEngine` (document parse, template imports, instantiation, binding setup, lifecycle) |

Public FTML types are re-exported by `Floria.Toolkit.FTML`. For toolkit widget hosting (`TFtFTMLHost`, `TFtFTMLWindow`, `TFtFTMLForm`), resource embedding, and syntax overview, see [FTML Declarative Runtime](ftml.md).

## `TFloriaFTMLParser`

`TFloriaFTMLParser` subclasses `TFloriaJSParser` from `floria.js.parser` to parse FTML component trees while reusing the JavaScript lexer, expression parser, statement parser, and ES module import parser.

```pascal
type
  TFloriaFTMLParser = class(TFloriaJSParser)
  public
    function ParseFTMLComponent(): TFloriaFTMLComponent;
  end;
```

- Construct with `TFloriaFTMLParser.Create(ASource)` or `TFloriaFTMLParser.Create(ALexer)`.
- `ParseFTMLComponent()` parses optional header `import` statements (`.ftml` templates, directories, or `.js`/`.mjs` ES modules) followed by one root component block.
- Parse errors accumulate in `Errors`; inspect `HasErrors()`, `GetErrorCount()`, and `GetError(i)` before instantiating the AST.

## `TFloriaFTMLEngine`

```pascal
constructor Create(AContext: TFloriaJSContext = nil);
destructor Destroy(); override;

function  GetVM(): TFloriaJSVM;
function  GetCompiler(): TFloriaJSCompiler;

procedure RegisterComponentType(const ATypeName: string; AClass: TFloriaFTMLItemClass);
function  CreateItem(const ATypeName: string): TFloriaFTMLItem;

function  LoadString(const AFTMLSource: string; const ASourceName: string = ''): TFloriaFTMLItem;
function  LoadFile(const AFileName: string): TFloriaFTMLItem;

function  FindItemById(const AId: string): TFloriaFTMLItem;
function  Evaluate(const AScript: string): TFloriaJSValue;
procedure ReleaseValue(const AValue: TFloriaJSValue);
function  HasErrors(): Boolean;

property JSContext: TFloriaJSContext read FContext;
property BindingManager: TFloriaFTMLBindingManager read FBindingManager;
property Root: TFloriaFTMLItem read FRootItem;
property LastError: string read FLastError;
```

- `Create(nil)` creates and owns a private `TFloriaJSContext`. Pass an existing context to share globals, bytecode compiler, VM, and native functions with the host.
- Built-in registered types include `Item`, `Rectangle`, `Container`, `Panel`, `Text`, `Button`, `TextInput`, `Column`, `Row`, `FlexBox`, `Grid`, `Component`, `Loader`, `Repeater`, `ListModel`, `Timer`, `Connections`, `Binding`, `State`, `PropertyChanges`, `Transition`, `Behavior`, and animation types.
- `LoadString` releases the previous document, parses with `TFloriaFTMLParser`, resolves header `.ftml`/`.js` imports, instantiates items, compiles reactive bindings, resolves layout and anchors, and emits completion signals (`Component.onCompleted` / `FTML.onCompleted`).
- `FindItemById` checks the document ID registry first, then traverses the item tree.
- `Evaluate` parses, compiles to bytecode, and executes a script in the document root environment (`Root`'s parent), or the context global environment when no document is loaded. Object results are pinned; pass them to `ReleaseValue` when done.

## `TFloriaFTMLItem`

Base class for every runtime FTML element (inherits `TFloriaJSObject` from `floria.js.value`).

### Hierarchy and lookup

```pascal
procedure AddChild(AChild: TFloriaFTMLItem);
procedure RemoveChild(AChild: TFloriaFTMLItem);
function  ChildCount(): Int32;
function  GetChild(AIndex: Int32): TFloriaFTMLItem;
function  FindById(const AId: string): TFloriaFTMLItem;
function  FindChild(const AName: string): TFloriaFTMLItem;
```

### Properties and reactive notifications

```pascal
function  GetProperty(const AName: string): TFloriaJSValue; override;
function  GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue; override;
procedure SetProperty(const AName: string; const AValue: TFloriaJSValue); override;
procedure SetPropertyFromBinding(const AName: string; const AValue: TFloriaJSValue);
function  HasProperty(const AName: string): Boolean; override;

function  DefineProperty(const AName: string; const ADefault: TFloriaJSValue): Int32;
function  GetPropertyAsNumber(const AName: string; ADefault: Float64 = 0.0): Float64;
function  GetPropertyAsString(const AName: string; const ADefault: string = ''): string;
function  GetPropertyAsBoolean(const AName: string; ADefault: Boolean = False): Boolean;
```

- `SetProperty` detaches any active binding on that property before writing. `SetPropertyFromBinding` writes while preserving the binding.
- Property changes emit `<name>Changed` and notify `BindingManager`. Geometry and `anchors.*` writes trigger dependent anchor resolution.
- `GetProperty` resolves `id`, `parent`, `children`, anchor lines (`left`, `right`, `top`, `bottom`, `horizontalCenter`, `verticalCenter`, `baseline`), and `Layout.*` aliases before stored properties.

### Signals

```pascal
procedure AddSignalHandler(const ASignalName: string; AHandler: TFloriaJSStmtNode);
function  EmitSignal(const ASignalName: string;
  const AArgs: array of TFloriaJSValue): TFloriaJSValue; overload;
function  EmitSignal(const ASignalName: string): TFloriaJSValue; overload;
```

- Signal names normalize between `clicked` and `onClicked`.
- Handler statements compile lazily to `TFloriaJSBytecode` on first dispatch and cache the compiled chunk.

### Anchors and layout accessors

- Common visual properties: `X`, `Y`, `Width`, `Height`, `Visible`, `Opacity`.
- Anchor methods: `ResolveAnchors()`, `HasAnchors()`, `DetachAnchors()`.
- Anchor lines: `TFloriaFTMLAnchorLine` (`Item`, `Edge: TFloriaAnchorEdge`).
- Flex/grid child properties: `FlexGrow`, `FlexShrink`, `FlexBasis`, `AlignSelf`, `GridColumn`, `GridRow`, `ColSpan`, `RowSpan`.

## `TFloriaFTMLBinding` and `TFloriaFTMLBindingManager`

- `TFloriaFTMLBinding` compiles its expression AST once at creation. Simple property arithmetic and lookups lower to an AOT postfix snippet (`TFloriaFTMLSnippetKind`) that evaluates without entering a VM frame; general JavaScript expressions compile to a cached `TFloriaJSBytecode` chunk.
- `TFloriaFTMLBindingManager` implements `IFloriaFTMLBindingManager`, maintains the active evaluation stack for automatic dependency recording, detects direct self-recursion, and caps cascaded updates at `MaxCascadeDepth` (default `100`).

## Interfaces and ownership

```pascal
IFloriaFTMLBindingManager = interface
  procedure RecordPropertyRead(AItem: TObject; const APropName: string);
  procedure NotifyPropertyChanged(AItem: TObject; const APropName: string);
  procedure RemoveBindingsForTarget(ATargetItem: TObject;
    const ATargetProperty: string = '');
end;

IFloriaFTMLEngineContext = interface
  function GetVM(): TFloriaJSVM;
  function GetCompiler(): TFloriaJSCompiler;
end;
```

- Under Blaise ARC, release engine and AST references by assigning `nil` when early teardown is needed.
- Items are owned by the document rather than the JS heap (`HeapOwned = False`).
- During reload or engine teardown, `TFloriaFTMLEngine` releases bindings before target items and ASTs; documents captured by escaping JS closures remain tracked until engine destruction.
