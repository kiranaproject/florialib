{ ************************************************************************** }
{                                                                          }
{   Floria FTML — Declarative Reactive Property Binding System             }
{   (Floria Toolkit Markup Language)                                       }
{                                                                          }
{   Tracks property dependencies, detects change notifications, and        }
{   automatically re-evaluates bound expressions in topological order.     }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.FTML.Binding;


interface

uses
  Classes, SysUtils, Generics.Collections, floria.js.types, floria.js.lexer,
  floria.js.ast, floria.js.value, floria.js.env, floria.js.bytecode,
  floria.js.vm, floria.js.compiler, Floria.FTML.Types;

type
  { Forward Declarations }
  TFloriaFTMLBindingManager = class;

  { Single Dependency Record }
  TFloriaFTMLDependency = record
    SourceItem: TFloriaFTMLItem;
    PropertyName: string;
  end;

  { One postfix instruction in an ahead-of-time binding snippet. The snippet
    is compiled once when the binding is created, so updates never walk the AST
    or enter the bytecode VM. }
  TFloriaFTMLSnippetKind = (
    fskNumber,
    fskString,
    fskBoolean,
    fskNull,
    fskUndefined,
    fskDependency,
    fskAdd,
    fskSubtract,
    fskMultiply,
    fskDivide,
    fskModulo,
    fskNegate,
    fskUnaryPlus
  );

  TFloriaFTMLSnippetStep = record
    Kind: TFloriaFTMLSnippetKind;
    Number: Float64;
    Text: string;
    ItemName: string;
  end;

  { Reactive Property Binding Node }
  TFloriaFTMLBinding = class
  private
    [Unretained] FManager: TFloriaFTMLBindingManager;
    [Unretained] FTargetItem: TFloriaFTMLItem;
    FTargetProperty: string;
    FExpression: TFloriaJSExprNode;
    FBytecode: TFloriaJSBytecode;
    FEnv: TFloriaJSEnvironment;
    FDependencies: array of TFloriaFTMLDependency;
    FDepCount: Int32;
    FIsEvaluating: Boolean;
    FEnabled: Boolean;
    FSnippet: array of TFloriaFTMLSnippetStep;
    FSnippetCount: Int32;
    FSnippetCompiled: Boolean;
    function  CompileSnippet(AExpr: TFloriaJSExprNode): Boolean;
    function  EvaluateSnippet(out AValue: TFloriaJSValue): Boolean;
  public
    constructor Create(AManager: TFloriaFTMLBindingManager; ATargetItem: TFloriaFTMLItem;
      const ATargetProperty: string; AExpr: TFloriaJSExprNode; AEnv: TFloriaJSEnvironment);
    destructor Destroy(); override;

    procedure AddDependency(ASourceItem: TFloriaFTMLItem; const APropName: string);
    procedure ClearDependencies();
    procedure BreakReferences();
    procedure DetachSource(ASourceItem: TFloriaFTMLItem);
    function  HasDependency(ASourceItem: TFloriaFTMLItem; const APropName: string): Boolean;

    function  Evaluate(): TFloriaJSValue;
    function  TryFastValue(AExpr: TFloriaJSExprNode;
      out AValue: TFloriaJSValue): Boolean;
    function  TryFastEvaluate(out AValue: TFloriaJSValue): Boolean;
    property SnippetCompiled: Boolean read FSnippetCompiled;

    property TargetItem: TFloriaFTMLItem read FTargetItem;
    property TargetProperty: string read FTargetProperty;
    property Expression: TFloriaJSExprNode read FExpression;
    property Bytecode: TFloriaJSBytecode read FBytecode;
    property Env: TFloriaJSEnvironment read FEnv;
    property IsEvaluating: Boolean read FIsEvaluating;
    property Enabled: Boolean read FEnabled write FEnabled;
    property DependencyCount: Int32 read FDepCount;
  end;

  { Reactive Binding Manager }
  TFloriaFTMLBindingManager = class(TObject, IFloriaFTMLBindingManager)
  private
    [Unretained] FVM: TFloriaJSVM;
    [Unretained] FCompiler: TFloriaJSCompiler;
    FActiveBindings: TList<TFloriaFTMLBinding>;
    FBindings: TList<TFloriaFTMLBinding>;
    FCascadeDepth: Int32;
    FMaxCascadeDepth: Int32;
    FDependencyIndex: TDictionary<string, TList<TFloriaFTMLBinding>>;
    FShuttingDown: Boolean;

    function GetBindingCount(): Int32;
    function DependencyKey(AItem: TFloriaFTMLItem; const APropName: string): string;
    procedure IndexDependency(ABinding: TFloriaFTMLBinding; AItem: TFloriaFTMLItem;
      const APropName: string);
    procedure UnindexDependency(ABinding: TFloriaFTMLBinding; AItem: TFloriaFTMLItem;
      const APropName: string);
  public
    constructor Create(AVM: TFloriaJSVM = nil; ACompiler: TFloriaJSCompiler = nil);
    destructor Destroy(); override;

    { IFloriaFTMLBindingManager Implementation }
    procedure RecordPropertyRead(AItem: TObject; const APropName: string);
    procedure NotifyPropertyChanged(AItem: TObject; const APropName: string);
    procedure RemoveBindingsForTarget(ATargetItem: TObject; const ATargetProperty: string = '');
    procedure DetachSourceDependencies(ASourceItem: TObject);
    procedure SetBindingEnabled(ABinding: TObject; AEnabled: Boolean);
    procedure EvaluateBinding(ABinding: TObject);

    { Active Evaluation Stack }
    procedure PushActiveBinding(ABinding: TFloriaFTMLBinding);
    procedure PopActiveBinding();
    function  CurrentActiveBinding(): TFloriaFTMLBinding;

    { Binding Factory & Lifecycle }
    function  CreateBinding(ATargetItem: TFloriaFTMLItem; const ATargetProperty: string;
      AExpr: TFloriaJSExprNode; AEnv: TFloriaJSEnvironment): TFloriaFTMLBinding;
    procedure RemoveBinding(ABinding: TFloriaFTMLBinding);

    property VM: TFloriaJSVM read FVM write FVM;
    property Compiler: TFloriaJSCompiler read FCompiler write FCompiler;
    property BindingCount: Int32 read GetBindingCount;
    property MaxCascadeDepth: Int32 read FMaxCascadeDepth write FMaxCascadeDepth;
  end;

