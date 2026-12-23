{ ************************************************************************** }
{                                                                          }
{   Floria FTML — Declarative FTML Component Types & Hierarchy             }
{   (Floria Toolkit Markup Language)                                       }
{                                                                          }
{   Provides runtime component models, visual element hierarchy, property  }
{   storage, signal dispatching, and built-in FTML elements.               }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.FTML.Types;


interface

uses
  Classes, SysUtils, Math, Generics.Collections, floria.js.types, floria.js.ast,
  floria.js.value, floria.js.env, floria.js.bytecode, floria.js.vm,
  floria.js.compiler, Floria.FTML.AST;

type
  { Forward Declarations }
  TFloriaFTMLItem = class;
  TFloriaFTMLItemClass = class of TFloriaFTMLItem;
  TFloriaFTMLAnchorLine = class;

  { Semantic Anchor Edge Enumeration }
  TFloriaAnchorEdge = (
    faeNone,
    faeLeft,
    faeRight,
    faeTop,
    faeBottom,
    faeHorizontalCenter,
    faeVerticalCenter,
    faeBaseline
  );

  { Binding Manager Interface for Property Dependency Tracking }
  IFloriaFTMLBindingManager = interface
    procedure RecordPropertyRead(AItem: TObject; const APropName: string);
    procedure NotifyPropertyChanged(AItem: TObject; const APropName: string);
    procedure RemoveBindingsForTarget(ATargetItem: TObject; const ATargetProperty: string = '');
    procedure DetachSourceDependencies(ASourceItem: TObject);
    procedure SetBindingEnabled(ABinding: TObject; AEnabled: Boolean);
    procedure EvaluateBinding(ABinding: TObject);
  end;

  { Engine Context Interface for VM, Runtime & Dynamic Subtree Operations }
  IFloriaFTMLEngineContext = interface
    function GetVM(): TFloriaJSVM;
    function GetCompiler(): TFloriaJSCompiler;
    function InstantiateDynamicAST(AAST: TObject; AParentItem: TFloriaFTMLItem;
      AParentEnv: TFloriaJSEnvironment; ATemplateMap: TObject;
      AFileScopeEnv: TFloriaJSEnvironment; const AExtraProps: TFloriaJSValue;
      ADelegateEnv: TFloriaJSEnvironment = nil; AInsertIndex: Int32 = -1): TFloriaFTMLItem;
    function InstantiateDynamicSource(const ASpecifier, AReferrer: string;
      AParentItem: TFloriaFTMLItem; AParentEnv: TFloriaJSEnvironment): TFloriaFTMLItem;
    procedure ReleaseDynamicSubtree(AItem: TFloriaFTMLItem);
    procedure NotifyDynamicItemInserted(AParentItem, AChildItem: TFloriaFTMLItem);
    procedure NotifyDynamicItemRemoving(AParentItem, AChildItem: TFloriaFTMLItem);
    procedure RequestRelayout(AItem: TFloriaFTMLItem);
  end;

  TFloriaFTMLModelChangeKind = (
    fmckReset,
    fmckInserted,
    fmckRemoved,
    fmckUpdated
  );

  { Single FTML Property Record }
  TFloriaFTMLPropertyEntry = record
    Name: string;
    Value: TFloriaJSValue;
    HasBinding: Boolean;
    BindingRef: TObject;
    PropType: string;
    IsReadOnly: Boolean;
    IsAlias: Boolean;
    AliasTargetItem: TFloriaFTMLItem;
    AliasTargetProp: string;
  end;

  { Alias Watcher registered on target item to propagate changes back to alias owner }
  TFloriaFTMLAliasWatcher = record
    SourceItem: TFloriaFTMLItem;
    SourceProp: string;
    TargetProp: string;
  end;

  { Saved property/binding state entry for reversible State & Binding overrides }
  TFloriaFTMLSavedStateProp = record
    TargetItem: TFloriaFTMLItem;
    PropName: string;
    SavedValue: TFloriaJSValue;
    SuspendedBinding: TObject;
  end;

  { Single FTML Signal Handler Record }
  TFloriaFTMLSignalEntry = record
    SignalName: string;
    HandlerStmt: TFloriaJSStmtNode;
    Bytecode: TFloriaJSBytecode;
    ScopeEnv: TFloriaJSEnvironment;
    ParamNames: array of string;
  end;

  { Semantic Anchor Line Object (Item + Edge) }
  TFloriaFTMLAnchorLine = class(TFloriaJSObject)
  private
    [Unretained] FItem: TFloriaFTMLItem;
    FEdge: TFloriaAnchorEdge;
  public
    constructor Create(AItem: TFloriaFTMLItem; AEdge: TFloriaAnchorEdge);
    function  GetProperty(const AName: string): TFloriaJSValue; override;
    function  GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function  HasProperty(const AName: string): Boolean; override;

    property Item: TFloriaFTMLItem read FItem;
    property Edge: TFloriaAnchorEdge read FEdge;
  end;

  { Base Declarative FTML Item (inherits TFloriaJSObject for JS interop) }
  TFloriaFTMLItem = class(TFloriaJSObject)
  private
    FTypeName: string;
    FId: string;
    [Unretained] FParent: TFloriaFTMLItem;
    FChildren: TList<TFloriaFTMLItem>;
    [Unretained] FEngine: TObject;
    FEnv: TFloriaJSEnvironment;
    FIsTemplateInternal: Boolean;
    FBindingManager: IFloriaFTMLBindingManager;
    FFTMLProperties: array of TFloriaFTMLPropertyEntry;
    FFTMLPropCount: Int32;
    FFTMLSignals: array of TFloriaFTMLSignalEntry;
    FFTMLSignalCount: Int32;
    FAliasWatchers: array of TFloriaFTMLAliasWatcher;
    FAliasWatcherCount: Int32;
    [Unretained] FDefaultChildTarget: TFloriaFTMLItem;
    FAnchorLines: array[TFloriaAnchorEdge] of TFloriaFTMLAnchorLine;
    FAnchorDependents: TList<Pointer>;
    FAnchorTargets: TList<TFloriaFTMLItem>;
    FIsResolvingAnchors: Boolean;
    FHeapId: Int32;
    { Cached x/y/width/height values and their property-array slots. Geometry
      reads are the hot path for reactive layout bindings. }
    FGeomValue: array[0..3] of Float64;
    FGeomValid: array[0..3] of Boolean;
    FGeomIndex: array[0..3] of Int32;
    FBehaviors: TList<TObject>;
    FConnections: TList<TObject>;
    FBehaviorWriteDepth: Int32;
    FSavedStateProps: array of TFloriaFTMLSavedStateProp;
    FCurrentStateName: string;
    FStateActivated: Boolean;
    FIsTransitioningState: Boolean;

    function  GeometrySlot(const AName: string): Int32; inline;
    procedure ClearSavedStateProps();
    procedure RestoreStateProps();
    procedure SetPropertyInternal(const AName: string; const AValue: TFloriaJSValue; AFromBinding: Boolean);
    function  GetOrDefineNativeMethod(const AName: string; AProc: TFloriaJSNativeProc): TFloriaJSValue;
    function  GetChildrenAsJSArray(): TFloriaJSValue;
    function  FindSignalIndex(const ASignalName: string): Int32;
    function  GetAnchorLine(AEdge: TFloriaAnchorEdge): TFloriaFTMLAnchorLine;
    procedure RegisterAnchorTarget(ATarget: TFloriaFTMLItem);
    procedure UnregisterAnchorTarget(ATarget: TFloriaFTMLItem);
    procedure AddAnchorDependent(AItem: TFloriaFTMLItem);
    procedure RemoveAnchorDependent(AItem: TFloriaFTMLItem);
    procedure NotifyAnchorDependents();
    function  GetAnchorCoord(ATarget: TFloriaFTMLItem; AEdge: TFloriaAnchorEdge; AParent: TFloriaFTMLItem): Float64;
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); virtual;
    procedure ChildSubtreeReleased(AChild: TFloriaFTMLItem); virtual;
  public
    constructor CreateItem(const ATypeName: string; AEngine: TObject = nil); virtual;
    destructor Destroy(); override;
    procedure BreakReferences(); override;

    { Hierarchy }
    procedure AddChild(AChild: TFloriaFTMLItem);
    procedure InsertChild(AIndex: Int32; AChild: TFloriaFTMLItem);
    procedure RemoveChild(AChild: TFloriaFTMLItem);
    function  IndexOfChild(AChild: TFloriaFTMLItem): Int32;
    function  ChildCount(): Int32;
    function  GetChild(AIndex: Int32): TFloriaFTMLItem;
    function  FindById(const AId: string): TFloriaFTMLItem;
    function  FindChild(const AName: string): TFloriaFTMLItem;

    { Dynamic Lifecycle Hooks }
    procedure ActivateDynamic(); virtual;
    procedure ShutdownDynamic(); virtual;
    procedure TickDynamic(ADeltaMs: Float64); virtual;
    function  HasActiveTick(): Boolean; virtual;
    function  NextTickDelayMS(): Int32; virtual;
    procedure NotifyChildRemovedFromSubtree(AChild: TFloriaFTMLItem);
    procedure RegisterBehavior(ABehavior: TObject);
    procedure UnregisterBehavior(ABehavior: TObject);
    procedure RegisterConnection(AConn: TObject);
    procedure UnregisterConnection(AConn: TObject);
    procedure ApplyStateName(const ANewState: string);

    { Property Access & Reflection }
    function  GetProperty(const AName: string): TFloriaJSValue; override;
    function  GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    procedure SetProperty(const AName: string; const AValue: TFloriaJSValue); override;
    procedure SetPropertyFromBinding(const AName: string; const AValue: TFloriaJSValue);
    procedure SetPropertyFromBehavior(const AName: string; const AValue: TFloriaJSValue);
    function  HasProperty(const AName: string): Boolean; override;

    function  DefineProperty(const AName: string; const ADefault: TFloriaJSValue): Int32;
    function  FindPropertyIndex(const AName: string): Int32;
    function  GetPropertyCount(): Int32; reintroduce;
    function  GetPropertyName(AIndex: Int32): string; reintroduce;
    function  GetPropertyValue(AIndex: Int32): TFloriaJSValue; reintroduce;

    function  GetPropertyAsNumber(const AName: string; ADefault: Float64 = 0.0): Float64;
    function  GetPropertyAsString(const AName: string; const ADefault: string = ''): string;
    function  GetPropertyAsBoolean(const AName: string; ADefault: Boolean = False): Boolean;

    procedure AttachBinding(const AName: string; ABinding: TObject);
    procedure DetachBinding(const AName: string);
    function  HasBinding(const AName: string): Boolean;
    function  GetBinding(const AName: string): TObject;

    procedure SetPropertyType(const AName, APropType: string);
    procedure SetPropertyReadOnly(const AName: string; AReadOnly: Boolean);
    procedure ConfigureAliasProperty(const AName: string; ATargetItem: TFloriaFTMLItem;
      const ATargetProp: string);
    procedure AddAliasWatcher(ASourceItem: TFloriaFTMLItem; const ASourceProp, ATargetProp: string);
    procedure NotifyAliasTargetChanged(const ASrcProp: string; const AValue: TFloriaJSValue);
    procedure ClearAliasLinks();

    { Remembers which heap the values of the item belong to, so that the item
      can find out whether they are still valid when it goes away. }
    procedure RememberHeap(AHeap: TFloriaJSHeap);

    { Signal System }
    procedure AddSignalHandler(const ASignalName: string; AHandler: TFloriaJSStmtNode;
      AScopeEnv: TFloriaJSEnvironment = nil);
    procedure RegisterSignalDecl(const ASignalName: string; const AParamNames: array of string);
    procedure ClearSignalScopes();
    function  EmitSignal(const ASignalName: string; const AArgs: array of TFloriaJSValue): TFloriaJSValue; overload;
    function  EmitSignal(const ASignalName: string): TFloriaJSValue; overload;

    { Common Visual Item Helpers }
    function  GetX(): Float64;
    procedure SetX(AVal: Float64);
    function  GetY(): Float64;
    procedure SetY(AVal: Float64);
    function  GetWidth(): Float64;
    procedure SetWidth(AVal: Float64);
    function  GetHeight(): Float64;
    procedure SetHeight(AVal: Float64);
    function  GetVisible(): Boolean;
    procedure SetVisible(AVal: Boolean);
    function  GetOpacity(): Float64;
    procedure SetOpacity(AVal: Float64);

    { Anchors & Constraints }
    procedure ResolveAnchors();
    function  HasAnchors(): Boolean;
    procedure DetachAnchors();

    { Flex & Grid Child Properties }
    function  GetFlexGrow(): Float64;
    procedure SetFlexGrow(AVal: Float64);
    function  GetFlexShrink(): Float64;
    procedure SetFlexShrink(AVal: Float64);
    function  GetFlexBasis(): Float64;
    procedure SetFlexBasis(AVal: Float64);
    function  GetAlignSelf(): string;
    procedure SetAlignSelf(const AVal: string);
    function  GetGridColumn(): Int32;
    procedure SetGridColumn(AVal: Int32);
    function  GetGridRow(): Int32;
    procedure SetGridRow(AVal: Int32);
    function  GetColSpan(): Int32;
    procedure SetColSpan(AVal: Int32);
    function  GetRowSpan(): Int32;
    procedure SetRowSpan(AVal: Int32);

    property TypeName: string read FTypeName;
    property Id: string read FId write FId;
    property IsTemplateInternal: Boolean read FIsTemplateInternal write FIsTemplateInternal;
    property DefaultChildTarget: TFloriaFTMLItem read FDefaultChildTarget write FDefaultChildTarget;
    property Parent: TFloriaFTMLItem read FParent write FParent;
    property Engine: TObject read FEngine write FEngine;
    property Env: TFloriaJSEnvironment read FEnv write FEnv;
    property BindingManager: IFloriaFTMLBindingManager read FBindingManager write FBindingManager;

    property X: Float64 read GetX write SetX;
    property Y: Float64 read GetY write SetY;
    property Width: Float64 read GetWidth write SetWidth;
    property Height: Float64 read GetHeight write SetHeight;
    property Visible: Boolean read GetVisible write SetVisible;
    property Opacity: Float64 read GetOpacity write SetOpacity;

    property FlexGrow: Float64 read GetFlexGrow write SetFlexGrow;
    property FlexShrink: Float64 read GetFlexShrink write SetFlexShrink;
    property FlexBasis: Float64 read GetFlexBasis write SetFlexBasis;
    property AlignSelf: string read GetAlignSelf write SetAlignSelf;
    property GridColumn: Int32 read GetGridColumn write SetGridColumn;
    property GridRow: Int32 read GetGridRow write SetGridRow;
    property ColSpan: Int32 read GetColSpan write SetColSpan;
    property RowSpan: Int32 read GetRowSpan write SetRowSpan;
  end;

  { Built-in Container Component (Transparent grouping & layout) }
  TFloriaFTMLContainer = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Container'; AEngine: TObject = nil); override;
  end;

  { Built-in Rectangle Component }
  TFloriaFTMLRectangle = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Rectangle'; AEngine: TObject = nil); override;

    function  GetColor(): string;
    procedure SetColor(const AVal: string);
    function  GetRadius(): Float64;
    procedure SetRadius(AVal: Float64);
    function  GetBorderWidth(): Float64;
    procedure SetBorderWidth(AVal: Float64);
    function  GetBorderColor(): string;
    procedure SetBorderColor(const AVal: string);

    property Color: string read GetColor write SetColor;
    property Radius: Float64 read GetRadius write SetRadius;
    property BorderWidth: Float64 read GetBorderWidth write SetBorderWidth;
    property BorderColor: string read GetBorderColor write SetBorderColor;
  end;

  { Built-in Panel Component (Themed/styled card surface) }
  TFloriaFTMLPanel = class(TFloriaFTMLRectangle)
  public
    constructor CreateItem(const ATypeName: string = 'Panel'; AEngine: TObject = nil); override;
  end;

  { Built-in Text Component }
  TFloriaFTMLText = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Text'; AEngine: TObject = nil); override;

    function  GetText(): string;
    procedure SetText(const AVal: string);
    function  GetColor(): string;
    procedure SetColor(const AVal: string);
    function  GetFontSize(): Float64;
    procedure SetFontSize(AVal: Float64);
    function  GetFontFamily(): string;
    procedure SetFontFamily(const AVal: string);

    property Text: string read GetText write SetText;
    property Color: string read GetColor write SetColor;
    property FontSize: Float64 read GetFontSize write SetFontSize;
    property FontFamily: string read GetFontFamily write SetFontFamily;
  end;

  { Built-in Button Component }
  TFloriaFTMLButton = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Button'; AEngine: TObject = nil); override;

    function  GetText(): string;
    procedure SetText(const AVal: string);
    function  GetPressed(): Boolean;
    procedure SetPressed(AVal: Boolean);
    function  GetHovered(): Boolean;
    procedure SetHovered(AVal: Boolean);

    procedure Click();

    property Text: string read GetText write SetText;
    property Pressed: Boolean read GetPressed write SetPressed;
    property Hovered: Boolean read GetHovered write SetHovered;
  end;

  { Built-in TextInput Component }
  TFloriaFTMLTextInput = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'TextInput'; AEngine: TObject = nil); override;

    function  GetText(): string;
    procedure SetText(const AVal: string);
    function  GetPlaceholder(): string;
    procedure SetPlaceholder(const AVal: string);
    function  GetReadOnly(): Boolean;
    procedure SetReadOnly(AVal: Boolean);

    property Text: string read GetText write SetText;
    property Placeholder: string read GetPlaceholder write SetPlaceholder;
    property ReadOnly: Boolean read GetReadOnly write SetReadOnly;
  end;

  { Built-in Column Layout Component }
  TFloriaFTMLColumn = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Column'; AEngine: TObject = nil); override;

    function  GetSpacing(): Float64;
    procedure SetSpacing(AVal: Float64);
    procedure Relayout();

    property Spacing: Float64 read GetSpacing write SetSpacing;
  end;

  { Built-in Row Layout Component }
  TFloriaFTMLRow = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Row'; AEngine: TObject = nil); override;

    function  GetSpacing(): Float64;
    procedure SetSpacing(AVal: Float64);
    procedure Relayout();

    property Spacing: Float64 read GetSpacing write SetSpacing;
  end;

  { Built-in FlexBox Layout Component }
  TFloriaFTMLFlexBox = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'FlexBox'; AEngine: TObject = nil); override;

    function  GetDirection(): string;
    procedure SetDirection(const AVal: string);
    function  GetWrap(): string;
    procedure SetWrap(const AVal: string);
    function  GetJustifyContent(): string;
    procedure SetJustifyContent(const AVal: string);
    function  GetAlignItems(): string;
    procedure SetAlignItems(const AVal: string);
    function  GetGap(): Float64;
    procedure SetGap(AVal: Float64);
    function  GetPadding(): Float64;
    procedure SetPadding(AVal: Float64);

    property Direction: string read GetDirection write SetDirection;
    property Wrap: string read GetWrap write SetWrap;
    property JustifyContent: string read GetJustifyContent write SetJustifyContent;
    property AlignItems: string read GetAlignItems write SetAlignItems;
    property Gap: Float64 read GetGap write SetGap;
    property Padding: Float64 read GetPadding write SetPadding;
  end;

  { Built-in Grid Layout Component }
  TFloriaFTMLGrid = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Grid'; AEngine: TObject = nil); override;

    function  GetColumns(): Int32;
    procedure SetColumns(AVal: Int32);
    function  GetRows(): Int32;
    procedure SetRows(AVal: Int32);
    function  GetGap(): Float64;
    procedure SetGap(AVal: Float64);
    function  GetColumnGap(): Float64;
    procedure SetColumnGap(AVal: Float64);
    function  GetRowGap(): Float64;
    procedure SetRowGap(AVal: Float64);

    property Columns: Int32 read GetColumns write SetColumns;
    property Rows: Int32 read GetRows write SetRows;
    property Gap: Float64 read GetGap write SetGap;
    property ColumnGap: Float64 read GetColumnGap write SetColumnGap;
    property RowGap: Float64 read GetRowGap write SetRowGap;
  end;

  // Non-visual Inline Component Factory (Component { ... })
  TFloriaFTMLComponentItem = class(TFloriaFTMLItem)
  private
    FTemplateAST: TFloriaFTMLComponent;
    FCaptureEnv: TFloriaJSEnvironment;
    FCaptureTemplates: TObject;
    FCaptureFileEnv: TFloriaJSEnvironment;
  public
    constructor CreateItem(const ATypeName: string = 'Component'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure CaptureDefinition(ATemplateAST: TFloriaFTMLComponent;
      ACaptureEnv: TFloriaJSEnvironment; ACaptureTemplates: TObject;
      ACaptureFileEnv: TFloriaJSEnvironment);
    function CreateObject(AParentItem: TFloriaFTMLItem = nil): TFloriaFTMLItem;
    function CreateObjectWithProps(AParentItem: TFloriaFTMLItem;
      const AInitialProps: TFloriaJSValue): TFloriaFTMLItem;

    function GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function HasProperty(const AName: string): Boolean; override;

    property TemplateAST: TFloriaFTMLComponent read FTemplateAST;
    property CaptureEnv: TFloriaJSEnvironment read FCaptureEnv;
    property CaptureTemplates: TObject read FCaptureTemplates;
    property CaptureFileEnv: TFloriaJSEnvironment read FCaptureFileEnv;
  end;

  // Dynamic Subtree Loader (Loader { active, source, sourceComponent, item, status })
  TFloriaFTMLLoaderItem = class(TFloriaFTMLItem)
  private
    [Unretained] FLoadedItem: TFloriaFTMLItem;
    FSourceReferrer: string;
    FActivated: Boolean;
    FIsReloading: Boolean;
    FIsShuttingDown: Boolean;
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
    procedure ChildSubtreeReleased(AChild: TFloriaFTMLItem); override;
  public
    constructor CreateItem(const ATypeName: string = 'Loader'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    procedure Reload();

    function GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function HasProperty(const AName: string): Boolean; override;

    property LoadedItem: TFloriaFTMLItem read FLoadedItem;
    property SourceReferrer: string read FSourceReferrer write FSourceReferrer;
  end;

  TFloriaFTMLRepeaterItem = class;

  // Declarative ListModel Container (ListModel { ListElement { ... } })
  TFloriaFTMLListModel = class(TFloriaFTMLItem)
  private
    FRows: TList<TFloriaJSObject>;
    FObservers: TList<TFloriaFTMLRepeaterItem>;
    FIsShuttingDown: Boolean;

    function CloneRowObject(const ADictVal: TFloriaJSValue): TFloriaJSObject;
    procedure UpdateCountProperty();
    procedure NotifyObservers(AKind: TFloriaFTMLModelChangeKind; AIndex, ACount: Int32;
      const APropName: string = '');
  public
    constructor CreateItem(const ATypeName: string = 'ListModel'; AEngine: TObject = nil); override;
    destructor Destroy(); override;
    procedure BreakReferences(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    procedure HarvestInlineElements();

    procedure RegisterObserver(AObserver: TFloriaFTMLRepeaterItem);
    procedure UnregisterObserver(AObserver: TFloriaFTMLRepeaterItem);

    function RowCount(): Int32;
    function GetRowObject(AIndex: Int32): TFloriaJSObject;
    function GetRowValue(AIndex: Int32): TFloriaJSValue;
    procedure AppendValue(const ADictOrArr: TFloriaJSValue);
    procedure InsertRow(AIndex: Int32; const ADict: TFloriaJSValue);
    procedure RemoveRows(AIndex: Int32; ACount: Int32 = 1);
    procedure SetRow(AIndex: Int32; const ADict: TFloriaJSValue);
    procedure SetRowProperty(AIndex: Int32; const APropName: string; const AValue: TFloriaJSValue);
    procedure MoveRows(AFromIdx, AToIdx: Int32; ACount: Int32 = 1);
    procedure ClearRows();

    function GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function HasProperty(const AName: string): Boolean; override;
  end;

  { Data-driven Repeater / ListView Delegate Instantiator }
  TFloriaFTMLRepeaterItem = class(TFloriaFTMLItem)
  private
    FDefaultDelegateAST: TFloriaFTMLComponent;
    FCaptureEnv: TFloriaJSEnvironment;
    FCaptureTemplates: TObject;
    FCaptureFileEnv: TFloriaJSEnvironment;
    FInstances: TList<TFloriaFTMLItem>;
    [Unretained] FObservedModel: TFloriaFTMLListModel;
    FTargetSelf: Boolean;
    FActivated: Boolean;
    FIsRebuilding: Boolean;
    FIsShuttingDown: Boolean;

    function TargetParentItem(): TFloriaFTMLItem;
    function ResolveDelegateSpec(out AAST: TFloriaFTMLComponent;
      out ACapEnv: TFloriaJSEnvironment; out ACapTemplates: TObject;
      out ACapFileEnv: TFloriaJSEnvironment): Boolean;
    function InstantiateOne(AIndex: Int32; const AEntryVal: TFloriaJSValue;
      ATargetParent: TFloriaFTMLItem; AInsertChildIdx: Int32): TFloriaFTMLItem;
    procedure DetachModelObserver();
    procedure AttachModelObserver(const AModelVal: TFloriaJSValue);
    procedure ClearInstances();
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
    procedure ChildSubtreeReleased(AChild: TFloriaFTMLItem); override;
  public
    constructor CreateItem(const ATypeName: string = 'Repeater'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure CaptureDelegate(ADelegateAST: TFloriaFTMLComponent;
      ACaptureEnv: TFloriaJSEnvironment; ACaptureTemplates: TObject;
      ACaptureFileEnv: TFloriaJSEnvironment);
    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    procedure Rebuild();
    procedure HandleModelChanged(AKind: TFloriaFTMLModelChangeKind; AIndex, ACount: Int32;
      const APropName: string);
    procedure NotifyModelDestroyed();
    function ItemAt(AIndex: Int32): TFloriaFTMLItem;

    function GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function HasProperty(const AName: string): Boolean; override;
  end;

  // Declarative Timer Item (Timer { interval, running, repeat, triggeredOnStart })
  TFloriaFTMLTimerItem = class(TFloriaFTMLItem)
  private
    FElapsedMs: Float64;
    FActivated: Boolean;
    FIsShuttingDown: Boolean;
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
  public
    constructor CreateItem(const ATypeName: string = 'Timer'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    procedure TickDynamic(ADeltaMs: Float64); override;
    function  HasActiveTick(): Boolean; override;
    function  NextTickDelayMS(): Int32; override;

    procedure StartTimer();
    procedure StopTimer();
    procedure RestartTimer();

    function GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function HasProperty(const AName: string): Boolean; override;
  end;

  { Declarative Animation Item (NumberAnimation, ColorAnimation, PauseAnimation,
    SequentialAnimation, ParallelAnimation) }
  TFloriaFTMLAnimationItem = class(TFloriaFTMLItem)
  private
    FActivated: Boolean;
    FIsRunning: Boolean;
    FIsPaused: Boolean;
    FIsShuttingDown: Boolean;
    FElapsedMs: Float64;
    FCurrentLoop: Int32;
    FSeqIndex: Int32;
    FHasExplicitBounds: Boolean;
    FExplicitTarget: TFloriaFTMLItem;
    FExplicitProps: array of string;
    FStartValues: array of TFloriaJSValue;
    FEndValues: array of TFloriaJSValue;
    [Unretained] FGroupParent: TFloriaFTMLAnimationItem;

    procedure ReleaseExplicitValues();
    procedure ResolveTargetsAndBounds();
    procedure ApplyInterpolatedFrame(AEasedT: Float64);
    procedure StartChildAnimations();
    procedure StopChildAnimations();
    procedure CompleteAnimation();
    procedure HandleChildFinished(AChild: TFloriaFTMLAnimationItem);
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
  public
    constructor CreateItem(const ATypeName: string = 'NumberAnimation'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    procedure TickDynamic(ADeltaMs: Float64); override;
    function  HasActiveTick(): Boolean; override;

    procedure StartAnimation();
    procedure StopAnimation();
    procedure RestartAnimation();
    procedure StartWithExplicitTarget(ATarget: TFloriaFTMLItem;
      const APropNames: array of string; const AFromVal, AToVal: TFloriaJSValue);

    function GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue; override;
    function HasProperty(const AName: string): Boolean; override;

    property IsRunning: Boolean read FIsRunning;
  end;

  // Behavior Interceptor (Behavior on <prop> { <Animation> })
  TFloriaFTMLBehaviorItem = class(TFloriaFTMLItem)
  private
    [Unretained] FRegisteredOn: TFloriaFTMLItem;
    FActivated: Boolean;
    FIsShuttingDown: Boolean;
  public
    constructor CreateItem(const ATypeName: string = 'Behavior'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    function  MatchesProperty(const APropName: string): Boolean;
    function  TriggerTransition(const AOldVal, ANewVal: TFloriaJSValue): Boolean;
  end;

  // Deferred Property Override Group inside State (PropertyChanges { target; ... })
  TFloriaFTMLPropertyChanges = class(TFloriaFTMLItem)
  private
    FCapturedAST: TFloriaFTMLComponent;
    FCaptureEnv: TFloriaJSEnvironment;
  public
    constructor CreateItem(const ATypeName: string = 'PropertyChanges'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure CaptureChanges(AAST: TFloriaFTMLComponent; ACaptureEnv: TFloriaJSEnvironment);
    procedure ShutdownDynamic(); override;
    function  GetOverrideCount(): Int32;
    function  GetOverridePair(AIndex: Int32; out APropName: string; out AValue: TFloriaJSValue): Boolean;
  end;

  // Named Component State (State { name; when; PropertyChanges { ... } })
  TFloriaFTMLStateItem = class(TFloriaFTMLItem)
  private
    FActivated: Boolean;
    FIsShuttingDown: Boolean;
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
  public
    constructor CreateItem(const ATypeName: string = 'State'; AEngine: TObject = nil); override;
    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
  end;

  // State Transition Animation Group (Transition { from; to; <Animation> })
  TFloriaFTMLTransitionItem = class(TFloriaFTMLItem)
  public
    constructor CreateItem(const ATypeName: string = 'Transition'; AEngine: TObject = nil); override;
    function MatchesStates(const AFromState, AToState: string): Boolean;
    function TryAnimateTargetProperty(ATarget: TFloriaFTMLItem; const APropName: string;
      const AFromVal, AToVal: TFloriaJSValue): Boolean;
  end;

  // Signal Connection Forwarder (Connections { target; onFoo: ... })
  TFloriaFTMLConnectionsItem = class(TFloriaFTMLItem)
  private
    [Unretained] FSubscribedTarget: TFloriaFTMLItem;
    FActivated: Boolean;
    FIsShuttingDown: Boolean;
    procedure RebindTarget();
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
  public
    constructor CreateItem(const ATypeName: string = 'Connections'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
    procedure NotifyTargetDestroyed();
  end;

  // Conditional Reversible Binding (Binding { target; property; value; when })
  TFloriaFTMLBindingItem = class(TFloriaFTMLItem)
  private
    FActivated: Boolean;
    FIsShuttingDown: Boolean;
    FApplied: Boolean;
    [Unretained] FAppliedTarget: TFloriaFTMLItem;
    FAppliedProp: string;
    FSavedValue: TFloriaJSValue;
    FSuspendedBinding: TObject;
    procedure ClearSavedState(ARestore: Boolean);
    procedure SyncConditionalBinding();
  protected
    procedure OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue); override;
  public
    constructor CreateItem(const ATypeName: string = 'Binding'; AEngine: TObject = nil); override;
    destructor Destroy(); override;

    procedure ActivateDynamic(); override;
    procedure ShutdownDynamic(); override;
  end;

{ Helper Functions for Semantic Anchors & Layouts }
function AnchorEdgeToString(AEdge: TFloriaAnchorEdge): string;
function StringToAnchorEdge(const S: string): TFloriaAnchorEdge;
function IsHorizontalAnchorEdge(AEdge: TFloriaAnchorEdge): Boolean;
function IsVerticalAnchorEdge(AEdge: TFloriaAnchorEdge): Boolean;
function IsLayoutContainer(AItem: TFloriaFTMLItem): Boolean;
procedure ResolveAllAnchors(AItem: TFloriaFTMLItem);

implementation

{ Helper Functions for Semantic Anchors & Layouts }

function AnchorEdgeToString(AEdge: TFloriaAnchorEdge): string;
begin
  case AEdge of
    faeLeft: Result := 'left';
    faeRight: Result := 'right';
    faeTop: Result := 'top';
    faeBottom: Result := 'bottom';
    faeHorizontalCenter: Result := 'horizontalCenter';
    faeVerticalCenter: Result := 'verticalCenter';
    faeBaseline: Result := 'baseline';
  else
    Result := 'none';
  end;
end;

function StringToAnchorEdge(const S: string): TFloriaAnchorEdge;
begin
  if SameText(S, 'left') then Result := faeLeft
  else if SameText(S, 'right') then Result := faeRight
  else if SameText(S, 'top') then Result := faeTop
  else if SameText(S, 'bottom') then Result := faeBottom
  else if SameText(S, 'horizontalCenter') then Result := faeHorizontalCenter
  else if SameText(S, 'verticalCenter') then Result := faeVerticalCenter
  else if SameText(S, 'baseline') then Result := faeBaseline
  else Result := faeNone;
end;

function IsHorizontalAnchorEdge(AEdge: TFloriaAnchorEdge): Boolean;
begin
  Result := AEdge in [faeLeft, faeRight, faeHorizontalCenter];
end;

function IsVerticalAnchorEdge(AEdge: TFloriaAnchorEdge): Boolean;
begin
  Result := AEdge in [faeTop, faeBottom, faeVerticalCenter, faeBaseline];
end;

function IsLayoutContainer(AItem: TFloriaFTMLItem): Boolean;
begin
  if AItem = nil then Exit(False);
  Result := (AItem is TFloriaFTMLRow) or (AItem is TFloriaFTMLColumn) or
            (AItem is TFloriaFTMLFlexBox) or (AItem is TFloriaFTMLGrid) or
            (AItem.TypeName = 'Row') or (AItem.TypeName = 'Column') or
            (AItem.TypeName = 'FlexBox') or (AItem.TypeName = 'Grid');
end;

procedure ResolveAllAnchors(AItem: TFloriaFTMLItem);
var
  i: Int32;
begin
  if AItem = nil then Exit;
  AItem.ResolveAnchors();
  for i := 0 to AItem.ChildCount() - 1 do
    ResolveAllAnchors(AItem.GetChild(i));
end;

{ TFloriaFTMLAnchorLine }

constructor TFloriaFTMLAnchorLine.Create(AItem: TFloriaFTMLItem; AEdge: TFloriaAnchorEdge);
begin
  inherited Create(nil);
  FItem := AItem;
  FEdge := AEdge;
end;

function TFloriaFTMLAnchorLine.GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'item' then
  begin
    if FItem <> nil then
      Exit(JSMakeObject(FItem))
    else
      Exit(JSMakeNull());
  end;
  if AName = 'edge' then
    Exit(JSMakeString(AnchorEdgeToString(FEdge)));

  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLAnchorLine.GetProperty(const AName: string): TFloriaJSValue;
begin
  Result := GetPropertyWithReceiver(AName, Self);
end;

function TFloriaFTMLAnchorLine.HasProperty(const AName: string): Boolean;
begin
  if (AName = 'item') or (AName = 'edge') then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ TFloriaFTMLItem }

constructor TFloriaFTMLItem.CreateItem(const ATypeName: string; AEngine: TObject);
var
  edge: TFloriaAnchorEdge;
  i: Int32;
begin
  inherited Create(nil);
  FTypeName := ATypeName;
  FId := '';
  FParent := nil;
  FChildren := TList<TFloriaFTMLItem>.Create();
  FEngine := AEngine;
  FEnv := nil;
  FBindingManager := nil;
  SetLength(FFTMLProperties, 0);
  FFTMLPropCount := 0;
  for i := 0 to 3 do
  begin
    FGeomValue[i] := 0.0;
    FGeomValid[i] := False;
    FGeomIndex[i] := -1;
  end;
  SetLength(FFTMLSignals, 0);
  FFTMLSignalCount := 0;
  SetLength(FAliasWatchers, 0);
  FAliasWatcherCount := 0;
  FDefaultChildTarget := nil;
  FBehaviors := nil;
  FConnections := nil;
  FBehaviorWriteDepth := 0;
  SetLength(FSavedStateProps, 0);
  FCurrentStateName := '';
  FStateActivated := False;
  FIsTransitioningState := False;

  for edge := Low(TFloriaAnchorEdge) to High(TFloriaAnchorEdge) do
    FAnchorLines[edge] := nil;
  FAnchorDependents := TList<Pointer>.Create();
  FAnchorTargets := TList<TFloriaFTMLItem>.Create();
  FIsResolvingAnchors := False;

  // Initialize standard visual properties
  DefineProperty('x', JSMakeNumber(0.0));
  DefineProperty('y', JSMakeNumber(0.0));
  if (ATypeName = 'Button') then
  begin
    DefineProperty('width', JSMakeNumber(120.0));
    DefineProperty('height', JSMakeNumber(38.0));
  end
  else if (ATypeName = 'TextInput') or (ATypeName = 'Entry') then
  begin
    DefineProperty('width', JSMakeNumber(200.0));
    DefineProperty('height', JSMakeNumber(36.0));
  end
  else if (ATypeName = 'Switch') then
  begin
    DefineProperty('width', JSMakeNumber(120.0));
    DefineProperty('height', JSMakeNumber(32.0));
  end
  else if (ATypeName = 'CheckBox') then
  begin
    DefineProperty('width', JSMakeNumber(160.0));
    DefineProperty('height', JSMakeNumber(28.0));
  end
  else if (ATypeName = 'Slider') then
  begin
    DefineProperty('width', JSMakeNumber(160.0));
    DefineProperty('height', JSMakeNumber(24.0));
  end
  else if (ATypeName = 'ProgressBar') then
  begin
    DefineProperty('width', JSMakeNumber(200.0));
    DefineProperty('height', JSMakeNumber(20.0));
  end
  else
  begin
    DefineProperty('width', JSMakeNumber(0.0));
    if (ATypeName = 'Text') or (ATypeName = 'Label') then
      DefineProperty('height', JSMakeNumber(24.0))
    else
      DefineProperty('height', JSMakeNumber(0.0));
  end;
  DefineProperty('visible', JSMakeBoolean(True));
  DefineProperty('opacity', JSMakeNumber(1.0));
  DefineProperty('clip', JSMakeBoolean(False));
  DefineProperty('enabled', JSMakeBoolean(True));
  DefineProperty('state', JSMakeString(''));

  // Child layout constraints
  DefineProperty('flexGrow', JSMakeNumber(0.0));
  DefineProperty('flexShrink', JSMakeNumber(1.0));
  DefineProperty('flexBasis', JSMakeNumber(0.0));
  DefineProperty('alignSelf', JSMakeString('auto'));
  DefineProperty('gridColumn', JSMakeNumber(0.0));
  DefineProperty('gridRow', JSMakeNumber(0.0));
  DefineProperty('colSpan', JSMakeNumber(1.0));
  DefineProperty('rowSpan', JSMakeNumber(1.0));
end;

destructor TFloriaFTMLItem.Destroy();
var
  edge: TFloriaAnchorEdge;
  i: Int32;
begin
  { Every property holds a reference to the value it stores. The references are
    only given up when the heap that produced the values is still alive,
    because the values would not be valid any more otherwise. }
  if JSHeapIsAlive(Heap, FHeapId) then
    for i := 0 to FFTMLPropCount - 1 do
      JSReleaseValue(FFTMLProperties[i].Value);
  FFTMLPropCount := 0;
  SetLength(FFTMLProperties, 0);

  for i := 0 to FFTMLSignalCount - 1 do
  begin
    if FFTMLSignals[i].Bytecode <> nil then
      FFTMLSignals[i].Bytecode.Release();
    SetLength(FFTMLSignals[i].ParamNames, 0);
  end;
  FFTMLSignalCount := 0;
  SetLength(FFTMLSignals, 0);
  FAliasWatcherCount := 0;
  SetLength(FAliasWatchers, 0);
  FDefaultChildTarget := nil;
  ClearSavedStateProps();
  if FBehaviors <> nil then
    FBehaviors := nil;
  if FConnections <> nil then
    FConnections := nil;

  // Unlink from the anchor graph. During a bulk document teardown this has
  // already been performed for every item, so the lists are empty here and
  // no cross-item call is made against a possibly destroyed neighbour.
  DetachAnchors();

  if FAnchorTargets <> nil then
    FAnchorTargets := nil;

  if FAnchorDependents <> nil then
    FAnchorDependents := nil;

  // Release anchor lines
  for edge := Low(TFloriaAnchorEdge) to High(TFloriaAnchorEdge) do
    FAnchorLines[edge] := nil;

  if FChildren <> nil then
  begin
    FChildren.Clear();
    FChildren := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaFTMLItem.BreakReferences();
var
  i: Int32;
  edge: TFloriaAnchorEdge;
begin
  if JSHeapIsAlive(Heap, FHeapId) then
    for i := 0 to FFTMLPropCount - 1 do
      JSReleaseValue(FFTMLProperties[i].Value);
  FFTMLPropCount := 0;
  SetLength(FFTMLProperties, 0);
  FFTMLSignalCount := 0;
  SetLength(FFTMLSignals, 0);
  FAliasWatcherCount := 0;
  SetLength(FAliasWatchers, 0);
  ClearSavedStateProps();
  FEnv := nil;
  FBindingManager := nil;
  FEngine := nil;
  FDefaultChildTarget := nil;
  if FBehaviors <> nil then
  begin
    FBehaviors.Clear();
    FBehaviors := nil;
  end;
  if FConnections <> nil then
  begin
    FConnections.Clear();
    FConnections := nil;
  end;
  if FAnchorTargets <> nil then
  begin
    FAnchorTargets.Clear();
    FAnchorTargets := nil;
  end;
  if FAnchorDependents <> nil then
  begin
    FAnchorDependents.Clear();
    FAnchorDependents := nil;
  end;
  for edge := Low(TFloriaAnchorEdge) to High(TFloriaAnchorEdge) do
    FAnchorLines[edge] := nil;
  if FChildren <> nil then
  begin
    FChildren.Clear();
    FChildren := nil;
  end;
  inherited BreakReferences();
end;

procedure TFloriaFTMLItem.DetachAnchors();
var
  i: Int32;
begin
  // Unregister self from all anchor targets
  if FAnchorTargets <> nil then
  begin
    for i := 0 to FAnchorTargets.Count - 1 do
      TFloriaFTMLItem(FAnchorTargets[i]).RemoveAnchorDependent(Self);
    FAnchorTargets.Clear();
  end;

  // Clear dependents targeting self
  if FAnchorDependents <> nil then
  begin
    for i := 0 to FAnchorDependents.Count - 1 do
      TFloriaFTMLItem(FAnchorDependents[i]).UnregisterAnchorTarget(Self);
    FAnchorDependents.Clear();
  end;
end;

procedure TFloriaFTMLItem.AddChild(AChild: TFloriaFTMLItem);
begin
  if (AChild <> nil) and (FChildren <> nil) then
  begin
    if FChildren.IndexOf(AChild) < 0 then
    begin
      FChildren.Add(AChild);
      AChild.Parent := Self;
      if (AChild.BindingManager = nil) and (FBindingManager <> nil) then
        AChild.BindingManager := FBindingManager;
      if (AChild.Engine = nil) and (FEngine <> nil) then
        AChild.Engine := FEngine;
    end;
  end;
end;

procedure TFloriaFTMLItem.InsertChild(AIndex: Int32; AChild: TFloriaFTMLItem);
var
  idx: Int32;
begin
  idx := FChildren.IndexOf(AChild);
  if (AChild <> nil) and (FChildren <> nil) then
  begin
    if idx >= 0 then
      FChildren.Delete(idx);
    idx := AIndex;
    if idx < 0 then idx := 0;
    if idx > FChildren.Count then idx := FChildren.Count;
    FChildren.Insert(idx, AChild);
    AChild.Parent := Self;
    if (AChild.BindingManager = nil) and (FBindingManager <> nil) then
      AChild.BindingManager := FBindingManager;
    if (AChild.Engine = nil) and (FEngine <> nil) then
      AChild.Engine := FEngine;
  end;
end;

procedure TFloriaFTMLItem.RemoveChild(AChild: TFloriaFTMLItem);
var
  idx: Int32;
begin
  if (AChild <> nil) and (FChildren <> nil) then
  begin
    idx := FChildren.IndexOf(AChild);
    if idx >= 0 then
      FChildren.Delete(idx);
    if AChild.Parent = Self then
      AChild.Parent := nil;
  end;
end;

function TFloriaFTMLItem.IndexOfChild(AChild: TFloriaFTMLItem): Int32;
begin
  if (AChild <> nil) and (FChildren <> nil) then
    Result := FChildren.IndexOf(AChild)
  else
    Result := -1;
end;

procedure TFloriaFTMLItem.OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue);
begin
  if (AName = 'state') and FStateActivated and (not FIsTransitioningState) then
    ApplyStateName(AValue.ToString());
end;

procedure TFloriaFTMLItem.ChildSubtreeReleased(AChild: TFloriaFTMLItem);
begin
  // Virtual hook for container/loader/repeater bookkeeping
end;

procedure TFloriaFTMLItem.ActivateDynamic();
var
  initState: string;
begin
  if not FStateActivated then
  begin
    FStateActivated := True;
    initState := GetPropertyAsString('state', '');
    if initState <> '' then
      ApplyStateName(initState);
  end;
end;

procedure TFloriaFTMLItem.ShutdownDynamic();
var
  i: Int32;
begin
  FIsTransitioningState := True;
  ClearSavedStateProps();
  if FConnections <> nil then
  begin
    for i := FConnections.Count - 1 downto 0 do
      TFloriaFTMLConnectionsItem(FConnections[i]).NotifyTargetDestroyed();
    FConnections.Clear();
  end;
  if FBehaviors <> nil then
    FBehaviors.Clear();
end;

procedure TFloriaFTMLItem.TickDynamic(ADeltaMs: Float64);
begin
  // Overridden by Timer and Animation items
end;

function TFloriaFTMLItem.HasActiveTick(): Boolean;
begin
  Result := False;
end;

function TFloriaFTMLItem.NextTickDelayMS(): Int32;
begin
  Result := -1;
end;

procedure TFloriaFTMLItem.RegisterBehavior(ABehavior: TObject);
begin
  if ABehavior = nil then Exit;
  if FBehaviors = nil then
    FBehaviors := TList<TObject>.Create();
  if FBehaviors.IndexOf(ABehavior) < 0 then
    FBehaviors.Add(ABehavior);
end;

procedure TFloriaFTMLItem.UnregisterBehavior(ABehavior: TObject);
var
  idx: Int32;
begin
  if (ABehavior <> nil) and (FBehaviors <> nil) then
  begin
    idx := FBehaviors.IndexOf(ABehavior);
    if idx >= 0 then
      FBehaviors.Delete(idx);
  end;
end;

procedure TFloriaFTMLItem.RegisterConnection(AConn: TObject);
begin
  if AConn = nil then Exit;
  if FConnections = nil then
    FConnections := TList<TObject>.Create();
  if FConnections.IndexOf(AConn) < 0 then
    FConnections.Add(AConn);
end;

procedure TFloriaFTMLItem.UnregisterConnection(AConn: TObject);
var
  idx: Int32;
begin
  if (AConn <> nil) and (FConnections <> nil) then
  begin
    idx := FConnections.IndexOf(AConn);
    if idx >= 0 then
      FConnections.Delete(idx);
  end;
end;

procedure TFloriaFTMLItem.ClearSavedStateProps();
var
  i: Int32;
begin
  if JSHeapIsAlive(Heap, FHeapId) then
    for i := 0 to High(FSavedStateProps) do
      JSReleaseValue(FSavedStateProps[i].SavedValue);
  SetLength(FSavedStateProps, 0);
end;

procedure TFloriaFTMLItem.RestoreStateProps();
var
  i: Int32;
  entry: TFloriaFTMLSavedStateProp;
begin
  for i := High(FSavedStateProps) downto 0 do
  begin
    entry := FSavedStateProps[i];
    if entry.TargetItem <> nil then
    begin
      if (entry.SuspendedBinding <> nil) and (FBindingManager <> nil) then
      begin
        FBindingManager.SetBindingEnabled(entry.SuspendedBinding, True);
        FBindingManager.EvaluateBinding(entry.SuspendedBinding);
      end
      else
        entry.TargetItem.SetPropertyInternal(entry.PropName, entry.SavedValue, True);
    end;
    if JSHeapIsAlive(Heap, FHeapId) then
      JSReleaseValue(entry.SavedValue);
  end;
  SetLength(FSavedStateProps, 0);
end;

procedure TFloriaFTMLItem.ApplyStateName(const ANewState: string);
var
  oldState, pName: string;
  i, c, p, k, savedIdx: Int32;
  ch, targetItem: TFloriaFTMLItem;
  st: TFloriaFTMLStateItem;
  pc: TFloriaFTMLPropertyChanges;
  tr: TFloriaFTMLTransitionItem;
  pVal, curVal: TFloriaJSValue;
  animated, restoredByTransition: Boolean;
  prevEntries: array of TFloriaFTMLSavedStateProp;
begin
  if FIsTransitioningState or (ANewState = FCurrentStateName) then
    Exit;

  FIsTransitioningState := True;
  try
    oldState := FCurrentStateName;
    FCurrentStateName := ANewState;

    { Snapshot saved state entries from old state so transitions can animate restoration too }
    SetLength(prevEntries, Length(FSavedStateProps));
    for i := 0 to High(FSavedStateProps) do
      prevEntries[i] := FSavedStateProps[i];
    SetLength(FSavedStateProps, 0);

    for i := High(prevEntries) downto 0 do
    begin
      targetItem := prevEntries[i].TargetItem;
      pName := prevEntries[i].PropName;
      if targetItem <> nil then
      begin
        if (prevEntries[i].SuspendedBinding <> nil) and (FBindingManager <> nil) then
        begin
          FBindingManager.SetBindingEnabled(prevEntries[i].SuspendedBinding, True);
          FBindingManager.EvaluateBinding(prevEntries[i].SuspendedBinding);
        end
        else
        begin
          restoredByTransition := False;
          curVal := targetItem.GetProperty(pName);
          if FChildren <> nil then
          begin
            for c := 0 to FChildren.Count - 1 do
            begin
              ch := TFloriaFTMLItem(FChildren[c]);
              if (ch is TFloriaFTMLTransitionItem) then
              begin
                tr := TFloriaFTMLTransitionItem(ch);
                if tr.MatchesStates(oldState, ANewState) and
                   tr.TryAnimateTargetProperty(targetItem, pName, curVal, prevEntries[i].SavedValue) then
                begin
                  restoredByTransition := True;
                  Break;
                end;
              end;
            end;
          end;
          if not restoredByTransition then
            targetItem.SetPropertyFromBehavior(pName, prevEntries[i].SavedValue);
        end;
      end;
      if JSHeapIsAlive(Heap, FHeapId) then
        JSReleaseValue(prevEntries[i].SavedValue);
    end;
    SetLength(prevEntries, 0);

    if (ANewState = '') or (FChildren = nil) then
      Exit;

    { Find matching State child }
    st := nil;
    for i := 0 to FChildren.Count - 1 do
    begin
      ch := TFloriaFTMLItem(FChildren[i]);
      if (ch is TFloriaFTMLStateItem) and (ch.GetPropertyAsString('name', '') = ANewState) then
      begin
        st := TFloriaFTMLStateItem(ch);
        Break;
      end;
    end;
    if st = nil then Exit;

    for i := 0 to st.ChildCount() - 1 do
    begin
      ch := st.GetChild(i);
      if not (ch is TFloriaFTMLPropertyChanges) then Continue;
      pc := TFloriaFTMLPropertyChanges(ch);

      pVal := pc.GetProperty('target');
      if pVal.IsObject() and (pVal.ObjVal is TFloriaFTMLItem) then
        targetItem := TFloriaFTMLItem(pVal.ObjVal)
      else
        targetItem := Self;

      for p := 0 to pc.GetOverrideCount() - 1 do
      begin
        if not pc.GetOverridePair(p, pName, pVal) then Continue;
        curVal := targetItem.GetProperty(pName);

        savedIdx := Length(FSavedStateProps);
        SetLength(FSavedStateProps, savedIdx + 1);
        FSavedStateProps[savedIdx].TargetItem := targetItem;
        FSavedStateProps[savedIdx].PropName := pName;
        FSavedStateProps[savedIdx].SavedValue := curVal;
        JSRetainValue(curVal);
        FSavedStateProps[savedIdx].SuspendedBinding := targetItem.GetBinding(pName);
        if (FSavedStateProps[savedIdx].SuspendedBinding <> nil) and (FBindingManager <> nil) then
          FBindingManager.SetBindingEnabled(FSavedStateProps[savedIdx].SuspendedBinding, False);

        animated := False;
        for c := 0 to FChildren.Count - 1 do
        begin
          if TObject(FChildren[c]) is TFloriaFTMLTransitionItem then
          begin
            tr := TFloriaFTMLTransitionItem(FChildren[c]);
            if tr.MatchesStates(oldState, ANewState) and
               tr.TryAnimateTargetProperty(targetItem, pName, curVal, pVal) then
            begin
              animated := True;
              Break;
            end;
          end;
        end;

        if not animated then
        begin
          k := targetItem.FindPropertyIndex(pName);
          if (k >= 0) and targetItem.FFTMLProperties[k].HasBinding then
            targetItem.SetPropertyFromBehavior(pName, pVal)
          else
            targetItem.SetPropertyInternal(pName, pVal, True);
        end;
      end;
    end;
  finally
    FIsTransitioningState := False;
  end;
end;

procedure TFloriaFTMLItem.NotifyChildRemovedFromSubtree(AChild: TFloriaFTMLItem);
begin
  ChildSubtreeReleased(AChild);
end;

function TFloriaFTMLItem.ChildCount(): Int32;
begin
  if FChildren <> nil then
    Result := FChildren.Count
  else
    Result := 0;
end;

function TFloriaFTMLItem.GetChild(AIndex: Int32): TFloriaFTMLItem;
begin
  if (FChildren <> nil) and (AIndex >= 0) and (AIndex < FChildren.Count) then
    Result := TFloriaFTMLItem(FChildren[AIndex])
  else
    Result := nil;
end;

function TFloriaFTMLItem.FindById(const AId: string): TFloriaFTMLItem;
var
  i: Int32;
  child, found: TFloriaFTMLItem;
begin
  if (AId <> '') and (FId = AId) then
    Exit(Self);

  if FChildren <> nil then
  begin
    for i := 0 to FChildren.Count - 1 do
    begin
      child := TFloriaFTMLItem(FChildren[i]);
      found := child.FindById(AId);
      if found <> nil then
        Exit(found);
    end;
  end;

  Result := nil;
end;

function TFloriaFTMLItem.FindChild(const AName: string): TFloriaFTMLItem;
var
  i: Int32;
  child: TFloriaFTMLItem;
begin
  if FChildren <> nil then
  begin
    for i := 0 to FChildren.Count - 1 do
    begin
      child := TFloriaFTMLItem(FChildren[i]);
      if (child.Id = AName) or (child.TypeName = AName) then
        Exit(child);
    end;
  end;
  Result := nil;
end;

function TFloriaFTMLItem.FindPropertyIndex(const AName: string): Int32;
var
  i: Int32;
begin
  for i := 0 to FFTMLPropCount - 1 do
  begin
    if FFTMLProperties[i].Name = AName then
      Exit(i);
  end;
  Result := -1;
end;

function TFloriaFTMLItem.DefineProperty(const AName: string; const ADefault: TFloriaJSValue): Int32;
var
  idx: Int32;
begin
  idx := FindPropertyIndex(AName);
  if idx >= 0 then
  begin
    { The property owns the value it stores: the value that is replaced gives
      up its reference and the new value takes a reference over. }
    JSReleaseValue(FFTMLProperties[idx].Value);
    FFTMLProperties[idx].Value := ADefault;
    JSRetainValue(ADefault);
    Exit(idx);
  end;

  if FFTMLPropCount >= Length(FFTMLProperties) then
  begin
    if Length(FFTMLProperties) = 0 then
      SetLength(FFTMLProperties, 8)
    else
      SetLength(FFTMLProperties, Length(FFTMLProperties) * 2);
  end;

  FFTMLProperties[FFTMLPropCount].Name := AName;
  FFTMLProperties[FFTMLPropCount].Value := ADefault;
  JSRetainValue(ADefault);
  FFTMLProperties[FFTMLPropCount].HasBinding := False;
  FFTMLProperties[FFTMLPropCount].BindingRef := nil;
  FFTMLProperties[FFTMLPropCount].PropType := '';
  FFTMLProperties[FFTMLPropCount].IsReadOnly := False;
  FFTMLProperties[FFTMLPropCount].IsAlias := False;
  FFTMLProperties[FFTMLPropCount].AliasTargetItem := nil;
  FFTMLProperties[FFTMLPropCount].AliasTargetProp := '';
  idx := FFTMLPropCount;
  Inc(FFTMLPropCount);
  Result := idx;
end;

function CoerceFTMLTypedValue(const APropType: string; const AValue: TFloriaJSValue): TFloriaJSValue;
var
  t: string;
  n: Float64;
begin
  t := LowerCase(APropType);
  if (t = '') or (t = 'var') or (t = 'variant') or (t = 'list') or (t = 'alias') then
    Exit(AValue);
  if (t = 'int') or (t = 'integer') then
  begin
    n := AValue.ToNumber();
    if IsNan(n) or IsInfinite(n) then
      Exit(JSMakeNumber(0.0));
    Exit(JSMakeNumber(Trunc(n)));
  end;
  if (t = 'real') or (t = 'double') or (t = 'number') or (t = 'float') then
    Exit(JSMakeNumber(AValue.ToNumber()));
  if (t = 'bool') or (t = 'boolean') then
    Exit(JSMakeBoolean(AValue.ToBoolean()));
  if (t = 'string') or (t = 'color') or (t = 'url') then
    Exit(JSMakeString(AValue.ToString()));
  Result := AValue;
end;

procedure TFloriaFTMLItem.SetPropertyType(const AName, APropType: string);
var
  idx: Int32;
begin
  if AName = '' then Exit;
  idx := FindPropertyIndex(AName);
  if idx < 0 then
    idx := DefineProperty(AName, JSMakeUndefined());
  FFTMLProperties[idx].PropType := APropType;
end;

procedure TFloriaFTMLItem.SetPropertyReadOnly(const AName: string; AReadOnly: Boolean);
var
  idx: Int32;
begin
  if AName = '' then Exit;
  idx := FindPropertyIndex(AName);
  if idx >= 0 then
    FFTMLProperties[idx].IsReadOnly := AReadOnly;
end;

procedure TFloriaFTMLItem.AddAliasWatcher(ASourceItem: TFloriaFTMLItem;
  const ASourceProp, ATargetProp: string);
begin
  if (ASourceItem = nil) or (ASourceProp = '') or (ATargetProp = '') then Exit;
  if FAliasWatcherCount >= Length(FAliasWatchers) then
    SetLength(FAliasWatchers, (FAliasWatcherCount + 1) * 2);
  FAliasWatchers[FAliasWatcherCount].SourceItem := ASourceItem;
  FAliasWatchers[FAliasWatcherCount].SourceProp := ASourceProp;
  FAliasWatchers[FAliasWatcherCount].TargetProp := ATargetProp;
  Inc(FAliasWatcherCount);
end;

procedure TFloriaFTMLItem.ConfigureAliasProperty(const AName: string;
  ATargetItem: TFloriaFTMLItem; const ATargetProp: string);
var
  idx: Int32;
begin
  if (AName = '') or (ATargetItem = nil) or (ATargetProp = '') then Exit;
  idx := FindPropertyIndex(AName);
  if idx < 0 then
    idx := DefineProperty(AName, JSMakeUndefined());
  FFTMLProperties[idx].IsAlias := True;
  FFTMLProperties[idx].AliasTargetItem := ATargetItem;
  FFTMLProperties[idx].AliasTargetProp := ATargetProp;
  if (ATargetItem <> Self) or (ATargetProp <> AName) then
    ATargetItem.AddAliasWatcher(Self, AName, ATargetProp);
end;

procedure TFloriaFTMLItem.NotifyAliasTargetChanged(const ASrcProp: string; const AValue: TFloriaJSValue);
begin
  if FBindingManager <> nil then
    FBindingManager.NotifyPropertyChanged(Self, ASrcProp);
  EmitSignal(ASrcProp + 'Changed', JSArgs1(AValue));
end;

procedure TFloriaFTMLItem.ClearAliasLinks();
var
  i: Int32;
begin
  for i := 0 to FFTMLPropCount - 1 do
    FFTMLProperties[i].AliasTargetItem := nil;
  FAliasWatcherCount := 0;
  SetLength(FAliasWatchers, 0);
  FDefaultChildTarget := nil;
end;

procedure TFloriaFTMLItem.RememberHeap(AHeap: TFloriaJSHeap);
begin
  { The identifier of the heap tells it apart from a heap that reuses the
    memory of a dead one. }
  if AHeap <> nil then
    FHeapId := AHeap.Id
  else
    FHeapId := 0;
end;

function FTMLItemDestroyMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  item: TFloriaFTMLItem;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLItem) then
  begin
    item := TFloriaFTMLItem(AThis.ObjVal);
    if (item.Engine <> nil) and (item.Engine is IFloriaFTMLEngineContext) then
      (item.Engine as IFloriaFTMLEngineContext).ReleaseDynamicSubtree(item);
  end;
end;

function TFloriaFTMLItem.GetOrDefineNativeMethod(const AName: string; AProc: TFloriaJSNativeProc): TFloriaJSValue;
var
  idx: Int32;
  fn: TFloriaJSFunction;
begin
  idx := FindPropertyIndex(AName);
  if (idx >= 0) and (FFTMLProperties[idx].Value.Kind = fjstFunction) then
    Exit(FFTMLProperties[idx].Value);
  if JSHeapIsAlive(Heap, FHeapId) and (Heap <> nil) then
  begin
    fn := Heap.NewNativeFunction(AName, AProc);
    Result := JSMakeFunction(fn);
    DefineProperty(AName, Result);
    Exit;
  end;
  Result := JSMakeUndefined();
end;

function TFloriaFTMLItem.GetChildrenAsJSArray(): TFloriaJSValue;
var
  arr: TFloriaJSArray;
  i: Int32;
begin
  { The array is created by the heap when the item belongs to one, so that it
    can be reclaimed once nothing refers to it any more. }
  if Heap <> nil then
    arr := Heap.NewArray()
  else
    arr := TFloriaJSArray.Create();
  if FChildren <> nil then
  begin
    for i := 0 to FChildren.Count - 1 do
      arr.Push(JSMakeObject(TFloriaFTMLItem(FChildren[i])));
  end;
  Result := JSMakeObject(arr);
end;

function TFloriaFTMLItem.GetPropertyWithReceiver(const AName: string; AReceiver: TFloriaJSObject): TFloriaJSValue;
var
  idx, geomSlot: Int32;
begin
  // Special meta-properties
  if AName = 'id' then
    Exit(JSMakeString(FId));
  if AName = 'parent' then
  begin
    if FParent <> nil then
      Exit(JSMakeObject(FParent))
    else
      Exit(JSMakeNull());
  end;
  if AName = 'children' then
    Exit(GetChildrenAsJSArray());
  if AName = 'destroy' then
    Exit(GetOrDefineNativeMethod('destroy', @FTMLItemDestroyMethod));

  // Semantic anchor line getters
  if AName = 'left' then
  begin
    if FBindingManager <> nil then
      FBindingManager.RecordPropertyRead(Self, 'x');
    Exit(JSMakeObject(GetAnchorLine(faeLeft)));
  end;
  if AName = 'right' then
  begin
    if FBindingManager <> nil then
    begin
      FBindingManager.RecordPropertyRead(Self, 'x');
      FBindingManager.RecordPropertyRead(Self, 'width');
    end;
    Exit(JSMakeObject(GetAnchorLine(faeRight)));
  end;
  if AName = 'top' then
  begin
    if FBindingManager <> nil then
      FBindingManager.RecordPropertyRead(Self, 'y');
    Exit(JSMakeObject(GetAnchorLine(faeTop)));
  end;
  if AName = 'bottom' then
  begin
    if FBindingManager <> nil then
    begin
      FBindingManager.RecordPropertyRead(Self, 'y');
      FBindingManager.RecordPropertyRead(Self, 'height');
    end;
    Exit(JSMakeObject(GetAnchorLine(faeBottom)));
  end;
  if AName = 'horizontalCenter' then
  begin
    if FBindingManager <> nil then
    begin
      FBindingManager.RecordPropertyRead(Self, 'x');
      FBindingManager.RecordPropertyRead(Self, 'width');
    end;
    Exit(JSMakeObject(GetAnchorLine(faeHorizontalCenter)));
  end;
  if AName = 'verticalCenter' then
  begin
    if FBindingManager <> nil then
    begin
      FBindingManager.RecordPropertyRead(Self, 'y');
      FBindingManager.RecordPropertyRead(Self, 'height');
    end;
    Exit(JSMakeObject(GetAnchorLine(faeVerticalCenter)));
  end;
  if AName = 'baseline' then
  begin
    if FBindingManager <> nil then
    begin
      FBindingManager.RecordPropertyRead(Self, 'y');
      FBindingManager.RecordPropertyRead(Self, 'height');
    end;
    Exit(JSMakeObject(GetAnchorLine(faeBaseline)));
  end;

  // QML Layout.* compatibility aliases
  if AName = 'Layout.fillWidth' then
    Exit(JSMakeBoolean(GetFlexGrow() > 0.0));
  if AName = 'Layout.fillHeight' then
    Exit(JSMakeBoolean(GetFlexGrow() > 0.0));
  if AName = 'Layout.preferredWidth' then
    Exit(JSMakeNumber(GetWidth()));
  if AName = 'Layout.preferredHeight' then
    Exit(JSMakeNumber(GetHeight()));
  if AName = 'Layout.column' then
    Exit(JSMakeNumber(GetGridColumn()));
  if AName = 'Layout.row' then
    Exit(JSMakeNumber(GetGridRow()));
  if (AName = 'Layout.columnSpan') or (AName = 'Layout.colSpan') then
    Exit(JSMakeNumber(GetColSpan()));
  if AName = 'Layout.rowSpan' then
    Exit(JSMakeNumber(GetRowSpan()));
  if AName = 'Layout.alignment' then
    Exit(JSMakeString(GetAlignSelf()));

  { Geometry reads are the hot path for layout bindings. Use the cached value
    while still recording the dependency. }
  geomSlot := GeometrySlot(AName);
  if (geomSlot >= 0) and FGeomValid[geomSlot] then
  begin
    if FBindingManager <> nil then
      FBindingManager.RecordPropertyRead(Self, AName);
    Exit(JSMakeNumber(FGeomValue[geomSlot]));
  end;

  // Record reactive property dependency if binding evaluation is active
  if FBindingManager <> nil then
    FBindingManager.RecordPropertyRead(Self, AName);

  idx := FindPropertyIndex(AName);
  if idx >= 0 then
  begin
    if FFTMLProperties[idx].IsAlias and (FFTMLProperties[idx].AliasTargetItem <> nil) then
      Exit(FFTMLProperties[idx].AliasTargetItem.GetPropertyWithReceiver(
        FFTMLProperties[idx].AliasTargetProp, FFTMLProperties[idx].AliasTargetItem));
    Exit(FFTMLProperties[idx].Value);
  end;

  // Fallback to base object property (e.g. attached methods or prototypes)
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLItem.GetProperty(const AName: string): TFloriaJSValue;
begin
  Result := GetPropertyWithReceiver(AName, Self);
end;

procedure TFloriaFTMLItem.SetProperty(const AName: string; const AValue: TFloriaJSValue);
begin
  SetPropertyInternal(AName, AValue, False);
end;

procedure TFloriaFTMLItem.SetPropertyFromBinding(const AName: string; const AValue: TFloriaJSValue);
begin
  SetPropertyInternal(AName, AValue, True);
end;

procedure TFloriaFTMLItem.SetPropertyFromBehavior(const AName: string; const AValue: TFloriaJSValue);
begin
  Inc(FBehaviorWriteDepth);
  try
    SetPropertyInternal(AName, AValue, True);
  finally
    Dec(FBehaviorWriteDepth);
  end;
end;

function TFloriaFTMLItem.GeometrySlot(const AName: string): Int32;
begin
  if AName = 'x' then Exit(0);
  if AName = 'y' then Exit(1);
  if AName = 'width' then Exit(2);
  if AName = 'height' then Exit(3);
  Result := -1;
end;

procedure TFloriaFTMLItem.SetPropertyInternal(const AName: string; const AValue: TFloriaJSValue; AFromBinding: Boolean);
var
  idx, geomSlot, wIdx: Int32;
  oldVal, effVal, coercedVal: TFloriaJSValue;
  valChanged: Boolean;
  newParent, oldParent: TFloriaFTMLItem;
begin
  if AName = 'id' then
  begin
    FId := AValue.ToString();
    Exit;
  end;

  if AName = 'parent' then
  begin
    newParent := nil;
    if AValue.IsObject() and (AValue.ObjVal is TFloriaFTMLItem) then
      newParent := TFloriaFTMLItem(AValue.ObjVal);
    if newParent <> FParent then
    begin
      oldParent := FParent;
      if oldParent <> nil then
      begin
        if (FEngine <> nil) and (FEngine is IFloriaFTMLEngineContext) then
          (FEngine as IFloriaFTMLEngineContext).NotifyDynamicItemRemoving(oldParent, Self);
        oldParent.RemoveChild(Self);
      end;
      if newParent <> nil then
      begin
        newParent.AddChild(Self);
        if (FEngine <> nil) and (FEngine is IFloriaFTMLEngineContext) then
        begin
          (FEngine as IFloriaFTMLEngineContext).NotifyDynamicItemInserted(newParent, Self);
          (FEngine as IFloriaFTMLEngineContext).RequestRelayout(newParent);
        end;
      end;
    end;
    Exit;
  end;

  effVal := AValue;

  // Handle Layout.* aliases
  if AName = 'Layout.fillWidth' then
  begin
    if AValue.ToBoolean() then
      SetPropertyInternal('flexGrow', JSMakeNumber(1.0), AFromBinding)
    else
      SetPropertyInternal('flexGrow', JSMakeNumber(0.0), AFromBinding);
  end
  else if AName = 'Layout.fillHeight' then
  begin
    if AValue.ToBoolean() then
      SetPropertyInternal('flexGrow', JSMakeNumber(1.0), AFromBinding)
    else
      SetPropertyInternal('flexGrow', JSMakeNumber(0.0), AFromBinding);
  end
  else if AName = 'Layout.preferredWidth' then
  begin
    SetPropertyInternal('width', JSMakeNumber(AValue.ToNumber()), AFromBinding);
  end
  else if AName = 'Layout.preferredHeight' then
  begin
    SetPropertyInternal('height', JSMakeNumber(AValue.ToNumber()), AFromBinding);
  end
  else if AName = 'Layout.column' then
  begin
    SetPropertyInternal('gridColumn', JSMakeNumber(Round(AValue.ToNumber())), AFromBinding);
  end
  else if AName = 'Layout.row' then
  begin
    SetPropertyInternal('gridRow', JSMakeNumber(Round(AValue.ToNumber())), AFromBinding);
  end
  else if (AName = 'Layout.columnSpan') or (AName = 'Layout.colSpan') then
  begin
    SetPropertyInternal('colSpan', JSMakeNumber(Round(AValue.ToNumber())), AFromBinding);
  end
  else if AName = 'Layout.rowSpan' then
  begin
    SetPropertyInternal('rowSpan', JSMakeNumber(Round(AValue.ToNumber())), AFromBinding);
  end
  else if AName = 'Layout.alignment' then
  begin
    SetPropertyInternal('alignSelf', JSMakeString(AValue.ToString()), AFromBinding);
  end;

  idx := FindPropertyIndex(AName);
  if idx >= 0 then
  begin
    if FFTMLProperties[idx].IsReadOnly and (not AFromBinding) then
      raise EFloriaJSThrow.Create(JSMakeString('TypeError: Cannot assign to readonly property "' + AName + '"'));

    if FFTMLProperties[idx].IsAlias and (FFTMLProperties[idx].AliasTargetItem <> nil) then
    begin
      FFTMLProperties[idx].AliasTargetItem.SetPropertyInternal(
        FFTMLProperties[idx].AliasTargetProp, effVal, AFromBinding);
      Exit;
    end;

    if FFTMLProperties[idx].PropType <> '' then
    begin
      coercedVal := CoerceFTMLTypedValue(FFTMLProperties[idx].PropType, effVal);
      effVal := coercedVal;
    end;

    oldVal := FFTMLProperties[idx].Value;
    valChanged := not JSStrictEqual(oldVal, effVal);
    if valChanged and (FBehaviorWriteDepth = 0) and (not FIsTransitioningState) and (FBehaviors <> nil) then
    begin
      for wIdx := 0 to FBehaviors.Count - 1 do
      begin
        if TFloriaFTMLBehaviorItem(FBehaviors[wIdx]).MatchesProperty(AName) and
           TFloriaFTMLBehaviorItem(FBehaviors[wIdx]).TriggerTransition(oldVal, effVal) then
        begin
          if (not AFromBinding) and FFTMLProperties[idx].HasBinding then
          begin
            FFTMLProperties[idx].HasBinding := False;
            FFTMLProperties[idx].BindingRef := nil;
            if FBindingManager <> nil then
              FBindingManager.RemoveBindingsForTarget(Self, AName);
          end;
          Exit;
        end;
      end;
    end;

    { The property owns the value it stores: the value that is replaced gives
      up its reference and the new value takes a reference over. }
    JSReleaseValue(oldVal);
    FFTMLProperties[idx].Value := effVal;
    JSRetainValue(effVal);
  end
  else
  begin
    idx := DefineProperty(AName, effVal);
    valChanged := True;
  end;

  geomSlot := GeometrySlot(AName);
  if geomSlot >= 0 then
  begin
    if effVal.IsNumber() then
    begin
      FGeomValue[geomSlot] := effVal.NumVal;
      FGeomIndex[geomSlot] := idx;
      FGeomValid[geomSlot] := True;
    end
    else
      FGeomValid[geomSlot] := False;
  end;

  // Assignment from script or host explicitly breaks existing binding
  if not AFromBinding then
  begin
    if FFTMLProperties[idx].HasBinding then
    begin
      FFTMLProperties[idx].HasBinding := False;
      FFTMLProperties[idx].BindingRef := nil;
      if FBindingManager <> nil then
        FBindingManager.RemoveBindingsForTarget(Self, AName);
    end;
  end;

  // Anchors target tracking and resolution
  if (Copy(AName, 0, 8) = 'anchors.') or (AName = 'anchors') then
  begin
    if effVal.IsObject() then
    begin
      if effVal.ObjVal is TFloriaFTMLAnchorLine then
        RegisterAnchorTarget(TFloriaFTMLAnchorLine(effVal.ObjVal).Item)
      else if effVal.ObjVal is TFloriaFTMLItem then
        RegisterAnchorTarget(TFloriaFTMLItem(effVal.ObjVal));
    end;
    ResolveAnchors();
  end;

  if valChanged then
  begin
    // Notify binding manager to propagate changes to dependent bindings
    if FBindingManager <> nil then
      FBindingManager.NotifyPropertyChanged(Self, AName);

    // Notify any aliases pointing at this property
    for wIdx := 0 to FAliasWatcherCount - 1 do
    begin
      if (FAliasWatchers[wIdx].TargetProp = AName) and (FAliasWatchers[wIdx].SourceItem <> nil) then
        FAliasWatchers[wIdx].SourceItem.NotifyAliasTargetChanged(FAliasWatchers[wIdx].SourceProp, effVal);
    end;

    // Emit property change signal: on<PropName>Changed (e.g. onWidthChanged)
    EmitSignal(AName + 'Changed', JSArgs1(effVal));
    OnPropertyUpdated(AName, effVal);

    if (AName = 'x') or (AName = 'y') or (AName = 'width') or (AName = 'height') then
    begin
      NotifyAnchorDependents();
      if ((AName = 'width') or (AName = 'height')) and HasAnchors() then
        ResolveAnchors();
    end;
  end;
end;

function TFloriaFTMLItem.HasProperty(const AName: string): Boolean;
begin
  if (AName = 'id') or (AName = 'parent') or (AName = 'children') or (AName = 'destroy') then
    Exit(True);

  if (AName = 'left') or (AName = 'right') or (AName = 'top') or (AName = 'bottom') or
     (AName = 'horizontalCenter') or (AName = 'verticalCenter') or (AName = 'baseline') then
    Exit(True);

  if Copy(AName, 0, 7) = 'Layout.' then
    Exit(True);

  if FindPropertyIndex(AName) >= 0 then
    Exit(True);

  Result := inherited HasProperty(AName);
end;

function TFloriaFTMLItem.GetAnchorLine(AEdge: TFloriaAnchorEdge): TFloriaFTMLAnchorLine;
begin
  if FAnchorLines[AEdge] = nil then
    FAnchorLines[AEdge] := TFloriaFTMLAnchorLine.Create(Self, AEdge);
  Result := FAnchorLines[AEdge];
end;

procedure TFloriaFTMLItem.RegisterAnchorTarget(ATarget: TFloriaFTMLItem);
begin
  if (ATarget = nil) or (ATarget = Self) then Exit;
  if FAnchorTargets.IndexOf(ATarget) < 0 then
  begin
    FAnchorTargets.Add(ATarget);
    ATarget.AddAnchorDependent(Self);
  end;
end;

procedure TFloriaFTMLItem.UnregisterAnchorTarget(ATarget: TFloriaFTMLItem);
var
  idx: Int32;
begin
  if (ATarget = nil) or (FAnchorTargets = nil) then Exit;
  idx := FAnchorTargets.IndexOf(ATarget);
  if idx >= 0 then
    FAnchorTargets.Delete(idx);
end;

procedure TFloriaFTMLItem.AddAnchorDependent(AItem: TFloriaFTMLItem);
begin
  if (AItem = nil) or (AItem = Self) then Exit;
  if (FAnchorDependents <> nil) and (FAnchorDependents.IndexOf(Pointer(AItem)) < 0) then
    FAnchorDependents.Add(Pointer(AItem));
end;

procedure TFloriaFTMLItem.RemoveAnchorDependent(AItem: TFloriaFTMLItem);
var
  idx: Int32;
begin
  if (AItem = nil) or (FAnchorDependents = nil) then Exit;
  idx := FAnchorDependents.IndexOf(Pointer(AItem));
  if idx >= 0 then
    FAnchorDependents.Delete(idx);
end;

procedure TFloriaFTMLItem.NotifyAnchorDependents();
var
  i: Int32;
  dep: TFloriaFTMLItem;
begin
  if FAnchorDependents <> nil then
  begin
    for i := 0 to FAnchorDependents.Count - 1 do
    begin
      dep := TFloriaFTMLItem(FAnchorDependents[i]);
      if dep <> nil then
        dep.ResolveAnchors();
    end;
  end;
end;

function TFloriaFTMLItem.GetAnchorCoord(ATarget: TFloriaFTMLItem; AEdge: TFloriaAnchorEdge; AParent: TFloriaFTMLItem): Float64;
var
  cur: TFloriaFTMLItem;
  relX, relY: Float64;
begin
  if ATarget = nil then Exit(0.0);

  relX := 0.0;
  relY := 0.0;
  cur := ATarget;
  while (cur <> nil) and (cur <> AParent) do
  begin
    relX := relX + cur.X;
    relY := relY + cur.Y;
    cur := cur.Parent;
  end;

  case AEdge of
    faeLeft: Result := relX;
    faeRight: Result := relX + ATarget.Width;
    faeHorizontalCenter: Result := relX + (ATarget.Width / 2.0);
    faeTop: Result := relY;
    faeBottom: Result := relY + ATarget.Height;
    faeVerticalCenter: Result := relY + (ATarget.Height / 2.0);
    faeBaseline: Result := relY + ATarget.Height;
  else
    Result := 0.0;
  end;
end;

function TFloriaFTMLItem.HasAnchors(): Boolean;
begin
  Result := (FindPropertyIndex('anchors.left') >= 0) or
            (FindPropertyIndex('anchors.right') >= 0) or
            (FindPropertyIndex('anchors.top') >= 0) or
            (FindPropertyIndex('anchors.bottom') >= 0) or
            (FindPropertyIndex('anchors.fill') >= 0) or
            (FindPropertyIndex('anchors.centerIn') >= 0) or
            (FindPropertyIndex('anchors.horizontalCenter') >= 0) or
            (FindPropertyIndex('anchors.verticalCenter') >= 0);
end;

procedure TFloriaFTMLItem.ResolveAnchors();
var
  v: TFloriaJSValue;
  hasLeft, hasRight, hasTop, hasBottom: Boolean;
  hasHCenter, hasVCenter: Boolean;
  hasFill, hasCenterIn: Boolean;
  leftLine, rightLine, topLine, bottomLine: TFloriaFTMLAnchorLine;
  hCenterLine, vCenterLine: TFloriaFTMLAnchorLine;
  fillItem, centerInItem: TFloriaFTMLItem;
  mAll, mLeft, mRight, mTop, mBottom: Float64;
  hOffset, vOffset: Float64;
  leftCoord, rightCoord, topCoord, bottomCoord: Float64;
  hCenterCoord, vCenterCoord: Float64;
  newX, newY, newW, newH: Float64;
  geomChanged: Boolean;
begin
  if FIsResolvingAnchors then Exit;
  if (FParent <> nil) and IsLayoutContainer(FParent) then
    Exit; // Layout container governs positioning

  FIsResolvingAnchors := True;
  try
    leftLine := nil;
    rightLine := nil;
    topLine := nil;
    bottomLine := nil;
    hCenterLine := nil;
    vCenterLine := nil;
    fillItem := nil;
    centerInItem := nil;

    v := GetProperty('anchors.fill');
    hasFill := v.IsObject() and (v.ObjVal is TFloriaFTMLItem);
    if hasFill then
      fillItem := TFloriaFTMLItem(v.ObjVal);

    v := GetProperty('anchors.centerIn');
    hasCenterIn := v.IsObject() and (v.ObjVal is TFloriaFTMLItem);
    if hasCenterIn then
      centerInItem := TFloriaFTMLItem(v.ObjVal);

    v := GetProperty('anchors.left');
    hasLeft := v.IsObject() and (v.ObjVal is TFloriaFTMLAnchorLine) and
               IsHorizontalAnchorEdge(TFloriaFTMLAnchorLine(v.ObjVal).Edge);
    if hasLeft then leftLine := TFloriaFTMLAnchorLine(v.ObjVal);

    v := GetProperty('anchors.right');
    hasRight := v.IsObject() and (v.ObjVal is TFloriaFTMLAnchorLine) and
                IsHorizontalAnchorEdge(TFloriaFTMLAnchorLine(v.ObjVal).Edge);
    if hasRight then rightLine := TFloriaFTMLAnchorLine(v.ObjVal);

    v := GetProperty('anchors.top');
    hasTop := v.IsObject() and (v.ObjVal is TFloriaFTMLAnchorLine) and
              IsVerticalAnchorEdge(TFloriaFTMLAnchorLine(v.ObjVal).Edge);
    if hasTop then topLine := TFloriaFTMLAnchorLine(v.ObjVal);

    v := GetProperty('anchors.bottom');
    hasBottom := v.IsObject() and (v.ObjVal is TFloriaFTMLAnchorLine) and
                 IsVerticalAnchorEdge(TFloriaFTMLAnchorLine(v.ObjVal).Edge);
    if hasBottom then bottomLine := TFloriaFTMLAnchorLine(v.ObjVal);

    v := GetProperty('anchors.horizontalCenter');
    hasHCenter := v.IsObject() and (v.ObjVal is TFloriaFTMLAnchorLine) and
                  IsHorizontalAnchorEdge(TFloriaFTMLAnchorLine(v.ObjVal).Edge);
    if hasHCenter then hCenterLine := TFloriaFTMLAnchorLine(v.ObjVal);

    v := GetProperty('anchors.verticalCenter');
    hasVCenter := v.IsObject() and (v.ObjVal is TFloriaFTMLAnchorLine) and
                  IsVerticalAnchorEdge(TFloriaFTMLAnchorLine(v.ObjVal).Edge);
    if hasVCenter then vCenterLine := TFloriaFTMLAnchorLine(v.ObjVal);

    if not (hasFill or hasCenterIn or hasLeft or hasRight or hasTop or hasBottom or hasHCenter or hasVCenter) then
      Exit;

    mAll := GetPropertyAsNumber('anchors.margins', 0.0);
    mLeft := GetPropertyAsNumber('anchors.leftMargin', mAll);
    mRight := GetPropertyAsNumber('anchors.rightMargin', mAll);
    mTop := GetPropertyAsNumber('anchors.topMargin', mAll);
    mBottom := GetPropertyAsNumber('anchors.bottomMargin', mAll);
    hOffset := GetPropertyAsNumber('anchors.horizontalCenterOffset', 0.0);
    vOffset := GetPropertyAsNumber('anchors.verticalCenterOffset', 0.0);

    newX := X;
    newW := Width;
    newY := Y;
    newH := Height;

    // Horizontal resolution
    if hasFill and (fillItem <> nil) then
    begin
      leftCoord := GetAnchorCoord(fillItem, faeLeft, FParent) + mLeft;
      rightCoord := GetAnchorCoord(fillItem, faeRight, FParent) - mRight;
      newX := leftCoord;
      newW := Max(0.0, rightCoord - leftCoord);
    end
    else if hasLeft and hasRight then
    begin
      leftCoord := GetAnchorCoord(leftLine.Item, leftLine.Edge, FParent) + mLeft;
      rightCoord := GetAnchorCoord(rightLine.Item, rightLine.Edge, FParent) - mRight;
      newX := leftCoord;
      newW := Max(0.0, rightCoord - leftCoord);
    end
    else if hasLeft then
    begin
      leftCoord := GetAnchorCoord(leftLine.Item, leftLine.Edge, FParent) + mLeft;
      newX := leftCoord;
    end
    else if hasRight then
    begin
      rightCoord := GetAnchorCoord(rightLine.Item, rightLine.Edge, FParent) - mRight;
      newX := rightCoord - newW;
    end
    else if hasCenterIn and (centerInItem <> nil) then
    begin
      hCenterCoord := GetAnchorCoord(centerInItem, faeHorizontalCenter, FParent) + hOffset;
      newX := hCenterCoord - (newW / 2.0);
    end
    else if hasHCenter then
    begin
      hCenterCoord := GetAnchorCoord(hCenterLine.Item, hCenterLine.Edge, FParent) + hOffset;
      newX := hCenterCoord - (newW / 2.0);
    end;

    // Vertical resolution
    if hasFill and (fillItem <> nil) then
    begin
      topCoord := GetAnchorCoord(fillItem, faeTop, FParent) + mTop;
      bottomCoord := GetAnchorCoord(fillItem, faeBottom, FParent) - mBottom;
      newY := topCoord;
      newH := Max(0.0, bottomCoord - topCoord);
    end
    else if hasTop and hasBottom then
    begin
      topCoord := GetAnchorCoord(topLine.Item, topLine.Edge, FParent) + mTop;
      bottomCoord := GetAnchorCoord(bottomLine.Item, bottomLine.Edge, FParent) - mBottom;
      newY := topCoord;
      newH := Max(0.0, bottomCoord - topCoord);
    end
    else if hasTop then
    begin
      topCoord := GetAnchorCoord(topLine.Item, topLine.Edge, FParent) + mTop;
      newY := topCoord;
    end
    else if hasBottom then
    begin
      bottomCoord := GetAnchorCoord(bottomLine.Item, bottomLine.Edge, FParent) - mBottom;
      newY := bottomCoord - newH;
    end
    else if hasCenterIn and (centerInItem <> nil) then
    begin
      vCenterCoord := GetAnchorCoord(centerInItem, faeVerticalCenter, FParent) + vOffset;
      newY := vCenterCoord - (newH / 2.0);
    end
    else if hasVCenter then
    begin
      vCenterCoord := GetAnchorCoord(vCenterLine.Item, vCenterLine.Edge, FParent) + vOffset;
      newY := vCenterCoord - (newH / 2.0);
    end;

    geomChanged := False;
    if Abs(newX - X) > 0.001 then
    begin
      SetPropertyInternal('x', JSMakeNumber(newX), True);
      geomChanged := True;
    end;
    if Abs(newY - Y) > 0.001 then
    begin
      SetPropertyInternal('y', JSMakeNumber(newY), True);
      geomChanged := True;
    end;
    if Abs(newW - Width) > 0.001 then
    begin
      SetPropertyInternal('width', JSMakeNumber(newW), True);
      geomChanged := True;
    end;
    if Abs(newH - Height) > 0.001 then
    begin
      SetPropertyInternal('height', JSMakeNumber(newH), True);
      geomChanged := True;
    end;

    if geomChanged then
      NotifyAnchorDependents();
  finally
    FIsResolvingAnchors := False;
  end;
end;

function TFloriaFTMLItem.GetFlexGrow(): Float64;
begin
  Result := GetPropertyAsNumber('flexGrow', 0.0);
end;

procedure TFloriaFTMLItem.SetFlexGrow(AVal: Float64);
begin
  SetProperty('flexGrow', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetFlexShrink(): Float64;
begin
  Result := GetPropertyAsNumber('flexShrink', 1.0);
end;

procedure TFloriaFTMLItem.SetFlexShrink(AVal: Float64);
begin
  SetProperty('flexShrink', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetFlexBasis(): Float64;
begin
  Result := GetPropertyAsNumber('flexBasis', 0.0);
end;

procedure TFloriaFTMLItem.SetFlexBasis(AVal: Float64);
begin
  SetProperty('flexBasis', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetAlignSelf(): string;
begin
  Result := GetPropertyAsString('alignSelf', 'auto');
end;

procedure TFloriaFTMLItem.SetAlignSelf(const AVal: string);
begin
  SetProperty('alignSelf', JSMakeString(AVal));
end;

function TFloriaFTMLItem.GetGridColumn(): Int32;
begin
  Result := Round(GetPropertyAsNumber('gridColumn', 0.0));
end;

procedure TFloriaFTMLItem.SetGridColumn(AVal: Int32);
begin
  SetProperty('gridColumn', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetGridRow(): Int32;
begin
  Result := Round(GetPropertyAsNumber('gridRow', 0.0));
end;

procedure TFloriaFTMLItem.SetGridRow(AVal: Int32);
begin
  SetProperty('gridRow', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetColSpan(): Int32;
begin
  Result := Round(GetPropertyAsNumber('colSpan', 1.0));
end;

procedure TFloriaFTMLItem.SetColSpan(AVal: Int32);
begin
  SetProperty('colSpan', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetRowSpan(): Int32;
begin
  Result := Round(GetPropertyAsNumber('rowSpan', 1.0));
end;

procedure TFloriaFTMLItem.SetRowSpan(AVal: Int32);
begin
  SetProperty('rowSpan', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetPropertyCount(): Int32;
begin
  Result := FFTMLPropCount;
end;

function TFloriaFTMLItem.GetPropertyName(AIndex: Int32): string;
begin
  if (AIndex >= 0) and (AIndex < FFTMLPropCount) then
    Result := FFTMLProperties[AIndex].Name
  else
    Result := '';
end;

function TFloriaFTMLItem.GetPropertyValue(AIndex: Int32): TFloriaJSValue;
begin
  if (AIndex >= 0) and (AIndex < FFTMLPropCount) then
    Result := FFTMLProperties[AIndex].Value
  else
    Result := JSMakeUndefined();
end;

function TFloriaFTMLItem.GetPropertyAsNumber(const AName: string; ADefault: Float64): Float64;
var
  val: TFloriaJSValue;
begin
  val := GetProperty(AName);
  if val.IsNumber() then
    Result := val.NumVal
  else if val.IsString() and TryStrToFloat(val.StrVal, Result) then
    { converted }
  else
    Result := ADefault;
end;

function TFloriaFTMLItem.GetPropertyAsString(const AName: string; const ADefault: string): string;
var
  val: TFloriaJSValue;
begin
  val := GetProperty(AName);
  if val.IsUndefined() or val.IsNull() then
    Result := ADefault
  else
    Result := val.ToString();
end;

function TFloriaFTMLItem.GetPropertyAsBoolean(const AName: string; ADefault: Boolean): Boolean;
var
  val: TFloriaJSValue;
begin
  val := GetProperty(AName);
  if val.IsBoolean() then
    Result := val.GetBoolVal()
  else
    Result := ADefault;
end;

procedure TFloriaFTMLItem.AttachBinding(const AName: string; ABinding: TObject);
var
  idx: Int32;
begin
  idx := FindPropertyIndex(AName);
  if idx < 0 then
    idx := DefineProperty(AName, JSMakeUndefined());

  FFTMLProperties[idx].HasBinding := True;
  FFTMLProperties[idx].BindingRef := ABinding;
end;

procedure TFloriaFTMLItem.DetachBinding(const AName: string);
var
  idx: Int32;
begin
  idx := FindPropertyIndex(AName);
  if (idx >= 0) and FFTMLProperties[idx].HasBinding then
  begin
    FFTMLProperties[idx].HasBinding := False;
    FFTMLProperties[idx].BindingRef := nil;
  end;
end;

function TFloriaFTMLItem.HasBinding(const AName: string): Boolean;
var
  idx: Int32;
begin
  idx := FindPropertyIndex(AName);
  Result := (idx >= 0) and FFTMLProperties[idx].HasBinding;
end;

function TFloriaFTMLItem.GetBinding(const AName: string): TObject;
var
  idx: Int32;
begin
  idx := FindPropertyIndex(AName);
  if (idx >= 0) and FFTMLProperties[idx].HasBinding then
    Result := FFTMLProperties[idx].BindingRef
  else
    Result := nil;
end;

function TFloriaFTMLItem.FindSignalIndex(const ASignalName: string): Int32;
var
  i: Int32;
begin
  for i := 0 to FFTMLSignalCount - 1 do
  begin
    if SameText(FFTMLSignals[i].SignalName, ASignalName) then
      Exit(i);
  end;
  Result := -1;
end;

procedure TFloriaFTMLItem.AddSignalHandler(const ASignalName: string; AHandler: TFloriaJSStmtNode;
  AScopeEnv: TFloriaJSEnvironment);
var
  idx: Int32;
  altName: string;
begin
  idx := FindSignalIndex(ASignalName);
  if (idx < 0) and (ASignalName <> '') then
  begin
    if (Length(ASignalName) > 2) and (Copy(ASignalName, 0, 2) = 'on') then
      altName := LowerCase(Copy(ASignalName, 2, 1)) + Copy(ASignalName, 3, Length(ASignalName) - 3)
    else
      altName := 'on' + UpperCase(Copy(ASignalName, 0, 1)) + Copy(ASignalName, 1, Length(ASignalName) - 1);
    idx := FindSignalIndex(altName);
  end;
  if idx >= 0 then
  begin
    if FFTMLSignals[idx].Bytecode <> nil then
      FFTMLSignals[idx].Bytecode.Release();
    FFTMLSignals[idx].Bytecode := nil;
    FFTMLSignals[idx].SignalName := ASignalName;
    FFTMLSignals[idx].HandlerStmt := AHandler;
    FFTMLSignals[idx].ScopeEnv := AScopeEnv;
    Exit;
  end;

  if FFTMLSignalCount >= Length(FFTMLSignals) then
  begin
    if Length(FFTMLSignals) = 0 then
      SetLength(FFTMLSignals, 4)
    else
      SetLength(FFTMLSignals, Length(FFTMLSignals) * 2);
  end;

  FFTMLSignals[FFTMLSignalCount].SignalName := ASignalName;
  FFTMLSignals[FFTMLSignalCount].HandlerStmt := AHandler;
  FFTMLSignals[FFTMLSignalCount].Bytecode := nil;
  FFTMLSignals[FFTMLSignalCount].ScopeEnv := AScopeEnv;
  SetLength(FFTMLSignals[FFTMLSignalCount].ParamNames, 0);
  Inc(FFTMLSignalCount);
end;

procedure TFloriaFTMLItem.RegisterSignalDecl(const ASignalName: string;
  const AParamNames: array of string);
var
  idx, k: Int32;
begin
  if ASignalName = '' then Exit;
  idx := FindSignalIndex(ASignalName);
  if idx < 0 then
    idx := FindSignalIndex('on' + UpperCase(Copy(ASignalName, 0, 1)) + Copy(ASignalName, 1, Length(ASignalName) - 1));
  if idx < 0 then
  begin
    AddSignalHandler(ASignalName, nil, nil);
    idx := FFTMLSignalCount - 1;
  end;
  SetLength(FFTMLSignals[idx].ParamNames, Length(AParamNames));
  for k := 0 to High(AParamNames) do
    FFTMLSignals[idx].ParamNames[k] := AParamNames[k];
end;

procedure TFloriaFTMLItem.ClearSignalScopes();
var
  i: Int32;
begin
  for i := 0 to FFTMLSignalCount - 1 do
    FFTMLSignals[i].ScopeEnv := nil;
end;

function TFloriaFTMLItem.EmitSignal(const ASignalName: string; const AArgs: array of TFloriaJSValue): TFloriaJSValue;
var
  normName, onName: string;
  idx: Int32;
  vm: TFloriaJSVM;
  compiler: TFloriaJSCompiler;
  sigEnv, parentEnv: TFloriaJSEnvironment;
  i: Int32;
begin
  Result := JSMakeUndefined();

  normName := ASignalName;
  if (Length(normName) > 2) and (Copy(normName, 0, 2) = 'on') then
  begin
    onName := normName;
    normName := LowerCase(Copy(normName, 2, 1)) + Copy(normName, 3, Length(normName) - 3);
  end
  else
  begin
    onName := 'on' + UpperCase(Copy(normName, 0, 1)) + Copy(normName, 1, Length(normName) - 1);
  end;

  idx := FindSignalIndex(onName);
  if idx < 0 then
    idx := FindSignalIndex(normName);

  if (idx >= 0) and (FFTMLSignals[idx].HandlerStmt <> nil) then
  begin
    vm := nil;
    compiler := nil;
    if (FEngine <> nil) and (FEngine is IFloriaFTMLEngineContext) then
    begin
      vm := (FEngine as IFloriaFTMLEngineContext).GetVM();
      compiler := (FEngine as IFloriaFTMLEngineContext).GetCompiler();
    end;

    if (vm <> nil) and (compiler <> nil) then
    begin
      if FFTMLSignals[idx].Bytecode = nil then
        FFTMLSignals[idx].Bytecode := compiler.CompileFunctionBody('signal_' + ASignalName, nil, FFTMLSignals[idx].HandlerStmt);

      parentEnv := FFTMLSignals[idx].ScopeEnv;
      if parentEnv = nil then
        parentEnv := FEnv;
      sigEnv := TFloriaJSEnvironment.Create(parentEnv);
      if vm.Heap <> nil then
        vm.Heap.TrackEnvironment(sigEnv);
      try
        sigEnv.DelegateObject := Self;
        if Length(AArgs) > 0 then
          sigEnv.Define('mouse', AArgs[0]);
        for i := 0 to High(AArgs) do
          sigEnv.Define('arg' + IntToStr(i), AArgs[i]);
        for i := 0 to High(FFTMLSignals[idx].ParamNames) do
        begin
          if i <= High(AArgs) then
            sigEnv.Define(FFTMLSignals[idx].ParamNames[i], AArgs[i])
          else
            sigEnv.Define(FFTMLSignals[idx].ParamNames[i], JSMakeUndefined());
        end;

        Result := vm.Execute(FFTMLSignals[idx].Bytecode, sigEnv);
      finally
        if not sigEnv.Captured then
        begin
          if vm.Heap <> nil then
            vm.Heap.Untrack(sigEnv);
          sigEnv := nil;
        end
        else
          sigEnv.Detach();
      end;
    end;
  end;

  if (FConnections <> nil) and (FConnections.Count > 0) then
  begin
    { Forward to active Connections items observing this target }
    for i := 0 to FConnections.Count - 1 do
    begin
      if (TObject(FConnections[i]) is TFloriaFTMLConnectionsItem) and
         TFloriaFTMLConnectionsItem(FConnections[i]).GetPropertyAsBoolean('enabled', True) then
        TFloriaFTMLConnectionsItem(FConnections[i]).EmitSignal(ASignalName, AArgs);
    end;
  end;
end;

function TFloriaFTMLItem.EmitSignal(const ASignalName: string): TFloriaJSValue;
begin
  Result := EmitSignal(ASignalName, JSEmptyArgs());
end;

function TFloriaFTMLItem.GetX(): Float64;
begin
  Result := GetPropertyAsNumber('x', 0.0);
end;

procedure TFloriaFTMLItem.SetX(AVal: Float64);
begin
  SetProperty('x', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetY(): Float64;
begin
  Result := GetPropertyAsNumber('y', 0.0);
end;

procedure TFloriaFTMLItem.SetY(AVal: Float64);
begin
  SetProperty('y', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetWidth(): Float64;
begin
  Result := GetPropertyAsNumber('width', 0.0);
end;

procedure TFloriaFTMLItem.SetWidth(AVal: Float64);
begin
  SetProperty('width', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetHeight(): Float64;
begin
  Result := GetPropertyAsNumber('height', 0.0);
end;

procedure TFloriaFTMLItem.SetHeight(AVal: Float64);
begin
  SetProperty('height', JSMakeNumber(AVal));
end;

function TFloriaFTMLItem.GetVisible(): Boolean;
begin
  Result := GetPropertyAsBoolean('visible', True);
end;

procedure TFloriaFTMLItem.SetVisible(AVal: Boolean);
begin
  SetProperty('visible', JSMakeBoolean(AVal));
end;

function TFloriaFTMLItem.GetOpacity(): Float64;
begin
  Result := GetPropertyAsNumber('opacity', 1.0);
end;

procedure TFloriaFTMLItem.SetOpacity(AVal: Float64);
begin
  SetProperty('opacity', JSMakeNumber(AVal));
end;

{ TFloriaFTMLContainer }

constructor TFloriaFTMLContainer.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
end;

{ TFloriaFTMLRectangle }

constructor TFloriaFTMLRectangle.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('color', JSMakeString('#ffffff'));
  DefineProperty('radius', JSMakeNumber(0.0));
  DefineProperty('borderWidth', JSMakeNumber(0.0));
  DefineProperty('borderColor', JSMakeString('#000000'));
end;

{ TFloriaFTMLPanel }

constructor TFloriaFTMLPanel.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('padding', JSMakeNumber(8.0));
end;

function TFloriaFTMLRectangle.GetColor(): string;
begin
  Result := GetPropertyAsString('color', '#ffffff');
end;

procedure TFloriaFTMLRectangle.SetColor(const AVal: string);
begin
  SetProperty('color', JSMakeString(AVal));
end;

function TFloriaFTMLRectangle.GetRadius(): Float64;
begin
  Result := GetPropertyAsNumber('radius', 0.0);
end;

procedure TFloriaFTMLRectangle.SetRadius(AVal: Float64);
begin
  SetProperty('radius', JSMakeNumber(AVal));
end;

function TFloriaFTMLRectangle.GetBorderWidth(): Float64;
begin
  Result := GetPropertyAsNumber('borderWidth', 0.0);
end;

procedure TFloriaFTMLRectangle.SetBorderWidth(AVal: Float64);
begin
  SetProperty('borderWidth', JSMakeNumber(AVal));
end;

function TFloriaFTMLRectangle.GetBorderColor(): string;
begin
  Result := GetPropertyAsString('borderColor', '#000000');
end;

procedure TFloriaFTMLRectangle.SetBorderColor(const AVal: string);
begin
  SetProperty('borderColor', JSMakeString(AVal));
end;

{ TFloriaFTMLText }

constructor TFloriaFTMLText.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('text', JSMakeString(''));
  DefineProperty('color', JSMakeString(''));
  DefineProperty('fontSize', JSMakeNumber(14.0));
  DefineProperty('fontFamily', JSMakeString('sans-serif'));
  DefineProperty('alignment', JSMakeString('left'));
end;

function TFloriaFTMLText.GetText(): string;
begin
  Result := GetPropertyAsString('text', '');
end;

procedure TFloriaFTMLText.SetText(const AVal: string);
begin
  SetProperty('text', JSMakeString(AVal));
end;

function TFloriaFTMLText.GetColor(): string;
begin
  Result := GetPropertyAsString('color', '');
end;

procedure TFloriaFTMLText.SetColor(const AVal: string);
begin
  SetProperty('color', JSMakeString(AVal));
end;

function TFloriaFTMLText.GetFontSize(): Float64;
begin
  Result := GetPropertyAsNumber('fontSize', 14.0);
end;

procedure TFloriaFTMLText.SetFontSize(AVal: Float64);
begin
  SetProperty('fontSize', JSMakeNumber(AVal));
end;

function TFloriaFTMLText.GetFontFamily(): string;
begin
  Result := GetPropertyAsString('fontFamily', 'sans-serif');
end;

procedure TFloriaFTMLText.SetFontFamily(const AVal: string);
begin
  SetProperty('fontFamily', JSMakeString(AVal));
end;

{ TFloriaFTMLButton }

constructor TFloriaFTMLButton.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('text', JSMakeString(''));
  DefineProperty('pressed', JSMakeBoolean(False));
  DefineProperty('hovered', JSMakeBoolean(False));
end;

function TFloriaFTMLButton.GetText(): string;
begin
  Result := GetPropertyAsString('text', '');
end;

procedure TFloriaFTMLButton.SetText(const AVal: string);
begin
  SetProperty('text', JSMakeString(AVal));
end;

function TFloriaFTMLButton.GetPressed(): Boolean;
begin
  Result := GetPropertyAsBoolean('pressed', False);
end;

procedure TFloriaFTMLButton.SetPressed(AVal: Boolean);
begin
  SetProperty('pressed', JSMakeBoolean(AVal));
end;

function TFloriaFTMLButton.GetHovered(): Boolean;
begin
  Result := GetPropertyAsBoolean('hovered', False);
end;

procedure TFloriaFTMLButton.SetHovered(AVal: Boolean);
begin
  SetProperty('hovered', JSMakeBoolean(AVal));
end;

procedure TFloriaFTMLButton.Click();
begin
  EmitSignal('clicked', JSEmptyArgs());
end;

{ TFloriaFTMLTextInput }

constructor TFloriaFTMLTextInput.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('text', JSMakeString(''));
  DefineProperty('placeholder', JSMakeString(''));
  DefineProperty('readOnly', JSMakeBoolean(False));
end;

function TFloriaFTMLTextInput.GetText(): string;
begin
  Result := GetPropertyAsString('text', '');
end;

procedure TFloriaFTMLTextInput.SetText(const AVal: string);
begin
  SetProperty('text', JSMakeString(AVal));
end;

function TFloriaFTMLTextInput.GetPlaceholder(): string;
begin
  Result := GetPropertyAsString('placeholder', '');
end;

procedure TFloriaFTMLTextInput.SetPlaceholder(const AVal: string);
begin
  SetProperty('placeholder', JSMakeString(AVal));
end;

function TFloriaFTMLTextInput.GetReadOnly(): Boolean;
begin
  Result := GetPropertyAsBoolean('readOnly', False);
end;

procedure TFloriaFTMLTextInput.SetReadOnly(AVal: Boolean);
begin
  SetProperty('readOnly', JSMakeBoolean(AVal));
end;

{ TFloriaFTMLColumn }

constructor TFloriaFTMLColumn.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('spacing', JSMakeNumber(0.0));
  DefineProperty('gap', JSMakeNumber(0.0));
end;

function TFloriaFTMLColumn.GetSpacing(): Float64;
var
  g: Float64;
begin
  g := GetPropertyAsNumber('gap', -1.0);
  if g >= 0.0 then
    Result := g
  else
    Result := GetPropertyAsNumber('spacing', 0.0);
end;

procedure TFloriaFTMLColumn.SetSpacing(AVal: Float64);
begin
  SetProperty('spacing', JSMakeNumber(AVal));
  SetProperty('gap', JSMakeNumber(AVal));
  Relayout();
end;

procedure TFloriaFTMLColumn.Relayout();
var
  i: Int32;
  curY, sp, maxW: Float64;
  child: TFloriaFTMLItem;
begin
  curY := 0.0;
  maxW := 0.0;
  sp := GetSpacing();
  for i := 0 to ChildCount() - 1 do
  begin
    child := GetChild(i);
    if child.Visible then
    begin
      child.Y := curY;
      curY := curY + child.Height + sp;
      if child.Width > maxW then
        maxW := child.Width;
    end;
  end;
  if (Height <= 0.0) and (curY > 0.0) then
    Height := curY - sp;
  if (Width <= 0.0) and (maxW > 0.0) then
    Width := maxW;
end;

{ TFloriaFTMLRow }

constructor TFloriaFTMLRow.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('spacing', JSMakeNumber(0.0));
  DefineProperty('gap', JSMakeNumber(0.0));
end;

function TFloriaFTMLRow.GetSpacing(): Float64;
var
  g: Float64;
begin
  g := GetPropertyAsNumber('gap', -1.0);
  if g >= 0.0 then
    Result := g
  else
    Result := GetPropertyAsNumber('spacing', 0.0);
end;

procedure TFloriaFTMLRow.SetSpacing(AVal: Float64);
begin
  SetProperty('spacing', JSMakeNumber(AVal));
  SetProperty('gap', JSMakeNumber(AVal));
  Relayout();
end;

procedure TFloriaFTMLRow.Relayout();
var
  i: Int32;
  curX, sp, maxH: Float64;
  child: TFloriaFTMLItem;
begin
  curX := 0.0;
  maxH := 0.0;
  sp := GetSpacing();
  for i := 0 to ChildCount() - 1 do
  begin
    child := GetChild(i);
    if child.Visible then
    begin
      child.X := curX;
      curX := curX + child.Width + sp;
      if child.Height > maxH then
        maxH := child.Height;
    end;
  end;
  if (Width <= 0.0) and (curX > 0.0) then
    Width := curX - sp;
  if (Height <= 0.0) and (maxH > 0.0) then
    Height := maxH;
end;

{ TFloriaFTMLFlexBox }

constructor TFloriaFTMLFlexBox.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('direction', JSMakeString('row'));
  DefineProperty('wrap', JSMakeString('nowrap'));
  DefineProperty('justifyContent', JSMakeString('flex-start'));
  DefineProperty('alignItems', JSMakeString('stretch'));
  DefineProperty('gap', JSMakeNumber(0.0));
  DefineProperty('spacing', JSMakeNumber(0.0));
  DefineProperty('padding', JSMakeNumber(0.0));
end;

function TFloriaFTMLFlexBox.GetDirection(): string;
begin
  Result := GetPropertyAsString('direction', 'row');
end;

procedure TFloriaFTMLFlexBox.SetDirection(const AVal: string);
begin
  SetProperty('direction', JSMakeString(AVal));
end;

function TFloriaFTMLFlexBox.GetWrap(): string;
begin
  Result := GetPropertyAsString('wrap', 'nowrap');
end;

procedure TFloriaFTMLFlexBox.SetWrap(const AVal: string);
begin
  SetProperty('wrap', JSMakeString(AVal));
end;

function TFloriaFTMLFlexBox.GetJustifyContent(): string;
begin
  Result := GetPropertyAsString('justifyContent', 'flex-start');
end;

procedure TFloriaFTMLFlexBox.SetJustifyContent(const AVal: string);
begin
  SetProperty('justifyContent', JSMakeString(AVal));
end;

function TFloriaFTMLFlexBox.GetAlignItems(): string;
begin
  Result := GetPropertyAsString('alignItems', 'stretch');
end;

procedure TFloriaFTMLFlexBox.SetAlignItems(const AVal: string);
begin
  SetProperty('alignItems', JSMakeString(AVal));
end;

function TFloriaFTMLFlexBox.GetGap(): Float64;
var
  g: Float64;
begin
  g := GetPropertyAsNumber('gap', -1.0);
  if g >= 0.0 then
    Result := g
  else
    Result := GetPropertyAsNumber('spacing', 0.0);
end;

procedure TFloriaFTMLFlexBox.SetGap(AVal: Float64);
begin
  SetProperty('gap', JSMakeNumber(AVal));
  SetProperty('spacing', JSMakeNumber(AVal));
end;

function TFloriaFTMLFlexBox.GetPadding(): Float64;
begin
  Result := GetPropertyAsNumber('padding', 0.0);
end;

procedure TFloriaFTMLFlexBox.SetPadding(AVal: Float64);
begin
  SetProperty('padding', JSMakeNumber(AVal));
end;

{ TFloriaFTMLGrid }

constructor TFloriaFTMLGrid.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('columns', JSMakeNumber(2.0));
  DefineProperty('rows', JSMakeNumber(0.0));
  DefineProperty('gap', JSMakeNumber(0.0));
  DefineProperty('spacing', JSMakeNumber(0.0));
  DefineProperty('columnGap', JSMakeNumber(0.0));
  DefineProperty('rowGap', JSMakeNumber(0.0));
  DefineProperty('columnsTemplate', JSMakeString(''));
  DefineProperty('rowsTemplate', JSMakeString(''));
end;

function TFloriaFTMLGrid.GetColumns(): Int32;
begin
  Result := Round(GetPropertyAsNumber('columns', 2.0));
end;

procedure TFloriaFTMLGrid.SetColumns(AVal: Int32);
begin
  SetProperty('columns', JSMakeNumber(AVal));
end;

function TFloriaFTMLGrid.GetRows(): Int32;
begin
  Result := Round(GetPropertyAsNumber('rows', 0.0));
end;

procedure TFloriaFTMLGrid.SetRows(AVal: Int32);
begin
  SetProperty('rows', JSMakeNumber(AVal));
end;

function TFloriaFTMLGrid.GetGap(): Float64;
var
  g: Float64;
begin
  g := GetPropertyAsNumber('gap', -1.0);
  if g >= 0.0 then
    Result := g
  else
    Result := GetPropertyAsNumber('spacing', 0.0);
end;

procedure TFloriaFTMLGrid.SetGap(AVal: Float64);
begin
  SetProperty('gap', JSMakeNumber(AVal));
  SetProperty('spacing', JSMakeNumber(AVal));
end;

function TFloriaFTMLGrid.GetColumnGap(): Float64;
var
  cg: Float64;
begin
  cg := GetPropertyAsNumber('columnGap', -1.0);
  if cg >= 0.0 then
    Result := cg
  else
    Result := GetGap();
end;

procedure TFloriaFTMLGrid.SetColumnGap(AVal: Float64);
begin
  SetProperty('columnGap', JSMakeNumber(AVal));
end;

function TFloriaFTMLGrid.GetRowGap(): Float64;
var
  rg: Float64;
begin
  rg := GetPropertyAsNumber('rowGap', -1.0);
  if rg >= 0.0 then
    Result := rg
  else
    Result := GetGap();
end;

procedure TFloriaFTMLGrid.SetRowGap(AVal: Float64);
begin
  SetProperty('rowGap', JSMakeNumber(AVal));
end;

{ Native Method Trampolines for Dynamic Items }

function FTMLComponentCreateObjectMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  comp: TFloriaFTMLComponentItem;
  parentItem, created: TFloriaFTMLItem;
  propsVal: TFloriaJSValue;
begin
  Result := JSMakeNull();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLComponentItem)) then
    Exit;
  comp := TFloriaFTMLComponentItem(AThis.ObjVal);
  parentItem := nil;
  propsVal := JSMakeUndefined();
  if (Length(AArgs) >= 1) and AArgs[0].IsObject() and (AArgs[0].ObjVal is TFloriaFTMLItem) then
    parentItem := TFloriaFTMLItem(AArgs[0].ObjVal);
  if Length(AArgs) >= 2 then
    propsVal := AArgs[1];
  created := comp.CreateObjectWithProps(parentItem, propsVal);
  if created <> nil then
    Result := JSMakeObject(created);
end;

function FTMLLoaderSetSourceMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  loader: TFloriaFTMLLoaderItem;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLLoaderItem)) then
    Exit;
  loader := TFloriaFTMLLoaderItem(AThis.ObjVal);
  if Length(AArgs) >= 1 then
  begin
    loader.SetProperty('sourceComponent', JSMakeNull());
    loader.SetProperty('source', JSMakeString(AArgs[0].ToString()));
  end;
end;

function FTMLListModelGetMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 1 then
    Result := model.GetRowValue(Trunc(AArgs[0].ToNumber()));
end;

function FTMLListModelAppendMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 1 then
    model.AppendValue(AArgs[0]);
end;

function FTMLListModelInsertMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 2 then
    model.InsertRow(Trunc(AArgs[0].ToNumber()), AArgs[1]);
end;

function FTMLListModelRemoveMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
  cnt: Int32;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 1 then
  begin
    cnt := 1;
    if Length(AArgs) >= 2 then
      cnt := Trunc(AArgs[1].ToNumber());
    model.RemoveRows(Trunc(AArgs[0].ToNumber()), cnt);
  end;
end;

function FTMLListModelSetMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 2 then
    model.SetRow(Trunc(AArgs[0].ToNumber()), AArgs[1]);
end;

function FTMLListModelSetPropertyMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 3 then
    model.SetRowProperty(Trunc(AArgs[0].ToNumber()), AArgs[1].ToString(), AArgs[2]);
end;

function FTMLListModelMoveMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
  cnt: Int32;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  if Length(AArgs) >= 2 then
  begin
    cnt := 1;
    if Length(AArgs) >= 3 then
      cnt := Trunc(AArgs[2].ToNumber());
    model.MoveRows(Trunc(AArgs[0].ToNumber()), Trunc(AArgs[1].ToNumber()), cnt);
  end;
end;

function FTMLListModelClearMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  model: TFloriaFTMLListModel;
begin
  Result := JSMakeUndefined();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLListModel)) then
    Exit;
  model := TFloriaFTMLListModel(AThis.ObjVal);
  model.ClearRows();
end;

function FTMLRepeaterItemAtMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  rep: TFloriaFTMLRepeaterItem;
  inst: TFloriaFTMLItem;
begin
  Result := JSMakeNull();
  if not (AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLRepeaterItem)) then
    Exit;
  rep := TFloriaFTMLRepeaterItem(AThis.ObjVal);
  if Length(AArgs) >= 1 then
  begin
    inst := rep.ItemAt(Trunc(AArgs[0].ToNumber()));
    if inst <> nil then
      Result := JSMakeObject(inst);
  end;
end;

function IsDefaultItemPropertyName(const AName: string): Boolean;
begin
  Result :=
    (AName = 'x') or (AName = 'y') or (AName = 'width') or (AName = 'height') or
    (AName = 'visible') or (AName = 'opacity') or (AName = 'clip') or (AName = 'enabled') or
    (AName = 'flexGrow') or (AName = 'flexShrink') or (AName = 'flexBasis') or
    (AName = 'alignSelf') or (AName = 'gridColumn') or (AName = 'gridRow') or
    (AName = 'colSpan') or (AName = 'rowSpan');
end;

{ TFloriaFTMLComponentItem }

constructor TFloriaFTMLComponentItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FTemplateAST := nil;
  FCaptureEnv := nil;
  FCaptureTemplates := nil;
  FCaptureFileEnv := nil;
  DefineProperty('visible', JSMakeBoolean(False));
end;

destructor TFloriaFTMLComponentItem.Destroy();
begin
  FTemplateAST := nil;
  FCaptureEnv := nil;
  FCaptureTemplates := nil;
  FCaptureFileEnv := nil;
  inherited Destroy();
end;

procedure TFloriaFTMLComponentItem.CaptureDefinition(ATemplateAST: TFloriaFTMLComponent;
  ACaptureEnv: TFloriaJSEnvironment; ACaptureTemplates: TObject;
  ACaptureFileEnv: TFloriaJSEnvironment);
begin
  FTemplateAST := ATemplateAST;
  FCaptureEnv := ACaptureEnv;
  FCaptureTemplates := ACaptureTemplates;
  FCaptureFileEnv := ACaptureFileEnv;
end;

function TFloriaFTMLComponentItem.CreateObject(AParentItem: TFloriaFTMLItem): TFloriaFTMLItem;
begin
  Result := CreateObjectWithProps(AParentItem, JSMakeUndefined());
end;

function TFloriaFTMLComponentItem.CreateObjectWithProps(AParentItem: TFloriaFTMLItem;
  const AInitialProps: TFloriaJSValue): TFloriaFTMLItem;
var
  host: IFloriaFTMLEngineContext;
  capEnv: TFloriaJSEnvironment;
begin
  Result := nil;
  if (FTemplateAST = nil) or (FEngine = nil) or (not (FEngine is IFloriaFTMLEngineContext)) then
    Exit;
  host := FEngine as IFloriaFTMLEngineContext;
  capEnv := FCaptureEnv;
  if capEnv = nil then
    capEnv := FEnv;
  Result := host.InstantiateDynamicAST(FTemplateAST, AParentItem, capEnv,
    FCaptureTemplates, FCaptureFileEnv, AInitialProps, nil, -1);
end;

function TFloriaFTMLComponentItem.GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'createObject' then
    Exit(GetOrDefineNativeMethod('createObject', @FTMLComponentCreateObjectMethod));
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLComponentItem.HasProperty(const AName: string): Boolean;
begin
  if AName = 'createObject' then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ TFloriaFTMLLoaderItem }

constructor TFloriaFTMLLoaderItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FLoadedItem := nil;
  FSourceReferrer := '';
  FActivated := False;
  FIsReloading := False;
  FIsShuttingDown := False;
  DefineProperty('active', JSMakeBoolean(True));
  DefineProperty('source', JSMakeString(''));
  DefineProperty('sourceComponent', JSMakeNull());
  DefineProperty('item', JSMakeNull());
  DefineProperty('status', JSMakeNumber(0.0));
end;

destructor TFloriaFTMLLoaderItem.Destroy();
begin
  FIsShuttingDown := True;
  FLoadedItem := nil;
  inherited Destroy();
end;

procedure TFloriaFTMLLoaderItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  Reload();
end;

procedure TFloriaFTMLLoaderItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  FLoadedItem := nil;
end;

procedure TFloriaFTMLLoaderItem.ChildSubtreeReleased(AChild: TFloriaFTMLItem);
begin
  if (AChild <> nil) and (AChild = FLoadedItem) then
    FLoadedItem := nil;
end;

procedure TFloriaFTMLLoaderItem.OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue);
begin
  if FActivated and (not FIsShuttingDown) and
     ((AName = 'active') or (AName = 'source') or (AName = 'sourceComponent')) then
    Reload();
end;

procedure TFloriaFTMLLoaderItem.Reload();
var
  host: IFloriaFTMLEngineContext;
  prev, newItem: TFloriaFTMLItem;
  srcCompVal: TFloriaJSValue;
  srcStr: string;
  isActive: Boolean;
begin
  if FIsReloading or FIsShuttingDown or (FEngine = nil) or
     (not (FEngine is IFloriaFTMLEngineContext)) then
    Exit;

  FIsReloading := True;
  try
    host := FEngine as IFloriaFTMLEngineContext;

    if FLoadedItem <> nil then
    begin
      prev := FLoadedItem;
      FLoadedItem := nil;
      SetPropertyInternal('item', JSMakeNull(), True);
      SetPropertyInternal('status', JSMakeNumber(0.0), True);
      host.ReleaseDynamicSubtree(prev);
    end;

    isActive := GetPropertyAsBoolean('active', True);
    if not isActive then
      Exit;

    newItem := nil;
    srcCompVal := GetProperty('sourceComponent');
    srcStr := GetPropertyAsString('source', '');

    if srcCompVal.IsObject() and (srcCompVal.ObjVal is TFloriaFTMLComponentItem) then
      newItem := TFloriaFTMLComponentItem(srcCompVal.ObjVal).CreateObject(Self)
    else if srcStr <> '' then
      newItem := host.InstantiateDynamicSource(srcStr, FSourceReferrer, Self, FEnv);

    if newItem <> nil then
    begin
      FLoadedItem := newItem;
      SetPropertyInternal('item', JSMakeObject(newItem), True);
      SetPropertyInternal('status', JSMakeNumber(1.0), True);
      EmitSignal('loaded');
    end
    else if (srcStr <> '') or (srcCompVal.IsObject() and (srcCompVal.ObjVal <> nil)) then
      SetPropertyInternal('status', JSMakeNumber(3.0), True);
  finally
    FIsReloading := False;
  end;
end;

function TFloriaFTMLLoaderItem.GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'setSource' then
    Exit(GetOrDefineNativeMethod('setSource', @FTMLLoaderSetSourceMethod));
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLLoaderItem.HasProperty(const AName: string): Boolean;
begin
  if AName = 'setSource' then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ TFloriaFTMLListModel }

constructor TFloriaFTMLListModel.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FRows := TList<TFloriaJSObject>.Create();
  FObservers := TList<TFloriaFTMLRepeaterItem>.Create();
  FIsShuttingDown := False;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('count', JSMakeNumber(0.0));
end;

destructor TFloriaFTMLListModel.Destroy();
var
  i: Int32;
begin
  FIsShuttingDown := True;
  if FObservers <> nil then
  begin
    for i := FObservers.Count - 1 downto 0 do
      FObservers[i].NotifyModelDestroyed();
    FObservers := nil;
  end;
  if FRows <> nil then
  begin
    if JSHeapIsAlive(Heap, FHeapId) then
      for i := 0 to FRows.Count - 1 do
        JSReleaseValue(JSMakeObject(FRows[i]));
    FRows := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaFTMLListModel.BreakReferences();
var
  i: Int32;
begin
  FIsShuttingDown := True;
  if FObservers <> nil then
  begin
    for i := FObservers.Count - 1 downto 0 do
      FObservers[i].NotifyModelDestroyed();
    FObservers.Clear();
    FObservers := nil;
  end;
  if FRows <> nil then
  begin
    if JSHeapIsAlive(Heap, FHeapId) then
      for i := 0 to FRows.Count - 1 do
        JSReleaseValue(JSMakeObject(FRows[i]));
    FRows.Clear();
    FRows := nil;
  end;
  inherited BreakReferences();
end;

function TFloriaFTMLListModel.CloneRowObject(const ADictVal: TFloriaJSValue): TFloriaJSObject;
var
  src: TFloriaJSObject;
  keys: TStringList;
  i: Int32;
begin
  if (Heap <> nil) and JSHeapIsAlive(Heap, FHeapId) then
    Result := Heap.NewObject()
  else
    Result := TFloriaJSObject.Create();

  if ADictVal.IsObject() and (ADictVal.ObjVal <> nil) then
  begin
    src := ADictVal.ObjVal;
    keys := TStringList.Create();
    try
      src.GetKeys(keys);
      for i := 0 to keys.Count - 1 do
        Result.SetProperty(keys[i], src.GetProperty(keys[i]));
    finally
      keys := nil;
    end;
  end;
  Result.Pin();
end;

procedure TFloriaFTMLListModel.UpdateCountProperty();
begin
  if FRows <> nil then
    SetPropertyInternal('count', JSMakeNumber(FRows.Count), True)
  else
    SetPropertyInternal('count', JSMakeNumber(0.0), True);
end;

procedure TFloriaFTMLListModel.NotifyObservers(AKind: TFloriaFTMLModelChangeKind;
  AIndex, ACount: Int32; const APropName: string);
var
  i: Int32;
  obsList: TList<TFloriaFTMLRepeaterItem>;
begin
  if FIsShuttingDown or (FObservers = nil) or (FObservers.Count = 0) then Exit;
  obsList := TList<TFloriaFTMLRepeaterItem>.Create();
  try
    for i := 0 to FObservers.Count - 1 do
      obsList.Add(FObservers[i]);
    for i := 0 to obsList.Count - 1 do
      obsList[i].HandleModelChanged(AKind, AIndex, ACount, APropName);
  finally
    obsList := nil;
  end;
end;

procedure TFloriaFTMLListModel.ActivateDynamic();
begin
  inherited ActivateDynamic();
  HarvestInlineElements();
end;

procedure TFloriaFTMLListModel.ShutdownDynamic();
var
  i: Int32;
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  if FObservers <> nil then
  begin
    for i := FObservers.Count - 1 downto 0 do
      TFloriaFTMLRepeaterItem(FObservers[i]).NotifyModelDestroyed();
    FObservers.Clear();
  end;
end;

procedure TFloriaFTMLListModel.HarvestInlineElements();
var
  i, p: Int32;
  ch: TFloriaFTMLItem;
  rowObj: TFloriaJSObject;
  pName: string;
  toRelease: TList<TFloriaFTMLItem>;
  host: IFloriaFTMLEngineContext;
begin
  if (FRows = nil) or (ChildCount() = 0) then Exit;
  toRelease := TList<TFloriaFTMLItem>.Create();
  try
    for i := 0 to ChildCount() - 1 do
    begin
      ch := GetChild(i);
      if (ch <> nil) and SameText(ch.TypeName, 'ListElement') then
      begin
        if (Heap <> nil) and JSHeapIsAlive(Heap, FHeapId) then
          rowObj := Heap.NewObject()
        else
          rowObj := TFloriaJSObject.Create();
        for p := 0 to ch.GetPropertyCount() - 1 do
        begin
          pName := ch.GetPropertyName(p);
          if not IsDefaultItemPropertyName(pName) then
            rowObj.SetProperty(pName, ch.GetPropertyValue(p));
        end;
        rowObj.Pin();
        FRows.Add(rowObj);
        toRelease.Add(ch);
      end;
    end;

    host := nil;
    if (FEngine <> nil) and (FEngine is IFloriaFTMLEngineContext) then
      host := FEngine as IFloriaFTMLEngineContext;

    for i := 0 to toRelease.Count - 1 do
    begin
      ch := toRelease[i];
      if host <> nil then
        host.ReleaseDynamicSubtree(ch)
      else
      begin
        RemoveChild(ch);
        ch := nil;
      end;
    end;
  finally
    toRelease := nil;
  end;
  UpdateCountProperty();
end;

procedure TFloriaFTMLListModel.RegisterObserver(AObserver: TFloriaFTMLRepeaterItem);
begin
  if (AObserver <> nil) and (FObservers <> nil) and (FObservers.IndexOf(AObserver) < 0) then
    FObservers.Add(AObserver);
end;

procedure TFloriaFTMLListModel.UnregisterObserver(AObserver: TFloriaFTMLRepeaterItem);
var
  idx: Int32;
begin
  if (AObserver <> nil) and (FObservers <> nil) then
  begin
    idx := FObservers.IndexOf(AObserver);
    if idx >= 0 then
      FObservers.Delete(idx);
  end;
end;

function TFloriaFTMLListModel.RowCount(): Int32;
begin
  if FRows <> nil then
    Result := FRows.Count
  else
    Result := 0;
end;

function TFloriaFTMLListModel.GetRowObject(AIndex: Int32): TFloriaJSObject;
begin
  if (FRows <> nil) and (AIndex >= 0) and (AIndex < FRows.Count) then
    Result := TFloriaJSObject(FRows[AIndex])
  else
    Result := nil;
end;

function TFloriaFTMLListModel.GetRowValue(AIndex: Int32): TFloriaJSValue;
var
  obj: TFloriaJSObject;
begin
  obj := GetRowObject(AIndex);
  if obj <> nil then
    Result := JSMakeObject(obj)
  else
    Result := JSMakeUndefined();
end;

procedure TFloriaFTMLListModel.AppendValue(const ADictOrArr: TFloriaJSValue);
var
  arr: TFloriaJSArray;
  startIdx, i, addedCount: Int32;
  rowObj: TFloriaJSObject;
begin
  if FRows = nil then Exit;
  startIdx := FRows.Count;
  addedCount := 0;

  if ADictOrArr.IsObject() and (ADictOrArr.ObjVal is TFloriaJSArray) then
  begin
    arr := TFloriaJSArray(ADictOrArr.ObjVal);
    for i := 0 to arr.Length() - 1 do
    begin
      rowObj := CloneRowObject(arr.GetElement(i));
      FRows.Add(rowObj);
      Inc(addedCount);
    end;
  end
  else
  begin
    rowObj := CloneRowObject(ADictOrArr);
    FRows.Add(rowObj);
    addedCount := 1;
  end;

  if addedCount > 0 then
  begin
    UpdateCountProperty();
    NotifyObservers(fmckInserted, startIdx, addedCount, '');
  end;
end;

procedure TFloriaFTMLListModel.InsertRow(AIndex: Int32; const ADict: TFloriaJSValue);
var
  idx: Int32;
  rowObj: TFloriaJSObject;
begin
  if FRows = nil then Exit;
  idx := AIndex;
  if idx < 0 then idx := 0;
  if idx > FRows.Count then idx := FRows.Count;

  rowObj := CloneRowObject(ADict);
  FRows.Insert(idx, rowObj);
  UpdateCountProperty();
  NotifyObservers(fmckInserted, idx, 1, '');
end;

procedure TFloriaFTMLListModel.RemoveRows(AIndex, ACount: Int32);
var
  startIdx, delCount, i: Int32;
  obj: TFloriaJSObject;
begin
  if (FRows = nil) or (ACount <= 0) then Exit;
  startIdx := AIndex;
  if startIdx < 0 then startIdx := 0;
  if startIdx >= FRows.Count then Exit;
  delCount := ACount;
  if startIdx + delCount > FRows.Count then
    delCount := FRows.Count - startIdx;
  if delCount <= 0 then Exit;

  for i := 0 to delCount - 1 do
  begin
    obj := TFloriaJSObject(FRows[startIdx]);
    FRows.Delete(startIdx);
    if JSHeapIsAlive(Heap, FHeapId) then
      JSReleaseValue(JSMakeObject(obj));
  end;
  UpdateCountProperty();
  NotifyObservers(fmckRemoved, startIdx, delCount, '');
end;

procedure TFloriaFTMLListModel.SetRow(AIndex: Int32; const ADict: TFloriaJSValue);
var
  rowObj: TFloriaJSObject;
begin
  if (FRows = nil) or (AIndex < 0) or (AIndex >= FRows.Count) then Exit;
  rowObj := CloneRowObject(ADict);
  if JSHeapIsAlive(Heap, FHeapId) then
    JSReleaseValue(JSMakeObject(TFloriaJSObject(FRows[AIndex])));
  FRows[AIndex] := rowObj;
  NotifyObservers(fmckUpdated, AIndex, 1, '');
end;

procedure TFloriaFTMLListModel.SetRowProperty(AIndex: Int32; const APropName: string;
  const AValue: TFloriaJSValue);
var
  rowObj: TFloriaJSObject;
begin
  if (APropName = '') or (FRows = nil) or (AIndex < 0) or (AIndex >= FRows.Count) then Exit;
  rowObj := TFloriaJSObject(FRows[AIndex]);
  rowObj.SetProperty(APropName, AValue);
  NotifyObservers(fmckUpdated, AIndex, 1, APropName);
end;

procedure TFloriaFTMLListModel.MoveRows(AFromIdx, AToIdx, ACount: Int32);
var
  moved: TList<TFloriaJSObject>;
  i, dst: Int32;
begin
  if (FRows = nil) or (ACount <= 0) then Exit;
  if (AFromIdx < 0) or (AFromIdx >= FRows.Count) then Exit;
  if AFromIdx + ACount > FRows.Count then
    ACount := FRows.Count - AFromIdx;
  if AFromIdx = AToIdx then Exit;

  moved := TList<TFloriaJSObject>.Create();
  try
    for i := 0 to ACount - 1 do
    begin
      moved.Add(FRows[AFromIdx]);
      FRows.Delete(AFromIdx);
    end;
    dst := AToIdx;
    if dst < 0 then dst := 0;
    if dst > FRows.Count then dst := FRows.Count;
    for i := 0 to moved.Count - 1 do
      FRows.Insert(dst + i, moved[i]);
  finally
    moved := nil;
  end;
  NotifyObservers(fmckReset, 0, FRows.Count, '');
end;

procedure TFloriaFTMLListModel.ClearRows();
var
  i: Int32;
begin
  if (FRows = nil) or (FRows.Count = 0) then Exit;
  if JSHeapIsAlive(Heap, FHeapId) then
    for i := 0 to FRows.Count - 1 do
      JSReleaseValue(JSMakeObject(TFloriaJSObject(FRows[i])));
  FRows.Clear();
  UpdateCountProperty();
  NotifyObservers(fmckReset, 0, 0, '');
end;

function TFloriaFTMLListModel.GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'get' then
    Exit(GetOrDefineNativeMethod('get', @FTMLListModelGetMethod));
  if AName = 'append' then
    Exit(GetOrDefineNativeMethod('append', @FTMLListModelAppendMethod));
  if AName = 'insert' then
    Exit(GetOrDefineNativeMethod('insert', @FTMLListModelInsertMethod));
  if AName = 'remove' then
    Exit(GetOrDefineNativeMethod('remove', @FTMLListModelRemoveMethod));
  if AName = 'set' then
    Exit(GetOrDefineNativeMethod('set', @FTMLListModelSetMethod));
  if AName = 'setProperty' then
    Exit(GetOrDefineNativeMethod('setProperty', @FTMLListModelSetPropertyMethod));
  if AName = 'move' then
    Exit(GetOrDefineNativeMethod('move', @FTMLListModelMoveMethod));
  if AName = 'clear' then
    Exit(GetOrDefineNativeMethod('clear', @FTMLListModelClearMethod));
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLListModel.HasProperty(const AName: string): Boolean;
begin
  if (AName = 'get') or (AName = 'append') or (AName = 'insert') or
     (AName = 'remove') or (AName = 'set') or (AName = 'setProperty') or
     (AName = 'move') or (AName = 'clear') then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ TFloriaFTMLRepeaterItem }

constructor TFloriaFTMLRepeaterItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FDefaultDelegateAST := nil;
  FCaptureEnv := nil;
  FCaptureTemplates := nil;
  FCaptureFileEnv := nil;
  FInstances := TList<TFloriaFTMLItem>.Create();
  FObservedModel := nil;
  FTargetSelf := SameText(ATypeName, 'ListView');
  FActivated := False;
  FIsRebuilding := False;
  FIsShuttingDown := False;
  DefineProperty('model', JSMakeUndefined());
  DefineProperty('delegate', JSMakeNull());
  DefineProperty('count', JSMakeNumber(0.0));
  if FTargetSelf then
  begin
    DefineProperty('spacing', JSMakeNumber(0.0));
    DefineProperty('orientation', JSMakeString('vertical'));
  end
  else
    DefineProperty('visible', JSMakeBoolean(False));
end;

destructor TFloriaFTMLRepeaterItem.Destroy();
begin
  FIsShuttingDown := True;
  DetachModelObserver();
  if FInstances <> nil then
  begin
    FInstances.Clear();
    FInstances := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaFTMLRepeaterItem.CaptureDelegate(ADelegateAST: TFloriaFTMLComponent;
  ACaptureEnv: TFloriaJSEnvironment; ACaptureTemplates: TObject;
  ACaptureFileEnv: TFloriaJSEnvironment);
begin
  FDefaultDelegateAST := ADelegateAST;
  FCaptureEnv := ACaptureEnv;
  FCaptureTemplates := ACaptureTemplates;
  FCaptureFileEnv := ACaptureFileEnv;
end;

procedure TFloriaFTMLRepeaterItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  Rebuild();
end;

procedure TFloriaFTMLRepeaterItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  DetachModelObserver();
  if FInstances <> nil then
    FInstances.Clear();
end;

function TFloriaFTMLRepeaterItem.TargetParentItem(): TFloriaFTMLItem;
begin
  if FTargetSelf then
    Result := Self
  else
    Result := FParent;
end;

function TFloriaFTMLRepeaterItem.ResolveDelegateSpec(out AAST: TFloriaFTMLComponent;
  out ACapEnv: TFloriaJSEnvironment; out ACapTemplates: TObject;
  out ACapFileEnv: TFloriaJSEnvironment): Boolean;
var
  delVal: TFloriaJSValue;
  comp: TFloriaFTMLComponentItem;
begin
  Result := False;
  AAST := nil;
  ACapEnv := nil;
  ACapTemplates := nil;
  ACapFileEnv := nil;

  delVal := GetProperty('delegate');
  if delVal.IsObject() and (delVal.ObjVal is TFloriaFTMLComponentItem) then
  begin
    comp := TFloriaFTMLComponentItem(delVal.ObjVal);
    AAST := comp.TemplateAST;
    ACapEnv := comp.CaptureEnv;
    if ACapEnv = nil then
      ACapEnv := comp.Env;
    ACapTemplates := comp.CaptureTemplates;
    ACapFileEnv := comp.CaptureFileEnv;
    Exit(AAST <> nil);
  end;

  if FDefaultDelegateAST <> nil then
  begin
    AAST := FDefaultDelegateAST;
    ACapEnv := FCaptureEnv;
    if ACapEnv = nil then
      ACapEnv := FEnv;
    ACapTemplates := FCaptureTemplates;
    ACapFileEnv := FCaptureFileEnv;
    Exit(True);
  end;
end;

procedure TFloriaFTMLRepeaterItem.DetachModelObserver();
begin
  if FObservedModel <> nil then
  begin
    FObservedModel.UnregisterObserver(Self);
    FObservedModel := nil;
  end;
end;

procedure TFloriaFTMLRepeaterItem.AttachModelObserver(const AModelVal: TFloriaJSValue);
begin
  DetachModelObserver();
  if AModelVal.IsObject() and (AModelVal.ObjVal is TFloriaFTMLListModel) then
  begin
    FObservedModel := TFloriaFTMLListModel(AModelVal.ObjVal);
    FObservedModel.RegisterObserver(Self);
  end;
end;

procedure TFloriaFTMLRepeaterItem.ClearInstances();
var
  host: IFloriaFTMLEngineContext;
  i: Int32;
  inst: TFloriaFTMLItem;
begin
  if (FInstances = nil) or (FInstances.Count = 0) then Exit;
  host := nil;
  if (FEngine <> nil) and (FEngine is IFloriaFTMLEngineContext) then
    host := FEngine as IFloriaFTMLEngineContext;

  for i := FInstances.Count - 1 downto 0 do
  begin
    inst := TFloriaFTMLItem(FInstances[i]);
    FInstances.Delete(i);
    if inst <> nil then
    begin
      if host <> nil then
        host.ReleaseDynamicSubtree(inst)
      else
        inst := nil;
    end;
  end;
end;

function TFloriaFTMLRepeaterItem.InstantiateOne(AIndex: Int32; const AEntryVal: TFloriaJSValue;
  ATargetParent: TFloriaFTMLItem; AInsertChildIdx: Int32): TFloriaFTMLItem;
var
  delAST: TFloriaFTMLComponent;
  capEnv, capFileEnv, delEnv: TFloriaJSEnvironment;
  capTemplates: TObject;
  host: IFloriaFTMLEngineContext;
  vm: TFloriaJSVM;
  keys: TStringList;
  i: Int32;
  k: string;
begin
  Result := nil;
  if (ATargetParent = nil) or (FEngine = nil) or (not (FEngine is IFloriaFTMLEngineContext)) then
    Exit;
  if not ResolveDelegateSpec(delAST, capEnv, capTemplates, capFileEnv) then
    Exit;

  host := FEngine as IFloriaFTMLEngineContext;
  vm := host.GetVM();

  delEnv := TFloriaJSEnvironment.Create(capEnv);
  if (vm <> nil) and (vm.Heap <> nil) then
    vm.Heap.TrackEnvironment(delEnv);
  delEnv.Define('index', JSMakeNumber(AIndex), True);
  delEnv.Define('modelData', AEntryVal, True);
  delEnv.Define('model', AEntryVal, True);

  if AEntryVal.IsObject() and (AEntryVal.ObjVal <> nil) then
  begin
    keys := TStringList.Create();
    try
      AEntryVal.ObjVal.GetKeys(keys);
      for i := 0 to keys.Count - 1 do
      begin
        k := keys[i];
        if (k <> '') and (k <> 'index') and (k <> 'modelData') and (k <> 'model') then
          delEnv.Define(k, AEntryVal.ObjVal.GetProperty(k), True);
      end;
    finally
      keys := nil;
    end;
  end;

  Result := host.InstantiateDynamicAST(delAST, ATargetParent, capEnv,
    capTemplates, capFileEnv, JSMakeUndefined(), delEnv, AInsertChildIdx);
end;

procedure TFloriaFTMLRepeaterItem.Rebuild();
var
  host: IFloriaFTMLEngineContext;
  targetParent, inst: TFloriaFTMLItem;
  delAST: TFloriaFTMLComponent;
  capEnv, capFileEnv: TFloriaJSEnvironment;
  capTemplates: TObject;
  modelVal, entryVal: TFloriaJSValue;
  arr: TFloriaJSArray;
  cnt, i, baseIdx: Int32;
begin
  if FIsRebuilding or FIsShuttingDown or (FEngine = nil) or
     (not (FEngine is IFloriaFTMLEngineContext)) then
    Exit;

  FIsRebuilding := True;
  try
    host := FEngine as IFloriaFTMLEngineContext;
    ClearInstances();

    modelVal := GetProperty('model');
    AttachModelObserver(modelVal);

    targetParent := TargetParentItem();
    if (targetParent = nil) or (not ResolveDelegateSpec(delAST, capEnv, capTemplates, capFileEnv)) then
    begin
      SetPropertyInternal('count', JSMakeNumber(0.0), True);
      Exit;
    end;

    cnt := 0;
    arr := nil;
    if FObservedModel <> nil then
      cnt := FObservedModel.RowCount()
    else if modelVal.IsObject() and (modelVal.ObjVal is TFloriaJSArray) then
    begin
      arr := TFloriaJSArray(modelVal.ObjVal);
      cnt := arr.Length();
    end
    else if modelVal.IsNumber() then
    begin
      cnt := Trunc(modelVal.NumVal);
      if cnt < 0 then cnt := 0;
    end;

    if FTargetSelf then
      baseIdx := 0
    else
    begin
      baseIdx := targetParent.IndexOfChild(Self);
      if baseIdx < 0 then
        baseIdx := targetParent.ChildCount();
    end;

    for i := 0 to cnt - 1 do
    begin
      if FObservedModel <> nil then
        entryVal := FObservedModel.GetRowValue(i)
      else if arr <> nil then
        entryVal := arr.GetElement(i)
      else
        entryVal := JSMakeNumber(i);

      inst := InstantiateOne(i, entryVal, targetParent, baseIdx + i);
      if inst <> nil then
        FInstances.Add(inst);
    end;

    SetPropertyInternal('count', JSMakeNumber(FInstances.Count), True);
    host.RequestRelayout(targetParent);
  finally
    FIsRebuilding := False;
  end;
end;

procedure TFloriaFTMLRepeaterItem.HandleModelChanged(AKind: TFloriaFTMLModelChangeKind;
  AIndex, ACount: Int32; const APropName: string);
var
  host: IFloriaFTMLEngineContext;
  targetParent, oldInst, newInst: TFloriaFTMLItem;
  k, baseIdx, childIdx: Int32;
begin
  if FIsRebuilding or FIsShuttingDown or (not FActivated) or (FObservedModel = nil) or
     (FEngine = nil) or (not (FEngine is IFloriaFTMLEngineContext)) then
    Exit;

  targetParent := TargetParentItem();
  if targetParent = nil then Exit;
  host := FEngine as IFloriaFTMLEngineContext;

  case AKind of
    fmckUpdated:
      begin
        FIsRebuilding := True;
        try
          for k := AIndex to AIndex + ACount - 1 do
          begin
            if (k >= 0) and (k < FInstances.Count) then
            begin
              oldInst := TFloriaFTMLItem(FInstances[k]);
              childIdx := -1;
              if oldInst <> nil then
                childIdx := targetParent.IndexOfChild(oldInst);
              FInstances[k] := nil;
              if oldInst <> nil then
                host.ReleaseDynamicSubtree(oldInst);
              if childIdx < 0 then
                childIdx := targetParent.ChildCount();
              newInst := InstantiateOne(k, FObservedModel.GetRowValue(k), targetParent, childIdx);
              FInstances[k] := newInst;
            end;
          end;
          host.RequestRelayout(targetParent);
        finally
          FIsRebuilding := False;
        end;
      end;
    fmckInserted:
      begin
        if AIndex = FInstances.Count then
        begin
          FIsRebuilding := True;
          try
            if FTargetSelf then
              baseIdx := targetParent.ChildCount()
            else
            begin
              baseIdx := targetParent.IndexOfChild(Self);
              if baseIdx < 0 then
                baseIdx := targetParent.ChildCount();
            end;
            for k := 0 to ACount - 1 do
            begin
              newInst := InstantiateOne(AIndex + k, FObservedModel.GetRowValue(AIndex + k),
                targetParent, baseIdx + k);
              if newInst <> nil then
                FInstances.Add(newInst);
            end;
            SetPropertyInternal('count', JSMakeNumber(FInstances.Count), True);
            host.RequestRelayout(targetParent);
          finally
            FIsRebuilding := False;
          end;
        end
        else
          Rebuild();
      end;
    fmckRemoved:
      begin
        if (AIndex >= 0) and (AIndex + ACount = FInstances.Count) then
        begin
          FIsRebuilding := True;
          try
            for k := FInstances.Count - 1 downto AIndex do
            begin
              oldInst := TFloriaFTMLItem(FInstances[k]);
              FInstances.Delete(k);
              if oldInst <> nil then
                host.ReleaseDynamicSubtree(oldInst);
            end;
            SetPropertyInternal('count', JSMakeNumber(FInstances.Count), True);
            host.RequestRelayout(targetParent);
          finally
            FIsRebuilding := False;
          end;
        end
        else
          Rebuild();
      end;
    else
      Rebuild();
  end;
end;

procedure TFloriaFTMLRepeaterItem.NotifyModelDestroyed();
begin
  FObservedModel := nil;
end;

procedure TFloriaFTMLRepeaterItem.ChildSubtreeReleased(AChild: TFloriaFTMLItem);
var
  idx: Int32;
begin
  if (not FIsRebuilding) and (FInstances <> nil) and (AChild <> nil) then
  begin
    idx := FInstances.IndexOf(AChild);
    if idx >= 0 then
      FInstances.Delete(idx);
  end;
end;

procedure TFloriaFTMLRepeaterItem.OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue);
begin
  if FActivated and (not FIsShuttingDown) and ((AName = 'model') or (AName = 'delegate')) then
    Rebuild();
end;

function TFloriaFTMLRepeaterItem.ItemAt(AIndex: Int32): TFloriaFTMLItem;
begin
  if (FInstances <> nil) and (AIndex >= 0) and (AIndex < FInstances.Count) then
    Result := TFloriaFTMLItem(FInstances[AIndex])
  else
    Result := nil;
end;

function TFloriaFTMLRepeaterItem.GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'itemAt' then
    Exit(GetOrDefineNativeMethod('itemAt', @FTMLRepeaterItemAtMethod));
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLRepeaterItem.HasProperty(const AName: string): Boolean;
begin
  if AName = 'itemAt' then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ Phase 4 & 5 Helpers: Easing, Color Interpolation, Comma Lists }

function FTMLEase(AT: Float64; const AEasingType: string): Float64;
var
  t: Float64;
  name: string;
begin
  t := AT;
  if t < 0.0 then t := 0.0;
  if t > 1.0 then t := 1.0;
  name := LowerCase(AEasingType);
  if (name = 'inquad') or (name = 'easeinquad') then
    Result := t * t
  else if (name = 'outquad') or (name = 'easeoutquad') then
    Result := 1.0 - (1.0 - t) * (1.0 - t)
  else if (name = 'inoutquad') or (name = 'easeinoutquad') then
  begin
    if t < 0.5 then Result := 2.0 * t * t
    else Result := 1.0 - (-2.0 * t + 2.0) * (-2.0 * t + 2.0) * 0.5;
  end
  else if (name = 'incubic') or (name = 'easeincubic') then
    Result := t * t * t
  else if (name = 'outcubic') or (name = 'easeoutcubic') then
    Result := 1.0 - Power(1.0 - t, 3.0)
  else if (name = 'inoutcubic') or (name = 'easeinoutcubic') then
  begin
    if t < 0.5 then Result := 4.0 * t * t * t
    else Result := 1.0 - Power(-2.0 * t + 2.0, 3.0) * 0.5;
  end
  else
    Result := t;
end;

function FTMLParseColorRGBA(const AStr: string; out R, G, B, A: Byte): Boolean;
var
  s: string;
  v: Int32;
begin
  Result := False;
  R := 0; G := 0; B := 0; A := 255;
  s := Trim(AStr);
  if (Length(s) > 0) and (s[0] = Ord('#')) then
    Delete(s, 0, 1);
  if Length(s) = 3 then
    s := Chr(s[0]) + Chr(s[0]) + Chr(s[1]) + Chr(s[1]) + Chr(s[2]) + Chr(s[2]);
  if Length(s) = 6 then
  begin
    if not TryStrToInt('$' + Copy(s, 0, 2), v) then Exit; R := Byte(v);
    if not TryStrToInt('$' + Copy(s, 2, 2), v) then Exit; G := Byte(v);
    if not TryStrToInt('$' + Copy(s, 4, 2), v) then Exit; B := Byte(v);
    Exit(True);
  end
  else if Length(s) = 8 then
  begin
    if not TryStrToInt('$' + Copy(s, 0, 2), v) then Exit; A := Byte(v);
    if not TryStrToInt('$' + Copy(s, 2, 2), v) then Exit; R := Byte(v);
    if not TryStrToInt('$' + Copy(s, 4, 2), v) then Exit; G := Byte(v);
    if not TryStrToInt('$' + Copy(s, 6, 2), v) then Exit; B := Byte(v);
    Exit(True);
  end;
end;

function FTMLLerpColor(const AFromStr, AToStr: string; AT: Float64): string;
var
  r1, g1, b1, a1, r2, g2, b2, a2, r, g, b, a: Byte;
begin
  if (not FTMLParseColorRGBA(AFromStr, r1, g1, b1, a1)) or
     (not FTMLParseColorRGBA(AToStr, r2, g2, b2, a2)) then
  begin
    if AT < 0.5 then Exit(AFromStr) else Exit(AToStr);
  end;
  r := Byte(Round(r1 + (r2 - r1) * AT));
  g := Byte(Round(g1 + (g2 - g1) * AT));
  b := Byte(Round(b1 + (b2 - b1) * AT));
  a := Byte(Round(a1 + (a2 - a1) * AT));
  if (a < 255) or (a1 < 255) or (a2 < 255) then
    Result := '#' + IntToHex(a, 2) + IntToHex(r, 2) + IntToHex(g, 2) + IntToHex(b, 2)
  else
    Result := '#' + IntToHex(r, 2) + IntToHex(g, 2) + IntToHex(b, 2);
end;

procedure FTMLSplitPropertyList(const ASingle, AMulti: string; out AOut: array of string;
  out ACount: Int32);
var
  src, tok: string;
  p, commaPos: Int32;
begin
  ACount := 0;
  src := Trim(AMulti);
  if src = '' then
    src := Trim(ASingle);
  if src = '' then Exit;
  while (src <> '') and (ACount <= High(AOut)) do
  begin
    commaPos := Pos(',', src);
    if commaPos >= 0 then
    begin
      tok := Trim(Copy(src, 0, commaPos));
      Delete(src, 0, commaPos + 1);
    end
    else
    begin
      tok := Trim(src);
      src := '';
    end;
    if tok <> '' then
    begin
      AOut[ACount] := tok;
      Inc(ACount);
    end;
  end;
  p := ACount;
  if p < 0 then ;
end;

{ Native Method Trampolines for Timer & Animation }

function FTMLTimerStartMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLTimerItem) then
    TFloriaFTMLTimerItem(AThis.ObjVal).StartTimer();
end;

function FTMLTimerStopMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLTimerItem) then
    TFloriaFTMLTimerItem(AThis.ObjVal).StopTimer();
