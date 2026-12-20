unit Floria.Win32.Types;

// Floria.Win32.Types
// ==================
// Win64 ABI structures, constants, and pure-Pascal UTF-8 <-> UTF-16 helpers
// shared by Floria.Win32.* and Floria.Toolkit.Backend.Win32.

interface

type
  TWideBuffer = array of UInt16;
  PUInt16 = ^UInt16;

  TWinPoint = record
    X: Int32;
    Y: Int32;
  end;

  TWinRect = record
    Left: Int32;
    Top: Int32;
    Right: Int32;
    Bottom: Int32;
  end;
  PWinRect = ^TWinRect;

  TWinNcCalcSizeParams = record
    Rgrc: array[0..2] of TWinRect;
    Lppos: Pointer;
  end;
  PWinNcCalcSizeParams = ^TWinNcCalcSizeParams;

  TWinMsg = record
    Hwnd: Pointer;
    Message: UInt32;
    Pad0: UInt32;
    WParam: UInt64;
    LParam: Int64;
    Time: UInt32;
    Pt: TWinPoint;
    LPrivate: UInt32;
  end;

  TWinWndClassExW = record
    CbSize: UInt32;
    Style: UInt32;
    LpfnWndProc: Pointer;
    CbClsExtra: Int32;
    CbWndExtra: Int32;
    HInstance: Pointer;
    HIcon: Pointer;
    HCursor: Pointer;
    HbrBackground: Pointer;
    LpszMenuName: Pointer;
    LpszClassName: Pointer;
    HIconSm: Pointer;
  end;

  TWinPaintStruct = record
    Hdc: Pointer;
    FErase: Int32;
    RcPaint: TWinRect;
    FRestore: Int32;
    FIncUpdate: Int32;
    RgbReserved: array[0..31] of Byte;
  end;

  TWinBitmapInfoHeader = record
    BiSize: UInt32;
    BiWidth: Int32;
    BiHeight: Int32;
    BiPlanes: UInt16;
    BiBitCount: UInt16;
    BiCompression: UInt32;
    BiSizeImage: UInt32;
    BiXPelsPerMeter: Int32;
    BiYPelsPerMeter: Int32;
    BiClrUsed: UInt32;
    BiClrImportant: UInt32;
  end;

  TWinTrackMouseEvent = record
    CbSize: UInt32;
    DwFlags: UInt32;
    HwndTrack: Pointer;
    DwHoverTime: UInt32;
    Pad0: UInt32;
  end;

  TWinMinMaxInfo = record
    PtReserved: TWinPoint;
    PtMaxSize: TWinPoint;
    PtMaxPosition: TWinPoint;
    PtMinTrackSize: TWinPoint;
    PtMaxTrackSize: TWinPoint;
  end;
  PWinMinMaxInfo = ^TWinMinMaxInfo;

  TWinMargins = record
    CxLeftWidth: Int32;
    CxRightWidth: Int32;
    CyTopHeight: Int32;
    CyBottomHeight: Int32;
  end;

