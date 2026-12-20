unit Floria.X11.Wire.Test;

interface

uses
  SysUtils, blaise.testing,
  Floria.X11.Auth,
  Floria.X11.Wire,
  Floria.X11.Core;

type
  TBytes = Floria.X11.Auth.TBytes;
  PUInt32 = ^UInt32;

  TX11WireTest = class(TTestCase)
  private
    function RequireDisplayOrConnect(out AConn: TX11Connection): Boolean;
  published
    procedure TestParseDisplayUnixAndTcp();
    procedure TestParseDisplayInvalid();
    procedure TestParseAuthBytes();
    procedure TestWidenSequence16();
    procedure TestPacketWriterLittleEndian();
    procedure TestLiveHandshakeAndVisuals();
    procedure TestLiveBatchAtomsAndProperties();
    procedure TestLivePutAndGetImagePixelRoundTrip();
    procedure TestLiveShmPutImageAndEvents();
  end;

implementation

function TX11WireTest.RequireDisplayOrConnect(out AConn: TX11Connection): Boolean;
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

procedure TX11WireTest.TestParseDisplayUnixAndTcp();
var
  Spec: TX11DisplaySpec;
begin
  AssertTrue(':0 parses', ParseX11Display(':0', Spec));
  AssertTrue(':0 is unix', Spec.IsUnix);
  AssertEquals(':0 disp', 0, Spec.DisplayNum);
  AssertEquals(':0 screen', 0, Spec.ScreenNum);

  AssertTrue(':1.2 parses', ParseX11Display(':1.2', Spec));
  AssertTrue(':1.2 is unix', Spec.IsUnix);
  AssertEquals(':1.2 disp', 1, Spec.DisplayNum);
  AssertEquals(':1.2 screen', 2, Spec.ScreenNum);

  AssertTrue('unix:4 parses', ParseX11Display('unix:4', Spec));
  AssertTrue('unix:4 is unix', Spec.IsUnix);
  AssertEquals('unix:4 disp', 4, Spec.DisplayNum);

  AssertTrue('socket path parses', ParseX11Display('/tmp/launch-xx/org.x:0.1', Spec));
  AssertTrue('socket path is unix', Spec.IsUnix);
  AssertEquals('socket host path', '/tmp/launch-xx/org.x', Spec.Host);
  AssertEquals('socket disp', 0, Spec.DisplayNum);
  AssertEquals('socket screen', 1, Spec.ScreenNum);

  AssertTrue('localhost:10.0 parses', ParseX11Display('localhost:10.0', Spec));
  AssertFalse('localhost is tcp', Spec.IsUnix);
  AssertEquals('localhost host', 'localhost', Spec.Host);
  AssertEquals('localhost disp', 10, Spec.DisplayNum);

  AssertTrue('ipv6 bracketed parses', ParseX11Display('[::1]:2.1', Spec));
  AssertFalse('ipv6 is tcp', Spec.IsUnix);
  AssertEquals('ipv6 host', '::1', Spec.Host);
  AssertEquals('ipv6 disp', 2, Spec.DisplayNum);
  AssertEquals('ipv6 screen', 1, Spec.ScreenNum);
end;

procedure TX11WireTest.TestParseDisplayInvalid();
var
  Spec: TX11DisplaySpec;
begin
  AssertFalse('no colon fails', ParseX11Display('abc', Spec));
  AssertFalse('empty num fails', ParseX11Display('host:', Spec));
  AssertFalse('non-numeric display fails', ParseX11Display(':abc', Spec));
  AssertFalse('negative display fails', ParseX11Display(':-1', Spec));
  AssertFalse('trailing dot fails', ParseX11Display(':0.', Spec));
end;

procedure AppendBE16(var Buf: TBytes; V: UInt16);
var
  N: Int32;
begin
  N := Length(Buf);
  SetLength(Buf, N + 2);
  Buf[N]     := Byte((V shr 8) and $FF);
  Buf[N + 1] := Byte(V and $FF);
end;

procedure AppendBEStr(var Buf: TBytes; const S: string);
var
  N, I: Int32;
begin
  AppendBE16(Buf, UInt16(Length(S)));
  N := Length(Buf);
  SetLength(Buf, N + Length(S));
  for I := 0 to Length(S) - 1 do
    Buf[N + I] := Byte(S[I]);
end;

procedure TX11WireTest.TestParseAuthBytes();
var
  Raw: TBytes;
  Spec: TX11DisplaySpec;
  Cookie: TX11AuthCookie;
