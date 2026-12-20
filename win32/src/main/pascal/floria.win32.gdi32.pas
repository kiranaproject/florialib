unit Floria.Win32.Gdi32;

// Floria.Win32.Gdi32
// ==================
// Win32 gdi32.dll DIB presentation and WGL pixel format bindings
// (compiled only on Windows targets).
//
// All `cdecl; external` declarations live in the implementation section behind
// Pascal wrappers so Win64 ABI lowering is always preserved across cached unit
// interfaces.

interface

{$IFDEF WINDOWS}
type
  TWinPixelFormatDescriptor = record
    NSize: UInt16;
    NVersion: UInt16;
    DwFlags: UInt32;
    IPixelType: Byte;
    CColorBits: Byte;
    CRedBits: Byte;
    CRedShift: Byte;
    CGreenBits: Byte;
    CGreenShift: Byte;
    CBlueBits: Byte;
    CBlueShift: Byte;
    CAlphaBits: Byte;
    CAlphaShift: Byte;
    CAccumBits: Byte;
    CAccumRedBits: Byte;
    CAccumGreenBits: Byte;
    CAccumBlueBits: Byte;
    CAccumAlphaBits: Byte;
    CDepthBits: Byte;
    CStencilBits: Byte;
    CAuxBuffers: Byte;
    ILayerType: Byte;
    BReserved: Byte;
    DwLayerMask: UInt32;
    DwVisibleMask: UInt32;
    DwDamageMask: UInt32;
  end;

const
  PFD_DOUBLEBUFFER    = $00000001;
  PFD_DRAW_TO_WINDOW  = $00000004;
  PFD_SUPPORT_OPENGL  = $00000020;
  PFD_TYPE_RGBA       = 0;
  PFD_MAIN_PLANE      = 0;

function StretchDIBits(AHDC: Pointer;
  ADestX, ADestY, ADestW, ADestH: Int32;
  ASrcX, ASrcY, ASrcW, ASrcH: Int32;
  ALpBits, ALpBitsInfo: Pointer;
  AIUsage, ARop: UInt32): Int32;
function CreateCompatibleDC(AHDC: Pointer): Pointer;
function DeleteDC(AHDC: Pointer): Int32;
function SelectObject(AHDC, AObj: Pointer): Pointer;
function DeleteObject(AObj: Pointer): Int32;
function BitBlt(AHDC: Pointer; AX, AY, AW, AH: Int32; AHSrcDC: Pointer; ASrcX, ASrcY: Int32; ARop: UInt32): Int32;
function ChoosePixelFormat(AHDC: Pointer; const APfd: TWinPixelFormatDescriptor): Int32;
function SetPixelFormat(AHDC: Pointer; AFormat: Int32; const APfd: TWinPixelFormatDescriptor): Int32;
function SwapBuffers(AHDC: Pointer): Int32;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
function raw_StretchDIBits(AHDC: Pointer;
  ADestX, ADestY, ADestW, ADestH: Int32;
  ASrcX, ASrcY, ASrcW, ASrcH: Int32;
  ALpBits, ALpBitsInfo: Pointer;
  AIUsage, ARop: UInt32): Int32; cdecl; external 'gdi32' name 'StretchDIBits';
function raw_CreateCompatibleDC(AHDC: Pointer): Pointer; cdecl; external 'gdi32' name 'CreateCompatibleDC';
function raw_DeleteDC(AHDC: Pointer): Int32; cdecl; external 'gdi32' name 'DeleteDC';
function raw_SelectObject(AHDC, AObj: Pointer): Pointer; cdecl; external 'gdi32' name 'SelectObject';
function raw_DeleteObject(AObj: Pointer): Int32; cdecl; external 'gdi32' name 'DeleteObject';
function raw_BitBlt(AHDC: Pointer; AX, AY, AW, AH: Int32; AHSrcDC: Pointer; ASrcX, ASrcY: Int32; ARop: UInt32): Int32; cdecl; external 'gdi32' name 'BitBlt';
function raw_ChoosePixelFormat(AHDC: Pointer; const APfd: TWinPixelFormatDescriptor): Int32; cdecl; external 'gdi32' name 'ChoosePixelFormat';
function raw_SetPixelFormat(AHDC: Pointer; AFormat: Int32; const APfd: TWinPixelFormatDescriptor): Int32; cdecl; external 'gdi32' name 'SetPixelFormat';
function raw_SwapBuffers(AHDC: Pointer): Int32; cdecl; external 'gdi32' name 'SwapBuffers';

function StretchDIBits(AHDC: Pointer;
  ADestX, ADestY, ADestW, ADestH: Int32;
  ASrcX, ASrcY, ASrcW, ASrcH: Int32;
  ALpBits, ALpBitsInfo: Pointer;
  AIUsage, ARop: UInt32): Int32;
begin
  Result := raw_StretchDIBits(AHDC, ADestX, ADestY, ADestW, ADestH,
    ASrcX, ASrcY, ASrcW, ASrcH, ALpBits, ALpBitsInfo, AIUsage, ARop);
end;

function CreateCompatibleDC(AHDC: Pointer): Pointer;
begin
  Result := raw_CreateCompatibleDC(AHDC);
end;

function DeleteDC(AHDC: Pointer): Int32;
begin
  Result := raw_DeleteDC(AHDC);
end;

function SelectObject(AHDC, AObj: Pointer): Pointer;
begin
  Result := raw_SelectObject(AHDC, AObj);
end;

function DeleteObject(AObj: Pointer): Int32;
begin
  Result := raw_DeleteObject(AObj);
end;

function BitBlt(AHDC: Pointer; AX, AY, AW, AH: Int32; AHSrcDC: Pointer; ASrcX, ASrcY: Int32; ARop: UInt32): Int32;
begin
  Result := raw_BitBlt(AHDC, AX, AY, AW, AH, AHSrcDC, ASrcX, ASrcY, ARop);
end;

function ChoosePixelFormat(AHDC: Pointer; const APfd: TWinPixelFormatDescriptor): Int32;
begin
  Result := raw_ChoosePixelFormat(AHDC, APfd);
end;

function SetPixelFormat(AHDC: Pointer; AFormat: Int32; const APfd: TWinPixelFormatDescriptor): Int32;
begin
  Result := raw_SetPixelFormat(AHDC, AFormat, APfd);
end;

function SwapBuffers(AHDC: Pointer): Int32;
begin
  Result := raw_SwapBuffers(AHDC);
end;
{$ENDIF}

end.
