unit Floria.X11.Auth;

// Floria.X11.Auth
// ===============
// Pure Pascal $DISPLAY parsing and ~/.Xauthority MIT-MAGIC-COOKIE-1 reader.
// Zero dependency on libxcb or libX11.

interface

uses
  SysUtils, Streams, IO.Files, Floria.DynLib;

type
  TBytes = array of Byte;

  TX11DisplaySpec = record
    RawDisplay  : string;
    Host        : string;
    Protocol    : string;
    IsUnix      : Boolean;
    DisplayNum  : Int32;
    ScreenNum   : Int32;
  end;

  TX11AuthCookie = record
    Found : Boolean;
    Name  : string;
    Data  : TBytes;
  end;

function ParseX11Display(const ADisplay: string; out ASpec: TX11DisplaySpec): Boolean;
function ParseX11AuthBytes(const ARaw: TBytes; const ASpec: TX11DisplaySpec; const ALocalHost: string): TX11AuthCookie;
function ReadX11AuthCookie(const ASpec: TX11DisplaySpec): TX11AuthCookie;
function GetX11LocalHostname(): string;

implementation

const
  XAUTH_FAMILY_INTERNET  = 0;
  XAUTH_FAMILY_LOCAL     = 256;
  XAUTH_FAMILY_WILD      = 65535;
  XAUTH_FAMILY_INTERNET6 = 6;

function libc_gethostname(AName: PChar; ALen: csize_t): cint; cdecl; external 'c' name 'gethostname';

function GetX11LocalHostname(): string;
var
  Buf: array[0..255] of Byte;
  I: Int32;
begin
  Result := '';
  FillByte(Buf, SizeOf(Buf), 0);
  if libc_gethostname(PChar(@Buf[0]), 255) = 0 then
  begin
    I := 0;
    while (I < 255) and (Buf[I] <> 0) do
    begin
      Result := Result + Chr(Buf[I]);
      Inc(I);
    end;
  end;
end;

function ReadAuthFileBytes(const APath: string; out ABytes: TBytes): Boolean;
var
  FS: TFileInputStream;
  Len, Got, N: Int32;
begin
  Result := False;
  SetLength(ABytes, 0);
  try
    FS := TFileInputStream.Create(APath);
  except
    Exit(False);
  end;
  try
    Len := Int32(FS.Size());
    if Len > 0 then
    begin
      SetLength(ABytes, Len);
      Got := 0;
      while Got < Len do
      begin
        N := FS.Read(@ABytes[Got], Len - Got);
        if N <= 0 then Break;
        Got := Got + N;
      end;
      if Got < Len then
        SetLength(ABytes, Got);
    end;
    Result := True;
  finally
    FS := nil;
  end;
end;

function ParseX11Display(const ADisplay: string; out ASpec: TX11DisplaySpec): Boolean;
var
  S, HostPart, NumPart, DispStr, ScrStr, ProtoPart: string;
  ColonIdx, DotIdx, SlashIdx, CloseBracketIdx: Int32;
begin
  ASpec.RawDisplay := ADisplay;
  ASpec.Host := '';
  ASpec.Protocol := '';
  ASpec.IsUnix := True;
  ASpec.DisplayNum := 0;
  ASpec.ScreenNum := 0;

  S := Trim(ADisplay);
  if S = '' then
    S := Trim(GetEnvironmentVariable('DISPLAY'));
  if S = '' then
    Exit(False);

  ASpec.RawDisplay := S;

  // Handle protocol prefix like "unix:0", "tcp/host:0", "inet6/::1:0"
  // while distinguishing socket paths like "/tmp/launch-xxxx/org.x:0"
  if (Length(S) > 0) and (S[0] <> '/') then
  begin
    SlashIdx := Pos('/', S);
    if SlashIdx > 0 then
    begin
      ProtoPart := LowerCase(Copy(S, 0, SlashIdx));
      if (ProtoPart = 'unix') or (ProtoPart = 'tcp') or (ProtoPart = 'inet') or (ProtoPart = 'inet6') then
      begin
        ASpec.Protocol := ProtoPart;
        S := Copy(S, SlashIdx + 1, Length(S) - (SlashIdx + 1));
      end;
    end;
  end;

  // Locate final ':' separating host/socket from display.screen, respecting [IPv6]:display
  CloseBracketIdx := Pos(']', S);
  ColonIdx := -1;
  for DotIdx := Length(S) - 1 downto 0 do
  begin
    if (CloseBracketIdx >= 0) and (DotIdx < CloseBracketIdx) then
      Break;
    if S[DotIdx] = ':' then
    begin
      ColonIdx := DotIdx;
      Break;
    end;
  end;

  if ColonIdx < 0 then
    Exit(False);

  HostPart := Copy(S, 0, ColonIdx);
  NumPart  := Copy(S, ColonIdx + 1, Length(S) - (ColonIdx + 1));
  if NumPart = '' then
    Exit(False);

  // Strip IPv6 square brackets if present
  if (Length(HostPart) >= 2) and (HostPart[0] = '[') and (HostPart[Length(HostPart) - 1] = ']') then
    HostPart := Copy(HostPart, 1, Length(HostPart) - 2);

  // Optional protocol prefix inside host, e.g. "unix" in "unix:0"
  if (LowerCase(HostPart) = 'unix') and (ASpec.Protocol = '') then
  begin
    HostPart := '';
    ASpec.Protocol := 'unix';
  end;

  ASpec.Host := HostPart;
  if ASpec.Protocol = 'tcp' then
    ASpec.IsUnix := False
  else if (ASpec.Protocol = 'inet') or (ASpec.Protocol = 'inet6') then
    ASpec.IsUnix := False
  else if HostPart = '' then
    ASpec.IsUnix := True
  else if (Length(HostPart) > 0) and (HostPart[0] = '/') then
    ASpec.IsUnix := True
  else
    ASpec.IsUnix := False;

  DotIdx := Pos('.', NumPart);
  if DotIdx >= 0 then
  begin
    DispStr := Copy(NumPart, 0, DotIdx);
    ScrStr  := Copy(NumPart, DotIdx + 1, Length(NumPart) - (DotIdx + 1));
    if ScrStr = '' then
      Exit(False);
    if not TryStrToInt(ScrStr, ASpec.ScreenNum) then
      Exit(False);
  end
  else
  begin
    DispStr := NumPart;
    ASpec.ScreenNum := 0;
  end;

  if not TryStrToInt(DispStr, ASpec.DisplayNum) then
    Exit(False);
  if (ASpec.DisplayNum < 0) or (ASpec.ScreenNum < 0) then
    Exit(False);

  Result := True;