implementation

{ TFloriaFTMLBinding }

constructor TFloriaFTMLBinding.Create(AManager: TFloriaFTMLBindingManager; ATargetItem: TFloriaFTMLItem;
  const ATargetProperty: string; AExpr: TFloriaJSExprNode; AEnv: TFloriaJSEnvironment);
begin
  inherited Create();
  FManager := AManager;
  FTargetItem := ATargetItem;
  FTargetProperty := ATargetProperty;
  FExpression := AExpr;
  FEnv := AEnv;
  FBytecode := nil;
  if (FManager <> nil) and (FManager.Compiler <> nil) and (FExpression <> nil) then
    FBytecode := FManager.Compiler.CompileExpression(FExpression);
  SetLength(FDependencies, 0);
  FDepCount := 0;
  FIsEvaluating := False;
  FEnabled := True;
  FSnippetCount := 0;
  SetLength(FSnippet, 0);
  FSnippetCompiled := CompileSnippet(FExpression);
end;

destructor TFloriaFTMLBinding.Destroy();
begin
  BreakReferences();
  inherited Destroy();
end;

procedure TFloriaFTMLBinding.BreakReferences();
begin
  ClearDependencies();
  if FBytecode <> nil then
  begin
    FBytecode.Release();
    FBytecode := nil;
  end;
  FExpression := nil;
  FEnv := nil;
  FManager := nil;
  FTargetItem := nil;
