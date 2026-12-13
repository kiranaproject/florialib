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
  SysUtils, Classes, Generics.Collections, StrUtils, Floria.Toolkit.Types;

type
  { A single document to be embedded }
  TFtFTMLEmbedItem = record
    FormName: string;
    FileName: string;
    Source: string;
  end;
  PFtFTMLEmbedItem = ^TFtFTMLEmbedItem;

  { Tool engine that bundles .ftml files into Pascal units }
  TFtFTMLEmbedder = class
  private
    FItems: array of TFtFTMLEmbedItem;
    FItemCount: Int32;
    FBaseDir: string;

    function ExtractFormDirective(const ASource: string): string;
    function MakeArrayName(const AFormName: string): string;
    function SanitizeIdent(const S: string): string;
    function StripExt(const S: string): string;
    function ComputeStoredPath(const AFileName: string): string;
  public
    constructor Create();
    destructor Destroy(); override;

    procedure AddFile(const AFileName: string; const AFormName: string = '');
    procedure AddSource(const AName, AFileName: string; const ASource: string);
    procedure Clear();

    procedure EmitUnit(const AOutPasFile, AUnitName: string);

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
