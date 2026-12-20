unit Floria.X11.Keyboard;

// Floria.X11.Keyboard
// ===================
// Pure Pascal X11 keycode <-> keysym mapping, modifier mask detection (NumLock,
// Mode_switch, ISO_Level3_Shift), and keysym-to-UTF-8 translation replacing libxcb-keysyms.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core, Floria.X11.KeySyms;

type
  TX11KeycodeArray = array of Byte;

  TX11KeySymbols = class
  private
    FConn           : TX11Connection;
    FMinKeyCode     : Byte;
    FMaxKeyCode     : Byte;
    FSymsPerKeycode : Byte;
    FSyms           : TX11UInt32Array;
    FModMap         : TBytes;
    FKeyCodesPerMod : Byte;
    FNumLockMask    : UInt16;
    FModeSwitchMask : UInt16;
    FLevel3Mask     : UInt16;
    procedure AnalyzeModifiers();
  public
    constructor Create(AConn: TX11Connection);
    destructor Destroy(); override;

    procedure Refresh();
    function RefreshOnMappingNotify(const AEv: TX11Event): Boolean;

    function GetKeysym(AKeyCode: Byte; ACol: Int32): UInt32;
    function GetKeycodes(AKeysym: UInt32): TX11KeycodeArray;
    function IsModifierKey(AKeysym: UInt32): Boolean;
    function IsKeypadKey(AKeysym: UInt32): Boolean;

    function ResolveKeysym(AKeyCode: Byte; AState: UInt16): UInt32;
    function KeycodeToUTF8(AKeyCode: Byte; AState: UInt16; out AKeysym: UInt32): string;

    property MinKeyCode: Byte read FMinKeyCode;
    property MaxKeyCode: Byte read FMaxKeyCode;
    property KeySymsPerKeycode: Byte read FSymsPerKeycode;
    property NumLockMask: UInt16 read FNumLockMask;
    property ModeSwitchMask: UInt16 read FModeSwitchMask;
    property Level3Mask: UInt16 read FLevel3Mask;
  end;

function X11KeysymToUpper(AKeysym: UInt32): UInt32;
function X11KeysymToLower(AKeysym: UInt32): UInt32;
function X11KeysymToUTF8(AKeysym: UInt32): string;

implementation

function X11KeysymToLower(AKeysym: UInt32): UInt32;
begin
  if (AKeysym >= $0041) and (AKeysym <= $005A) then
    Result := AKeysym + 32
  else if (AKeysym >= $00C0) and (AKeysym <= $00D6) then
    Result := AKeysym + 32
  else if (AKeysym >= $00D8) and (AKeysym <= $00DE) then
    Result := AKeysym + 32
  else
    Result := AKeysym;
end;

function X11KeysymToUpper(AKeysym: UInt32): UInt32;
begin
  if (AKeysym >= $0061) and (AKeysym <= $007A) then
    Result := AKeysym - 32
  else if (AKeysym >= $00E0) and (AKeysym <= $00F6) then
    Result := AKeysym - 32
  else if (AKeysym >= $00F8) and (AKeysym <= $00FE) then
    Result := AKeysym - 32
  else
    Result := AKeysym;
end;

function CodePointToUTF8(ACode: UInt32): string;
begin
  Result := '';
  if ACode = 0 then Exit;
  if ACode <= $7F then
  begin
    Result := Chr(Byte(ACode));
  end
  else if ACode <= $7FF then
  begin
    Result := Chr(Byte($C0 or ((ACode shr 6) and $1F))) +
              Chr(Byte($80 or (ACode and $3F)));
  end
  else if ACode <= $FFFF then
  begin
    Result := Chr(Byte($E0 or ((ACode shr 12) and $0F))) +
              Chr(Byte($80 or ((ACode shr 6) and $3F))) +
              Chr(Byte($80 or (ACode and $3F)));
  end
  else if ACode <= $10FFFF then
  begin
    Result := Chr(Byte($F0 or ((ACode shr 18) and $07))) +
              Chr(Byte($80 or ((ACode shr 12) and $3F))) +
              Chr(Byte($80 or ((ACode shr 6) and $3F))) +
              Chr(Byte($80 or (ACode and $3F)));
  end;
end;

