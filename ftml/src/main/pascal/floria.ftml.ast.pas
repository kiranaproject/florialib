{ ************************************************************************** }
{                                                                          }
{   Floria FTML — Declarative Component Abstract Syntax Tree (AST)         }
{   (Floria Toolkit Markup Language)                                       }
{                                                                          }
{   Defines AST node types for declarative FTML components, property       }
{   declarations, signals, and component/script imports.                   }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.FTML.AST;

interface

uses
  Classes, SysUtils, Generics.Collections, floria.js.ast;

type
  TFloriaFTMLPropFlag = (fpfReadOnly, fpfRequired, fpfDefault, fpfAlias);
  TFloriaFTMLPropFlags = set of TFloriaFTMLPropFlag;

  { Declarative Property Binding: width: parent.width - 20 }
  TFloriaFTMLProperty = record
    Name: string;
    PropType: string;
    Flags: TFloriaFTMLPropFlags;
    AliasTargetItem: string;
    AliasTargetProp: string;
    Expression: TFloriaJSExprNode;
  end;

  { Declarative Signal Declaration: signal activated(int index, string label) }
  TFloriaFTMLSignalDecl = record
    SignalName: string;
    ParamNames: array of string;
  end;

  // Declarative Signal Handler: onClicked: { count += 1; }
  TFloriaFTMLSignal = record
    SignalName: string;
    Handler: TFloriaJSStmtNode;
  end;

  TFloriaFTMLImportEntry = record
    Specifier: string;
    Alias: string;
    Line: Int32;
    Column: Int32;
  end;

  // Declarative Component: Rectangle { width: 100; ... }
  TFloriaFTMLComponent = class
  private
    FLine: Int32;
    FColumn: Int32;
    FComponentType: string;
    FId: string;
    FProperties: array of TFloriaFTMLProperty;
    FPropCount: Int32;
    FSignals: array of TFloriaFTMLSignal;
    FSignalCount: Int32;
    FSignalDecls: array of TFloriaFTMLSignalDecl;
    FSignalDeclCount: Int32;
    FFunctions: TList<TFloriaJSFunctionDecl>;
    FChildren: TList<TFloriaFTMLComponent>;
    FJSImports: TList<TFloriaJSImportDecl>;
    FFTMLImports: array of TFloriaFTMLImportEntry;
    FFTMLImportCount: Int32;
  public
    constructor Create(const AComponentType: string; ALine, ACol: Int32);
    destructor Destroy(); override;

    procedure AddProperty(const AName: string; AExpr: TFloriaJSExprNode);
    procedure AddPropertySpec(const AName, APropType: string; AFlags: TFloriaFTMLPropFlags;
      const AAliasTargetItem, AAliasTargetProp: string; AExpr: TFloriaJSExprNode);
    procedure AddSignal(const ASignalName: string; AHandler: TFloriaJSStmtNode);
    procedure AddSignalDecl(const ASignalName: string; const AParamNames: array of string);
    procedure AddFunction(AFunc: TFloriaJSFunctionDecl);
    procedure AddChild(AChild: TFloriaFTMLComponent);
    procedure AddJSImport(ADecl: TFloriaJSImportDecl);
    procedure AddFTMLImport(const ASpecifier, AAlias: string; ALine: Int32 = 0; ACol: Int32 = 0);

    function  GetPropertyCount(): Int32;
    function  GetPropertyName(AIndex: Int32): string;
    function  GetPropertySpec(AIndex: Int32): TFloriaFTMLProperty;
    function  GetPropertyExpr(AIndex: Int32): TFloriaJSExprNode;
    function  HasPropertyName(const AName: string): Boolean;

    function  GetSignalCount(): Int32;
    function  GetSignalName(AIndex: Int32): string;
    function  GetSignalHandler(AIndex: Int32): TFloriaJSStmtNode;
    function  GetSignalDeclCount(): Int32;
    function  GetSignalDecl(AIndex: Int32): TFloriaFTMLSignalDecl;

    function  GetFunctionCount(): Int32;
    function  GetFunction(AIndex: Int32): TFloriaJSFunctionDecl;

    function  GetChildCount(): Int32;
    function  GetChild(AIndex: Int32): TFloriaFTMLComponent;

    function  GetJSImportCount(): Int32;
    function  GetJSImport(AIndex: Int32): TFloriaJSImportDecl;
    function  GetFTMLImportCount(): Int32;
    function  GetFTMLImport(AIndex: Int32): TFloriaFTMLImportEntry;

    property Line: Int32 read FLine write FLine;
    property Column: Int32 read FColumn write FColumn;
    property ComponentType: string read FComponentType write FComponentType;
    property Id: string read FId write FId;
  end;

