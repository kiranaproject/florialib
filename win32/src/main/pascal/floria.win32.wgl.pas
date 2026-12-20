unit Floria.Win32.Wgl;

// Floria.Win32.Wgl
// ================
// Dynamic loader for Windows OpenGL (WGL) context management in opengl32.dll.
// Zero hard link-time dependencies; gracefully reports unavailable on systems
// without OpenGL drivers.

interface

function Win32WglIsAvailable(): Boolean;
function Win32WglSetupPixelFormat(AHdc: Pointer): Boolean;
function Win32WglCreateContext(AHdc: Pointer): Pointer;
function Win32WglDeleteContext(AHglrc: Pointer): Boolean;
function Win32WglMakeCurrent(AHdc, AHglrc: Pointer): Boolean;
function Win32WglGetCurrentContext(): Pointer;
function Win32WglShareLists(AHglrc1, AHglrc2: Pointer): Boolean;
function Win32WglSetSwapInterval(AInterval: Int32): Boolean;
function Win32WglSwapBuffers(AHdc: Pointer): Boolean;

implementation

{$IFDEF WINDOWS}
uses
  Floria.DynLib, Floria.Win32.Gdi32;

type
  TwglCreateContext = function(AHdc: Pointer): Pointer; cdecl;
  TwglDeleteContext = function(AHglrc: Pointer): Int32; cdecl;
  TwglMakeCurrent   = function(AHdc, AHglrc: Pointer): Int32; cdecl;
  TwglGetCurrentContext = function(): Pointer; cdecl;
  TwglShareLists    = function(AHglrc1, AHglrc2: Pointer): Int32; cdecl;
  TwglGetProcAddress = function(AName: PChar): Pointer; cdecl;
  TwglSwapIntervalEXT = function(AInterval: Int32): Int32; cdecl;

var
  GWglLoaded: Boolean = False;
  GOpenGLLib: TLibHandle = nil;
  GwglCreateContext: TwglCreateContext = nil;
  GwglDeleteContext: TwglDeleteContext = nil;
  GwglMakeCurrent: TwglMakeCurrent = nil;
  GwglGetCurrentContext: TwglGetCurrentContext = nil;
  GwglShareLists: TwglShareLists = nil;
  GwglGetProcAddress: TwglGetProcAddress = nil;

procedure EnsureWglLoaded();
begin
  if GWglLoaded then Exit;
  GWglLoaded := True;
  GOpenGLLib := LoadLibrary('opengl32.dll');
  if GOpenGLLib <> nil then
  begin
    GwglCreateContext := TwglCreateContext(GetProcedureAddress(GOpenGLLib, 'wglCreateContext'));
    GwglDeleteContext := TwglDeleteContext(GetProcedureAddress(GOpenGLLib, 'wglDeleteContext'));
    GwglMakeCurrent := TwglMakeCurrent(GetProcedureAddress(GOpenGLLib, 'wglMakeCurrent'));
    GwglGetCurrentContext := TwglGetCurrentContext(GetProcedureAddress(GOpenGLLib, 'wglGetCurrentContext'));
    GwglShareLists := TwglShareLists(GetProcedureAddress(GOpenGLLib, 'wglShareLists'));
    GwglGetProcAddress := TwglGetProcAddress(GetProcedureAddress(GOpenGLLib, 'wglGetProcAddress'));
  end;
end;

function Win32WglIsAvailable(): Boolean;
begin
  EnsureWglLoaded();
  Result := Assigned(GwglCreateContext) and Assigned(GwglDeleteContext) and Assigned(GwglMakeCurrent);
end;

function Win32WglSetupPixelFormat(AHdc: Pointer): Boolean;
var
  pfd: TWinPixelFormatDescriptor;
  fmt: Int32;
