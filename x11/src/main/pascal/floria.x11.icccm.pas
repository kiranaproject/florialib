unit Floria.X11.ICCCM;

// Floria.X11.ICCCM
// ================
// Pure Pascal ICCCM 2.0 property encoders and decoders (WM_NORMAL_HINTS,
// WM_HINTS, WM_NAME, WM_CLASS, WM_TRANSIENT_FOR, WM_PROTOCOLS, WM_STATE,
// and _MOTIF_WM_HINTS). Zero dependency on libxcb-icccm.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core;

const
  X11_ATOM_WM_NAME         = 39;
  X11_ATOM_WM_ICON_NAME    = 37;
  X11_ATOM_WM_HINTS        = 35;
  X11_ATOM_WM_NORMAL_HINTS = 40;
  X11_ATOM_WM_SIZE_HINTS   = 41;
  X11_ATOM_WM_TRANSIENT_FOR= 68;
  X11_ATOM_WM_CLASS        = 67;

  X11_ICCCM_SIZE_HINT_US_POSITION   = 1 shl 0;
  X11_ICCCM_SIZE_HINT_US_SIZE       = 1 shl 1;
  X11_ICCCM_SIZE_HINT_P_POSITION    = 1 shl 2;
  X11_ICCCM_SIZE_HINT_P_SIZE        = 1 shl 3;
  X11_ICCCM_SIZE_HINT_P_MIN_SIZE    = 1 shl 4;
  X11_ICCCM_SIZE_HINT_P_MAX_SIZE    = 1 shl 5;
  X11_ICCCM_SIZE_HINT_P_RESIZE_INC  = 1 shl 6;
  X11_ICCCM_SIZE_HINT_P_ASPECT      = 1 shl 7;
  X11_ICCCM_SIZE_HINT_BASE_SIZE     = 1 shl 8;
  X11_ICCCM_SIZE_HINT_P_WIN_GRAVITY = 1 shl 9;

  X11_ICCCM_NUM_WM_SIZE_HINTS_ELEMENTS = 18;
  X11_ICCCM_NUM_WM_HINTS_ELEMENTS      = 9;

  X11_ICCCM_WM_HINT_INPUT         = 1 shl 0;
  X11_ICCCM_WM_HINT_STATE         = 1 shl 1;
  X11_ICCCM_WM_HINT_ICON_PIXMAP   = 1 shl 2;
  X11_ICCCM_WM_HINT_ICON_WINDOW   = 1 shl 3;
  X11_ICCCM_WM_HINT_ICON_POSITION = 1 shl 4;
  X11_ICCCM_WM_HINT_ICON_MASK     = 1 shl 5;
  X11_ICCCM_WM_HINT_WINDOW_GROUP  = 1 shl 6;
  X11_ICCCM_WM_HINT_X_URGENCY     = 1 shl 8;

  X11_ICCCM_WM_STATE_WITHDRAWN = 0;
  X11_ICCCM_WM_STATE_NORMAL    = 1;
  X11_ICCCM_WM_STATE_ICONIC    = 3;

  X11_MWM_HINTS_FUNCTIONS   = 1 shl 0;
  X11_MWM_HINTS_DECORATIONS = 1 shl 1;
  X11_MWM_HINTS_INPUT_MODE  = 1 shl 2;
  X11_MWM_HINTS_STATUS      = 1 shl 3;

type
  TX11SizeHints = record
    Flags       : UInt32;
    X           : Int32;
    Y           : Int32;
    Width       : Int32;
    Height      : Int32;
    MinWidth    : Int32;
    MinHeight   : Int32;
    MaxWidth    : Int32;
    MaxHeight   : Int32;
    WidthInc    : Int32;
    HeightInc   : Int32;
    MinAspectNum: Int32;
    MinAspectDen: Int32;
    MaxAspectNum: Int32;
    MaxAspectDen: Int32;
    BaseWidth   : Int32;
    BaseHeight  : Int32;
    WinGravity  : UInt32;
  end;

  TX11WMHints = record
    Flags       : Int32;
    Input       : UInt32;
    InitialState: Int32;
    IconPixmap  : UInt32;
    IconWindow  : UInt32;
    IconX       : Int32;
    IconY       : Int32;
    IconMask    : UInt32;
    WindowGroup : UInt32;
  end;

  TX11MWMHints = record
    Flags       : UInt32;
    Functions   : UInt32;
    Decorations : UInt32;
    InputMode   : Int32;
    Status      : UInt32;
  end;

  TX11WMClass = record
    InstanceName: string;
    ClassName   : string;
  end;

procedure X11SetWMNormalHints(AConn: TX11Connection; AWindow: UInt32; const AHints: TX11SizeHints);
function X11GetWMNormalHintsSync(AConn: TX11Connection; AWindow: UInt32; out AHints: TX11SizeHints): Boolean;

