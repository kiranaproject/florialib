unit Floria.Win32.KeyMap;

// Floria.Win32.KeyMap
// ===================
// Pure-Pascal translation from Win32 virtual-key codes, modifier state, and
// WM_CHAR UTF-16 code units (including surrogate pairs) to canonical Floria
// X11-compatible KeySyms, modifier bitmasks, and UTF-8 text.

interface

uses
  Floria.Win32.Types;

const
  // Canonical Floria modifier bits (matching X11 state masks used by widgets)
  FLORIA_MOD_SHIFT    = $0001;
  FLORIA_MOD_CAPSLOCK = $0002;
  FLORIA_MOD_CONTROL  = $0004;
  FLORIA_MOD_ALT      = $0008;
  FLORIA_MOD_SUPER    = $0040;

  // Canonical Floria KeySyms (matching X11 KeySyms tested by toolkit widgets)
  FLORIA_KS_BACKSPACE = $FF08;
  FLORIA_KS_TAB       = $FF09;
  FLORIA_KS_RETURN    = $FF0D;
  FLORIA_KS_PAUSE     = $FF13;
  FLORIA_KS_ESCAPE    = $FF1B;
  FLORIA_KS_HOME      = $FF50;
  FLORIA_KS_LEFT      = $FF51;
  FLORIA_KS_UP        = $FF52;
  FLORIA_KS_RIGHT     = $FF53;
  FLORIA_KS_DOWN      = $FF54;
  FLORIA_KS_PAGE_UP   = $FF55;
  FLORIA_KS_PAGE_DOWN = $FF56;
  FLORIA_KS_END       = $FF57;
  FLORIA_KS_INSERT    = $FF63;
  FLORIA_KS_F1        = $FFBE;
  FLORIA_KS_SHIFT_L   = $FFE1;
  FLORIA_KS_SHIFT_R   = $FFE2;
  FLORIA_KS_CONTROL_L = $FFE3;
  FLORIA_KS_CONTROL_R = $FFE4;
  FLORIA_KS_CAPS_LOCK = $FFE5;
  FLORIA_KS_ALT_L     = $FFE9;
  FLORIA_KS_ALT_R     = $FFEA;
  FLORIA_KS_SUPER_L   = $FFEB;
  FLORIA_KS_SUPER_R   = $FFEC;
  FLORIA_KS_DELETE    = $FFFF;

function Win32VkToKeySym(AVk: UInt32; AShiftDown, ACapsLock: Boolean): UInt32;
function Win32FlagsToModifiers(AShiftDown, ACapsLock, ACtrlDown, AAltDown, ASuperDown: Boolean): UInt32;
function Win32ConsumeWideChar(AUnit: UInt16; var AHighSurrogate: UInt16; out AUtf8: string): Boolean;

implementation

function Win32FlagsToModifiers(AShiftDown, ACapsLock, ACtrlDown, AAltDown, ASuperDown: Boolean): UInt32;
begin
  Result := 0;
  if AShiftDown then Result := Result or FLORIA_MOD_SHIFT;
  if ACapsLock  then Result := Result or FLORIA_MOD_CAPSLOCK;
  if ACtrlDown  then Result := Result or FLORIA_MOD_CONTROL;
  if AAltDown   then Result := Result or FLORIA_MOD_ALT;
  if ASuperDown then Result := Result or FLORIA_MOD_SUPER;
end;

function Win32VkToKeySym(AVk: UInt32; AShiftDown, ACapsLock: Boolean): UInt32;
var
  upper: Boolean;