function X11KeysymToUTF8(AKeysym: UInt32): string;
begin
  Result := '';
  if AKeysym = 0 then Exit;

  // Printable ASCII and Latin-1 directly match Unicode code points
  if ((AKeysym >= $0020) and (AKeysym <= $007E)) or
     ((AKeysym >= $00A0) and (AKeysym <= $00FF)) then
  begin
    Result := CodePointToUTF8(AKeysym);
    Exit;
  end;

  // Direct Unicode keysym encoding (0x01000000 + U+XXXX)
  if (AKeysym >= $01000100) and (AKeysym <= $0110FFFF) then
  begin
    Result := CodePointToUTF8(AKeysym and $00FFFFFF);
    Exit;
  end;

  // Common keypad printable keysyms
  case AKeysym of
    XK_KP_Space:     Result := ' ';
    XK_KP_Multiply:  Result := '*';
    XK_KP_Add:       Result := '+';
    XK_KP_Separator: Result := ',';
    XK_KP_Subtract:  Result := '-';
    XK_KP_Decimal:   Result := '.';
    XK_KP_Divide:    Result := '/';
    XK_KP_0:         Result := '0';
    XK_KP_1:         Result := '1';
    XK_KP_2:         Result := '2';
    XK_KP_3:         Result := '3';
    XK_KP_4:         Result := '4';
    XK_KP_5:         Result := '5';
    XK_KP_6:         Result := '6';
    XK_KP_7:         Result := '7';
    XK_KP_8:         Result := '8';
    XK_KP_9:         Result := '9';
    XK_KP_Equal:     Result := '=';
  end;
end;

{ TX11KeySymbols }

constructor TX11KeySymbols.Create(AConn: TX11Connection);
begin
  inherited Create();
  FConn := AConn;
  FMinKeyCode := 8;
  FMaxKeyCode := 255;
  FSymsPerKeycode := 0;
  FKeyCodesPerMod := 0;
  FNumLockMask := 0;
  FModeSwitchMask := 0;
  FLevel3Mask := 0;
  Refresh();
end;

destructor TX11KeySymbols.Destroy();
begin
  SetLength(FSyms, 0);
  SetLength(FModMap, 0);
  inherited Destroy();
end;

procedure TX11KeySymbols.Refresh();
var
  Count: Int32;
begin
  if (FConn = nil) or (not FConn.Connected) then Exit;
  FMinKeyCode := FConn.Setup.MinKeyCode;
  FMaxKeyCode := FConn.Setup.MaxKeyCode;
  if FMinKeyCode > FMaxKeyCode then Exit;

  Count := Int32(FMaxKeyCode) - Int32(FMinKeyCode) + 1;
  FSyms := X11GetKeyboardMappingSync(FConn, FMinKeyCode, Byte(Count), FSymsPerKeycode);
  FModMap := X11GetModifierMappingSync(FConn, FKeyCodesPerMod);
  AnalyzeModifiers();
end;

function TX11KeySymbols.RefreshOnMappingNotify(const AEv: TX11Event): Boolean;
begin
  Result := False;
  if AEv.Kind <> xekMappingNotify then Exit;
  // Mode 0 = ModifierMapping, Mode 1 = KeyboardMapping
  if (AEv.Mode = 0) or (AEv.Mode = 1) then
  begin
    Refresh();
    Result := True;
  end;
end;

procedure TX11KeySymbols.AnalyzeModifiers();
var
  ModIdx, ColIdx, SlotIdx: Int32;
  KC: Byte;
  Sym: UInt32;
  Mask: UInt16;
  KIdx: Int32;
begin
  FNumLockMask := 0;
  FModeSwitchMask := 0;
  FLevel3Mask := 0;
  if FKeyCodesPerMod = 0 then Exit;

  for ModIdx := 0 to 7 do
  begin
    Mask := UInt16(1 shl ModIdx);
    for KIdx := 0 to Int32(FKeyCodesPerMod) - 1 do
    begin
      SlotIdx := ModIdx * Int32(FKeyCodesPerMod) + KIdx;
      if SlotIdx >= Length(FModMap) then Break;
      KC := FModMap[SlotIdx];
      if KC = 0 then Continue;
      for ColIdx := 0 to Int32(FSymsPerKeycode) - 1 do
      begin
        Sym := GetKeysym(KC, ColIdx);
        if Sym = XK_Num_Lock then
          FNumLockMask := FNumLockMask or Mask
        else if Sym = XK_Mode_switch then
          FModeSwitchMask := FModeSwitchMask or Mask
        else if Sym = XK_ISO_Level3_Shift then
          FLevel3Mask := FLevel3Mask or Mask;
      end;
    end;
  end;
end;

function TX11KeySymbols.GetKeysym(AKeyCode: Byte; ACol: Int32): UInt32;
var
  Idx, PerKey: Int32;
  K0, K1: UInt32;