const
  // Window class styles
  CS_VREDRAW = $0001;
  CS_HREDRAW = $0002;
  CS_DBLCLKS = $0008;

  // Window styles
  WS_OVERLAPPED       = $00000000;
  WS_POPUP            = $80000000;
  WS_CHILD            = $40000000;
  WS_VISIBLE          = $10000000;
  WS_CLIPSIBLINGS     = $04000000;
  WS_CLIPCHILDREN     = $02000000;
  WS_CAPTION          = $00C00000;
  WS_BORDER           = $00800000;
  WS_SYSMENU          = $00080000;
  WS_THICKFRAME       = $00040000;
  WS_MINIMIZEBOX      = $00020000;
  WS_MAXIMIZEBOX      = $00010000;
  WS_OVERLAPPEDWINDOW = $00CF0000;

  // Extended window styles
  WS_EX_TOPMOST       = $00000008;
  WS_EX_ACCEPTFILES   = $00000010;
  WS_EX_TOOLWINDOW    = $00000080;
  WS_EX_APPWINDOW     = $00040000;
  WS_EX_LAYERED       = $00080000;
  WS_EX_NOACTIVATE    = $08000000;

  CW_USEDEFAULT = Int32($80000000);

  // ShowWindow commands
  SW_HIDE       = 0;
  SW_SHOWNORMAL = 1;
  SW_MAXIMIZE   = 3;
  SW_SHOWNOACTIVATE = 4;
  SW_SHOW       = 5;
  SW_MINIMIZE   = 6;
  SW_RESTORE    = 9;

  // SetWindowPos flags
  SWP_NOSIZE       = $0001;
  SWP_NOMOVE       = $0002;
  SWP_NOZORDER     = $0004;
  SWP_NOACTIVATE   = $0010;
  SWP_FRAMECHANGED = $0020;

  // GetWindowLongPtr / SetWindowLongPtr indices
  GWL_STYLE   = -16;
  GWL_EXSTYLE = -20;

  // Layered window attributes
  LWA_ALPHA = $00000002;

  // PeekMessage / MsgWaitForMultipleObjects
  PM_REMOVE   = $0001;
  QS_ALLINPUT = $04FF;
  INFINITE    = $FFFFFFFF;

  // DPI awareness
  DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4;

  // GDI DIB constants
  BI_RGB         = 0;
  DIB_RGB_COLORS = 0;
  SRCCOPY        = $00CC0020;

  // Clipboard / Global memory
  CF_UNICODETEXT = 13;
  GMEM_MOVEABLE  = $0002;

  // TrackMouseEvent
  TME_LEAVE = $00000002;

  // System metrics
  SM_CXSCREEN = 0;
  SM_CYSCREEN = 1;

  // Standard cursor resource IDs (MAKEINTRESOURCEW)
  IDC_ARROW    = 32512;
  IDC_IBEAM    = 32513;
  IDC_WAIT     = 32514;
  IDC_CROSS    = 32515;
  IDC_SIZENWSE = 32642;
  IDC_SIZENESW = 32643;
  IDC_SIZEWE   = 32644;
  IDC_SIZENS   = 32645;
  IDC_SIZEALL  = 32646;
  IDC_NO       = 32648;
  IDC_HAND     = 32649;

  // Hit-test codes
  HTCLIENT      = 1;
  HTCAPTION     = 2;
  HTLEFT        = 10;
  HTRIGHT       = 11;
  HTTOP         = 12;
  HTTOPLEFT     = 13;
  HTTOPRIGHT    = 14;
  HTBOTTOM      = 15;
  HTBOTTOMLEFT  = 16;
  HTBOTTOMRIGHT = 17;

  // Window messages
  WM_DESTROY         = $0002;
  WM_MOVE            = $0003;
  WM_SIZE            = $0005;
  WM_ACTIVATE        = $0006;
  WM_SETFOCUS        = $0007;
  WM_KILLFOCUS       = $0008;
  WM_PAINT           = $000F;
  WM_CLOSE           = $0010;
  WM_QUIT            = $0012;
  WM_ERASEBKGND      = $0014;
  WM_SETTINGCHANGE   = $001A;
  WM_SETCURSOR       = $0020;
  WM_GETMINMAXINFO   = $0024;
  WM_NCCALCSIZE      = $0083;
  WM_NCHITTEST       = $0084;
  WM_NCLBUTTONDOWN   = $00A1;
  WM_KEYDOWN         = $0100;
  WM_KEYUP           = $0101;
  WM_CHAR            = $0102;
  WM_SYSKEYDOWN      = $0104;
  WM_SYSKEYUP        = $0105;
  WM_SYSCHAR         = $0106;
  WM_IME_STARTCOMPOSITION = $010D;
  WM_IME_ENDCOMPOSITION   = $010E;
  WM_IME_COMPOSITION      = $010F;
  WM_MOUSEMOVE       = $0200;
  WM_LBUTTONDOWN     = $0201;
  WM_LBUTTONUP       = $0202;
  WM_LBUTTONDBLCLK   = $0203;
  WM_RBUTTONDOWN     = $0204;
  WM_RBUTTONUP       = $0205;
  WM_MBUTTONDOWN     = $0207;
  WM_MBUTTONUP       = $0208;
  WM_MOUSEWHEEL      = $020A;
  WM_MOUSEHWHEEL     = $020E;
  WM_CAPTURECHANGED  = $0215;
  WM_DROPFILES       = $0233;
  WM_MOUSELEAVE      = $02A3;
  WM_DPICHANGED      = $02E0;
  WM_APP_WAKE        = $8001;

  // Virtual-key codes
  VK_BACK       = $08;
  VK_TAB        = $09;
  VK_RETURN     = $0D;
  VK_SHIFT      = $10;
  VK_CONTROL    = $11;
  VK_MENU       = $12;
  VK_PAUSE      = $13;
  VK_CAPITAL    = $14;
  VK_ESCAPE     = $1B;
  VK_SPACE      = $20;
  VK_PRIOR      = $21; // Page Up
  VK_NEXT       = $22; // Page Down
  VK_END        = $23;
  VK_HOME       = $24;
  VK_LEFT       = $25;
  VK_UP         = $26;
  VK_RIGHT      = $27;
  VK_DOWN       = $28;
  VK_INSERT     = $2D;
  VK_DELETE     = $2E;
  VK_LWIN       = $5B;
  VK_RWIN       = $5C;
  VK_NUMPAD0    = $60;
  VK_NUMPAD9    = $69;
  VK_MULTIPLY   = $6A;
  VK_ADD        = $6B;
  VK_SUBTRACT   = $6D;
  VK_DECIMAL    = $6E;
  VK_DIVIDE     = $6F;
  VK_F1         = $70;
  VK_F12        = $7B;
  VK_NUMLOCK    = $90;
  VK_LSHIFT     = $A0;
  VK_RSHIFT     = $A1;
  VK_LCONTROL   = $A2;
  VK_RCONTROL   = $A3;
  VK_LMENU      = $A4;
  VK_RMENU      = $A5;
  VK_OEM_1      = $BA; // ;:
  VK_OEM_PLUS   = $BB; // =+
  VK_OEM_COMMA  = $BC; // ,<
  VK_OEM_MINUS  = $BD; // -_
  VK_OEM_PERIOD = $BE; // .>
  VK_OEM_2      = $BF; // /?
  VK_OEM_3      = $C0; // `~
  VK_OEM_4      = $DB; // [{
  VK_OEM_5      = $DC; // \|
  VK_OEM_6      = $DD; // ]}
  VK_OEM_7      = $DE; // '"

