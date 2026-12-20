unit Floria.Win32.Imm32;

// Floria.Win32.Imm32
// ==================
// Dynamic loader for Windows Input Method Manager (imm32.dll) supporting
// CJK/IME composition text retrieval and candidate window positioning.

interface

uses
  Floria.Win32.Types;

const
  GCS_COMPSTR   = $0008;
  GCS_RESULTSTR = $0800;
  CFS_POINT     = $0002;
  CFS_CANDIDATEPOS = $0040;

type
  TWinCompositionForm = record
    DwStyle: UInt32;
    PtCurrentPos: TWinPoint;
    RcArea: TWinRect;
  end;

  TWinCandidateForm = record
    DwIndex: UInt32;
    DwStyle: UInt32;
    PtCurrentPos: TWinPoint;
    RcArea: TWinRect;
  end;

function Win32ImmIsAvailable(): Boolean;
function Win32ImmGetCompositionText(AHwnd: Pointer; AIndex: UInt32): string;
procedure Win32ImmSetCaretPosition(AHwnd: Pointer; AX, AY: Int32);

implementation

{$IFDEF WINDOWS}
uses
  Floria.DynLib;

type
  TImmGetContext = function(AHwnd: Pointer): Pointer; cdecl;
  TImmReleaseContext = function(AHwnd, AHImc: Pointer): Int32; cdecl;
  TImmGetCompositionStringW = function(AHImc: Pointer; ADwIndex: UInt32; ALpBuf: Pointer; ADwBufLen: UInt32): Int32; cdecl;
  TImmSetCompositionWindow = function(AHImc: Pointer; ALpCompForm: Pointer): Int32; cdecl;
  TImmSetCandidateWindow = function(AHImc: Pointer; ALpCandidate: Pointer): Int32; cdecl;

var
  GImmLoaded: Boolean = False;
  GImmLib: TLibHandle = nil;
  GImmGetContext: TImmGetContext = nil;
  GImmReleaseContext: TImmReleaseContext = nil;
  GImmGetCompStrW: TImmGetCompositionStringW = nil;
  GImmSetCompWin: TImmSetCompositionWindow = nil;
  GImmSetCandWin: TImmSetCandidateWindow = nil;

procedure EnsureImmLoaded();
begin
  if GImmLoaded then Exit;
  GImmLoaded := True;
  GImmLib := LoadLibrary('imm32.dll');
  if GImmLib <> NilHandle then
  begin
    GImmGetContext := TImmGetContext(GetProcedureAddress(GImmLib, 'ImmGetContext'));
    GImmReleaseContext := TImmReleaseContext(GetProcedureAddress(GImmLib, 'ImmReleaseContext'));
    GImmGetCompStrW := TImmGetCompositionStringW(GetProcedureAddress(GImmLib, 'ImmGetCompositionStringW'));
    GImmSetCompWin := TImmSetCompositionWindow(GetProcedureAddress(GImmLib, 'ImmSetCompositionWindow'));
    GImmSetCandWin := TImmSetCandidateWindow(GetProcedureAddress(GImmLib, 'ImmSetCandidateWindow'));
  end;
end;

function Win32ImmIsAvailable(): Boolean;
begin
  EnsureImmLoaded();
  Result := Assigned(GImmGetContext) and Assigned(GImmReleaseContext) and Assigned(GImmGetCompStrW);
end;

function Win32ImmGetCompositionText(AHwnd: Pointer; AIndex: UInt32): string;
var
  hImc: Pointer;
  byteLen, unitCount: Int32;
  buf: TWideBuffer;
begin
  Result := '';
  if AHwnd = nil then Exit;
  if not Win32ImmIsAvailable() then Exit;

  hImc := GImmGetContext(AHwnd);
  if hImc = nil then Exit;
  try
    byteLen := GImmGetCompStrW(hImc, AIndex, nil, 0);
    if byteLen <= 0 then Exit;
    unitCount := (byteLen div 2) + 1;
    SetLength(buf, unitCount);
    FillByte(buf[0], unitCount * 2, 0);
    if GImmGetCompStrW(hImc, AIndex, @buf[0], UInt32(byteLen)) > 0 then
      Result := WidePtrToUtf8(@buf[0], byteLen div 2);
  finally
    GImmReleaseContext(AHwnd, hImc);
  end;
end;

procedure Win32ImmSetCaretPosition(AHwnd: Pointer; AX, AY: Int32);
var
  hImc: Pointer;
  cf: TWinCompositionForm;
  cand: TWinCandidateForm;
begin
  if AHwnd = nil then Exit;
  if not Win32ImmIsAvailable() then Exit;

  hImc := GImmGetContext(AHwnd);
  if hImc = nil then Exit;
  try
    if Assigned(GImmSetCompWin) then
    begin
      FillByte(cf, SizeOf(cf), 0);
      cf.DwStyle := CFS_POINT;
      cf.PtCurrentPos.X := AX;
      cf.PtCurrentPos.Y := AY;
      GImmSetCompWin(hImc, @cf);
    end;
    if Assigned(GImmSetCandWin) then
    begin
      FillByte(cand, SizeOf(cand), 0);
      cand.DwIndex := 0;
      cand.DwStyle := CFS_CANDIDATEPOS;
      cand.PtCurrentPos.X := AX;
      cand.PtCurrentPos.Y := AY;
      GImmSetCandWin(hImc, @cand);
    end;
  finally
    GImmReleaseContext(AHwnd, hImc);
  end;
end;

{$ELSE}

function Win32ImmIsAvailable(): Boolean;
begin
  Result := False;
end;

function Win32ImmGetCompositionText(AHwnd: Pointer; AIndex: UInt32): string;
begin
  Result := '';
end;

procedure Win32ImmSetCaretPosition(AHwnd: Pointer; AX, AY: Int32);
begin
end;

{$ENDIF}

end.
