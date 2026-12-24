{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Object Pascal FTML Declarative Integration              }
{                                                                          }
{   Bridges Floria Toolkit Markup Language (FTML) and Floria JS runtime    }
{   with native Floria.Toolkit widgets (TFtWindow, TFtButton, TFtLabel).   }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.FTML;

interface

uses
  Classes, SysUtils, Math, Generics.Collections, StrUtils, DateUtils, IO.Files,
  floriajs,
  Floria.FTML.AST, Floria.FTML.Parser, Floria.FTML.Types,
  Floria.FTML.Binding, Floria.FTML.Engine,
  Floria.Toolkit,
  Floria.Toolkit.Types, Floria.Toolkit.Widget, Floria.Toolkit.Window,
  Floria.Toolkit.Widget.Texts, Floria.Toolkit.Widget.Buttons,
  Floria.Toolkit.Widget.TextInputs, Floria.Toolkit.Widget.TextAreas,
  Floria.Toolkit.Widget.Switches, Floria.Toolkit.Widget.Selectors,
  Floria.Toolkit.Widget.Meters, Floria.Toolkit.Widget.Images,
  Floria.Toolkit.Widget.ScrollBars, Floria.Toolkit.Widget.PathBars,
  Floria.Toolkit.Widget.UrlBars, Floria.Toolkit.Widget.Containers,
  Floria.Toolkit.Widget.Layouts, Floria.Toolkit.Widget.Splitters,
  Floria.Toolkit.Widget.Tabs, Floria.Toolkit.Widget.Menus,
  Floria.Toolkit.Widget.TreeViews, Floria.Toolkit.Widget.Tables,
  Floria.Toolkit.Widget.IconViews, Floria.Toolkit.Widget.DrawingAreas,
  Floria.Toolkit.Widget.Rulers, Floria.Toolkit.Widget.Scrubbers,
  Floria.Toolkit.Dialogs, Floria.Toolkit.App, Floria.Toolkit.Icons, Floria.Toolkit.Backend,
  Floria.Toolkit.FTML.Res;