function Utf8ToWideBuffer(const AStr: string): TWideBuffer;
function WidePtrToUtf8(APtr: Pointer; AMaxUnits: Int32 = -1): string;
function WideBufferToUtf8(const ABuf: TWideBuffer): string;
function CodePointToUtf8(ACp: UInt32): string;

implementation

function CodePointToUtf8(ACp: UInt32): string;
var
  b: array[0..3] of Byte;
begin
  if ACp < $80 then
  begin
    Result := Chr(Byte(ACp));
  end
  else if ACp < $800 then
  begin
    b[0] := Byte($C0 or (ACp shr 6));
    b[1] := Byte($80 or (ACp and $3F));
    Result := Chr(b[0]) + Chr(b[1]);
  end
  else if ACp < $10000 then
  begin
    b[0] := Byte($E0 or (ACp shr 12));
    b[1] := Byte($80 or ((ACp shr 6) and $3F));
    b[2] := Byte($80 or (ACp and $3F));
    Result := Chr(b[0]) + Chr(b[1]) + Chr(b[2]);
  end
  else if ACp <= $10FFFF then
  begin
    b[0] := Byte($F0 or (ACp shr 18));
    b[1] := Byte($80 or ((ACp shr 12) and $3F));
    b[2] := Byte($80 or ((ACp shr 6) and $3F));
    b[3] := Byte($80 or (ACp and $3F));
    Result := Chr(b[0]) + Chr(b[1]) + Chr(b[2]) + Chr(b[3]);
  end
  else
    Result := '';