begin
  SetLength(Raw, 0);
  // Entry 1: Display 1 on local host
  AppendBE16(Raw, 256);
  AppendBEStr(Raw, 'myhost');
  AppendBEStr(Raw, '1');
  AppendBEStr(Raw, 'MIT-MAGIC-COOKIE-1');
  AppendBEStr(Raw, 'wrongcookie12345');

  // Entry 2: Display 0 on local host
  AppendBE16(Raw, 256);
  AppendBEStr(Raw, 'myhost');
  AppendBEStr(Raw, '0');
  AppendBEStr(Raw, 'MIT-MAGIC-COOKIE-1');
  AppendBEStr(Raw, '0123456789abcdef');

  AssertTrue('display :0', ParseX11Display(':0', Spec));
  Cookie := ParseX11AuthBytes(Raw, Spec, 'myhost');
  AssertTrue('cookie found for :0', Cookie.Found);
  AssertEquals('cookie name', 'MIT-MAGIC-COOKIE-1', Cookie.Name);
  AssertEquals('cookie len', 16, Length(Cookie.Data));
  AssertEquals('first byte', Ord('0'), Int32(Cookie.Data[0]));
  AssertEquals('last byte', Ord('f'), Int32(Cookie.Data[15]));
end;

procedure TX11WireTest.TestWidenSequence16();
begin
  AssertEquals('simple seq', Int64(42), Int64(WidenSequence16(42, 40, 50)));
  AssertEquals('wrap across 65536 forward', Int64(65538), Int64(WidenSequence16(2, 65530, 65540)));
  AssertEquals('high window exact match', Int64(131072), Int64(WidenSequence16(0, 131070, 131075)));
end;

procedure TX11WireTest.TestPacketWriterLittleEndian();
var
  W: TX11PacketWriter;
  B: TBytes;
begin
  W.Reset(64);
  W.WriteU8($12);
  W.WriteU16($3456);
  W.WriteU32($AABBCCDD);
  W.WriteStr('XYZ');
  W.Pad4();
  B := W.ToBytes();
  // 1 + 2 + 4 + 3 = 10 -> padded to 12
  AssertEquals('padded length', 12, Length(B));
  AssertEquals('byte 0', $12, Int32(B[0]));
  AssertEquals('u16 lo', $56, Int32(B[1]));
  AssertEquals('u16 hi', $34, Int32(B[2]));
  AssertEquals('u32 le', Int64($AABBCCDD), Int64(ReadU32LE(B, 3)));
  AssertEquals('str', 'XYZ', ReadStrBytes(B, 7, 3));
  AssertEquals('pad zero 0', 0, Int32(B[10]));
  AssertEquals('pad zero 1', 0, Int32(B[11]));
end;