end;

procedure TFloriaFTMLBinding.AddDependency(ASourceItem: TFloriaFTMLItem; const APropName: string);
begin
  if (ASourceItem = nil) or (APropName = '') then Exit;
  if HasDependency(ASourceItem, APropName) then Exit;

  if FDepCount >= Length(FDependencies) then
  begin
    if Length(FDependencies) = 0 then
      SetLength(FDependencies, 4)
    else
      SetLength(FDependencies, Length(FDependencies) * 2);
  end;

  FDependencies[FDepCount].SourceItem := ASourceItem;
  FDependencies[FDepCount].PropertyName := APropName;
  Inc(FDepCount);
  if FManager <> nil then
    FManager.IndexDependency(Self, ASourceItem, APropName);
end;

procedure TFloriaFTMLBinding.ClearDependencies();
var
  i: Int32;
begin
  if FManager <> nil then
    for i := 0 to FDepCount - 1 do
      FManager.UnindexDependency(Self, FDependencies[i].SourceItem,
        FDependencies[i].PropertyName);
  SetLength(FDependencies, 0);
  FDepCount := 0;
end;

procedure TFloriaFTMLBinding.DetachSource(ASourceItem: TFloriaFTMLItem);
var
  i, j: Int32;
begin
  if (ASourceItem = nil) or (FDepCount = 0) then Exit;
  for i := FDepCount - 1 downto 0 do
  begin
    if FDependencies[i].SourceItem = ASourceItem then
    begin
      if FManager <> nil then
        FManager.UnindexDependency(Self, ASourceItem, FDependencies[i].PropertyName);
      for j := i to FDepCount - 2 do
        FDependencies[j] := FDependencies[j + 1];
      Dec(FDepCount);
    end;
  end;
end;

function TFloriaFTMLBinding.HasDependency(ASourceItem: TFloriaFTMLItem; const APropName: string): Boolean;
var
  i: Int32;
begin
  for i := 0 to FDepCount - 1 do
  begin
    if (FDependencies[i].SourceItem = ASourceItem) and (FDependencies[i].PropertyName = APropName) then
      Exit(True);
  end;
  Result := False;
end;

