unit Floria.X11.Protocols.Test;

interface

uses
  SysUtils, blaise.testing,
  Floria.X11.Auth,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.KeySyms,
  Floria.X11.Keyboard,
  Floria.X11.ICCCM,
  Floria.X11.EWMH,
  Floria.X11.Selection,
  Floria.X11.Shape,
  Floria.X11.XFixes,
  Floria.X11.Render,
  Floria.X11.Cursor;

type
  TBytes = Floria.X11.Auth.TBytes;

  TX11ProtocolsTest = class(TTestCase)
  private
    function RequireDisplayOrConnect(out AConn: TX11Connection): Boolean;
  published
    procedure TestKeysymUnicodeAndConversion();
    procedure TestXCursorSyntheticBinaryParser();
    procedure TestLiveKeyboardAndModifierMapping();
    procedure TestLiveIcccmAndEwmhProperties();
    procedure TestLiveSelectionAndClientMessage();
    procedure TestLiveShapeXFixesRenderAndCursor();
  end;

implementation

function TX11ProtocolsTest.RequireDisplayOrConnect(out AConn: TX11Connection): Boolean;
var
  ReqEnv: string;
begin
  AConn := TX11Connection.Create();
  Result := AConn.Connect('');
  if not Result then
  begin
    ReqEnv := GetEnvironmentVariable('FLORIA_REQUIRE_DISPLAY');
    AConn := nil;
    if ReqEnv = '1' then
      Fail('FLORIA_REQUIRE_DISPLAY=1 set, but TX11Connection.Connect failed');
  end;
end;

procedure AppendLE32(var B: TBytes; V: UInt32);
var
  N: Int32;
begin
  N := Length(B);
  SetLength(B, N + 4);
  B[N + 0] := Byte(V and $FF);
  B[N + 1] := Byte((V shr 8) and $FF);
  B[N + 2] := Byte((V shr 16) and $FF);
  B[N + 3] := Byte((V shr 24) and $FF);
end;

procedure TX11ProtocolsTest.TestKeysymUnicodeAndConversion();
begin
  AssertEquals('ASCII A', 'A', X11KeysymToUTF8($0041));
  AssertEquals('ASCII space', ' ', X11KeysymToUTF8(XK_space));
  AssertEquals('KP 7', '7', X11KeysymToUTF8(XK_KP_7));
  // Direct Unicode U+20AC Euro Sign -> 0x010020AC -> UTF-8 bytes E2 82 AC ('€')
  AssertEquals('Euro UTF-8', Chr($E2) + Chr($82) + Chr($AC), X11KeysymToUTF8($010020AC));
  AssertEquals('lower->upper', Int64($0041), Int64(X11KeysymToUpper($0061)));
  AssertEquals('upper->lower', Int64($0061), Int64(X11KeysymToLower($0041)));
end;

procedure TX11ProtocolsTest.TestXCursorSyntheticBinaryParser();
var
  Raw: TBytes;
  Imgs: TX11XCursorImageArray;
begin
  SetLength(Raw, 0);
  // Header: magic 'Xcur', header=16, version=0x10000, ntoc=1
  AppendLE32(Raw, $72756358);
  AppendLE32(Raw, 16);
  AppendLE32(Raw, $00010000);
  AppendLE32(Raw, 1);
  // TOC entry: type=IMAGE (0xFFFD0002), subtype=24, pos=28
  AppendLE32(Raw, $FFFD0002);
  AppendLE32(Raw, 24);
  AppendLE32(Raw, 28);
  // Image header at offset 28: hdr_size=36, type, subtype=24, ver=1, w=2, h=2, xhot=1, yhot=1, delay=0
  AppendLE32(Raw, 36);
  AppendLE32(Raw, $FFFD0002);
  AppendLE32(Raw, 24);
  AppendLE32(Raw, 1);
  AppendLE32(Raw, 2);
  AppendLE32(Raw, 2);
  AppendLE32(Raw, 1);
  AppendLE32(Raw, 1);
  AppendLE32(Raw, 0);
  // 2x2 pixels
  AppendLE32(Raw, $FFFF0000);
  AppendLE32(Raw, $FF00FF00);
  AppendLE32(Raw, $FF0000FF);
  AppendLE32(Raw, $FFFFFFFF);

  AssertTrue('Xcursor parses', ParseXCursorBytes(Raw, 24, Imgs));
  AssertEquals('1 frame', 1, Length(Imgs));
  AssertEquals('w=2', 2, Int32(Imgs[0].Width));
  AssertEquals('h=2', 2, Int32(Imgs[0].Height));
  AssertEquals('xhot=1', 1, Int32(Imgs[0].XHot));
  AssertEquals('16 pixel bytes', 16, Length(Imgs[0].Pixels));
