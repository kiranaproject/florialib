unit Floria.DynLib;

// Floria.DynLib
// =============
// Shared C ABI primitive types and POSIX dynamic library loading (dlopen/dlsym)
// for Blaise compiler compatibility across floria-text, floria-gpu, floria-xcb,
// and floria-toolkit.

interface

type
  cint8    = Int8;
  cuint8   = Byte;
  cint16   = Int16;
  cuint16  = UInt16;
  cint32   = Int32;
  cuint32  = UInt32;
  cint64   = Int64;
  cuint64  = UInt64;
  cshort   = Int16;
  cushort  = UInt16;
  cint     = Int32;
  cuint    = UInt32;
  {$IFDEF WINDOWS}
  clong    = Int32;
  culong   = UInt32;
  {$ELSE}
  clong    = Int64;
  culong   = UInt64;
  {$ENDIF}
  cuchar   = Byte;
  cchar    = Int8;
  cbool    = Boolean;
  cfloat   = Float32;
  cdouble  = Float64;
  csize_t  = UInt64;
  cssize_t = Int64;

  Pcint    = ^cint;
  Pcuint   = ^cuint;
  Pcushort = ^cushort;
  Pcfloat  = ^cfloat;
  Pcdouble = ^cdouble;
  Pcchar   = PChar;
  PCardinal = ^UInt32;
  PPointer  = ^Pointer;

  TLibHandle = Pointer;

var
  NilHandle: TLibHandle = nil;

function LoadLibrary(const AName: string): TLibHandle;
function SafeLoadLibrary(const AName: string): TLibHandle;
function GetProcedureAddress(AHandle: TLibHandle; const AProcName: string): Pointer;
function GetProcAddress(AHandle: TLibHandle; const AProcName: string): Pointer;
function UnloadLibrary(AHandle: TLibHandle): Boolean;
function FreeLibrary(AHandle: TLibHandle): Boolean;
function RunCommand(const AExecutable: string; const AArgs: array of string; out AOutput: string): Boolean;

implementation

uses
  IO.Process;

{$IFDEF WINDOWS}
function win_LoadLibraryA(APath: PChar): Pointer; cdecl; external 'kernel32' name 'LoadLibraryA';
function win_GetProcAddress(AHandle: Pointer; AName: PChar): Pointer; cdecl; external 'kernel32' name 'GetProcAddress';
function win_FreeLibrary(AHandle: Pointer): Int32; cdecl; external 'kernel32' name 'FreeLibrary';

function LoadLibrary(const AName: string): TLibHandle;
begin
  Result := win_LoadLibraryA(PChar(AName));
end;

function SafeLoadLibrary(const AName: string): TLibHandle;
begin
  Result := LoadLibrary(AName);
end;

function GetProcedureAddress(AHandle: TLibHandle; const AProcName: string): Pointer;
begin
  if AHandle = nil then
    Exit(nil);
  Result := win_GetProcAddress(AHandle, PChar(AProcName));
end;

function GetProcAddress(AHandle: TLibHandle; const AProcName: string): Pointer;
begin
  Result := GetProcedureAddress(AHandle, AProcName);
end;

function UnloadLibrary(AHandle: TLibHandle): Boolean;
begin
  if AHandle = nil then
    Exit(False);
  Result := win_FreeLibrary(AHandle) <> 0;
end;
{$ELSE}
const
  RTLD_NOW = 2;

function c_dlopen(APath: PChar; AMode: Int32): Pointer; external 'dl' name 'dlopen';
function c_dlsym(AHandle: Pointer; AName: PChar): Pointer; external 'dl' name 'dlsym';
function c_dlclose(AHandle: Pointer): Int32; external 'dl' name 'dlclose';

function LoadLibrary(const AName: string): TLibHandle;
begin
  Result := c_dlopen(PChar(AName), RTLD_NOW);
end;

function SafeLoadLibrary(const AName: string): TLibHandle;
begin
  Result := LoadLibrary(AName);
end;

function GetProcedureAddress(AHandle: TLibHandle; const AProcName: string): Pointer;
begin
  if AHandle = nil then
    Exit(nil);
  Result := c_dlsym(AHandle, PChar(AProcName));
end;

function GetProcAddress(AHandle: TLibHandle; const AProcName: string): Pointer;
begin
  Result := GetProcedureAddress(AHandle, AProcName);
end;

function UnloadLibrary(AHandle: TLibHandle): Boolean;
begin
  if AHandle = nil then
    Exit(False);
  Result := c_dlclose(AHandle) = 0;
end;
{$ENDIF}

function FreeLibrary(AHandle: TLibHandle): Boolean;
begin
  Result := UnloadLibrary(AHandle);
end;

function RunCommand(const AExecutable: string; const AArgs: array of string; out AOutput: string): Boolean;
var
  Res: TProcessOutput;
begin
  AOutput := '';
  Result := False;
  try
    Res := RunProcess(AExecutable, AArgs, '');
    AOutput := Res.Output;
    Result := Res.ExitCode = 0;
  except
    AOutput := '';
    Result := False;
  end;
end;

end.
