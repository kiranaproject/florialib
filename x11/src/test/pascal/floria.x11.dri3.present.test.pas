unit Floria.X11.DRI3.Present.Test;

interface

uses
  SysUtils, blaise.testing, Floria.DynLib,
  Floria.X11.Auth,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.DRI3,
  Floria.X11.Present;

type
  TBytes = Floria.X11.Auth.TBytes;

  TX11DRI3PresentTest = class(TTestCase)
  private
    function RequireDisplayOrConnect(out AConn: TX11Connection): Boolean;
  published
    procedure TestSyntheticPresentEventDecoding();
    procedure TestLiveDRI3OpenFdAndPresentQueries();
  end;

implementation

procedure WriteU16(var B: TBytes; Off: Int32; V: UInt16);
begin
  B[Off + 0] := Byte(V and $FF);
  B[Off + 1] := Byte((V shr 8) and $FF);
end;

procedure WriteU32(var B: TBytes; Off: Int32; V: UInt32);
begin
  B[Off + 0] := Byte(V and $FF);
  B[Off + 1] := Byte((V shr 8) and $FF);
  B[Off + 2] := Byte((V shr 16) and $FF);
  B[Off + 3] := Byte((V shr 24) and $FF);
end;

procedure WriteU64(var B: TBytes; Off: Int32; V: UInt64);
begin
  WriteU32(B, Off, UInt32(V and $FFFFFFFF));
  WriteU32(B, Off + 4, UInt32((V shr 32) and $FFFFFFFF));
end;

function TX11DRI3PresentTest.RequireDisplayOrConnect(out AConn: TX11Connection): Boolean;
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

procedure TX11DRI3PresentTest.TestSyntheticPresentEventDecoding();
var
  Pres: TX11PresentInfo;
  Raw: TBytes;
  Ev: TX11PresentEvent;
begin
  Pres.Available := True;
  Pres.MajorOpcode := 148;
  Pres.FirstEvent := 0;
  Pres.FirstError := 0;
  Pres.MajorVersion := 1;
  Pres.MinorVersion := 2;

  // 1. PresentIdleNotify (evtype = 2, 32 bytes)
  SetLength(Raw, 32);
  FillByte(Raw[0], 32, 0);
  Raw[0] := 35; // X11 GenericEvent
  Raw[1] := Pres.MajorOpcode;
  WriteU16(Raw, 2, 42);
  WriteU32(Raw, 4, 0); // length extra 4-byte units
  WriteU16(Raw, 8, X11_PRESENT_EV_IDLE_NOTIFY);
  WriteU32(Raw, 12, $1001); // event_id
  WriteU32(Raw, 16, $2002); // window
  WriteU32(Raw, 20, 77);    // serial
  WriteU32(Raw, 24, $3003); // pixmap
  WriteU32(Raw, 28, $4004); // idle_fence

  AssertTrue('Recognize Present IdleNotify', X11IsPresentEvent(Pres, Raw));
  AssertTrue('Decode Present IdleNotify', X11DecodePresentEvent(Pres, Raw, Ev));
  AssertTrue('Kind is pekIdleNotify', Ev.Kind = pekIdleNotify);
  AssertEquals('IdleNotify Window', Int64($2002), Int64(Ev.Window));
  AssertEquals('IdleNotify Serial', Int64(77), Int64(Ev.Serial));
  AssertEquals('IdleNotify Pixmap', Int64($3003), Int64(Ev.Pixmap));
  AssertEquals('IdleNotify Fence', Int64($4004), Int64(Ev.IdleFence));

  // Wrong opcode must return False
  Raw[1] := 149;
  AssertFalse('Non-matching extension opcode ignored', X11IsPresentEvent(Pres, Raw));

  // 2. PresentCompleteNotify (evtype = 1, 40 bytes)
  SetLength(Raw, 40);
  FillByte(Raw[0], 40, 0);
  Raw[0] := 35;
  Raw[1] := Pres.MajorOpcode;
  WriteU32(Raw, 4, 2); // 8 extra bytes
  WriteU16(Raw, 8, X11_PRESENT_EV_COMPLETE_NOTIFY);
  Raw[10] := X11_PRESENT_COMPLETE_KIND_PIXMAP;
  Raw[11] := X11_PRESENT_COMPLETE_MODE_FLIP;
  WriteU32(Raw, 12, $5005); // event_id
  WriteU32(Raw, 16, $6006); // window
  WriteU32(Raw, 20, 99);    // serial
  WriteU64(Raw, 24, UInt64(1234567890123));
  WriteU64(Raw, 32, UInt64(98765));

  AssertTrue('Decode Present CompleteNotify', X11DecodePresentEvent(Pres, Raw, Ev));
  AssertTrue('Kind is pekCompleteNotify', Ev.Kind = pekCompleteNotify);
  AssertEquals('CompleteKind', Int64(X11_PRESENT_COMPLETE_KIND_PIXMAP), Int64(Ev.CompleteKind));
  AssertEquals('CompleteMode', Int64(X11_PRESENT_COMPLETE_MODE_FLIP), Int64(Ev.CompleteMode));
  AssertEquals('Complete Serial', Int64(99), Int64(Ev.Serial));
  AssertEquals('Complete Ust', Int64(1234567890123), Int64(Ev.Ust));
  AssertEquals('Complete Msc', Int64(98765), Int64(Ev.Msc));

  // 3. PresentConfigureNotify (evtype = 0, 44 bytes)
  SetLength(Raw, 44);
  FillByte(Raw[0], 44, 0);
  Raw[0] := 35;
  Raw[1] := Pres.MajorOpcode;
  WriteU32(Raw, 4, 3);
  WriteU16(Raw, 8, X11_PRESENT_EV_CONFIGURE_NOTIFY);
  WriteU32(Raw, 12, $7007);
  WriteU32(Raw, 16, $8008);
  WriteU16(Raw, 20, 10);
  WriteU16(Raw, 22, 20);
  WriteU16(Raw, 24, 800);
  WriteU16(Raw, 26, 600);
  WriteU16(Raw, 28, 0);
  WriteU16(Raw, 30, 0);
  WriteU16(Raw, 32, 800);
  WriteU16(Raw, 34, 600);
  WriteU32(Raw, 36, 3);

  AssertTrue('Decode Present ConfigureNotify', X11DecodePresentEvent(Pres, Raw, Ev));
  AssertTrue('Kind is pekConfigureNotify', Ev.Kind = pekConfigureNotify);
  AssertEquals('Configure Width', Int64(800), Int64(Ev.Width));
  AssertEquals('Configure Height', Int64(600), Int64(Ev.Height));
  AssertEquals('Configure PixmapFlags', Int64(3), Int64(Ev.PixmapFlags));
