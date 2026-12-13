{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — FTML Resource Registry                                }
{                                                                          }
{   Stores FTML documents embedded into the executable as raw bytes,       }
{   mirroring the Lazarus .lfm embedding model. Generated resource units   }
{   (produced by tools/ftml_embed.pas) call RegisterFTMLResource() during   }
{   their initialization; TFtFTMLForm then loads the document by class.    }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.FTML.Res;


interface

uses
  Classes, SysUtils, Generics.Collections, StrUtils;

type
  { A single embedded FTML document. Data points at the static byte array
    emitted by the resource unit; it is never owned by the registry. }
  TFtFTMLResource = record
    Name: string;      // logical form name, e.g. 'TConsoleWindow'
    FileName: string;  // original file name, e.g. 'consolesama.ftml'
    Data: Pointer;     // UTF-8 bytes copied by the registry (not NUL-terminated)
    Size: Int32;
  end;
  PFtFTMLResource = ^TFtFTMLResource;

  { Register an embedded document. AName is matched case-insensitively. }
procedure RegisterFTMLResource(const AName, AFileName: string;
  AData: Pointer; ASize: Int32);

{ Look up an embedded document by form name. Returns False when missing. }
function FindFTMLResource(const AName: string; out AResource: TFtFTMLResource): Boolean;

{ Copy the source of an embedded document into ASource. Returns False when
  the name is unknown. }
function EmbeddedFTMLSource(const AName: string; out ASource, AFileName: string): Boolean;

{ Normalize a resource path using forward slashes and collapsed '.'/'..' segments. }
function NormalizeFTMLResourcePath(const APath: string): string;

{ Look up an embedded .ftml or .js/.mjs resource by relative path (case-sensitive
  path match first, then case-insensitive fallback on FileName/Name). }
function EmbeddedFTMLSourceByPath(const APath: string; out ASource, AResolvedPath: string): Boolean;

{ Populate APaths with embedded .ftml file paths matching directory ADirPath. }
function ListEmbeddedFTMLDir(const ADirPath: string; APaths: TStringList): Boolean;

{ List every registered form name (sorted, one per line). }
function EmbeddedFTMLNames: string;

{ Remove all registrations (used by tests). }
procedure ClearFTMLResources();

implementation

var
  GResources: TList<PFtFTMLResource> = nil;

procedure EnsureRegistry();
begin
  if GResources = nil then
    GResources := TList<PFtFTMLResource>.Create();
end;

function IndexOfResource(const AName: string): Int32;
var
  i: Int32;
begin
  Result := -1;
  if GResources = nil then Exit;
  for i := 0 to GResources.Count - 1 do
    if SameText(GResources[i]^.Name, AName) then
      Exit(i);
end;

procedure RegisterFTMLResource(const AName, AFileName: string;
  AData: Pointer; ASize: Int32);
var
  res: PFtFTMLResource;
  idx: Int32;
begin
  if (AName = '') or (AData = nil) or (ASize <= 0) then Exit;
  EnsureRegistry();

  idx := IndexOfResource(AName);
  if idx >= 0 then
  begin
    { Re-registration replaces the previous entry (useful for hot reload). }
    res := GResources[idx];
    res^.FileName := AFileName;
    if res^.Data <> nil then
      FreeMem(res^.Data);
    res^.Data := GetMem(ASize);
    Move(PByte(AData)^, PByte(res^.Data)^, ASize);
    res^.Size := ASize;
    Exit;
  end;

  New(res);
  res^.Name := AName;
  res^.FileName := AFileName;
  res^.Data := GetMem(ASize);
  Move(PByte(AData)^, PByte(res^.Data)^, ASize);
  res^.Size := ASize;
  GResources.Add(res);
end;

function FindFTMLResource(const AName: string; out AResource: TFtFTMLResource): Boolean;
var
  idx: Int32;
begin
  AResource.Name := '';
  AResource.FileName := '';
  AResource.Data := nil;
  AResource.Size := 0;
  Result := False;
  if (GResources = nil) or (AName = '') then Exit;
  idx := IndexOfResource(AName);
  if idx < 0 then Exit;
  AResource := GResources[idx]^;
  Result := True;
end;

function EmbeddedFTMLSource(const AName: string; out ASource, AFileName: string): Boolean;
var
  res: TFtFTMLResource;
