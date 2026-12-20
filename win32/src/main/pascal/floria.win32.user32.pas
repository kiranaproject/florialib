unit Floria.Win32.User32;

// Floria.Win32.User32
// ===================
// Win32 user32.dll windowing, input, cursor, and clipboard bindings
// (compiled only on Windows targets).
//
// All `cdecl; external` declarations live in the implementation section behind
// Pascal wrappers so Win64 ABI lowering is always preserved across cached unit
// interfaces.

interface

{$IFDEF WINDOWS}
uses
  Floria.Win32.Types;

function RegisterClassExW(const AClass: TWinWndClassExW): UInt16;
function CreateWindowExW(ADwExStyle: UInt32; ALpClassName, ALpWindowName: Pointer;
  ADwStyle: UInt32; AX, AY, AWidth, AHeight: Int32;
  AHWndParent, AHMenu, AHInstance, ALpParam: Pointer): Pointer;
function DestroyWindow(AHWnd: Pointer): Int32;
function DefWindowProcW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64;
function ShowWindow(AHWnd: Pointer; ANCmdShow: Int32): Int32;
function UpdateWindow(AHWnd: Pointer): Int32;
function SetWindowTextW(AHWnd: Pointer; ALpString: Pointer): Int32;
function GetClientRect(AHWnd: Pointer; var ARect: TWinRect): Int32;
function GetWindowRect(AHWnd: Pointer; var ARect: TWinRect): Int32;
function ClientToScreen(AHWnd: Pointer; var APt: TWinPoint): Int32;
function ScreenToClient(AHWnd: Pointer; var APt: TWinPoint): Int32;
function SetWindowPos(AHWnd, AHWndInsertAfter: Pointer; AX, AY, ACx, ACy: Int32; AUFlags: UInt32): Int32;
function AdjustWindowRectEx(var ARect: TWinRect; ADwStyle: UInt32; ABMenu: Int32; ADwExStyle: UInt32): Int32;
function GetWindowLongPtrW(AHWnd: Pointer; ANIndex: Int32): Int64;
function SetWindowLongPtrW(AHWnd: Pointer; ANIndex: Int32; ANewLong: Int64): Int64;
function InvalidateRect(AHWnd: Pointer; ARect: Pointer; ABErase: Int32): Int32;
function PeekMessageW(var AMsg: TWinMsg; AHWnd: Pointer; AWMsgFilterMin, AWMsgFilterMax, AWRemoveMsg: UInt32): Int32;
function TranslateMessage(const AMsg: TWinMsg): Int32;
function DispatchMessageW(const AMsg: TWinMsg): Int64;
function MsgWaitForMultipleObjects(ANCount: UInt32; AHandles: Pointer; AFWaitAll: Int32; ADwMilliseconds, ADwWakeMask: UInt32): UInt32;
procedure PostQuitMessage(ANExitCode: Int32);
function PostMessageW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int32;
function SendMessageW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64;
function BeginPaint(AHWnd: Pointer; var APs: TWinPaintStruct): Pointer;
function EndPaint(AHWnd: Pointer; const APs: TWinPaintStruct): Int32;
function GetDC(AHWnd: Pointer): Pointer;
function ReleaseDC(AHWnd, AHDC: Pointer): Int32;
function SetCapture(AHWnd: Pointer): Pointer;
function ReleaseCapture(): Int32;
function TrackMouseEvent(var AEventTrack: TWinTrackMouseEvent): Int32;
function SetFocus(AHWnd: Pointer): Pointer;
function SetForegroundWindow(AHWnd: Pointer): Int32;
function BringWindowToTop(AHWnd: Pointer): Int32;
function EnableWindow(AHWnd: Pointer; AEnable: Int32): Int32;
function GetKeyState(ANVirtKey: Int32): Int16;
function LoadCursorW(AHInstance, ACursorName: Pointer): Pointer;
function SetCursor(AHCursor: Pointer): Pointer;
function OpenClipboard(AHWndNewOwner: Pointer): Int32;
function CloseClipboard(): Int32;
function EmptyClipboard(): Int32;
function IsClipboardFormatAvailable(AFormat: UInt32): Int32;
function GetClipboardData(AFormat: UInt32): Pointer;
function SetClipboardData(AFormat: UInt32; AHMem: Pointer): Pointer;
function GetSystemMetrics(ANIndex: Int32): Int32;
function SetLayeredWindowAttributes(AHWnd: Pointer; ACrKey: UInt32; ABAlpha: Byte; ADwFlags: UInt32): Int32;
function IsZoomed(AHWnd: Pointer): Int32;
function IsIconic(AHWnd: Pointer): Int32;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
function raw_RegisterClassExW(const AClass: TWinWndClassExW): UInt16; cdecl; external 'user32' name 'RegisterClassExW';
function raw_CreateWindowExW(ADwExStyle: UInt32; ALpClassName, ALpWindowName: Pointer;
  ADwStyle: UInt32; AX, AY, AWidth, AHeight: Int32;
  AHWndParent, AHMenu, AHInstance, ALpParam: Pointer): Pointer; cdecl; external 'user32' name 'CreateWindowExW';