end;

procedure TX11DRI3PresentTest.TestLiveDRI3OpenFdAndPresentQueries();
var
  Conn: TX11Connection;
  Dri3: TX11DRI3Info;
  Pres: TX11PresentInfo;
  Root, Win: UInt32;
  DrmFd: cint;
  Mods: TX11DRI3Modifiers;
  Caps, EvId: UInt32;
  Vals: array[0..0] of UInt32;
  GotComplete: Boolean;
  RawEv: TBytes;
  PEv: TX11PresentEvent;
  I: Int32;
begin
  if not RequireDisplayOrConnect(Conn) then Exit;
  try
    Root := Conn.RootWindow;

    Dri3 := X11QueryDRI3Extension(Conn, 1, 2);
    Pres := X11QueryPresentExtension(Conn, 1, 2);

    // If running on a display without DRI3/Present (e.g. basic Xvfb), skip gracefully
    if (not Dri3.Available) or (not Pres.Available) then Exit;

    AssertTrue('DRI3 MajorOpcode non-zero', Dri3.MajorOpcode <> 0);
    AssertTrue('Present MajorOpcode non-zero', Pres.MajorOpcode <> 0);

    DrmFd := -1;
    AssertTrue('X11DRI3OpenSync succeeds and passes DRM FD via SCM_RIGHTS',
      X11DRI3OpenSync(Conn, Dri3, Root, DrmFd, 0));
    AssertTrue('Received valid DRM FD >= 0', DrmFd >= 0);
    X11CloseFd(DrmFd);

    Mods := X11DRI3GetSupportedModifiersSync(Conn, Dri3, Root, 24, 32);
    // Just verify the reply parses cleanly without closing the connection
    AssertTrue('Connection remains healthy after GetSupportedModifiers',
      Conn.Connected and (Length(Mods.WindowModifiers) >= 0));

    Caps := X11PresentQueryCapabilitiesSync(Conn, Pres, Root);
    AssertTrue('Connection remains healthy after PresentQueryCapabilities',
      Conn.Connected and (Caps <= $FFFFFFFF));

    // Create an off-screen override-redirect window, select Present CompleteNotify,
    // send NotifyMSC, and verify X GenericEvent(35) completes over the wire.
    Vals[0] := 1; // override_redirect = True
    Win := X11CreateWindowFull(Conn, 0, Root, -100, -100, 16, 16, 0,
      X11_WINDOW_CLASS_INPUT_OUTPUT, 0, X11_CW_OVERRIDE_REDIRECT, Vals);
    EvId := X11PresentSelectInput(Conn, Pres, Win, X11_PRESENT_MASK_COMPLETE_NOTIFY);
    AssertTrue('Present EventId non-zero', EvId <> 0);
    X11MapWindow(Conn, Win);
    X11PresentNotifyMSC(Conn, Pres, Win, 555, 0, 0, 0);
    Conn.Flush();

    GotComplete := False;
    for I := 0 to 19 do
    begin
      if not Conn.PollRawEvent(RawEv) then
      begin
        if Conn.WaitRawEvent(RawEv, 50) then
        begin
          if X11DecodePresentEvent(Pres, RawEv, PEv) and
             (PEv.Kind = pekCompleteNotify) and (PEv.Serial = 555) then
          begin
            GotComplete := True;
            Break;
          end;
        end;
      end;
      while Conn.PollRawEvent(RawEv) do
      begin
        if X11DecodePresentEvent(Pres, RawEv, PEv) then
        begin
          if (PEv.Kind = pekCompleteNotify) and (PEv.Serial = 555) then
          begin
            GotComplete := True;
            Break;
          end;
        end;
      end;
      if GotComplete then Break;
    end;

    X11DestroyWindow(Conn, Win);
    Conn.Flush();
    AssertTrue('Received live Present CompleteNotify for NotifyMSC', GotComplete);
  finally
    if Conn <> nil then
    begin
      Conn.Disconnect();
      Conn := nil;
    end;
  end;
end;

initialization
  RegisterTest(TX11DRI3PresentTest);

end.
