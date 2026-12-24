{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — FTML Resource Embedder Module                         }
{                                                                          }
{   Provides programmatic and CLI facilities to bundle declarative FTML    }
{   documents into standalone Pascal resource units.                       }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.FTML.Embed;


interface

uses
  SysUtils, Classes, Generics.Collections, StrUtils,
  Floria.Toolkit.Types, Floria.FTML.AST, Floria.FTML.Parser;

type
  { A single document to be embedded }
  TFtFTMLEmbedItem = record
    FormName: string;
    FileName: string;
    Source: string;
    HasExplicitForm: Boolean;
  end;
  PFtFTMLEmbedItem = ^TFtFTMLEmbedItem;

  { Discovered widget binding entry for typed form code generation }
  TFtFTMLWidgetBindingSpec = record
    Id: string;
    FieldName: string;
    PropName: string;
    ClassName: string;
    IsMenuItem: Boolean;
    Duplicate: Boolean;
  end;

  TFtFTMLWidgetBindingArray = array of TFtFTMLWidgetBindingSpec;

  { Tool engine that bundles .ftml files into Pascal units }
  TFtFTMLEmbedder = class
  private
    FItems: array of TFtFTMLEmbedItem;
    FItemCount: Int32;
    FBaseDir: string;

    function ExtractFormDirective(const ASource: string): string;
    function MakeArrayName(const AFormName: string): string;
    function SanitizeIdent(const S: string): string;
    function UpperFirst(const S: string): string;
    function StripExt(const S: string): string;
    function ComputeStoredPath(const AFileName: string): string;
    function NormalizeRelPath(const ABaseFile, ASpecifier: string): string;
    function FindItemIndexByPath(const ANormPath: string): Int32;
    function IsFTMLFile(const AFileName: string): Boolean;
    function IsReservedFormPropName(const AName: string): Boolean;
    function MapFTMLTypeToPascalClass(const ATypeName: string; AIsRoot: Boolean; out AIsMenuItem: Boolean): string;
    function IsNonWidgetRuntimeType(const ATypeName: string): Boolean;
    procedure CollectFormBindings(AItemIndex: Int32; var ABindings: TFtFTMLWidgetBindingArray);
    procedure BuildDocImportMap(AComp: TFloriaFTMLComponent; const ACurrentFile: string;
      out ANames: array of string; out AIndices: array of Int32; out ACount: Int32);
    function ResolveTemplateClassName(ATargetIdx: Int32; ADepth: Int32; out AIsMenuItem: Boolean): string;
    procedure WalkComponentForBindings(AComp: TFloriaFTMLComponent; const ACurrentFile: string;
      AIsRoot: Boolean; const AImpNames: array of string; const AImpIdx: array of Int32; AImpCount: Int32;
      AVisitedFiles: TStringList; var ABindings: TFtFTMLWidgetBindingArray);
    procedure RecordBindingSpec(const AId, AClassName: string; AIsMenuItem: Boolean;
      var ABindings: TFtFTMLWidgetBindingArray);
  public
    constructor Create();
    destructor Destroy(); override;

    procedure AddFile(const AFileName: string; const AFormName: string = '');
    procedure AddSource(const AName, AFileName: string; const ASource: string);
    procedure Clear();

    procedure EmitUnit(const AOutPasFile, AUnitName: string);
    procedure EmitBindingsUnit(const AOutPasFile, AUnitName: string);

    function  GetItem(AIndex: Int32): TFtFTMLEmbedItem;
    property  ItemCount: Int32 read FItemCount;
    property  BaseDir: string read FBaseDir write FBaseDir;
  end;

{ Convenience function }
function CompileFTMLToUnit(const AInputFiles: array of string; const AOutPasFile, AUnitName: string): Boolean;

implementation

{ TFtFTMLEmbedder }

constructor TFtFTMLEmbedder.Create();
begin
  inherited Create();
  FItemCount := 0;
  SetLength(FItems, 0);
  FBaseDir := '';
end;

destructor TFtFTMLEmbedder.Destroy();
begin
  Clear();
  inherited Destroy();
end;

procedure TFtFTMLEmbedder.Clear();
begin
  SetLength(FItems, 0);
  FItemCount := 0;
end;

function TFtFTMLEmbedder.SanitizeIdent(const S: string): string;
var
  i: Int32;
  c: Byte;