begin
  if (AVk >= Ord('A')) and (AVk <= Ord('Z')) then
  begin
    upper := AShiftDown xor ACapsLock;
    if upper then
      Exit(AVk)
    else
      Exit(AVk + 32);
  end;

  if (AVk >= Ord('0')) and (AVk <= Ord('9')) then
  begin
    if not AShiftDown then Exit(AVk);
    case AVk of
      Ord('0'): Exit(Ord(')'));
      Ord('1'): Exit(Ord('!'));
      Ord('2'): Exit(Ord('@'));
      Ord('3'): Exit(Ord('#'));
      Ord('4'): Exit(Ord('$'));
      Ord('5'): Exit(Ord('%'));
      Ord('6'): Exit(Ord('^'));
      Ord('7'): Exit(Ord('&'));
      Ord('8'): Exit(Ord('*'));
      Ord('9'): Exit(Ord('('));
    end;
  end;

  if (AVk >= VK_F1) and (AVk <= VK_F12) then
    Exit(FLORIA_KS_F1 + (AVk - VK_F1));

  if (AVk >= VK_NUMPAD0) and (AVk <= VK_NUMPAD9) then
    Exit(Ord('0') + (AVk - VK_NUMPAD0));

  case AVk of
    VK_BACK:       Result := FLORIA_KS_BACKSPACE;
    VK_TAB:        Result := FLORIA_KS_TAB;
    VK_RETURN:     Result := FLORIA_KS_RETURN;
    VK_PAUSE:      Result := FLORIA_KS_PAUSE;
    VK_ESCAPE:     Result := FLORIA_KS_ESCAPE;
    VK_SPACE:      Result := Ord(' ');
    VK_PRIOR:      Result := FLORIA_KS_PAGE_UP;
    VK_NEXT:       Result := FLORIA_KS_PAGE_DOWN;
    VK_END:        Result := FLORIA_KS_END;
    VK_HOME:       Result := FLORIA_KS_HOME;
    VK_LEFT:       Result := FLORIA_KS_LEFT;
    VK_UP:         Result := FLORIA_KS_UP;
    VK_RIGHT:      Result := FLORIA_KS_RIGHT;
    VK_DOWN:       Result := FLORIA_KS_DOWN;
    VK_INSERT:     Result := FLORIA_KS_INSERT;
    VK_DELETE:     Result := FLORIA_KS_DELETE;
    VK_SHIFT,
    VK_LSHIFT:     Result := FLORIA_KS_SHIFT_L;
    VK_RSHIFT:     Result := FLORIA_KS_SHIFT_R;
    VK_CONTROL,
    VK_LCONTROL:   Result := FLORIA_KS_CONTROL_L;
    VK_RCONTROL:   Result := FLORIA_KS_CONTROL_R;
    VK_CAPITAL:    Result := FLORIA_KS_CAPS_LOCK;
    VK_MENU,
    VK_LMENU:      Result := FLORIA_KS_ALT_L;
    VK_RMENU:      Result := FLORIA_KS_ALT_R;
    VK_LWIN:       Result := FLORIA_KS_SUPER_L;
    VK_RWIN:       Result := FLORIA_KS_SUPER_R;
    VK_MULTIPLY:   Result := Ord('*');
    VK_ADD:        Result := Ord('+');
    VK_SUBTRACT:   Result := Ord('-');
    VK_DECIMAL:    Result := Ord('.');
    VK_DIVIDE:     Result := Ord('/');
    VK_OEM_1:      if AShiftDown then Result := Ord(':') else Result := Ord(';');
    VK_OEM_PLUS:   if AShiftDown then Result := Ord('+') else Result := Ord('=');
    VK_OEM_COMMA:  if AShiftDown then Result := Ord('<') else Result := Ord(',');
    VK_OEM_MINUS:  if AShiftDown then Result := Ord('_') else Result := Ord('-');
    VK_OEM_PERIOD: if AShiftDown then Result := Ord('>') else Result := Ord('.');
    VK_OEM_2:      if AShiftDown then Result := Ord('?') else Result := Ord('/');
    VK_OEM_3:      if AShiftDown then Result := Ord('~') else Result := Ord('`');
    VK_OEM_4:      if AShiftDown then Result := Ord('{') else Result := Ord('[');
    VK_OEM_5:      if AShiftDown then Result := Ord('|') else Result := Ord('\');
    VK_OEM_6:      if AShiftDown then Result := Ord('}') else Result := Ord(']');
    VK_OEM_7:      if AShiftDown then Result := Ord('"') else Result := Ord('''');
  else
    Result := 0;
  end;
end;

function Win32ConsumeWideChar(AUnit: UInt16; var AHighSurrogate: UInt16; out AUtf8: string): Boolean;
var
  cp: UInt32;
begin
  Result := False;
  AUtf8 := '';

  // Ignore ASCII control chars (< 32) and DEL (127); keys handle those via WM_KEYDOWN.
  if (AUnit < 32) or (AUnit = 127) then
  begin
    AHighSurrogate := 0;
    Exit;
  end;

  if (AUnit >= $D800) and (AUnit <= $DBFF) then
  begin
    AHighSurrogate := AUnit;
    Exit;
  end;

  if (AUnit >= $DC00) and (AUnit <= $DFFF) then
  begin
    if AHighSurrogate <> 0 then
    begin
      cp := $10000 + (UInt32(AHighSurrogate - $D800) shl 10) + UInt32(AUnit - $DC00);
      AHighSurrogate := 0;
      AUtf8 := CodePointToUtf8(cp);
      Result := AUtf8 <> '';
    end;
    Exit;
  end;

  AHighSurrogate := 0;
  AUtf8 := CodePointToUtf8(UInt32(AUnit));
  Result := AUtf8 <> '';
end;

end.