begin
  ASource := '';
  AFileName := '';
  Result := FindFTMLResource(AName, res);
  if not Result then Exit;
  SetLength(ASource, res.Size);
  if res.Size > 0 then
    Move(PByte(res.Data)^, PByte(PChar(ASource))^, res.Size);
  AFileName := res.FileName;
end;

function NormalizeFTMLResourcePath(const APath: string): string;
var
  s, seg: string;
  parts, outParts: TList<string>;
  i: Int32;
begin
  s := ReplaceAll(Trim(APath), '\', '/');
  if s = '' then Exit('');

  parts := SplitChar(s, Ord('/'));
  outParts := TList<string>.Create();
  for i := 0 to parts.Count - 1 do
  begin
    seg := parts[i];
    if (seg = '') or (seg = '.') then
      Continue
    else if seg = '..' then
    begin
      if (outParts.Count > 0) and (outParts[outParts.Count - 1] <> '..') then
        outParts.Delete(outParts.Count - 1)
      else
        outParts.Add('..');
    end
    else
      outParts.Add(seg);
  end;

  Result := '';
  for i := 0 to outParts.Count - 1 do
  begin
    if i > 0 then Result := Result + '/';
    Result := Result + outParts[i];
  end;
end;

function EmbeddedFTMLSourceByPath(const APath: string; out ASource, AResolvedPath: string): Boolean;
var
  norm, resFile: string;
  i: Int32;
  res: PFtFTMLResource;
begin
  ASource := '';
  AResolvedPath := '';
  Result := False;
  if (GResources = nil) or (APath = '') then Exit;

  norm := NormalizeFTMLResourcePath(APath);
  for i := 0 to GResources.Count - 1 do
  begin
    res := GResources[i];
    resFile := NormalizeFTMLResourcePath(res^.FileName);
    if (resFile = norm) or SameText(resFile, norm) then
    begin
      SetLength(ASource, res^.Size);
      if res^.Size > 0 then
        Move(PByte(res^.Data)^, PByte(PChar(ASource))^, res^.Size);
      AResolvedPath := resFile;
      Exit(True);
    end;
  end;

  if EmbeddedFTMLSource(norm, ASource, resFile) then
  begin
    AResolvedPath := NormalizeFTMLResourcePath(resFile);
    if AResolvedPath = '' then
      AResolvedPath := norm;
    Exit(True);
  end;
end;

function ListEmbeddedFTMLDir(const ADirPath: string; APaths: TStringList): Boolean;
var
  normDir, prefix, resFile, rest: string;
  i: Int32;
  res: PFtFTMLResource;
begin
  Result := False;
  if (GResources = nil) or (APaths = nil) then Exit;

  normDir := NormalizeFTMLResourcePath(ADirPath);
  if normDir = '' then
    prefix := ''
  else
    prefix := normDir + '/';

  for i := 0 to GResources.Count - 1 do
  begin
    res := GResources[i];
    resFile := NormalizeFTMLResourcePath(res^.FileName);
    if (LowerCase(ExtractFileExt(resFile)) = '.ftml') and
       ((prefix = '') or (Pos(LowerCase(prefix), LowerCase(resFile)) = 0)) then
    begin
      { Direct child inside directory (no further '/') }
      if prefix <> '' then
      begin
        rest := Copy(resFile, Length(prefix), Length(resFile) - Length(prefix));
        if Pos('/', rest) < 0 then
        begin
          APaths.Add(resFile);
          Result := True;
        end;
      end
      else if Pos('/', resFile) < 0 then
      begin
        APaths.Add(resFile);
        Result := True;
      end;
    end;
  end;
end;

function EmbeddedFTMLNames: string;
var
  i: Int32;
begin
  Result := '';
  if GResources = nil then Exit;
  for i := 0 to GResources.Count - 1 do
  begin
    if i > 0 then Result := Result + #10;
    Result := Result + GResources[i]^.Name;
  end;
end;

procedure ClearFTMLResources();
var
  i: Int32;
begin
  if GResources = nil then Exit;
  for i := 0 to GResources.Count - 1 do
  begin
    if GResources[i]^.Data <> nil then
      FreeMem(GResources[i]^.Data);
    Dispose(GResources[i]);
  end;
  GResources.Clear();
end;

finalization
  if GResources <> nil then
  begin
    ClearFTMLResources();
    GResources := nil;
  end;

end.