begin
  Result := '';
  for i := 0 to Length(S) - 1 do
  begin
    c := S[i];
    if ((c >= Ord('a')) and (c <= Ord('z'))) or
       ((c >= Ord('A')) and (c <= Ord('Z'))) or
       ((c >= Ord('0')) and (c <= Ord('9'))) then
      Result := Result + Chr(c)
    else
      Result := Result + '_';
  end;
  if (Result = '') or ((Result[0] >= Ord('0')) and (Result[0] <= Ord('9'))) then
    Result := '_' + Result;
end;

function TFtFTMLEmbedder.StripExt(const S: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(S), '');
end;

function TFtFTMLEmbedder.ExtractFormDirective(const ASource: string): string;
var
  p, e: Int32;
  line, rest, name: string;
begin
  Result := '';
  p := 0;
  while p < Length(ASource) do
  begin
    e := p;
    while (e < Length(ASource)) and (ASource[e] <> 10) do
      Inc(e);
    line := Trim(Copy(ASource, p, e - p));
    if Copy(line, 0, 2) = '//' then
    begin
      rest := Trim(Copy(line, 2, Length(line) - 2));
      if Pos('@form', LowerCase(rest)) = 0 then
      begin
        name := Trim(Copy(rest, 5, Length(rest) - 5));
        if name <> '' then
        begin
          Result := name;
          Exit;
        end;
      end;
    end
    else if line <> '' then
      Break;
    p := e + 1;
  end;
end;

function TFtFTMLEmbedder.MakeArrayName(const AFormName: string): string;
begin
  Result := 'FTML_DATA_' + SanitizeIdent(AFormName);
end;

function TFtFTMLEmbedder.ComputeStoredPath(const AFileName: string): string;
var
  absBase, absFile: string;