end;

function FTMLTimerRestartMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLTimerItem) then
    TFloriaFTMLTimerItem(AThis.ObjVal).RestartTimer();
end;

function FTMLAnimStartMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLAnimationItem) then
    TFloriaFTMLAnimationItem(AThis.ObjVal).StartAnimation();
end;

function FTMLAnimStopMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLAnimationItem) then
    TFloriaFTMLAnimationItem(AThis.ObjVal).StopAnimation();
end;

function FTMLAnimRestartMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLAnimationItem) then
    TFloriaFTMLAnimationItem(AThis.ObjVal).RestartAnimation();
end;

function FTMLAnimPauseMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLAnimationItem) then
    TFloriaFTMLAnimationItem(AThis.ObjVal).SetProperty('paused', JSMakeBoolean(True));
end;

function FTMLAnimResumeMethod(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  Result := JSMakeUndefined();
  if AThis.IsObject() and (AThis.ObjVal is TFloriaFTMLAnimationItem) then
    TFloriaFTMLAnimationItem(AThis.ObjVal).SetProperty('paused', JSMakeBoolean(False));
end;

{ TFloriaFTMLTimerItem }

constructor TFloriaFTMLTimerItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FElapsedMs := 0.0;
  FActivated := False;
  FIsShuttingDown := False;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('interval', JSMakeNumber(1000.0));
  DefineProperty('running', JSMakeBoolean(False));
  DefineProperty('repeat', JSMakeBoolean(False));
  DefineProperty('triggeredOnStart', JSMakeBoolean(False));
end;

destructor TFloriaFTMLTimerItem.Destroy();
begin
  FIsShuttingDown := True;
  inherited Destroy();
end;

procedure TFloriaFTMLTimerItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  FElapsedMs := 0.0;
  if GetPropertyAsBoolean('running', False) and GetPropertyAsBoolean('triggeredOnStart', False) then
    EmitSignal('triggered');
end;

procedure TFloriaFTMLTimerItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
end;

procedure TFloriaFTMLTimerItem.OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue);
begin
  inherited OnPropertyUpdated(AName, AValue);
  if FActivated and (not FIsShuttingDown) and (AName = 'running') then
  begin
    FElapsedMs := 0.0;
    if AValue.ToBoolean() and GetPropertyAsBoolean('triggeredOnStart', False) then
      EmitSignal('triggered');
  end;