function raw_DestroyWindow(AHWnd: Pointer): Int32; cdecl; external 'user32' name 'DestroyWindow';
function raw_DefWindowProcW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64; cdecl; external 'user32' name 'DefWindowProcW';
function raw_ShowWindow(AHWnd: Pointer; ANCmdShow: Int32): Int32; cdecl; external 'user32' name 'ShowWindow';
function raw_UpdateWindow(AHWnd: Pointer): Int32; cdecl; external 'user32' name 'UpdateWindow';
function raw_SetWindowTextW(AHWnd: Pointer; ALpString: Pointer): Int32; cdecl; external 'user32' name 'SetWindowTextW';
function raw_GetClientRect(AHWnd: Pointer; var ARect: TWinRect): Int32; cdecl; external 'user32' name 'GetClientRect';
function raw_GetWindowRect(AHWnd: Pointer; var ARect: TWinRect): Int32; cdecl; external 'user32' name 'GetWindowRect';
function raw_ClientToScreen(AHWnd: Pointer; var APt: TWinPoint): Int32; cdecl; external 'user32' name 'ClientToScreen';
function raw_ScreenToClient(AHWnd: Pointer; var APt: TWinPoint): Int32; cdecl; external 'user32' name 'ScreenToClient';
function raw_SetWindowPos(AHWnd, AHWndInsertAfter: Pointer; AX, AY, ACx, ACy: Int32; AUFlags: UInt32): Int32; cdecl; external 'user32' name 'SetWindowPos';
function raw_AdjustWindowRectEx(var ARect: TWinRect; ADwStyle: UInt32; ABMenu: Int32; ADwExStyle: UInt32): Int32; cdecl; external 'user32' name 'AdjustWindowRectEx';
function raw_GetWindowLongPtrW(AHWnd: Pointer; ANIndex: Int32): Int64; cdecl; external 'user32' name 'GetWindowLongPtrW';
function raw_SetWindowLongPtrW(AHWnd: Pointer; ANIndex: Int32; ANewLong: Int64): Int64; cdecl; external 'user32' name 'SetWindowLongPtrW';
function raw_InvalidateRect(AHWnd: Pointer; ARect: Pointer; ABErase: Int32): Int32; cdecl; external 'user32' name 'InvalidateRect';
function raw_PeekMessageW(var AMsg: TWinMsg; AHWnd: Pointer; AWMsgFilterMin, AWMsgFilterMax, AWRemoveMsg: UInt32): Int32; cdecl; external 'user32' name 'PeekMessageW';
function raw_TranslateMessage(const AMsg: TWinMsg): Int32; cdecl; external 'user32' name 'TranslateMessage';
function raw_DispatchMessageW(const AMsg: TWinMsg): Int64; cdecl; external 'user32' name 'DispatchMessageW';
function raw_MsgWaitForMultipleObjects(ANCount: UInt32; AHandles: Pointer; AFWaitAll: Int32; ADwMilliseconds, ADwWakeMask: UInt32): UInt32; cdecl; external 'user32' name 'MsgWaitForMultipleObjects';
procedure raw_PostQuitMessage(ANExitCode: Int32); cdecl; external 'user32' name 'PostQuitMessage';
function raw_PostMessageW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int32; cdecl; external 'user32' name 'PostMessageW';
function raw_SendMessageW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64; cdecl; external 'user32' name 'SendMessageW';
function raw_BeginPaint(AHWnd: Pointer; var APs: TWinPaintStruct): Pointer; cdecl; external 'user32' name 'BeginPaint';
function raw_EndPaint(AHWnd: Pointer; const APs: TWinPaintStruct): Int32; cdecl; external 'user32' name 'EndPaint';
function raw_GetDC(AHWnd: Pointer): Pointer; cdecl; external 'user32' name 'GetDC';
function raw_ReleaseDC(AHWnd, AHDC: Pointer): Int32; cdecl; external 'user32' name 'ReleaseDC';
function raw_SetCapture(AHWnd: Pointer): Pointer; cdecl; external 'user32' name 'SetCapture';
function raw_ReleaseCapture(): Int32; cdecl; external 'user32' name 'ReleaseCapture';
function raw_TrackMouseEvent(var AEventTrack: TWinTrackMouseEvent): Int32; cdecl; external 'user32' name 'TrackMouseEvent';
function raw_SetFocus(AHWnd: Pointer): Pointer; cdecl; external 'user32' name 'SetFocus';
function raw_SetForegroundWindow(AHWnd: Pointer): Int32; cdecl; external 'user32' name 'SetForegroundWindow';
function raw_BringWindowToTop(AHWnd: Pointer): Int32; cdecl; external 'user32' name 'BringWindowToTop';
function raw_EnableWindow(AHWnd: Pointer; AEnable: Int32): Int32; cdecl; external 'user32' name 'EnableWindow';
function raw_GetKeyState(ANVirtKey: Int32): Int16; cdecl; external 'user32' name 'GetKeyState';
function raw_LoadCursorW(AHInstance, ACursorName: Pointer): Pointer; cdecl; external 'user32' name 'LoadCursorW';
function raw_SetCursor(AHCursor: Pointer): Pointer; cdecl; external 'user32' name 'SetCursor';
function raw_OpenClipboard(AHWndNewOwner: Pointer): Int32; cdecl; external 'user32' name 'OpenClipboard';
function raw_CloseClipboard(): Int32; cdecl; external 'user32' name 'CloseClipboard';
function raw_EmptyClipboard(): Int32; cdecl; external 'user32' name 'EmptyClipboard';
function raw_IsClipboardFormatAvailable(AFormat: UInt32): Int32; cdecl; external 'user32' name 'IsClipboardFormatAvailable';
function raw_GetClipboardData(AFormat: UInt32): Pointer; cdecl; external 'user32' name 'GetClipboardData';
function raw_SetClipboardData(AFormat: UInt32; AHMem: Pointer): Pointer; cdecl; external 'user32' name 'SetClipboardData';
function raw_GetSystemMetrics(ANIndex: Int32): Int32; cdecl; external 'user32' name 'GetSystemMetrics';
function raw_SetLayeredWindowAttributes(AHWnd: Pointer; ACrKey: UInt32; ABAlpha: Byte; ADwFlags: UInt32): Int32; cdecl; external 'user32' name 'SetLayeredWindowAttributes';
function raw_IsZoomed(AHWnd: Pointer): Int32; cdecl; external 'user32' name 'IsZoomed';
function raw_IsIconic(AHWnd: Pointer): Int32; cdecl; external 'user32' name 'IsIconic';