function TFloriaFTMLBinding.CompileSnippet(AExpr: TFloriaJSExprNode): Boolean;
  procedure Emit(AKind: TFloriaFTMLSnippetKind; ANumber: Float64;
    const AText, AItemName: string);
  var
    step: TFloriaFTMLSnippetStep;
  begin
    if FSnippetCount >= Length(FSnippet) then
    begin
      if Length(FSnippet) = 0 then
        SetLength(FSnippet, 8)
      else
        SetLength(FSnippet, Length(FSnippet) * 2);
    end;
    step.Kind := AKind;
    step.Number := ANumber;
    step.Text := AText;
    step.ItemName := AItemName;
    FSnippet[FSnippetCount] := step;
    Inc(FSnippetCount);
  end;

  function CompileNode(ANode: TFloriaJSExprNode): Boolean;
  var
    lit: TFloriaJSLiteralExpr;
    member: TFloriaJSMemberExpr;
    ident: TFloriaJSIdentifierExpr;
    un: TFloriaJSUnaryExpr;
    bin: TFloriaJSBinaryExpr;
  begin
    if ANode = nil then
      Exit(False);

    if ANode is TFloriaJSGroupExpr then
      Exit(CompileNode(TFloriaJSGroupExpr(ANode).Expression));

    if ANode is TFloriaJSLiteralExpr then
    begin
      lit := TFloriaJSLiteralExpr(ANode);
      case lit.ValueType of
        fjstNumber: Emit(fskNumber, lit.NumberVal, '', '');
        fjstString: Emit(fskString, 0, lit.StringVal, '');
        fjstBoolean: Emit(fskBoolean, 0, '', '');
        fjstNull: Emit(fskNull, 0, '', '');
        fjstUndefined: Emit(fskUndefined, 0, '', '');
      else
        Exit(False);
      end;
      if lit.ValueType = fjstBoolean then
        FSnippet[FSnippetCount - 1].Number := Ord(lit.BoolVal);
      Exit(True);
    end;

    if ANode is TFloriaJSMemberExpr then
    begin
      member := TFloriaJSMemberExpr(ANode);
      if member.Computed or (not (member.Target is TFloriaJSIdentifierExpr)) then
        Exit(False);
      ident := TFloriaJSIdentifierExpr(member.Target);
      Emit(fskDependency, 0, member.PropertyName, ident.Name);
      Exit(True);
    end;

    if ANode is TFloriaJSUnaryExpr then
    begin
      un := TFloriaJSUnaryExpr(ANode);
      if not (un.Op in [tkMinus, tkPlus]) then
        Exit(False);
      if not CompileNode(un.Operand) then
        Exit(False);
      if un.Op = tkMinus then
        Emit(fskNegate, 0, '', '')
      else
        Emit(fskUnaryPlus, 0, '', '');
      Exit(True);
    end;

    if ANode is TFloriaJSBinaryExpr then
    begin
      bin := TFloriaJSBinaryExpr(ANode);
      if not (bin.Op in [tkPlus, tkMinus, tkMultiply, tkDivide, tkModulo]) then
        Exit(False);
      if not CompileNode(bin.Left) then
        Exit(False);
      if not CompileNode(bin.Right) then
        Exit(False);
      case bin.Op of
        tkPlus: Emit(fskAdd, 0, '', '');
        tkMinus: Emit(fskSubtract, 0, '', '');
        tkMultiply: Emit(fskMultiply, 0, '', '');
        tkDivide: Emit(fskDivide, 0, '', '');
        tkModulo: Emit(fskModulo, 0, '', '');
      end;
      Exit(True);
    end;

    Result := False;
  end;

begin
  FSnippetCount := 0;
  SetLength(FSnippet, 0);
  Result := CompileNode(AExpr);
  if not Result then
  begin
    FSnippetCount := 0;
    SetLength(FSnippet, 0);
  end;
end;

function TFloriaFTMLBinding.EvaluateSnippet(out AValue: TFloriaJSValue): Boolean;
var
  stack: array of TFloriaJSValue;
  sp, i: Int32;
  itemVal: TFloriaJSValue;
  item: TFloriaFTMLItem;
  step: TFloriaFTMLSnippetStep;