end;

procedure TFloriaFTMLTimerItem.StartTimer();
begin
  SetProperty('running', JSMakeBoolean(True));
end;

procedure TFloriaFTMLTimerItem.StopTimer();
begin
  SetProperty('running', JSMakeBoolean(False));
  FElapsedMs := 0.0;
end;

procedure TFloriaFTMLTimerItem.RestartTimer();
begin
  StopTimer();
  StartTimer();
end;

procedure TFloriaFTMLTimerItem.TickDynamic(ADeltaMs: Float64);
var
  intervalMs: Float64;
  isRepeat: Boolean;
begin
  if (not FActivated) or FIsShuttingDown or (ADeltaMs <= 0.0) then Exit;
  if not GetPropertyAsBoolean('running', False) then Exit;

  intervalMs := GetPropertyAsNumber('interval', 1000.0);
  if intervalMs < 1.0 then intervalMs := 1.0;
  isRepeat := GetPropertyAsBoolean('repeat', False);

  FElapsedMs := FElapsedMs + ADeltaMs;
  while (not FIsShuttingDown) and GetPropertyAsBoolean('running', False) and
        (FElapsedMs >= intervalMs) do
  begin
    FElapsedMs := FElapsedMs - intervalMs;
    if not isRepeat then
    begin
      SetPropertyInternal('running', JSMakeBoolean(False), True);
      FElapsedMs := 0.0;
    end;
    EmitSignal('triggered');
    if not isRepeat then
      Break;
  end;