procedure X11SetWMHints(AConn: TX11Connection; AWindow: UInt32; const AHints: TX11WMHints);
function X11GetWMHintsSync(AConn: TX11Connection; AWindow: UInt32; out AHints: TX11WMHints): Boolean;

procedure X11SetWMName(AConn: TX11Connection; AWindow, AEncodingAtom: UInt32; const AName: string);
function X11GetWMNameSync(AConn: TX11Connection; AWindow: UInt32): string;

procedure X11SetWMClass(AConn: TX11Connection; AWindow: UInt32; const AInstanceName, AClassName: string);
function X11GetWMClassSync(AConn: TX11Connection; AWindow: UInt32; out AOut: TX11WMClass): Boolean;

procedure X11SetWMTransientFor(AConn: TX11Connection; AWindow, ATransientFor: UInt32);
function X11GetWMTransientForSync(AConn: TX11Connection; AWindow: UInt32; out ATransientFor: UInt32): Boolean;

procedure X11SetWMProtocolsList(AConn: TX11Connection; AWindow, AWmProtocolsAtom: UInt32;
  const AAtoms: array of UInt32);
function X11GetWMProtocolsSync(AConn: TX11Connection; AWindow, AWmProtocolsAtom: UInt32): TX11UInt32Array;

procedure X11SetWMState(AConn: TX11Connection; AWindow, AWmStateAtom, AState, AIconWindow: UInt32);
function X11GetWMStateSync(AConn: TX11Connection; AWindow, AWmStateAtom: UInt32;
  out AState, AIconWindow: UInt32): Boolean;

procedure X11SetMWMHints(AConn: TX11Connection; AWindow, AMotifHintsAtom: UInt32; const AHints: TX11MWMHints);
function X11GetMWMHintsSync(AConn: TX11Connection; AWindow, AMotifHintsAtom: UInt32;
  out AHints: TX11MWMHints): Boolean;

implementation

procedure X11SetWMNormalHints(AConn: TX11Connection; AWindow: UInt32; const AHints: TX11SizeHints);
var
  Words: array[0..17] of UInt32;
begin
  Words[0]  := AHints.Flags;
  Words[1]  := UInt32(AHints.X);
  Words[2]  := UInt32(AHints.Y);
  Words[3]  := UInt32(AHints.Width);
  Words[4]  := UInt32(AHints.Height);
  Words[5]  := UInt32(AHints.MinWidth);
  Words[6]  := UInt32(AHints.MinHeight);
  Words[7]  := UInt32(AHints.MaxWidth);
  Words[8]  := UInt32(AHints.MaxHeight);
  Words[9]  := UInt32(AHints.WidthInc);
  Words[10] := UInt32(AHints.HeightInc);
  Words[11] := UInt32(AHints.MinAspectNum);
  Words[12] := UInt32(AHints.MinAspectDen);
  Words[13] := UInt32(AHints.MaxAspectNum);
  Words[14] := UInt32(AHints.MaxAspectDen);
  Words[15] := UInt32(AHints.BaseWidth);
  Words[16] := UInt32(AHints.BaseHeight);
  Words[17] := AHints.WinGravity;
  X11ChangeProperty(AConn, AWindow, X11_ATOM_WM_NORMAL_HINTS, X11_ATOM_WM_SIZE_HINTS, 32, @Words[0], 18);
end;

function X11GetWMNormalHintsSync(AConn: TX11Connection; AWindow: UInt32; out AHints: TX11SizeHints): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  FillByte(AHints, SizeOf(AHints), 0);
  if not X11GetPropertySync(AConn, AWindow, X11_ATOM_WM_NORMAL_HINTS, X11_ATOM_WM_SIZE_HINTS, Prop, False) then
    Exit;
  if (Prop.Format <> 32) or (Length(Prop.Data) < 15 * 4) then
    Exit;

  AHints.Flags        := ReadU32LE(Prop.Data, 0);
  AHints.X            := ReadI32LE(Prop.Data, 4);
  AHints.Y            := ReadI32LE(Prop.Data, 8);
  AHints.Width        := ReadI32LE(Prop.Data, 12);
  AHints.Height       := ReadI32LE(Prop.Data, 16);
  AHints.MinWidth     := ReadI32LE(Prop.Data, 20);
  AHints.MinHeight    := ReadI32LE(Prop.Data, 24);
  AHints.MaxWidth     := ReadI32LE(Prop.Data, 28);
  AHints.MaxHeight    := ReadI32LE(Prop.Data, 32);
  AHints.WidthInc     := ReadI32LE(Prop.Data, 36);
  AHints.HeightInc    := ReadI32LE(Prop.Data, 40);
  AHints.MinAspectNum := ReadI32LE(Prop.Data, 44);
  AHints.MinAspectDen := ReadI32LE(Prop.Data, 48);
  AHints.MaxAspectNum := ReadI32LE(Prop.Data, 52);
  AHints.MaxAspectDen := ReadI32LE(Prop.Data, 56);
  if Length(Prop.Data) >= 18 * 4 then
  begin
    AHints.BaseWidth  := ReadI32LE(Prop.Data, 60);
    AHints.BaseHeight := ReadI32LE(Prop.Data, 64);
    AHints.WinGravity := ReadU32LE(Prop.Data, 68);
  end;
  Result := True;