begin
  Result := False;
  AValue := JSMakeUndefined();
  if (not FSnippetCompiled) or (FSnippetCount = 0) then
    Exit;

  SetLength(stack, FSnippetCount);
  sp := 0;
  for i := 0 to FSnippetCount - 1 do
  begin
    step := FSnippet[i];
    case step.Kind of
      fskNumber:
        begin
          stack[sp] := JSMakeNumber(step.Number);
          Inc(sp);
        end;
      fskString:
        begin
          stack[sp] := JSMakeString(step.Text);
          Inc(sp);
        end;
      fskBoolean:
        begin
          stack[sp] := JSMakeBoolean(step.Number <> 0);
          Inc(sp);
        end;
      fskNull:
        begin
          stack[sp] := JSMakeNull();
          Inc(sp);
        end;
      fskUndefined:
        begin
          stack[sp] := JSMakeUndefined();
          Inc(sp);
        end;
      fskDependency:
        begin
          if not FEnv.Get(step.ItemName, itemVal) then
            Exit(False);
          if not (itemVal.IsObject() and (itemVal.ObjVal is TFloriaFTMLItem)) then
            Exit(False);
          item := TFloriaFTMLItem(itemVal.ObjVal);
          stack[sp] := item.GetProperty(step.Text);
          Inc(sp);
          AddDependency(item, step.Text);
        end;
      fskAdd:
        begin
          if sp < 2 then Exit(False);
          Dec(sp);
          stack[sp - 1] := JSAdd(stack[sp - 1], stack[sp]);
        end;
      fskSubtract:
        begin
          if sp < 2 then Exit(False);
          Dec(sp);
          stack[sp - 1] := JSSubtract(stack[sp - 1], stack[sp]);
        end;
      fskMultiply:
        begin
          if sp < 2 then Exit(False);
          Dec(sp);
          stack[sp - 1] := JSMultiply(stack[sp - 1], stack[sp]);
        end;
      fskDivide:
        begin
          if sp < 2 then Exit(False);
          Dec(sp);
          stack[sp - 1] := JSDivide(stack[sp - 1], stack[sp]);
        end;
      fskModulo:
        begin
          if sp < 2 then Exit(False);
          Dec(sp);
          stack[sp - 1] := JSModulo(stack[sp - 1], stack[sp]);
        end;
      fskNegate:
        begin
          if sp < 1 then Exit(False);
          stack[sp - 1] := JSSubtract(JSMakeNumber(0), stack[sp - 1]);
        end;
      fskUnaryPlus:
        begin
          if sp < 1 then Exit(False);
          stack[sp - 1] := JSMakeNumber(stack[sp - 1].ToNumber());
        end;
    end;
  end;

  if sp <> 1 then
    Exit(False);
  AValue := stack[0];
  Result := True;
end;

function TFloriaFTMLBinding.TryFastValue(AExpr: TFloriaJSExprNode;
  out AValue: TFloriaJSValue): Boolean;
var
  bin: TFloriaJSBinaryExpr;
  member: TFloriaJSMemberExpr;
  ident: TFloriaJSIdentifierExpr;
  lit: TFloriaJSLiteralExpr;
  leftVal, rightVal: TFloriaJSValue;
  item: TFloriaFTMLItem;
begin
  AValue := JSMakeUndefined();
  if AExpr = nil then
    Exit(False);

  if AExpr is TFloriaJSGroupExpr then
    Exit(TryFastValue(TFloriaJSGroupExpr(AExpr).Expression, AValue));

  if AExpr is TFloriaJSLiteralExpr then
  begin
    lit := TFloriaJSLiteralExpr(AExpr);
    case lit.ValueType of
      fjstNumber: AValue := JSMakeNumber(lit.NumberVal);
      fjstString: AValue := JSMakeString(lit.StringVal);
      fjstBoolean: AValue := JSMakeBoolean(lit.BoolVal);
      fjstNull: AValue := JSMakeNull();
      fjstUndefined: AValue := JSMakeUndefined();
    else
      Exit(False);
    end;
    Exit(True);
  end;

  if AExpr is TFloriaJSMemberExpr then
  begin
    member := TFloriaJSMemberExpr(AExpr);
    if member.Computed or (not (member.Target is TFloriaJSIdentifierExpr)) then
      Exit(False);
    ident := TFloriaJSIdentifierExpr(member.Target);
    if not FEnv.Get(ident.Name, leftVal) then
      Exit(False);
    if not (leftVal.IsObject() and (leftVal.ObjVal is TFloriaFTMLItem)) then
      Exit(False);
    item := TFloriaFTMLItem(leftVal.ObjVal);
    AValue := item.GetProperty(member.PropertyName);
    AddDependency(item, member.PropertyName);
    Exit(True);
  end;

  if AExpr is TFloriaJSBinaryExpr then
  begin
    bin := TFloriaJSBinaryExpr(AExpr);
    if not (bin.Op in [tkPlus, tkMinus, tkMultiply, tkDivide]) then
      Exit(False);
    if not TryFastValue(bin.Left, leftVal) then
      Exit(False);
    if not TryFastValue(bin.Right, rightVal) then
      Exit(False);
    case bin.Op of
      tkPlus: AValue := JSAdd(leftVal, rightVal);
      tkMinus: AValue := JSSubtract(leftVal, rightVal);
      tkMultiply: AValue := JSMultiply(leftVal, rightVal);
      tkDivide: AValue := JSDivide(leftVal, rightVal);
    end;
    Exit(True);
  end;

  Result := False;