end;

function TFloriaFTMLTimerItem.HasActiveTick(): Boolean;
begin
  Result := FActivated and (not FIsShuttingDown) and GetPropertyAsBoolean('running', False);
end;

function TFloriaFTMLTimerItem.NextTickDelayMS(): Int32;
var
  intervalMs, rem: Float64;
begin
  if not HasActiveTick() then
    Exit(-1);
  intervalMs := GetPropertyAsNumber('interval', 1000.0);
  if intervalMs < 1.0 then intervalMs := 1.0;
  rem := intervalMs - FElapsedMs;
  if rem <= 0.0 then Exit(0);
  Result := Ceil(rem);
  if Result < 1 then Result := 1;
end;

function TFloriaFTMLTimerItem.GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'start' then Exit(GetOrDefineNativeMethod('start', @FTMLTimerStartMethod));
  if AName = 'stop' then Exit(GetOrDefineNativeMethod('stop', @FTMLTimerStopMethod));
  if AName = 'restart' then Exit(GetOrDefineNativeMethod('restart', @FTMLTimerRestartMethod));
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLTimerItem.HasProperty(const AName: string): Boolean;
begin
  if (AName = 'start') or (AName = 'stop') or (AName = 'restart') then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ TFloriaFTMLAnimationItem }

constructor TFloriaFTMLAnimationItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FActivated := False;
  FIsRunning := False;
  FIsPaused := False;
  FIsShuttingDown := False;
  FElapsedMs := 0.0;
  FCurrentLoop := 0;
  FSeqIndex := 0;
  FHasExplicitBounds := False;
  FExplicitTarget := nil;
  SetLength(FExplicitProps, 0);
  SetLength(FStartValues, 0);
  SetLength(FEndValues, 0);
  FGroupParent := nil;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('target', JSMakeNull());
  DefineProperty('property', JSMakeString(''));
  DefineProperty('properties', JSMakeString(''));
  DefineProperty('from', JSMakeUndefined());
  DefineProperty('to', JSMakeUndefined());
  DefineProperty('duration', JSMakeNumber(250.0));
  DefineProperty('running', JSMakeBoolean(False));
  DefineProperty('paused', JSMakeBoolean(False));
  DefineProperty('loops', JSMakeNumber(1.0));
  DefineProperty('easing.type', JSMakeString('Linear'));