function RegisterClassExW(const AClass: TWinWndClassExW): UInt16;
begin
  Result := raw_RegisterClassExW(AClass);
end;

function CreateWindowExW(ADwExStyle: UInt32; ALpClassName, ALpWindowName: Pointer;
  ADwStyle: UInt32; AX, AY, AWidth, AHeight: Int32;
  AHWndParent, AHMenu, AHInstance, ALpParam: Pointer): Pointer;
begin
  Result := raw_CreateWindowExW(ADwExStyle, ALpClassName, ALpWindowName,
    ADwStyle, AX, AY, AWidth, AHeight, AHWndParent, AHMenu, AHInstance, ALpParam);
end;

function DestroyWindow(AHWnd: Pointer): Int32;
begin
  Result := raw_DestroyWindow(AHWnd);
end;

function DefWindowProcW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64;
begin
  Result := raw_DefWindowProcW(AHWnd, AMsg, AWParam, ALParam);
end;

function ShowWindow(AHWnd: Pointer; ANCmdShow: Int32): Int32;
begin
  Result := raw_ShowWindow(AHWnd, ANCmdShow);
end;

function UpdateWindow(AHWnd: Pointer): Int32;
begin
  Result := raw_UpdateWindow(AHWnd);
end;

function SetWindowTextW(AHWnd: Pointer; ALpString: Pointer): Int32;
begin
  Result := raw_SetWindowTextW(AHWnd, ALpString);