implementation

{ TFloriaFTMLComponent }

constructor TFloriaFTMLComponent.Create(const AComponentType: string; ALine, ACol: Int32);
begin
  inherited Create();
  FLine := ALine;
  FColumn := ACol;
  FComponentType := AComponentType;
  FId := '';
  FPropCount := 0;
  SetLength(FProperties, 0);
  FSignalCount := 0;
  SetLength(FSignals, 0);
  FSignalDeclCount := 0;
  SetLength(FSignalDecls, 0);
  FFunctions := TList<TFloriaJSFunctionDecl>.Create();
  FChildren := TList<TFloriaFTMLComponent>.Create();
  FJSImports := TList<TFloriaJSImportDecl>.Create();
  FFTMLImportCount := 0;
  SetLength(FFTMLImports, 0);
end;

destructor TFloriaFTMLComponent.Destroy();
begin
  SetLength(FProperties, 0);
  SetLength(FSignals, 0);
  SetLength(FSignalDecls, 0);
  FFunctions := nil;
  FChildren := nil;
  FJSImports := nil;
  SetLength(FFTMLImports, 0);
  inherited Destroy();
end;

procedure TFloriaFTMLComponent.AddProperty(const AName: string; AExpr: TFloriaJSExprNode);
begin
  AddPropertySpec(AName, '', [], '', '', AExpr);
end;

procedure TFloriaFTMLComponent.AddPropertySpec(const AName, APropType: string;
  AFlags: TFloriaFTMLPropFlags; const AAliasTargetItem, AAliasTargetProp: string;
  AExpr: TFloriaJSExprNode);
begin
  if FPropCount >= Length(FProperties) then
    SetLength(FProperties, (FPropCount + 1) * 2);
  FProperties[FPropCount].Name := AName;
  FProperties[FPropCount].PropType := APropType;
  FProperties[FPropCount].Flags := AFlags;
  FProperties[FPropCount].AliasTargetItem := AAliasTargetItem;
  FProperties[FPropCount].AliasTargetProp := AAliasTargetProp;
  FProperties[FPropCount].Expression := AExpr;
  Inc(FPropCount);
end;

procedure TFloriaFTMLComponent.AddSignal(const ASignalName: string; AHandler: TFloriaJSStmtNode);
begin
  if FSignalCount >= Length(FSignals) then
    SetLength(FSignals, (FSignalCount + 1) * 2);
  FSignals[FSignalCount].SignalName := ASignalName;
  FSignals[FSignalCount].Handler := AHandler;
  Inc(FSignalCount);
end;

procedure TFloriaFTMLComponent.AddSignalDecl(const ASignalName: string;
  const AParamNames: array of string);
var
  k: Int32;
begin
  if FSignalDeclCount >= Length(FSignalDecls) then
    SetLength(FSignalDecls, (FSignalDeclCount + 1) * 2);
  FSignalDecls[FSignalDeclCount].SignalName := ASignalName;
  SetLength(FSignalDecls[FSignalDeclCount].ParamNames, Length(AParamNames));
  for k := 0 to High(AParamNames) do
    FSignalDecls[FSignalDeclCount].ParamNames[k] := AParamNames[k];
  Inc(FSignalDeclCount);
end;

procedure TFloriaFTMLComponent.AddChild(AChild: TFloriaFTMLComponent);
begin
  if (AChild <> nil) and (FChildren <> nil) then
    FChildren.Add(AChild);
end;

procedure TFloriaFTMLComponent.AddJSImport(ADecl: TFloriaJSImportDecl);
begin
  if (ADecl <> nil) and (FJSImports <> nil) then
    FJSImports.Add(ADecl);
end;

procedure TFloriaFTMLComponent.AddFTMLImport(const ASpecifier, AAlias: string;
  ALine: Int32; ACol: Int32);
begin
  if ASpecifier = '' then Exit;
  if FFTMLImportCount >= Length(FFTMLImports) then
    SetLength(FFTMLImports, (FFTMLImportCount + 1) * 2);
  FFTMLImports[FFTMLImportCount].Specifier := ASpecifier;
  FFTMLImports[FFTMLImportCount].Alias := AAlias;
  FFTMLImports[FFTMLImportCount].Line := ALine;
  FFTMLImports[FFTMLImportCount].Column := ACol;
  Inc(FFTMLImportCount);
end;

function TFloriaFTMLComponent.HasPropertyName(const AName: string): Boolean;
var
  i: Int32;