end;

function ParseX11AuthBytes(const ARaw: TBytes; const ASpec: TX11DisplaySpec; const ALocalHost: string): TX11AuthCookie;
var
  TargetDisp: string;
  PosIdx, TotalLen: Int32;
  Family, RecLen: UInt16;
  AddrStr, NumStr, NameStr: string;
  DataBytes: TBytes;

  function ReadBE16(out V: UInt16): Boolean;
  begin
    if PosIdx + 2 > TotalLen then
      Exit(False);
    V := (UInt16(ARaw[PosIdx]) shl 8) or UInt16(ARaw[PosIdx + 1]);
    Inc(PosIdx, 2);
    Result := True;
  end;

  function ReadBEBytes(out OutBytes: TBytes): Boolean;
  var
    L, K: Int32;
    Len16: UInt16;
  begin
    SetLength(OutBytes, 0);
    if not ReadBE16(Len16) then Exit(False);
    L := Int32(Len16);
    if PosIdx + L > TotalLen then Exit(False);
    SetLength(OutBytes, L);
    for K := 0 to L - 1 do
      OutBytes[K] := ARaw[PosIdx + K];
    Inc(PosIdx, L);
    Result := True;
  end;

  function ReadBEString(out OutStr: string): Boolean;
  var
    B: TBytes;
    K: Int32;
  begin
    OutStr := '';
    if not ReadBEBytes(B) then Exit(False);
    for K := 0 to High(B) do
      OutStr := OutStr + Chr(B[K]);
    Result := True;
  end;

  function FamilyMatches(): Boolean;
  begin
    if Family = XAUTH_FAMILY_WILD then
      Exit(True);
    if ASpec.IsUnix then
      Exit((Family = XAUTH_FAMILY_LOCAL) and ((AddrStr = ALocalHost) or (AddrStr = 'localhost') or (AddrStr = '')));
    if (LowerCase(ASpec.Host) = 'localhost') or (ASpec.Host = '127.0.0.1') or (ASpec.Host = '::1') then
    begin
      if (Family = XAUTH_FAMILY_LOCAL) and ((AddrStr = ALocalHost) or (AddrStr = 'localhost')) then
        Exit(True);
    end;
    Result := (Family = XAUTH_FAMILY_INTERNET) or (Family = XAUTH_FAMILY_INTERNET6) or (Family = XAUTH_FAMILY_LOCAL);
  end;

begin
  Result.Found := False;
  Result.Name := '';
  SetLength(Result.Data, 0);

  TotalLen := Length(ARaw);
  if TotalLen = 0 then Exit;

  PosIdx := 0;
  TargetDisp := IntToStr(ASpec.DisplayNum);

  while PosIdx < TotalLen do
  begin
    if not ReadBE16(Family) then Break;
    if not ReadBEString(AddrStr) then Break;
    if not ReadBEString(NumStr) then Break;
    if not ReadBEString(NameStr) then Break;
    if not ReadBEBytes(DataBytes) then Break;

    RecLen := Length(DataBytes);
    if (RecLen > 0) and (NameStr = 'MIT-MAGIC-COOKIE-1') and
       ((NumStr = '') or (NumStr = TargetDisp)) and FamilyMatches() then
    begin
      Result.Found := True;
      Result.Name := NameStr;
      Result.Data := DataBytes;
      Exit;
    end;
  end;
end;

function ReadX11AuthCookie(const ASpec: TX11DisplaySpec): TX11AuthCookie;
var
  AuthPath, HomeDir: string;
  Raw: TBytes;
begin
  Result.Found := False;
  Result.Name := '';
  SetLength(Result.Data, 0);

  AuthPath := Trim(GetEnvironmentVariable('XAUTHORITY'));
  if AuthPath = '' then
  begin
    HomeDir := GetEnvironmentVariable('HOME');
    if HomeDir <> '' then
      AuthPath := IncludeTrailingPathDelimiter(HomeDir) + '.Xauthority';
  end;

  if (AuthPath = '') or (not FileExists(AuthPath)) then
    Exit;

  try
    if not ReadAuthFileBytes(AuthPath, Raw) then
      Exit;
  except
    Exit;
  end;

  Result := ParseX11AuthBytes(Raw, ASpec, GetX11LocalHostname());
end;

end.