end;

function TFloriaFTMLBinding.TryFastEvaluate(out AValue: TFloriaJSValue): Boolean;
begin
  if FExpression = nil then
    Exit(False);
  Result := TryFastValue(FExpression, AValue);
end;

function TFloriaFTMLBinding.Evaluate(): TFloriaJSValue;
var
  newVal: TFloriaJSValue;
begin
  if (not FEnabled) or (FTargetItem = nil) or (FEnv = nil) then
    Exit(JSMakeUndefined());

  // Prevent recursive cycle re-entry on the same binding
  if FIsEvaluating then
    Exit(FTargetItem.GetProperty(FTargetProperty));

  FIsEvaluating := True;
  try
    { Dependencies are cached. Keeping the previous set is conservative: a
      property that is no longer read may cause an extra re-evaluation, but it
      can never miss one. This avoids tearing down and rebuilding the dependency
      index on every update. }
    if FManager <> nil then
      FManager.PushActiveBinding(Self);

    try
      try
        if (FBytecode = nil) and (FManager <> nil) and (FManager.Compiler <> nil) and (FExpression <> nil) then
          FBytecode := FManager.Compiler.CompileExpression(FExpression);

        if FSnippetCompiled and EvaluateSnippet(newVal) then
        begin
          { The precompiled snippet handled the update without an AST walk or a
            VM frame; dependencies were recorded directly. }
        end
        else if TryFastEvaluate(newVal) then
        begin
          { Compatibility fallback for anything the snippet compiler declined. }
        end
        else if (FBytecode <> nil) and (FManager <> nil) and (FManager.VM <> nil) then
          newVal := FManager.VM.Execute(FBytecode, FEnv)
        else
          newVal := JSMakeUndefined();
      except
        on E: Exception do
          newVal := JSMakeUndefined();
      end;
    finally
      if FManager <> nil then
        FManager.PopActiveBinding();
    end;

    // Apply evaluated value to target item without breaking this binding
    FTargetItem.SetPropertyFromBinding(FTargetProperty, newVal);
    Result := newVal;
  finally
    FIsEvaluating := False;
  end;
end;

{ TFloriaFTMLBindingManager }

constructor TFloriaFTMLBindingManager.Create(AVM: TFloriaJSVM; ACompiler: TFloriaJSCompiler);
begin
  inherited Create();
  FVM := AVM;
  FCompiler := ACompiler;
  FActiveBindings := TList<TFloriaFTMLBinding>.Create();
  FBindings := TList<TFloriaFTMLBinding>.Create();
  FCascadeDepth := 0;
  FMaxCascadeDepth := 100;
  FShuttingDown := False;
  FDependencyIndex := TDictionary<string, TList<TFloriaFTMLBinding>>.Create();
end;

destructor TFloriaFTMLBindingManager.Destroy();
var
  i: Int32;
begin
  if FActiveBindings <> nil then
  begin
    FActiveBindings.Clear();
    FActiveBindings := nil;
  end;

  FShuttingDown := True;
  if FBindings <> nil then
  begin
    for i := FBindings.Count - 1 downto 0 do
      FBindings[i].BreakReferences();
    FBindings.Clear();
    FBindings := nil;
  end;
  if FDependencyIndex <> nil then
  begin
    FDependencyIndex.Clear();
    FDependencyIndex := nil;
  end;
  inherited Destroy();
end;

function TFloriaFTMLBindingManager.DependencyKey(AItem: TFloriaFTMLItem;
  const APropName: string): string;