end;

function GetClientRect(AHWnd: Pointer; var ARect: TWinRect): Int32;
begin
  Result := raw_GetClientRect(AHWnd, ARect);
end;

function GetWindowRect(AHWnd: Pointer; var ARect: TWinRect): Int32;
begin
  Result := raw_GetWindowRect(AHWnd, ARect);
end;

function ClientToScreen(AHWnd: Pointer; var APt: TWinPoint): Int32;
begin
  Result := raw_ClientToScreen(AHWnd, APt);
end;

function ScreenToClient(AHWnd: Pointer; var APt: TWinPoint): Int32;
begin
  Result := raw_ScreenToClient(AHWnd, APt);
end;

function SetWindowPos(AHWnd, AHWndInsertAfter: Pointer; AX, AY, ACx, ACy: Int32; AUFlags: UInt32): Int32;
begin
  Result := raw_SetWindowPos(AHWnd, AHWndInsertAfter, AX, AY, ACx, ACy, AUFlags);
end;

function AdjustWindowRectEx(var ARect: TWinRect; ADwStyle: UInt32; ABMenu: Int32; ADwExStyle: UInt32): Int32;
begin
  Result := raw_AdjustWindowRectEx(ARect, ADwStyle, ABMenu, ADwExStyle);
end;

function GetWindowLongPtrW(AHWnd: Pointer; ANIndex: Int32): Int64;
begin
  Result := raw_GetWindowLongPtrW(AHWnd, ANIndex);
end;

function SetWindowLongPtrW(AHWnd: Pointer; ANIndex: Int32; ANewLong: Int64): Int64;
begin
  Result := raw_SetWindowLongPtrW(AHWnd, ANIndex, ANewLong);
end;

function InvalidateRect(AHWnd: Pointer; ARect: Pointer; ABErase: Int32): Int32;
begin
  Result := raw_InvalidateRect(AHWnd, ARect, ABErase);
end;

function PeekMessageW(var AMsg: TWinMsg; AHWnd: Pointer; AWMsgFilterMin, AWMsgFilterMax, AWRemoveMsg: UInt32): Int32;
begin
  Result := raw_PeekMessageW(AMsg, AHWnd, AWMsgFilterMin, AWMsgFilterMax, AWRemoveMsg);
end;

function TranslateMessage(const AMsg: TWinMsg): Int32;
begin
  Result := raw_TranslateMessage(AMsg);
end;

function DispatchMessageW(const AMsg: TWinMsg): Int64;
begin
  Result := raw_DispatchMessageW(AMsg);
end;

function MsgWaitForMultipleObjects(ANCount: UInt32; AHandles: Pointer; AFWaitAll: Int32; ADwMilliseconds, ADwWakeMask: UInt32): UInt32;
begin
  Result := raw_MsgWaitForMultipleObjects(ANCount, AHandles, AFWaitAll, ADwMilliseconds, ADwWakeMask);