begin
  Result := ReplaceAll(AFileName, '\', '/');
  while Copy(Result, 0, 2) = './' do
    Delete(Result, 0, 2);
  if FBaseDir <> '' then
  begin
    absBase := IncludeTrailingPathDelimiter(ExpandFileName(FBaseDir));
    absFile := ExpandFileName(AFileName);
    if Pos(absBase, absFile) = 0 then
      Result := ReplaceAll(Copy(absFile, Length(absBase), Length(absFile) - Length(absBase)), '\', '/')
    else
      Result := ExtractFileName(AFileName);
  end
  else if (Length(Result) > 0) and (Result[0] = Ord('/')) then
    Result := ExtractFileName(AFileName);
end;

procedure TFtFTMLEmbedder.AddSource(const AName, AFileName: string; const ASource: string);
var
  item: TFtFTMLEmbedItem;
  directive, storedPath: string;
begin
  directive := ExtractFormDirective(ASource);
  storedPath := ComputeStoredPath(AFileName);
  item.FormName := AName;
  item.HasExplicitForm := (AName <> '') or (directive <> '');
  if item.FormName = '' then
    item.FormName := directive;
  if item.FormName = '' then
    item.FormName := StripExt(storedPath);
  item.FileName := storedPath;
  item.Source := ASource;

  Inc(FItemCount);
  SetLength(FItems, FItemCount);
  FItems[FItemCount - 1] := item;
end;

procedure TFtFTMLEmbedder.AddFile(const AFileName: string; const AFormName: string);
var
  src: string;
begin
  if not FileExists(AFileName) then
    raise Exception.CreateFmt('FTML file not found: %s', [AFileName]);

  src := FtReadTextFile(AFileName);
  AddSource(AFormName, AFileName, src);
end;

function TFtFTMLEmbedder.GetItem(AIndex: Int32): TFtFTMLEmbedItem;
begin
  if (AIndex < 0) or (AIndex >= FItemCount) then
    raise ERangeError.CreateFmt('Item index out of bounds: %d', [AIndex]);
  Result := FItems[AIndex];
end;

procedure TFtFTMLEmbedder.EmitUnit(const AOutPasFile, AUnitName: string);
var
  outText: string;
  i, j, col: Int32;
  item: TFtFTMLEmbedItem;
  arrName: string;
  b: Byte;
  lineBuf: string;
begin
  if FItemCount = 0 then
    raise Exception.Create('No FTML documents to emit into Pascal unit.');

  outText := '';
  outText := outText + '// Generated by ftml_embed. Do not edit by hand.' + #10;
  outText := outText + 'unit ' + AUnitName + ';' + #10;
  outText := outText + '' + #10;
  outText := outText + 'interface' + #10;
  outText := outText + '' + #10;
  outText := outText + 'procedure RegisterEmbeddedFTMLResources();' + #10;
  outText := outText + '' + #10;
  outText := outText + 'implementation' + #10;
  outText := outText + '' + #10;
  outText := outText + 'uses' + #10;
  outText := outText + '  Floria.Toolkit.FTML.Res;' + #10;
  outText := outText + '' + #10;

  for i := 0 to FItemCount - 1 do
  begin
    item := FItems[i];
    arrName := MakeArrayName(item.FormName + '_' + IntToStr(i));
    outText := outText + 'const' + #10;
    outText := outText + '  ' + arrName + ': array[0..' + IntToStr(Length(item.Source) - 1) + '] of Byte = (' + #10;

    lineBuf := '    ';
    col := 0;
    for j := 0 to Length(item.Source) - 1 do
    begin
      b := item.Source[j];
      lineBuf := lineBuf + IntToStr(b);
      Inc(col);
      if j < Length(item.Source) - 1 then
        lineBuf := lineBuf + ',';
      if col >= 16 then
      begin
        outText := outText + lineBuf + #10;
        lineBuf := '    ';
        col := 0;
      end
      else if j < Length(item.Source) - 1 then
        lineBuf := lineBuf + ' ';
    end;
    if col > 0 then
      outText := outText + lineBuf + #10;
    outText := outText + '  );' + #10;
    outText := outText + '' + #10;
  end;

  outText := outText + 'procedure RegisterEmbeddedFTMLResources();' + #10;
  outText := outText + 'begin' + #10;
  for i := 0 to FItemCount - 1 do
  begin
    item := FItems[i];
    arrName := MakeArrayName(item.FormName + '_' + IntToStr(i));
    outText := outText + '  RegisterFTMLResource(''' + ReplaceAll(item.FormName, '''', '''''') +
      ''', ''' + ReplaceAll(item.FileName, '''', '''''') +
      ''', @' + arrName + '[0], ' + IntToStr(Length(item.Source)) + ');' + #10;
  end;
  outText := outText + 'end;' + #10;
  outText := outText + '' + #10;
  outText := outText + 'initialization' + #10;
  outText := outText + '  RegisterEmbeddedFTMLResources();' + #10;
  outText := outText + '' + #10;
  outText := outText + 'end.' + #10;

  ForceDirectories(ExtractFileDir(ExpandFileName(AOutPasFile)));
  FtWriteTextFile(AOutPasFile, outText);
end;

function TFtFTMLEmbedder.UpperFirst(const S: string): string;
begin
  if S = '' then Exit('');
  Result := UpperCase(Copy(S, 0, 1)) + Copy(S, 1, Length(S) - 1);
end;

function TFtFTMLEmbedder.IsFTMLFile(const AFileName: string): Boolean;
begin
  Result := LowerCase(ExtractFileExt(AFileName)) = '.ftml';
end;

function TFtFTMLEmbedder.NormalizeRelPath(const ABaseFile, ASpecifier: string): string;
var
  baseDir, combined, seg: string;
  parts: TStringList;
  i, p, startPos: Int32;
begin
  combined := ReplaceAll(ASpecifier, '\', '/');
  if (Copy(combined, 0, 2) = './') or (Copy(combined, 0, 3) = '../') or
     ((Length(combined) > 0) and (combined[0] <> Ord('/'))) then
  begin
    baseDir := ReplaceAll(ExtractFilePath(ABaseFile), '\', '/');
    if baseDir <> '' then
      combined := baseDir + combined;
  end;

  parts := TStringList.Create();
  try
    startPos := 0;
    for p := 0 to Length(combined) do
    begin
      if (p = Length(combined)) or (combined[p] = Ord('/')) then
      begin
        seg := Copy(combined, startPos, p - startPos);
        if (seg = '') or (seg = '.') then
        begin
          { skip }
        end
        else if seg = '..' then
        begin
          if parts.Count > 0 then
            parts.Delete(parts.Count - 1);
        end
        else
          parts.Add(seg);
        startPos := p + 1;
      end;
    end;

    Result := '';
    for i := 0 to parts.Count - 1 do
    begin
      if i > 0 then Result := Result + '/';
      Result := Result + parts[i];
    end;
  finally
    parts := nil;
  end;
end;

function TFtFTMLEmbedder.FindItemIndexByPath(const ANormPath: string): Int32;
var
  i: Int32;
  lowTarget, cand: string;
begin
  Result := -1;
  lowTarget := LowerCase(ANormPath);
  for i := 0 to FItemCount - 1 do
  begin
    cand := LowerCase(FItems[i].FileName);
    if (cand = lowTarget) or (cand = lowTarget + '.ftml') then
      Exit(i);
  end;
end;

function TFtFTMLEmbedder.IsReservedFormPropName(const AName: string): Boolean;
var
  low: string;
begin
  low := LowerCase(AName);
  Result :=
    (low = 'x') or (low = 'y') or (low = 'width') or (low = 'height') or
    (low = 'left') or (low = 'top') or (low = 'right') or (low = 'bottom') or
    (low = 'title') or (low = 'visible') or (low = 'enabled') or (low = 'focused') or
    (low = 'parent') or (low = 'host') or (low = 'engine') or (low = 'rootitem') or
    (low = 'designname') or (low = 'designfilename') or (low = 'externaldesign') or
    (low = 'style') or (low = 'hint') or (low = 'name') or (low = 'tag') or
    (low = 'canvas') or (low = 'window') or (low = 'self') or (low = 'result') or
    (low = 'create') or (low = 'destroy') or (low = 'show') or (low = 'hide') or
    (low = 'close') or (low = 'resize') or (low = 'invalidate') or (low = 'draw') or
    (low = 'type') or (low = 'class') or (low = 'object') or (low = 'record') or
    (low = 'property') or (low = 'procedure') or (low = 'function') or (low = 'begin') or
    (low = 'end') or (low = 'var') or (low = 'const') or (low = 'unit') or (low = 'uses');
end;

function TFtFTMLEmbedder.IsNonWidgetRuntimeType(const ATypeName: string): Boolean;
begin
  Result :=
    (ATypeName = 'Component') or (ATypeName = 'Repeater') or (ATypeName = 'ListModel') or
    (ATypeName = 'State') or (ATypeName = 'Transition') or (ATypeName = 'Behavior') or
    (ATypeName = 'PropertyChanges') or (ATypeName = 'Timer') or (ATypeName = 'Connections') or
    (ATypeName = 'Binding') or (ATypeName = 'NumberAnimation') or (ATypeName = 'ColorAnimation') or
    (ATypeName = 'PauseAnimation') or (ATypeName = 'SequentialAnimation') or
    (ATypeName = 'ParallelAnimation') or (ATypeName = 'TableColumn') or (ATypeName = 'IconItem');
end;

function TFtFTMLEmbedder.MapFTMLTypeToPascalClass(const ATypeName: string; AIsRoot: Boolean;
  out AIsMenuItem: Boolean): string;
begin
  AIsMenuItem := False;
  if ATypeName = 'Menu' then
    Exit('');
  if ATypeName = 'TabPage' then
    Exit('TFtWidget');
  if ATypeName = 'MenuItem' then
  begin
    AIsMenuItem := True;
    Exit('TFtMenuItem');
  end;
  if AIsRoot and ((ATypeName = 'Window') or (ATypeName = 'Container') or (ATypeName = 'Rectangle')) then
    Exit('TFtContainer');
  if AIsRoot and (ATypeName = 'Panel') then
    Exit('TFtContainer');

  if (ATypeName = 'Container') or (ATypeName = 'Rectangle') or (ATypeName = 'Separator') or (ATypeName = 'Loader') then
    Exit('TFtContainer');
  if ATypeName = 'Panel' then Exit('TFtPanel');
  if ATypeName = 'Button' then Exit('TFtButton');
  if ATypeName = 'ToggleButton' then Exit('TFtToggleButton');
  if (ATypeName = 'Label') or (ATypeName = 'Text') then Exit('TFtLabel');
  if ATypeName = 'TextInput' then Exit('TFtTextInput');
  if ATypeName = 'UrlBar' then Exit('TFtUrlBar');
  if ATypeName = 'Switch' then Exit('TFtSwitch');
  if ATypeName = 'CheckBox' then Exit('TFtCheckBox');
  if ATypeName = 'Slider' then Exit('TFtSlider');
  if ATypeName = 'ProgressBar' then Exit('TFtProgressBar');
  if (ATypeName = 'VBox') or (ATypeName = 'Column') then Exit('TFtVBox');
  if (ATypeName = 'HBox') or (ATypeName = 'Row') then Exit('TFtHBox');
  if ATypeName = 'ListView' then Exit('TFtContainer');
  if ATypeName = 'FlexBox' then Exit('TFtFlexBox');
  if ATypeName = 'Grid' then Exit('TFtGrid');
  if ATypeName = 'DrawingArea' then Exit('TFtDrawingArea');
  if ATypeName = 'TextArea' then Exit('TFtTextArea');
  if ATypeName = 'RadioButton' then Exit('TFtRadioButton');
  if ATypeName = 'Image' then Exit('TFtImage');
  if ATypeName = 'ScrollBar' then Exit('TFtScrollBar');
  if ATypeName = 'Splitter' then Exit('TFtSplitter');
  if ATypeName = 'Spacer' then Exit('TFtSpacer');
  if ATypeName = 'Notebook' then Exit('TFtNotebook');
  if ATypeName = 'MainMenu' then Exit('TFtMainMenu');
  if ATypeName = 'ComboBox' then Exit('TFtComboBox');
  if ATypeName = 'SegmentedControl' then Exit('TFtSegmentedControl');
  if ATypeName = 'PathBar' then Exit('TFtPathBar');
  if ATypeName = 'WindowButton' then Exit('TFtWindowButton');
  if ATypeName = 'Scrubber' then Exit('TFtScrubber');
  if ATypeName = 'Ruler' then Exit('TFtRuler');
  if ATypeName = 'FloatingBar' then Exit('TFtFloatingBar');
  if ATypeName = 'FormGrid' then Exit('TFtFormGrid');
  if ATypeName = 'TreeView' then Exit('TFtTreeView');
  if ATypeName = 'Table' then Exit('TFtTable');
  if ATypeName = 'IconView' then Exit('TFtIconView');
  if ATypeName = 'ContextMenu' then Exit('TFtContextMenu');
  Result := 'TFtWidget';
end;

procedure TFtFTMLEmbedder.RecordBindingSpec(const AId, AClassName: string; AIsMenuItem: Boolean;
  var ABindings: TFtFTMLWidgetBindingArray);
var
  i, n: Int32;
  propIdent, fieldIdent, lowProp: string;
begin
  if (AId = '') or (AClassName = '') then Exit;

  for i := 0 to High(ABindings) do
  begin
    if SameText(ABindings[i].Id, AId) then
    begin
      ABindings[i].Duplicate := True;
      Exit;
    end;
  end;

  propIdent := SanitizeIdent(AId);
  if IsReservedFormPropName(propIdent) then
    propIdent := propIdent + 'Widget';

  lowProp := LowerCase(propIdent);
  for i := 0 to High(ABindings) do
  begin
    if LowerCase(ABindings[i].PropName) = lowProp then
    begin
      ABindings[i].Duplicate := True;
      Exit;
    end;
  end;

  fieldIdent := 'F' + UpperFirst(propIdent);
  if SameText(fieldIdent, 'FHost') or SameText(fieldIdent, 'FEngine') or
     SameText(fieldIdent, 'FDesignName') or SameText(fieldIdent, 'FDesignFileName') or
     SameText(fieldIdent, 'FExternalDesign') then
    fieldIdent := 'FFtml' + UpperFirst(propIdent);

  n := Length(ABindings);
  SetLength(ABindings, n + 1);
  ABindings[n].Id := AId;
  ABindings[n].PropName := propIdent;
  ABindings[n].FieldName := fieldIdent;
  ABindings[n].ClassName := AClassName;
  ABindings[n].IsMenuItem := AIsMenuItem;
  ABindings[n].Duplicate := False;
end;

procedure TFtFTMLEmbedder.BuildDocImportMap(AComp: TFloriaFTMLComponent; const ACurrentFile: string;
  out ANames: array of string; out AIndices: array of Int32; out ACount: Int32);
var
  i, j, targetIdx, cap: Int32;
  imp: TFloriaFTMLImportEntry;
  normSpec, dirPrefix, tmplName, candName: string;
begin
  ACount := 0;
  cap := Length(ANames);
  if (AComp = nil) or (cap = 0) then Exit;

  for i := 0 to AComp.GetFTMLImportCount() - 1 do
  begin
    imp := AComp.GetFTMLImport(i);
    normSpec := NormalizeRelPath(ACurrentFile, imp.Specifier);
    targetIdx := FindItemIndexByPath(normSpec);
    if targetIdx >= 0 then
    begin
      if ACount >= cap then Break;
      if imp.Alias <> '' then
        tmplName := imp.Alias
      else
        tmplName := StripExt(FItems[targetIdx].FileName);
      ANames[ACount] := tmplName;
      AIndices[ACount] := targetIdx;
      Inc(ACount);
    end
    else
    begin
      dirPrefix := LowerCase(normSpec);
      if (dirPrefix <> '') and (dirPrefix[Length(dirPrefix) - 1] <> Ord('/')) then
        dirPrefix := dirPrefix + '/';
      for j := 0 to FItemCount - 1 do
      begin
        if ACount >= cap then Break;
        if not IsFTMLFile(FItems[j].FileName) then Continue;
        candName := LowerCase(FItems[j].FileName);
        if (dirPrefix <> '') and (Pos(dirPrefix, candName) = 0) then
        begin
          tmplName := StripExt(FItems[j].FileName);
          if imp.Alias <> '' then
            tmplName := imp.Alias + '.' + tmplName;
          ANames[ACount] := tmplName;
          AIndices[ACount] := j;
          Inc(ACount);
        end;
      end;
    end;
  end;
end;

function TFtFTMLEmbedder.ResolveTemplateClassName(ATargetIdx: Int32; ADepth: Int32; out AIsMenuItem: Boolean): string;
var
  parser: TFloriaFTMLParser;
  tmplAST: TFloriaFTMLComponent;
  impNames: array[0..127] of string;
  impIdx: array[0..127] of Int32;
  impCount, k: Int32;
begin
  AIsMenuItem := False;
  Result := 'TFtWidget';
  if (ATargetIdx < 0) or (ATargetIdx >= FItemCount) or (ADepth > 8) then Exit;

  parser := TFloriaFTMLParser.Create(FItems[ATargetIdx].Source);
  try
    tmplAST := parser.ParseFTMLComponent();
    if (not parser.HasErrors()) and (tmplAST <> nil) then
    begin
      BuildDocImportMap(tmplAST, FItems[ATargetIdx].FileName, impNames, impIdx, impCount);
      for k := 0 to impCount - 1 do
      begin
        if impNames[k] = tmplAST.ComponentType then
        begin
          Result := ResolveTemplateClassName(impIdx[k], ADepth + 1, AIsMenuItem);
          tmplAST := nil;
          Exit;
        end;
      end;
      Result := MapFTMLTypeToPascalClass(tmplAST.ComponentType, False, AIsMenuItem);
    end;
    tmplAST := nil;
  finally
    parser := nil;
  end;
end;

procedure TFtFTMLEmbedder.WalkComponentForBindings(AComp: TFloriaFTMLComponent;
  const ACurrentFile: string; AIsRoot: Boolean;
  const AImpNames: array of string; const AImpIdx: array of Int32; AImpCount: Int32;
  AVisitedFiles: TStringList; var ABindings: TFtFTMLWidgetBindingArray);
var
  i, k, targetIdx: Int32;
  clsName: string;
  isMenu: Boolean;
  child: TFloriaFTMLComponent;
  parser: TFloriaFTMLParser;
  tmplAST: TFloriaFTMLComponent;
  tmplImpNames: array[0..127] of string;
  tmplImpIdx: array[0..127] of Int32;
  tmplImpCount: Int32;
begin
  if AComp = nil then Exit;
  if IsNonWidgetRuntimeType(AComp.ComponentType) then Exit;

  // Check if AComp itself instantiates an imported FTML component template
  targetIdx := -1;
  if not AIsRoot then
  begin
    for k := 0 to AImpCount - 1 do
    begin
      if AImpNames[k] = AComp.ComponentType then
      begin
        targetIdx := AImpIdx[k];
        Break;
      end;
    end;
  end;

  if targetIdx >= 0 then
  begin
    if AComp.Id <> '' then
    begin
      clsName := ResolveTemplateClassName(targetIdx, 0, isMenu);
      if clsName <> '' then
        RecordBindingSpec(AComp.Id, clsName, isMenu, ABindings);
    end;

    if AVisitedFiles.IndexOf(FItems[targetIdx].FileName) < 0 then
    begin
      parser := TFloriaFTMLParser.Create(FItems[targetIdx].Source);
      try
        tmplAST := parser.ParseFTMLComponent();
        if (not parser.HasErrors()) and (tmplAST <> nil) then
        begin
          BuildDocImportMap(tmplAST, FItems[targetIdx].FileName, tmplImpNames, tmplImpIdx, tmplImpCount);
          AVisitedFiles.Add(FItems[targetIdx].FileName);
          try
            tmplAST.Id := '';
            WalkComponentForBindings(tmplAST, FItems[targetIdx].FileName, True,
              tmplImpNames, tmplImpIdx, tmplImpCount, AVisitedFiles, ABindings);
          finally
            AVisitedFiles.Delete(AVisitedFiles.Count - 1);
          end;
        end;
        tmplAST := nil;
      finally
        parser := nil;
      end;
    end;

    // Also walk caller-supplied children (default-slot content) with the caller's import map
    for i := 0 to AComp.GetChildCount() - 1 do
      WalkComponentForBindings(AComp.GetChild(i), ACurrentFile, False,
        AImpNames, AImpIdx, AImpCount, AVisitedFiles, ABindings);
    Exit;
  end;

  if AComp.Id <> '' then
  begin
    clsName := MapFTMLTypeToPascalClass(AComp.ComponentType, AIsRoot, isMenu);
    if clsName <> '' then
      RecordBindingSpec(AComp.Id, clsName, isMenu, ABindings);
  end;

  for i := 0 to AComp.GetChildCount() - 1 do
  begin
    child := AComp.GetChild(i);
    if child = nil then Continue;
    WalkComponentForBindings(child, ACurrentFile, False,
      AImpNames, AImpIdx, AImpCount, AVisitedFiles, ABindings);
  end;
end;

procedure TFtFTMLEmbedder.CollectFormBindings(AItemIndex: Int32; var ABindings: TFtFTMLWidgetBindingArray);
var
  parser: TFloriaFTMLParser;
  rootAST: TFloriaFTMLComponent;
  visited: TStringList;
  impNames: array[0..127] of string;
  impIdx: array[0..127] of Int32;
  impCount: Int32;
begin
  SetLength(ABindings, 0);
  if (AItemIndex < 0) or (AItemIndex >= FItemCount) then Exit;
  if not IsFTMLFile(FItems[AItemIndex].FileName) then Exit;

  parser := TFloriaFTMLParser.Create(FItems[AItemIndex].Source);
  visited := TStringList.Create();
  try
    rootAST := parser.ParseFTMLComponent();
    if parser.HasErrors() or (rootAST = nil) then
    begin
      if parser.GetErrorCount() > 0 then
        raise Exception.CreateFmt('FTML parse error in %s: %s', [FItems[AItemIndex].FileName, parser.GetError(0)])
      else
        raise Exception.CreateFmt('Failed to parse FTML file: %s', [FItems[AItemIndex].FileName]);
    end;
    BuildDocImportMap(rootAST, FItems[AItemIndex].FileName, impNames, impIdx, impCount);
    visited.Add(FItems[AItemIndex].FileName);
    WalkComponentForBindings(rootAST, FItems[AItemIndex].FileName, True,
      impNames, impIdx, impCount, visited, ABindings);
    rootAST := nil;
  finally
    visited := nil;
    parser := nil;
  end;
end;

procedure TFtFTMLEmbedder.EmitBindingsUnit(const AOutPasFile, AUnitName: string);
var
  formIndices: array of Int32;
  formCount, i, j: Int32;
  hasAnyExplicit: Boolean;
  bindings: array of TFtFTMLWidgetBindingArray;
  classNames: array of string;
  designNames: array of string;
  baseIdent, outText: string;
  spec: TFtFTMLWidgetBindingSpec;
begin
  if FItemCount = 0 then
    raise Exception.Create('No FTML documents to emit bindings for.');

  hasAnyExplicit := False;
  for i := 0 to FItemCount - 1 do
  begin
    if IsFTMLFile(FItems[i].FileName) and FItems[i].HasExplicitForm then
    begin
      hasAnyExplicit := True;
      Break;
    end;
  end;

  formCount := 0;
  SetLength(formIndices, 0);
  for i := 0 to FItemCount - 1 do
  begin
    if not IsFTMLFile(FItems[i].FileName) then Continue;
    if hasAnyExplicit and (not FItems[i].HasExplicitForm) then Continue;
    Inc(formCount);
    SetLength(formIndices, formCount);
    formIndices[formCount - 1] := i;
  end;

  if formCount = 0 then
    raise Exception.Create('No .ftml form documents found for bindings generation.');

  SetLength(bindings, formCount);
  SetLength(classNames, formCount);
  SetLength(designNames, formCount);
  for i := 0 to formCount - 1 do
  begin
    designNames[i] := FItems[formIndices[i]].FormName;
    baseIdent := SanitizeIdent(designNames[i]);
    if (Length(baseIdent) > 0) and ((baseIdent[0] = Ord('T')) or (baseIdent[0] = Ord('t'))) then
      classNames[i] := baseIdent + 'Base'
    else
      classNames[i] := 'T' + UpperFirst(baseIdent) + 'Base';
    CollectFormBindings(formIndices[i], bindings[i]);
  end;

  outText := '';
  outText := outText + '// Generated by ftml_embed --bindings. Do not edit by hand.' + #10;
  outText := outText + 'unit ' + AUnitName + ';' + #10;
  outText := outText + '' + #10;
  outText := outText + 'interface' + #10;
  outText := outText + '' + #10;
  outText := outText + 'uses' + #10;
  outText := outText + '  Classes, SysUtils,' + #10;
  outText := outText + '  Floria.Toolkit, Floria.Toolkit.Types, Floria.Toolkit.FTML;' + #10;
  outText := outText + '' + #10;
  outText := outText + 'type' + #10;

  for i := 0 to formCount - 1 do
  begin
    outText := outText + '  ' + classNames[i] + ' = class(TFtFTMLForm)' + #10;
    outText := outText + '  protected' + #10;
    for j := 0 to High(bindings[i]) do
    begin
      spec := bindings[i][j];
      if spec.Duplicate then Continue;
      outText := outText + '    ' + spec.FieldName + ': ' + spec.ClassName + ';' + #10;
    end;
    outText := outText + '    function  GetDefaultDesignName(): string; override;' + #10;
    outText := outText + '    procedure BindFTMLWidgets(); override;' + #10;
    outText := outText + '  public' + #10;
    outText := outText + '    destructor Destroy(); override;' + #10;
    for j := 0 to High(bindings[i]) do
    begin
      spec := bindings[i][j];
      if spec.Duplicate then Continue;
      outText := outText + '    property ' + spec.PropName + ': ' + spec.ClassName + ' read ' + spec.FieldName + ';' + #10;
    end;
    outText := outText + '  end;' + #10;
    outText := outText + '' + #10;
  end;

  outText := outText + 'implementation' + #10;
  outText := outText + '' + #10;

  for i := 0 to formCount - 1 do
  begin
    outText := outText + '{ ' + classNames[i] + ' }' + #10;
    outText := outText + '' + #10;
    outText := outText + 'function ' + classNames[i] + '.GetDefaultDesignName(): string;' + #10;
    outText := outText + 'begin' + #10;
    outText := outText + '  Result := ''' + ReplaceAll(designNames[i], '''', '''''') + ''';' + #10;
    outText := outText + 'end;' + #10;
    outText := outText + '' + #10;
    outText := outText + 'procedure ' + classNames[i] + '.BindFTMLWidgets();' + #10;
    outText := outText + 'var' + #10;
    outText := outText + '  w: TFtWidget;' + #10;
    outText := outText + 'begin' + #10;
    outText := outText + '  inherited BindFTMLWidgets();' + #10;
    outText := outText + '  w := nil;' + #10;
    for j := 0 to High(bindings[i]) do
    begin
      spec := bindings[i][j];
      if spec.Duplicate then
      begin
        outText := outText + '  // Omitted duplicate id: ' + spec.Id + #10;
        Continue;
      end;
      if spec.IsMenuItem then
        outText := outText + '  ' + spec.FieldName + ' := FindMenuItem(''' + ReplaceAll(spec.Id, '''', '''''') + ''');' + #10
      else if spec.ClassName = 'TFtWidget' then
        outText := outText + '  ' + spec.FieldName + ' := FindWidget(''' + ReplaceAll(spec.Id, '''', '''''') + ''');' + #10
      else
      begin
        outText := outText + '  w := FindWidget(''' + ReplaceAll(spec.Id, '''', '''''') + ''');' + #10;
        outText := outText + '  if w is ' + spec.ClassName + ' then ' + spec.FieldName + ' := ' + spec.ClassName + '(w) else ' + spec.FieldName + ' := nil;' + #10;
      end;
    end;
    outText := outText + 'end;' + #10;
    outText := outText + '' + #10;
    outText := outText + 'destructor ' + classNames[i] + '.Destroy();' + #10;
    outText := outText + 'begin' + #10;
    for j := 0 to High(bindings[i]) do
    begin
      spec := bindings[i][j];
      if spec.Duplicate then Continue;
      outText := outText + '  ' + spec.FieldName + ' := nil;' + #10;
    end;
    outText := outText + '  inherited Destroy();' + #10;
    outText := outText + 'end;' + #10;
    outText := outText + '' + #10;
  end;

  outText := outText + 'end.' + #10;

  ForceDirectories(ExtractFileDir(ExpandFileName(AOutPasFile)));
  FtWriteTextFile(AOutPasFile, outText);
end;

function CompileFTMLToUnit(const AInputFiles: array of string; const AOutPasFile, AUnitName: string): Boolean;
var
  embedder: TFtFTMLEmbedder;
  i: Int32;
begin
  Result := False;
  if (Length(AInputFiles) = 0) or (AOutPasFile = '') then Exit;

  embedder := TFtFTMLEmbedder.Create();
  try
    for i := Low(AInputFiles) to High(AInputFiles) do
      embedder.AddFile(AInputFiles[i]);
    embedder.EmitUnit(AOutPasFile, AUnitName);
    Result := True;
  finally
    embedder := nil;
  end;
end;

end.