begin
  Result := IntToStr(Int64(Pointer(AItem))) + #0 + APropName;
end;

procedure TFloriaFTMLBindingManager.IndexDependency(ABinding: TFloriaFTMLBinding;
  AItem: TFloriaFTMLItem; const APropName: string);
var
  key: string;
  list: TList<TFloriaFTMLBinding>;
begin
  if FShuttingDown or (ABinding = nil) or (AItem = nil) then Exit;
  key := DependencyKey(AItem, APropName);
  if not FDependencyIndex.TryGetValue(key, list) then
  begin
    list := TList<TFloriaFTMLBinding>.Create();
    FDependencyIndex[key] := list;
  end;
  if list.IndexOf(ABinding) < 0 then
    list.Add(ABinding);
end;

procedure TFloriaFTMLBindingManager.UnindexDependency(ABinding: TFloriaFTMLBinding;
  AItem: TFloriaFTMLItem; const APropName: string);
var
  key: string;
  p: Int32;
  list: TList<TFloriaFTMLBinding>;
begin
  if FShuttingDown or (ABinding = nil) or (AItem = nil) or (FDependencyIndex = nil) then Exit;
  key := DependencyKey(AItem, APropName);
  if not FDependencyIndex.TryGetValue(key, list) then Exit;
  p := list.IndexOf(ABinding);
  if p >= 0 then
    list.Delete(p);
  if list.Count = 0 then
    FDependencyIndex.Remove(key);
end;

procedure TFloriaFTMLBindingManager.RecordPropertyRead(AItem: TObject; const APropName: string);
var
  curr: TFloriaFTMLBinding;
begin
  curr := CurrentActiveBinding();
  if (curr <> nil) and (AItem is TFloriaFTMLItem) then
    curr.AddDependency(TFloriaFTMLItem(AItem), APropName);
end;

procedure TFloriaFTMLBindingManager.NotifyPropertyChanged(AItem: TObject; const APropName: string);
var
  i: Int32;
  item: TFloriaFTMLItem;
  binding: TFloriaFTMLBinding;
  depsToUpdate, source: TList<TFloriaFTMLBinding>;
begin
  if not (AItem is TFloriaFTMLItem) then Exit;
  item := TFloriaFTMLItem(AItem);

  if FCascadeDepth >= FMaxCascadeDepth then
    Exit; // Circuit breaker for runaway cascades

  Inc(FCascadeDepth);
  depsToUpdate := TList<TFloriaFTMLBinding>.Create();
  try
    if FDependencyIndex.TryGetValue(DependencyKey(item, APropName), source) then
    begin
      for i := 0 to source.Count - 1 do
      begin
        binding := source[i];
        if binding.Enabled and (not binding.IsEvaluating) then
          depsToUpdate.Add(binding);
      end;
    end;

    for i := 0 to depsToUpdate.Count - 1 do
    begin
      binding := depsToUpdate[i];
      binding.Evaluate();
    end;
  finally
    depsToUpdate := nil;
    Dec(FCascadeDepth);
  end;
end;

procedure TFloriaFTMLBindingManager.PushActiveBinding(ABinding: TFloriaFTMLBinding);
begin
  if (ABinding <> nil) and (FActiveBindings <> nil) then
    FActiveBindings.Add(ABinding);
end;

procedure TFloriaFTMLBindingManager.PopActiveBinding();
begin
  if (FActiveBindings <> nil) and (FActiveBindings.Count > 0) then
    FActiveBindings.Delete(FActiveBindings.Count - 1);
end;

function TFloriaFTMLBindingManager.CurrentActiveBinding(): TFloriaFTMLBinding;
begin
  if (FActiveBindings <> nil) and (FActiveBindings.Count > 0) then
    Result := FActiveBindings[FActiveBindings.Count - 1]
  else
    Result := nil;
end;