procedure TX11WireTest.TestLiveHandshakeAndVisuals();
var
  Conn: TX11Connection;
  Exts: TX11ExtensionArray;
  VisId: UInt32;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  try
    AssertTrue('connected', Conn.Connected);
    AssertTrue('screens present', Length(Conn.Setup.Screens) > 0);
    AssertTrue('formats present', Length(Conn.Setup.Formats) > 0);
    AssertTrue('root non-zero', Conn.DefaultScreen.Root <> 0);
    AssertTrue('BIG-REQUESTS enabled', Conn.BigRequestsEnabled);

    VisId := Conn.FindVisualId(Conn.DefaultScreenIndex, Conn.DefaultScreen.RootDepth);
    AssertTrue('root visual found', VisId <> 0);

    Exts := Conn.QueryExtensionsBatch(['MIT-SHM', 'RENDER', 'SHAPE', 'BIG-REQUESTS']);
    AssertEquals('4 ext results', 4, Length(Exts));
    AssertTrue('BIG-REQUESTS present', Exts[3].Present);
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WireTest.TestLiveBatchAtomsAndProperties();
var
  Conn: TX11Connection;
  Atoms: TX11UInt32Array;
  Win: UInt32;
  Geom: TX11Geometry;
  PropVal, RoundName: string;
  Tree: TX11QueryTreeResult;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  try
    Atoms := X11InternAtomsBatch(Conn, [
      'WM_PROTOCOLS',
      'WM_DELETE_WINDOW',
      '_NET_WM_NAME',
      'UTF8_STRING',
      '_FLORIA_X11_UNIT_PROP'
    ]);
    AssertEquals('5 atoms', 5, Length(Atoms));
    AssertTrue('WM_DELETE_WINDOW non-zero', Atoms[1] <> 0);

    RoundName := X11GetAtomNameSync(Conn, Atoms[4]);
    AssertEquals('atom name round-trip', '_FLORIA_X11_UNIT_PROP', RoundName);

    Win := X11CreateSimpleWindow(Conn, Conn.DefaultScreen.Root, 10, 20, 160, 96, 0, 0);
    X11SetWindowTitleUTF8(Conn, Win, Atoms[2], Atoms[3], 'Floria Wire Test');
    PropVal := 'hello-x11-wire';
    X11ChangeProperty(Conn, Win, Atoms[4], Atoms[3], 8, PByte(PChar(PropVal)), UInt32(Length(PropVal)));
    AssertTrue('flush ok', Conn.Flush());

    AssertEquals('GetProperty utf8 round-trip', 'hello-x11-wire',
      X11GetPropertyString(Conn, Win, Atoms[4], Atoms[3]));
    X11DeleteProperty(Conn, Win, Atoms[4]);
    AssertEquals('GetProperty after delete is empty', '',
      X11GetPropertyString(Conn, Win, Atoms[4], Atoms[3]));

    AssertTrue('GetGeometry ok', X11GetGeometrySync(Conn, Win, Geom));
    AssertEquals('width 160', 160, Int32(Geom.Width));
    AssertEquals('height 96', 96, Int32(Geom.Height));

    AssertTrue('QueryTree ok', X11QueryTreeSync(Conn, Win, Tree));
    AssertEquals('parent is root', Int64(Conn.DefaultScreen.Root), Int64(Tree.Parent));

    X11DestroyWindow(Conn, Win);
    Conn.Flush();
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WireTest.TestLivePutAndGetImagePixelRoundTrip();
var
  Conn: TX11Connection;
  Pm, GC: UInt32;
  SrcPix: array of UInt32;
  OutBytes: TBytes;
  X, Y: Int32;
  GotPix, ExpPix: UInt32;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  try
    Pm := X11CreatePixmap(Conn, Conn.DefaultScreen.Root, Conn.DefaultScreen.RootDepth, 8, 8);
    GC := X11CreateGC(Conn, Pm);
    SetLength(SrcPix, 8 * 8);
    for Y := 0 to 7 do
      for X := 0 to 7 do
        SrcPix[Y * 8 + X] := (UInt32($FF) shl 24) or (UInt32(X * 32) shl 16) or (UInt32(Y * 32) shl 8) or UInt32($5A);

    AssertTrue('PutImage ok', X11PutImageZPixmap(Conn, Pm, GC, Conn.DefaultScreen.RootDepth, 8, 8, 0, 0, @SrcPix[0]));
    AssertTrue('GetImage ok', X11GetImageZPixmap(Conn, Pm, 0, 0, 8, 8, $FFFFFFFF, OutBytes));
    AssertEquals('8x8x4 image bytes', 256, Length(OutBytes));

    // Verify RGB channels (depth 24 ignores top 8 alpha/X bits on readback)
    ExpPix := SrcPix[3 * 8 + 5] and $00FFFFFF;
    GotPix := ReadU32LE(OutBytes, (3 * 8 + 5) * 4) and $00FFFFFF;
    AssertEquals('pixel (5,3) RGB matches', Int64(ExpPix), Int64(GotPix));

    X11FreeGC(Conn, GC);
    X11FreePixmap(Conn, Pm);
    Conn.Flush();
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WireTest.TestLiveShmPutImageAndEvents();
var
  Conn: TX11Connection;
  Shm: TX11ShmInfo;
  Surf: TX11ShmSurface;
  Win, GC: UInt32;
  P: PUInt32;
  I, Loops: Int32;
  Ev: TX11Event;
  GotShm: Boolean;
  Err: TX11RawError;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  try
    Shm := X11QueryShmExtension(Conn);
    if not Shm.Available then Exit;

    Win := X11CreateSimpleWindow(Conn, Conn.DefaultScreen.Root, 20, 20, 64, 64, 0,
      X11_EVENT_MASK_EXPOSURE or X11_EVENT_MASK_STRUCTURE_NOTIFY);
    GC := X11CreateGC(Conn, Win);
    X11MapWindow(Conn, Win);

    AssertTrue('CreateShmSurface ok', X11CreateShmSurface(Conn, Shm, 64, 64, Surf));
    P := PUInt32(Surf.Pixels);
    for I := 0 to 64 * 64 - 1 do
    begin
      P^ := $FF112233;
      Inc(P);
    end;

    AssertTrue('ShmPutImage ok', X11ShmPutImage(Conn, Shm, Win, GC,
      Conn.DefaultScreen.RootDepth, Surf, 0, 0, 64, 64, 0, 0, True));
    AssertTrue('Flush ok', Conn.Flush());

    GotShm := False;
    for Loops := 0 to 15 do
    begin
      if X11WaitEvent(Conn, Shm, Ev, 30) then
      begin
        repeat
          if Ev.Kind = xekShmCompletion then GotShm := True;
        until not X11PollEvent(Conn, Shm, Ev);
        if GotShm then Break;
      end;
    end;
    AssertTrue('ShmCompletion received', GotShm);

    X11DestroyShmSurface(Conn, Shm, Surf);
    X11FreeGC(Conn, GC);
    X11DestroyWindow(Conn, Win);
    Conn.Flush();
    AssertFalse('no async errors', Conn.PopAsyncError(Err));
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

initialization
  RegisterTest(TX11WireTest);

end.
