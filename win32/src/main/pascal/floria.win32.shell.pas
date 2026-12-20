unit Floria.Win32.Shell;

// Floria.Win32.Shell
// ==================
// Windows desktop shell helpers:
// - DragAcceptFiles / DragQueryFileW / DragQueryPoint / DragFinish (shell32.dll)
// - Windows Personalize light/dark theme registry query (advapi32.dll)
// - Logical drive bitmask decoding and enumeration (kernel32.dll)

interface

uses
  Floria.Win32.Types;

type
  TWinStringArray = array of string;

// Pure-Pascal drive bitmask decoder (A..Z -> 'A:\', 'C:\', ...), unit-testable
// on all platforms.
function Win32DecodeDriveMask(AMask: UInt32): TWinStringArray;
function Win32GetLogicalDriveList(): TWinStringArray;

procedure Win32ShellAcceptFiles(AHwnd: Pointer; AAccept: Boolean);
function  Win32ShellExtractDroppedFiles(AHDrop: Pointer; out ADropPt: TWinPoint): TWinStringArray;
function  Win32DetectWindowsDarkMode(ADefault: Boolean = False): Boolean;

implementation

{$IFDEF WINDOWS}
uses
  Floria.DynLib, Floria.Win32.Kernel32;

const
  RRF_RT_REG_DWORD = $00000010;
  ERROR_SUCCESS    = 0;

type
  TDragAcceptFiles = procedure(AHwnd: Pointer; AAccept: Int32); cdecl;
  TDragQueryFileW  = function(AHDrop: Pointer; AIFile: UInt32; ALpszFile: Pointer; ACch: UInt32): UInt32; cdecl;
  TDragQueryPoint  = function(AHDrop: Pointer; var APt: TWinPoint): Int32; cdecl;
  TDragFinish      = procedure(AHDrop: Pointer); cdecl;
  TRegGetValueW    = function(AHKey: Pointer; ALpSubKey, ALpValue: Pointer;
    ADwFlags: UInt32; APdwType, APvData, APcbData: Pointer): Int32; cdecl;

var
  GShellLoaded: Boolean = False;
  GShellLib: TLibHandle = nil;
  GDragAcceptFiles: TDragAcceptFiles = nil;
  GDragQueryFileW: TDragQueryFileW = nil;
  GDragQueryPoint: TDragQueryPoint = nil;
  GDragFinish: TDragFinish = nil;

  GAdvapiLoaded: Boolean = False;
  GAdvapiLib: TLibHandle = nil;
  GRegGetValueW: TRegGetValueW = nil;

procedure EnsureShellLoaded();
begin
  if GShellLoaded then Exit;
  GShellLoaded := True;
  GShellLib := LoadLibrary('shell32.dll');
  if GShellLib <> NilHandle then
  begin
    GDragAcceptFiles := TDragAcceptFiles(GetProcedureAddress(GShellLib, 'DragAcceptFiles'));
    GDragQueryFileW := TDragQueryFileW(GetProcedureAddress(GShellLib, 'DragQueryFileW'));
    GDragQueryPoint := TDragQueryPoint(GetProcedureAddress(GShellLib, 'DragQueryPoint'));
    GDragFinish := TDragFinish(GetProcedureAddress(GShellLib, 'DragFinish'));
  end;
end;

procedure EnsureAdvapiLoaded();
begin
  if GAdvapiLoaded then Exit;
  GAdvapiLoaded := True;
  GAdvapiLib := LoadLibrary('advapi32.dll');
  if GAdvapiLib <> NilHandle then
    GRegGetValueW := TRegGetValueW(GetProcedureAddress(GAdvapiLib, 'RegGetValueW'));
end;
{$ENDIF}

function Win32DecodeDriveMask(AMask: UInt32): TWinStringArray;
var
  i, count: Int32;
begin
  SetLength(Result, 0);
  count := 0;
  for i := 0 to 25 do
  begin
    if (AMask and (UInt32(1) shl i)) <> 0 then
    begin
      SetLength(Result, count + 1);
      Result[count] := Chr(Ord('A') + i) + ':\';
      Inc(count);
    end;
  end;
end;

function Win32GetLogicalDriveList(): TWinStringArray;
begin
  {$IFDEF WINDOWS}
  Result := Win32DecodeDriveMask(GetLogicalDrives());
  {$ELSE}
  SetLength(Result, 0);
  {$ENDIF}
end;

procedure Win32ShellAcceptFiles(AHwnd: Pointer; AAccept: Boolean);
begin
  {$IFDEF WINDOWS}
  if AHwnd = nil then Exit;
  EnsureShellLoaded();
  if Assigned(GDragAcceptFiles) then
  begin
    if AAccept then
      GDragAcceptFiles(AHwnd, 1)
    else
      GDragAcceptFiles(AHwnd, 0);
  end;
  {$ENDIF}
end;

function Win32ShellExtractDroppedFiles(AHDrop: Pointer; out ADropPt: TWinPoint): TWinStringArray;
{$IFDEF WINDOWS}
var
  count, i, needed: UInt32;
  buf: TWideBuffer;
  outIdx: Int32;
{$ENDIF}
begin
  ADropPt.X := 0;
  ADropPt.Y := 0;
  SetLength(Result, 0);
  {$IFDEF WINDOWS}
  if AHDrop = nil then Exit;
  EnsureShellLoaded();
  if not (Assigned(GDragQueryFileW) and Assigned(GDragFinish)) then Exit;

  try
    if Assigned(GDragQueryPoint) then
      GDragQueryPoint(AHDrop, ADropPt);

    count := GDragQueryFileW(AHDrop, $FFFFFFFF, nil, 0);
    if count = 0 then Exit;
    SetLength(Result, count);
    outIdx := 0;
    for i := 0 to count - 1 do
    begin
      needed := GDragQueryFileW(AHDrop, i, nil, 0);
      if needed > 0 then
      begin
        SetLength(buf, Int32(needed) + 1);
        FillByte(buf[0], (Int32(needed) + 1) * 2, 0);
        if GDragQueryFileW(AHDrop, i, @buf[0], needed + 1) > 0 then
        begin
          Result[outIdx] := WideBufferToUtf8(buf);
          Inc(outIdx);
        end;
      end;
    end;
    SetLength(Result, outIdx);
  finally
    GDragFinish(AHDrop);
  end;
  {$ENDIF}
end;

function Win32DetectWindowsDarkMode(ADefault: Boolean): Boolean;
{$IFDEF WINDOWS}
var
  subKey, valName: TWideBuffer;
  valData: UInt32;
  valSize: UInt32;
  valType: UInt32;
  rc: Int32;
{$ENDIF}
begin
  Result := ADefault;
  {$IFDEF WINDOWS}
  EnsureAdvapiLoaded();
  if not Assigned(GRegGetValueW) then Exit;

  subKey := Utf8ToWideBuffer('Software\Microsoft\Windows\CurrentVersion\Themes\Personalize');
  valName := Utf8ToWideBuffer('AppsUseLightTheme');
  valData := 1;
  valSize := SizeOf(valData);
  valType := 0;
  rc := GRegGetValueW(
    Pointer(Int64(Int32($80000001))), // HKEY_CURRENT_USER (sign-extended on Win64)
    @subKey[0],
    @valName[0],
    RRF_RT_REG_DWORD,
    @valType,
    @valData,
    @valSize
  );
  if rc = ERROR_SUCCESS then
    Result := (valData = 0);
  {$ENDIF}
end;

end.