function TFloriaFTMLBindingManager.CreateBinding(ATargetItem: TFloriaFTMLItem; const ATargetProperty: string;
  AExpr: TFloriaJSExprNode; AEnv: TFloriaJSEnvironment): TFloriaFTMLBinding;
var
  binding: TFloriaFTMLBinding;
begin
  RemoveBindingsForTarget(ATargetItem, ATargetProperty);

  binding := TFloriaFTMLBinding.Create(Self, ATargetItem, ATargetProperty, AExpr, AEnv);
  FBindings.Add(binding);
  ATargetItem.AttachBinding(ATargetProperty, binding);
  Result := binding;
end;

procedure TFloriaFTMLBindingManager.RemoveBinding(ABinding: TFloriaFTMLBinding);
var
  idx: Int32;
begin
  if (ABinding <> nil) and (FBindings <> nil) then
  begin
    idx := FBindings.IndexOf(ABinding);
    if idx >= 0 then
      FBindings.Delete(idx);
    if ABinding.TargetItem <> nil then
      ABinding.TargetItem.DetachBinding(ABinding.TargetProperty);
    ABinding.BreakReferences();
  end;
end;

procedure TFloriaFTMLBindingManager.RemoveBindingsForTarget(ATargetItem: TObject; const ATargetProperty: string);
var
  i: Int32;
  binding: TFloriaFTMLBinding;
begin
  if (ATargetItem = nil) or (FBindings = nil) or (not (ATargetItem is TFloriaFTMLItem)) then Exit;

  for i := FBindings.Count - 1 downto 0 do
  begin
    binding := FBindings[i];
    if (binding.TargetItem = TFloriaFTMLItem(ATargetItem)) and
       ((ATargetProperty = '') or (binding.TargetProperty = ATargetProperty)) then
    begin
      FBindings.Delete(i);
      binding.TargetItem.DetachBinding(binding.TargetProperty);
      binding.BreakReferences();
    end;
  end;
end;

procedure TFloriaFTMLBindingManager.DetachSourceDependencies(ASourceItem: TObject);
var
  i: Int32;
  binding: TFloriaFTMLBinding;
  prefix: string;
  keys: TList<string>;
begin
  if (ASourceItem = nil) or (not (ASourceItem is TFloriaFTMLItem)) then Exit;

  if FBindings <> nil then
  begin
    for i := 0 to FBindings.Count - 1 do
    begin
      binding := FBindings[i];
      if binding <> nil then
        binding.DetachSource(TFloriaFTMLItem(ASourceItem));
    end;
  end;

  if FDependencyIndex <> nil then
  begin
    prefix := IntToStr(Int64(Pointer(ASourceItem))) + #0;
    keys := FDependencyIndex.Keys();
    for i := 0 to keys.Count - 1 do
    begin
      if Pos(prefix, keys[i]) = 0 then
        FDependencyIndex.Remove(keys[i]);
    end;
  end;
end;

function TFloriaFTMLBindingManager.GetBindingCount(): Int32;
begin
  if FBindings <> nil then
    Result := FBindings.Count
  else
    Result := 0;
end;

procedure TFloriaFTMLBindingManager.SetBindingEnabled(ABinding: TObject; AEnabled: Boolean);
begin
  if (ABinding <> nil) and (ABinding is TFloriaFTMLBinding) and
     (FBindings <> nil) and (FBindings.IndexOf(TFloriaFTMLBinding(ABinding)) >= 0) then
    TFloriaFTMLBinding(ABinding).Enabled := AEnabled;
end;

procedure TFloriaFTMLBindingManager.EvaluateBinding(ABinding: TObject);
begin
  if (ABinding <> nil) and (ABinding is TFloriaFTMLBinding) and
     (FBindings <> nil) and (FBindings.IndexOf(TFloriaFTMLBinding(ABinding)) >= 0) then
    TFloriaFTMLBinding(ABinding).Evaluate();
end;

end.