end;

procedure TX11ProtocolsTest.TestLiveKeyboardAndModifierMapping();
var
  Conn: TX11Connection;
  KS: TX11KeySymbols;
  EscCodes: TX11KeycodeArray;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  KS := nil;
  try
    KS := TX11KeySymbols.Create(Conn);
    AssertTrue('SymsPerKeycode > 0', KS.KeySymsPerKeycode > 0);
    EscCodes := KS.GetKeycodes(XK_Escape);
    AssertTrue('Escape keycode present', Length(EscCodes) > 0);
    AssertEquals('Resolve Escape', Int64(XK_Escape), Int64(KS.ResolveKeysym(EscCodes[0], 0)));
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    KS := nil;
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11ProtocolsTest.TestLiveIcccmAndEwmhProperties();
var
  Conn: TX11Connection;
  Ewmh: TX11EwmhConnection;
  Win: UInt32;
  SH, SHOut: TX11SizeHints;
  Cls: TX11WMClass;
  MWM, MWMOut: TX11MWMHints;
  St, IconW: UInt32;
  States: TX11UInt32Array;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  Ewmh := nil;
  try
    Ewmh := TX11EwmhConnection.Create(Conn);
    AssertTrue('_NET_WM_NAME interned', Ewmh._NET_WM_NAME <> 0);
    AssertTrue('_NET_WM_STATE_MAXIMIZED_VERT interned', Ewmh._NET_WM_STATE_MAXIMIZED_VERT <> 0);

    Win := X11CreateSimpleWindow(Conn, Conn.DefaultScreen.Root, 0, 0, 120, 80, 0, 0);

    FillByte(SH, SizeOf(SH), 0);
    SH.Flags := X11_ICCCM_SIZE_HINT_P_MIN_SIZE or X11_ICCCM_SIZE_HINT_P_SIZE;
    SH.Width := 120;
    SH.Height := 80;
    SH.MinWidth := 64;
    SH.MinHeight := 48;
    X11SetWMNormalHints(Conn, Win, SH);
    X11SetWMClass(Conn, Win, 'floria_test', 'FloriaTest');

    FillByte(MWM, SizeOf(MWM), 0);
    MWM.Flags := X11_MWM_HINTS_DECORATIONS;
    MWM.Decorations := 0;
    X11SetMWMHints(Conn, Win, Ewmh._MOTIF_WM_HINTS, MWM);
    X11SetWMState(Conn, Win, Ewmh.WM_STATE, X11_ICCCM_WM_STATE_NORMAL, 0);

    Ewmh.SetWmName(Win, 'Floria Protocols Test');
    Ewmh.SetWmState(Win, [Ewmh._NET_WM_STATE_ABOVE]);
    Conn.Flush();

    AssertTrue('GetWMNormalHints ok', X11GetWMNormalHintsSync(Conn, Win, SHOut));
    AssertEquals('MinWidth=64', 64, SHOut.MinWidth);
    AssertTrue('GetWMClass ok', X11GetWMClassSync(Conn, Win, Cls));
    AssertEquals('InstanceName', 'floria_test', Cls.InstanceName);
    AssertEquals('ClassName', 'FloriaTest', Cls.ClassName);
    AssertTrue('GetMWMHints ok', X11GetMWMHintsSync(Conn, Win, Ewmh._MOTIF_WM_HINTS, MWMOut));
    AssertEquals('MWM Flags', Int64(X11_MWM_HINTS_DECORATIONS), Int64(MWMOut.Flags));
    AssertTrue('GetWMState ok', X11GetWMStateSync(Conn, Win, Ewmh.WM_STATE, St, IconW));
    AssertEquals('WM_STATE Normal', Int64(X11_ICCCM_WM_STATE_NORMAL), Int64(St));
    AssertEquals('EWMH Name', 'Floria Protocols Test', Ewmh.GetWmNameSync(Win));
    States := Ewmh.GetWmStateSync(Win);
    AssertEquals('1 EWMH state', 1, Length(States));
    AssertEquals('EWMH state ABOVE', Int64(Ewmh._NET_WM_STATE_ABOVE), Int64(States[0]));

    X11DestroyWindow(Conn, Win);
    Conn.Flush();
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    Ewmh := nil;
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11ProtocolsTest.TestLiveSelectionAndClientMessage();
var
  Conn: TX11Connection;
  Atoms: TX11UInt32Array;
  Win: UInt32;
  TextOut: string;
  IsIncr: Boolean;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  try
    Atoms := X11InternAtomsBatch(Conn, ['_FLORIA_TEST_SEL', '_FLORIA_SEL_PROP', 'UTF8_STRING', 'INCR']);
    Win := X11CreateSimpleWindow(Conn, Conn.DefaultScreen.Root, 0, 0, 32, 32, 0, 0);

    X11SetSelectionOwner(Conn, Win, Atoms[0], X11_CURRENT_TIME);
    Conn.Flush();
    AssertEquals('Selection owner is Win', Int64(Win), Int64(X11GetSelectionOwnerSync(Conn, Atoms[0])));

    X11SetSelectionText(Conn, Win, Atoms[1], Atoms[2], 'copied-text-utf8');
    Conn.Flush();
    AssertTrue('ReadSelectionText ok', X11ReadSelectionText(Conn, Win, Atoms[1], Atoms[3], IsIncr, TextOut));
    AssertFalse('Not INCR', IsIncr);
    AssertEquals('Selection text', 'copied-text-utf8', TextOut);

    X11DestroyWindow(Conn, Win);
    Conn.Flush();
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11ProtocolsTest.TestLiveShapeXFixesRenderAndCursor();
var
  Conn: TX11Connection;
  Shape: TX11ShapeInfo;
  XFixes: TX11XFixesInfo;
  Render: TX11RenderInfo;
  CursorCtx: TX11CursorContext;
  Win, Pm, Pic, Reg, Cur: UInt32;
  R: array[0..0] of TX11Rect;
  RawPix: TBytes;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  CursorCtx := nil;
  try
    Shape := X11QueryShapeExtension(Conn);
    XFixes := X11QueryXFixesExtension(Conn);
    Render := X11QueryRenderExtension(Conn);

    Win := X11CreateSimpleWindow(Conn, Conn.DefaultScreen.Root, 0, 0, 48, 48, 0, 0);
    R[0].X := 4; R[0].Y := 4; R[0].Width := 40; R[0].Height := 40;

    if Shape.Available then
      X11ShapeRectangles(Conn, Shape, X11_SHAPE_SO_SET, X11_SHAPE_SK_INPUT, X11_SHAPE_ORDER_UNSORTED, Win, 0, 0, R);

    if XFixes.Available then
    begin
      Reg := X11XFixesCreateRegion(Conn, XFixes, R);
      X11XFixesSetWindowShapeRegion(Conn, XFixes, Win, X11_SHAPE_SK_BOUNDING, 0, 0, Reg);
      X11XFixesDestroyRegion(Conn, XFixes, Reg);
    end;

    if Render.Available then
    begin
      AssertTrue('Argb32Format present', Render.Argb32Format <> 0);
      Pm := X11CreatePixmap(Conn, Conn.DefaultScreen.Root, 32, 4, 4);
      Pic := X11RenderCreatePicture(Conn, Render, Pm, Render.Argb32Format, 0, []);
      R[0].X := 0; R[0].Y := 0; R[0].Width := 4; R[0].Height := 4;
      X11RenderFillRectangles(Conn, Render, X11_RENDER_OP_SRC, Pic, $FFFF, $0000, $0000, $FFFF, R);
      X11RenderFreePicture(Conn, Render, Pic);
      Conn.Flush();

      AssertTrue('GetImage after RenderFill ok', X11GetImageZPixmap(Conn, Pm, 0, 0, 4, 4, $FFFFFFFF, RawPix));
      AssertEquals('pixel Blue=0', 0, Int32(RawPix[0]));
      AssertEquals('pixel Red=255', 255, Int32(RawPix[2]));
      X11FreePixmap(Conn, Pm);
    end;

    CursorCtx := TX11CursorContext.Create(Conn, Render);
    Cur := CursorCtx.LoadCursor('left_ptr');
    AssertTrue('LoadCursor left_ptr non-zero', Cur <> 0);
    X11ChangeWindowAttributes(Conn, Win, X11_CW_CURSOR, [Cur]);
    X11FreeCursor(Conn, Cur);

    X11DestroyWindow(Conn, Win);
    Conn.Flush();
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    CursorCtx := nil;
    Conn.Disconnect();
    Conn := nil;
  end;
end;

initialization
  RegisterTest(TX11ProtocolsTest);

end.