end;

destructor TFloriaFTMLAnimationItem.Destroy();
begin
  FIsShuttingDown := True;
  ReleaseExplicitValues();
  inherited Destroy();
end;

procedure TFloriaFTMLAnimationItem.ReleaseExplicitValues();
var
  i: Int32;
begin
  if JSHeapIsAlive(Heap, FHeapId) then
  begin
    for i := 0 to High(FStartValues) do
      JSReleaseValue(FStartValues[i]);
    for i := 0 to High(FEndValues) do
      JSReleaseValue(FEndValues[i]);
  end;
  SetLength(FStartValues, 0);
  SetLength(FEndValues, 0);
  SetLength(FExplicitProps, 0);
end;

procedure TFloriaFTMLAnimationItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  if not (FParent is TFloriaFTMLAnimationItem) and
     not (FParent is TFloriaFTMLBehaviorItem) and
     not (FParent is TFloriaFTMLTransitionItem) then
  begin
    if GetPropertyAsBoolean('running', False) then
      StartAnimation();
  end;
end;

procedure TFloriaFTMLAnimationItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  FIsRunning := False;
  FExplicitTarget := nil;
  FGroupParent := nil;
  ReleaseExplicitValues();
end;

procedure TFloriaFTMLAnimationItem.OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue);
begin
  inherited OnPropertyUpdated(AName, AValue);
  if FActivated and (not FIsShuttingDown) then
  begin
    if AName = 'paused' then
      FIsPaused := AValue.ToBoolean()
    else if AName = 'running' then
    begin
      if AValue.ToBoolean() and (not FIsRunning) then
        StartAnimation()
      else if (not AValue.ToBoolean()) and FIsRunning then
        StopAnimation();
    end;
  end;