end;

function Utf8ToWideBuffer(const AStr: string): TWideBuffer;
var
  i, len, outLen: Int32;
  b0, b1, b2, b3: Byte;
  cp, u: UInt32;

  procedure PushUnit(AVal: UInt16);
  begin
    if outLen >= Length(Result) then
      SetLength(Result, Length(Result) + 32);
    Result[outLen] := AVal;
    Inc(outLen);
  end;
begin
  len := Length(AStr);
  SetLength(Result, len + 2);
  outLen := 0;
  i := 0;
  while i < len do
  begin
    b0 := Byte(AStr[i]);
    if b0 < $80 then
    begin
      cp := b0;
      Inc(i);
    end
    else if ((b0 and $E0) = $C0) and (i + 1 < len) then
    begin
      b1 := Byte(AStr[i + 1]);
      cp := (UInt32(b0 and $1F) shl 6) or UInt32(b1 and $3F);
      Inc(i, 2);
    end
    else if ((b0 and $F0) = $E0) and (i + 2 < len) then
    begin
      b1 := Byte(AStr[i + 1]);
      b2 := Byte(AStr[i + 2]);
      cp := (UInt32(b0 and $0F) shl 12) or (UInt32(b1 and $3F) shl 6) or UInt32(b2 and $3F);
      Inc(i, 3);
    end
    else if ((b0 and $F8) = $F0) and (i + 3 < len) then
    begin
      b1 := Byte(AStr[i + 1]);
      b2 := Byte(AStr[i + 2]);
      b3 := Byte(AStr[i + 3]);
      cp := (UInt32(b0 and $07) shl 18) or (UInt32(b1 and $3F) shl 12) or
            (UInt32(b2 and $3F) shl 6) or UInt32(b3 and $3F);
      Inc(i, 4);
    end
    else
    begin
      cp := $FFFD;
      Inc(i);
    end;

    if cp <= $FFFF then
      PushUnit(UInt16(cp))
    else
    begin
      u := cp - $10000;
      PushUnit(UInt16($D800 + (u shr 10)));
      PushUnit(UInt16($DC00 + (u and $3FF)));
    end;
  end;
  PushUnit(0);
  SetLength(Result, outLen);
end;

function WidePtrToUtf8(APtr: Pointer; AMaxUnits: Int32): string;
var
  baseAddr: UInt64;
  i: Int32;
  u1, u2: UInt16;
  cp: UInt32;
begin
  Result := '';
  if APtr = nil then Exit;
  baseAddr := UInt64(APtr);
  i := 0;
  while (AMaxUnits < 0) or (i < AMaxUnits) do
  begin
    u1 := PUInt16(Pointer(baseAddr + UInt64(i) * 2))^;
    if u1 = 0 then Break;
    Inc(i);
    if (u1 >= $D800) and (u1 <= $DBFF) and ((AMaxUnits < 0) or (i < AMaxUnits)) then
    begin
      u2 := PUInt16(Pointer(baseAddr + UInt64(i) * 2))^;
      if (u2 >= $DC00) and (u2 <= $DFFF) then
      begin
        cp := $10000 + (UInt32(u1 - $D800) shl 10) + UInt32(u2 - $DC00);
        Inc(i);
      end
      else
        cp := $FFFD;
    end
    else
      cp := u1;
    Result := Result + CodePointToUtf8(cp);
  end;
end;

function WideBufferToUtf8(const ABuf: TWideBuffer): string;
begin
  if Length(ABuf) = 0 then Exit('');
  Result := WidePtrToUtf8(@ABuf[0], Length(ABuf));
end;

end.