end;

procedure X11SetWMHints(AConn: TX11Connection; AWindow: UInt32; const AHints: TX11WMHints);
var
  Words: array[0..8] of UInt32;
begin
  Words[0] := UInt32(AHints.Flags);
  Words[1] := AHints.Input;
  Words[2] := UInt32(AHints.InitialState);
  Words[3] := AHints.IconPixmap;
  Words[4] := AHints.IconWindow;
  Words[5] := UInt32(AHints.IconX);
  Words[6] := UInt32(AHints.IconY);
  Words[7] := AHints.IconMask;
  Words[8] := AHints.WindowGroup;
  X11ChangeProperty(AConn, AWindow, X11_ATOM_WM_HINTS, X11_ATOM_WM_HINTS, 32, @Words[0], 9);
end;

function X11GetWMHintsSync(AConn: TX11Connection; AWindow: UInt32; out AHints: TX11WMHints): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  FillByte(AHints, SizeOf(AHints), 0);
  if not X11GetPropertySync(AConn, AWindow, X11_ATOM_WM_HINTS, X11_ATOM_WM_HINTS, Prop, False) then
    Exit;
  if (Prop.Format <> 32) or (Length(Prop.Data) < 8 * 4) then
    Exit;

  AHints.Flags        := ReadI32LE(Prop.Data, 0);
  AHints.Input        := ReadU32LE(Prop.Data, 4);
  AHints.InitialState := ReadI32LE(Prop.Data, 8);
  AHints.IconPixmap   := ReadU32LE(Prop.Data, 12);
  AHints.IconWindow   := ReadU32LE(Prop.Data, 16);
  AHints.IconX        := ReadI32LE(Prop.Data, 20);
  AHints.IconY        := ReadI32LE(Prop.Data, 24);
  AHints.IconMask     := ReadU32LE(Prop.Data, 28);
  if Length(Prop.Data) >= 9 * 4 then
    AHints.WindowGroup := ReadU32LE(Prop.Data, 32);
  Result := True;
end;

procedure X11SetWMName(AConn: TX11Connection; AWindow, AEncodingAtom: UInt32; const AName: string);
begin
  if Length(AName) > 0 then
    X11ChangeProperty(AConn, AWindow, X11_ATOM_WM_NAME, AEncodingAtom, 8, PByte(PChar(AName)), UInt32(Length(AName)))
  else
    X11ChangeProperty(AConn, AWindow, X11_ATOM_WM_NAME, AEncodingAtom, 8, nil, 0);
end;

function X11GetWMNameSync(AConn: TX11Connection; AWindow: UInt32): string;
begin
  Result := X11GetPropertyString(AConn, AWindow, X11_ATOM_WM_NAME, X11_ATOM_ANY);
end;

procedure X11SetWMClass(AConn: TX11Connection; AWindow: UInt32; const AInstanceName, AClassName: string);
var
  Buf: TBytes;
  I, L1, L2: Int32;
begin
  L1 := Length(AInstanceName);
  L2 := Length(AClassName);
  SetLength(Buf, L1 + 1 + L2 + 1);
  for I := 0 to L1 - 1 do
    Buf[I] := Byte(AInstanceName[I]);
  Buf[L1] := 0;
  for I := 0 to L2 - 1 do
    Buf[L1 + 1 + I] := Byte(AClassName[I]);
  Buf[L1 + 1 + L2] := 0;
  X11ChangeProperty(AConn, AWindow, X11_ATOM_WM_CLASS, X11_ATOM_STRING, 8, @Buf[0], UInt32(Length(Buf)));
end;

function X11GetWMClassSync(AConn: TX11Connection; AWindow: UInt32; out AOut: TX11WMClass): Boolean;
var
  Prop: TX11PropertyData;
  ZeroIdx, N: Int32;
begin
  Result := False;
  AOut.InstanceName := '';
  AOut.ClassName := '';
  if not X11GetPropertySync(AConn, AWindow, X11_ATOM_WM_CLASS, X11_ATOM_STRING, Prop, False) then
    Exit;
  if (Prop.Format <> 8) or (Length(Prop.Data) = 0) then Exit;
  N := Length(Prop.Data);
  AOut.InstanceName := ReadStrBytes(Prop.Data, 0, N);
  ZeroIdx := Length(AOut.InstanceName) + 1;
  if ZeroIdx < N then
    AOut.ClassName := ReadStrBytes(Prop.Data, ZeroIdx, N - ZeroIdx);
  Result := True;