end;

procedure TFloriaFTMLAnimationItem.ResolveTargetsAndBounds();
var
  tVal, fromVal, toVal, curVal: TFloriaJSValue;
  pNames: array[0..31] of string;
  pCount, i: Int32;
begin
  ReleaseExplicitValues();

  tVal := GetProperty('target');
  if tVal.IsObject() and (tVal.ObjVal is TFloriaFTMLItem) then
    FExplicitTarget := TFloriaFTMLItem(tVal.ObjVal)
  else if (FParent <> nil) and (not (FParent is TFloriaFTMLAnimationItem)) and
          (not (FParent is TFloriaFTMLBehaviorItem)) and
          (not (FParent is TFloriaFTMLTransitionItem)) then
    FExplicitTarget := FParent
  else
    FExplicitTarget := nil;

  if (FExplicitTarget = nil) or SameText(TypeName, 'PauseAnimation') or
     SameText(TypeName, 'SequentialAnimation') or SameText(TypeName, 'ParallelAnimation') then
    Exit;

  FTMLSplitPropertyList(GetPropertyAsString('property', ''),
    GetPropertyAsString('properties', ''), pNames, pCount);
  if pCount = 0 then Exit;

  fromVal := GetProperty('from');
  toVal := GetProperty('to');
  SetLength(FExplicitProps, pCount);
  SetLength(FStartValues, pCount);
  SetLength(FEndValues, pCount);

  for i := 0 to pCount - 1 do
  begin
    FExplicitProps[i] := pNames[i];
    if not fromVal.IsUndefined() then
      FStartValues[i] := fromVal
    else
    begin
      curVal := FExplicitTarget.GetProperty(pNames[i]);
      FStartValues[i] := curVal;
    end;
    if not toVal.IsUndefined() then
      FEndValues[i] := toVal
    else
      FEndValues[i] := FExplicitTarget.GetProperty(pNames[i]);
    JSRetainValue(FStartValues[i]);
    JSRetainValue(FEndValues[i]);
  end;