begin
  Result := 0;
  if (FSymsPerKeycode = 0) or (AKeyCode < FMinKeyCode) or (AKeyCode > FMaxKeyCode) or (ACol < 0) then
    Exit;

  PerKey := Int32(FSymsPerKeycode);
  if ACol >= PerKey then Exit;

  Idx := (Int32(AKeyCode) - Int32(FMinKeyCode)) * PerKey;
  if Idx + PerKey > Length(FSyms) then Exit;

  Result := FSyms[Idx + ACol];

  // Follow Xlib/XCB group fallback rule when Col 1 is NoSymbol
  if (Result = 0) and ((ACol and 1) = 1) then
  begin
    K0 := FSyms[Idx + ACol - 1];
    K1 := X11KeysymToUpper(K0);
    if K1 <> K0 then
      Result := K1
    else
      Result := K0;
  end;
end;

function TX11KeySymbols.GetKeycodes(AKeysym: UInt32): TX11KeycodeArray;
var
  KC, Col, PerKey, Idx, N: Int32;
begin
  SetLength(Result, 0);
  if (FSymsPerKeycode = 0) or (AKeysym = 0) then Exit;
  PerKey := Int32(FSymsPerKeycode);

  for KC := Int32(FMinKeyCode) to Int32(FMaxKeyCode) do
  begin
    Idx := (KC - Int32(FMinKeyCode)) * PerKey;
    if Idx + PerKey > Length(FSyms) then Break;
    for Col := 0 to PerKey - 1 do
    begin
      if FSyms[Idx + Col] = AKeysym then
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N] := Byte(KC);
        Break;
      end;
    end;
  end;
end;

function TX11KeySymbols.IsModifierKey(AKeysym: UInt32): Boolean;
begin
  Result := ((AKeysym >= XK_Shift_L) and (AKeysym <= XK_Hyper_R)) or
            (AKeysym = XK_Mode_switch) or (AKeysym = XK_Num_Lock) or
            (AKeysym = XK_ISO_Level3_Shift);
end;

function TX11KeySymbols.IsKeypadKey(AKeysym: UInt32): Boolean;
begin
  Result := (AKeysym >= XK_KP_Space) and (AKeysym <= XK_KP_Equal);
end;

function TX11KeySymbols.ResolveKeysym(AKeyCode: Byte; AState: UInt16): UInt32;
var
  BaseCol, Col: Int32;
  ShiftPressed, LockActive, NumLockActive: Boolean;
  Sym0, Sym1: UInt32;
begin
  BaseCol := 0;
  if ((FModeSwitchMask <> 0) and ((AState and FModeSwitchMask) <> 0)) or
     ((AState and (1 shl 13)) <> 0) then
    BaseCol := 2;

  ShiftPressed := (AState and X11_MOD_MASK_SHIFT) <> 0;
  LockActive   := (AState and X11_MOD_MASK_LOCK) <> 0;
  NumLockActive := (FNumLockMask <> 0) and ((AState and FNumLockMask) <> 0);

  Sym0 := GetKeysym(AKeyCode, BaseCol);
  Sym1 := GetKeysym(AKeyCode, BaseCol + 1);

  if (FLevel3Mask <> 0) and ((AState and FLevel3Mask) <> 0) and (Int32(FSymsPerKeycode) > BaseCol + 4) then
  begin
    if ShiftPressed then Col := BaseCol + 5 else Col := BaseCol + 4;
    Result := GetKeysym(AKeyCode, Col);
    if Result <> 0 then Exit;
  end;

  if NumLockActive and IsKeypadKey(Sym1) then
  begin
    if ShiftPressed then Result := Sym0 else Result := Sym1;
    Exit;
  end;

  if ShiftPressed then
  begin
    Result := Sym1;
    if LockActive then
      Result := X11KeysymToLower(Result);
  end
  else
  begin
    Result := Sym0;
    if LockActive then
      Result := X11KeysymToUpper(Result);
  end;

  if Result = 0 then
    Result := Sym0;
end;

function TX11KeySymbols.KeycodeToUTF8(AKeyCode: Byte; AState: UInt16; out AKeysym: UInt32): string;
var
  CtrlCh: UInt32;
begin
  AKeysym := ResolveKeysym(AKeyCode, AState);
  if (AState and X11_MOD_MASK_CONTROL) <> 0 then
  begin
    // Control + ASCII letters produce classic control byte only when printable isn't requested
    if (AKeysym >= $0040) and (AKeysym <= $005F) then
    begin
      CtrlCh := AKeysym and $1F;
      Result := Chr(Byte(CtrlCh));
      Exit;
    end;
    if (AKeysym >= $0061) and (AKeysym <= $007A) then
    begin
      CtrlCh := AKeysym and $1F;
      Result := Chr(Byte(CtrlCh));
      Exit;
    end;
  end;
  Result := X11KeysymToUTF8(AKeysym);
end;

end.