begin
  Result := False;
  if AHdc = nil then Exit;
  FillByte(pfd, SizeOf(pfd), 0);
  pfd.NSize := SizeOf(pfd);
  pfd.NVersion := 1;
  pfd.DwFlags := PFD_DRAW_TO_WINDOW or PFD_SUPPORT_OPENGL or PFD_DOUBLEBUFFER;
  pfd.IPixelType := PFD_TYPE_RGBA;
  pfd.CColorBits := 32;
  pfd.CAlphaBits := 8;
  pfd.CDepthBits := 24;
  pfd.CStencilBits := 8;
  pfd.ILayerType := PFD_MAIN_PLANE;

  fmt := ChoosePixelFormat(AHdc, pfd);
  if fmt = 0 then Exit;
  Result := SetPixelFormat(AHdc, fmt, pfd) <> 0;
end;

function Win32WglCreateContext(AHdc: Pointer): Pointer;
begin
  Result := nil;
  if AHdc = nil then Exit;
  if not Win32WglIsAvailable() then Exit;
  Result := GwglCreateContext(AHdc);
end;

function Win32WglDeleteContext(AHglrc: Pointer): Boolean;
begin
  Result := False;
  if AHglrc = nil then Exit;
  if not Win32WglIsAvailable() then Exit;
  Result := GwglDeleteContext(AHglrc) <> 0;
end;

function Win32WglMakeCurrent(AHdc, AHglrc: Pointer): Boolean;
begin
  Result := False;
  if not Win32WglIsAvailable() then Exit;
  Result := GwglMakeCurrent(AHdc, AHglrc) <> 0;
end;

function Win32WglGetCurrentContext(): Pointer;
begin
  Result := nil;
  EnsureWglLoaded();
  if Assigned(GwglGetCurrentContext) then
    Result := GwglGetCurrentContext();
end;

function Win32WglShareLists(AHglrc1, AHglrc2: Pointer): Boolean;
begin
  Result := False;
  if (AHglrc1 = nil) or (AHglrc2 = nil) then Exit;
  EnsureWglLoaded();
  if Assigned(GwglShareLists) then
    Result := GwglShareLists(AHglrc1, AHglrc2) <> 0;
end;

function Win32WglSetSwapInterval(AInterval: Int32): Boolean;
var
  fnPtr: Pointer;
  setSwap: TwglSwapIntervalEXT;
begin
  Result := False;
  EnsureWglLoaded();
  if not Assigned(GwglGetProcAddress) then Exit;
  fnPtr := GwglGetProcAddress(PChar('wglSwapIntervalEXT'));
  if (Int64(fnPtr) = 0) or (Int64(fnPtr) = 1) or (Int64(fnPtr) = 2) or
     (Int64(fnPtr) = 3) or (Int64(fnPtr) = -1) then
    Exit;
  setSwap := TwglSwapIntervalEXT(fnPtr);
  Result := setSwap(AInterval) <> 0;
end;

function Win32WglSwapBuffers(AHdc: Pointer): Boolean;
begin
  if AHdc = nil then Exit(False);
  Result := SwapBuffers(AHdc) <> 0;
end;

{$ELSE}

function Win32WglIsAvailable(): Boolean;
begin
  Result := False;
end;

function Win32WglSetupPixelFormat(AHdc: Pointer): Boolean;
begin
  Result := False;
end;

function Win32WglCreateContext(AHdc: Pointer): Pointer;
begin
  Result := nil;
end;

function Win32WglDeleteContext(AHglrc: Pointer): Boolean;
begin
  Result := False;
end;

function Win32WglMakeCurrent(AHdc, AHglrc: Pointer): Boolean;
begin
  Result := False;
end;

function Win32WglGetCurrentContext(): Pointer;
begin
  Result := nil;
end;

function Win32WglShareLists(AHglrc1, AHglrc2: Pointer): Boolean;
begin
  Result := False;
end;

function Win32WglSetSwapInterval(AInterval: Int32): Boolean;
begin
  Result := False;
end;

function Win32WglSwapBuffers(AHdc: Pointer): Boolean;
begin
  Result := False;
end;

{$ENDIF}

end.
