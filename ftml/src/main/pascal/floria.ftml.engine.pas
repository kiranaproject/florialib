{ ************************************************************************** }
{                                                                          }
{   Floria FTML — Declarative FTML Engine & Document Runtime               }
{   (Floria Toolkit Markup Language)                                       }
{                                                                          }
{   Parses FTML documents, instantiates component hierarchies, wires       }
{   reactive property bindings, resolves IDs, and handles signals.         }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.FTML.Engine;


interface

uses
  Classes, SysUtils, Generics.Collections, IO.Files, floria.js.types, floria.js.ast,
  floria.js.parser, floria.js.value, floria.js.env, floria.js.bytecode,
  floria.js.vm, floria.js.compiler, floria.js.module, floria.js.core,
  Floria.FTML.AST, Floria.FTML.Parser, Floria.FTML.Types, Floria.FTML.Binding;

type
  TFloriaFTMLEngine = class;

  { Optional callback to enumerate .ftml files inside a directory specifier
    (e.g. embedded resources or virtual directories). }
  TFloriaFTMLDirectoryLister = function(const ASpecifier, AReferrer: string;
    AFilePaths: TStringList; out AResolvedDir: string): Boolean of object;

  { Live subtree mutation notifications for toolkit host integration }
  TFloriaFTMLItemNotifyEvent = procedure(AParent, AChild: TFloriaFTMLItem) of object;
  TFloriaFTMLItemEvent = procedure(AItem: TFloriaFTMLItem) of object;
  TNotifyEvent = procedure(ASender: TObject) of object;

  { Compiled metadata for an imported .ftml component file }
  TFloriaFTMLTemplate = class
  public
    TypeName: string;
    SourcePath: string;
    AST: TFloriaFTMLComponent;
    ScopeEnv: TFloriaJSEnvironment;
    LocalTemplates: TStringList;

    constructor Create(const ATypeName, ASourcePath: string; AAST: TFloriaFTMLComponent);
    destructor Destroy(); override;
  end;

  { Dispatches callable signal invocations (e.g. item.activated(1, "x")) }
  TFloriaFTMLSignalInvoker = class
  public
    [Unretained] TargetItem: TFloriaFTMLItem;
    SignalName: string;
    constructor Create(ATargetItem: TFloriaFTMLItem; const ASignalName: string);
    function Invoke(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
  end;

  { AST-to-Item binding pair captured during instantiation so template
    defaults and caller overrides evaluate in their respective scopes. }
  TFloriaFTMLBindPair = record
    Item: TFloriaFTMLItem;
    TemplateAST: TFloriaFTMLComponent;
    TemplateEnv: TFloriaJSEnvironment;
    CallerAST: TFloriaFTMLComponent;
    CallerEnv: TFloriaJSEnvironment;
  end;
  TFloriaFTMLBindPairList = array of TFloriaFTMLBindPair;

  { Declarative FTML Engine }
  TFloriaFTMLEngine = class(TObject, IFloriaFTMLEngineContext)
  private
    FContext: TFloriaJSContext;
    FOwnsContext: Boolean;
    FBindingManager: TFloriaFTMLBindingManager;
    FRootItem: TFloriaFTMLItem;
    FRootAST: TFloriaFTMLComponent;
    FRootEnv: TFloriaJSEnvironment;
    FRegistry: TDictionary<string, Pointer>;
    FItemsById: TStringList;
    FDocumentObjects: TList<TObject>;
    FEscapedObjects: TList<TObject>;
    FEscapedASTs: TList<TObject>;
    FDocumentEscaped: Boolean;
    FLastError: string;
    FSourcePath: string;
    FCustomLoader: TFloriaJSModuleLoader;
    FDirectoryLister: TFloriaFTMLDirectoryLister;
    FInstalledContextLoader: Boolean;
    FPreviousContextLoader: TFloriaJSModuleLoader;
    FTemplateList: TList<TFloriaFTMLTemplate>;
    FTemplateASTs: TList<TObject>;
    FTemplateCache: TStringList;
    FRootTemplates: TStringList;
    FActiveImports: TStringList;
    FOnItemInserted: TFloriaFTMLItemNotifyEvent;
    FOnItemRemoving: TFloriaFTMLItemNotifyEvent;
    FOnRequestRelayout: TFloriaFTMLItemEvent;
    FOnTickUpdated: TNotifyEvent;
    FLiveNotifications: Boolean;

    function  ResolveResource(const ASpecifier, AReferrer: string;
      out ASource, AResolvedName: string): Boolean;
    function  ResolveModuleForContext(const ASpecifier, AReferrer: string;
      out ASource, AResolvedName: string): Boolean;
    function  ResolveDirectory(const ASpecifier, AReferrer: string;
      AFilePaths: TStringList; out AResolvedDir: string): Boolean;
    procedure InstallContextLoader();
    procedure RestoreContextLoader();

    function  LoadTemplate(const ASpecifier, AReferrer, ARegisterName: string;
      ATargetTemplates: TStringList): Boolean;
    function  PrepareDocumentScope(AAST: TFloriaFTMLComponent; const ASourcePath: string;
      ATargetEnv: TFloriaJSEnvironment; ALocalTemplates: TStringList): Boolean;

    procedure AppendBindPair(var APairs: TFloriaFTMLBindPairList;
      AItem: TFloriaFTMLItem; ATemplateAST: TFloriaFTMLComponent; ATemplateEnv: TFloriaJSEnvironment;
      ACallerAST: TFloriaFTMLComponent; ACallerEnv: TFloriaJSEnvironment);
    procedure BindComponentFunctionsAndSignals(AAST: TFloriaFTMLComponent;
      AItem: TFloriaFTMLItem; AScopeEnv: TFloriaJSEnvironment);
    function  InstantiateNode(AAST: TFloriaFTMLComponent; AParentItem: TFloriaFTMLItem;
      AParentEnv: TFloriaJSEnvironment; ATemplateMap: TStringList;
      AFileScopeEnv: TFloriaJSEnvironment; AIsDocRoot: Boolean;
      var ABindPairs: TFloriaFTMLBindPairList; const ACurrentPath: string = '';
      AInsertIndex: Int32 = -1): TFloriaFTMLItem;
    function  InstantiateItem(AAST: TFloriaFTMLComponent; AParentItem: TFloriaFTMLItem;
      AParentEnv: TFloriaJSEnvironment): TFloriaFTMLItem;
    procedure ApplyComponentProperties(AAST: TFloriaFTMLComponent; AItem: TFloriaFTMLItem;
      AScopeEnv: TFloriaJSEnvironment; ASkipAST: TFloriaFTMLComponent);
    function  SetupBindingsFromPairs(const APairs: TFloriaFTMLBindPairList): Boolean;
    procedure SetupItemBindings(AAST: TFloriaFTMLComponent; AItem: TFloriaFTMLItem);
    procedure HarvestListModels(AItem: TFloriaFTMLItem);
    procedure ActivateDynamicSubtree(AItem: TFloriaFTMLItem);
    procedure TriggerCompletedSignals(AItem: TFloriaFTMLItem);
    procedure ReleaseDocument();
    procedure RemoveDocumentIds();
    function  DocumentHasRuntimeClosure(): Boolean;
    procedure ReleaseObjects(AObjects: TList<TObject>);
    procedure ReleaseEscapedDocuments();
  public
    constructor Create(AContext: TFloriaJSContext = nil);
    destructor Destroy(); override;

    { IFloriaFTMLEngineContext Implementation }
    function GetVM(): TFloriaJSVM;
    function GetCompiler(): TFloriaJSCompiler;

    { IFloriaFTMLDynamicHost Implementation }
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

    { Component Type Registration & Import Loaders }
    procedure RegisterComponentType(const ATypeName: string; AClass: TFloriaFTMLItemClass);
    function  CreateItem(const ATypeName: string): TFloriaFTMLItem;
    procedure SetModuleLoader(ALoader: TFloriaJSModuleLoader);
    procedure SetDirectoryLister(ALister: TFloriaFTMLDirectoryLister);

    { Loading & Instantiation }
    function  LoadString(const AFTMLSource: string; const ASourceName: string = ''): TFloriaFTMLItem;
    function  LoadFile(const AFileName: string): TFloriaFTMLItem;

    { Item Lookup & Script Execution }
    function  FindItemById(const AId: string): TFloriaFTMLItem;
    function  Evaluate(const AScript: string): TFloriaJSValue;
    procedure ReleaseValue(const AValue: TFloriaJSValue);
    function  HasErrors(): Boolean;

    { Event-loop Timer & Animation Pumping }
    procedure Tick(ADeltaMs: Float64);
    function  HasActiveAnimations(): Boolean;
    function  HasActiveTimers(): Boolean;
    function  HasActiveWork(): Boolean;
    function  NextTickDelayMS(): Int32;

    property JSContext: TFloriaJSContext read FContext;
    property BindingManager: TFloriaFTMLBindingManager read FBindingManager;
    property Root: TFloriaFTMLItem read FRootItem;
    property LastError: string read FLastError;
    property OnItemInserted: TFloriaFTMLItemNotifyEvent read FOnItemInserted write FOnItemInserted;
    property OnItemRemoving: TFloriaFTMLItemNotifyEvent read FOnItemRemoving write FOnItemRemoving;
    property OnRequestRelayout: TFloriaFTMLItemEvent read FOnRequestRelayout write FOnRequestRelayout;
    property OnTickUpdated: TNotifyEvent read FOnTickUpdated write FOnTickUpdated;
  end;

implementation

{ TFloriaFTMLTemplate }

constructor TFloriaFTMLTemplate.Create(const ATypeName, ASourcePath: string;
  AAST: TFloriaFTMLComponent);
begin
  inherited Create();
  TypeName := ATypeName;
  SourcePath := ASourcePath;
  AST := AAST;
  ScopeEnv := nil;
  LocalTemplates := TStringList.Create();
  LocalTemplates.CaseSensitive := False;
end;

destructor TFloriaFTMLTemplate.Destroy();
begin
  LocalTemplates := nil;
  inherited Destroy();
end;

{ TFloriaFTMLSignalInvoker }

constructor TFloriaFTMLSignalInvoker.Create(ATargetItem: TFloriaFTMLItem;
  const ASignalName: string);
begin
  inherited Create();
  TargetItem := ATargetItem;
  SignalName := ASignalName;
end;

function TFloriaFTMLSignalInvoker.Invoke(const AArgs: array of TFloriaJSValue;
  AThis: TFloriaJSValue): TFloriaJSValue;
begin
  if TargetItem <> nil then
    Result := TargetItem.EmitSignal(SignalName, AArgs)
  else
    Result := JSMakeUndefined();
end;

{ TFloriaFTMLEngine }

constructor TFloriaFTMLEngine.Create(AContext: TFloriaJSContext);
begin
  inherited Create();
  if AContext <> nil then
  begin
    FContext := AContext;
    FOwnsContext := False;
  end
  else
  begin
    FContext := TFloriaJSContext.Create(nil);
    FOwnsContext := True;
  end;

  FBindingManager := TFloriaFTMLBindingManager.Create(FContext.VM, FContext.Compiler);
  FRootItem := nil;
  FRootAST := nil;
  FRootEnv := nil;
  FLastError := '';
  FSourcePath := '';
  FCustomLoader := nil;
  FDirectoryLister := nil;
  FInstalledContextLoader := False;
  FPreviousContextLoader := nil;

  FRegistry := TDictionary<string, Pointer>.Create();

  FItemsById := TStringList.Create();
  FItemsById.CaseSensitive := True;

  FDocumentObjects := TList<TObject>.Create();
  FEscapedObjects := TList<TObject>.Create();
  FEscapedASTs := TList<TObject>.Create();
  FDocumentEscaped := False;

  FTemplateList := TList<TFloriaFTMLTemplate>.Create();
  FTemplateASTs := TList<TObject>.Create();
  FTemplateCache := TStringList.Create();
  FTemplateCache.CaseSensitive := True;
  FRootTemplates := TStringList.Create();
  FRootTemplates.CaseSensitive := False;
  FActiveImports := TStringList.Create();
  FActiveImports.CaseSensitive := True;

  // Register standard built-in FTML components
  RegisterComponentType('Item', TFloriaFTMLItem);
  RegisterComponentType('Container', TFloriaFTMLContainer);
  RegisterComponentType('Rectangle', TFloriaFTMLRectangle);
  RegisterComponentType('Panel', TFloriaFTMLPanel);
  RegisterComponentType('Card', TFloriaFTMLPanel);
  RegisterComponentType('Text', TFloriaFTMLText);
  RegisterComponentType('Button', TFloriaFTMLButton);
  RegisterComponentType('TextInput', TFloriaFTMLTextInput);
  RegisterComponentType('Column', TFloriaFTMLColumn);
  RegisterComponentType('Row', TFloriaFTMLRow);
  RegisterComponentType('FlexBox', TFloriaFTMLFlexBox);
  RegisterComponentType('Grid', TFloriaFTMLGrid);
  RegisterComponentType('Component', TFloriaFTMLComponentItem);
  RegisterComponentType('Loader', TFloriaFTMLLoaderItem);
  RegisterComponentType('ListModel', TFloriaFTMLListModel);
  RegisterComponentType('ListElement', TFloriaFTMLItem);
  RegisterComponentType('Repeater', TFloriaFTMLRepeaterItem);
  RegisterComponentType('ListView', TFloriaFTMLRepeaterItem);
  RegisterComponentType('Timer', TFloriaFTMLTimerItem);
  RegisterComponentType('NumberAnimation', TFloriaFTMLAnimationItem);
  RegisterComponentType('ColorAnimation', TFloriaFTMLAnimationItem);
  RegisterComponentType('PauseAnimation', TFloriaFTMLAnimationItem);
  RegisterComponentType('SequentialAnimation', TFloriaFTMLAnimationItem);
  RegisterComponentType('ParallelAnimation', TFloriaFTMLAnimationItem);
  RegisterComponentType('Behavior', TFloriaFTMLBehaviorItem);
  RegisterComponentType('PropertyChanges', TFloriaFTMLPropertyChanges);
  RegisterComponentType('State', TFloriaFTMLStateItem);
  RegisterComponentType('Transition', TFloriaFTMLTransitionItem);
  RegisterComponentType('Connections', TFloriaFTMLConnectionsItem);
  RegisterComponentType('Binding', TFloriaFTMLBindingItem);
  FLiveNotifications := False;
end;

destructor TFloriaFTMLEngine.Destroy();
begin
  RestoreContextLoader();

  { Release the live document first: bindings reference AST nodes and target
    items, so they must be destroyed while both are still valid. }
  ReleaseDocument();

  { The documents a runtime closure still refers to are kept alive until the
    engine goes away. They are released before the runtime, because their
    objects hold references to values of the runtime. }
  ReleaseEscapedDocuments();

  if FRootAST <> nil then
    FRootAST := nil;

  if FBindingManager <> nil then
    FBindingManager := nil;

  if FOwnsContext and (FContext <> nil) then
    FContext := nil;

  FActiveImports := nil;
  FRootTemplates := nil;
  FTemplateCache := nil;
  FTemplateASTs := nil;
  FTemplateList := nil;

  if FRegistry <> nil then
    FRegistry := nil;

  if FItemsById <> nil then
    FItemsById := nil;

  if FDocumentObjects <> nil then
    FDocumentObjects := nil;

  if FEscapedObjects <> nil then
    FEscapedObjects := nil;

  if FEscapedASTs <> nil then
    FEscapedASTs := nil;

  inherited Destroy();
end;

function TFloriaFTMLEngine.GetVM(): TFloriaJSVM;
begin
  if FContext <> nil then
    Result := FContext.VM
  else
    Result := nil;
end;

function TFloriaFTMLEngine.GetCompiler(): TFloriaJSCompiler;
begin
  if FContext <> nil then
    Result := FContext.Compiler
  else
    Result := nil;
end;

procedure TFloriaFTMLEngine.RegisterComponentType(const ATypeName: string; AClass: TFloriaFTMLItemClass);
begin
  if (ATypeName <> '') and (AClass <> nil) and (FRegistry <> nil) then
    FRegistry[LowerCase(ATypeName)] := Pointer(AClass);
end;

function TFloriaFTMLEngine.CreateItem(const ATypeName: string): TFloriaFTMLItem;
var
  rawClass: Pointer;
  itemClass: TFloriaFTMLItemClass;
begin
  itemClass := TFloriaFTMLItem;
  if FRegistry <> nil then
  begin
    if FRegistry.TryGetValue(LowerCase(ATypeName), rawClass) then
      itemClass := TFloriaFTMLItemClass(rawClass)
    else
      itemClass := TFloriaFTMLItem;
  end;

  Result := itemClass.CreateItem(ATypeName, Self);
  if FContext <> nil then
  begin
    { The item belongs to the document, not to the heap, so the heap only
      keeps track of it without ever reclaiming it on its own. }
    FContext.Heap.Track(Result, False);
    Result.RememberHeap(FContext.Heap);
  end;
  Result.BindingManager := FBindingManager;

  { The item belongs to the current document: it is released again when the
    document is unloaded instead of being retained by the shared JS heap. }
  if FDocumentObjects <> nil then
    FDocumentObjects.Add(Result);
end;

procedure TFloriaFTMLEngine.SetModuleLoader(ALoader: TFloriaJSModuleLoader);
begin
  FCustomLoader := ALoader;
end;

procedure TFloriaFTMLEngine.SetDirectoryLister(ALister: TFloriaFTMLDirectoryLister);
begin
  FDirectoryLister := ALister;
end;

function IsAbsoluteFilePath(const APath: string): Boolean;
begin
  Result := False;
  if Length(APath) = 0 then Exit;
  if (APath[0] = Ord('/')) or (APath[0] = Ord('\')) then
    Exit(True);
  if (Length(APath) >= 2) and (APath[1] = Ord(':')) then
    Exit(True);
end;

function TFloriaFTMLEngine.ResolveResource(const ASpecifier, AReferrer: string;
  out ASource, AResolvedName: string): Boolean;
var
  baseDir, cand: string;
  sl: TStringList;
begin
  Result := False;
  ASource := '';
  AResolvedName := '';
  if ASpecifier = '' then Exit;

  if Assigned(FCustomLoader) and FCustomLoader(ASpecifier, AReferrer, ASource, AResolvedName) then
    Exit(True);

  if Assigned(FPreviousContextLoader) and
     FPreviousContextLoader(ASpecifier, AReferrer, ASource, AResolvedName) then
    Exit(True);

  if AReferrer <> '' then
    baseDir := ExtractFilePath(AReferrer)
  else if FSourcePath <> '' then
    baseDir := ExtractFilePath(FSourcePath)
  else
    baseDir := '';
  if baseDir = '' then
    baseDir := IncludeTrailingPathDelimiter(GetCurrentDir());

  if IsAbsoluteFilePath(ASpecifier) then
    cand := ExpandFileName(ASpecifier)
  else
    cand := ExpandFileName(IncludeTrailingPathDelimiter(baseDir) + ASpecifier);

  if FileExists(cand) and (not DirectoryExists(cand)) then
  begin
    sl := TStringList.Create();
    try
      sl.LoadFromFile(cand);
      ASource := sl.Text;
    finally
      sl := nil;
    end;
    AResolvedName := cand;
    Exit(True);
  end;
end;

function TFloriaFTMLEngine.ResolveModuleForContext(const ASpecifier, AReferrer: string;
  out ASource, AResolvedName: string): Boolean;
var
  effReferrer: string;
begin
  effReferrer := AReferrer;
  if effReferrer = '' then
    effReferrer := FSourcePath;
  Result := ResolveResource(ASpecifier, effReferrer, ASource, AResolvedName);
end;

function TFloriaFTMLEngine.ResolveDirectory(const ASpecifier, AReferrer: string;
  AFilePaths: TStringList; out AResolvedDir: string): Boolean;
var
  baseDir, dirPath: string;
  entries: TList<TDirEntry>;
  i: Int32;
begin
  Result := False;
  AResolvedDir := '';
  if (ASpecifier = '') or (AFilePaths = nil) then Exit;
  AFilePaths.Clear();

  if Assigned(FDirectoryLister) and FDirectoryLister(ASpecifier, AReferrer, AFilePaths, AResolvedDir) then
    Exit(True);

  if AReferrer <> '' then
    baseDir := ExtractFilePath(AReferrer)
  else if FSourcePath <> '' then
    baseDir := ExtractFilePath(FSourcePath)
  else
    baseDir := '';
  if baseDir = '' then
    baseDir := IncludeTrailingPathDelimiter(GetCurrentDir());

  if IsAbsoluteFilePath(ASpecifier) then
    dirPath := ExpandFileName(ASpecifier)
  else
    dirPath := ExpandFileName(IncludeTrailingPathDelimiter(baseDir) + ASpecifier);

  if DirectoryExists(dirPath) then
  begin
    AResolvedDir := IncludeTrailingPathDelimiter(dirPath);
    entries := ListDirectory(dirPath);
    for i := 0 to entries.Count - 1 do
    begin
      if (entries[i].Kind = fkFile) and MatchGlob(entries[i].Name, '*.ftml') then
        AFilePaths.Add(AResolvedDir + entries[i].Name);
    end;
    Exit(True);
  end;
end;

procedure TFloriaFTMLEngine.InstallContextLoader();
begin
  if (FContext <> nil) and (FContext.ModuleRegistry <> nil) and (not FInstalledContextLoader) then
  begin
    FPreviousContextLoader := FContext.ModuleRegistry.Loader;
    FContext.ModuleRegistry.Loader := @ResolveModuleForContext;
    FInstalledContextLoader := True;
  end;
end;

procedure TFloriaFTMLEngine.RestoreContextLoader();
var
  expectedLoader: TFloriaJSModuleLoader;
begin
  if FInstalledContextLoader and (FContext <> nil) and (FContext.ModuleRegistry <> nil) then
  begin
    expectedLoader := @ResolveModuleForContext;
    if FContext.ModuleRegistry.Loader = expectedLoader then
      FContext.ModuleRegistry.Loader := FPreviousContextLoader;
    FInstalledContextLoader := False;
    FPreviousContextLoader := nil;
  end;
end;

function TFloriaFTMLEngine.LoadTemplate(const ASpecifier, AReferrer, ARegisterName: string;
  ATargetTemplates: TStringList): Boolean;
var
  src, resolvedName, dirPath, regName, fileBase: string;
  dirFiles: TStringList;
  parser: TFloriaFTMLParser;
  tmplAST: TFloriaFTMLComponent;
  tmpl: TFloriaFTMLTemplate;
  cacheIdx, i: Int32;
begin
  Result := False;
  src := '';
  resolvedName := '';

  if not ResolveResource(ASpecifier, AReferrer, src, resolvedName) then
  begin
    if (ExtractFileExt(ASpecifier) = '') and
       ResolveResource(ASpecifier + '.ftml', AReferrer, src, resolvedName) then
    begin
      { resolved via .ftml extension fallback }
    end
    else
    begin
      dirFiles := TStringList.Create();
      try
        if ResolveDirectory(ASpecifier, AReferrer, dirFiles, dirPath) then
        begin
          for i := 0 to dirFiles.Count - 1 do
          begin
            fileBase := ChangeFileExt(ExtractFileName(dirFiles[i]), '');
            if fileBase = '' then Continue;
            if ARegisterName <> '' then
              regName := ARegisterName + '.' + fileBase
            else
              regName := fileBase;
            if not LoadTemplate(dirFiles[i], AReferrer, regName, ATargetTemplates) then
              Exit(False);
          end;
          Exit(True);
        end;
      finally
        dirFiles := nil;
      end;

      FLastError := 'Cannot resolve FTML import: ' + ASpecifier;
      Exit(False);
    end;
  end;

  regName := ARegisterName;
  if regName = '' then
    regName := ChangeFileExt(ExtractFileName(resolvedName), '');

  if FActiveImports.IndexOf(resolvedName) >= 0 then
  begin
    FLastError := 'Circular FTML import detected: ' + resolvedName;
    Exit(False);
  end;

  cacheIdx := FTemplateCache.IndexOf(resolvedName);
  if cacheIdx >= 0 then
  begin
    tmpl := TFloriaFTMLTemplate(FTemplateCache.Objects[cacheIdx]);
    if ATargetTemplates <> nil then
      ATargetTemplates.AddObject(regName, tmpl);
    Exit(True);
  end;

  parser := TFloriaFTMLParser.Create(src);
  try
    tmplAST := parser.ParseFTMLComponent();
    if parser.HasErrors() or (tmplAST = nil) then
    begin
      if parser.GetErrorCount() > 0 then
        FLastError := resolvedName + ': ' + parser.GetError(0)
      else
        FLastError := 'Failed to parse FTML component: ' + resolvedName;
      if tmplAST <> nil then
        tmplAST := nil;
      Exit(False);
    end;
  finally
    parser := nil;
  end;

  FTemplateASTs.Add(tmplAST);
  tmpl := TFloriaFTMLTemplate.Create(regName, resolvedName, tmplAST);
  FTemplateList.Add(tmpl);
  FTemplateCache.AddObject(resolvedName, tmpl);

  tmpl.ScopeEnv := TFloriaJSEnvironment.Create(FContext.GlobalEnv);
  if FContext <> nil then
    FContext.Heap.TrackEnvironment(tmpl.ScopeEnv);
  if FDocumentObjects <> nil then
    FDocumentObjects.Add(tmpl.ScopeEnv);

  FActiveImports.Add(resolvedName);
  try
    if not PrepareDocumentScope(tmplAST, resolvedName, tmpl.ScopeEnv, tmpl.LocalTemplates) then
      Exit(False);
  finally
    i := FActiveImports.IndexOf(resolvedName);
    if i >= 0 then
      FActiveImports.Delete(i);
  end;

  if ATargetTemplates <> nil then
    ATargetTemplates.AddObject(regName, tmpl);
  Result := True;
end;

function TFloriaFTMLEngine.PrepareDocumentScope(AAST: TFloriaFTMLComponent;
  const ASourcePath: string; ATargetEnv: TFloriaJSEnvironment;
  ALocalTemplates: TStringList): Boolean;
var
  i: Int32;
  jsDecl: TFloriaJSImportDecl;
  ftmlImp: TFloriaFTMLImportEntry;
  errMsg: string;
begin
  Result := True;
  if AAST = nil then Exit;

  for i := 0 to AAST.GetJSImportCount() - 1 do
  begin
    jsDecl := AAST.GetJSImport(i);
    if not FContext.LoadAndBindModuleImport(jsDecl, ATargetEnv, ASourcePath, errMsg) then
    begin
      FLastError := errMsg;
      Exit(False);
    end;
  end;

  for i := 0 to AAST.GetFTMLImportCount() - 1 do
  begin
    ftmlImp := AAST.GetFTMLImport(i);
    if not LoadTemplate(ftmlImp.Specifier, ASourcePath, ftmlImp.Alias, ALocalTemplates) then
      Exit(False);
  end;
end;

procedure TFloriaFTMLEngine.AppendBindPair(var APairs: TFloriaFTMLBindPairList;
  AItem: TFloriaFTMLItem; ATemplateAST: TFloriaFTMLComponent;
  ATemplateEnv: TFloriaJSEnvironment; ACallerAST: TFloriaFTMLComponent;
  ACallerEnv: TFloriaJSEnvironment);
var
  n: Int32;
begin
  n := Length(APairs);
  SetLength(APairs, n + 1);
  APairs[n].Item := AItem;
  APairs[n].TemplateAST := ATemplateAST;
  APairs[n].TemplateEnv := ATemplateEnv;
  APairs[n].CallerAST := ACallerAST;
  APairs[n].CallerEnv := ACallerEnv;
end;

procedure TFloriaFTMLEngine.BindComponentFunctionsAndSignals(AAST: TFloriaFTMLComponent;
  AItem: TFloriaFTMLItem; AScopeEnv: TFloriaJSEnvironment);
var
  i: Int32;
  fnDecl: TFloriaJSFunctionDecl;
  fnCode: TFloriaJSBytecode;
  fnObj: TFloriaJSFunction;
  sigDecl: TFloriaFTMLSignalDecl;
  sigInvoker: TFloriaFTMLSignalInvoker;
  sigFnVal: TFloriaJSValue;
begin
  if (AAST = nil) or (AItem = nil) then Exit;

  for i := 0 to AAST.GetSignalDeclCount() - 1 do
  begin
    sigDecl := AAST.GetSignalDecl(i);
    if sigDecl.SignalName <> '' then
    begin
      AItem.RegisterSignalDecl(sigDecl.SignalName, sigDecl.ParamNames);
      if (FContext <> nil) and (FContext.Heap <> nil) then
      begin
        sigInvoker := TFloriaFTMLSignalInvoker.Create(AItem, sigDecl.SignalName);
        sigFnVal := JSMakeObject(FContext.Heap.NewNativeMethod(sigDecl.SignalName, @sigInvoker.Invoke));
        if FDocumentObjects <> nil then
        begin
          FDocumentObjects.Add(sigInvoker);
          FDocumentObjects.Add(sigFnVal.ObjVal);
        end;
        if AScopeEnv <> nil then
          AScopeEnv.Define(sigDecl.SignalName, sigFnVal);
        AItem.SetProperty(sigDecl.SignalName, sigFnVal);
      end;
    end;
  end;

  for i := 0 to AAST.GetFunctionCount() - 1 do
  begin
    fnDecl := AAST.GetFunction(i);
    if fnDecl <> nil then
    begin
      if (FContext <> nil) and (FContext.Compiler <> nil) then
      begin
        fnCode := FContext.Compiler.CompileFunctionBody(fnDecl.Name, fnDecl.Parameters, fnDecl.Body);
        fnObj := FContext.Heap.NewBytecodeFunction(fnDecl.Name, fnCode, AScopeEnv);
        fnCode.Release();
        if FDocumentObjects <> nil then
          FDocumentObjects.Add(fnObj);
        if AScopeEnv <> nil then
          AScopeEnv.Define(fnDecl.Name, JSMakeObject(fnObj));
        AItem.SetProperty(fnDecl.Name, JSMakeObject(fnObj));
      end;
    end;
  end;

  for i := 0 to AAST.GetSignalCount() - 1 do
    AItem.AddSignalHandler(AAST.GetSignalName(i), AAST.GetSignalHandler(i), AScopeEnv);
end;

procedure PredeclareComponentProperties(AAST: TFloriaFTMLComponent; AItem: TFloriaFTMLItem);
var
  k: Int32;
  spec: TFloriaFTMLProperty;
begin
  if (AAST = nil) or (AItem = nil) then Exit;
  for k := 0 to AAST.GetPropertyCount() - 1 do
  begin
    spec := AAST.GetPropertySpec(k);
    if (spec.Name <> '') and (Copy(spec.Name, 0, 8) <> 'anchors.') and
       (Copy(spec.Name, 0, 7) <> 'Layout.') then
    begin
      if AItem.FindPropertyIndex(spec.Name) < 0 then
        AItem.DefineProperty(spec.Name, JSMakeUndefined());
      if (spec.PropType <> '') and (not (fpfAlias in spec.Flags)) then
        AItem.SetPropertyType(spec.Name, spec.PropType);
    end;
  end;
end;

function ResolveAliasTargetItem(const AAliasItemName: string; AItem: TFloriaFTMLItem;
  AScopeEnv: TFloriaJSEnvironment): TFloriaFTMLItem;
var
  v: TFloriaJSValue;
begin
  if AAliasItemName = '' then
    Exit(AItem);
  if (AScopeEnv <> nil) and AScopeEnv.Get(AAliasItemName, v) and
     v.IsObject() and (v.ObjVal is TFloriaFTMLItem) then
    Exit(TFloriaFTMLItem(v.ObjVal));
  if AItem <> nil then
    Exit(AItem.FindById(AAliasItemName));
  Result := nil;
end;

procedure ResolveDefaultChildTarget(AAST: TFloriaFTMLComponent; AItem: TFloriaFTMLItem;
  AScopeEnv: TFloriaJSEnvironment);
var
  k: Int32;
  spec: TFloriaFTMLProperty;
  targetItem: TFloriaFTMLItem;
begin
  if (AAST = nil) or (AItem = nil) then Exit;
  for k := 0 to AAST.GetPropertyCount() - 1 do
  begin
    spec := AAST.GetPropertySpec(k);
    if fpfDefault in spec.Flags then
    begin
      if fpfAlias in spec.Flags then
      begin
        targetItem := ResolveAliasTargetItem(spec.AliasTargetItem, AItem, AScopeEnv);
        if targetItem <> nil then
        begin
          if (spec.AliasTargetProp <> 'children') and (spec.AliasTargetProp <> '') and
             (spec.AliasTargetProp <> spec.Name) then
          begin
            { e.g. alias pointing to a sub-item property or sub-item id }
            if targetItem.FindById(spec.AliasTargetProp) <> nil then
              targetItem := targetItem.FindById(spec.AliasTargetProp);
          end;
          AItem.DefaultChildTarget := targetItem;
        end;
      end;
    end;
  end;
end;

function TFloriaFTMLEngine.InstantiateNode(AAST: TFloriaFTMLComponent;
  AParentItem: TFloriaFTMLItem; AParentEnv: TFloriaJSEnvironment;
  ATemplateMap: TStringList; AFileScopeEnv: TFloriaJSEnvironment;
  AIsDocRoot: Boolean; var ABindPairs: TFloriaFTMLBindPairList;
  const ACurrentPath: string; AInsertIndex: Int32): TFloriaFTMLItem;
var
  item, childTarget: TFloriaFTMLItem;
  itemEnv, tmplInstanceEnv, callerScopeEnv: TFloriaJSEnvironment;
  childAST: TFloriaFTMLComponent;
  tmplIdx, i: Int32;
  tmpl: TFloriaFTMLTemplate;
begin
  tmplIdx := -1;
  if ATemplateMap <> nil then
    tmplIdx := ATemplateMap.IndexOf(AAST.ComponentType);

  if tmplIdx >= 0 then
  begin
    tmpl := TFloriaFTMLTemplate(ATemplateMap.Objects[tmplIdx]);
    tmplInstanceEnv := TFloriaJSEnvironment.Create(tmpl.ScopeEnv);
    if FContext <> nil then
      FContext.Heap.TrackEnvironment(tmplInstanceEnv);
    if FDocumentObjects <> nil then
      FDocumentObjects.Add(tmplInstanceEnv);

    item := InstantiateNode(tmpl.AST, AParentItem, tmplInstanceEnv,
      tmpl.LocalTemplates, tmplInstanceEnv, False, ABindPairs,
      tmpl.SourcePath, AInsertIndex);
    item.IsTemplateInternal := not AIsDocRoot;
    ResolveDefaultChildTarget(tmpl.AST, item, tmplInstanceEnv);

    if AAST.Id <> '' then
    begin
      item.Id := AAST.Id;
      if AFileScopeEnv <> nil then
        AFileScopeEnv.Define(AAST.Id, JSMakeObject(item), True);
      if AIsDocRoot then
      begin
        if FRootEnv <> nil then
          FRootEnv.Define(AAST.Id, JSMakeObject(item), True);
        if FContext <> nil then
          FContext.GlobalEnv.Define(AAST.Id, JSMakeObject(item), True);
        if FItemsById <> nil then
          FItemsById.AddObject(AAST.Id, item);
      end;
    end;

    callerScopeEnv := TFloriaJSEnvironment.Create(AParentEnv);
    callerScopeEnv.DelegateObject := item;
    if FContext <> nil then
      FContext.Heap.TrackEnvironment(callerScopeEnv);
    if FDocumentObjects <> nil then
      FDocumentObjects.Add(callerScopeEnv);

    BindComponentFunctionsAndSignals(AAST, item, callerScopeEnv);
    PredeclareComponentProperties(AAST, item);
    AppendBindPair(ABindPairs, item, nil, nil, AAST, callerScopeEnv);

    childTarget := item.DefaultChildTarget;
    if childTarget = nil then
      childTarget := item;
    for i := 0 to AAST.GetChildCount() - 1 do
    begin
      childAST := AAST.GetChild(i);
      InstantiateNode(childAST, childTarget, callerScopeEnv, ATemplateMap,
        AFileScopeEnv, AIsDocRoot, ABindPairs, ACurrentPath, -1);
    end;

    Exit(item);
  end;

  item := CreateItem(AAST.ComponentType);
  item.Id := AAST.Id;
  item.IsTemplateInternal := not AIsDocRoot;
  if item is TFloriaFTMLLoaderItem then
  begin
    if ACurrentPath <> '' then
      TFloriaFTMLLoaderItem(item).SourceReferrer := ACurrentPath
    else
      TFloriaFTMLLoaderItem(item).SourceReferrer := FSourcePath;
  end;

  itemEnv := TFloriaJSEnvironment.Create(AParentEnv);
  itemEnv.DelegateObject := item;
  item.Env := itemEnv;
  if FContext <> nil then
    FContext.Heap.TrackEnvironment(itemEnv);
  if FDocumentObjects <> nil then
    FDocumentObjects.Add(itemEnv);

  if AAST.Id <> '' then
  begin
    if AFileScopeEnv <> nil then
      AFileScopeEnv.Define(AAST.Id, JSMakeObject(item), True);
    if AIsDocRoot then
    begin
      if FRootEnv <> nil then
        FRootEnv.Define(AAST.Id, JSMakeObject(item), True);
      if FContext <> nil then
        FContext.GlobalEnv.Define(AAST.Id, JSMakeObject(item), True);
      if FItemsById <> nil then
        FItemsById.AddObject(AAST.Id, item);
    end;
  end;

  BindComponentFunctionsAndSignals(AAST, item, itemEnv);
  if item is TFloriaFTMLPropertyChanges then
    TFloriaFTMLPropertyChanges(item).CaptureChanges(AAST, itemEnv)
  else
    PredeclareComponentProperties(AAST, item);

  if AParentItem <> nil then
  begin
    if AInsertIndex >= 0 then
      AParentItem.InsertChild(AInsertIndex, item)
    else
      AParentItem.AddChild(item);
  end;

  AppendBindPair(ABindPairs, item, AAST, itemEnv, nil, nil);

  if item is TFloriaFTMLComponentItem then
  begin
    if AAST.GetChildCount() > 0 then
      TFloriaFTMLComponentItem(item).CaptureDefinition(
        AAST.GetChild(0), itemEnv, ATemplateMap, AFileScopeEnv);
  end
  else if item is TFloriaFTMLRepeaterItem then
  begin
    if AAST.GetChildCount() > 0 then
      TFloriaFTMLRepeaterItem(item).CaptureDelegate(
        AAST.GetChild(0), itemEnv, ATemplateMap, AFileScopeEnv);
  end
  else
  begin
    for i := 0 to AAST.GetChildCount() - 1 do
    begin
      childAST := AAST.GetChild(i);
      InstantiateNode(childAST, item, itemEnv, ATemplateMap,
        AFileScopeEnv, AIsDocRoot, ABindPairs, ACurrentPath, -1);
    end;
  end;

  Result := item;
end;

function TFloriaFTMLEngine.InstantiateItem(AAST: TFloriaFTMLComponent; AParentItem: TFloriaFTMLItem;
  AParentEnv: TFloriaJSEnvironment): TFloriaFTMLItem;
var
  pairs: TFloriaFTMLBindPairList;
begin
  SetLength(pairs, 0);
  Result := InstantiateNode(AAST, AParentItem, AParentEnv, FRootTemplates,
    FRootEnv, True, pairs, FSourcePath, -1);
end;

procedure TFloriaFTMLEngine.ApplyComponentProperties(AAST: TFloriaFTMLComponent;
  AItem: TFloriaFTMLItem; AScopeEnv: TFloriaJSEnvironment;
  ASkipAST: TFloriaFTMLComponent);
var
  i: Int32;
  propName: string;
  propExpr: TFloriaJSExprNode;
  litVal: TFloriaJSValue;
  binding: TFloriaFTMLBinding;
  code: TFloriaJSBytecode;
begin
  if (AAST = nil) or (AItem = nil) then Exit;

  for i := 0 to AAST.GetPropertyCount() - 1 do
  begin
    propName := AAST.GetPropertyName(i);
    propExpr := AAST.GetPropertyExpr(i);
    if (propName = '') or (propExpr = nil) then Continue;
    if (ASkipAST <> nil) and ASkipAST.HasPropertyName(propName) then Continue;

    if propExpr is TFloriaJSLiteralExpr then
    begin
      code := FContext.Compiler.CompileExpression(propExpr);
      try
        litVal := FContext.VM.Execute(code, AScopeEnv);
        AItem.SetProperty(propName, litVal);
      finally
        code.Release();
      end;
    end
    else
    begin
      binding := FBindingManager.CreateBinding(AItem, propName, propExpr, AScopeEnv);
      binding.Evaluate();
    end;
  end;
end;

function PropertyOverriddenLater(const APairs: TFloriaFTMLBindPairList;
  AFromIdx: Int32; AItem: TFloriaFTMLItem; const APropName: string): Boolean;
var
  j: Int32;
begin
  for j := AFromIdx + 1 to High(APairs) do
  begin
    if APairs[j].Item <> AItem then Continue;
    if (APairs[j].TemplateAST <> nil) and APairs[j].TemplateAST.HasPropertyName(APropName) then
      Exit(True);
    if (APairs[j].CallerAST <> nil) and APairs[j].CallerAST.HasPropertyName(APropName) then
      Exit(True);
  end;
  Result := False;
end;

function TFloriaFTMLEngine.SetupBindingsFromPairs(const APairs: TFloriaFTMLBindPairList): Boolean;
var
  i, pIdx: Int32;
  astNode: TFloriaFTMLComponent;
  scopeEnv: TFloriaJSEnvironment;
  propSpec: TFloriaFTMLProperty;
  propName: string;
  propExpr: TFloriaJSExprNode;
  litVal: TFloriaJSValue;
  binding: TFloriaFTMLBinding;
  code: TFloriaJSBytecode;
  targetItem: TFloriaFTMLItem;
begin
  Result := True;

  { Pass 1: wire property aliases & validate required properties before
    initializing expressions so callers overriding aliases target the child directly. }
  for i := 0 to High(APairs) do
  begin
    if APairs[i].TemplateAST <> nil then
    begin
      astNode := APairs[i].TemplateAST;
      scopeEnv := APairs[i].TemplateEnv;
    end
    else
    begin
      astNode := APairs[i].CallerAST;
      scopeEnv := APairs[i].CallerEnv;
    end;
    if (astNode = nil) or (APairs[i].Item = nil) then Continue;

    for pIdx := 0 to astNode.GetPropertyCount() - 1 do
    begin
      propSpec := astNode.GetPropertySpec(pIdx);
      if propSpec.Name = '' then Continue;

      if fpfAlias in propSpec.Flags then
      begin
        targetItem := ResolveAliasTargetItem(propSpec.AliasTargetItem, APairs[i].Item, scopeEnv);
        if targetItem = nil then
        begin
          FLastError := 'Unresolved alias target "' + propSpec.AliasTargetItem +
            '" for property "' + propSpec.Name + '" on ' + astNode.ComponentType;
          Exit(False);
        end;
        APairs[i].Item.ConfigureAliasProperty(propSpec.Name, targetItem, propSpec.AliasTargetProp);
        if fpfDefault in propSpec.Flags then
          APairs[i].Item.DefaultChildTarget := targetItem;
      end;

      if (fpfRequired in propSpec.Flags) and (propSpec.Expression = nil) and
         (not PropertyOverriddenLater(APairs, i, APairs[i].Item, propSpec.Name)) then
      begin
        FLastError := 'Missing required property "' + propSpec.Name +
          '" on component ' + astNode.ComponentType;
        Exit(False);
      end;
    end;
  end;

  { Pass 2: evaluate literals and install reactive property bindings }
  for i := 0 to High(APairs) do
  begin
    if APairs[i].TemplateAST <> nil then
    begin
      astNode := APairs[i].TemplateAST;
      scopeEnv := APairs[i].TemplateEnv;
    end
    else
    begin
      astNode := APairs[i].CallerAST;
      scopeEnv := APairs[i].CallerEnv;
    end;
    if (astNode = nil) or (APairs[i].Item = nil) then Continue;

    for pIdx := 0 to astNode.GetPropertyCount() - 1 do
    begin
      propSpec := astNode.GetPropertySpec(pIdx);
      propName := propSpec.Name;
      propExpr := propSpec.Expression;
      if (propName = '') or (fpfAlias in propSpec.Flags) or (propExpr = nil) then Continue;
      if (APairs[i].Item is TFloriaFTMLPropertyChanges) and
         (propName <> 'target') and (propName <> 'explicit') and
         (propName <> 'restoreEntryValues') then Continue;
      if PropertyOverriddenLater(APairs, i, APairs[i].Item, propName) then Continue;

      if propExpr is TFloriaJSLiteralExpr then
      begin
        code := FContext.Compiler.CompileExpression(propExpr);
        try
          litVal := FContext.VM.Execute(code, scopeEnv);
          APairs[i].Item.SetProperty(propName, litVal);
        finally
          code.Release();
        end;
      end
      else
      begin
        binding := FBindingManager.CreateBinding(APairs[i].Item, propName, propExpr, scopeEnv);
        binding.Evaluate();
      end;
    end;
  end;

  { Pass 3: enforce readonly flags after initial expression evaluation }
  for i := 0 to High(APairs) do
  begin
    if APairs[i].TemplateAST <> nil then
      astNode := APairs[i].TemplateAST
    else
      astNode := APairs[i].CallerAST;
    if (astNode = nil) or (APairs[i].Item = nil) then Continue;

    for pIdx := 0 to astNode.GetPropertyCount() - 1 do
    begin
      propSpec := astNode.GetPropertySpec(pIdx);
      if (fpfReadOnly in propSpec.Flags) and (propSpec.Name <> '') then
        APairs[i].Item.SetPropertyReadOnly(propSpec.Name, True);
    end;
  end;
end;

procedure TFloriaFTMLEngine.SetupItemBindings(AAST: TFloriaFTMLComponent; AItem: TFloriaFTMLItem);
var
  i: Int32;
  childAST: TFloriaFTMLComponent;
  childItem: TFloriaFTMLItem;
begin
  if (AAST = nil) or (AItem = nil) then Exit;
  ApplyComponentProperties(AAST, AItem, AItem.Env, nil);
  for i := 0 to AAST.GetChildCount() - 1 do
  begin
    childAST := AAST.GetChild(i);
    childItem := AItem.GetChild(i);
    if (childAST <> nil) and (childItem <> nil) then
      SetupItemBindings(childAST, childItem);
  end;
end;

procedure RelayoutAll(AItem: TFloriaFTMLItem); forward;

procedure TFloriaFTMLEngine.HarvestListModels(AItem: TFloriaFTMLItem);
var
  i: Int32;
  snapshot: TList<TFloriaFTMLItem>;
begin
  if AItem = nil then Exit;
  snapshot := TList<TFloriaFTMLItem>.Create();
  try
    for i := 0 to AItem.ChildCount() - 1 do
      snapshot.Add(AItem.GetChild(i));
    for i := 0 to snapshot.Count - 1 do
      HarvestListModels(snapshot[i]);
  finally
    snapshot := nil;
  end;
  if AItem is TFloriaFTMLListModel then
    AItem.ActivateDynamic();
end;

procedure TFloriaFTMLEngine.ActivateDynamicSubtree(AItem: TFloriaFTMLItem);
var
  i: Int32;
  snapshot: TList<TFloriaFTMLItem>;
begin
  if AItem = nil then Exit;
  snapshot := TList<TFloriaFTMLItem>.Create();
  try
    for i := 0 to AItem.ChildCount() - 1 do
      snapshot.Add(AItem.GetChild(i));
    for i := 0 to snapshot.Count - 1 do
      ActivateDynamicSubtree(snapshot[i]);
  finally
    snapshot := nil;
  end;
  if not (AItem is TFloriaFTMLListModel) then
    AItem.ActivateDynamic();
end;

function TFloriaFTMLEngine.InstantiateDynamicAST(AAST: TObject; AParentItem: TFloriaFTMLItem;
  AParentEnv: TFloriaJSEnvironment; ATemplateMap: TObject;
  AFileScopeEnv: TFloriaJSEnvironment; const AExtraProps: TFloriaJSValue;
  ADelegateEnv: TFloriaJSEnvironment; AInsertIndex: Int32): TFloriaFTMLItem;
var
  astNode: TFloriaFTMLComponent;
  baseEnv, scopeParentEnv, instFileEnv: TFloriaJSEnvironment;
  tmplMap: TStringList;
  bindPairs: TFloriaFTMLBindPairList;
  item: TFloriaFTMLItem;
  extraKeys: TStringList;
  i: Int32;
  k: string;
begin
  Result := nil;
  if (AAST = nil) or (not (AAST is TFloriaFTMLComponent)) then Exit;
  astNode := TFloriaFTMLComponent(AAST);

  if AParentEnv <> nil then
    baseEnv := AParentEnv
  else
    baseEnv := FRootEnv;

  if ADelegateEnv <> nil then
  begin
    if FDocumentObjects <> nil then
      FDocumentObjects.Add(ADelegateEnv);
    scopeParentEnv := ADelegateEnv;
  end
  else
    scopeParentEnv := baseEnv;

  { Each dynamically instantiated subtree gets an isolated id-scope environment
    chaining onto scopeParentEnv so internal ids do not collide across instances. }
  instFileEnv := TFloriaJSEnvironment.Create(scopeParentEnv);
  if FContext <> nil then
    FContext.Heap.TrackEnvironment(instFileEnv);
  if FDocumentObjects <> nil then
    FDocumentObjects.Add(instFileEnv);

  if ATemplateMap is TStringList then
    tmplMap := TStringList(ATemplateMap)
  else
    tmplMap := FRootTemplates;

  SetLength(bindPairs, 0);
  item := InstantiateNode(astNode, AParentItem, instFileEnv, tmplMap,
    instFileEnv, False, bindPairs, FSourcePath, AInsertIndex);
  if item = nil then Exit;
  item.IsTemplateInternal := False;

  if not SetupBindingsFromPairs(bindPairs) then
  begin
    ReleaseDynamicSubtree(item);
    Exit(nil);
  end;

  if AExtraProps.IsObject() and (AExtraProps.ObjVal <> nil) then
  begin
    extraKeys := TStringList.Create();
    try
      AExtraProps.ObjVal.GetKeys(extraKeys);
      for i := 0 to extraKeys.Count - 1 do
      begin
        k := extraKeys[i];
        if k <> '' then
          item.SetProperty(k, AExtraProps.ObjVal.GetProperty(k));
      end;
    finally
      extraKeys := nil;
    end;
  end;

  HarvestListModels(item);
  ActivateDynamicSubtree(item);
  RelayoutAll(item);
  ResolveAllAnchors(item);
  RelayoutAll(item);

  if AParentItem <> nil then
  begin
    NotifyDynamicItemInserted(AParentItem, item);
    RequestRelayout(AParentItem);
  end;

  TriggerCompletedSignals(item);
  Result := item;
end;

function TFloriaFTMLEngine.InstantiateDynamicSource(const ASpecifier, AReferrer: string;
  AParentItem: TFloriaFTMLItem; AParentEnv: TFloriaJSEnvironment): TFloriaFTMLItem;
var
  tempMap: TStringList;
  tmpl: TFloriaFTMLTemplate;
  tmplInstanceEnv: TFloriaJSEnvironment;
  bindPairs: TFloriaFTMLBindPairList;
  item: TFloriaFTMLItem;
begin
  Result := nil;
  if ASpecifier = '' then Exit;

  InstallContextLoader();
  tempMap := TStringList.Create();
  try
    if not LoadTemplate(ASpecifier, AReferrer, '__loader_' + ASpecifier, tempMap) then
      Exit(nil);
    if tempMap.Count = 0 then Exit(nil);
    tmpl := TFloriaFTMLTemplate(tempMap.Objects[0]);
  finally
    tempMap := nil;
  end;

  if (tmpl = nil) or (tmpl.AST = nil) then Exit(nil);

  tmplInstanceEnv := TFloriaJSEnvironment.Create(tmpl.ScopeEnv);
  if FContext <> nil then
    FContext.Heap.TrackEnvironment(tmplInstanceEnv);
  if FDocumentObjects <> nil then
    FDocumentObjects.Add(tmplInstanceEnv);

  SetLength(bindPairs, 0);
  item := InstantiateNode(tmpl.AST, AParentItem, tmplInstanceEnv, tmpl.LocalTemplates,
    tmplInstanceEnv, False, bindPairs, tmpl.SourcePath, -1);
  if item = nil then Exit(nil);
  item.IsTemplateInternal := False;

  if not SetupBindingsFromPairs(bindPairs) then
  begin
    ReleaseDynamicSubtree(item);
    Exit(nil);
  end;

  HarvestListModels(item);
  ActivateDynamicSubtree(item);
  RelayoutAll(item);
  ResolveAllAnchors(item);
  RelayoutAll(item);

  if AParentItem <> nil then
  begin
    NotifyDynamicItemInserted(AParentItem, item);
    RequestRelayout(AParentItem);
  end;

  TriggerCompletedSignals(item);
  Result := item;
end;

procedure CollectSubtreeItems(ANode: TFloriaFTMLItem; AList: TList<TFloriaFTMLItem>);
var
  i: Int32;
begin
  if (ANode = nil) or (AList = nil) then Exit;
  AList.Add(ANode);
  for i := 0 to ANode.ChildCount() - 1 do
    CollectSubtreeItems(ANode.GetChild(i), AList);
end;

procedure TFloriaFTMLEngine.ReleaseDynamicSubtree(AItem: TFloriaFTMLItem);
var
  parentItem, subItem: TFloriaFTMLItem;
  subItems: TList<TFloriaFTMLItem>;
  i, k, rmIdx: Int32;
  obj: TObject;
  env: TFloriaJSEnvironment;
begin
  if (AItem = nil) or (AItem = FRootItem) then Exit;

  parentItem := AItem.Parent;
  if parentItem <> nil then
  begin
    parentItem.NotifyChildRemovedFromSubtree(AItem);
    NotifyDynamicItemRemoving(parentItem, AItem);
    parentItem.RemoveChild(AItem);
  end;

  subItems := TList<TFloriaFTMLItem>.Create();
  try
    CollectSubtreeItems(AItem, subItems);

    for i := 0 to subItems.Count - 1 do
    begin
      subItem := subItems[i];
      subItem.ShutdownDynamic();
      subItem.DetachAnchors();
      subItem.ClearSignalScopes();
      subItem.ClearAliasLinks();
      if FBindingManager <> nil then
      begin
        FBindingManager.RemoveBindingsForTarget(subItem);
        FBindingManager.DetachSourceDependencies(subItem);
      end;
      subItem.BindingManager := nil;

      if FItemsById <> nil then
      begin
        for k := FItemsById.Count - 1 downto 0 do
          if FItemsById.Objects[k] = subItem then
            FItemsById.Delete(k);
      end;

      if FDocumentObjects <> nil then
      begin
        rmIdx := FDocumentObjects.IndexOf(subItem);
        if rmIdx >= 0 then
          FDocumentObjects.Delete(rmIdx);
      end;
    end;

    if FDocumentObjects <> nil then
    begin
      for i := FDocumentObjects.Count - 1 downto 0 do
      begin
        obj := FDocumentObjects[i];
        if obj is TFloriaFTMLSignalInvoker then
        begin
          if subItems.IndexOf(TFloriaFTMLSignalInvoker(obj).TargetItem) >= 0 then
            TFloriaFTMLSignalInvoker(obj).TargetItem := nil;
        end
        else if obj is TFloriaJSEnvironment then
        begin
          env := TFloriaJSEnvironment(obj);
          if (env <> FRootEnv) and (env.DelegateObject <> nil) and
             (env.DelegateObject is TFloriaFTMLItem) and
             (subItems.IndexOf(TFloriaFTMLItem(env.DelegateObject)) >= 0) then
          begin
            if env.Captured then
              env.DelegateObject := nil
            else
            begin
              FDocumentObjects.Delete(i);
              if FContext <> nil then
                FContext.Heap.Untrack(env);
              env.ClearReferences();
              env := nil;
            end;
          end;
        end;
      end;
    end;

    for i := subItems.Count - 1 downto 0 do
    begin
      subItem := subItems[i];
      if FContext <> nil then
        FContext.Heap.Untrack(subItem);
      subItem.BreakReferences();
    end;
    subItems.Clear();
  finally
    subItems := nil;
  end;

  if parentItem <> nil then
    RequestRelayout(parentItem);
end;

procedure TFloriaFTMLEngine.NotifyDynamicItemInserted(AParentItem, AChildItem: TFloriaFTMLItem);
begin
  if FLiveNotifications and Assigned(FOnItemInserted) and (AChildItem <> nil) then
    FOnItemInserted(AParentItem, AChildItem);
end;

procedure TFloriaFTMLEngine.NotifyDynamicItemRemoving(AParentItem, AChildItem: TFloriaFTMLItem);
begin
  if FLiveNotifications and Assigned(FOnItemRemoving) and (AChildItem <> nil) then
    FOnItemRemoving(AParentItem, AChildItem);
end;

procedure TFloriaFTMLEngine.RequestRelayout(AItem: TFloriaFTMLItem);
begin
  if AItem <> nil then
  begin
    RelayoutAll(AItem);
    ResolveAllAnchors(AItem);
    RelayoutAll(AItem);
    if FLiveNotifications and Assigned(FOnRequestRelayout) then
      FOnRequestRelayout(AItem);
  end;
end;

procedure TFloriaFTMLEngine.TriggerCompletedSignals(AItem: TFloriaFTMLItem);
var
  i: Int32;
begin
  if AItem = nil then Exit;

  // Resolve all anchors before dispatching completed signals
  ResolveAllAnchors(AItem);

  // Trigger children first
  for i := 0 to AItem.ChildCount() - 1 do
    TriggerCompletedSignals(AItem.GetChild(i));

  // Trigger onCompleted signals (supports FTML.onCompleted, Component.onCompleted, completed)
  AItem.EmitSignal('FTML.onCompleted', JSEmptyArgs());
  AItem.EmitSignal('Component.onCompleted', JSEmptyArgs());
  AItem.EmitSignal('completed', JSEmptyArgs());
end;

procedure RelayoutAll(AItem: TFloriaFTMLItem);
var
  i: Int32;
begin
  if AItem = nil then Exit;
  for i := 0 to AItem.ChildCount() - 1 do
    RelayoutAll(AItem.GetChild(i));
  if AItem is TFloriaFTMLColumn then
    TFloriaFTMLColumn(AItem).Relayout()
  else if AItem is TFloriaFTMLRow then
    TFloriaFTMLRow(AItem).Relayout();
end;

procedure TFloriaFTMLEngine.RemoveDocumentIds();
var
  i: Int32;
  id: string;
  val: TFloriaJSValue;
begin
  if (FContext = nil) or (FItemsById = nil) then Exit;

  { Document IDs are published into the shared global environment. They must be
    withdrawn again, otherwise the global scope keeps dangling references to
    items that no longer exist. Only remove an entry that still points at our
    own item, so a second engine sharing the same context is left untouched. }
  for i := 0 to FItemsById.Count - 1 do
  begin
    id := FItemsById[i];
    if (id <> '') and FContext.GlobalEnv.HasLocal(id) and
       FContext.GlobalEnv.Get(id, val) and val.IsObject() and
       (TObject(val.ObjVal) = FItemsById.Objects[i]) then
      FContext.GlobalEnv.Undefine(id);
  end;

  FItemsById.Clear();
end;

procedure TFloriaFTMLEngine.ReleaseDocument();
var
  i: Int32;
  obj: TObject;
  item: TFloriaFTMLItem;
begin
  FDocumentEscaped := False;
  FLiveNotifications := False;

  { Phase 0: notify dynamic controllers so Repeaters/ListModels/Loaders drop
    cross-item observer links before individual items unwind. }
  if FDocumentObjects <> nil then
  begin
    for i := 0 to FDocumentObjects.Count - 1 do
    begin
      obj := TObject(FDocumentObjects[i]);
      if obj is TFloriaFTMLItem then
        TFloriaFTMLItem(obj).ShutdownDynamic();
    end;
  end;

  { Phase 1: unlink the anchor graph while every item is still alive, so no
    item is destroyed while a neighbour still references it. }
  if FDocumentObjects <> nil then
  begin
    for i := 0 to FDocumentObjects.Count - 1 do
    begin
      obj := TObject(FDocumentObjects[i]);
      if obj is TFloriaFTMLItem then
        TFloriaFTMLItem(obj).DetachAnchors();
    end;
  end;

  { Phase 2: drop the binding manager reference held by every item, otherwise
    the items would keep pointing at a destroyed manager. }
  if FDocumentObjects <> nil then
  begin
    for i := 0 to FDocumentObjects.Count - 1 do
    begin
      obj := TObject(FDocumentObjects[i]);
      if obj is TFloriaFTMLItem then
      begin
        item := TFloriaFTMLItem(obj);
        item.BindingManager := nil;
        item.Env := nil;
        item.ClearSignalScopes();
        item.ClearAliasLinks();
      end
      else if obj is TFloriaFTMLSignalInvoker then
        TFloriaFTMLSignalInvoker(obj).TargetItem := nil;
    end;
  end;

  { Phase 3: destroy the binding manager; this destroys every binding it owns
    and detaches them from the still living target items. }
  FBindingManager := nil;

  { Phase 4: withdraw the document IDs from the shared global environment. }
  RemoveDocumentIds();

  { Phase 5: release the document owned heap objects. They are untracked first
    so the shared JS heap does not free them a second time. They are destroyed
    in the order of their dependencies: the environments give up the
    references they hold to the items and the functions of the document first,
    then the items give up theirs, and the functions are destroyed last. }
  if FDocumentObjects <> nil then
  begin
    if DocumentHasRuntimeClosure() then
    begin
      { A runtime closure that was created in the document still refers to its
        environments and to the code it was declared in. The document is
        therefore kept alive until the engine goes away. }
      FDocumentEscaped := True;
      for i := 0 to FDocumentObjects.Count - 1 do
        FEscapedObjects.Add(FDocumentObjects[i]);
      FDocumentObjects.Clear();
    end
    else
      ReleaseObjects(FDocumentObjects);
  end;

  if FRootTemplates <> nil then
    FRootTemplates.Clear();
  if FTemplateCache <> nil then
    FTemplateCache.Clear();
  if FActiveImports <> nil then
    FActiveImports.Clear();
  if FTemplateList <> nil then
  begin
    for i := FTemplateList.Count - 1 downto 0 do
    begin
      if FTemplateList[i] <> nil then
      begin
        FTemplateList[i].AST := nil;
        FTemplateList[i].ScopeEnv := nil;
        FTemplateList[i].LocalTemplates := nil;
      end;
    end;
    FTemplateList.Clear();
  end;
  if FTemplateASTs <> nil then
  begin
    if FDocumentEscaped and (FEscapedASTs <> nil) then
    begin
      for i := 0 to FTemplateASTs.Count - 1 do
        FEscapedASTs.Add(FTemplateASTs[i]);
      FTemplateASTs.Clear();
    end
    else
      FTemplateASTs.Clear();
  end;

  FRootItem := nil;
  FRootEnv := nil;
end;

function TFloriaFTMLEngine.DocumentHasRuntimeClosure(): Boolean;
var
  i: Int32;
  obj: TObject;
begin
  { A closure that was created in one of the environments of the document
    keeps that environment alive, and with it the code it was declared in. }
  Result := False;
  if FDocumentObjects = nil then Exit;
  for i := 0 to FDocumentObjects.Count - 1 do
  begin
    obj := TObject(FDocumentObjects[i]);
    if obj is TFloriaJSEnvironment then
    begin
      if TFloriaJSEnvironment(obj).Captured then
        Exit(True);
    end;
  end;
end;

procedure TFloriaFTMLEngine.ReleaseObjects(AObjects: TList<TObject>);
var
  i: Int32;
  obj: TObject;
  environments, items, others: TList<TObject>;
begin
  if AObjects = nil then Exit;

  { The objects are sorted first, because the list still holds every object
    while the groups are destroyed. }
  environments := TList<TObject>.Create();
  items := TList<TObject>.Create();
  others := TList<TObject>.Create();
  try
    for i := 0 to AObjects.Count - 1 do
    begin
      obj := AObjects[i];
      if obj is TFloriaJSEnvironment then
        environments.Add(obj)
      else if obj is TFloriaFTMLItem then
        items.Add(obj)
      else
        others.Add(obj);
    end;

    { The environments give up references first, because every binding of an
      environment holds a reference to the value it stores. }
    for i := environments.Count - 1 downto 0 do
    begin
      obj := environments[i];
      if FContext <> nil then
        FContext.Heap.Untrack(obj);
      TFloriaJSEnvironment(obj).ClearReferences();
    end;

    { Then the items give up references to values, bindings, children, and anchors. }
    for i := items.Count - 1 downto 0 do
    begin
      obj := items[i];
      if FContext <> nil then
        FContext.Heap.Untrack(obj);
      TFloriaFTMLItem(obj).BreakReferences();
    end;

    { And finally the remaining objects (functions, JS objects). }
    for i := others.Count - 1 downto 0 do
    begin
      obj := others[i];
      if FContext <> nil then
        FContext.Heap.Untrack(obj);
      if obj is TFloriaJSObject then
        TFloriaJSObject(obj).BreakReferences();
    end;
  finally
    environments.Clear();
    environments := nil;
    items.Clear();
    items := nil;
    others.Clear();
    others := nil;
  end;

  AObjects.Clear();
end;

procedure TFloriaFTMLEngine.ReleaseEscapedDocuments();
begin
  if FEscapedObjects <> nil then
  begin
    ReleaseObjects(FEscapedObjects);
    FEscapedObjects := nil;
  end;

  if FEscapedASTs <> nil then
  begin
    FEscapedASTs.Clear();
    FEscapedASTs := nil;
  end;
end;

function TFloriaFTMLEngine.LoadString(const AFTMLSource: string; const ASourceName: string): TFloriaFTMLItem;
var
  parser: TFloriaFTMLParser;
  rootItem: TFloriaFTMLItem;
  bindPairs: TFloriaFTMLBindPairList;
begin
  FLastError := '';
  FSourcePath := ASourceName;

  { Release the previously loaded document: its items, environments, functions,
    bindings and identifiers must not survive a reload. }
  ReleaseDocument();

  if FBindingManager = nil then
    FBindingManager := TFloriaFTMLBindingManager.Create(FContext.VM, FContext.Compiler);

  if FRootAST <> nil then
  begin
    if FDocumentEscaped then
    begin
      { A runtime closure still refers to the code the document was declared
        in, so the syntax tree is kept alive. }
      FEscapedASTs.Add(FRootAST);
      FRootAST := nil;
    end
    else
      FRootAST := nil;
  end;

  // Step 1: Parse FTML syntax (including optional header imports)
  parser := TFloriaFTMLParser.Create(AFTMLSource);
  try
    FRootAST := parser.ParseFTMLComponent();
    if parser.HasErrors() or (FRootAST = nil) then
    begin
      if parser.GetErrorCount() > 0 then
        FLastError := parser.GetError(0)
      else
        FLastError := 'Failed to parse FTML component';
      Exit(nil);
    end;
  finally
    parser := nil;
  end;

  // Step 2: Document root lexical environment & module/template imports
  FRootEnv := TFloriaJSEnvironment.Create(FContext.GlobalEnv);
  FContext.Heap.TrackEnvironment(FRootEnv);
  if FDocumentObjects <> nil then
    FDocumentObjects.Add(FRootEnv);

  InstallContextLoader();
  if not PrepareDocumentScope(FRootAST, FSourcePath, FRootEnv, FRootTemplates) then
  begin
    ReleaseDocument();
    Exit(nil);
  end;

  // Step 3: Instantiate component tree (including imported .ftml templates)
  FLiveNotifications := False;
  SetLength(bindPairs, 0);
  rootItem := InstantiateNode(FRootAST, nil, FRootEnv, FRootTemplates,
    FRootEnv, True, bindPairs, FSourcePath, -1);
  FRootItem := rootItem;

  // Step 4: Wire and evaluate reactive property bindings in template/caller order
  if not SetupBindingsFromPairs(bindPairs) then
  begin
    ReleaseDocument();
    Exit(nil);
  end;

  // Step 4b: Activate dynamic components (ListModel harvest, then Loader/Repeater)
  HarvestListModels(rootItem);
  ActivateDynamicSubtree(rootItem);

  // Step 5: Relayout layout containers and resolve semantic anchors
  RelayoutAll(rootItem);
  ResolveAllAnchors(rootItem);
  RelayoutAll(rootItem);

  // Step 6: Enable live host notifications and dispatch onCompleted signals
  FLiveNotifications := True;
  TriggerCompletedSignals(rootItem);

  Result := rootItem;
end;

function TFloriaFTMLEngine.LoadFile(const AFileName: string): TFloriaFTMLItem;
var
  sl: TStringList;
  resolvedPath: string;
begin
  if not FileExists(AFileName) then
  begin
    FLastError := 'File not found: ' + AFileName;
    Exit(nil);
  end;

  resolvedPath := ExpandFileName(AFileName);
  sl := TStringList.Create();
  try
    sl.LoadFromFile(resolvedPath);
    Result := LoadString(sl.Text, resolvedPath);
  finally
    sl := nil;
  end;
end;

function FindDocScopedById(AItem: TFloriaFTMLItem; const AId: string): TFloriaFTMLItem;
var
  i: Int32;
begin
  if (AItem = nil) or AItem.IsTemplateInternal then Exit(nil);
  if AItem.Id = AId then Exit(AItem);
  for i := 0 to AItem.ChildCount() - 1 do
  begin
    Result := FindDocScopedById(AItem.GetChild(i), AId);
    if Result <> nil then Exit;
  end;
  Result := nil;
end;

function TFloriaFTMLEngine.FindItemById(const AId: string): TFloriaFTMLItem;
var
  idx: Int32;
begin
  if (FItemsById <> nil) and (AId <> '') then
  begin
    idx := FItemsById.IndexOf(AId);
    if idx >= 0 then
      Exit(TFloriaFTMLItem(FItemsById.Objects[idx]));
  end;

  if FRootItem <> nil then
    Result := FindDocScopedById(FRootItem, AId)
  else
    Result := nil;
end;

function TFloriaFTMLEngine.Evaluate(const AScript: string): TFloriaJSValue;
var
  parser: TFloriaJSParser;
  prog: TFloriaJSProgram;
  targetEnv: TFloriaJSEnvironment;
  code: TFloriaJSBytecode;
begin
  if FContext = nil then Exit(JSMakeUndefined());

  if FRootEnv <> nil then
    targetEnv := FRootEnv
  else
    targetEnv := FContext.GlobalEnv;

  parser := TFloriaJSParser.Create(AScript);
  try
    prog := parser.ParseProgram();
    try
      code := FContext.Compiler.CompileProgram(prog);
      try
        Result := FContext.VM.Execute(code, targetEnv);
      finally
        code.Release();
      end;
      { The caller holds on to the returned value, so the object it points at
        must stay alive for as long as the caller keeps it. }
      if Result.IsObject() and (Result.ObjVal <> nil) then
        Result.ObjVal.Pin();
    finally
      prog := nil;
    end;
  finally
    parser := nil;
  end;
end;

procedure TFloriaFTMLEngine.ReleaseValue(const AValue: TFloriaJSValue);
begin
  if FContext <> nil then
    FContext.ReleaseValue(AValue);
end;

function TFloriaFTMLEngine.HasErrors(): Boolean;
begin
  Result := (FLastError <> '');
end;

procedure TFloriaFTMLEngine.Tick(ADeltaMs: Float64);
var
  tickList: TList<TObject>;
  i: Int32;
  obj: TObject;
  hadWork: Boolean;
begin
  hadWork := False;

  if FContext <> nil then
  begin
    if FContext.HasPendingTimers() then
      hadWork := True;
    FContext.PumpTimers();
  end;

  if (FDocumentObjects <> nil) and (ADeltaMs > 0.0) then
  begin
    tickList := TList<TObject>.Create();
    try
      for i := 0 to FDocumentObjects.Count - 1 do
      begin
        obj := FDocumentObjects[i];
        if (obj is TFloriaFTMLItem) and TFloriaFTMLItem(obj).HasActiveTick() then
          tickList.Add(obj);
      end;

      if tickList.Count > 0 then
      begin
        hadWork := True;
        for i := 0 to tickList.Count - 1 do
        begin
          obj := tickList[i];
          if (FDocumentObjects <> nil) and (FDocumentObjects.IndexOf(obj) >= 0) then
            TFloriaFTMLItem(obj).TickDynamic(ADeltaMs);
        end;
      end;
    finally
      tickList := nil;
    end;
  end;

  if hadWork and (FRootItem <> nil) then
  begin
    RelayoutAll(FRootItem);
    ResolveAllAnchors(FRootItem);
    RelayoutAll(FRootItem);
    if Assigned(FOnTickUpdated) then
      FOnTickUpdated(Self);
  end;
end;

function TFloriaFTMLEngine.HasActiveAnimations(): Boolean;
var
  i: Int32;
  obj: TObject;
begin
  Result := False;
  if FDocumentObjects = nil then Exit;
  for i := 0 to FDocumentObjects.Count - 1 do
  begin
    obj := TObject(FDocumentObjects[i]);
    if (obj is TFloriaFTMLAnimationItem) and TFloriaFTMLAnimationItem(obj).HasActiveTick() then
      Exit(True);
  end;
end;

function TFloriaFTMLEngine.HasActiveTimers(): Boolean;
var
  i: Int32;
  obj: TObject;
begin
  if (FContext <> nil) and FContext.HasPendingTimers() then
    Exit(True);
  Result := False;
  if FDocumentObjects = nil then Exit;
  for i := 0 to FDocumentObjects.Count - 1 do
  begin
    obj := TObject(FDocumentObjects[i]);
    if (obj is TFloriaFTMLTimerItem) and TFloriaFTMLTimerItem(obj).HasActiveTick() then
      Exit(True);
  end;
end;

function TFloriaFTMLEngine.HasActiveWork(): Boolean;
begin
  Result := HasActiveAnimations() or HasActiveTimers();
end;

function TFloriaFTMLEngine.NextTickDelayMS(): Int32;
var
  i, d: Int32;
  obj: TObject;
begin
  if HasActiveAnimations() then
    Exit(0);

  Result := -1;
  if FContext <> nil then
  begin
    d := FContext.NextTimerDelayMS();
    if d >= 0 then
      Result := d;
  end;

  if FDocumentObjects <> nil then
  begin
    for i := 0 to FDocumentObjects.Count - 1 do
    begin
      obj := TObject(FDocumentObjects[i]);
      if obj is TFloriaFTMLTimerItem then
      begin
        d := TFloriaFTMLTimerItem(obj).NextTickDelayMS();
        if (d >= 0) and ((Result < 0) or (d < Result)) then
          Result := d;
      end;
    end;
  end;
end;

end.