end;

procedure X11SetWMTransientFor(AConn: TX11Connection; AWindow, ATransientFor: UInt32);
begin
  X11ChangeProperty(AConn, AWindow, X11_ATOM_WM_TRANSIENT_FOR, X11_ATOM_WINDOW, 32, @ATransientFor, 1);
end;

function X11GetWMTransientForSync(AConn: TX11Connection; AWindow: UInt32; out ATransientFor: UInt32): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  ATransientFor := 0;
  if X11GetPropertySync(AConn, AWindow, X11_ATOM_WM_TRANSIENT_FOR, X11_ATOM_WINDOW, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 4) then
  begin
    ATransientFor := ReadU32LE(Prop.Data, 0);
    Result := True;
  end;
end;

procedure X11SetWMProtocolsList(AConn: TX11Connection; AWindow, AWmProtocolsAtom: UInt32;
  const AAtoms: array of UInt32);
begin
  if (AWmProtocolsAtom = 0) or (Length(AAtoms) = 0) then Exit;
  X11ChangeProperty(AConn, AWindow, AWmProtocolsAtom, X11_ATOM_ATOM, 32, @AAtoms[0], UInt32(Length(AAtoms)));
end;

function X11GetWMProtocolsSync(AConn: TX11Connection; AWindow, AWmProtocolsAtom: UInt32): TX11UInt32Array;
var
  Prop: TX11PropertyData;
  I, Cnt: Int32;
begin
  SetLength(Result, 0);
  if AWmProtocolsAtom = 0 then Exit;
  if X11GetPropertySync(AConn, AWindow, AWmProtocolsAtom, X11_ATOM_ATOM, Prop, False) and (Prop.Format = 32) then
  begin
    Cnt := Length(Prop.Data) div 4;
    SetLength(Result, Cnt);
    for I := 0 to Cnt - 1 do
      Result[I] := ReadU32LE(Prop.Data, I * 4);
  end;
end;

procedure X11SetWMState(AConn: TX11Connection; AWindow, AWmStateAtom, AState, AIconWindow: UInt32);
var
  Words: array[0..1] of UInt32;
begin
  if AWmStateAtom = 0 then Exit;
  Words[0] := AState;
  Words[1] := AIconWindow;
  X11ChangeProperty(AConn, AWindow, AWmStateAtom, AWmStateAtom, 32, @Words[0], 2);
end;

function X11GetWMStateSync(AConn: TX11Connection; AWindow, AWmStateAtom: UInt32;
  out AState, AIconWindow: UInt32): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  AState := X11_ICCCM_WM_STATE_WITHDRAWN;
  AIconWindow := 0;
  if AWmStateAtom = 0 then Exit;
  if X11GetPropertySync(AConn, AWindow, AWmStateAtom, AWmStateAtom, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 4) then
  begin
    AState := ReadU32LE(Prop.Data, 0);
    if Length(Prop.Data) >= 8 then
      AIconWindow := ReadU32LE(Prop.Data, 4);
    Result := True;
  end;
end;

procedure X11SetMWMHints(AConn: TX11Connection; AWindow, AMotifHintsAtom: UInt32; const AHints: TX11MWMHints);
var
  Words: array[0..4] of UInt32;
begin
  if AMotifHintsAtom = 0 then Exit;
  Words[0] := AHints.Flags;
  Words[1] := AHints.Functions;
  Words[2] := AHints.Decorations;
  Words[3] := UInt32(AHints.InputMode);
  Words[4] := AHints.Status;
  X11ChangeProperty(AConn, AWindow, AMotifHintsAtom, AMotifHintsAtom, 32, @Words[0], 5);
end;

function X11GetMWMHintsSync(AConn: TX11Connection; AWindow, AMotifHintsAtom: UInt32;
  out AHints: TX11MWMHints): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  FillByte(AHints, SizeOf(AHints), 0);
  if AMotifHintsAtom = 0 then Exit;
  if X11GetPropertySync(AConn, AWindow, AMotifHintsAtom, AMotifHintsAtom, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 12) then
  begin
    AHints.Flags       := ReadU32LE(Prop.Data, 0);
    AHints.Functions   := ReadU32LE(Prop.Data, 4);
    AHints.Decorations := ReadU32LE(Prop.Data, 8);
    if Length(Prop.Data) >= 16 then
      AHints.InputMode := ReadI32LE(Prop.Data, 12);
    if Length(Prop.Data) >= 20 then
      AHints.Status := ReadU32LE(Prop.Data, 16);
    Result := True;
  end;
end;

end.
