unit Floria.X11.Selection;

// Floria.X11.Selection
// ====================
// Pure Pascal X11 selection (Clipboard/Primary), INCR chunk reader helper,
// and ClientMessage helpers (XDND & EWMH messages).

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core;

procedure X11WriteClientMessage32(out ARaw32: TBytes; AWindow, AMessageType: UInt32;
  AFormat: Byte; D0, D1, D2, D3, D4: UInt32);
procedure X11SendClientMessage32(AConn: TX11Connection; ADstWindow, AMsgWindow, AMessageType: UInt32;
  AEventMask: UInt32; AFormat: Byte; D0, D1, D2, D3, D4: UInt32; APropagate: Boolean = False);

procedure X11SendSelectionNotify(AConn: TX11Connection; ARequestor, ASelection, ATarget, AProp, ATime: UInt32);
procedure X11SetSelectionText(AConn: TX11Connection; AWindow, AProp, ATypeAtom: UInt32; const AText: string);
function X11ReadSelectionText(AConn: TX11Connection; AWindow, AProp, AIncrAtom: UInt32;
  out AIsIncr: Boolean; out AText: string): Boolean;

implementation

procedure X11WriteClientMessage32(out ARaw32: TBytes; AWindow, AMessageType: UInt32;
  AFormat: Byte; D0, D1, D2, D3, D4: UInt32);
begin
  SetLength(ARaw32, 32);
  FillByte(ARaw32[0], 32, 0);
  ARaw32[0] := X11_EV_CLIENT_MESSAGE;
  ARaw32[1] := AFormat;
  ARaw32[4]  := Byte(AWindow and $FF);
  ARaw32[5]  := Byte((AWindow shr 8) and $FF);
  ARaw32[6]  := Byte((AWindow shr 16) and $FF);
  ARaw32[7]  := Byte((AWindow shr 24) and $FF);
  ARaw32[8]  := Byte(AMessageType and $FF);
  ARaw32[9]  := Byte((AMessageType shr 8) and $FF);
  ARaw32[10] := Byte((AMessageType shr 16) and $FF);
  ARaw32[11] := Byte((AMessageType shr 24) and $FF);

  ARaw32[12] := Byte(D0 and $FF);
  ARaw32[13] := Byte((D0 shr 8) and $FF);
  ARaw32[14] := Byte((D0 shr 16) and $FF);
  ARaw32[15] := Byte((D0 shr 24) and $FF);

  ARaw32[16] := Byte(D1 and $FF);
  ARaw32[17] := Byte((D1 shr 8) and $FF);
  ARaw32[18] := Byte((D1 shr 16) and $FF);
  ARaw32[19] := Byte((D1 shr 24) and $FF);

  ARaw32[20] := Byte(D2 and $FF);
  ARaw32[21] := Byte((D2 shr 8) and $FF);
  ARaw32[22] := Byte((D2 shr 16) and $FF);
  ARaw32[23] := Byte((D2 shr 24) and $FF);

  ARaw32[24] := Byte(D3 and $FF);
  ARaw32[25] := Byte((D3 shr 8) and $FF);
  ARaw32[26] := Byte((D3 shr 16) and $FF);
  ARaw32[27] := Byte((D3 shr 24) and $FF);

  ARaw32[28] := Byte(D4 and $FF);
  ARaw32[29] := Byte((D4 shr 8) and $FF);
  ARaw32[30] := Byte((D4 shr 16) and $FF);
  ARaw32[31] := Byte((D4 shr 24) and $FF);
end;

procedure X11SendClientMessage32(AConn: TX11Connection; ADstWindow, AMsgWindow, AMessageType: UInt32;
  AEventMask: UInt32; AFormat: Byte; D0, D1, D2, D3, D4: UInt32; APropagate: Boolean);
var
  Raw32: TBytes;
begin
  if AConn = nil then Exit;
  X11WriteClientMessage32(Raw32, AMsgWindow, AMessageType, AFormat, D0, D1, D2, D3, D4);
  X11SendEvent32(AConn, ADstWindow, APropagate, AEventMask, @Raw32[0]);
end;

procedure X11SendSelectionNotify(AConn: TX11Connection; ARequestor, ASelection, ATarget, AProp, ATime: UInt32);
var
  Raw32: array[0..31] of Byte;

  procedure PutU32(Off: Int32; V: UInt32);
  begin
    Raw32[Off + 0] := Byte(V and $FF);
    Raw32[Off + 1] := Byte((V shr 8) and $FF);
    Raw32[Off + 2] := Byte((V shr 16) and $FF);
    Raw32[Off + 3] := Byte((V shr 24) and $FF);
  end;

begin
  if AConn = nil then Exit;
  FillByte(Raw32, SizeOf(Raw32), 0);
  Raw32[0] := X11_EV_SELECTION_NOTIFY;
  PutU32(4, ATime);
  PutU32(8, ARequestor);
  PutU32(12, ASelection);
  PutU32(16, ATarget);
  PutU32(20, AProp);
  X11SendEvent32(AConn, ARequestor, False, X11_EVENT_MASK_NO_EVENT, @Raw32[0]);
end;

procedure X11SetSelectionText(AConn: TX11Connection; AWindow, AProp, ATypeAtom: UInt32; const AText: string);
begin
  if Length(AText) > 0 then
    X11ChangeProperty(AConn, AWindow, AProp, ATypeAtom, 8, PByte(PChar(AText)), UInt32(Length(AText)))
  else
    X11ChangeProperty(AConn, AWindow, AProp, ATypeAtom, 8, nil, 0);
end;

function X11ReadSelectionText(AConn: TX11Connection; AWindow, AProp, AIncrAtom: UInt32;
  out AIsIncr: Boolean; out AText: string): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  AIsIncr := False;
  AText := '';
  if not X11GetPropertySync(AConn, AWindow, AProp, X11_ATOM_ANY, Prop, True) then
    Exit;

  if (AIncrAtom <> 0) and (Prop.PropType = AIncrAtom) then
  begin
    AIsIncr := True;
    Exit(True);
  end;

  if (Prop.Format = 8) and (Length(Prop.Data) > 0) then
    AText := ReadStrBytes(Prop.Data, 0, Length(Prop.Data));
  Result := True;
end;

end.