end;

procedure TFloriaFTMLAnimationItem.ApplyInterpolatedFrame(AEasedT: Float64);
var
  i: Int32;
  v1, v2, interp: Float64;
  colStr: string;
begin
  if (FExplicitTarget = nil) or FIsShuttingDown then Exit;

  for i := 0 to High(FExplicitProps) do
  begin
    if SameText(TypeName, 'ColorAnimation') then
    begin
      colStr := FTMLLerpColor(FStartValues[i].ToString(), FEndValues[i].ToString(), AEasedT);
      FExplicitTarget.SetPropertyFromBehavior(FExplicitProps[i], JSMakeString(colStr));
    end
    else
    begin
      v1 := FStartValues[i].ToNumber();
      v2 := FEndValues[i].ToNumber();
      interp := v1 + (v2 - v1) * AEasedT;
      FExplicitTarget.SetPropertyFromBehavior(FExplicitProps[i], JSMakeNumber(interp));
    end;
  end;
end;

procedure TFloriaFTMLAnimationItem.StartChildAnimations();
var
  i: Int32;
  ch: TFloriaFTMLAnimationItem;
begin
  if SameText(TypeName, 'SequentialAnimation') then
  begin
    FSeqIndex := 0;
    while FSeqIndex < ChildCount() do
    begin
      if GetChild(FSeqIndex) is TFloriaFTMLAnimationItem then
      begin
        ch := TFloriaFTMLAnimationItem(GetChild(FSeqIndex));
        ch.FGroupParent := Self;
        if FHasExplicitBounds then
          ch.StartWithExplicitTarget(FExplicitTarget, FExplicitProps, FStartValues[0], FEndValues[0])
        else
          ch.StartAnimation();
        Exit;
      end;
      Inc(FSeqIndex);
    end;
    CompleteAnimation();
  end
  else if SameText(TypeName, 'ParallelAnimation') then
  begin
    for i := 0 to ChildCount() - 1 do
    begin
      if GetChild(i) is TFloriaFTMLAnimationItem then
      begin
        ch := TFloriaFTMLAnimationItem(GetChild(i));
        ch.FGroupParent := Self;
        if FHasExplicitBounds then
          ch.StartWithExplicitTarget(FExplicitTarget, FExplicitProps, FStartValues[0], FEndValues[0])
        else
          ch.StartAnimation();
      end;
    end;
    if ChildCount() = 0 then
      CompleteAnimation();
  end;
