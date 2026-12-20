unit Floria.Win32.Kernel32;

// Floria.Win32.Kernel32
// =====================
// Win32 kernel32.dll bindings (compiled only on Windows targets).
//
// NOTE: All `cdecl; external` declarations are kept private inside the
// implementation section and exposed through Pascal wrappers in the interface.
// This guarantees Win64 ABI call lowering (%rcx/%rdx/%r8/%r9 + 32-byte shadow
// space) even when downstream units import this unit from a cached .o/.bu
// interface file.

interface

{$IFDEF WINDOWS}
function GetModuleHandleW(AModuleName: Pointer): Pointer;
function GetCurrentThreadId(): UInt32;
function GlobalAlloc(AFlags: UInt32; ABytes: UInt64): Pointer;
function GlobalLock(AHMem: Pointer): Pointer;
function GlobalUnlock(AHMem: Pointer): Int32;
function GetLogicalDrives(): UInt32;
function QueryPerformanceCounter(ACount: Pointer): Int32;
function QueryPerformanceFrequency(AFreq: Pointer): Int32;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
function raw_GetModuleHandleW(AModuleName: Pointer): Pointer; cdecl; external 'kernel32' name 'GetModuleHandleW';
function raw_GetCurrentThreadId(): UInt32; cdecl; external 'kernel32' name 'GetCurrentThreadId';
function raw_GlobalAlloc(AFlags: UInt32; ABytes: UInt64): Pointer; cdecl; external 'kernel32' name 'GlobalAlloc';
function raw_GlobalLock(AHMem: Pointer): Pointer; cdecl; external 'kernel32' name 'GlobalLock';
function raw_GlobalUnlock(AHMem: Pointer): Int32; cdecl; external 'kernel32' name 'GlobalUnlock';
function raw_GetLogicalDrives(): UInt32; cdecl; external 'kernel32' name 'GetLogicalDrives';
function raw_QueryPerformanceCounter(ACount: Pointer): Int32; cdecl; external 'kernel32' name 'QueryPerformanceCounter';
function raw_QueryPerformanceFrequency(AFreq: Pointer): Int32; cdecl; external 'kernel32' name 'QueryPerformanceFrequency';

function GetModuleHandleW(AModuleName: Pointer): Pointer;
begin
  Result := raw_GetModuleHandleW(AModuleName);
end;

function GetCurrentThreadId(): UInt32;
begin
  Result := raw_GetCurrentThreadId();
end;

function GlobalAlloc(AFlags: UInt32; ABytes: UInt64): Pointer;
begin
  Result := raw_GlobalAlloc(AFlags, ABytes);
end;

function GlobalLock(AHMem: Pointer): Pointer;
begin
  Result := raw_GlobalLock(AHMem);
end;

function GlobalUnlock(AHMem: Pointer): Int32;
begin
  Result := raw_GlobalUnlock(AHMem);
end;

function GetLogicalDrives(): UInt32;
begin
  Result := raw_GetLogicalDrives();
end;

function QueryPerformanceCounter(ACount: Pointer): Int32;
begin
  Result := raw_QueryPerformanceCounter(ACount);
end;

function QueryPerformanceFrequency(AFreq: Pointer): Int32;
begin
  Result := raw_QueryPerformanceFrequency(AFreq);
end;
{$ENDIF}

end.