begin
  for i := 0 to FPropCount - 1 do
  begin
    if FProperties[i].Name = AName then
      Exit(True);
  end;
  Result := False;
end;

function TFloriaFTMLComponent.GetJSImportCount(): Int32;
begin
  if FJSImports <> nil then
    Result := FJSImports.Count
  else
    Result := 0;
end;

function TFloriaFTMLComponent.GetJSImport(AIndex: Int32): TFloriaJSImportDecl;
begin
  if (FJSImports <> nil) and (AIndex >= 0) and (AIndex < FJSImports.Count) then
    Result := TFloriaJSImportDecl(FJSImports[AIndex])
  else
    Result := nil;
end;

function TFloriaFTMLComponent.GetFTMLImportCount(): Int32;
begin
  Result := FFTMLImportCount;
end;

function TFloriaFTMLComponent.GetFTMLImport(AIndex: Int32): TFloriaFTMLImportEntry;
begin
  if (AIndex >= 0) and (AIndex < FFTMLImportCount) then
    Result := FFTMLImports[AIndex]
  else
  begin
    Result.Specifier := '';
    Result.Alias := '';
    Result.Line := 0;
    Result.Column := 0;
  end;
end;

function TFloriaFTMLComponent.GetPropertyCount(): Int32;
begin
  Result := FPropCount;
end;

function TFloriaFTMLComponent.GetPropertyName(AIndex: Int32): string;
begin
  if (AIndex >= 0) and (AIndex < FPropCount) then
    Result := FProperties[AIndex].Name
  else
    Result := '';
end;

function TFloriaFTMLComponent.GetPropertySpec(AIndex: Int32): TFloriaFTMLProperty;
begin
  if (AIndex >= 0) and (AIndex < FPropCount) then
    Result := FProperties[AIndex]
  else
  begin
    Result.Name := '';
    Result.PropType := '';
    Result.Flags := [];
    Result.AliasTargetItem := '';
    Result.AliasTargetProp := '';
    Result.Expression := nil;
  end;
end;

function TFloriaFTMLComponent.GetPropertyExpr(AIndex: Int32): TFloriaJSExprNode;
begin
  if (AIndex >= 0) and (AIndex < FPropCount) then
    Result := FProperties[AIndex].Expression
  else
    Result := nil;
end;

function TFloriaFTMLComponent.GetSignalCount(): Int32;
begin
  Result := FSignalCount;
end;

function TFloriaFTMLComponent.GetSignalName(AIndex: Int32): string;
begin
  if (AIndex >= 0) and (AIndex < FSignalCount) then
    Result := FSignals[AIndex].SignalName
  else
    Result := '';
end;

function TFloriaFTMLComponent.GetSignalHandler(AIndex: Int32): TFloriaJSStmtNode;
begin
  if (AIndex >= 0) and (AIndex < FSignalCount) then
    Result := FSignals[AIndex].Handler
  else
    Result := nil;
end;

function TFloriaFTMLComponent.GetSignalDeclCount(): Int32;
begin
  Result := FSignalDeclCount;
end;

function TFloriaFTMLComponent.GetSignalDecl(AIndex: Int32): TFloriaFTMLSignalDecl;
begin
  if (AIndex >= 0) and (AIndex < FSignalDeclCount) then
    Result := FSignalDecls[AIndex]
  else
  begin
    Result.SignalName := '';
    SetLength(Result.ParamNames, 0);
  end;
end;

function TFloriaFTMLComponent.GetChildCount(): Int32;
begin
  if FChildren <> nil then
    Result := FChildren.Count
  else
    Result := 0;
end;

function TFloriaFTMLComponent.GetChild(AIndex: Int32): TFloriaFTMLComponent;
begin
  if (FChildren <> nil) and (AIndex >= 0) and (AIndex < FChildren.Count) then
    Result := TFloriaFTMLComponent(FChildren[AIndex])
  else
    Result := nil;
end;

procedure TFloriaFTMLComponent.AddFunction(AFunc: TFloriaJSFunctionDecl);
begin
  if (AFunc <> nil) and (FFunctions <> nil) then
    FFunctions.Add(AFunc);
end;

function TFloriaFTMLComponent.GetFunctionCount(): Int32;
begin
  if FFunctions <> nil then
    Result := FFunctions.Count
  else
    Result := 0;
end;

function TFloriaFTMLComponent.GetFunction(AIndex: Int32): TFloriaJSFunctionDecl;
begin
  if (FFunctions <> nil) and (AIndex >= 0) and (AIndex < FFunctions.Count) then
    Result := TFloriaJSFunctionDecl(FFunctions[AIndex])
  else
    Result := nil;
end;

end.