end;

procedure TFloriaFTMLAnimationItem.StopChildAnimations();
var
  i: Int32;
begin
  for i := 0 to ChildCount() - 1 do
    if GetChild(i) is TFloriaFTMLAnimationItem then
      TFloriaFTMLAnimationItem(GetChild(i)).StopAnimation();
end;

procedure TFloriaFTMLAnimationItem.StartAnimation();
var
  dur: Float64;
begin
  if FIsShuttingDown then Exit;
  if not FHasExplicitBounds then
    ResolveTargetsAndBounds();
  FElapsedMs := 0.0;
  FCurrentLoop := 0;
  FIsPaused := GetPropertyAsBoolean('paused', False);
  FIsRunning := True;
  SetPropertyInternal('running', JSMakeBoolean(True), True);
  EmitSignal('started');

  if SameText(TypeName, 'SequentialAnimation') or SameText(TypeName, 'ParallelAnimation') then
  begin
    StartChildAnimations();
    Exit;
  end;

  dur := GetPropertyAsNumber('duration', 250.0);
  if dur <= 0.0 then
  begin
    ApplyInterpolatedFrame(1.0);
    CompleteAnimation();
  end
  else
    ApplyInterpolatedFrame(0.0);
end;

procedure TFloriaFTMLAnimationItem.StartWithExplicitTarget(ATarget: TFloriaFTMLItem;
  const APropNames: array of string; const AFromVal, AToVal: TFloriaJSValue);
var
  i: Int32;
  dur: Float64;
begin
  if FIsShuttingDown then Exit;
  FHasExplicitBounds := True;
  ReleaseExplicitValues();
  FExplicitTarget := ATarget;
  SetLength(FExplicitProps, Length(APropNames));
  SetLength(FStartValues, Length(APropNames));
  SetLength(FEndValues, Length(APropNames));
  for i := 0 to High(APropNames) do
  begin
    FExplicitProps[i] := APropNames[i];
    FStartValues[i] := AFromVal;
    FEndValues[i] := AToVal;
    JSRetainValue(FStartValues[i]);
    JSRetainValue(FEndValues[i]);
  end;

  FElapsedMs := 0.0;
  FCurrentLoop := 0;
  FIsPaused := False;
  FIsRunning := True;
  SetPropertyInternal('running', JSMakeBoolean(True), True);
  EmitSignal('started');

  if SameText(TypeName, 'SequentialAnimation') or SameText(TypeName, 'ParallelAnimation') then
  begin
    StartChildAnimations();
    Exit;
  end;

  dur := GetPropertyAsNumber('duration', 250.0);
  if dur <= 0.0 then
  begin
    ApplyInterpolatedFrame(1.0);
    CompleteAnimation();
  end
  else
    ApplyInterpolatedFrame(0.0);
end;

procedure TFloriaFTMLAnimationItem.StopAnimation();
begin
  if not FIsRunning then Exit;
  FIsRunning := False;
  FHasExplicitBounds := False;
  StopChildAnimations();
  SetPropertyInternal('running', JSMakeBoolean(False), True);
  EmitSignal('stopped');
end;

procedure TFloriaFTMLAnimationItem.RestartAnimation();
begin
  StopAnimation();
  StartAnimation();
end;

procedure TFloriaFTMLAnimationItem.CompleteAnimation();
var
  loops: Int32;
  gp: TFloriaFTMLAnimationItem;
begin
  loops := Round(GetPropertyAsNumber('loops', 1.0));
  if (loops < 0) or (FCurrentLoop + 1 < loops) then
  begin
    Inc(FCurrentLoop);
    FElapsedMs := 0.0;
    if SameText(TypeName, 'SequentialAnimation') or SameText(TypeName, 'ParallelAnimation') then
      StartChildAnimations()
    else
      ApplyInterpolatedFrame(0.0);
    Exit;
  end;

  FIsRunning := False;
  FHasExplicitBounds := False;
  gp := FGroupParent;
  FGroupParent := nil;
  SetPropertyInternal('running', JSMakeBoolean(False), True);
  EmitSignal('finished');
  if (gp <> nil) and (not FIsShuttingDown) then
    gp.HandleChildFinished(Self);
end;

procedure TFloriaFTMLAnimationItem.HandleChildFinished(AChild: TFloriaFTMLAnimationItem);
var
  i: Int32;
  anyRunning: Boolean;
  nextAnim: TFloriaFTMLAnimationItem;
begin
  if (not FIsRunning) or FIsShuttingDown then Exit;

  if SameText(TypeName, 'SequentialAnimation') then
  begin
    Inc(FSeqIndex);
    while FSeqIndex < ChildCount() do
    begin
      if GetChild(FSeqIndex) is TFloriaFTMLAnimationItem then
      begin
        nextAnim := TFloriaFTMLAnimationItem(GetChild(FSeqIndex));
        nextAnim.FGroupParent := Self;
        if FHasExplicitBounds then
          nextAnim.StartWithExplicitTarget(FExplicitTarget, FExplicitProps, FStartValues[0], FEndValues[0])
        else
          nextAnim.StartAnimation();
        Exit;
      end;
      Inc(FSeqIndex);
    end;
    CompleteAnimation();
  end
  else if SameText(TypeName, 'ParallelAnimation') then
  begin
    anyRunning := False;
    for i := 0 to ChildCount() - 1 do
    begin
      if (GetChild(i) is TFloriaFTMLAnimationItem) and
         TFloriaFTMLAnimationItem(GetChild(i)).IsRunning then
      begin
        anyRunning := True;
        Break;
      end;
    end;
    if not anyRunning then
      CompleteAnimation();
  end;
end;

procedure TFloriaFTMLAnimationItem.TickDynamic(ADeltaMs: Float64);
var
  dur, rawT, easedT: Float64;
  i: Int32;
begin
  if (not FIsRunning) or FIsPaused or FIsShuttingDown or (ADeltaMs <= 0.0) then
    Exit;

  if SameText(TypeName, 'SequentialAnimation') then
  begin
    if (FSeqIndex >= 0) and (FSeqIndex < ChildCount()) and
       (GetChild(FSeqIndex) is TFloriaFTMLAnimationItem) then
      TFloriaFTMLAnimationItem(GetChild(FSeqIndex)).TickDynamic(ADeltaMs);
    Exit;
  end
  else if SameText(TypeName, 'ParallelAnimation') then
  begin
    for i := 0 to ChildCount() - 1 do
      if GetChild(i) is TFloriaFTMLAnimationItem then
        TFloriaFTMLAnimationItem(GetChild(i)).TickDynamic(ADeltaMs);
    Exit;
  end;

  dur := GetPropertyAsNumber('duration', 250.0);
  if dur <= 0.0 then
    rawT := 1.0
  else
  begin
    FElapsedMs := FElapsedMs + ADeltaMs;
    rawT := FElapsedMs / dur;
    if rawT > 1.0 then rawT := 1.0;
  end;

  if not SameText(TypeName, 'PauseAnimation') then
  begin
    easedT := FTMLEase(rawT, GetPropertyAsString('easing.type', 'Linear'));
    ApplyInterpolatedFrame(easedT);
  end;

  if rawT >= 1.0 then
    CompleteAnimation();
end;

function TFloriaFTMLAnimationItem.HasActiveTick(): Boolean;
begin
  Result := FIsRunning and (not FIsPaused) and (not FIsShuttingDown) and (FGroupParent = nil);
end;

function TFloriaFTMLAnimationItem.GetPropertyWithReceiver(const AName: string;
  AReceiver: TFloriaJSObject): TFloriaJSValue;
begin
  if AName = 'start' then Exit(GetOrDefineNativeMethod('start', @FTMLAnimStartMethod));
  if AName = 'stop' then Exit(GetOrDefineNativeMethod('stop', @FTMLAnimStopMethod));
  if AName = 'restart' then Exit(GetOrDefineNativeMethod('restart', @FTMLAnimRestartMethod));
  if AName = 'pause' then Exit(GetOrDefineNativeMethod('pause', @FTMLAnimPauseMethod));
  if AName = 'resume' then Exit(GetOrDefineNativeMethod('resume', @FTMLAnimResumeMethod));
  Result := inherited GetPropertyWithReceiver(AName, AReceiver);
end;

function TFloriaFTMLAnimationItem.HasProperty(const AName: string): Boolean;
begin
  if (AName = 'start') or (AName = 'stop') or (AName = 'restart') or
     (AName = 'pause') or (AName = 'resume') then
    Exit(True);
  Result := inherited HasProperty(AName);
end;

{ TFloriaFTMLBehaviorItem }

constructor TFloriaFTMLBehaviorItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FRegisteredOn := nil;
  FActivated := False;
  FIsShuttingDown := False;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('enabled', JSMakeBoolean(True));
  DefineProperty('targetProperty', JSMakeString(''));
end;

destructor TFloriaFTMLBehaviorItem.Destroy();
begin
  FIsShuttingDown := True;
  if FRegisteredOn <> nil then
  begin
    FRegisteredOn.UnregisterBehavior(Self);
    FRegisteredOn := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaFTMLBehaviorItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  if (FParent <> nil) and (FRegisteredOn <> FParent) then
  begin
    if FRegisteredOn <> nil then
      FRegisteredOn.UnregisterBehavior(Self);
    FRegisteredOn := FParent;
    FRegisteredOn.RegisterBehavior(Self);
  end;
end;

procedure TFloriaFTMLBehaviorItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  if FRegisteredOn <> nil then
  begin
    FRegisteredOn.UnregisterBehavior(Self);
    FRegisteredOn := nil;
  end;
end;

function TFloriaFTMLBehaviorItem.MatchesProperty(const APropName: string): Boolean;
begin
  Result := FActivated and (not FIsShuttingDown) and
    GetPropertyAsBoolean('enabled', True) and
    (GetPropertyAsString('targetProperty', '') = APropName);
end;

function TFloriaFTMLBehaviorItem.TriggerTransition(const AOldVal, ANewVal: TFloriaJSValue): Boolean;
var
  i: Int32;
  anim: TFloriaFTMLAnimationItem;
  props: array[0..0] of string;
begin
  Result := False;
  if (not FActivated) or FIsShuttingDown or (FParent = nil) then Exit;
  for i := 0 to ChildCount() - 1 do
  begin
    if GetChild(i) is TFloriaFTMLAnimationItem then
    begin
      anim := TFloriaFTMLAnimationItem(GetChild(i));
      if anim.IsRunning then
        anim.StopAnimation();
      props[0] := GetPropertyAsString('targetProperty', '');
      anim.StartWithExplicitTarget(FParent, props, AOldVal, ANewVal);
      Exit(True);
    end;
  end;
end;

{ TFloriaFTMLPropertyChanges }

constructor TFloriaFTMLPropertyChanges.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FCapturedAST := nil;
  FCaptureEnv := nil;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('target', JSMakeNull());
  DefineProperty('explicit', JSMakeBoolean(False));
  DefineProperty('restoreEntryValues', JSMakeBoolean(True));
end;

destructor TFloriaFTMLPropertyChanges.Destroy();
begin
  FCapturedAST := nil;
  FCaptureEnv := nil;
  inherited Destroy();
end;

procedure TFloriaFTMLPropertyChanges.CaptureChanges(AAST: TFloriaFTMLComponent;
  ACaptureEnv: TFloriaJSEnvironment);
begin
  FCapturedAST := AAST;
  FCaptureEnv := ACaptureEnv;
end;

procedure TFloriaFTMLPropertyChanges.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FCapturedAST := nil;
  FCaptureEnv := nil;
end;

function IsPropertyChangesMetaKey(const AName: string): Boolean;
begin
  Result := (AName = '') or (AName = 'target') or (AName = 'explicit') or
    (AName = 'restoreEntryValues');
end;

function TFloriaFTMLPropertyChanges.GetOverrideCount(): Int32;
var
  i: Int32;
begin
  Result := 0;
  if FCapturedAST = nil then Exit;
  for i := 0 to FCapturedAST.GetPropertyCount() - 1 do
    if not IsPropertyChangesMetaKey(FCapturedAST.GetPropertyName(i)) then
      Inc(Result);
end;

function TFloriaFTMLPropertyChanges.GetOverridePair(AIndex: Int32; out APropName: string;
  out AValue: TFloriaJSValue): Boolean;
var
  i, cur: Int32;
  specExpr: TFloriaJSExprNode;
  ctx: IFloriaFTMLEngineContext;
  vm: TFloriaJSVM;
  compiler: TFloriaJSCompiler;
  code: TFloriaJSBytecode;
  evalEnv: TFloriaJSEnvironment;
begin
  Result := False;
  APropName := '';
  AValue := JSMakeUndefined();
  if FCapturedAST = nil then Exit;

  cur := 0;
  for i := 0 to FCapturedAST.GetPropertyCount() - 1 do
  begin
    APropName := FCapturedAST.GetPropertyName(i);
    if IsPropertyChangesMetaKey(APropName) then Continue;
    if cur = AIndex then
    begin
      specExpr := FCapturedAST.GetPropertyExpr(i);
      if specExpr = nil then Exit(False);
      if (FEngine <> nil) and (FEngine is IFloriaFTMLEngineContext) then
      begin
        ctx := FEngine as IFloriaFTMLEngineContext;
        vm := ctx.GetVM();
        compiler := ctx.GetCompiler();
        if (vm <> nil) and (compiler <> nil) then
        begin
          evalEnv := FCaptureEnv;
          if evalEnv = nil then evalEnv := FEnv;
          code := compiler.CompileExpression(specExpr);
          try
            AValue := vm.Execute(code, evalEnv);
          finally
            code.Release();
          end;
          Exit(True);
        end;
      end;
      Exit(False);
    end;
    Inc(cur);
  end;
end;

{ TFloriaFTMLStateItem }

constructor TFloriaFTMLStateItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FActivated := False;
  FIsShuttingDown := False;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('name', JSMakeString(''));
  DefineProperty('when', JSMakeBoolean(False));
  DefineProperty('extend', JSMakeString(''));
end;

procedure TFloriaFTMLStateItem.ActivateDynamic();
var
  stName: string;
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  stName := GetPropertyAsString('name', '');
  if (FParent <> nil) and (stName <> '') and GetPropertyAsBoolean('when', False) then
    FParent.SetProperty('state', JSMakeString(stName));
end;

procedure TFloriaFTMLStateItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
end;

procedure TFloriaFTMLStateItem.OnPropertyUpdated(const AName: string; const AValue: TFloriaJSValue);
var
  stName: string;
  i: Int32;
  ch: TFloriaFTMLItem;
begin
  inherited OnPropertyUpdated(AName, AValue);
  if FActivated and (not FIsShuttingDown) and (FParent <> nil) and (AName = 'when') then
  begin
    stName := GetPropertyAsString('name', '');
    if stName = '' then Exit;
    if AValue.ToBoolean() then
      FParent.SetProperty('state', JSMakeString(stName))
    else if FParent.GetPropertyAsString('state', '') = stName then
    begin
      for i := 0 to FParent.ChildCount() - 1 do
      begin
        ch := FParent.GetChild(i);
        if (ch is TFloriaFTMLStateItem) and (ch <> Self) and
           ch.GetPropertyAsBoolean('when', False) and
           (ch.GetPropertyAsString('name', '') <> '') then
        begin
          FParent.SetProperty('state', JSMakeString(ch.GetPropertyAsString('name', '')));
          Exit;
        end;
      end;
      FParent.SetProperty('state', JSMakeString(''));
    end;
  end;
end;

{ TFloriaFTMLTransitionItem }

constructor TFloriaFTMLTransitionItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('from', JSMakeString('*'));
  DefineProperty('to', JSMakeString('*'));
  DefineProperty('reversible', JSMakeBoolean(False));
end;

function TFloriaFTMLTransitionItem.MatchesStates(const AFromState, AToState: string): Boolean;
var
  fStr, tStr: string;
begin
  fStr := GetPropertyAsString('from', '*');
  tStr := GetPropertyAsString('to', '*');
  if ((fStr = '*') or (fStr = AFromState)) and ((tStr = '*') or (tStr = AToState)) then
    Exit(True);
  if GetPropertyAsBoolean('reversible', False) then
    Result := ((fStr = '*') or (fStr = AToState)) and ((tStr = '*') or (tStr = AFromState))
  else
    Result := False;
end;

function TFloriaFTMLTransitionItem.TryAnimateTargetProperty(ATarget: TFloriaFTMLItem;
  const APropName: string; const AFromVal, AToVal: TFloriaJSValue): Boolean;
var
  i, k, pCount: Int32;
  anim: TFloriaFTMLAnimationItem;
  pNames: array[0..31] of string;
  tVal: TFloriaJSValue;
  matchedProp: Boolean;
  singleArr: array[0..0] of string;

  function CheckAnimMatch(ACand: TFloriaFTMLAnimationItem): Boolean;
  var
    k: Int32;
  begin
    tVal := ACand.GetProperty('target');
    if tVal.IsObject() and (tVal.ObjVal is TFloriaFTMLItem) and (tVal.ObjVal <> ATarget) then
      Exit(False);
    FTMLSplitPropertyList(ACand.GetPropertyAsString('property', ''),
      ACand.GetPropertyAsString('properties', ''), pNames, pCount);
    if pCount = 0 then
      Exit(True);
    for k := 0 to pCount - 1 do
      if pNames[k] = APropName then
        Exit(True);
    Result := False;
  end;

begin
  Result := False;
  for i := 0 to ChildCount() - 1 do
  begin
    if GetChild(i) is TFloriaFTMLAnimationItem then
    begin
      anim := TFloriaFTMLAnimationItem(GetChild(i));
      matchedProp := CheckAnimMatch(anim);
      if matchedProp then
      begin
        singleArr[0] := APropName;
        anim.StartWithExplicitTarget(ATarget, singleArr, AFromVal, AToVal);
        Exit(True);
      end;
    end;
  end;
end;

{ TFloriaFTMLConnectionsItem }

constructor TFloriaFTMLConnectionsItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FSubscribedTarget := nil;
  FActivated := False;
  FIsShuttingDown := False;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('target', JSMakeNull());
  DefineProperty('enabled', JSMakeBoolean(True));
  DefineProperty('ignoreUnknownSignals', JSMakeBoolean(True));
end;

destructor TFloriaFTMLConnectionsItem.Destroy();
begin
  FIsShuttingDown := True;
  if FSubscribedTarget <> nil then
  begin
    FSubscribedTarget.UnregisterConnection(Self);
    FSubscribedTarget := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaFTMLConnectionsItem.RebindTarget();
var
  tVal: TFloriaJSValue;
  newTarget: TFloriaFTMLItem;
begin
  if FIsShuttingDown then Exit;
  tVal := GetProperty('target');
  if tVal.IsObject() and (tVal.ObjVal is TFloriaFTMLItem) then
    newTarget := TFloriaFTMLItem(tVal.ObjVal)
  else
    newTarget := FParent;

  if newTarget <> FSubscribedTarget then
  begin
    if FSubscribedTarget <> nil then
      FSubscribedTarget.UnregisterConnection(Self);
    FSubscribedTarget := newTarget;
    if FSubscribedTarget <> nil then
      FSubscribedTarget.RegisterConnection(Self);
  end;
end;

procedure TFloriaFTMLConnectionsItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  RebindTarget();
end;

procedure TFloriaFTMLConnectionsItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  if FSubscribedTarget <> nil then
  begin
    FSubscribedTarget.UnregisterConnection(Self);
    FSubscribedTarget := nil;
  end;
end;

procedure TFloriaFTMLConnectionsItem.OnPropertyUpdated(const AName: string;
  const AValue: TFloriaJSValue);
begin
  inherited OnPropertyUpdated(AName, AValue);
  if FActivated and (not FIsShuttingDown) and (AName = 'target') then
    RebindTarget();
end;

procedure TFloriaFTMLConnectionsItem.NotifyTargetDestroyed();
begin
  FSubscribedTarget := nil;
end;

{ TFloriaFTMLBindingItem }

constructor TFloriaFTMLBindingItem.CreateItem(const ATypeName: string; AEngine: TObject);
begin
  inherited CreateItem(ATypeName, AEngine);
  FActivated := False;
  FIsShuttingDown := False;
  FApplied := False;
  FAppliedTarget := nil;
  FAppliedProp := '';
  FSavedValue := JSMakeUndefined();
  FSuspendedBinding := nil;
  DefineProperty('visible', JSMakeBoolean(False));
  DefineProperty('target', JSMakeNull());
  DefineProperty('property', JSMakeString(''));
  DefineProperty('value', JSMakeUndefined());
  DefineProperty('when', JSMakeBoolean(True));
end;

destructor TFloriaFTMLBindingItem.Destroy();
begin
  FIsShuttingDown := True;
  ClearSavedState(False);
  inherited Destroy();
end;

procedure TFloriaFTMLBindingItem.ClearSavedState(ARestore: Boolean);
begin
  if FApplied then
  begin
    if ARestore and (FAppliedTarget <> nil) and (FAppliedProp <> '') then
    begin
      if (FSuspendedBinding <> nil) and (FBindingManager <> nil) then
      begin
        FBindingManager.SetBindingEnabled(FSuspendedBinding, True);
        FBindingManager.EvaluateBinding(FSuspendedBinding);
      end
      else
        FAppliedTarget.SetPropertyInternal(FAppliedProp, FSavedValue, True);
    end;
    if JSHeapIsAlive(Heap, FHeapId) then
      JSReleaseValue(FSavedValue);
  end;
  FSavedValue := JSMakeUndefined();
  FSuspendedBinding := nil;
  FAppliedTarget := nil;
  FAppliedProp := '';
  FApplied := False;
end;

procedure TFloriaFTMLBindingItem.SyncConditionalBinding();
var
  wantActive: Boolean;
  tVal, curVal: TFloriaJSValue;
  targetItem: TFloriaFTMLItem;
  propStr: string;
begin
  if (not FActivated) or FIsShuttingDown then Exit;
  wantActive := GetPropertyAsBoolean('when', True);
  tVal := GetProperty('target');
  if tVal.IsObject() and (tVal.ObjVal is TFloriaFTMLItem) then
    targetItem := TFloriaFTMLItem(tVal.ObjVal)
  else
    targetItem := nil;
  propStr := GetPropertyAsString('property', '');

  if FApplied and ((not wantActive) or (targetItem <> FAppliedTarget) or (propStr <> FAppliedProp)) then
    ClearSavedState(True);

  if wantActive and (targetItem <> nil) and (propStr <> '') then
  begin
    if not FApplied then
    begin
      FAppliedTarget := targetItem;
      FAppliedProp := propStr;
      curVal := targetItem.GetProperty(propStr);
      FSavedValue := curVal;
      JSRetainValue(FSavedValue);
      FSuspendedBinding := targetItem.GetBinding(propStr);
      if (FSuspendedBinding <> nil) and (FBindingManager <> nil) then
        FBindingManager.SetBindingEnabled(FSuspendedBinding, False);
      FApplied := True;
    end;
    targetItem.SetPropertyFromBehavior(propStr, GetProperty('value'));
  end;
end;

procedure TFloriaFTMLBindingItem.ActivateDynamic();
begin
  inherited ActivateDynamic();
  if FIsShuttingDown then Exit;
  FActivated := True;
  SyncConditionalBinding();
end;

procedure TFloriaFTMLBindingItem.ShutdownDynamic();
begin
  inherited ShutdownDynamic();
  FIsShuttingDown := True;
  ClearSavedState(False);
end;

procedure TFloriaFTMLBindingItem.OnPropertyUpdated(const AName: string;
  const AValue: TFloriaJSValue);
begin
  inherited OnPropertyUpdated(AName, AValue);
  if FActivated and (not FIsShuttingDown) and
     ((AName = 'when') or (AName = 'value') or (AName = 'target') or (AName = 'property')) then
    SyncConditionalBinding();
end;

end.