end;

procedure PostQuitMessage(ANExitCode: Int32);
begin
  raw_PostQuitMessage(ANExitCode);
end;

function PostMessageW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int32;
begin
  Result := raw_PostMessageW(AHWnd, AMsg, AWParam, ALParam);
end;

function SendMessageW(AHWnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64;
begin
  Result := raw_SendMessageW(AHWnd, AMsg, AWParam, ALParam);
end;

function BeginPaint(AHWnd: Pointer; var APs: TWinPaintStruct): Pointer;
begin
  Result := raw_BeginPaint(AHWnd, APs);
end;

function EndPaint(AHWnd: Pointer; const APs: TWinPaintStruct): Int32;
begin
  Result := raw_EndPaint(AHWnd, APs);
end;

function GetDC(AHWnd: Pointer): Pointer;
begin
  Result := raw_GetDC(AHWnd);
end;

function ReleaseDC(AHWnd, AHDC: Pointer): Int32;
begin
  Result := raw_ReleaseDC(AHWnd, AHDC);
end;

function SetCapture(AHWnd: Pointer): Pointer;
begin
  Result := raw_SetCapture(AHWnd);
end;

function ReleaseCapture(): Int32;
begin
  Result := raw_ReleaseCapture();
end;

function TrackMouseEvent(var AEventTrack: TWinTrackMouseEvent): Int32;
begin
  Result := raw_TrackMouseEvent(AEventTrack);
end;

function SetFocus(AHWnd: Pointer): Pointer;
begin
  Result := raw_SetFocus(AHWnd);
end;

function SetForegroundWindow(AHWnd: Pointer): Int32;
begin
  Result := raw_SetForegroundWindow(AHWnd);
end;

function BringWindowToTop(AHWnd: Pointer): Int32;
begin
  Result := raw_BringWindowToTop(AHWnd);
end;

function EnableWindow(AHWnd: Pointer; AEnable: Int32): Int32;
begin
  Result := raw_EnableWindow(AHWnd, AEnable);
end;

function GetKeyState(ANVirtKey: Int32): Int16;
begin
  Result := raw_GetKeyState(ANVirtKey);
end;

function LoadCursorW(AHInstance, ACursorName: Pointer): Pointer;
begin
  Result := raw_LoadCursorW(AHInstance, ACursorName);
end;

function SetCursor(AHCursor: Pointer): Pointer;
begin
  Result := raw_SetCursor(AHCursor);
end;

function OpenClipboard(AHWndNewOwner: Pointer): Int32;
begin
  Result := raw_OpenClipboard(AHWndNewOwner);
end;

function CloseClipboard(): Int32;
begin
  Result := raw_CloseClipboard();
end;

function EmptyClipboard(): Int32;
begin
  Result := raw_EmptyClipboard();
end;

function IsClipboardFormatAvailable(AFormat: UInt32): Int32;
begin
  Result := raw_IsClipboardFormatAvailable(AFormat);
end;

function GetClipboardData(AFormat: UInt32): Pointer;
begin
  Result := raw_GetClipboardData(AFormat);
end;

function SetClipboardData(AFormat: UInt32; AHMem: Pointer): Pointer;
begin
  Result := raw_SetClipboardData(AFormat, AHMem);
end;

function GetSystemMetrics(ANIndex: Int32): Int32;
begin
  Result := raw_GetSystemMetrics(ANIndex);
end;

function SetLayeredWindowAttributes(AHWnd: Pointer; ACrKey: UInt32; ABAlpha: Byte; ADwFlags: UInt32): Int32;
begin
  Result := raw_SetLayeredWindowAttributes(AHWnd, ACrKey, ABAlpha, ADwFlags);
end;

function IsZoomed(AHWnd: Pointer): Int32;
begin
  Result := raw_IsZoomed(AHWnd);
end;

function IsIconic(AHWnd: Pointer): Int32;
begin
  Result := raw_IsIconic(AHWnd);
end;
{$ENDIF}

end.