type
  { Re-exported FTML core types }
  TFloriaFTMLComponent      = Floria.FTML.AST.TFloriaFTMLComponent;
  TFloriaFTMLParser         = Floria.FTML.Parser.TFloriaFTMLParser;
  TFloriaFTMLItem           = Floria.FTML.Types.TFloriaFTMLItem;
  TFloriaFTMLItemClass      = Floria.FTML.Types.TFloriaFTMLItemClass;
  TFloriaFTMLContainer      = Floria.FTML.Types.TFloriaFTMLContainer;
  TFloriaFTMLRectangle      = Floria.FTML.Types.TFloriaFTMLRectangle;
  TFloriaFTMLPanel          = Floria.FTML.Types.TFloriaFTMLPanel;
  TFloriaFTMLText           = Floria.FTML.Types.TFloriaFTMLText;
  TFloriaFTMLButton         = Floria.FTML.Types.TFloriaFTMLButton;
  TFloriaFTMLTextInput      = Floria.FTML.Types.TFloriaFTMLTextInput;
  TFloriaFTMLColumn         = Floria.FTML.Types.TFloriaFTMLColumn;
  TFloriaFTMLRow            = Floria.FTML.Types.TFloriaFTMLRow;
  IFloriaFTMLBindingManager = Floria.FTML.Types.IFloriaFTMLBindingManager;
  IFloriaFTMLEngineContext  = Floria.FTML.Types.IFloriaFTMLEngineContext;
  TFloriaFTMLBinding        = Floria.FTML.Binding.TFloriaFTMLBinding;
  TFloriaFTMLBindingManager = Floria.FTML.Binding.TFloriaFTMLBindingManager;
  TFloriaFTMLEngine         = Floria.FTML.Engine.TFloriaFTMLEngine;

  { Forward Declarations }
  TFtFTMLHost = class;
  TFtFTMLWindow = class;
  TFtFTMLForm = class;

  { Notified for every widget instantiated from markup. Host applications use
    this to attach native behaviour (e.g. a terminal view on a DrawingArea). }
  TFtFTMLWidgetCreatedEvent = procedure(Sender: TObject;
    AItem: TFloriaFTMLItem; AWidget: TFtWidget) of object;

  { Menu item bindings (menus are not widgets, so they are tracked apart). }
  PFtFTMLMenuItemBinding = ^TFtFTMLMenuItemBinding;
  TFtFTMLMenuItemBinding = record
    Item: TFloriaFTMLItem;
    MenuItem: TFtMenuItem;
    LastEnabled: Boolean;
    LastChecked: Boolean;
    LastText: string;
    LastShortcut: string;
  end;

  { Mapping item that binds an FTML item with its corresponding native TFtWidget }
  PFtFTMLItemBinding = ^TFtFTMLItemBinding;
  TFtFTMLItemBinding = record
    Item: TFloriaFTMLItem;
    Widget: TFtWidget;
    TypeName: string;
    LastText: string;
    LastRadius: Float64;
    LastX, LastY, LastW, LastH: Int32;
    LastVisible: Boolean;
    LastChecked: Boolean;
    LastValue: Float64;
    LastColor: string;
  end;

  { Signal/Event bridge helper object }
  TFtFTMLSignalBridge = class
  private
    [Weak] FHost: TFtFTMLHost;
    FItem: TFloriaFTMLItem;
  public
    constructor Create(AHost: TFtFTMLHost; AItem: TFloriaFTMLItem);
    procedure HandleButtonClick(Sender: TObject);
    procedure HandleButtonToggle(Sender: TObject; AToggled: Boolean);
    procedure HandleEntryChange(Sender: TObject; const AText: string);
    procedure HandleSwitchChange(Sender: TObject; AChecked: Boolean);
    procedure HandleCheckBoxChange(Sender: TObject; AChecked: Boolean);
    procedure HandleSliderChange(Sender: TObject; AValue: Float64);
    procedure HandleTextAreaChange(Sender: TObject; const AText: string);
    procedure HandleRadioChange(Sender: TObject; AChecked: Boolean);
    procedure HandleMenuItemClick(Sender: TObject);
    procedure HandleUrlSubmit(Sender: TObject; const Url: string);
    procedure HandleUrlSecurityClick(Sender: TObject; SecurityState: TFtUrlSecurityState);
    procedure HandleUrlBookmarkClick(Sender: TObject; Bookmarked: Boolean);
    procedure HandleComboBoxChange(Sender: TObject; SelectedIndex: Int32; const Text: string);
    procedure HandleSegmentSelect(Sender: TObject; SelectedIndex: Int32; const Text: string);
    procedure HandlePathNavigate(Sender: TObject; const Path: string);
    procedure HandlePathModeChange(Sender: TObject; Mode: TFtPathBarMode);
    procedure HandleWindowButtonClick(Sender: TObject);
    procedure HandleScrubberChange(Sender: TObject; NewValue: Float64);
    procedure HandleRulerCreateGuide(Sender: TObject; WorldPos: Float64);
    procedure HandleTreeSelect(Sender: TObject; Node: TFtTreeNode);
    procedure HandleTableSelect(Sender: TObject; RowIndex: Int32);
    procedure HandleTableActivate(Sender: TObject; RowIndex: Int32);
    procedure HandleIconSelect(Sender: TObject; ItemIndex: Int32);
    procedure HandleIconActivate(Sender: TObject; ItemIndex: Int32);
    procedure HandleTabChange(Sender: TObject; NewIndex, OldIndex: Int32);
    procedure HandleSplitterPositionChange(Sender: TObject; Position: Float64);
    property Item: TFloriaFTMLItem read FItem;
  end;

  { TFtFTMLHost — Container widget hosting an FTML component hierarchy }
  TFtFTMLHost = class(TFtContainer)
  private
    FEngine: TFloriaFTMLEngine;
    FRootItem: TFloriaFTMLItem;
    FRootWidget: TFtWidget;
    FBindings: array of TFtFTMLItemBinding;
    FBindingCount: Int32;
    FMenuItems: array of TFtFTMLMenuItemBinding;
    FMenuItemCount: Int32;
    FBridges: TList<TFtFTMLSignalBridge>;
    FIsSyncing: Boolean;
    FLastError: string;
    FOnWidgetCreated: TFtFTMLWidgetCreatedEvent;
    [Weak] FAncestorWindow: TFtCustomWindow;
    FHasTickBase: Boolean;
    FHookedAncestorInset: Boolean;
    FLastTickMs: UInt64;

    procedure AddMenuItemBinding(AItem: TFloriaFTMLItem; AMenuItem: TFtMenuItem);
    function  CreateMenuItemFromFTML(APopup: TFtContextMenu; AItem: TFloriaFTMLItem): TFtMenuItem;
    procedure DoWidgetCreated(AItem: TFloriaFTMLItem; AWidget: TFtWidget);

    procedure ClearBindings();
    procedure RegisterBinding(AItem: TFloriaFTMLItem; AWidget: TFtWidget);
    function  FindWidgetByItem(AItem: TFloriaFTMLItem): TFtWidget;
    procedure HandleEngineItemInserted(AParentItem, AChildItem: TFloriaFTMLItem);
    procedure HandleEngineItemRemoving(AParentItem, AChildItem: TFloriaFTMLItem);
    procedure HandleEngineRequestRelayout(AItem: TFloriaFTMLItem);
    procedure HandleEngineTickUpdated(Sender: TObject);
    function  HandleRuntimeTick(ANowMs: UInt64; out ANextDelayMs: Int32): Boolean;
    function  ClassifyItemType(AItem: TFloriaFTMLItem): Int32;
    function  BuildWidgetTree(AItem: TFloriaFTMLItem; AParentWidget: TFtWidget): TFtWidget;
    procedure AttachSignals(AItem: TFloriaFTMLItem; AWidget: TFtWidget);
    function  GetHasErrors(): Boolean;

    procedure HookAncestorWindow();
    procedure UnhookAncestorWindow();
    procedure HandleAncestorControlsInsetChanged(Sender: TObject; const AInset: TFtWindowControlsInset);
    function  JSBeginWindowMove(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
    function  JSBeginWindowResize(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
    function  JSSetExtendedClientArea(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
    function  JSIsExtendedClientArea(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
    function  ResolveFTMLResource(const ASpecifier, AReferrer: string;
      out ASource, AResolvedName: string): Boolean;
    function  ResolveFTMLDirectory(const ASpecifier, AReferrer: string;
      AFilePaths: TStringList; out AResolvedDir: string): Boolean;
    function  FinishLoad(): TFloriaFTMLItem;
  public
    constructor Create(AParent: TFtWidget; AX, AY, AW, AH: Int32); reintroduce;
    destructor Destroy(); override;

    function  LoadString(const ASource: string; const ASourceName: string = ''): TFloriaFTMLItem;
    function  LoadFile(const AFileName: string): TFloriaFTMLItem;
    function  Evaluate(const AScript: string): TFloriaJSValue;
    function  FindItem(const AId: string): TFloriaFTMLItem;
    function  FindWidget(const AId: string): TFtWidget;
    function  FindMenuItem(const AId: string): TFtMenuItem;
    procedure RegisterFunction(const AName: string; AProc: TFloriaJSNativeProc);
    procedure BindPublishedEvents(ATarget: TObject);

    procedure SyncProperties();
    procedure Tick(ADeltaMs: Float64);
    procedure EmitItemSignal(AItem: TFloriaFTMLItem; const ASignalName: string);
    procedure NotifyControlsInsetChanged(const AInset: TFtWindowControlsInset);

    property Engine: TFloriaFTMLEngine read FEngine;
    property RootItem: TFloriaFTMLItem read FRootItem;
    property RootWidget: TFtWidget read FRootWidget;
    property LastError: string read FLastError;
    property HasErrors: Boolean read GetHasErrors;
    property OnWidgetCreated: TFtFTMLWidgetCreatedEvent
      read FOnWidgetCreated write FOnWidgetCreated;
  end;

  { TFtFTMLWindow — Window class hosting an FTML component tree }
  TFtFTMLWindow = class(TFtWindow)
  private
    FHost: TFtFTMLHost;
    function  GetEngine(): TFloriaFTMLEngine;
    function  GetRootItem(): TFloriaFTMLItem;
    procedure SyncHostBounds(ANewWidth, ANewHeight: Int32);
  protected
    procedure DoControlsInsetChanged(const AInset: TFtWindowControlsInset); override;
    procedure DoResize(ANewWidth, ANewHeight: Int32); override;
  public
    constructor Create(W, H: Int32; const ATitle: string = ''); reintroduce;
    destructor Destroy(); override;

    procedure Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True); override;
    procedure SetBounds(AX, AY, AW, AH: Int32); override;
    function  LoadString(const ASource: string; const ASourceName: string = ''): TFloriaFTMLItem;
    function  LoadFile(const AFileName: string): TFloriaFTMLItem;
    function  Evaluate(const AScript: string): TFloriaJSValue;
    function  FindItem(const AId: string): TFloriaFTMLItem;
    function  FindWidget(const AId: string): TFtWidget;
    function  FindMenuItem(const AId: string): TFtMenuItem;
    procedure RegisterFunction(const AName: string; AProc: TFloriaJSNativeProc);
    procedure BindPublishedEvents(ATarget: TObject);
    procedure SyncProperties();

    property Host: TFtFTMLHost read FHost;
    property Engine: TFloriaFTMLEngine read GetEngine;
    property RootItem: TFloriaFTMLItem read GetRootItem;
  end;

  { TFtFTMLForm — FTML design-bound window, the .lfm counterpart.

    The layout is fetched from the embedded resource registry first (see
    tools/ftml-embed and Floria.Toolkit.FTML.Res), so no markup file has to be
    shipped with the executable. During UI development, setting the
    FTML_DESIGN_DIR environment variable or placing <design>.ftml next to
    the executable overrides the embedded copy. }
  TFtFTMLForm = class(TFtFTMLWindow)
  private
    FDesignName: string;
    FDesignFileName: string;
    FExternalDesign: Boolean;
  protected
    function  GetDefaultDesignName(): string; virtual;
    function  FindDesignFile(const AName: string): string;
    function  ResolveDesign(out ASource, AFileName: string): Boolean; virtual;
    procedure BindFTMLWidgets(); virtual;
    procedure BindPublishedEvents(); virtual;
  public
    constructor Create(AWidth, AHeight: Int32; const ATitle: string = '';
      const ADesignName: string = ''); reintroduce;
    procedure AfterConstruction(); override;
    procedure LoadDesign(); virtual;
    function  LoadComponentRes(const AResName: string): Boolean;

    property DesignName: string read FDesignName;
    property DesignFileName: string read FDesignFileName;
    property ExternalDesign: Boolean read FExternalDesign;
  end;

  { Resource loading functions mirroring the Lazarus/Delphi ReadComponentRes model }
  function ReadComponentRes(const AResName: string; AForm: TFtFTMLForm): Boolean; overload;
  function ReadComponentRes(const AResName: string; out ASource: string): Boolean; overload;
  function InitComponentRes(const AResName: string; AForm: TFtFTMLForm): Boolean;

implementation

function FindAncestorWindow(AWidget: TFtWidget): TFtCustomWindow; forward;

{ TFtFTMLSignalBridge }

constructor TFtFTMLSignalBridge.Create(AHost: TFtFTMLHost; AItem: TFloriaFTMLItem);
begin
  inherited Create();
  FHost := AHost;
  FItem := AItem;
end;

procedure TFtFTMLSignalBridge.HandleButtonClick(Sender: TObject);
begin
  if FHost <> nil then
    FHost.EmitItemSignal(FItem, 'clicked');
end;

procedure TFtFTMLSignalBridge.HandleButtonToggle(Sender: TObject; AToggled: Boolean);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('toggled', JSMakeBoolean(AToggled));
    FItem.SetPropertyFromBehavior('checked', JSMakeBoolean(AToggled));
    FHost.EmitItemSignal(FItem, 'toggled');
  end;
end;

procedure TFtFTMLSignalBridge.HandleEntryChange(Sender: TObject; const AText: string);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('text', JSMakeString(AText));
    FHost.EmitItemSignal(FItem, 'textChanged');
  end;
end;

procedure TFtFTMLSignalBridge.HandleSwitchChange(Sender: TObject; AChecked: Boolean);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('checked', JSMakeBoolean(AChecked));
    FHost.EmitItemSignal(FItem, 'change');
  end;
end;

procedure TFtFTMLSignalBridge.HandleCheckBoxChange(Sender: TObject; AChecked: Boolean);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('checked', JSMakeBoolean(AChecked));
    FHost.EmitItemSignal(FItem, 'change');
  end;
end;

procedure TFtFTMLSignalBridge.HandleSliderChange(Sender: TObject; AValue: Float64);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('value', JSMakeNumber(AValue));
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandleTextAreaChange(Sender: TObject; const AText: string);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('text', JSMakeString(AText));
    FHost.EmitItemSignal(FItem, 'textChanged');
  end;
end;

procedure TFtFTMLSignalBridge.HandleRadioChange(Sender: TObject; AChecked: Boolean);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('checked', JSMakeBoolean(AChecked));
    FHost.EmitItemSignal(FItem, 'change');
  end;
end;

procedure TFtFTMLSignalBridge.HandleMenuItemClick(Sender: TObject);
begin
  if FHost <> nil then
    FHost.EmitItemSignal(FItem, 'clicked');
end;

procedure TFtFTMLSignalBridge.HandleUrlSubmit(Sender: TObject; const Url: string);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('url', JSMakeString(Url));
    FItem.SetProperty('text', JSMakeString(Url));
    FHost.EmitItemSignal(FItem, 'submitted');
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandleUrlSecurityClick(Sender: TObject; SecurityState: TFtUrlSecurityState);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FHost.EmitItemSignal(FItem, 'securityClicked');
  end;
end;

procedure TFtFTMLSignalBridge.HandleUrlBookmarkClick(Sender: TObject; Bookmarked: Boolean);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('bookmarked', JSMakeBoolean(Bookmarked));
    FHost.EmitItemSignal(FItem, 'bookmarkClicked');
  end;
end;

procedure TFtFTMLSignalBridge.HandleComboBoxChange(Sender: TObject; SelectedIndex: Int32; const Text: string);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('selectedIndex', JSMakeNumber(SelectedIndex));
    FItem.SetProperty('text', JSMakeString(Text));
    FHost.EmitItemSignal(FItem, 'change');
    FHost.EmitItemSignal(FItem, 'changed');
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandleSegmentSelect(Sender: TObject; SelectedIndex: Int32; const Text: string);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('selectedIndex', JSMakeNumber(SelectedIndex));
    FItem.SetProperty('selectedText', JSMakeString(Text));
    FHost.EmitItemSignal(FItem, 'select');
    FHost.EmitItemSignal(FItem, 'selected');
    FHost.EmitItemSignal(FItem, 'change');
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandlePathNavigate(Sender: TObject; const Path: string);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('path', JSMakeString(Path));
    FHost.EmitItemSignal(FItem, 'navigate');
    FHost.EmitItemSignal(FItem, 'navigated');
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandlePathModeChange(Sender: TObject; Mode: TFtPathBarMode);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('mode', JSMakeNumber(Ord(Mode)));
    FHost.EmitItemSignal(FItem, 'modeChanged');
  end;
end;

procedure TFtFTMLSignalBridge.HandleWindowButtonClick(Sender: TObject);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FHost.EmitItemSignal(FItem, 'click');
    FHost.EmitItemSignal(FItem, 'clicked');
  end;
end;

procedure TFtFTMLSignalBridge.HandleScrubberChange(Sender: TObject; NewValue: Float64);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('value', JSMakeNumber(NewValue));
    FHost.EmitItemSignal(FItem, 'change');
    FHost.EmitItemSignal(FItem, 'changed');
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandleRulerCreateGuide(Sender: TObject; WorldPos: Float64);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('guidePosition', JSMakeNumber(WorldPos));
    FHost.EmitItemSignal(FItem, 'createGuide');
  end;
end;

procedure TFtFTMLSignalBridge.HandleTreeSelect(Sender: TObject; Node: TFtTreeNode);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    if Node <> nil then
      FItem.SetProperty('selectedText', JSMakeString(Node.Text))
    else
      FItem.SetProperty('selectedText', JSMakeString(''));
    FHost.EmitItemSignal(FItem, 'select');
    FHost.EmitItemSignal(FItem, 'selected');
  end;
end;

procedure TFtFTMLSignalBridge.HandleTableSelect(Sender: TObject; RowIndex: Int32);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('selectedRow', JSMakeNumber(RowIndex));
    FHost.EmitItemSignal(FItem, 'select');
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLSignalBridge.HandleTableActivate(Sender: TObject; RowIndex: Int32);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('selectedRow', JSMakeNumber(RowIndex));
    FHost.EmitItemSignal(FItem, 'activate');
  end;
end;

procedure TFtFTMLSignalBridge.HandleIconSelect(Sender: TObject; ItemIndex: Int32);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('selectedIndex', JSMakeNumber(ItemIndex));
    FHost.EmitItemSignal(FItem, 'select');
  end;
end;

procedure TFtFTMLSignalBridge.HandleIconActivate(Sender: TObject; ItemIndex: Int32);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetProperty('selectedIndex', JSMakeNumber(ItemIndex));
    FHost.EmitItemSignal(FItem, 'activate');
  end;
end;

procedure TFtFTMLSignalBridge.HandleTabChange(Sender: TObject; NewIndex, OldIndex: Int32);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('activeTab', JSMakeNumber(NewIndex));
    FItem.SetPropertyFromBehavior('currentIndex', JSMakeNumber(NewIndex));
    FHost.EmitItemSignal(FItem, 'tabChange');
  end;
end;

procedure TFtFTMLSignalBridge.HandleSplitterPositionChange(Sender: TObject; Position: Float64);
begin
  if (FHost <> nil) and (FItem <> nil) and not FHost.FIsSyncing then
  begin
    FItem.SetPropertyFromBehavior('splitterPos', JSMakeNumber(Position));
    FHost.EmitItemSignal(FItem, 'positionChange');
  end;
end;

{ TFtFTMLHost }

constructor TFtFTMLHost.Create(AParent: TFtWidget; AX, AY, AW, AH: Int32);
begin
  inherited Create(AParent);
  SetBounds(AX, AY, AW, AH);
  DrawFrame := False;
  ScrollBarMode := ftsbmNone;
  SetPadding(0.0, 0.0);
  FEngine := TFloriaFTMLEngine.Create();
  FRootItem := nil;
  FRootWidget := nil;
  FBindingCount := 0;
  SetLength(FBindings, 0);
  FMenuItemCount := 0;
  SetLength(FMenuItems, 0);
  FBridges := TList<TFtFTMLSignalBridge>.Create();
  FIsSyncing := False;
  FLastError := '';
  FAncestorWindow := nil;
  if FEngine.JSContext <> nil then
  begin
    FEngine.JSContext.RegisterMethod('beginWindowMove', @JSBeginWindowMove);
    FEngine.JSContext.RegisterMethod('beginWindowResize', @JSBeginWindowResize);
    FEngine.JSContext.RegisterMethod('setExtendedClientArea', @JSSetExtendedClientArea);
    FEngine.JSContext.RegisterMethod('isExtendedClientArea', @JSIsExtendedClientArea);
  end;
  FEngine.SetModuleLoader(@ResolveFTMLResource);
  FEngine.SetDirectoryLister(@ResolveFTMLDirectory);
  FEngine.OnItemInserted := @HandleEngineItemInserted;
  FEngine.OnItemRemoving := @HandleEngineItemRemoving;
  FEngine.OnRequestRelayout := @HandleEngineRequestRelayout;
  FEngine.OnTickUpdated := @HandleEngineTickUpdated;
  FHasTickBase := False;
  FHookedAncestorInset := False;
  FLastTickMs := 0;
  TFtApp.RegisterRuntimeTick(@HandleRuntimeTick);
  HookAncestorWindow();
end;

destructor TFtFTMLHost.Destroy();
begin
  TFtApp.UnregisterRuntimeTick(@HandleRuntimeTick);
  UnhookAncestorWindow();
  if FEngine <> nil then
  begin
    FEngine.OnItemInserted := nil;
    FEngine.OnItemRemoving := nil;
    FEngine.OnRequestRelayout := nil;
    FEngine.OnTickUpdated := nil;
  end;
  ClearBindings();
  FBridges := nil;
  FEngine := nil;
  inherited Destroy();
end;

procedure TFtFTMLHost.AddMenuItemBinding(AItem: TFloriaFTMLItem; AMenuItem: TFtMenuItem);
begin
  if (AItem = nil) or (AMenuItem = nil) then Exit;
  if FMenuItemCount >= Length(FMenuItems) then
  begin
    if Length(FMenuItems) = 0 then
      SetLength(FMenuItems, 8)
    else
      SetLength(FMenuItems, Length(FMenuItems) * 2);
  end;
  FMenuItems[FMenuItemCount].Item := AItem;
  FMenuItems[FMenuItemCount].MenuItem := AMenuItem;
  FMenuItems[FMenuItemCount].LastEnabled := AMenuItem.Enabled;
  FMenuItems[FMenuItemCount].LastChecked := AMenuItem.Checked;
  FMenuItems[FMenuItemCount].LastText := AMenuItem.Text;
  FMenuItems[FMenuItemCount].LastShortcut := AMenuItem.Shortcut;
  Inc(FMenuItemCount);
end;

function TFtFTMLHost.CreateMenuItemFromFTML(APopup: TFtContextMenu; AItem: TFloriaFTMLItem): TFtMenuItem;
var
  bridge: TFtFTMLSignalBridge;
begin
  if (APopup = nil) or (AItem = nil) then Exit(nil);
  if AItem.GetPropertyAsBoolean('checkable', False) then
    Result := APopup.AddCheckItem(
      AItem.GetPropertyAsString('text', ''),
      AItem.GetPropertyAsBoolean('checked', False))
  else
    Result := APopup.AddItem(
      AItem.GetPropertyAsString('text', ''));
  if AItem.HasProperty('shortcut') then
    Result.Shortcut := AItem.GetPropertyAsString('shortcut', '');
  if AItem.HasProperty('enabled') then
    Result.Enabled := AItem.GetPropertyAsBoolean('enabled', True);
  bridge := TFtFTMLSignalBridge.Create(Self, AItem);
  FBridges.Add(bridge);
  Result.OnClick := @bridge.HandleMenuItemClick;
  AddMenuItemBinding(AItem, Result);
end;

procedure TFtFTMLHost.DoWidgetCreated(AItem: TFloriaFTMLItem; AWidget: TFtWidget);
begin
  if Assigned(FOnWidgetCreated) and (AItem <> nil) and (AWidget <> nil) then
    FOnWidgetCreated(Self, AItem, AWidget);
end;

function TFtFTMLHost.FindMenuItem(const AId: string): TFtMenuItem;
var
  i: Int32;
begin
  for i := 0 to FMenuItemCount - 1 do
  begin
    if (FMenuItems[i].Item <> nil) and (FMenuItems[i].Item.Id = AId) then
      Exit(FMenuItems[i].MenuItem);
  end;
  Result := nil;
end;

procedure TFtFTMLHost.ClearBindings();
var
  i: Int32;
  w: TFtWidget;
begin
  if FBridges <> nil then
  begin
    FBridges.Clear();
  end;

  FBindingCount := 0;
  SetLength(FBindings, 0);
  FMenuItemCount := 0;
  SetLength(FMenuItems, 0);

  if (FRootWidget <> nil) and (FRootWidget <> Self) then
  begin
    FRootWidget.Free();
    FRootWidget := nil;
  end
  else if FRootWidget = Self then
  begin
    if Assigned(Children) then
    begin
      for i := Children.Count - 1 downto 0 do
      begin
        w := TFtWidget(Children[i]);
        if (w <> FVScrollBar) and (w <> FHScrollBar) then
          w.Free();
      end;
    end;
  end;
  FRootWidget := nil;
  FRootItem := nil;
end;

procedure TFtFTMLHost.RegisterBinding(AItem: TFloriaFTMLItem; AWidget: TFtWidget);
begin
  if AItem = nil then Exit;

  if FBindingCount >= Length(FBindings) then
  begin
    if Length(FBindings) = 0 then
      SetLength(FBindings, 16)
    else
      SetLength(FBindings, Length(FBindings) * 2);
  end;

  FBindings[FBindingCount].Item := AItem;
  FBindings[FBindingCount].Widget := AWidget;
  FBindings[FBindingCount].TypeName := AItem.TypeName;
  FBindings[FBindingCount].LastText := AItem.GetPropertyAsString('text', '');
  FBindings[FBindingCount].LastRadius := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
  if AWidget <> nil then
  begin
    FBindings[FBindingCount].LastX := AWidget.X;
    FBindings[FBindingCount].LastY := AWidget.Y;
    FBindings[FBindingCount].LastW := AWidget.Width;
    FBindings[FBindingCount].LastH := AWidget.Height;
  end
  else
  begin
    FBindings[FBindingCount].LastX := Round(AItem.X);
    FBindings[FBindingCount].LastY := Round(AItem.Y);
    FBindings[FBindingCount].LastW := Round(AItem.Width);
    FBindings[FBindingCount].LastH := Round(AItem.Height);
  end;
  FBindings[FBindingCount].LastVisible := AItem.Visible;
  FBindings[FBindingCount].LastChecked := AItem.GetPropertyAsBoolean('checked', False);
  if AWidget is TFtSegmentedControl then
    FBindings[FBindingCount].LastValue := AItem.GetPropertyAsNumber('selectedIndex', -1.0)
  else
    FBindings[FBindingCount].LastValue := AItem.GetPropertyAsNumber('value', 0.0);
  FBindings[FBindingCount].LastColor := AItem.GetPropertyAsString('color', '');

  Inc(FBindingCount);
end;

procedure TFtFTMLHost.AttachSignals(AItem: TFloriaFTMLItem; AWidget: TFtWidget);
var
  bridge: TFtFTMLSignalBridge;
begin
  if (AItem = nil) or (AWidget = nil) then Exit;

  bridge := TFtFTMLSignalBridge.Create(Self, AItem);
  FBridges.Add(bridge);

  if AWidget is TFtButton then
  begin
    TFtButton(AWidget).OnClick := @bridge.HandleButtonClick;
    if (AWidget is TFtToggleButton) or TFtButton(AWidget).IsToggle then
      TFtButton(AWidget).OnToggle := @bridge.HandleButtonToggle;
  end
  else if AWidget is TFtTextInput then
  begin
    TFtTextInput(AWidget).OnChange := @bridge.HandleEntryChange;
  end
  else if AWidget is TFtSwitch then
  begin
    TFtSwitch(AWidget).OnChange := @bridge.HandleSwitchChange;
  end
  else if AWidget is TFtCheckBox then
  begin
    TFtCheckBox(AWidget).OnChange := @bridge.HandleCheckBoxChange;
  end
  else if AWidget is TFtSlider then
  begin
    TFtSlider(AWidget).OnChange := @bridge.HandleSliderChange;
  end
  else if AWidget is TFtUrlBar then
  begin
    TFtUrlBar(AWidget).OnSubmit := @bridge.HandleUrlSubmit;
    TFtUrlBar(AWidget).OnSecurityClick := @bridge.HandleUrlSecurityClick;
    TFtUrlBar(AWidget).OnBookmarkClick := @bridge.HandleUrlBookmarkClick;
  end
  else if AWidget is TFtTextArea then
  begin
    TFtTextArea(AWidget).OnChange := @bridge.HandleTextAreaChange;
  end
  else if AWidget is TFtRadioButton then
  begin
    TFtRadioButton(AWidget).OnChange := @bridge.HandleRadioChange;
  end
  else if AWidget is TFtComboBox then
  begin
    TFtComboBox(AWidget).OnChange := @bridge.HandleComboBoxChange;
  end
  else if AWidget is TFtSegmentedControl then
  begin
    TFtSegmentedControl(AWidget).OnSelect := @bridge.HandleSegmentSelect;
  end
  else if AWidget is TFtPathBar then
  begin
    TFtPathBar(AWidget).OnNavigate := @bridge.HandlePathNavigate;
    TFtPathBar(AWidget).OnModeChange := @bridge.HandlePathModeChange;
  end
  else if AWidget is TFtWindowButton then
  begin
    TFtWindowButton(AWidget).OnClick := @bridge.HandleWindowButtonClick;
  end
  else if AWidget is TFtScrubber then
  begin
    TFtScrubber(AWidget).OnChange := @bridge.HandleScrubberChange;
  end
  else if AWidget is TFtRuler then
  begin
    TFtRuler(AWidget).OnCreateGuide := @bridge.HandleRulerCreateGuide;
  end
  else if AWidget is TFtTreeView then
  begin
    TFtTreeView(AWidget).OnSelect := @bridge.HandleTreeSelect;
  end
  else if AWidget is TFtTable then
  begin
    TFtTable(AWidget).OnSelect := @bridge.HandleTableSelect;
    TFtTable(AWidget).OnActivate := @bridge.HandleTableActivate;
  end
  else if AWidget is TFtIconView then
  begin
    TFtIconView(AWidget).OnSelect := @bridge.HandleIconSelect;
    TFtIconView(AWidget).OnActivate := @bridge.HandleIconActivate;
  end
  else if AWidget is TFtNotebook then
  begin
    TFtNotebook(AWidget).OnTabChange := @bridge.HandleTabChange;
  end
  else if AWidget is TFtSplitter then
  begin
    TFtSplitter(AWidget).OnPositionChange := @bridge.HandleSplitterPositionChange;
  end;
end;

function ParseHexColor(const AColor: string; out R, G, B: Float64): Boolean;
var
  s: string;
  v, v2, v3: Int32;
begin
  Result := False;
  s := Trim(AColor);
  if (Length(s) > 0) and (s[0] = Ord('#')) then
    Delete(s, 0, 1);
  if Length(s) = 6 then
  begin
    v := StrToIntDef('$' + Copy(s, 0, 2), -1);
    v2 := StrToIntDef('$' + Copy(s, 2, 2), -1);
    v3 := StrToIntDef('$' + Copy(s, 4, 2), -1);
    if (v < 0) or (v2 < 0) or (v3 < 0) then Exit;
    R := v / 255.0;
    G := v2 / 255.0;
    B := v3 / 255.0;
    Result := True;
  end
  else if Length(s) = 3 then
  begin
    v := StrToIntDef('$' + Chr(s[0]) + Chr(s[0]), -1);
    v2 := StrToIntDef('$' + Chr(s[1]) + Chr(s[1]), -1);
    v3 := StrToIntDef('$' + Chr(s[2]) + Chr(s[2]), -1);
    if (v < 0) or (v2 < 0) or (v3 < 0) then Exit;
    R := v / 255.0;
    G := v2 / 255.0;
    B := v3 / 255.0;
    Result := True;
  end;
end;

procedure PopulateTreeNodes(AItem: TFloriaFTMLItem; AParentNode: TFtTreeNode; ATree: TFtTreeView);
var
  k: Int32;
  childItem: TFloriaFTMLItem;
  node: TFtTreeNode;
  nodeText, iconName: string;
begin
  for k := 0 to AItem.ChildCount() - 1 do
  begin
    childItem := AItem.GetChild(k);
    if (childItem.TypeName = 'TreeNode') or (childItem.TypeName = 'Node') or (childItem.TypeName = 'Item') then
    begin
      nodeText := childItem.GetPropertyAsString('text', 'Node');
      if AParentNode = nil then
        node := ATree.AddNode(nodeText)
      else
        node := AParentNode.AddChild(nodeText);
      if childItem.HasProperty('expanded') then
        node.Expanded := childItem.GetPropertyAsBoolean('expanded', True);
      if childItem.HasProperty('isHeader') then
        node.IsHeader := childItem.GetPropertyAsBoolean('isHeader', False);

      if childItem.HasProperty('icon') then
      begin
        iconName := childItem.GetPropertyAsString('icon', '');
        node.Icon := FtApp().GetIconBitmap(iconName, 16, 16, False);
        node.IconDark := FtApp().GetIconBitmap(iconName, 16, 16, True);
        if childItem.HasProperty('iconSelected') then
          node.IconSelected := FtApp().GetIconBitmap(childItem.GetPropertyAsString('iconSelected', ''), 16, 16, False)
        else if FtApp().HasIcon(iconName + '-white') then
          node.IconSelected := FtApp().GetIconBitmap(iconName + '-white', 16, 16, False);
      end
      else if childItem.HasProperty('iconSelected') then
        node.IconSelected := FtApp().GetIconBitmap(childItem.GetPropertyAsString('iconSelected', ''), 16, 16, False);

      PopulateTreeNodes(childItem, node, ATree);
    end;
  end;
end;

procedure ResolveLabelRect(AItem: TFloriaFTMLItem; AParentWidget: TFtWidget;
  ACurW, ACurH: Int32; var AX, AY, AW, AH: Int32);
begin
  if AW <= 0 then
  begin
    if AItem.HasProperty('anchors.right') and not AItem.HasProperty('anchors.left') then
    begin
      if ACurW > 0 then AW := ACurW else AW := Max(120, Min(400, AX));
      AX := Max(0, AX - AW);
    end
    else if AItem.HasProperty('anchors.horizontalCenter') or AItem.HasProperty('anchors.centerIn') then
    begin
      if (AParentWidget <> nil) and (AParentWidget.Width > 0) then
      begin
        AX := 0;
        AW := AParentWidget.Width;
      end
      else if ACurW > 0 then
      begin
        AW := ACurW;
        AX := Max(0, AX - (AW div 2));
      end
      else
        AW := 400;
    end
    else if (AParentWidget <> nil) and (AParentWidget.Width > AX + 16) then
      AW := AParentWidget.Width - AX - 16
    else if ACurW > 0 then
      AW := ACurW
    else
      AW := 400;
  end;

  if AH <= 0 then
  begin
    if ACurH > 0 then AH := ACurH else AH := 26;
  end;

  if (Round(AItem.Height) <= 0) and
     (AItem.HasProperty('anchors.verticalCenter') or AItem.HasProperty('anchors.centerIn')) then
    AY := AY - (AH div 2);
end;

function TFtFTMLHost.ClassifyItemType(AItem: TFloriaFTMLItem): Int32;
begin
  if (AItem = FRootItem) and ((AItem.TypeName = 'Rectangle') or (AItem.TypeName = 'Container') or (AItem.TypeName = 'Window')) then Exit(1);
  if (AItem = FRootItem) and (AItem.TypeName = 'Panel') then Exit(2);
  if AItem.TypeName = 'Container' then Exit(3);
  if AItem.TypeName = 'Panel' then Exit(4);
  if AItem.TypeName = 'Rectangle' then Exit(5);
  if (AItem.TypeName = 'Button') or (AItem.TypeName = 'ToggleButton') then Exit(6);
  if AItem.TypeName = 'Label' then Exit(7);
  if AItem.TypeName = 'TextInput' then Exit(8);
  if AItem.TypeName = 'UrlBar' then Exit(9);
  if AItem.TypeName = 'Switch' then Exit(10);
  if AItem.TypeName = 'CheckBox' then Exit(11);
  if AItem.TypeName = 'Slider' then Exit(12);
  if AItem.TypeName = 'ProgressBar' then Exit(13);
  if (AItem.TypeName = 'VBox') or (AItem.TypeName = 'Column') then Exit(14);
  if (AItem.TypeName = 'HBox') or (AItem.TypeName = 'Row') then Exit(15);
  if AItem.TypeName = 'Loader' then Exit(16);
  if AItem.TypeName = 'ListView' then Exit(17);
  if AItem.TypeName = 'FlexBox' then Exit(18);
  if AItem.TypeName = 'Grid' then Exit(19);
  if AItem.TypeName = 'DrawingArea' then Exit(20);
  if AItem.TypeName = 'TextArea' then Exit(21);
  if AItem.TypeName = 'RadioButton' then Exit(22);
  if AItem.TypeName = 'Image' then Exit(23);
  if AItem.TypeName = 'ScrollBar' then Exit(24);
  if AItem.TypeName = 'Splitter' then Exit(25);
  if AItem.TypeName = 'Spacer' then Exit(26);
  if AItem.TypeName = 'Separator' then Exit(27);
  if AItem.TypeName = 'Notebook' then Exit(28);
  if AItem.TypeName = 'MainMenu' then Exit(29);
  if AItem.TypeName = 'ComboBox' then Exit(30);
  if AItem.TypeName = 'SegmentedControl' then Exit(31);
  if AItem.TypeName = 'PathBar' then Exit(32);
  if AItem.TypeName = 'WindowButton' then Exit(33);
  if AItem.TypeName = 'Scrubber' then Exit(34);
  if AItem.TypeName = 'Ruler' then Exit(35);
  if AItem.TypeName = 'FloatingBar' then Exit(36);
  if AItem.TypeName = 'FormGrid' then Exit(37);
  if AItem.TypeName = 'TreeView' then Exit(38);
  if AItem.TypeName = 'Table' then Exit(39);
  if AItem.TypeName = 'IconView' then Exit(40);
  if AItem.TypeName = 'ContextMenu' then Exit(41);
  Result := 0;
end;

function TFtFTMLHost.BuildWidgetTree(AItem: TFloriaFTMLItem; AParentWidget: TFtWidget): TFtWidget;
var
  code: Int32;
  emptyVals: array of string;
  W: TFtWidget;
  ix, iy, iw, ih: Int32;
  iconW, iconH: Int32;
  rad, minVal, maxVal, curVal, frac, sp: Float64;
  cr, cg, cb: Float64;
  cap, txt, ph, colorStr, borderCol: string;
  dirStr, wrapStr, justStr, alignStr, sbModeStr: string;
  colTmpl, rowTmpl: string;
  padVal, colGap, rowGap, flexG, flexS, flexB: Float64;
  nCols, nRows, gridC, gridR, colS, rowS: Int32;
  i, j: Int32;
  childrenHandled: Boolean;
  tabItem, subItem: TFloriaFTMLItem;
  page: TFtTabPage;
  pageWidget, w1, w2: TFtWidget;
  mi: TFtMenuItem;
  popup: TFtContextMenu;
  tcol: TFtTableColumn;
  iconItem: TFtIconViewItem;
  win: TFtCustomWindow;
  bridge: TFtFTMLSignalBridge;
  fnt, hintStr, clsStr, titleStr: string;
  opa: Float64;
  itemsVal: TFloriaJSValue;
  itemsStr, kindStr, styleStr: string;
  arr: TFloriaJSArray;
  btnKind: TFtWindowButtonKind;
  btnStyle: TFtWindowButtonStyle;
  rulerOri: TFtOrientation;
  anchorMode: TFtAnchorMode;
  textAlign: TFtTextAlignment;
  rowIdx: Int32;
  zoomStr: string;
begin
  SetLength(emptyVals, 0);
  if AItem = nil then Exit(nil);

  ix := Round(AItem.X);
  iy := Round(AItem.Y);
  iw := Round(AItem.Width);
  ih := Round(AItem.Height);

  if (iw <= 0) and (AParentWidget = Self) then
    iw := Self.Width;
  if (ih <= 0) and (AParentWidget = Self) then
    ih := Self.Height;

  W := nil;
  childrenHandled := False;

  if (AItem.TypeName = 'Component') or (AItem.TypeName = 'Repeater') or
     (AItem.TypeName = 'ListModel') or (AItem.TypeName = 'ListElement') or
     (AItem.TypeName = 'Timer') or (AItem.TypeName = 'NumberAnimation') or
     (AItem.TypeName = 'ColorAnimation') or (AItem.TypeName = 'PauseAnimation') or
     (AItem.TypeName = 'SequentialAnimation') or (AItem.TypeName = 'ParallelAnimation') or
     (AItem.TypeName = 'Behavior') or (AItem.TypeName = 'PropertyChanges') or
     (AItem.TypeName = 'State') or (AItem.TypeName = 'Transition') or
     (AItem.TypeName = 'Connections') or (AItem.TypeName = 'Binding') then
  begin
    childrenHandled := True;
    Exit(nil);
  end;

  code := ClassifyItemType(AItem);
  if code = 1 then
  begin
    W := Self;
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      Self.CornerRadius := rad;

    colorStr := AItem.GetPropertyAsString('color');
    borderCol := AItem.GetPropertyAsString('borderColor');
    if (colorStr <> '') or (borderCol <> '') then
    begin
      if borderCol <> '' then
        Self.Style := 'background-color: ' + colorStr + '; border: 1px solid ' + borderCol + ';'
      else
        Self.Style := 'background-color: ' + colorStr + ';';
    end;

    win := FindAncestorWindow(Self);
    if win <> nil then
    begin
      titleStr := AItem.GetPropertyAsString('title', '');
      if titleStr <> '' then
        win.Title := titleStr;

      if AItem.HasProperty('extendedClientArea') then
      begin
        win.ExtendedClientArea := AItem.GetPropertyAsBoolean('extendedClientArea', False);
        AItem.SetProperty('controlsInsetLeft', JSMakeNumber(win.WindowControlsInset.Left));
        AItem.SetProperty('controlsInsetRight', JSMakeNumber(win.WindowControlsInset.Right));
        AItem.SetProperty('controlsInsetTop', JSMakeNumber(win.WindowControlsInset.Top));
        AItem.SetProperty('controlsInsetBottom', JSMakeNumber(win.WindowControlsInset.Bottom));
        AItem.SetProperty('extendedClientArea', JSMakeBoolean(win.ExtendedClientArea));
      end;
    end;
  end;
  if code = 2 then
  begin
    W := Self;
    Self.DrawFrame := True;
    padVal := AItem.GetPropertyAsNumber('padding', 8.0);
    Self.SetPadding(padVal, padVal);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 6.0);
    if rad > 0.0 then
      Self.CornerRadius := rad;

    colorStr := AItem.GetPropertyAsString('color');
    borderCol := AItem.GetPropertyAsString('borderColor');
    if (colorStr <> '') or (borderCol <> '') then
    begin
      if borderCol <> '' then
        Self.Style := 'background-color: ' + colorStr + '; border: 1px solid ' + borderCol + ';'
      else
        Self.Style := 'background-color: ' + colorStr + ';';
    end;

    win := FindAncestorWindow(Self);
    if win <> nil then
    begin
      titleStr := AItem.GetPropertyAsString('title', '');
      if titleStr <> '' then
        win.Title := titleStr;

      if AItem.HasProperty('extendedClientArea') then
      begin
        win.ExtendedClientArea := AItem.GetPropertyAsBoolean('extendedClientArea', False);
        AItem.SetProperty('controlsInsetLeft', JSMakeNumber(win.WindowControlsInset.Left));
        AItem.SetProperty('controlsInsetRight', JSMakeNumber(win.WindowControlsInset.Right));
        AItem.SetProperty('controlsInsetTop', JSMakeNumber(win.WindowControlsInset.Top));
        AItem.SetProperty('controlsInsetBottom', JSMakeNumber(win.WindowControlsInset.Bottom));
        AItem.SetProperty('extendedClientArea', JSMakeBoolean(win.ExtendedClientArea));
      end;
    end;
  end;
  if code = 3 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;

    W := TFtContainer.CreateBounds(AParentWidget, ix, iy, iw, ih);
    sbModeStr := LowerCase(AItem.GetPropertyAsString('scrollBarMode', ''));
    if (sbModeStr = 'vertical') or (sbModeStr = 'verticalonly') then
      TFtContainer(W).ScrollBarMode := ftsbmVerticalOnly
    else if (sbModeStr = 'horizontal') or (sbModeStr = 'horizontalonly') then
      TFtContainer(W).ScrollBarMode := ftsbmHorizontalOnly
    else if (sbModeStr = 'autoboth') or (sbModeStr = 'both') or (sbModeStr = 'auto') then
      TFtContainer(W).ScrollBarMode := ftsbmAutoBoth
    else if (sbModeStr = 'none') then
      TFtContainer(W).ScrollBarMode := ftsbmNone
    else if AItem.GetPropertyAsBoolean('scrollable', False) then
      TFtContainer(W).ScrollBarMode := ftsbmVerticalOnly
    else
      TFtContainer(W).ScrollBarMode := ftsbmNone;
    padVal := AItem.GetPropertyAsNumber('padding', 0.0);
    TFtContainer(W).SetPadding(padVal, padVal);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtContainer(W).CornerRadius := rad;

    styleStr := AItem.GetPropertyAsString('style', '');
    if styleStr <> '' then
      W.Style := styleStr
    else
    begin
      colorStr := AItem.GetPropertyAsString('color');
      borderCol := AItem.GetPropertyAsString('borderColor');
      if (colorStr <> '') or (borderCol <> '') then
      begin
        if borderCol <> '' then
          W.Style := 'background-color: ' + colorStr + '; border: 1px solid ' + borderCol + ';'
        else
          W.Style := 'background-color: ' + colorStr + ';';
      end;
    end;
    if AItem.HasProperty('drawFrame') then
      TFtContainer(W).DrawFrame := AItem.GetPropertyAsBoolean('drawFrame', False);
  end;
  if code = 4 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;

    W := TFtPanel.CreateBounds(AParentWidget, ix, iy, iw, ih);
    sbModeStr := LowerCase(AItem.GetPropertyAsString('scrollBarMode', ''));
    if (sbModeStr = 'vertical') or (sbModeStr = 'verticalonly') then
      TFtPanel(W).ScrollBarMode := ftsbmVerticalOnly
    else if (sbModeStr = 'horizontal') or (sbModeStr = 'horizontalonly') then
      TFtPanel(W).ScrollBarMode := ftsbmHorizontalOnly
    else if (sbModeStr = 'autoboth') or (sbModeStr = 'both') or (sbModeStr = 'auto') then
      TFtPanel(W).ScrollBarMode := ftsbmAutoBoth
    else if (sbModeStr = 'none') then
      TFtPanel(W).ScrollBarMode := ftsbmNone
    else if AItem.GetPropertyAsBoolean('scrollable', False) then
      TFtPanel(W).ScrollBarMode := ftsbmVerticalOnly
    else
      TFtPanel(W).ScrollBarMode := ftsbmNone;
    padVal := AItem.GetPropertyAsNumber('padding', 8.0);
    TFtPanel(W).SetPadding(padVal, padVal);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 6.0);
    if rad > 0.0 then
      TFtPanel(W).CornerRadius := rad;

    colorStr := AItem.GetPropertyAsString('color');
    borderCol := AItem.GetPropertyAsString('borderColor');
    if (colorStr <> '') or (borderCol <> '') then
    begin
      if borderCol <> '' then
        W.Style := 'background-color: ' + colorStr + '; border: 1px solid ' + borderCol + ';'
      else
        W.Style := 'background-color: ' + colorStr + ';';
    end;
  end;
  if code = 5 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;

    W := TFtContainer.CreateBounds(AParentWidget, ix, iy, iw, ih);
    TFtContainer(W).ScrollBarMode := ftsbmNone;
    padVal := AItem.GetPropertyAsNumber('padding', 0.0);
    TFtContainer(W).SetPadding(padVal, padVal);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtContainer(W).CornerRadius := rad;

    styleStr := AItem.GetPropertyAsString('style', '');
    if styleStr <> '' then
      W.Style := styleStr
    else
    begin
      colorStr := AItem.GetPropertyAsString('color');
      borderCol := AItem.GetPropertyAsString('borderColor');
      if (colorStr <> '') or (borderCol <> '') then
      begin
        if borderCol <> '' then
          W.Style := 'background-color: ' + colorStr + '; border: 1px solid ' + borderCol + ';'
        else
          W.Style := 'background-color: ' + colorStr + ';';
      end;
    end;
    if AItem.HasProperty('drawFrame') then
      TFtContainer(W).DrawFrame := AItem.GetPropertyAsBoolean('drawFrame', False);
  end;
  if code = 6 then
  begin
    if iw <= 0 then iw := 120;
    if ih <= 0 then ih := 36;
    cap := AItem.GetPropertyAsString('text', '');
    if not AItem.HasProperty('text') and not AItem.HasProperty('icon') then
      cap := 'Button';
    if AItem.TypeName = 'ToggleButton' then
      W := TFtToggleButton.CreateBoundsWithCaption(AParentWidget, ix, iy, iw, ih, cap)
    else
      W := TFtButton.CreateBoundsWithCaption(AParentWidget, ix, iy, iw, ih, cap);
    if AItem.HasProperty('iconWidth') or AItem.HasProperty('iconHeight') or AItem.HasProperty('iconSize') then
    begin
      iconW := Round(AItem.GetPropertyAsNumber('iconWidth', AItem.GetPropertyAsNumber('iconSize', 0.0)));
      iconH := Round(AItem.GetPropertyAsNumber('iconHeight', AItem.GetPropertyAsNumber('iconSize', 0.0)));
      if (iconW > 0) and (iconH > 0) then
        TFtButton(W).SetIconSize(iconW, iconH);
    end;
    if AItem.HasProperty('icon') then
    begin
      kindStr := AItem.GetPropertyAsString('icon');
      if FtApp().HasIcon(kindStr) then
      begin
        TFtButton(W).SetIconSVG(FtApp().GetIconSvg(kindStr, FtApp().DarkMode));
        if not AItem.HasProperty('text') then
        begin
          TFtButton(W).IconPosition := ftbipOnly;
          TFtButton(W).Text := '';
        end;
      end;
    end;
    if AItem.HasProperty('isToggle') then
      TFtButton(W).IsToggle := AItem.GetPropertyAsBoolean('isToggle', False);
    if AItem.HasProperty('toggled') or AItem.HasProperty('checked') then
      TFtButton(W).Toggled := AItem.GetPropertyAsBoolean('toggled', AItem.GetPropertyAsBoolean('checked', False));
    if AItem.HasProperty('flat') then
      TFtButton(W).Flat := AItem.GetPropertyAsBoolean('flat', False);
    if AItem.HasProperty('drawFrame') and not AItem.GetPropertyAsBoolean('drawFrame', True) then
      TFtButton(W).Flat := True;
    AttachSignals(AItem, W);
  end;
  if code = 7 then
  begin
    txt := AItem.GetPropertyAsString('text', '');
    ResolveLabelRect(AItem, AParentWidget, 0, 0, ix, iy, iw, ih);

    W := TFtLabel.CreateBoundsWithText(AParentWidget, ix, iy, iw, ih, txt);
    if AItem.HasProperty('selectable') then
      TFtLabel(W).Selectable := AItem.GetPropertyAsBoolean('selectable', True);
    alignStr := LowerCase(AItem.GetPropertyAsString('alignment', ''));
    if (alignStr = 'right') or (alignStr = 'fttaright') or (alignStr = 'end') then
      TFtLabel(W).Alignment := fttaRight
    else if (alignStr = 'center') or (alignStr = 'fttacenter') then
      TFtLabel(W).Alignment := fttaCenter
    else if (alignStr = 'left') or (alignStr = 'fttaleft') or (alignStr = 'start') then
      TFtLabel(W).Alignment := fttaLeft
    else if (Round(AItem.Width) <= 0) and
            AItem.HasProperty('anchors.right') and not AItem.HasProperty('anchors.left') then
      TFtLabel(W).Alignment := fttaRight
    else if (Round(AItem.Width) <= 0) and
            (AItem.HasProperty('anchors.horizontalCenter') or AItem.HasProperty('anchors.centerIn')) then
      TFtLabel(W).Alignment := fttaCenter;
    colorStr := AItem.GetPropertyAsString('color', '');
    if colorStr <> '' then
    begin
      W.Style := 'color: ' + colorStr + ';';
      if ParseHexColor(colorStr, cr, cg, cb) then
        TFtLabel(W).SetColor(cr, cg, cb);
    end;
  end;
  if code = 8 then
  begin
    if iw <= 0 then
    begin
      if (AParentWidget <> nil) and (AParentWidget.Width > ix + 16) then
        iw := AParentWidget.Width - ix - 16
      else
        iw := 200;
    end;
    if ih <= 0 then
      ih := 36;

    txt := AItem.GetPropertyAsString('text', '');
    W := TFtTextInput.CreateBoundsWithText(AParentWidget, ix, iy, iw, ih, txt);
    ph := AItem.GetPropertyAsString('placeholder', '');
    if ph <> '' then
      TFtTextInput(W).Placeholder := ph;
    AttachSignals(AItem, W);
  end;
  if code = 9 then
  begin
    if iw <= 0 then
    begin
      if (AParentWidget <> nil) and (AParentWidget.Width > ix + 16) then
        iw := AParentWidget.Width - ix - 16
      else
        iw := 300;
    end;
    if ih <= 0 then
      ih := 36;

    txt := AItem.GetPropertyAsString('url', AItem.GetPropertyAsString('text', ''));
    W := TFtUrlBar.CreateBoundsWithUrl(AParentWidget, ix, iy, iw, ih, txt);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtUrlBar(W).CornerRadius := rad;
    TFtUrlBar(W).ShowSecurityChip := AItem.GetPropertyAsBoolean('showSecurityChip', True);
    TFtUrlBar(W).ShowBookmarkButton := AItem.GetPropertyAsBoolean('showBookmarkButton', True);
    TFtUrlBar(W).ShowSecurityBadgeText := AItem.GetPropertyAsBoolean('showSecurityBadgeText', False);
    curVal := AItem.GetPropertyAsNumber('securityState', -1.0);
    if curVal >= 0.0 then
      TFtUrlBar(W).SecurityState := TFtUrlSecurityState(Round(curVal));
    TFtUrlBar(W).Bookmarked := AItem.GetPropertyAsBoolean('bookmarked', False);
    AttachSignals(AItem, W);
  end;
  if code = 10 then
  begin
    if iw <= 0 then iw := 120;
    if ih <= 0 then ih := 32;
    W := TFtSwitch.CreateBoundsWithCaption(AParentWidget, ix, iy, iw, ih, AItem.GetPropertyAsString('text', ''));
    TFtSwitch(W).Checked := AItem.GetPropertyAsBoolean('checked', False);
    AttachSignals(AItem, W);
  end;
  if code = 11 then
  begin
    if iw <= 0 then iw := 160;
    if ih <= 0 then ih := 28;
    W := TFtCheckBox.CreateBoundsWithCaption(AParentWidget, ix, iy, iw, ih, AItem.GetPropertyAsString('text', ''));
    TFtCheckBox(W).Checked := AItem.GetPropertyAsBoolean('checked', False);
    AttachSignals(AItem, W);
  end;
  if code = 12 then
  begin
    if iw <= 0 then iw := 160;
    if ih <= 0 then ih := 24;
    W := TFtSlider.CreateBoundsWithOrientation(AParentWidget, ix, iy, iw, ih);
    minVal := AItem.GetPropertyAsNumber('min', 0.0);
    maxVal := AItem.GetPropertyAsNumber('max', 100.0);
    curVal := AItem.GetPropertyAsNumber('value', minVal);
    TFtSlider(W).Min := minVal;
    TFtSlider(W).Max := maxVal;
    TFtSlider(W).Value := curVal;
    AttachSignals(AItem, W);
  end;
  if code = 13 then
  begin
    if iw <= 0 then iw := 200;
    if ih <= 0 then ih := 20;
    W := TFtProgressBar.CreateBoundsWithOrientation(AParentWidget, ix, iy, iw, ih);
    if AItem.HasProperty('min') or AItem.HasProperty('max') then
    begin
      TFtProgressBar(W).Min := AItem.GetPropertyAsNumber('min', 0.0);
      TFtProgressBar(W).Max := AItem.GetPropertyAsNumber('max', 1.0);
    end;
    frac := AItem.GetPropertyAsNumber('value', 0.0);
    TFtProgressBar(W).Value := frac;
    if AItem.HasProperty('indeterminate') then
      TFtProgressBar(W).Indeterminate := AItem.GetPropertyAsBoolean('indeterminate', False);
    if AItem.HasProperty('animated') then
      TFtProgressBar(W).Animated := AItem.GetPropertyAsBoolean('animated', True);
    if AItem.HasProperty('showText') then
      TFtProgressBar(W).ShowText := AItem.GetPropertyAsBoolean('showText', False);
  end;
  if code = 14 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    W := TFtVBox.CreateBounds(AParentWidget, ix, iy, iw, ih);
    sp := AItem.GetPropertyAsNumber('gap', 0.0);
    if sp > 0.0 then
      TFtVBox(W).Gap := sp;
    if AItem.HasProperty('alignItems') then
    begin
      alignStr := LowerCase(AItem.GetPropertyAsString('alignItems', 'stretch'));
      if (alignStr = 'flex-start') or (alignStr = 'start') then
        TFtVBox(W).AlignItems := ftaiStart
      else if (alignStr = 'flex-end') or (alignStr = 'end') then
        TFtVBox(W).AlignItems := ftaiEnd
      else if alignStr = 'center' then
        TFtVBox(W).AlignItems := ftaiCenter
      else if alignStr = 'stretch' then
        TFtVBox(W).AlignItems := ftaiStretch;
    end;
  end;
  if code = 15 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if ih <= 0 then
      ih := 44;
    W := TFtHBox.CreateBounds(AParentWidget, ix, iy, iw, ih);
    sp := AItem.GetPropertyAsNumber('gap', 0.0);
    if sp > 0.0 then
      TFtHBox(W).Gap := sp;

    alignStr := LowerCase(AItem.GetPropertyAsString('alignItems', 'center'));
    if alignStr = 'center' then
      TFtHBox(W).AlignItems := ftaiCenter
    else if (alignStr = 'flex-start') or (alignStr = 'start') then
      TFtHBox(W).AlignItems := ftaiStart
    else if (alignStr = 'flex-end') or (alignStr = 'end') then
      TFtHBox(W).AlignItems := ftaiEnd
    else if alignStr = 'stretch' then
      TFtHBox(W).AlignItems := ftaiStretch;
  end;
  if code = 16 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    W := TFtContainer.CreateBounds(AParentWidget, ix, iy, iw, ih);
    TFtContainer(W).DrawFrame := False;
    TFtContainer(W).ScrollBarMode := ftsbmNone;
    TFtContainer(W).SetPadding(0.0, 0.0);
  end;
  if code = 17 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    dirStr := LowerCase(AItem.GetPropertyAsString('orientation', 'vertical'));
    sp := AItem.GetPropertyAsNumber('spacing', AItem.GetPropertyAsNumber('gap', 0.0));
    if dirStr = 'horizontal' then
    begin
      W := TFtHBox.CreateBounds(AParentWidget, ix, iy, iw, ih);
      if sp > 0.0 then TFtHBox(W).Gap := sp;
      TFtHBox(W).ScrollBarMode := ftsbmHorizontalOnly;
    end
    else
    begin
      W := TFtVBox.CreateBounds(AParentWidget, ix, iy, iw, ih);
      if sp > 0.0 then TFtVBox(W).Gap := sp;
      TFtVBox(W).ScrollBarMode := ftsbmVerticalOnly;
    end;
    TFtContainer(W).DrawFrame := False;
    TFtContainer(W).SetPadding(AItem.GetPropertyAsNumber('padding', 0.0), AItem.GetPropertyAsNumber('padding', 0.0));
  end;
  if code = 18 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    W := TFtFlexBox.CreateBoundsWithDirection(AParentWidget, ix, iy, iw, ih);

    // Direction
    dirStr := LowerCase(AItem.GetPropertyAsString('direction', 'row'));
    if dirStr = 'column' then
      TFtFlexBox(W).Direction := ftfdColumn
    else
      TFtFlexBox(W).Direction := ftfdRow;

    // Wrap
    wrapStr := LowerCase(AItem.GetPropertyAsString('wrap', 'nowrap'));
    if wrapStr = 'wrap' then
      TFtFlexBox(W).Wrap := ftfwWrap
    else if wrapStr = 'wrap-reverse' then
      TFtFlexBox(W).Wrap := ftfwWrapReverse
    else
      TFtFlexBox(W).Wrap := ftfwNoWrap;

    // JustifyContent
    justStr := LowerCase(AItem.GetPropertyAsString('justifyContent', 'flex-start'));
    if (justStr = 'flex-end') or (justStr = 'end') then
      TFtFlexBox(W).JustifyContent := ftjcEnd
    else if justStr = 'center' then
      TFtFlexBox(W).JustifyContent := ftjcCenter
    else if (justStr = 'space-between') or (justStr = 'spacebetween') then
      TFtFlexBox(W).JustifyContent := ftjcSpaceBetween
    else if (justStr = 'space-around') or (justStr = 'spacearound') then
      TFtFlexBox(W).JustifyContent := ftjcSpaceAround
    else if (justStr = 'space-evenly') or (justStr = 'spaceevenly') then
      TFtFlexBox(W).JustifyContent := ftjcSpaceEvenly
    else
      TFtFlexBox(W).JustifyContent := ftjcStart;

    // AlignItems
    alignStr := LowerCase(AItem.GetPropertyAsString('alignItems', 'stretch'));
    if (alignStr = 'flex-start') or (alignStr = 'start') then
      TFtFlexBox(W).AlignItems := ftaiStart
    else if (alignStr = 'flex-end') or (alignStr = 'end') then
      TFtFlexBox(W).AlignItems := ftaiEnd
    else if alignStr = 'center' then
      TFtFlexBox(W).AlignItems := ftaiCenter
    else
      TFtFlexBox(W).AlignItems := ftaiStretch;

    sp := AItem.GetPropertyAsNumber('gap', 0.0);
    if sp > 0.0 then
      TFtFlexBox(W).Gap := sp;

    padVal := AItem.GetPropertyAsNumber('padding', 0.0);
    if padVal > 0.0 then
      TFtFlexBox(W).SetPadding(padVal, padVal);
  end;
  if code = 19 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    W := TFtGrid.CreateBounds(AParentWidget, ix, iy, iw, ih);

    nCols := Round(AItem.GetPropertyAsNumber('columns', 2.0));
    nRows := Round(AItem.GetPropertyAsNumber('rows', 0.0));

    colTmpl := AItem.GetPropertyAsString('columnTemplate', '');
    if colTmpl <> '' then
      TFtGrid(W).SetColumnTemplate(colTmpl)
    else if nCols > 0 then
      TFtGrid(W).ColumnCount := nCols;

    rowTmpl := AItem.GetPropertyAsString('rowTemplate', '');
    if rowTmpl <> '' then
      TFtGrid(W).SetRowTemplate(rowTmpl)
    else if nRows > 0 then
      TFtGrid(W).RowCount := nRows;

    colGap := AItem.GetPropertyAsNumber('columnGap', -1.0);
    rowGap := AItem.GetPropertyAsNumber('rowGap', -1.0);
    sp := AItem.GetPropertyAsNumber('gap', 0.0);
    if colGap < 0.0 then colGap := sp;
    if rowGap < 0.0 then rowGap := sp;
    if (colGap > 0.0) or (rowGap > 0.0) then
      TFtGrid(W).SetGaps(colGap, rowGap);
  end;
  if code = 20 then
  begin
    if iw <= 0 then iw := 200;
    if ih <= 0 then ih := 120;
    W := TFtDrawingArea.CreateBounds(AParentWidget, ix, iy, iw, ih);
  end;
  if code = 21 then
  begin
    if iw <= 0 then iw := 240;
    if ih <= 0 then ih := 120;
    W := TFtTextArea.CreateBoundsWithText(AParentWidget, ix, iy, iw, ih,
      AItem.GetPropertyAsString('text', ''));
    ph := AItem.GetPropertyAsString('placeholder', '');
    if ph <> '' then
      TFtTextArea(W).Placeholder := ph;
    if AItem.GetPropertyAsBoolean('readOnly', False) then
      TFtTextArea(W).ReadOnly := True;
    AttachSignals(AItem, W);
  end;
  if code = 22 then
  begin
    if iw <= 0 then iw := 160;
    if ih <= 0 then ih := 28;
    W := TFtRadioButton.CreateBoundsWithGroup(AParentWidget, ix, iy, iw, ih,
      AItem.GetPropertyAsString('text', ''));
    TFtRadioButton(W).Checked := AItem.GetPropertyAsBoolean('checked', False);
    AttachSignals(AItem, W);
  end;
  if code = 23 then
  begin
    if iw <= 0 then iw := 64;
    if ih <= 0 then ih := 64;
    W := TFtImage.CreateBoundsWithFile(AParentWidget, ix, iy, iw, ih,
      AItem.GetPropertyAsString('src', AItem.GetPropertyAsString('file', '')));
    if AItem.HasProperty('icon') then
    begin
      kindStr := AItem.GetPropertyAsString('icon');
      if FtApp().HasIcon(kindStr) then
        TFtImage(W).LoadSVGFromString(FtApp().GetIconSvg(kindStr, FtApp().DarkMode));
    end;
    if AItem.HasProperty('autoPlay') then
      TFtImage(W).AutoPlay := AItem.GetPropertyAsBoolean('autoPlay', True);
  end;
  if code = 24 then
  begin
    if iw <= 0 then iw := 12;
    if ih <= 0 then ih := 160;
    if LowerCase(AItem.GetPropertyAsString('orientation', 'vertical')) = 'horizontal' then
      W := TFtScrollBar.CreateBoundsWithOrientation(AParentWidget, ix, iy, iw, ih, ftoHorizontal)
    else
      W := TFtScrollBar.CreateBoundsWithOrientation(AParentWidget, ix, iy, iw, ih, ftoVertical);
  end;
  if code = 25 then
  begin
    if iw <= 0 then iw := 6;
    if ih <= 0 then ih := 160;
    W := TFtSplitter.CreateBounds(AParentWidget, ix, iy, iw, ih);
    if LowerCase(AItem.GetPropertyAsString('orientation', 'vertical')) = 'horizontal' then
      TFtSplitter(W).Orientation := ftoHorizontal
    else
      TFtSplitter(W).Orientation := ftoVertical;
    AttachSignals(AItem, W);
  end;
  if code = 26 then
  begin
    W := TFtSpacer.Create(AParentWidget);
    W.SetBounds(ix, iy, iw, ih);
  end;
  if code = 27 then
  begin
    if ih <= 0 then ih := 1;
    W := TFtContainer.CreateBounds(AParentWidget, ix, iy, iw, ih);
    TFtContainer(W).ScrollBarMode := ftsbmNone;
    W.Style := 'background-color: ' + AItem.GetPropertyAsString('color', '#45475a') + ';';
  end;
  if code = 28 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    W := TFtNotebook.CreateBounds(AParentWidget, ix, iy, iw, ih);
    if AItem.HasProperty('tabHeight') then
      TFtNotebook(W).TabHeight := AItem.GetPropertyAsNumber('tabHeight', 32.0);
    if AItem.HasProperty('showTabBar') then
      TFtNotebook(W).ShowTabBar := AItem.GetPropertyAsBoolean('showTabBar', True);
    if AItem.HasProperty('autoHideSingleTab') then
      TFtNotebook(W).AutoHideSingleTab := AItem.GetPropertyAsBoolean('autoHideSingleTab', False);
    if AItem.HasProperty('maxTabWidth') then
      TFtNotebook(W).MaxTabWidth := AItem.GetPropertyAsNumber('maxTabWidth', 200.0);
    if AItem.HasProperty('minTabWidth') then
      TFtNotebook(W).MinTabWidth := AItem.GetPropertyAsNumber('minTabWidth', 70.0);
    childrenHandled := True;
    for i := 0 to AItem.ChildCount() - 1 do
    begin
      tabItem := AItem.GetChild(i);
      if tabItem.TypeName = 'TabPage' then
      begin
        titleStr := tabItem.GetPropertyAsString('title', '');
        if titleStr = '' then
          titleStr := tabItem.GetPropertyAsString('text', 'Tab');
        page := TFtNotebook(W).AddTab(titleStr,
          tabItem.GetPropertyAsBoolean('closeable', True));
        pageWidget := page;
        RegisterBinding(tabItem, pageWidget);
        DoWidgetCreated(tabItem, pageWidget);
        for j := 0 to tabItem.ChildCount() - 1 do
          BuildWidgetTree(tabItem.GetChild(j), pageWidget);
      end
      else
        BuildWidgetTree(tabItem, W);
    end;
    if AItem.HasProperty('activeTab') then
      TFtNotebook(W).ActiveIndex := Round(AItem.GetPropertyAsNumber('activeTab', 0.0))
    else if AItem.HasProperty('currentIndex') then
      TFtNotebook(W).ActiveIndex := Round(AItem.GetPropertyAsNumber('currentIndex', 0.0));
    AttachSignals(AItem, W);
  end;
  if code = 29 then
  begin
    win := FindAncestorWindow(AParentWidget);
    if win = nil then
      Exit(nil);
    W := TFtMainMenu.Create(win);
    win.MainMenu := W;
    if iw <= 0 then iw := win.Width;
    if ih <= 0 then ih := W.Height;
    W.SetBounds(ix, iy, iw, ih);
    childrenHandled := True;
    for i := 0 to AItem.ChildCount() - 1 do
    begin
      tabItem := AItem.GetChild(i);
      if tabItem.TypeName <> 'Menu' then Continue;
      titleStr := tabItem.GetPropertyAsString('title', '');
      if titleStr = '' then
        titleStr := tabItem.GetPropertyAsString('text', 'Menu');
      popup := TFtMainMenu(W).AddMenu(titleStr);
      for j := 0 to tabItem.ChildCount() - 1 do
      begin
        subItem := tabItem.GetChild(j);
        if subItem.TypeName = 'Separator' then
          TFtContextMenu(popup).AddSeparator()
        else if subItem.TypeName = 'MenuItem' then
          CreateMenuItemFromFTML(TFtContextMenu(popup), subItem);
      end;
    end;
  end;
  if code = 30 then
  begin
    if iw <= 0 then iw := 160;
    if ih <= 0 then ih := 32;
    W := TFtComboBox.CreateBounds(AParentWidget, ix, iy, iw, ih);
    ph := AItem.GetPropertyAsString('placeholder', '');
    if ph <> '' then
      TFtComboBox(W).Placeholder := ph;
    if AItem.GetPropertyAsBoolean('editable', False) then
      TFtComboBox(W).Editable := True;
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtComboBox(W).CornerRadius := rad;

    if AItem.HasProperty('items') then
    begin
      itemsVal := AItem.GetProperty('items');
      if itemsVal.IsString() then
      begin
        itemsStr := itemsVal.ToString();
        while itemsStr <> '' do
        begin
          j := Pos(',', itemsStr);
          if j > 0 then
          begin
            TFtComboBox(W).AddItem(Trim(Copy(itemsStr, 1, j - 1)));
            Delete(itemsStr, 1, j);
          end
          else
          begin
            TFtComboBox(W).AddItem(Trim(itemsStr));
            itemsStr := '';
          end;
        end;
      end
      else if itemsVal.IsArray() then
      begin
        arr := itemsVal.AsArray();
        for i := 0 to arr.Length() - 1 do
          TFtComboBox(W).AddItem(arr.GetElement(i).ToString());
      end;
    end;

    if AItem.ChildCount() > 0 then
    begin
      childrenHandled := True;
      for i := 0 to AItem.ChildCount() - 1 do
      begin
        subItem := AItem.GetChild(i);
        TFtComboBox(W).AddItem(subItem.GetPropertyAsString('text', subItem.GetPropertyAsString('value', '')));
      end;
    end;

    curVal := AItem.GetPropertyAsNumber('selectedIndex', -1.0);
    if curVal >= 0.0 then
      TFtComboBox(W).SelectedIndex := Round(curVal);
    txt := AItem.GetPropertyAsString('text', '');
    if txt <> '' then
      TFtComboBox(W).Text := txt;

    AttachSignals(AItem, W);
  end;
  if code = 31 then
  begin
    if iw <= 0 then iw := 200;
    if ih <= 0 then ih := 34;
    W := TFtSegmentedControl.CreateBounds(AParentWidget, ix, iy, iw, ih);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtSegmentedControl(W).CornerRadius := rad;

    itemsStr := AItem.GetPropertyAsString('items', '');
    if itemsStr <> '' then
    begin
      TFtSegmentedControl(W).ItemsText := itemsStr;
    end
    else if AItem.HasProperty('items') then
    begin
      itemsVal := AItem.GetProperty('items');
      if itemsVal.IsArray() then
      begin
        arr := itemsVal.AsArray();
        for i := 0 to arr.Length() - 1 do
          TFtSegmentedControl(W).AddSegment(arr.GetElement(i).ToString());
      end;
    end;

    if AItem.ChildCount() > 0 then
    begin
      childrenHandled := True;
      for i := 0 to AItem.ChildCount() - 1 do
      begin
        subItem := AItem.GetChild(i);
        TFtSegmentedControl(W).AddSegment(
          subItem.GetPropertyAsString('text', subItem.GetPropertyAsString('value', '')),
          subItem.GetPropertyAsString('icon', '')
        );
      end;
    end;

    curVal := AItem.GetPropertyAsNumber('selectedIndex', -1.0);
    if curVal >= 0.0 then
      TFtSegmentedControl(W).SelectedIndex := Round(curVal);

    AttachSignals(AItem, W);
  end;
  if code = 32 then
  begin
    if iw <= 0 then
    begin
      if (AParentWidget <> nil) and (AParentWidget.Width > ix + 16) then
        iw := AParentWidget.Width - ix - 16
      else
        iw := 300;
    end;
    if ih <= 0 then ih := 32;
    txt := AItem.GetPropertyAsString('path', AItem.GetPropertyAsString('text', ''));
    W := TFtPathBar.CreateBoundsWithPath(AParentWidget, ix, iy, iw, ih, txt);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtPathBar(W).CornerRadius := rad;
    if AItem.HasProperty('showEditButton') then
      TFtPathBar(W).ShowEditButton := AItem.GetPropertyAsBoolean('showEditButton', True);
    titleStr := AItem.GetPropertyAsString('rootDisplayName', '');
    if titleStr <> '' then
      TFtPathBar(W).RootDisplayName := titleStr;
    kindStr := LowerCase(AItem.GetPropertyAsString('mode', 'breadcrumbs'));
    if (kindStr = 'edit') or (kindStr = '1') then
      TFtPathBar(W).Mode := ftpbmEdit
    else
      TFtPathBar(W).Mode := ftpbmBreadcrumbs;
    AttachSignals(AItem, W);
  end;
  if code = 33 then
  begin
    if iw <= 0 then iw := 28;
    if ih <= 0 then ih := 28;
    kindStr := LowerCase(AItem.GetPropertyAsString('kind', 'close'));
    btnKind := ftwbClose;
    if (kindStr = 'minimize') or (kindStr = 'min') then btnKind := ftwbMinimize
    else if (kindStr = 'maximize') or (kindStr = 'max') then btnKind := ftwbMaximize
    else if kindStr = 'restore' then btnKind := ftwbRestore
    else if kindStr = 'shade' then btnKind := ftwbShade
    else if kindStr = 'pin' then btnKind := ftwbPin
    else if kindStr = 'menu' then btnKind := ftwbMenu
    else if kindStr = 'add' then btnKind := ftwbAdd;

    styleStr := LowerCase(AItem.GetPropertyAsString('buttonStyle', 'squircle'));
    btnStyle := ftwsSquircle;
    if styleStr = 'circle' then btnStyle := ftwsCircle
    else if (styleStr = 'square') or (styleStr = 'flat') then btnStyle := ftwsSquare;

    W := TFtWindowButton.CreateBoundsWithKind(AParentWidget, ix, iy, iw, ih, btnKind, btnStyle);
    if AItem.HasProperty('glyphArm') then
      TFtWindowButton(W).GlyphArm := AItem.GetPropertyAsNumber('glyphArm', 6.0);
    if AItem.HasProperty('transitionDuration') then
      TFtWindowButton(W).TransitionDuration := Round(AItem.GetPropertyAsNumber('transitionDuration', 150.0));
    AttachSignals(AItem, W);
  end;
  if code = 34 then
  begin
    if iw <= 0 then iw := 140;
    if ih <= 0 then ih := 28;
    txt := AItem.GetPropertyAsString('label', AItem.GetPropertyAsString('text', ''));
    W := TFtScrubber.CreateBounds(AParentWidget, ix, iy, iw, ih);
    TFtScrubber(W).LabelText := txt;
    minVal := AItem.GetPropertyAsNumber('min', 0.0);
    maxVal := AItem.GetPropertyAsNumber('max', 100.0);
    TFtScrubber(W).SetRange(minVal, maxVal);
    if AItem.HasProperty('decimals') then
      TFtScrubber(W).Decimals := Round(AItem.GetPropertyAsNumber('decimals', 0.0));
    if AItem.HasProperty('step') then
      TFtScrubber(W).Step := AItem.GetPropertyAsNumber('step', 1.0);
    curVal := AItem.GetPropertyAsNumber('value', minVal);
    TFtScrubber(W).Value := curVal;
    if AItem.HasProperty('prefix') then
      TFtScrubber(W).Prefix := AItem.GetPropertyAsString('prefix', '');
    if AItem.HasProperty('suffix') then
      TFtScrubber(W).Suffix := AItem.GetPropertyAsString('suffix', '');
    AttachSignals(AItem, W);
  end;
  if code = 35 then
  begin
    dirStr := LowerCase(AItem.GetPropertyAsString('orientation', 'horizontal'));
    if dirStr = 'vertical' then
    begin
      rulerOri := ftoVertical;
      if iw <= 0 then iw := 24;
      if ih <= 0 then ih := 200;
    end
    else
    begin
      rulerOri := ftoHorizontal;
      if iw <= 0 then iw := 200;
      if ih <= 0 then ih := 24;
    end;
    W := TFtRuler.CreateBoundsWithOrientation(AParentWidget, ix, iy, iw, ih, rulerOri);
    kindStr := LowerCase(AItem.GetPropertyAsString('unit', 'pixels'));
    if (kindStr = 'points') or (kindStr = 'pt') then
      TFtRuler(W).UnitKind := ftruPoints
    else if (kindStr = 'millimeters') or (kindStr = 'mm') then
      TFtRuler(W).UnitKind := ftruMillimeters
    else if (kindStr = 'centimeters') or (kindStr = 'cm') then
      TFtRuler(W).UnitKind := ftruCentimeters
    else if (kindStr = 'inches') or (kindStr = 'in') then
      TFtRuler(W).UnitKind := ftruInches
    else
      TFtRuler(W).UnitKind := ftruPixels;
    if AItem.HasProperty('thickness') then
      TFtRuler(W).Thickness := Round(AItem.GetPropertyAsNumber('thickness', 24.0));
    if AItem.HasProperty('showPointer') then
      TFtRuler(W).ShowPointer := AItem.GetPropertyAsBoolean('showPointer', True);
    if AItem.HasProperty('origin') or AItem.HasProperty('scale') then
      TFtRuler(W).SetOriginAndScale(
        AItem.GetPropertyAsNumber('origin', 0.0),
        AItem.GetPropertyAsNumber('scale', 1.0));
    if AItem.HasProperty('pointerPosition') then
      TFtRuler(W).PointerPos := AItem.GetPropertyAsNumber('pointerPosition', 0.0);
    AttachSignals(AItem, W);
  end;
  if code = 36 then
  begin
    if iw <= 0 then iw := 300;
    if ih <= 0 then ih := 44;
    kindStr := LowerCase(AItem.GetPropertyAsString('anchor', 'topcenter'));
    anchorMode := ftamTopCenter;
    if (kindStr = 'bottomcenter') or (kindStr = 'bottom') then anchorMode := ftamBottomCenter
    else if kindStr = 'topleft' then anchorMode := ftamTopLeft
    else if kindStr = 'topright' then anchorMode := ftamTopRight
    else if kindStr = 'bottomleft' then anchorMode := ftamBottomLeft
    else if kindStr = 'bottomright' then anchorMode := ftamBottomRight
    else if kindStr = 'center' then anchorMode := ftamCenter;

    W := TFtFloatingBar.CreateAnchored(AParentWidget, anchorMode, iw, ih);
    if AItem.HasProperty('autoAnchor') then
      TFtFloatingBar(W).AutoAnchor := AItem.GetPropertyAsBoolean('autoAnchor', True);
    if AItem.HasProperty('marginX') or AItem.HasProperty('marginY') then
      TFtFloatingBar(W).SetMargins(
        AItem.GetPropertyAsNumber('marginX', 0.0),
        AItem.GetPropertyAsNumber('marginY', 0.0));
    TFtFloatingBar(W).UpdateAnchor();
  end;
  if code = 37 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    if iw <= 0 then iw := 400;
    if ih <= 0 then ih := 250;
    W := TFtFormGrid.CreateBounds(AParentWidget, ix, iy, iw, ih);
    childrenHandled := True;
    for i := 0 to AItem.ChildCount() - 1 do
    begin
      subItem := AItem.GetChild(i);
      if subItem.TypeName = 'FormRow' then
      begin
        titleStr := subItem.GetPropertyAsString('label', subItem.GetPropertyAsString('text', ''));
        if subItem.ChildCount() >= 2 then
        begin
          w1 := BuildWidgetTree(subItem.GetChild(0), W);
          w2 := BuildWidgetTree(subItem.GetChild(1), W);
          TFtFormGrid(W).AddRowWidgets(w1, w2);
        end
        else if subItem.ChildCount() = 1 then
        begin
          w1 := BuildWidgetTree(subItem.GetChild(0), W);
          TFtFormGrid(W).AddRow(titleStr, w1);
        end
        else
          TFtFormGrid(W).AddRow(titleStr, nil);
      end
      else if subItem.TypeName = 'FormSection' then
      begin
        TFtFormGrid(W).AddSection(subItem.GetPropertyAsString('title', subItem.GetPropertyAsString('text', 'Section')));
      end
      else if subItem.TypeName = 'FormSpanned' then
      begin
        if subItem.ChildCount() > 0 then
        begin
          w1 := BuildWidgetTree(subItem.GetChild(0), W);
          TFtFormGrid(W).AddSpanned(w1);
        end;
      end
      else
      begin
        titleStr := subItem.GetPropertyAsString('label', '');
        w1 := BuildWidgetTree(subItem, W);
        if titleStr <> '' then
          TFtFormGrid(W).AddRow(titleStr, w1)
        else if subItem.GetPropertyAsBoolean('spanned', False) then
          TFtFormGrid(W).AddSpanned(w1);
      end;
    end;
  end;
  if code = 38 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    if iw <= 0 then iw := 200;
    if ih <= 0 then ih := 200;
    W := TFtTreeView.CreateBounds(AParentWidget, ix, iy, iw, ih);
    if AItem.HasProperty('itemHeight') then
      TFtTreeView(W).ItemHeight := AItem.GetPropertyAsNumber('itemHeight', 24.0);
    if AItem.HasProperty('indentWidth') then
      TFtTreeView(W).IndentWidth := AItem.GetPropertyAsNumber('indentWidth', 16.0);
    if AItem.HasProperty('drawFrame') then
      TFtTreeView(W).DrawFrame := AItem.GetPropertyAsBoolean('drawFrame', False);
    childrenHandled := True;
    PopulateTreeNodes(AItem, nil, TFtTreeView(W));
    AttachSignals(AItem, W);
  end;
  if code = 39 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    if iw <= 0 then iw := 300;
    if ih <= 0 then ih := 200;
    W := TFtTable.CreateBounds(AParentWidget, ix, iy, iw, ih);
    if AItem.HasProperty('headerHeight') then
      TFtTable(W).HeaderHeight := AItem.GetPropertyAsNumber('headerHeight', 28.0);
    if AItem.HasProperty('rowHeight') then
      TFtTable(W).RowHeight := AItem.GetPropertyAsNumber('rowHeight', 24.0);
    if AItem.HasProperty('showGridlines') then
      TFtTable(W).ShowGridlines := AItem.GetPropertyAsBoolean('showGridlines', True);
    if AItem.HasProperty('zebraStriping') then
      TFtTable(W).ZebraStriping := AItem.GetPropertyAsBoolean('zebraStriping', True);
    if AItem.HasProperty('multiSelect') then
      TFtTable(W).MultiSelect := AItem.GetPropertyAsBoolean('multiSelect', False);
    if AItem.HasProperty('drawFrame') then
      TFtTable(W).DrawFrame := AItem.GetPropertyAsBoolean('drawFrame', False);
    if AItem.HasProperty('allowColumnResize') then
      TFtTable(W).AllowColumnResize := AItem.GetPropertyAsBoolean('allowColumnResize', False);

    childrenHandled := True;
    for i := 0 to AItem.ChildCount() - 1 do
    begin
      subItem := AItem.GetChild(i);
      if subItem.TypeName = 'TableColumn' then
      begin
        titleStr := subItem.GetPropertyAsString('title', subItem.GetPropertyAsString('text', 'Column'));
        padVal := subItem.GetPropertyAsNumber('width', 100.0);
        alignStr := LowerCase(subItem.GetPropertyAsString('alignment', 'left'));
        textAlign := fttaLeft;
        if alignStr = 'center' then textAlign := fttaCenter
        else if (alignStr = 'right') or (alignStr = 'end') then textAlign := fttaRight;
        rowIdx := TFtTable(W).AddColumn(titleStr, padVal, textAlign);
        if subItem.HasProperty('sortOrder') then
        begin
          kindStr := LowerCase(subItem.GetPropertyAsString('sortOrder', 'none'));
          tcol := TFtTable(W).Columns[rowIdx];
          if (kindStr = 'asc') or (kindStr = 'ascending') or (kindStr = 'up') then
            tcol.SortOrder := ftsoAscending
          else if (kindStr = 'desc') or (kindStr = 'descending') or (kindStr = 'down') then
            tcol.SortOrder := ftsoDescending;
        end;
      end
      else if subItem.TypeName = 'TableRow' then
      begin
        rowIdx := TFtTable(W).AddRow(emptyVals);
        for j := 0 to subItem.ChildCount() - 1 do
        begin
          tabItem := subItem.GetChild(j);
          TFtTable(W).SetCell(rowIdx, j,
            tabItem.GetPropertyAsString('text', tabItem.GetPropertyAsString('value', '')));
        end;
        if (subItem.ChildCount() = 0) and (subItem.HasProperty('cells') or subItem.HasProperty('values')) then
        begin
          itemsVal := subItem.GetProperty('cells');
          if not itemsVal.IsArray() then
            itemsVal := subItem.GetProperty('values');
          if itemsVal.IsArray() then
          begin
            arr := itemsVal.AsArray();
            for j := 0 to arr.Length() - 1 do
              TFtTable(W).SetCell(rowIdx, j, arr.GetElement(j).ToString());
          end;
        end;
      end;
    end;

    curVal := AItem.GetPropertyAsNumber('selectedRow', -1.0);
    if curVal >= 0.0 then
      TFtTable(W).SelectedRow := Round(curVal);

    AttachSignals(AItem, W);
  end;
  if code = 40 then
  begin
    if (iw <= 0) and (AParentWidget <> nil) and (AParentWidget.Width > ix) then
      iw := AParentWidget.Width - ix;
    if (ih <= 0) and (AParentWidget <> nil) and (AParentWidget.Height > iy) then
      ih := AParentWidget.Height - iy;
    if iw <= 0 then iw := 300;
    if ih <= 0 then ih := 200;
    W := TFtIconView.CreateBounds(AParentWidget, ix, iy, iw, ih);
    if AItem.HasProperty('zoomLevel') then
    begin
      zoomStr := LowerCase(AItem.GetPropertyAsString('zoomLevel'));
      if zoomStr = 'small' then TFtIconView(W).ZoomLevel := ftizSmall
      else if zoomStr = 'normal' then TFtIconView(W).ZoomLevel := ftizNormal
      else if zoomStr = 'large' then TFtIconView(W).ZoomLevel := ftizLarge
      else if zoomStr = 'huge' then TFtIconView(W).ZoomLevel := ftizHuge;
    end;
    if AItem.HasProperty('iconSize') then
      TFtIconView(W).IconSize := Round(AItem.GetPropertyAsNumber('iconSize', 48.0));
    if AItem.HasProperty('itemWidth') then
      TFtIconView(W).ItemWidth := AItem.GetPropertyAsNumber('itemWidth', 96.0);
    if AItem.HasProperty('itemHeight') then
      TFtIconView(W).ItemHeight := AItem.GetPropertyAsNumber('itemHeight', 88.0);
    if AItem.HasProperty('spacingX') then
      TFtIconView(W).SpacingX := AItem.GetPropertyAsNumber('spacingX', 12.0);
    if AItem.HasProperty('spacingY') then
      TFtIconView(W).SpacingY := AItem.GetPropertyAsNumber('spacingY', 12.0);
    if AItem.HasProperty('multiSelect') then
      TFtIconView(W).MultiSelect := AItem.GetPropertyAsBoolean('multiSelect', False);
    if AItem.HasProperty('drawFrame') then
      TFtIconView(W).DrawFrame := AItem.GetPropertyAsBoolean('drawFrame', False);
    if AItem.HasProperty('scrollBarMode') then
    begin
      sbModeStr := LowerCase(AItem.GetPropertyAsString('scrollBarMode', ''));
      if (sbModeStr = 'vertical') or (sbModeStr = 'verticalonly') then
        TFtIconView(W).ScrollBarMode := ftsbmVerticalOnly
      else if (sbModeStr = 'horizontal') or (sbModeStr = 'horizontalonly') then
        TFtIconView(W).ScrollBarMode := ftsbmHorizontalOnly
      else if (sbModeStr = 'autoboth') or (sbModeStr = 'both') or (sbModeStr = 'auto') then
        TFtIconView(W).ScrollBarMode := ftsbmAutoBoth
      else if (sbModeStr = 'none') then
        TFtIconView(W).ScrollBarMode := ftsbmNone;
    end;

    childrenHandled := True;
    for i := 0 to AItem.ChildCount() - 1 do
    begin
      subItem := AItem.GetChild(i);
      if subItem.TypeName = 'IconItem' then
      begin
        titleStr := subItem.GetPropertyAsString('text', '');
        rowIdx := TFtIconView(W).AddItem(titleStr);
        if subItem.HasProperty('subtext') then
        begin
          iconItem := TFtIconView(W).Items[rowIdx];
          iconItem.SubText := subItem.GetPropertyAsString('subtext');
        end;
      end;
    end;

    curVal := AItem.GetPropertyAsNumber('selectedIndex', -1.0);
    if curVal >= 0.0 then
      TFtIconView(W).SelectedIndex := Round(curVal);

    AttachSignals(AItem, W);
  end;
  if code = 41 then
  begin
    W := TFtContextMenu.Create(AParentWidget);
    rad := AItem.GetPropertyAsNumber('cornerRadius', 0.0);
    if rad > 0.0 then
      TFtContextMenu(W).CornerRadius := rad;
    if (AParentWidget <> nil) and (AParentWidget <> Self) and (AParentWidget.ContextMenu = nil) then
      AParentWidget.ContextMenu := W;
    childrenHandled := True;
    for i := 0 to AItem.ChildCount() - 1 do
    begin
      subItem := AItem.GetChild(i);
      if subItem.TypeName = 'Separator' then
        TFtContextMenu(W).AddSeparator()
      else if subItem.TypeName = 'SubMenu' then
      begin
        titleStr := subItem.GetPropertyAsString('title', subItem.GetPropertyAsString('text', 'SubMenu'));
        popup := TFtContextMenu.Create(W);
        for j := 0 to subItem.ChildCount() - 1 do
        begin
          tabItem := subItem.GetChild(j);
          if tabItem.TypeName = 'Separator' then
            popup.AddSeparator()
          else if tabItem.TypeName = 'MenuItem' then
            CreateMenuItemFromFTML(popup, tabItem);
        end;
        TFtContextMenu(W).AddSubMenu(titleStr, popup);
      end
      else if subItem.TypeName = 'MenuItem' then
        CreateMenuItemFromFTML(TFtContextMenu(W), subItem);
    end;
  end;
  if code = 0 then
  begin
    { Generic fallback container }
    W := TFtContainer.CreateBounds(AParentWidget, ix, iy, iw, ih);
    TFtContainer(W).ScrollBarMode := ftsbmNone;
    TFtContainer(W).SetPadding(0.0, 0.0);
  end;

  { Generic, type-independent presentation properties }
  if W <> nil then
  begin
    fnt := AItem.GetPropertyAsString('font', '');
    if fnt <> '' then
      W.FontDesc := fnt;
    opa := AItem.GetPropertyAsNumber('opacity', 1.0);
    if (opa >= 0.0) and (opa < 1.0) then
      W.Opacity := opa;
    if AItem.HasProperty('enabled') then
      W.Enabled := AItem.GetPropertyAsBoolean('enabled', True);
    hintStr := AItem.GetPropertyAsString('hint', '');
    if hintStr <> '' then
      W.Hint := hintStr;
    clsStr := AItem.GetPropertyAsString('styleClass', '');
    if clsStr <> '' then
      W.StyleClass := clsStr;
    if AItem.Id <> '' then
      W.StyleId := AItem.Id;
    styleStr := AItem.GetPropertyAsString('style', '');
    if styleStr <> '' then
      W.Style := styleStr;
    if AItem.HasProperty('drawFrame') then
    begin
      if W is TFtContainer then
        TFtContainer(W).DrawFrame := AItem.GetPropertyAsBoolean('drawFrame', False)
      else if W is TFtButton then
        TFtButton(W).Flat := not AItem.GetPropertyAsBoolean('drawFrame', True);
    end;
    if AItem.HasProperty('flat') and (W is TFtButton) then
      TFtButton(W).Flat := AItem.GetPropertyAsBoolean('flat', False);
  end;

  // Apply child layout constraints on native widget
  if (W <> nil) and (W <> Self) then
  begin
    flexG := AItem.GetPropertyAsNumber('flexGrow', 0.0);
    if flexG > 0.0 then
      W.FlexGrow := flexG;

    flexS := AItem.GetPropertyAsNumber('flexShrink', 1.0);
    if flexS <> 1.0 then
      W.FlexShrink := flexS;

    flexB := AItem.GetPropertyAsNumber('flexBasis', 0.0);
    if flexB > 0.0 then
      W.FlexBasis := flexB;

    alignStr := LowerCase(AItem.GetPropertyAsString('alignSelf', 'auto'));
    if (alignStr = 'flex-start') or (alignStr = 'start') then
      W.AlignSelf := ftasStart
    else if (alignStr = 'flex-end') or (alignStr = 'end') then
      W.AlignSelf := ftasEnd
    else if alignStr = 'center' then
      W.AlignSelf := ftasCenter
    else if alignStr = 'stretch' then
      W.AlignSelf := ftasStretch
    else
      W.AlignSelf := ftasAuto;

    if (AParentWidget is TFtGrid) or AItem.HasProperty('gridColumn') or AItem.HasProperty('gridRow') or
       AItem.HasProperty('colSpan') or AItem.HasProperty('rowSpan') then
    begin
      gridC := Round(AItem.GetPropertyAsNumber('gridColumn', 0.0));
      gridR := Round(AItem.GetPropertyAsNumber('gridRow', 0.0));
      colS := Round(AItem.GetPropertyAsNumber('colSpan', 1.0));
      rowS := Round(AItem.GetPropertyAsNumber('rowSpan', 1.0));
      if gridC < 0 then gridC := 0;
      if gridR < 0 then gridR := 0;
      if colS < 1 then colS := 1;
      if rowS < 1 then rowS := 1;
      W.SetGridCell(gridC, gridR, colS, rowS);

      if AParentWidget is TFtGrid then
        TFtGrid(AParentWidget).AddWidget(W, gridC, gridR, colS, rowS);
    end;

    // Conflict detection: position anchors inside layout container
    if AItem.HasAnchors() and ((AParentWidget is TFtFlexBox) or (AParentWidget is TFtGrid)) then
      WriteLn('[FTML Notice] Position anchors ignored on item "', AItem.Id, '" inside layout container "', AParentWidget.GetElementType(), '"');
  end;

  if (W <> nil) and (W <> Self) then
  begin
    W.Visible := AItem.Visible;
    W.Enabled := AItem.GetPropertyAsBoolean('enabled', True);
  end;

  RegisterBinding(AItem, W);
  DoWidgetCreated(AItem, W);

  { Recursively instantiate child items with layout batched on container W }
  if not childrenHandled then
  begin
    if W <> nil then
    begin
      W.BeginLayoutUpdate();
      try
        for i := 0 to AItem.ChildCount() - 1 do
          BuildWidgetTree(AItem.GetChild(i), W);
      finally
        W.EndLayoutUpdate();
      end;
    end
    else
    begin
      for i := 0 to AItem.ChildCount() - 1 do
        BuildWidgetTree(AItem.GetChild(i), W);
    end;
  end;

  Result := W;
end;

function FindAncestorWindow(AWidget: TFtWidget): TFtCustomWindow;
var
  w: TFtWidget;
begin
  w := AWidget;
  while (w <> nil) and not (w is TFtCustomWindow) do
    w := w.Parent;
  if w is TFtCustomWindow then
    Result := TFtCustomWindow(w)
  else
    Result := nil;
end;

function JoinRelResourcePath(const AReferrer, ASpecifier: string): string;
var
  refNorm, baseDir, specNorm: string;
  slashPos: Int32;
begin
  specNorm := ReplaceAll(Trim(ASpecifier), '\', '/');
  if (Length(specNorm) > 0) and (specNorm[0] = Ord('/')) then
    Exit(specNorm);
  refNorm := NormalizeFTMLResourcePath(AReferrer);
  slashPos := FtLastDelimiter('/', refNorm);
  if slashPos >= 0 then
    baseDir := Copy(refNorm, 0, slashPos + 1)
  else
    baseDir := '';
  Result := NormalizeFTMLResourcePath(baseDir + specNorm);
end;

function FindBinaryFTMLByPath(const APath: string; out ASource, AResolvedPath: string): Boolean;
var
  manifestText, normTarget, lineStr, fPath, rName, fNorm: string;
  lines: TList<string>;
  i, eqPos: Int32;
begin
  Result := False;
  ASource := '';
  AResolvedPath := '';
  if (APath = '') or (not ReadComponentRes('__FTML_MANIFEST', manifestText)) then
    Exit;

  normTarget := NormalizeFTMLResourcePath(APath);
  lines := SplitLines(manifestText);
  for i := 0 to lines.Count - 1 do
  begin
    lineStr := Trim(lines[i]);
    eqPos := Pos('=', lineStr);
    if eqPos < 0 then Continue;
    fPath := Copy(lineStr, 0, eqPos);
    rName := Copy(lineStr, eqPos + 1, Length(lineStr) - eqPos - 1);
    fNorm := NormalizeFTMLResourcePath(fPath);
    if (fNorm = normTarget) or (UpperCase(rName) = UpperCase(APath)) then
    begin
      if ReadComponentRes(rName, ASource) then
      begin
        AResolvedPath := fNorm;
        Exit(True);
      end;
    end;
  end;
end;

function ListBinaryFTMLDir(const ADirPath: string; APaths: TStringList): Boolean;
var
  manifestText, normDir, prefix, lineStr, fPath, fNorm, rest: string;
  lines: TList<string>;
  i, eqPos: Int32;
begin
  Result := False;
  if APaths = nil then Exit;
  if not ReadComponentRes('__FTML_MANIFEST', manifestText) then Exit;

  normDir := NormalizeFTMLResourcePath(ADirPath);
  while (Length(normDir) > 0) and (normDir[Length(normDir) - 1] = Ord('/')) do
    Delete(normDir, Length(normDir) - 1, 1);
  if normDir <> '' then prefix := normDir + '/' else prefix := '';

  lines := SplitLines(manifestText);
  for i := 0 to lines.Count - 1 do
  begin
    lineStr := Trim(lines[i]);
    eqPos := Pos('=', lineStr);
    if eqPos < 0 then Continue;
    fPath := Copy(lineStr, 0, eqPos);
    fNorm := NormalizeFTMLResourcePath(fPath);
    if (LowerCase(ExtractFileExt(fNorm)) = '.ftml') and
       ((prefix = '') or (Copy(fNorm, 0, Length(prefix)) = prefix)) then
    begin
      if prefix <> '' then
        rest := Copy(fNorm, Length(prefix), Length(fNorm) - Length(prefix))
      else
        rest := fNorm;
      if (rest <> '') and (Pos('/', rest) < 0) then
      begin
        APaths.Add(fNorm);
        Result := True;
      end;
    end;
  end;
end;

function TFtFTMLHost.ResolveFTMLResource(const ASpecifier, AReferrer: string;
  out ASource, AResolvedName: string): Boolean;
var
  relPath, designDir, diskCand: string;
  dirs: array[0..2] of string;
  i: Int32;
begin
  Result := False;
  ASource := '';
  AResolvedName := '';
  if ASpecifier = '' then Exit;

  relPath := JoinRelResourcePath(AReferrer, ASpecifier);

  { 1. Disk override relative to active file referrer or FTML_DESIGN_DIR }
  if (AReferrer <> '') and FileExists(AReferrer) then
  begin
    diskCand := ExpandFileName(ExtractFilePath(AReferrer) + ASpecifier);
    if FileExists(diskCand) then
    begin
      ASource := FtReadTextFile(diskCand);
      AResolvedName := diskCand;
      Exit(True);
    end;
  end;

  designDir := GetEnvironmentVariable('FTML_DESIGN_DIR');
  dirs[0] := designDir;
  dirs[1] := ExtractFilePath(ParamStr(0));
  dirs[2] := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'design';
  for i := Low(dirs) to High(dirs) do
  begin
    if dirs[i] = '' then Continue;
    diskCand := ExpandFileName(IncludeTrailingPathDelimiter(dirs[i]) + relPath);
    if FileExists(diskCand) then
    begin
      ASource := FtReadTextFile(diskCand);
      AResolvedName := diskCand;
      Exit(True);
    end;
  end;

  { 2. Embedded registry / RT_RCDATA resources }
  if EmbeddedFTMLSourceByPath(relPath, ASource, AResolvedName) then
    Exit(True);
  if FindBinaryFTMLByPath(relPath, ASource, AResolvedName) then
    Exit(True);
  if ReadComponentRes(relPath, ASource) then
  begin
    AResolvedName := relPath;
    Exit(True);
  end;
end;

function TFtFTMLHost.ResolveFTMLDirectory(const ASpecifier, AReferrer: string;
  AFilePaths: TStringList; out AResolvedDir: string): Boolean;
var
  relDir, designDir, diskDir: string;
  entries: TList<TDirEntry>;
  de: TDirEntry;
  dirs: array[0..2] of string;
  i, j: Int32;
begin
  Result := False;
  AResolvedDir := '';
  if (ASpecifier = '') or (AFilePaths = nil) then Exit;
  AFilePaths.Clear();

  relDir := JoinRelResourcePath(AReferrer, ASpecifier);

  if (AReferrer <> '') and FileExists(AReferrer) then
  begin
    diskDir := ExpandFileName(ExtractFilePath(AReferrer) + ASpecifier);
    if DirectoryExists(diskDir) then
    begin
      AResolvedDir := IncludeTrailingPathDelimiter(diskDir);
      entries := ListDirectory(AResolvedDir);
      for j := 0 to entries.Count - 1 do
      begin
        de := entries[j];
        if (de.Kind = fkFile) and (LowerCase(ExtractFileExt(de.Name)) = '.ftml') then
          AFilePaths.Add(AResolvedDir + de.Name);
      end;
      Exit(True);
    end;
  end;

  designDir := GetEnvironmentVariable('FTML_DESIGN_DIR');
  dirs[0] := designDir;
  dirs[1] := ExtractFilePath(ParamStr(0));
  dirs[2] := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'design';
  for i := Low(dirs) to High(dirs) do
  begin
    if dirs[i] = '' then Continue;
    diskDir := ExpandFileName(IncludeTrailingPathDelimiter(dirs[i]) + relDir);
    if DirectoryExists(diskDir) then
    begin
      AResolvedDir := IncludeTrailingPathDelimiter(diskDir);
      entries := ListDirectory(AResolvedDir);
      for j := 0 to entries.Count - 1 do
      begin
        de := entries[j];
        if (de.Kind = fkFile) and (LowerCase(ExtractFileExt(de.Name)) = '.ftml') then
          AFilePaths.Add(AResolvedDir + de.Name);
      end;
      Exit(True);
    end;
  end;

  if ListEmbeddedFTMLDir(relDir, AFilePaths) then
  begin
    AResolvedDir := relDir;
    Exit(True);
  end;
  if ListBinaryFTMLDir(relDir, AFilePaths) then
  begin
    AResolvedDir := relDir;
    Exit(True);
  end;
end;

function TFtFTMLHost.FinishLoad(): TFloriaFTMLItem;
var
  win: TFtCustomWindow;
begin
  if FRootItem = nil then
  begin
    FLastError := FEngine.LastError;
    Exit(nil);
  end;

  HookAncestorWindow();
  win := FindAncestorWindow(Self);
  if win <> nil then
  begin
    if FRootItem.HasProperty('extendedClientArea') then
    begin
      if FRootItem.GetPropertyAsBoolean('extendedClientArea', False) then
        win.ExtendedClientArea := True;
    end
    else
      FRootItem.SetProperty('extendedClientArea', JSMakeBoolean(win.ExtendedClientArea));

    if not FRootItem.HasProperty('controlsInsetLeft') then
      FRootItem.SetProperty('controlsInsetLeft', JSMakeNumber(win.WindowControlsInset.Left));
    if not FRootItem.HasProperty('controlsInsetRight') then
      FRootItem.SetProperty('controlsInsetRight', JSMakeNumber(win.WindowControlsInset.Right));
    if not FRootItem.HasProperty('controlsInsetTop') then
      FRootItem.SetProperty('controlsInsetTop', JSMakeNumber(win.WindowControlsInset.Top));
    if not FRootItem.HasProperty('controlsInsetBottom') then
      FRootItem.SetProperty('controlsInsetBottom', JSMakeNumber(win.WindowControlsInset.Bottom));
  end
  else
  begin
    if not FRootItem.HasProperty('extendedClientArea') then
      FRootItem.SetProperty('extendedClientArea', JSMakeBoolean(False));
    if not FRootItem.HasProperty('controlsInsetLeft') then
      FRootItem.SetProperty('controlsInsetLeft', JSMakeNumber(0));
    if not FRootItem.HasProperty('controlsInsetRight') then
      FRootItem.SetProperty('controlsInsetRight', JSMakeNumber(0));
    if not FRootItem.HasProperty('controlsInsetTop') then
      FRootItem.SetProperty('controlsInsetTop', JSMakeNumber(0));
    if not FRootItem.HasProperty('controlsInsetBottom') then
      FRootItem.SetProperty('controlsInsetBottom', JSMakeNumber(0));
  end;

  if (Width > 0) and (Height > 0) then
  begin
    FRootItem.Width := Width;
    FRootItem.Height := Height;
  end;

  BeginLayoutUpdate();
  try
    FRootWidget := BuildWidgetTree(FRootItem, Self);
    SyncProperties();
  finally
    EndLayoutUpdate();
  end;
  Result := FRootItem;
end;

function TFtFTMLHost.LoadString(const ASource: string; const ASourceName: string): TFloriaFTMLItem;
begin
  ClearBindings();
  FRootItem := FEngine.LoadString(ASource, ASourceName);
  Result := FinishLoad();
end;

function TFtFTMLHost.LoadFile(const AFileName: string): TFloriaFTMLItem;
begin
  ClearBindings();
  FRootItem := FEngine.LoadFile(AFileName);
  Result := FinishLoad();
end;

function TFtFTMLHost.Evaluate(const AScript: string): TFloriaJSValue;
begin
  Result := FEngine.Evaluate(AScript);
  SyncProperties();
end;

function TFtFTMLHost.FindItem(const AId: string): TFloriaFTMLItem;
begin
  Result := FEngine.FindItemById(AId);
end;

function TFtFTMLHost.FindWidgetByItem(AItem: TFloriaFTMLItem): TFtWidget;
var
  i: Int32;
begin
  if AItem = nil then Exit(nil);
  if AItem = FRootItem then
  begin
    if FRootWidget <> nil then Exit(FRootWidget) else Exit(Self);
  end;
  for i := 0 to FBindingCount - 1 do
  begin
    if FBindings[i].Item = AItem then
      Exit(FBindings[i].Widget);
  end;
  Result := nil;
end;

procedure CollectFTMLSubtreeItems(ANode: TFloriaFTMLItem; AList: TList<Pointer>);
var
  i: Int32;
begin
  if (ANode = nil) or (AList = nil) then Exit;
  AList.Add(ANode);
  for i := 0 to ANode.ChildCount() - 1 do
    CollectFTMLSubtreeItems(ANode.GetChild(i), AList);
end;

procedure TFtFTMLHost.HandleEngineItemInserted(AParentItem, AChildItem: TFloriaFTMLItem);
var
  parentW, newW, nextW: TFtWidget;
  idx, k, pos, curPos: Int32;
begin
  if (FRootWidget = nil) or (AChildItem = nil) then Exit;
  parentW := FindWidgetByItem(AParentItem);
  if parentW = nil then Exit;

  newW := BuildWidgetTree(AChildItem, parentW);
  if (newW <> nil) and (newW.Parent = parentW) and (parentW.Children <> nil) and (AParentItem <> nil) then
  begin
    idx := AParentItem.IndexOfChild(AChildItem);
    if idx >= 0 then
    begin
      for k := idx + 1 to AParentItem.ChildCount() - 1 do
      begin
        nextW := FindWidgetByItem(AParentItem.GetChild(k));
        if (nextW <> nil) and (nextW.Parent = parentW) then
        begin
          pos := parentW.Children.IndexOf(nextW);
          curPos := parentW.Children.IndexOf(newW);
          if (pos >= 0) and (curPos > pos) then
          begin
            parentW.Children.Delete(curPos);
            parentW.Children.Insert(pos, newW);
          end;
          Break;
        end;
      end;
    end;
  end;

  parentW.UpdateLayout();
  SyncProperties();
  parentW.Invalidate();
end;

procedure TFtFTMLHost.HandleEngineItemRemoving(AParentItem, AChildItem: TFloriaFTMLItem);
var
  subItems: TList<Pointer>;
  targetW, parentW: TFtWidget;
  i, k, idx: Int32;
  bridge: TFtFTMLSignalBridge;
begin
  if (FRootWidget = nil) or (AChildItem = nil) then Exit;

  targetW := FindWidgetByItem(AChildItem);
  if targetW <> nil then
    parentW := targetW.Parent
  else
    parentW := FindWidgetByItem(AParentItem);

  subItems := TList<Pointer>.Create();
  try
    CollectFTMLSubtreeItems(AChildItem, subItems);

    for i := FBindingCount - 1 downto 0 do
    begin
      if subItems.IndexOf(FBindings[i].Item) >= 0 then
      begin
        for k := i to FBindingCount - 2 do
          FBindings[k] := FBindings[k + 1];
        Dec(FBindingCount);
      end;
    end;

    for i := FMenuItemCount - 1 downto 0 do
    begin
      if subItems.IndexOf(FMenuItems[i].Item) >= 0 then
      begin
        for k := i to FMenuItemCount - 2 do
          FMenuItems[k] := FMenuItems[k + 1];
        Dec(FMenuItemCount);
      end;
    end;

    if FBridges <> nil then
    begin
      for i := FBridges.Count - 1 downto 0 do
      begin
        bridge := TFtFTMLSignalBridge(FBridges[i]);
        if subItems.IndexOf(bridge.Item) >= 0 then
          FBridges.Delete(i);
      end;
    end;

    if (targetW <> nil) and (targetW <> Self) then
    begin
      if (parentW <> nil) and (parentW.Children <> nil) then
      begin
        idx := parentW.Children.IndexOf(targetW);
        if idx >= 0 then
          parentW.Children.Delete(idx);
      end;
      targetW.Parent := nil;
      targetW.Free();
    end;
  finally
    subItems.Free();
  end;

  if parentW <> nil then
  begin
    parentW.UpdateLayout();
    parentW.Invalidate();
  end;
end;

procedure TFtFTMLHost.HandleEngineRequestRelayout(AItem: TFloriaFTMLItem);
var
  cur: TFloriaFTMLItem;
  w: TFtWidget;
begin
  if FRootWidget = nil then Exit;
  cur := AItem;
  w := nil;
  while cur <> nil do
  begin
    w := FindWidgetByItem(cur);
    if w <> nil then Break;
    cur := cur.Parent;
  end;
  if w <> nil then
  begin
    w.UpdateLayout();
    w.Invalidate();
  end;
  SyncProperties();
end;

procedure TFtFTMLHost.HandleEngineTickUpdated(Sender: TObject);
begin
  if FRootWidget <> nil then
  begin
    SyncProperties();
    Self.Invalidate();
  end;
end;

function TFtFTMLHost.HandleRuntimeTick(ANowMs: UInt64; out ANextDelayMs: Int32): Boolean;
var
  deltaMs: Float64;
begin
  ANextDelayMs := -1;
  Result := False;
  if (FEngine = nil) or (not FEngine.HasActiveWork()) then
  begin
    FHasTickBase := False;
    Exit(False);
  end;

  if not FHasTickBase then
  begin
    FLastTickMs := ANowMs;
    FHasTickBase := True;
    deltaMs := 0.0;
  end
  else
  begin
    if ANowMs >= FLastTickMs then
      deltaMs := Float64(ANowMs - FLastTickMs)
    else
      deltaMs := 0.0;
    FLastTickMs := ANowMs;
  end;

  FEngine.Tick(deltaMs);
  ANextDelayMs := FEngine.NextTickDelayMS();
  Result := FEngine.HasActiveAnimations();
end;

procedure TFtFTMLHost.Tick(ADeltaMs: Float64);
begin
  if FEngine <> nil then
    FEngine.Tick(ADeltaMs);
end;

function TFtFTMLHost.FindWidget(const AId: string): TFtWidget;
var
  i: Int32;
begin
  for i := 0 to FBindingCount - 1 do
  begin
    if (FBindings[i].Item <> nil) and (FBindings[i].Item.Id = AId) then
      Exit(FBindings[i].Widget);
  end;
  Result := nil;
end;

procedure TFtFTMLHost.RegisterFunction(const AName: string; AProc: TFloriaJSNativeProc);
begin
  if FEngine <> nil then
    FEngine.JSContext.RegisterFunction(AName, AProc);
end;

function ReadExplicitHandlerName(AItem: TFloriaFTMLItem; const AShortProp, AHandlerProp, AAltProp: string): string;
begin
  Result := '';
  if AItem = nil then Exit;
  if AShortProp <> '' then
    Result := AItem.GetPropertyAsString(AShortProp, '');
  if (Result = '') and (AHandlerProp <> '') then
    Result := AItem.GetPropertyAsString(AHandlerProp, '');
  if (Result = '') and (AAltProp <> '') then
    Result := AItem.GetPropertyAsString(AAltProp, '');
end;

function ResolvePublishedHandler(ATarget: TObject; const AExplicitName, AId, ASuffix: string): Pointer;
var
  capId: string;
begin
  Result := nil;
  if ATarget = nil then Exit;

  if AExplicitName <> '' then
  begin
    Result := MethodAddress(ATarget, AExplicitName);
    if Result <> nil then Exit;
  end;

  if AId = '' then Exit;

  Result := MethodAddress(ATarget, AId + ASuffix);
  if Result <> nil then Exit;

  capId := UpperCase(Copy(AId, 0, 1)) + Copy(AId, 1, Length(AId) - 1);
  if capId <> AId then
  begin
    Result := MethodAddress(ATarget, capId + ASuffix);
    if Result <> nil then Exit;
  end;

  Result := MethodAddress(ATarget, 'On' + capId + ASuffix);
  if Result <> nil then Exit;

  Result := MethodAddress(ATarget, 'Handle' + capId + ASuffix);
end;

procedure TFtFTMLHost.BindPublishedEvents(ATarget: TObject);
var
  i: Int32;
  item: TFloriaFTMLItem;
  W: TFtWidget;
  mi: TFtMenuItem;
  idStr, expName: string;
  code: Pointer;
  m: TMethod;
begin
  if ATarget = nil then Exit;

  for i := 0 to FBindingCount - 1 do
  begin
    item := FBindings[i].Item;
    W := FBindings[i].Widget;
    if (item = nil) or (W = nil) then Continue;
    idStr := item.Id;

    if W is TFtButton then
    begin
      expName := ReadExplicitHandlerName(item, 'onClick', 'onClickHandler', 'clickHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Click');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtButton(W).OnClick := TFtButtonClickEvent(m);
      end;
      if (W is TFtToggleButton) or TFtButton(W).IsToggle then
      begin
        expName := ReadExplicitHandlerName(item, 'onToggle', 'onToggleHandler', 'toggleHandler');
        code := ResolvePublishedHandler(ATarget, expName, idStr, 'Toggle');
        if code <> nil then
        begin
          m.Code := code;
          m.Data := ATarget;
          TFtButton(W).OnToggle := TFtButtonToggleEvent(m);
        end;
      end;
    end
    else if W is TFtWindowButton then
    begin
      expName := ReadExplicitHandlerName(item, 'onClick', 'onClickHandler', 'clickHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Click');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtWindowButton(W).OnClick := TFtButtonClickEvent(m);
      end;
    end
    else if W is TFtCheckBox then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtCheckBox(W).OnChange := TFtCheckChangeEvent(m);
      end;
    end
    else if W is TFtSwitch then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtSwitch(W).OnChange := TFtSwitchChangeEvent(m);
      end;
    end
    else if W is TFtRadioButton then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtRadioButton(W).OnChange := TFtRadioChangeEvent(m);
      end;
    end
    else if W is TFtTextInput then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtTextInput(W).OnChange := TFtTextChangeEvent(m);
      end;
      expName := ReadExplicitHandlerName(item, 'onSubmit', 'onSubmitHandler', 'submitHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Submit');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtTextInput(W).OnSubmit := TFtTextSubmitEvent(m);
      end;
    end
    else if W is TFtTextArea then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtTextArea(W).OnChange := TFtTextAreaChangeEvent(m);
      end;
    end
    else if W is TFtUrlBar then
    begin
      expName := ReadExplicitHandlerName(item, 'onSubmit', 'onSubmitHandler', 'submitHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Submit');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtUrlBar(W).OnSubmit := TFtUrlSubmitEvent(m);
      end;
    end
    else if W is TFtSlider then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtSlider(W).OnChange := TFtSliderChangeEvent(m);
      end;
    end
    else if W is TFtScrubber then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtScrubber(W).OnChange := TFtScrubberChangeEvent(m);
      end;
    end
    else if W is TFtComboBox then
    begin
      expName := ReadExplicitHandlerName(item, 'onChange', 'onChangeHandler', 'changeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Change');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtComboBox(W).OnChange := TFtComboChangeEvent(m);
      end;
    end
    else if W is TFtSegmentedControl then
    begin
      expName := ReadExplicitHandlerName(item, 'onSelect', 'onSelectHandler', 'selectHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Select');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtSegmentedControl(W).OnSelect := TFtSegmentSelectEvent(m);
      end;
    end
    else if W is TFtNotebook then
    begin
      expName := ReadExplicitHandlerName(item, 'onTabChange', 'onTabChangeHandler', 'tabChangeHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'TabChange');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtNotebook(W).OnTabChange := TFtTabChangeEvent(m);
      end;
    end
    else if W is TFtTreeView then
    begin
      expName := ReadExplicitHandlerName(item, 'onSelect', 'onSelectHandler', 'selectHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Select');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtTreeView(W).OnSelect := TFtNodeSelectEvent(m);
      end;
    end
    else if W is TFtTable then
    begin
      expName := ReadExplicitHandlerName(item, 'onSelect', 'onSelectHandler', 'selectHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Select');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtTable(W).OnSelect := TFtTableSelectEvent(m);
      end;
    end
    else if W is TFtIconView then
    begin
      expName := ReadExplicitHandlerName(item, 'onSelect', 'onSelectHandler', 'selectHandler');
      code := ResolvePublishedHandler(ATarget, expName, idStr, 'Select');
      if code <> nil then
      begin
        m.Code := code;
        m.Data := ATarget;
        TFtIconView(W).OnSelect := TFtIconSelectEvent(m);
      end;
    end;
  end;

  for i := 0 to FMenuItemCount - 1 do
  begin
    item := FMenuItems[i].Item;
    mi := FMenuItems[i].MenuItem;
    if (item = nil) or (mi = nil) then Continue;
    idStr := item.Id;
    expName := ReadExplicitHandlerName(item, 'onClick', 'onClickHandler', 'clickHandler');
    code := ResolvePublishedHandler(ATarget, expName, idStr, 'Click');
    if code <> nil then
    begin
      m.Code := code;
      m.Data := ATarget;
      mi.OnClick := TFtMenuClickEvent(m);
    end;
  end;
end;

procedure TFtFTMLHost.EmitItemSignal(AItem: TFloriaFTMLItem; const ASignalName: string);
begin
  if AItem <> nil then
  begin
    AItem.EmitSignal(ASignalName);
    SyncProperties();
  end;
end;

procedure TFtFTMLHost.SyncProperties();
var
  i: Int32;
  item: TFloriaFTMLItem;
  W: TFtWidget;
  mi: TFtMenuItem;
  curText, curColor, alignStr, kindStr: string;
  curRad, curVal, cr, cg, cb, curFlexG: Float64;
  curCheck, curEnabled, curVis, layoutNeeded: Boolean;
  newAlign: TFtAlignSelf;
  ix, iy, iw, ih, wx, wy: Int32;
  cx, cy, cw, ch: Float64;
  btnKind: TFtWindowButtonKind;
  anchorMode: TFtAnchorMode;
begin
  if FIsSyncing then Exit;
  FIsSyncing := True;
  layoutNeeded := False;
  try
    for i := 0 to FBindingCount - 1 do
    begin
      W := FBindings[i].Widget;
      if (W is TFtFlexBox) or (W is TFtGrid) then
        W.BeginLayoutUpdate();
    end;
    try
    for i := 0 to FBindingCount - 1 do
    begin
      item := FBindings[i].Item;
      W := FBindings[i].Widget;
      if (item = nil) or (W = nil) then Continue;

      // Text property sync (Buttons, Labels, Entries, TextAreas)
      if (W is TFtButton) or (W is TFtLabel) or (W is TFtTextInput) or (W is TFtTextArea) then
      begin
        curText := item.GetPropertyAsString('text', '');
        if curText <> FBindings[i].LastText then
        begin
          if W is TFtButton then
          begin
            if TFtButton(W).Text <> curText then
              TFtButton(W).Text := curText;
          end
          else if W is TFtLabel then
          begin
            if TFtLabel(W).Text <> curText then
              TFtLabel(W).Text := curText;
          end
          else if W is TFtTextInput then
          begin
            if TFtTextInput(W).Text <> curText then
              TFtTextInput(W).Text := curText;
          end
          else if W is TFtTextArea then
          begin
            if TFtTextArea(W).Text <> curText then
              TFtTextArea(W).Text := curText;
          end;
          FBindings[i].LastText := curText;
        end;
      end;

      // Color sync (Label)
      if W is TFtLabel then
      begin
        curColor := item.GetPropertyAsString('color', '');
        if curColor <> FBindings[i].LastColor then
        begin
          if curColor <> '' then
          begin
            W.Style := 'color: ' + curColor + ';';
            if ParseHexColor(curColor, cr, cg, cb) then
              TFtLabel(W).SetColor(cr, cg, cb);
          end
          else
          begin
            W.Style := '';
            TFtLabel(W).ResetColor();
          end;
          FBindings[i].LastColor := curColor;
        end;

        alignStr := LowerCase(item.GetPropertyAsString('alignment', ''));
        if (alignStr = 'right') or (alignStr = 'fttaright') or (alignStr = 'end') then
        begin
          if TFtLabel(W).Alignment <> fttaRight then
            TFtLabel(W).Alignment := fttaRight;
        end
        else if (alignStr = 'center') or (alignStr = 'fttacenter') then
        begin
          if TFtLabel(W).Alignment <> fttaCenter then
            TFtLabel(W).Alignment := fttaCenter;
        end
        else if (alignStr = 'left') or (alignStr = 'fttaleft') or (alignStr = 'start') then
        begin
          if TFtLabel(W).Alignment <> fttaLeft then
            TFtLabel(W).Alignment := fttaLeft;
        end;
      end;

      // Corner radius & container background color sync
      if (W is TFtContainer) and not (W is TFtUrlBar) then
      begin
        curRad := item.GetPropertyAsNumber('cornerRadius', 0.0);
        if curRad <> FBindings[i].LastRadius then
        begin
          TFtContainer(W).CornerRadius := curRad;
          FBindings[i].LastRadius := curRad;
        end;
        if (item.TypeName = 'Rectangle') or (item.TypeName = 'Panel') or (item.TypeName = 'Container') then
        begin
          curColor := item.GetPropertyAsString('color', '');
          if curColor <> FBindings[i].LastColor then
          begin
            if curColor <> '' then
            begin
              if item.GetPropertyAsString('borderColor', '') <> '' then
                W.Style := 'background-color: ' + curColor + '; border: 1px solid ' + item.GetPropertyAsString('borderColor', '') + ';'
              else
                W.Style := 'background-color: ' + curColor + ';';
            end
            else if item.GetPropertyAsString('style', '') = '' then
              W.Style := '';
            FBindings[i].LastColor := curColor;
          end;
        end;
      end;

      // Opacity sync
      if Abs(W.Opacity - item.Opacity) > 0.001 then
        W.Opacity := item.Opacity;

      // Boolean checked sync (Switch, CheckBox)
      if (W is TFtSwitch) or (W is TFtCheckBox) then
      begin
        curCheck := item.GetPropertyAsBoolean('checked', False);
        if curCheck <> FBindings[i].LastChecked then
        begin
          if W is TFtSwitch then
            TFtSwitch(W).Checked := curCheck
          else if W is TFtCheckBox then
            TFtCheckBox(W).Checked := curCheck;
          FBindings[i].LastChecked := curCheck;
        end;
      end;

      // Slider / ProgressBar value sync
      if W is TFtSlider then
      begin
        curVal := item.GetPropertyAsNumber('value', 0.0);
        if curVal <> FBindings[i].LastValue then
        begin
          TFtSlider(W).Value := curVal;
          FBindings[i].LastValue := curVal;
        end;
      end
      else if W is TFtProgressBar then
      begin
        curVal := item.GetPropertyAsNumber('value', 0.0);
        if curVal <> FBindings[i].LastValue then
        begin
          TFtProgressBar(W).Value := curVal;
          FBindings[i].LastValue := curVal;
        end;
        if item.HasProperty('indeterminate') then
          TFtProgressBar(W).Indeterminate := item.GetPropertyAsBoolean('indeterminate', False);
        if item.HasProperty('animated') then
          TFtProgressBar(W).Animated := item.GetPropertyAsBoolean('animated', True);
      end
      else if W is TFtUrlBar then
      begin
        curText := item.GetPropertyAsString('url', item.GetPropertyAsString('text', ''));
        if curText <> FBindings[i].LastText then
        begin
          TFtUrlBar(W).Url := curText;
          FBindings[i].LastText := curText;
        end;
        curRad := item.GetPropertyAsNumber('cornerRadius', -1.0);
        if (curRad >= 0.0) and (curRad <> FBindings[i].LastRadius) then
        begin
          TFtUrlBar(W).CornerRadius := curRad;
          FBindings[i].LastRadius := curRad;
        end;
        curVal := item.GetPropertyAsNumber('securityState', -1.0);
        if curVal >= 0.0 then
          TFtUrlBar(W).SecurityState := TFtUrlSecurityState(Round(curVal));
        curCheck := item.GetPropertyAsBoolean('bookmarked', False);
        if curCheck <> TFtUrlBar(W).Bookmarked then
          TFtUrlBar(W).Bookmarked := curCheck;
      end
      else if W is TFtComboBox then
      begin
        curVal := item.GetPropertyAsNumber('selectedIndex', -1.0);
        if (curVal >= 0.0) and (Round(curVal) <> TFtComboBox(W).SelectedIndex) then
          TFtComboBox(W).SelectedIndex := Round(curVal);
        curText := item.GetPropertyAsString('text', '');
        if (curText <> '') and (curText <> FBindings[i].LastText) then
        begin
          TFtComboBox(W).Text := curText;
          FBindings[i].LastText := curText;
        end;
      end
      else if W is TFtPathBar then
      begin
        curText := item.GetPropertyAsString('path', '');
        if (curText <> '') and (curText <> FBindings[i].LastText) then
        begin
          TFtPathBar(W).Path := curText;
          FBindings[i].LastText := curText;
        end;
      end
      else if W is TFtScrubber then
      begin
        curVal := item.GetPropertyAsNumber('value', TFtScrubber(W).Value);
        if curVal <> FBindings[i].LastValue then
        begin
          TFtScrubber(W).Value := curVal;
          FBindings[i].LastValue := curVal;
        end;
      end
      else if W is TFtTable then
      begin
        curVal := item.GetPropertyAsNumber('selectedRow', -1.0);
        if (curVal >= 0.0) and (Round(curVal) <> TFtTable(W).SelectedRow) then
          TFtTable(W).SelectedRow := Round(curVal);
      end
      else if W is TFtNotebook then
      begin
        if item.HasProperty('activeTab') then
          curVal := item.GetPropertyAsNumber('activeTab', -1.0)
        else
          curVal := item.GetPropertyAsNumber('currentIndex', -1.0);
        if (curVal >= 0.0) and (Round(curVal) <> TFtNotebook(W).ActiveIndex) then
          TFtNotebook(W).ActiveIndex := Round(curVal);
      end
      else if W is TFtSegmentedControl then
      begin
        curVal := item.GetPropertyAsNumber('selectedIndex', -1.0);
        if (curVal >= 0.0) and (Abs(curVal - FBindings[i].LastValue) > 0.5) then
        begin
          if Round(curVal) <> TFtSegmentedControl(W).SelectedIndex then
            TFtSegmentedControl(W).SelectedIndex := Round(curVal);
          FBindings[i].LastValue := curVal;
        end;
      end
      else if W is TFtSplitter then
      begin
        curVal := item.GetPropertyAsNumber('splitterPos', TFtSplitter(W).SplitterPos);
        if curVal <> FBindings[i].LastValue then
        begin
          TFtSplitter(W).SplitterPos := curVal;
          FBindings[i].LastValue := curVal;
        end;
      end
      else if W is TFtFloatingBar then
      begin
        kindStr := LowerCase(item.GetPropertyAsString('anchor', ''));
        if kindStr <> '' then
        begin
          anchorMode := ftamTopCenter;
          if (kindStr = 'bottomcenter') or (kindStr = 'bottom') then anchorMode := ftamBottomCenter
          else if kindStr = 'topleft' then anchorMode := ftamTopLeft
          else if kindStr = 'topright' then anchorMode := ftamTopRight
          else if kindStr = 'bottomleft' then anchorMode := ftamBottomLeft
          else if kindStr = 'bottomright' then anchorMode := ftamBottomRight
          else if kindStr = 'center' then anchorMode := ftamCenter;
          if TFtFloatingBar(W).Anchor <> anchorMode then
          begin
            TFtFloatingBar(W).Anchor := anchorMode;
            TFtFloatingBar(W).UpdateAnchor();
          end;
        end;
      end
      else if W is TFtWindowButton then
      begin
        kindStr := LowerCase(item.GetPropertyAsString('kind', ''));
        if kindStr <> '' then
        begin
          btnKind := ftwbClose;
          if (kindStr = 'minimize') or (kindStr = 'min') then btnKind := ftwbMinimize
          else if (kindStr = 'maximize') or (kindStr = 'max') then btnKind := ftwbMaximize
          else if kindStr = 'restore' then btnKind := ftwbRestore
          else if kindStr = 'shade' then btnKind := ftwbShade
          else if kindStr = 'pin' then btnKind := ftwbPin
          else if kindStr = 'menu' then btnKind := ftwbMenu
          else if kindStr = 'add' then btnKind := ftwbAdd;
          if TFtWindowButton(W).Kind <> btnKind then
            TFtWindowButton(W).Kind := btnKind;
        end;
      end;

      // Child flex constraint sync
      if W <> Self then
      begin
        curFlexG := item.GetPropertyAsNumber('flexGrow', 0.0);
        if Abs(curFlexG - W.FlexGrow) > 0.001 then
        begin
          W.FlexGrow := curFlexG;
          layoutNeeded := True;
        end;

        alignStr := LowerCase(item.GetPropertyAsString('alignSelf', 'auto'));
        if (alignStr = 'flex-start') or (alignStr = 'start') then newAlign := ftasStart
        else if (alignStr = 'flex-end') or (alignStr = 'end') then newAlign := ftasEnd
        else if alignStr = 'center' then newAlign := ftasCenter
        else if alignStr = 'stretch' then newAlign := ftasStretch
        else newAlign := ftasAuto;
        if newAlign <> W.AlignSelf then
        begin
          W.AlignSelf := newAlign;
          layoutNeeded := True;
        end;
      end;

      // Layout container refresh
      if W is TFtFlexBox then
        TFtFlexBox(W).MarkLayoutDirty()
      else if W is TFtGrid then
        TFtGrid(W).MarkLayoutDirty()
      else if W is TFtFloatingBar then
        TFtFloatingBar(W).UpdateAnchor();

      // Geometry sync
      ix := Round(item.X);
      iy := Round(item.Y);
      iw := Round(item.Width);
      ih := Round(item.Height);
      if W is TFtLabel then
        ResolveLabelRect(item, W.Parent, W.Width, W.Height, ix, iy, iw, ih)
      else
      begin
        if iw <= 0 then iw := W.Width;
        if ih <= 0 then ih := W.Height;
      end;

      if (W <> Self) and not (W is TFtContextMenu) and
         not (W is TFtTabPage) and
         not ((W is TFtMainMenu) and (item.Parent <> nil) and (item.Parent <> FRootItem)) and
         not ((W.Parent is TFtFlexBox) or (W.Parent is TFtGrid)) then
      begin
        wx := ix;
        wy := iy;
        if (W.Parent <> nil) and (W.Parent <> Self) and not (W.Parent is TFtCustomWindow) then
        begin
          if W.Parent is TFtContainer then
          begin
            TFtContainer(W.Parent).GetClientRect(cx, cy, cw, ch);
            Inc(wx, Round(cx - TFtContainer(W.Parent).ScrollX));
            Inc(wy, Round(cy - TFtContainer(W.Parent).ScrollY));
          end
          else
          begin
            Inc(wx, W.Parent.X);
            Inc(wy, W.Parent.Y);
          end;
        end;

        if (wx <> FBindings[i].LastX) or (wy <> FBindings[i].LastY) or
           (iw <> FBindings[i].LastW) or (ih <> FBindings[i].LastH) then
        begin
          if (iw > 0) and (ih > 0) then
          begin
            W.SetBounds(wx, wy, iw, ih);
            FBindings[i].LastX := wx;
            FBindings[i].LastY := wy;
            FBindings[i].LastW := iw;
            FBindings[i].LastH := ih;
            layoutNeeded := True;
          end;
        end;
      end
      else
      begin
        if (ix <> FBindings[i].LastX) or (iy <> FBindings[i].LastY) or
           (iw <> FBindings[i].LastW) or (ih <> FBindings[i].LastH) then
        begin
          FBindings[i].LastX := ix;
          FBindings[i].LastY := iy;
          FBindings[i].LastW := iw;
          FBindings[i].LastH := ih;
        end;
      end;

      // Visibility sync
      curVis := item.Visible;
      if curVis <> FBindings[i].LastVisible then
      begin
        W.Visible := curVis;
        FBindings[i].LastVisible := curVis;
        layoutNeeded := True;
      end;
    end;

    for i := 0 to FMenuItemCount - 1 do
    begin
      item := FMenuItems[i].Item;
      mi := FMenuItems[i].MenuItem;
      if (item = nil) or (mi = nil) then Continue;

      if item.HasProperty('enabled') then
        curEnabled := item.GetPropertyAsBoolean('enabled', True)
      else
        curEnabled := True;
      if curEnabled <> FMenuItems[i].LastEnabled then
      begin
        mi.Enabled := curEnabled;
        FMenuItems[i].LastEnabled := curEnabled;
      end;

      if item.GetPropertyAsBoolean('checkable', False) then
      begin
        curCheck := item.GetPropertyAsBoolean('checked', False);
        if curCheck <> FMenuItems[i].LastChecked then
        begin
          mi.Checked := curCheck;
          FMenuItems[i].LastChecked := curCheck;
        end;
      end;

      if item.HasProperty('text') then
      begin
        curText := item.GetPropertyAsString('text', '');
        if curText <> FMenuItems[i].LastText then
        begin
          mi.Text := curText;
          FMenuItems[i].LastText := curText;
        end;
      end;

      if item.HasProperty('shortcut') then
      begin
        curText := item.GetPropertyAsString('shortcut', '');
        if curText <> FMenuItems[i].LastShortcut then
        begin
          mi.Shortcut := curText;
          FMenuItems[i].LastShortcut := curText;
        end;
      end;
    end;

    if layoutNeeded then
      Self.Invalidate();
    finally
      for i := 0 to FBindingCount - 1 do
      begin
        W := FBindings[i].Widget;
        if (W is TFtFlexBox) or (W is TFtGrid) then
          W.EndLayoutUpdate();
      end;
    end;
  finally
    FIsSyncing := False;
  end;
end;

function TFtFTMLHost.GetHasErrors(): Boolean;
begin
  Result := (FLastError <> '') or (FEngine.HasErrors());
end;

procedure TFtFTMLHost.HookAncestorWindow();
var
  win: TFtCustomWindow;
begin
  win := FindAncestorWindow(Self);
  if (win <> nil) and (win <> FAncestorWindow) then
  begin
    UnhookAncestorWindow();
    FAncestorWindow := win;
    if not (FAncestorWindow is TFtFTMLWindow) then
    begin
      if not Assigned(FAncestorWindow.OnControlsInsetChanged) then
      begin
        FAncestorWindow.OnControlsInsetChanged := @HandleAncestorControlsInsetChanged;
        FHookedAncestorInset := True;
      end;
    end;
  end;
end;

procedure TFtFTMLHost.UnhookAncestorWindow();
begin
  if (FAncestorWindow <> nil) and not (FAncestorWindow is TFtFTMLWindow) then
  begin
    if FHookedAncestorInset then
    begin
      FAncestorWindow.OnControlsInsetChanged := nil;
      FHookedAncestorInset := False;
    end;
  end;
  FAncestorWindow := nil;
end;

procedure TFtFTMLHost.HandleAncestorControlsInsetChanged(Sender: TObject; const AInset: TFtWindowControlsInset);
begin
  NotifyControlsInsetChanged(AInset);
end;

procedure TFtFTMLHost.NotifyControlsInsetChanged(const AInset: TFtWindowControlsInset);
begin
  if FRootItem <> nil then
  begin
    FRootItem.SetProperty('controlsInsetLeft', JSMakeNumber(AInset.Left));
    FRootItem.SetProperty('controlsInsetRight', JSMakeNumber(AInset.Right));
    FRootItem.SetProperty('controlsInsetTop', JSMakeNumber(AInset.Top));
    FRootItem.SetProperty('controlsInsetBottom', JSMakeNumber(AInset.Bottom));
    FRootItem.SetProperty('extendedClientArea', JSMakeBoolean(True));
    SyncProperties();
  end;
end;

function TFtFTMLHost.JSBeginWindowMove(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  win: TFtCustomWindow;
  rx, ry: Int32;
begin
  win := FindAncestorWindow(Self);
  if win <> nil then
  begin
    rx := 0; ry := 0;
    if Length(AArgs) >= 1 then rx := Round(AArgs[0].ToNumber());
    if Length(AArgs) >= 2 then ry := Round(AArgs[1].ToNumber());
    win.BeginWindowMove(rx, ry);
  end;
  Result := JSMakeUndefined();
end;

function TFtFTMLHost.JSBeginWindowResize(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  win: TFtCustomWindow;
  rx, ry, dir: Int32;
begin
  win := FindAncestorWindow(Self);
  if win <> nil then
  begin
    rx := 0; ry := 0; dir := 0;
    if Length(AArgs) >= 1 then rx := Round(AArgs[0].ToNumber());
    if Length(AArgs) >= 2 then ry := Round(AArgs[1].ToNumber());
    if Length(AArgs) >= 3 then dir := Round(AArgs[2].ToNumber());
    win.BeginWindowResize(rx, ry, dir);
  end;
  Result := JSMakeUndefined();
end;

function TFtFTMLHost.JSSetExtendedClientArea(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  win: TFtCustomWindow;
  enable: Boolean;
begin
  win := FindAncestorWindow(Self);
  if win <> nil then
  begin
    enable := True;
    if Length(AArgs) >= 1 then enable := AArgs[0].ToBoolean();
    win.ExtendedClientArea := enable;
    if FRootItem <> nil then
    begin
      FRootItem.SetProperty('extendedClientArea', JSMakeBoolean(enable));
      FRootItem.SetProperty('controlsInsetLeft', JSMakeNumber(win.WindowControlsInset.Left));
      FRootItem.SetProperty('controlsInsetRight', JSMakeNumber(win.WindowControlsInset.Right));
      FRootItem.SetProperty('controlsInsetTop', JSMakeNumber(win.WindowControlsInset.Top));
      FRootItem.SetProperty('controlsInsetBottom', JSMakeNumber(win.WindowControlsInset.Bottom));
    end;
  end;
  Result := JSMakeUndefined();
end;

function TFtFTMLHost.JSIsExtendedClientArea(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
var
  win: TFtCustomWindow;
begin
  win := FindAncestorWindow(Self);
  if win <> nil then
    Result := JSMakeBoolean(win.ExtendedClientArea)
  else
    Result := JSMakeBoolean(False);
end;

{ TFtFTMLWindow }

constructor TFtFTMLWindow.Create(W, H: Int32; const ATitle: string);
begin
  inherited Create(W, H, ATitle);
  FHost := TFtFTMLHost.Create(Self, 0, 0, W, H);
end;

destructor TFtFTMLWindow.Destroy();
begin
  inherited Destroy();
end;

function TFtFTMLWindow.GetEngine(): TFloriaFTMLEngine;
begin
  Result := FHost.Engine;
end;

function TFtFTMLWindow.GetRootItem(): TFloriaFTMLItem;
begin
  Result := FHost.RootItem;
end;

procedure TFtFTMLWindow.SyncHostBounds(ANewWidth, ANewHeight: Int32);
begin
  if FHost <> nil then
  begin
    FHost.SetBounds(0, 0, ANewWidth, ANewHeight);
    if FHost.RootItem <> nil then
    begin
      FHost.RootItem.Width := ANewWidth;
      FHost.RootItem.Height := ANewHeight;
    end;
    FHost.SyncProperties();
  end;
end;

procedure TFtFTMLWindow.DoResize(ANewWidth, ANewHeight: Int32);
begin
  SyncHostBounds(ANewWidth, ANewHeight);
  inherited DoResize(ANewWidth, ANewHeight);
end;

procedure TFtFTMLWindow.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean);
begin
  inherited Resize(NewW, NewH, AApplyToBackend);
  SyncHostBounds(Width, Height);
end;

procedure TFtFTMLWindow.DoControlsInsetChanged(const AInset: TFtWindowControlsInset);
begin
  inherited DoControlsInsetChanged(AInset);
  if FHost <> nil then
    FHost.NotifyControlsInsetChanged(AInset);
end;

procedure TFtFTMLWindow.SetBounds(AX, AY, AW, AH: Int32);
begin
  inherited SetBounds(AX, AY, AW, AH);
  DoResize(AW, AH);
end;

function TFtFTMLWindow.LoadString(const ASource: string; const ASourceName: string): TFloriaFTMLItem;
begin
  Result := FHost.LoadString(ASource, ASourceName);
  if Result <> nil then
    SyncHostBounds(Width, Height);
end;

function TFtFTMLWindow.LoadFile(const AFileName: string): TFloriaFTMLItem;
begin
  Result := FHost.LoadFile(AFileName);
  if Result <> nil then
    SyncHostBounds(Width, Height);
end;

function TFtFTMLWindow.Evaluate(const AScript: string): TFloriaJSValue;
begin
  Result := FHost.Evaluate(AScript);
end;

function TFtFTMLWindow.FindItem(const AId: string): TFloriaFTMLItem;
begin
  Result := FHost.FindItem(AId);
end;

function TFtFTMLWindow.FindWidget(const AId: string): TFtWidget;
begin
  Result := FHost.FindWidget(AId);
end;

function TFtFTMLWindow.FindMenuItem(const AId: string): TFtMenuItem;
begin
  Result := FHost.FindMenuItem(AId);
end;

procedure TFtFTMLWindow.RegisterFunction(const AName: string; AProc: TFloriaJSNativeProc);
begin
  FHost.RegisterFunction(AName, AProc);
end;

procedure TFtFTMLWindow.BindPublishedEvents(ATarget: TObject);
begin
  if FHost <> nil then
    FHost.BindPublishedEvents(ATarget);
end;

procedure TFtFTMLWindow.SyncProperties();
begin
  FHost.SyncProperties();
end;

{ TFtFTMLForm }

constructor TFtFTMLForm.Create(AWidth, AHeight: Int32; const ATitle: string;
  const ADesignName: string);
begin
  inherited Create(AWidth, AHeight, ATitle);
  if ADesignName <> '' then
    FDesignName := ADesignName
  else
    FDesignName := GetDefaultDesignName();
  FDesignFileName := '';
  FExternalDesign := False;
end;

procedure TFtFTMLForm.AfterConstruction();
begin
  inherited AfterConstruction();
  LoadDesign();
end;

function TFtFTMLForm.GetDefaultDesignName(): string;
begin
  { Blaise has no runtime ClassName; the design name must be supplied to the
    constructor or set through the DesignName property. }
  Result := '';
end;

function TFtFTMLForm.FindDesignFile(const AName: string): string;
var
  dirs: array[0..4] of string;
  i: Int32;
  candidate: string;
begin
  Result := '';
  if AName = '' then Exit;

  dirs[0] := GetEnvironmentVariable('FTML_DESIGN_DIR');
  dirs[1] := ExtractFilePath(ParamStr(0));
  dirs[2] := IncludeTrailingPathDelimiter(GetCurrentDir());
  dirs[3] := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'design' + '/';
  dirs[4] := IncludeTrailingPathDelimiter(GetCurrentDir()) + 'design' + '/';

  for i := Low(dirs) to High(dirs) do
  begin
    if dirs[i] = '' then Continue;
    candidate := IncludeTrailingPathDelimiter(dirs[i]) + AName + '.ftml';
    if FileExists(candidate) then
      Exit(candidate);
    candidate := IncludeTrailingPathDelimiter(dirs[i]) + AName;
    if FileExists(candidate) then
      Exit(candidate);
  end;
end;

function TFtFTMLForm.ResolveDesign(out ASource, AFileName: string): Boolean;
var
  fn: string;
begin
  Result := False;
  ASource := '';
  AFileName := '';
  FExternalDesign := False;

  { 1. Developer override: an .ftml file on disk wins over the embedded copy. }
  fn := FindDesignFile(FDesignName);
  if fn <> '' then
  begin
    FExternalDesign := True;
    AFileName := fn;
    Exit(True);
  end;

  { 2. Native embedded FPC resource via ReadComponentRes }
  if ReadComponentRes(FDesignName, ASource) then
  begin
    if not FindBinaryFTMLByPath(FDesignName, AFileName, AFileName) then
      AFileName := FDesignName
    else
    begin
      { FindBinaryFTMLByPath overwrote ASource cleanly or we keep the form's ASource }
      ReadComponentRes(FDesignName, ASource);
    end;
    Exit(True);
  end;
  { 3. Fallback: check registered in-memory FTML resource }
  if EmbeddedFTMLSource(FDesignName, ASource, AFileName) then
    Exit(True);

  Result := False;
end;

function ReadComponentRes(const AResName: string; out ASource: string): Boolean;
var
  ActualName: string;
begin
  Result := False;
  ASource := '';
  if AResName = '' then Exit;
  ActualName := '';
  Result := EmbeddedFTMLSource(AResName, ASource, ActualName) or
            EmbeddedFTMLSource(UpperCase(AResName), ASource, ActualName);
end;

function ReadComponentRes(const AResName: string; AForm: TFtFTMLForm): Boolean;
var
  src: string;
begin
  Result := False;
  if (AForm = nil) or (AResName = '') then Exit;
  if not ReadComponentRes(AResName, src) then Exit;
  Result := AForm.LoadString(src) <> nil;
  if Result then
  begin
    if (AForm.Width > 0) and (AForm.Height > 0) then
      AForm.SyncHostBounds(AForm.Width, AForm.Height);
    AForm.BindFTMLWidgets();
    AForm.BindPublishedEvents();
  end;
end;

function InitComponentRes(const AResName: string; AForm: TFtFTMLForm): Boolean;
begin
  Result := ReadComponentRes(AResName, AForm);
end;

function TFtFTMLForm.LoadComponentRes(const AResName: string): Boolean;
begin
  Result := ReadComponentRes(AResName, Self);
end;

procedure TFtFTMLForm.BindFTMLWidgets();
begin
  { Subclasses (or generated form base units from ftml_embed --bindings)
    override this hook to resolve typed widget fields after LoadDesign. }
end;

procedure TFtFTMLForm.BindPublishedEvents();
begin
  if Host <> nil then
    Host.BindPublishedEvents(Self);
end;

procedure TFtFTMLForm.LoadDesign();
var
  src, fn: string;
  loaded: Boolean;
begin
  if not ResolveDesign(src, fn) then
  begin
    WriteLn(StdErr, '[FTML] No embedded resource or .ftml file for form "',
      '(design name "', FDesignName, '").');
    FDesignFileName := '';
    Exit;
  end;

  FDesignFileName := fn;
  if FExternalDesign then
  begin
    loaded := LoadFile(fn) <> nil;
    if not loaded then
      WriteLn(StdErr, '[FTML] ', Host.LastError);
  end
  else
  begin
    loaded := LoadString(src, fn) <> nil;
    if not loaded then
      WriteLn(StdErr, '[FTML] ', Host.LastError);
  end;

  if (Width > 0) and (Height > 0) then
    SyncHostBounds(Width, Height);

  if loaded then
  begin
    BindFTMLWidgets();
    BindPublishedEvents();
  end;
end;

end.
