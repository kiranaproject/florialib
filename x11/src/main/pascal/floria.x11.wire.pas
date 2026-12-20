unit Floria.X11.Wire;

// Floria.X11.Wire
// ===============
// Pure Pascal asynchronous X11 wire transport, setup handshake, BIG-REQUESTS,
// Sequence64 tracking with automatic wraparound sync, cookie/reply multiplexer,
// event FIFO, and SCM_RIGHTS file-descriptor passing (for MIT-SHM / DRI3).
// Zero dependency on libxcb or libX11.

interface

uses
  SysUtils, Floria.DynLib, Floria.X11.Auth;

const
  X11_VISUAL_CLASS_STATIC_GRAY  = 0;
  X11_VISUAL_CLASS_GRAY_SCALE   = 1;
  X11_VISUAL_CLASS_STATIC_COLOR = 2;
  X11_VISUAL_CLASS_PSEUDO_COLOR = 3;
  X11_VISUAL_CLASS_TRUE_COLOR   = 4;
  X11_VISUAL_CLASS_DIRECT_COLOR = 5;

type
  TBytes = Floria.X11.Auth.TBytes;
  TX11Cookie = UInt64;

  TX11ReqKind = (
    xrkVoid,
    xrkCheckedVoid,
    xrkReply
  );

  TX11PixmapFormat = record
    Depth       : Byte;
    BitsPerPixel: Byte;
    ScanlinePad : Byte;
  end;

  TX11VisualInfo = record
    VisualId       : UInt32;
    VisualClass    : Byte;
    BitsPerRgbValue: Byte;
    ColormapEntries: UInt16;
    RedMask        : UInt32;
    GreenMask      : UInt32;
    BlueMask       : UInt32;
  end;

  TX11DepthInfo = record
    Depth  : Byte;
    Visuals: array of TX11VisualInfo;
  end;

  TX11ScreenInfo = record
    Root            : UInt32;
    DefaultColormap : UInt32;
    WhitePixel      : UInt32;
    BlackPixel      : UInt32;
    WidthInPixels   : UInt16;
    HeightInPixels  : UInt16;
    WidthInMillim   : UInt16;
    HeightInMillim  : UInt16;
    RootVisual      : UInt32;
    RootDepth       : Byte;
    Depths          : array of TX11DepthInfo;
  end;

  TX11SetupInfo = record
    ReleaseNumber    : UInt32;
    ResourceIdBase   : UInt32;
    ResourceIdMask   : UInt32;
    MaxRequestLen4   : UInt32;
    Vendor           : string;
    MinKeyCode       : Byte;
    MaxKeyCode       : Byte;
    Formats          : array of TX11PixmapFormat;
    Screens          : array of TX11ScreenInfo;
  end;

  TX11ExtensionInfo = record
    Present    : Boolean;
    MajorOpcode: Byte;
    FirstEvent : Byte;
    FirstError : Byte;
  end;
  TX11ExtensionArray = array of TX11ExtensionInfo;
  TX11FdArray        = array of cint;

  TX11RawError = record
    Sequence   : UInt64;
    ErrorCode  : Byte;
    MajorOpcode: Byte;
    MinorOpcode: UInt16;
    ResourceId : UInt32;
  end;

  TX11PendingSlot = record
    Active          : Boolean;
    Sequence        : UInt64;
    ExpectReply     : Boolean;
    InternalDiscard : Boolean;
    Done            : Boolean;
    IsError         : Boolean;
    Reply           : TBytes;
    ErrorPkt        : TBytes;
  end;

  TX11PacketWriter = record
    Buf: TBytes;
    Len: Int32;
    procedure Reset(ACapacity: Int32 = 128);
    procedure EnsureCap(AExtra: Int32);
    procedure WriteU8(V: Byte);
    procedure WriteU16(V: UInt16);
    procedure WriteI16(V: Int16);
    procedure WriteU32(V: UInt32);
    procedure WriteI32(V: Int32);
    procedure WriteBytes(const AData: Pointer; ALen: Int32);
    procedure WriteStr(const S: string);
    procedure Pad4();
    function ToBytes(): TBytes;
  end;

  TX11Connection = class
  private
    FFd                 : cint;
    FConnected          : Boolean;
    FLastError          : string;
    FSpec               : TX11DisplaySpec;
    FSetup              : TX11SetupInfo;
    FDefaultScreenIdx   : Int32;
    FNextId             : UInt32;
    FNextSeq            : UInt64;
    FLastSyncSeq        : UInt64;
    FCompletedSeq       : UInt64;
    FBigRequestsEnabled : Boolean;
    FMaxRequestLen4     : UInt32;

    FWriteBuf           : TBytes;
    FWriteLen           : Int32;
    FReadBuf            : TBytes;
    FReadPos            : Int32;
    FReadLen            : Int32;

    FPending            : array of TX11PendingSlot;
    FEventQueue         : array of TBytes;
    FEventHead          : Int32;
    FEventCount         : Int32;
    FAsyncErrors        : array of TX11RawError;
    FReceivedFds        : array of cint;

    procedure PushReceivedFd(AFd: cint);
    function TakeReceivedFds(ACount: Int32; out AFds: TX11FdArray): Boolean;

    function ConfigureNonBlocking(ASockFd: cint): Boolean;
    function ConnectUnixSocket(AAbstract: Boolean): cint;
    function ConnectTcpSocket(): cint;
    function PerformHandshake(): Boolean;
    function WriteBlocking(const AData: Pointer; ALen: Int32; ADrainEvents: Boolean): Boolean;
    function ReadBlocking(ADst: Pointer; ALen: Int32): Boolean;
    function WidenSeq(AWireSeq16: UInt16): UInt64;
    function AllocSlot(ASeq: UInt64; AExpectReply, AInternalDiscard: Boolean): Int32;
    function FindSlot(ASeq: UInt64): Int32;
    procedure PushEventPacket(const APkt: TBytes);
    procedure PushAsyncError(ASeq: UInt64; const AHdr: TBytes);
    function DrainSocketOnce(): Boolean;
    function DispatchBufferedPackets(): Boolean;
    procedure EmitAutoSyncIfNeeded();
    procedure EnableBigRequests();
    function GetDefaultScreen(): TX11ScreenInfo;
    function GetRootWindow(): UInt32;
  public
    constructor Create();
    destructor Destroy(); override;

    function Connect(const ADisplay: string = ''): Boolean;
    procedure Disconnect();

    function GenerateId(): UInt32;
    function Flush(): Boolean;
    function FlushNonBlocking(out APendingWrite: Boolean): Boolean;

    function SendRequest(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
      APayloadLen: Int32; AKind: TX11ReqKind; out ACookie: TX11Cookie): Boolean;
    function SendVoid(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
      APayloadLen: Int32): Boolean;
    function SendRequestWithFd(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
      APayloadLen: Int32; AFd: cint; out ACookie: TX11Cookie): Boolean;
    function SendRequestWithFds(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
      APayloadLen: Int32; const AFds: array of cint; AKind: TX11ReqKind;
      out ACookie: TX11Cookie): Boolean;

    function AwaitReply(ACookie: TX11Cookie; out AReply: TBytes; out AErr: TX11RawError): Boolean;
    function AwaitReplyWithFds(ACookie: TX11Cookie; out AReply: TBytes;
      out AFds: TX11FdArray; out AErr: TX11RawError): Boolean;
    function CheckRequest(ACookie: TX11Cookie; out AErr: TX11RawError): Boolean;
    procedure DiscardSlot(ACookie: TX11Cookie);

    function PollRawEvent(out AEventPkt: TBytes): Boolean;
    function WaitRawEvent(out AEventPkt: TBytes; ATimeoutMs: Int32 = -1): Boolean;
    function PumpEvents(): Int32;
    function PopAsyncError(out AErr: TX11RawError): Boolean;

    function QueryExtensionAsync(const AName: string): TX11Cookie;
    function QueryExtensionAwait(ACookie: TX11Cookie): TX11ExtensionInfo;
    function QueryExtensionSync(const AName: string): TX11ExtensionInfo;
    function QueryExtensionsBatch(const ANames: array of string): TX11ExtensionArray;

    function ScreenHasDepth(AScreenIdx: Int32; ADepth: Byte): Boolean;
    function FindVisualId(AScreenIdx: Int32; ADepth: Byte; AVisualClass: Byte = X11_VISUAL_CLASS_TRUE_COLOR): UInt32;

    property Connected: Boolean read FConnected;
    property Fd: cint read FFd;
    property LastError: string read FLastError;
    property DisplaySpec: TX11DisplaySpec read FSpec;
    property Setup: TX11SetupInfo read FSetup;
    property DefaultScreenIndex: Int32 read FDefaultScreenIdx;
    property DefaultScreen: TX11ScreenInfo read GetDefaultScreen;
    property RootWindow: UInt32 read GetRootWindow;
    property NextSequence: UInt64 read FNextSeq;
    property CompletedSequence: UInt64 read FCompletedSeq;
    property BigRequestsEnabled: Boolean read FBigRequestsEnabled;
    property MaxRequestLen4: UInt32 read FMaxRequestLen4;
    property PendingWriteBytes: Int32 read FWriteLen;
  end;

function WidenSequence16(AWireSeq16: UInt16; ACompletedSeq, ANextSeq: UInt64): UInt64;
function ReadU16LE(const B: TBytes; AOffset: Int32): UInt16; inline;
function ReadI16LE(const B: TBytes; AOffset: Int32): Int16; inline;
function ReadU32LE(const B: TBytes; AOffset: Int32): UInt32; inline;
function ReadI32LE(const B: TBytes; AOffset: Int32): Int32; inline;
function ReadStrBytes(const B: TBytes; AOffset, ALen: Int32): string;

function X11CreateShmFd(ASize: Int64; out AFd: cint; out AMapPtr: Pointer): Boolean;
procedure X11DestroyShmFd(AFd: cint; AMapPtr: Pointer; ASize: Int64);
procedure X11CloseFd(AFd: cint);

implementation

const
  LIBC_AF_UNSPEC    = 0;
  LIBC_AF_UNIX      = 1;
  LIBC_SOCK_STREAM  = 1;
  LIBC_F_SETFD      = 2;
  LIBC_FD_CLOEXEC   = 1;
  LIBC_F_GETFL      = 3;
  LIBC_F_SETFL      = 4;
  LIBC_O_NONBLOCK   = 2048;
  LIBC_POLLIN       = 1;
  LIBC_POLLOUT      = 4;
  LIBC_EINTR        = 4;
  LIBC_EAGAIN       = 11;
  LIBC_EINPROGRESS  = 115;
  LIBC_SOL_SOCKET      = 1;
  LIBC_SCM_RIGHTS      = 1;
  LIBC_MSG_CMSG_CLOEXEC= $40000000;
  LIBC_MFD_CLOEXEC     = 1;
  LIBC_PROT_READ    = 1;
  LIBC_PROT_WRITE   = 2;
  LIBC_MAP_SHARED   = 1;

  X11_OP_GET_INPUT_FOCUS = 43;
  X11_OP_QUERY_EXTENSION = 98;

type
  TPollFD = record
    fd      : cint;
    events  : cshort;
    revents : cshort;
  end;

  TSockAddrUn = packed record
    sun_family: UInt16;
    sun_path  : array[0..107] of Byte;
  end;

  TIOVec = record
    iov_base: Pointer;
    iov_len : csize_t;
  end;

  TMsgHdr = record
    msg_name      : Pointer;
    msg_namelen   : cuint32;
    pad0          : cuint32;
    msg_iov       : Pointer;
    msg_iovlen    : csize_t;
    msg_control   : Pointer;
    msg_controllen: csize_t;
    msg_flags     : cint;
    pad1          : cuint32;
  end;

  TCmsgFdBuf = packed record
    cmsg_len  : csize_t;
    cmsg_level: cint;
    cmsg_type : cint;
    fd        : cint;
    pad       : cuint32;
  end;

  PAddrInfo = ^TAddrInfo;
  TAddrInfo = record
    ai_flags    : cint;
    ai_family   : cint;
    ai_socktype : cint;
    ai_protocol : cint;
    ai_addrlen  : cuint32;
    pad0        : cuint32;
    ai_addr     : Pointer;
    ai_canonname: PChar;
    ai_next     : PAddrInfo;
  end;

function libc_socket(ADomain, AType, AProto: cint): cint; cdecl; external 'c' name 'socket';
function libc_connect(AFd: cint; AAddr: Pointer; AAddrLen: cuint32): cint; cdecl; external 'c' name 'connect';
function libc_close(AFd: cint): cint; cdecl; external 'c' name 'close';
function libc_fcntl(AFd, ACmd, AArg: cint): cint; cdecl; external 'c' name 'fcntl';
function libc_poll(AFds: Pointer; ANFds: csize_t; ATimeout: cint): cint; cdecl; external 'c' name 'poll';
function libc_read(AFd: cint; ABuf: Pointer; ACount: csize_t): cssize_t; cdecl; external 'c' name 'read';
function libc_write(AFd: cint; ABuf: Pointer; ACount: csize_t): cssize_t; cdecl; external 'c' name 'write';
function libc_sendmsg(AFd: cint; AMsg: Pointer; AFlags: cint): cssize_t; cdecl; external 'c' name 'sendmsg';
function libc_recvmsg(AFd: cint; AMsg: Pointer; AFlags: cint): cssize_t; cdecl; external 'c' name 'recvmsg';
function libc_errno_location(): Pcint; cdecl; external 'c' name '__errno_location';
function libc_memfd_create(AName: PChar; AFlags: cuint): cint; cdecl; external 'c' name 'memfd_create';
function libc_ftruncate(AFd: cint; ALen: cint64): cint; cdecl; external 'c' name 'ftruncate';
function libc_mmap(AAddr: Pointer; ALen: csize_t; AProt, AFlags, AFd: cint; AOff: cint64): Pointer; cdecl; external 'c' name 'mmap';
function libc_munmap(AAddr: Pointer; ALen: csize_t): cint; cdecl; external 'c' name 'munmap';
function libc_getaddrinfo(ANode, AService: PChar; const AHints: PAddrInfo; out ARes: PAddrInfo): cint; cdecl; external 'c' name 'getaddrinfo';
procedure libc_freeaddrinfo(ARes: PAddrInfo); cdecl; external 'c' name 'freeaddrinfo';

function LastErrno(): cint; inline;
begin
  Result := libc_errno_location()^;
end;

function WidenSequence16(AWireSeq16: UInt16; ACompletedSeq, ANextSeq: UInt64): UInt64;
var
  BaseHi, Cand: UInt64;
begin
  BaseHi := ACompletedSeq and (not UInt64($FFFF));
  Cand := BaseHi or UInt64(AWireSeq16);
  if (Cand + UInt64($8000)) < ACompletedSeq then
    Cand := Cand + UInt64($10000)
  else if (Cand > ANextSeq) and (Cand >= UInt64($10000)) then
    Cand := Cand - UInt64($10000);
  Result := Cand;
end;

function ReadU16LE(const B: TBytes; AOffset: Int32): UInt16;
begin
  Result := UInt16(B[AOffset]) or (UInt16(B[AOffset + 1]) shl 8);
end;

function ReadI16LE(const B: TBytes; AOffset: Int32): Int16;
begin
  Result := Int16(ReadU16LE(B, AOffset));
end;

function ReadU32LE(const B: TBytes; AOffset: Int32): UInt32;
begin
  Result := UInt32(B[AOffset]) or
            (UInt32(B[AOffset + 1]) shl 8) or
            (UInt32(B[AOffset + 2]) shl 16) or
            (UInt32(B[AOffset + 3]) shl 24);
end;

function ReadI32LE(const B: TBytes; AOffset: Int32): Int32;
begin
  Result := Int32(ReadU32LE(B, AOffset));
end;

function ReadStrBytes(const B: TBytes; AOffset, ALen: Int32): string;
var
  I: Int32;
begin
  Result := '';
  if (ALen <= 0) or (AOffset < 0) or (AOffset + ALen > Length(B)) then Exit;
  SetLength(Result, ALen);
  Move(B[AOffset], PByte(PChar(Result))^, ALen);
  for I := 0 to ALen - 1 do
    if Byte(Result[I]) = 0 then
    begin
      SetLength(Result, I);
      Break;
    end;
end;

function X11CreateShmFd(ASize: Int64; out AFd: cint; out AMapPtr: Pointer): Boolean;
var
  P: Pointer;
begin
  AFd := -1;
  AMapPtr := nil;
  if ASize <= 0 then Exit(False);

  AFd := libc_memfd_create(PChar('floria-x11-shm'), LIBC_MFD_CLOEXEC);
  if AFd < 0 then Exit(False);

  if libc_ftruncate(AFd, ASize) <> 0 then
  begin
    libc_close(AFd);
    AFd := -1;
    Exit(False);
  end;

  P := libc_mmap(nil, csize_t(ASize), LIBC_PROT_READ or LIBC_PROT_WRITE, LIBC_MAP_SHARED, AFd, 0);
  if Int64(P) = -1 then
  begin
    libc_close(AFd);
    AFd := -1;
    Exit(False);
  end;

  AMapPtr := P;
  Result := True;
end;

procedure X11DestroyShmFd(AFd: cint; AMapPtr: Pointer; ASize: Int64);
begin
  if (AMapPtr <> nil) and (ASize > 0) then
    libc_munmap(AMapPtr, csize_t(ASize));
  if AFd >= 0 then
    libc_close(AFd);
end;

{ TX11PacketWriter }

procedure TX11PacketWriter.Reset(ACapacity: Int32);
begin
  if ACapacity < 64 then ACapacity := 64;
  if Length(Buf) < ACapacity then
    SetLength(Buf, ACapacity);
  Len := 0;
end;

procedure TX11PacketWriter.EnsureCap(AExtra: Int32);
var
  Need, NewCap: Int32;
begin
  Need := Len + AExtra;
  if Need <= Length(Buf) then Exit;
  NewCap := Length(Buf) * 2;
  if NewCap < Need then NewCap := Need;
  SetLength(Buf, NewCap);
end;

procedure TX11PacketWriter.WriteU8(V: Byte);
begin
  EnsureCap(1);
  Buf[Len] := V;
  Inc(Len);
end;

procedure TX11PacketWriter.WriteU16(V: UInt16);
begin
  EnsureCap(2);
  Buf[Len]     := Byte(V and $FF);
  Buf[Len + 1] := Byte((V shr 8) and $FF);
  Inc(Len, 2);
end;

procedure TX11PacketWriter.WriteI16(V: Int16);
begin
  WriteU16(UInt16(V));
end;

procedure TX11PacketWriter.WriteU32(V: UInt32);
begin
  EnsureCap(4);
  Buf[Len]     := Byte(V and $FF);
  Buf[Len + 1] := Byte((V shr 8) and $FF);
  Buf[Len + 2] := Byte((V shr 16) and $FF);
  Buf[Len + 3] := Byte((V shr 24) and $FF);
  Inc(Len, 4);
end;

procedure TX11PacketWriter.WriteI32(V: Int32);
begin
  WriteU32(UInt32(V));
end;

procedure TX11PacketWriter.WriteBytes(const AData: Pointer; ALen: Int32);
begin
  if (ALen <= 0) or (AData = nil) then Exit;
  EnsureCap(ALen);
  Move(PByte(AData)^, Buf[Len], ALen);
  Inc(Len, ALen);
end;

procedure TX11PacketWriter.WriteStr(const S: string);
begin
  if Length(S) > 0 then
    WriteBytes(PByte(PChar(S)), Length(S));
end;

procedure TX11PacketWriter.Pad4();
var
  Rem: Int32;
begin
  Rem := (4 - (Len and 3)) and 3;
  while Rem > 0 do
  begin
    WriteU8(0);
    Dec(Rem);
  end;
end;

function TX11PacketWriter.ToBytes(): TBytes;
begin
  SetLength(Result, Len);
  if Len > 0 then
    Move(Buf[0], Result[0], Len);
end;

{ TX11Connection }

constructor TX11Connection.Create();
begin
  inherited Create();
  FFd := -1;
  FConnected := False;
  FLastError := '';
  FDefaultScreenIdx := 0;
  FNextId := 0;
  FNextSeq := 1;
  FLastSyncSeq := 0;
  FCompletedSeq := 0;
  FBigRequestsEnabled := False;
  FMaxRequestLen4 := 65535;
  SetLength(FWriteBuf, 65536);
  FWriteLen := 0;
  SetLength(FReadBuf, 65536);
  FReadPos := 0;
  FReadLen := 0;
  SetLength(FPending, 0);
  SetLength(FEventQueue, 0);
  FEventHead := 0;
  FEventCount := 0;
  SetLength(FAsyncErrors, 0);
end;

destructor TX11Connection.Destroy();
begin
  Disconnect();
  SetLength(FWriteBuf, 0);
  SetLength(FReadBuf, 0);
  SetLength(FPending, 0);
  SetLength(FEventQueue, 0);
  SetLength(FAsyncErrors, 0);
  inherited Destroy();
end;

function TX11Connection.ConfigureNonBlocking(ASockFd: cint): Boolean;
var
  Flags: cint;
begin
  libc_fcntl(ASockFd, LIBC_F_SETFD, LIBC_FD_CLOEXEC);
  Flags := libc_fcntl(ASockFd, LIBC_F_GETFL, 0);
  if Flags >= 0 then
    libc_fcntl(ASockFd, LIBC_F_SETFL, Flags or LIBC_O_NONBLOCK);
  Result := True;
end;

function TX11Connection.ConnectUnixSocket(AAbstract: Boolean): cint;
var
  SockFd: cint;
  Addr: TSockAddrUn;
  PathStr: string;
  PathLen, AddrLen, I: Int32;
begin
  Result := -1;
  if (FSpec.Host <> '') and (FSpec.Host[0] = '/') then
  begin
    if AAbstract then Exit;
    PathStr := FSpec.Host;
  end
  else
    PathStr := '/tmp/.X11-unix/X' + IntToStr(FSpec.DisplayNum);

  PathLen := Length(PathStr);
  if PathLen + 2 > SizeOf(Addr.sun_path) then Exit;

  SockFd := libc_socket(LIBC_AF_UNIX, LIBC_SOCK_STREAM, 0);
  if SockFd < 0 then Exit;

  FillByte(Addr, SizeOf(Addr), 0);
  Addr.sun_family := LIBC_AF_UNIX;

  if AAbstract then
  begin
    Addr.sun_path[0] := 0;
    for I := 0 to PathLen - 1 do
      Addr.sun_path[I + 1] := Byte(PathStr[I]);
    AddrLen := 2 + 1 + PathLen;
  end
  else
  begin
    for I := 0 to PathLen - 1 do
      Addr.sun_path[I] := Byte(PathStr[I]);
    Addr.sun_path[PathLen] := 0;
    AddrLen := 2 + PathLen + 1;
  end;

  if libc_connect(SockFd, @Addr, cuint32(AddrLen)) <> 0 then
  begin
    libc_close(SockFd);
    Exit(-1);
  end;

  ConfigureNonBlocking(SockFd);
  Result := SockFd;
end;

function TX11Connection.ConnectTcpSocket(): cint;
var
  Hints: TAddrInfo;
  Res, Cur: PAddrInfo;
  PortStr, HostStr: string;
  SockFd, Rc: cint;
begin
  Result := -1;
  HostStr := FSpec.Host;
  if HostStr = '' then HostStr := '127.0.0.1';
  PortStr := IntToStr(6000 + FSpec.DisplayNum);

  FillByte(Hints, SizeOf(Hints), 0);
  Hints.ai_family := LIBC_AF_UNSPEC;
  Hints.ai_socktype := LIBC_SOCK_STREAM;

  Res := nil;
  Rc := libc_getaddrinfo(PChar(HostStr), PChar(PortStr), @Hints, Res);
  if (Rc <> 0) or (Res = nil) then
    Exit;

  try
    Cur := Res;
    while Cur <> nil do
    begin
      SockFd := libc_socket(Cur^.ai_family, Cur^.ai_socktype, Cur^.ai_protocol);
      if SockFd >= 0 then
      begin
        if libc_connect(SockFd, Cur^.ai_addr, Cur^.ai_addrlen) = 0 then
        begin
          ConfigureNonBlocking(SockFd);
          Exit(SockFd);
        end;
        libc_close(SockFd);
      end;
      Cur := Cur^.ai_next;
    end;
  finally
    libc_freeaddrinfo(Res);
  end;
end;

function TX11Connection.WriteBlocking(const AData: Pointer; ALen: Int32; ADrainEvents: Boolean): Boolean;
var
  Sent, N: Int32;
  Pfd: TPollFD;
  Err: cint;
begin
  Sent := 0;
  while Sent < ALen do
  begin
    N := Int32(libc_write(FFd, PByte(AData) + Sent, csize_t(ALen - Sent)));
    if N > 0 then
    begin
      Inc(Sent, N);
      Continue;
    end;
    if N = 0 then
    begin
      FConnected := False;
      Exit(False);
    end;
    Err := LastErrno();
    if Err = LIBC_EINTR then Continue;
    if Err = LIBC_EAGAIN then
    begin
      Pfd.fd := FFd;
      if ADrainEvents then
        Pfd.events := LIBC_POLLOUT or LIBC_POLLIN
      else
        Pfd.events := LIBC_POLLOUT;
      Pfd.revents := 0;
      if libc_poll(@Pfd, 1, 5000) <= 0 then Exit(False);
      if ADrainEvents and ((Pfd.revents and LIBC_POLLIN) <> 0) then
      begin
        DrainSocketOnce();
        DispatchBufferedPackets();
      end;
      Continue;
    end;
    FConnected := False;
    Exit(False);
  end;
  Result := True;
end;

function TX11Connection.ReadBlocking(ADst: Pointer; ALen: Int32): Boolean;
var
  Got, N: Int32;
  Pfd: TPollFD;
  Err: cint;
begin
  Got := 0;
  while Got < ALen do
  begin
    N := Int32(libc_read(FFd, PByte(ADst) + Got, csize_t(ALen - Got)));
    if N > 0 then
    begin
      Inc(Got, N);
      Continue;
    end;
    if N = 0 then Exit(False);
    Err := LastErrno();
    if Err = LIBC_EINTR then Continue;
    if Err = LIBC_EAGAIN then
    begin
      Pfd.fd := FFd;
      Pfd.events := LIBC_POLLIN;
      Pfd.revents := 0;
      if libc_poll(@Pfd, 1, 5000) <= 0 then Exit(False);
      Continue;
    end;
    Exit(False);
  end;
  Result := True;
end;

function TX11Connection.PerformHandshake(): Boolean;
var
  Auth: TX11AuthCookie;
  Req: TX11PacketWriter;
  Hdr, Payload: TBytes;
  ExtraBytes, Off, VendorLen, FormatCnt, ScreenCnt, DepthCnt, VisCnt, I, D, V: Int32;
  Status: Byte;
  Scr: TX11ScreenInfo;
  DepthRec: TX11DepthInfo;
  VisRec: TX11VisualInfo;
begin
  Result := False;
  Auth := ReadX11AuthCookie(FSpec);

  Req.Reset(64);
  Req.WriteU8($6C); // 'l' little-endian
  Req.WriteU8(0);
  Req.WriteU16(11);
  Req.WriteU16(0);
  if Auth.Found then
  begin
    Req.WriteU16(UInt16(Length(Auth.Name)));
    Req.WriteU16(UInt16(Length(Auth.Data)));
  end
  else
  begin
    Req.WriteU16(0);
    Req.WriteU16(0);
  end;
  Req.WriteU16(0);

  if Auth.Found then
  begin
    Req.WriteStr(Auth.Name);
    Req.Pad4();
    if Length(Auth.Data) > 0 then
      Req.WriteBytes(@Auth.Data[0], Length(Auth.Data));
    Req.Pad4();
  end;

  if not WriteBlocking(@Req.Buf[0], Req.Len, False) then
  begin
    FLastError := 'Failed to write X11 setup request';
    Exit;
  end;

  SetLength(Hdr, 8);
  if not ReadBlocking(@Hdr[0], 8) then
  begin
    FLastError := 'Failed to read X11 setup reply header';
    Exit;
  end;

  Status := Hdr[0];
  ExtraBytes := Int32(ReadU16LE(Hdr, 6)) * 4;
  SetLength(Payload, ExtraBytes);
  if (ExtraBytes > 0) and (not ReadBlocking(@Payload[0], ExtraBytes)) then
  begin
    FLastError := 'Failed to read X11 setup payload';
    Exit;
  end;

  if Status <> 1 then
  begin
    if ExtraBytes > 0 then
      FLastError := 'X11 connection refused: ' + ReadStrBytes(Payload, 0, Hdr[1])
    else
      FLastError := 'X11 connection refused (status ' + IntToStr(Status) + ')';
    Exit;
  end;

  if Length(Payload) < 32 then
  begin
    FLastError := 'Malformed X11 setup payload';
    Exit;
  end;

  FSetup.ReleaseNumber  := ReadU32LE(Payload, 0);
  FSetup.ResourceIdBase := ReadU32LE(Payload, 4);
  FSetup.ResourceIdMask := ReadU32LE(Payload, 8);
  VendorLen             := Int32(ReadU16LE(Payload, 16));
  FSetup.MaxRequestLen4 := UInt32(ReadU16LE(Payload, 18));
  ScreenCnt             := Int32(Payload[20]);
  FormatCnt             := Int32(Payload[21]);
  FSetup.MinKeyCode     := Payload[26];
  FSetup.MaxKeyCode     := Payload[27];

  FMaxRequestLen4 := FSetup.MaxRequestLen4;
  FSetup.Vendor := ReadStrBytes(Payload, 32, VendorLen);

  Off := 32 + ((VendorLen + 3) and (not 3));

  SetLength(FSetup.Formats, FormatCnt);
  for I := 0 to FormatCnt - 1 do
  begin
    if Off + 8 > Length(Payload) then Break;
    FSetup.Formats[I].Depth        := Payload[Off + 0];
    FSetup.Formats[I].BitsPerPixel := Payload[Off + 1];
    FSetup.Formats[I].ScanlinePad  := Payload[Off + 2];
    Inc(Off, 8);
  end;

  SetLength(FSetup.Screens, ScreenCnt);
  for I := 0 to ScreenCnt - 1 do
  begin
    if Off + 40 > Length(Payload) then Break;
    Scr.Root            := ReadU32LE(Payload, Off + 0);
    Scr.DefaultColormap := ReadU32LE(Payload, Off + 4);
    Scr.WhitePixel      := ReadU32LE(Payload, Off + 8);
    Scr.BlackPixel      := ReadU32LE(Payload, Off + 12);
    Scr.WidthInPixels   := ReadU16LE(Payload, Off + 20);
    Scr.HeightInPixels  := ReadU16LE(Payload, Off + 22);
    Scr.WidthInMillim   := ReadU16LE(Payload, Off + 24);
    Scr.HeightInMillim  := ReadU16LE(Payload, Off + 26);
    Scr.RootVisual      := ReadU32LE(Payload, Off + 32);
    Scr.RootDepth       := Payload[Off + 38];
    DepthCnt            := Int32(Payload[Off + 39]);

    Off := Off + 40;
    SetLength(Scr.Depths, DepthCnt);
    for D := 0 to DepthCnt - 1 do
    begin
      if Off + 8 > Length(Payload) then Break;
      DepthRec.Depth := Payload[Off + 0];
      VisCnt := Int32(ReadU16LE(Payload, Off + 2));
      Off := Off + 8;

      SetLength(DepthRec.Visuals, VisCnt);
      for V := 0 to VisCnt - 1 do
      begin
        if Off + 24 > Length(Payload) then Break;
        VisRec.VisualId        := ReadU32LE(Payload, Off + 0);
        VisRec.VisualClass     := Payload[Off + 4];
        VisRec.BitsPerRgbValue := Payload[Off + 5];
        VisRec.ColormapEntries := ReadU16LE(Payload, Off + 6);
        VisRec.RedMask         := ReadU32LE(Payload, Off + 8);
        VisRec.GreenMask       := ReadU32LE(Payload, Off + 12);
        VisRec.BlueMask        := ReadU32LE(Payload, Off + 16);
        DepthRec.Visuals[V]    := VisRec;
        Off := Off + 24;
      end;
      Scr.Depths[D] := DepthRec;
    end;
    FSetup.Screens[I] := Scr;
  end;

  if Length(FSetup.Screens) = 0 then
  begin
    FLastError := 'X11 setup returned zero screens';
    Exit;
  end;

  if (FSpec.ScreenNum >= 0) and (FSpec.ScreenNum < Length(FSetup.Screens)) then
    FDefaultScreenIdx := FSpec.ScreenNum
  else
    FDefaultScreenIdx := 0;

  Result := True;
end;

function TX11Connection.Connect(const ADisplay: string): Boolean;
begin
  Disconnect();

  if not ParseX11Display(ADisplay, FSpec) then
  begin
    FLastError := 'Invalid or empty DISPLAY specification';
    Exit(False);
  end;

  if FSpec.IsUnix then
  begin
    // Prefer abstract namespace on Linux, fall back to /tmp/.X11-unix/XN or explicit path
    FFd := ConnectUnixSocket(True);
    if FFd < 0 then
      FFd := ConnectUnixSocket(False);
  end
  else
    FFd := ConnectTcpSocket();

  if FFd < 0 then
  begin
    FLastError := 'Cannot connect to X11 display ' + FSpec.RawDisplay;
    Exit(False);
  end;

  if not PerformHandshake() then
  begin
    Disconnect();
    Exit(False);
  end;

  FConnected := True;
  FNextId := 1;
  FNextSeq := 1;
  FLastSyncSeq := 0;
  FCompletedSeq := 0;
  EnableBigRequests();
  Result := True;
end;

procedure TX11Connection.Disconnect();
var
  I: Int32;
begin
  if FFd >= 0 then
  begin
    libc_close(FFd);
    FFd := -1;
  end;
  for I := 0 to High(FReceivedFds) do
    if FReceivedFds[I] >= 0 then
      libc_close(FReceivedFds[I]);
  SetLength(FReceivedFds, 0);
  FConnected := False;
  FWriteLen := 0;
  FReadPos := 0;
  FReadLen := 0;
  FEventHead := 0;
  FEventCount := 0;
  SetLength(FPending, 0);
  SetLength(FEventQueue, 0);
  SetLength(FAsyncErrors, 0);
end;

function TX11Connection.GenerateId(): UInt32;
begin
  Result := FSetup.ResourceIdBase or (FNextId and FSetup.ResourceIdMask);
  Inc(FNextId);
end;

function TX11Connection.GetDefaultScreen(): TX11ScreenInfo;
begin
  if (FDefaultScreenIdx >= 0) and (FDefaultScreenIdx < Length(FSetup.Screens)) then
    Result := FSetup.Screens[FDefaultScreenIdx]
  else if Length(FSetup.Screens) > 0 then
    Result := FSetup.Screens[0]
  else
  begin
    Result.Root := 0;
    Result.DefaultColormap := 0;
    Result.WhitePixel := 0;
    Result.BlackPixel := 0;
    Result.WidthInPixels := 0;
    Result.HeightInPixels := 0;
    Result.WidthInMillim := 0;
    Result.HeightInMillim := 0;
    Result.RootVisual := 0;
    Result.RootDepth := 0;
    SetLength(Result.Depths, 0);
  end;
end;

function TX11Connection.GetRootWindow(): UInt32;
begin
  if (FDefaultScreenIdx >= 0) and (FDefaultScreenIdx < Length(FSetup.Screens)) then
    Result := FSetup.Screens[FDefaultScreenIdx].Root
  else if Length(FSetup.Screens) > 0 then
    Result := FSetup.Screens[0].Root
  else
    Result := 0;
end;

function TX11Connection.ScreenHasDepth(AScreenIdx: Int32; ADepth: Byte): Boolean;
var
  I: Int32;
begin
  Result := False;
  if (AScreenIdx < 0) or (AScreenIdx >= Length(FSetup.Screens)) then Exit;
  for I := 0 to High(FSetup.Screens[AScreenIdx].Depths) do
    if FSetup.Screens[AScreenIdx].Depths[I].Depth = ADepth then
      Exit(True);
end;

function TX11Connection.FindVisualId(AScreenIdx: Int32; ADepth: Byte; AVisualClass: Byte): UInt32;
var
  D, V: Int32;
begin
  Result := 0;
  if (AScreenIdx < 0) or (AScreenIdx >= Length(FSetup.Screens)) then Exit;
  for D := 0 to High(FSetup.Screens[AScreenIdx].Depths) do
  begin
    if FSetup.Screens[AScreenIdx].Depths[D].Depth = ADepth then
    begin
      for V := 0 to High(FSetup.Screens[AScreenIdx].Depths[D].Visuals) do
      begin
        if FSetup.Screens[AScreenIdx].Depths[D].Visuals[V].VisualClass = AVisualClass then
          Exit(FSetup.Screens[AScreenIdx].Depths[D].Visuals[V].VisualId);
      end;
      if Length(FSetup.Screens[AScreenIdx].Depths[D].Visuals) > 0 then
        Exit(FSetup.Screens[AScreenIdx].Depths[D].Visuals[0].VisualId);
    end;
  end;
end;

function TX11Connection.WidenSeq(AWireSeq16: UInt16): UInt64;
begin
  Result := WidenSequence16(AWireSeq16, FCompletedSeq, FNextSeq);
end;

function TX11Connection.AllocSlot(ASeq: UInt64; AExpectReply, AInternalDiscard: Boolean): Int32;
var
  I, OldLen: Int32;
begin
  for I := 0 to High(FPending) do
  begin
    if not FPending[I].Active then
    begin
      FPending[I].Active := True;
      FPending[I].Sequence := ASeq;
      FPending[I].ExpectReply := AExpectReply;
      FPending[I].InternalDiscard := AInternalDiscard;
      FPending[I].Done := False;
      FPending[I].IsError := False;
      SetLength(FPending[I].Reply, 0);
      SetLength(FPending[I].ErrorPkt, 0);
      Exit(I);
    end;
  end;

  OldLen := Length(FPending);
  if OldLen = 0 then
    SetLength(FPending, 32)
  else
    SetLength(FPending, OldLen * 2);
  for I := OldLen to High(FPending) do
    FPending[I].Active := False;

  FPending[OldLen].Active := True;
  FPending[OldLen].Sequence := ASeq;
  FPending[OldLen].ExpectReply := AExpectReply;
  FPending[OldLen].InternalDiscard := AInternalDiscard;
  FPending[OldLen].Done := False;
  FPending[OldLen].IsError := False;
  Result := OldLen;
end;

function TX11Connection.FindSlot(ASeq: UInt64): Int32;
var
  I: Int32;
begin
  for I := 0 to High(FPending) do
    if FPending[I].Active and (FPending[I].Sequence = ASeq) then
      Exit(I);
  Result := -1;
end;

procedure TX11Connection.DiscardSlot(ACookie: TX11Cookie);
var
  SlotIdx: Int32;
begin
  if ACookie = 0 then Exit;
  SlotIdx := FindSlot(ACookie);
  if SlotIdx >= 0 then
  begin
    if FPending[SlotIdx].Done then
      FPending[SlotIdx].Active := False
    else
      FPending[SlotIdx].InternalDiscard := True;
  end;
end;

procedure TX11Connection.PushEventPacket(const APkt: TBytes);
var
  NewCap, I, Idx: Int32;
  NewArr: array of TBytes;
begin
  if FEventCount >= Length(FEventQueue) then
  begin
    if Length(FEventQueue) = 0 then NewCap := 32 else NewCap := Length(FEventQueue) * 2;
    SetLength(NewArr, NewCap);
    for I := 0 to FEventCount - 1 do
      NewArr[I] := FEventQueue[(FEventHead + I) mod Length(FEventQueue)];
    FEventQueue := NewArr;
    FEventHead := 0;
  end;

  Idx := (FEventHead + FEventCount) mod Length(FEventQueue);
  FEventQueue[Idx] := APkt;
  Inc(FEventCount);
end;

procedure TX11Connection.PushAsyncError(ASeq: UInt64; const AHdr: TBytes);
var
  N: Int32;
begin
  N := Length(FAsyncErrors);
  SetLength(FAsyncErrors, N + 1);
  FAsyncErrors[N].Sequence    := ASeq;
  FAsyncErrors[N].ErrorCode   := AHdr[1];
  FAsyncErrors[N].ResourceId  := ReadU32LE(AHdr, 4);
  FAsyncErrors[N].MinorOpcode := ReadU16LE(AHdr, 8);
  FAsyncErrors[N].MajorOpcode := AHdr[10];
end;

function TX11Connection.Flush(): Boolean;
begin
  if not FConnected then Exit(False);
  if FWriteLen = 0 then Exit(True);
  Result := WriteBlocking(@FWriteBuf[0], FWriteLen, True);
  if Result then
    FWriteLen := 0
  else
    FLastError := 'Socket write failure while flushing X11 requests';
end;

function TX11Connection.FlushNonBlocking(out APendingWrite: Boolean): Boolean;
var
  Sent, N, Rem: Int32;
  Err: cint;
begin
  APendingWrite := False;
  if not FConnected then Exit(False);
  if FWriteLen = 0 then Exit(True);

  Sent := 0;
  while Sent < FWriteLen do
  begin
    N := Int32(libc_write(FFd, @FWriteBuf[Sent], csize_t(FWriteLen - Sent)));
    if N > 0 then
    begin
      Inc(Sent, N);
      Continue;
    end;
    if N = 0 then
    begin
      FConnected := False;
      Exit(False);
    end;
    Err := LastErrno();
    if Err = LIBC_EINTR then Continue;
    if Err = LIBC_EAGAIN then
    begin
      APendingWrite := True;
      Break;
    end;
    FConnected := False;
    FLastError := 'Socket non-blocking write error ' + IntToStr(Err);
    Exit(False);
  end;

  if Sent > 0 then
  begin
    Rem := FWriteLen - Sent;
    if Rem > 0 then
      Move(FWriteBuf[Sent], FWriteBuf[0], Rem);
    FWriteLen := Rem;
  end;
  Result := True;
end;

procedure TX11Connection.EmitAutoSyncIfNeeded();
var
  Seq: UInt64;
begin
  if (FNextSeq - FLastSyncSeq) < UInt64(32768) then Exit;
  if FWriteLen + 4 > Length(FWriteBuf) then
    if not Flush() then Exit;

  Seq := FNextSeq;
  Inc(FNextSeq);
  FLastSyncSeq := Seq;

  FWriteBuf[FWriteLen + 0] := X11_OP_GET_INPUT_FOCUS;
  FWriteBuf[FWriteLen + 1] := 0;
  FWriteBuf[FWriteLen + 2] := 1; // Len4 = 1
  FWriteBuf[FWriteLen + 3] := 0;
  Inc(FWriteLen, 4);

  AllocSlot(Seq, True, True);
end;

function TX11Connection.SendRequest(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
  APayloadLen: Int32; AKind: TX11ReqKind; out ACookie: TX11Cookie): Boolean;
var
  PadLen, TotalBytes, Len4, NewCap: Int32;
  UseBigReq: Boolean;
  ExtLen4: UInt32;
  Seq: UInt64;
begin
  ACookie := 0;
  if not FConnected then Exit(False);

  if AKind = xrkVoid then
    EmitAutoSyncIfNeeded();

  if APayloadLen < 0 then APayloadLen := 0;
  PadLen := (4 - (APayloadLen and 3)) and 3;
  TotalBytes := 4 + APayloadLen + PadLen;
  Len4 := TotalBytes div 4;

  UseBigReq := Len4 > 65535;
  if UseBigReq then
  begin
    if not FBigRequestsEnabled then
    begin
      FLastError := 'Request exceeds 65535 words and BIG-REQUESTS is unavailable';
      Exit(False);
    end;
    Inc(TotalBytes, 4);
    ExtLen4 := UInt32(Len4 + 1);
    if ExtLen4 > FMaxRequestLen4 then
    begin
      FLastError := 'Request exceeds server max request length';
      Exit(False);
    end;
  end;

  if FWriteLen + TotalBytes > Length(FWriteBuf) then
  begin
    if FWriteLen > 0 then
      if not Flush() then Exit(False);
    if TotalBytes > Length(FWriteBuf) then
    begin
      NewCap := Length(FWriteBuf) * 2;
      if NewCap < TotalBytes then NewCap := TotalBytes;
      SetLength(FWriteBuf, NewCap);
    end;
  end;

  Seq := FNextSeq;
  Inc(FNextSeq);
  ACookie := Seq;

  FWriteBuf[FWriteLen + 0] := AMajorOpcode;
  FWriteBuf[FWriteLen + 1] := ADetail;
  if UseBigReq then
  begin
    FWriteBuf[FWriteLen + 2] := 0;
    FWriteBuf[FWriteLen + 3] := 0;
    FWriteBuf[FWriteLen + 4] := Byte(ExtLen4 and $FF);
    FWriteBuf[FWriteLen + 5] := Byte((ExtLen4 shr 8) and $FF);
    FWriteBuf[FWriteLen + 6] := Byte((ExtLen4 shr 16) and $FF);
    FWriteBuf[FWriteLen + 7] := Byte((ExtLen4 shr 24) and $FF);
    Inc(FWriteLen, 8);
  end
  else
  begin
    FWriteBuf[FWriteLen + 2] := Byte(Len4 and $FF);
    FWriteBuf[FWriteLen + 3] := Byte((Len4 shr 8) and $FF);
    Inc(FWriteLen, 4);
  end;

  if (APayloadLen > 0) and (APayload <> nil) then
  begin
    Move(PByte(APayload)^, FWriteBuf[FWriteLen], APayloadLen);
    Inc(FWriteLen, APayloadLen);
  end;
  while PadLen > 0 do
  begin
    FWriteBuf[FWriteLen] := 0;
    Inc(FWriteLen);
    Dec(PadLen);
  end;

  if AKind <> xrkVoid then
  begin
    FLastSyncSeq := Seq;
    AllocSlot(Seq, AKind = xrkReply, False);
  end;

  if FWriteLen >= 49152 then
    Flush();

  Result := True;
end;

function TX11Connection.SendVoid(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
  APayloadLen: Int32): Boolean;
var
  Cookie: TX11Cookie;
begin
  Result := SendRequest(AMajorOpcode, ADetail, APayload, APayloadLen, xrkVoid, Cookie);
end;

procedure TX11Connection.PushReceivedFd(AFd: cint);
var
  N: Int32;
begin
  if AFd < 0 then Exit;
  N := Length(FReceivedFds);
  SetLength(FReceivedFds, N + 1);
  FReceivedFds[N] := AFd;
end;

function TX11Connection.TakeReceivedFds(ACount: Int32; out AFds: TX11FdArray): Boolean;
var
  I, Rem: Int32;
begin
  SetLength(AFds, 0);
  if ACount <= 0 then Exit(True);
  if Length(FReceivedFds) < ACount then Exit(False);

  SetLength(AFds, ACount);
  for I := 0 to ACount - 1 do
    AFds[I] := FReceivedFds[I];

  Rem := Length(FReceivedFds) - ACount;
  if Rem > 0 then
    Move(FReceivedFds[ACount], FReceivedFds[0], Rem * SizeOf(cint));
  SetLength(FReceivedFds, Rem);
  Result := True;
end;

function TX11Connection.SendRequestWithFd(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
  APayloadLen: Int32; AFd: cint; out ACookie: TX11Cookie): Boolean;
var
  Fds: array[0..0] of cint;
begin
  Fds[0] := AFd;
  Result := SendRequestWithFds(AMajorOpcode, ADetail, APayload, APayloadLen, Fds, xrkVoid, ACookie);
end;

function TX11Connection.SendRequestWithFds(AMajorOpcode, ADetail: Byte; const APayload: Pointer;
  APayloadLen: Int32; const AFds: array of cint; AKind: TX11ReqKind;
  out ACookie: TX11Cookie): Boolean;
var
  PadLen, TotalBytes, Len4, Sent, N, I: Int32;
  ReqBytes, CtrlBuf: TBytes;
  CtrlPayloadLen, CtrlBufLen: Int32;
  Iov: TIOVec;
  Msg: TMsgHdr;
  Pfd: TPollFD;
  Err: cint;
  Seq: UInt64;
  PCSize: ^csize_t;
  PFdPtr: Pcint;
begin
  ACookie := 0;
  if not FConnected then Exit(False);

  if AKind = xrkVoid then
    EmitAutoSyncIfNeeded();
  if not Flush() then Exit(False);

  if APayloadLen < 0 then APayloadLen := 0;
  PadLen := (4 - (APayloadLen and 3)) and 3;
  TotalBytes := 4 + APayloadLen + PadLen;
  Len4 := TotalBytes div 4;

  SetLength(ReqBytes, TotalBytes);
  ReqBytes[0] := AMajorOpcode;
  ReqBytes[1] := ADetail;
  ReqBytes[2] := Byte(Len4 and $FF);
  ReqBytes[3] := Byte((Len4 shr 8) and $FF);
  if (APayloadLen > 0) and (APayload <> nil) then
    Move(PByte(APayload)^, ReqBytes[4], APayloadLen);
  if PadLen > 0 then
    FillByte(ReqBytes[4 + APayloadLen], PadLen, 0);

  SetLength(CtrlBuf, 0);
  CtrlPayloadLen := 0;
  if Length(AFds) > 0 then
  begin
    CtrlPayloadLen := 16 + Length(AFds) * SizeOf(cint);
    CtrlBufLen := (CtrlPayloadLen + 7) and (not 7);
    SetLength(CtrlBuf, CtrlBufLen);
    FillByte(CtrlBuf[0], CtrlBufLen, 0);
    PCSize := Pointer(@CtrlBuf[0]);
    PCSize^ := csize_t(CtrlPayloadLen);
    PFdPtr := Pointer(@CtrlBuf[8]);
    PFdPtr^ := LIBC_SOL_SOCKET;
    PFdPtr := Pointer(@CtrlBuf[12]);
    PFdPtr^ := LIBC_SCM_RIGHTS;
    for I := 0 to High(AFds) do
    begin
      PFdPtr := Pointer(@CtrlBuf[16 + I * SizeOf(cint)]);
      PFdPtr^ := AFds[I];
    end;
  end;

  Sent := 0;
  while Sent < TotalBytes do
  begin
    Iov.iov_base := @ReqBytes[Sent];
    Iov.iov_len  := csize_t(TotalBytes - Sent);
    FillByte(Msg, SizeOf(Msg), 0);
    Msg.msg_iov    := @Iov;
    Msg.msg_iovlen := 1;
    if (Sent = 0) and (CtrlPayloadLen > 0) then
    begin
      Msg.msg_control    := @CtrlBuf[0];
      Msg.msg_controllen := csize_t(Length(CtrlBuf));
    end;

    N := Int32(libc_sendmsg(FFd, @Msg, 0));
    if N > 0 then
    begin
      Inc(Sent, N);
      Continue;
    end;
    if N = 0 then
    begin
      FConnected := False;
      Exit(False);
    end;
    Err := LastErrno();
    if Err = LIBC_EINTR then Continue;
    if Err = LIBC_EAGAIN then
    begin
      Pfd.fd := FFd;
      Pfd.events := LIBC_POLLOUT;
      Pfd.revents := 0;
      if libc_poll(@Pfd, 1, 5000) <= 0 then Exit(False);
      Continue;
    end;
    FLastError := 'sendmsg(SCM_RIGHTS) failed with errno ' + IntToStr(Err);
    Exit(False);
  end;

  Seq := FNextSeq;
  Inc(FNextSeq);
  ACookie := Seq;
  if AKind <> xrkVoid then
    AllocSlot(Seq, AKind = xrkReply, False);
  Result := True;
end;

function TX11Connection.DrainSocketOnce(): Boolean;
var
  Avail, Space, N, NewCap, CtrlLen, Off, NFds, I: Int32;
  Err: cint;
  Iov: TIOVec;
  Msg: TMsgHdr;
  CtrlBuf: array[0..1023] of Byte;
  PCSize: ^csize_t;
  CmsgLen: csize_t;
  PFdPtr: Pcint;
  CmsgLevel, CmsgType: cint;
begin
  Result := False;
  if not FConnected then Exit;
  if FReadPos > 0 then
  begin
    Avail := FReadLen - FReadPos;
    if Avail > 0 then
      Move(FReadBuf[FReadPos], FReadBuf[0], Avail);
    FReadPos := 0;
    FReadLen := Avail;
  end;

  while True do
  begin
    Space := Length(FReadBuf) - FReadLen;
    if Space < 4096 then
    begin
      NewCap := Length(FReadBuf) * 2;
      if NewCap < FReadLen + 4096 then NewCap := FReadLen + 4096;
      SetLength(FReadBuf, NewCap);
      Space := Length(FReadBuf) - FReadLen;
    end;

    Iov.iov_base := @FReadBuf[FReadLen];
    Iov.iov_len  := csize_t(Space);
    FillByte(Msg, SizeOf(Msg), 0);
    FillByte(CtrlBuf[0], SizeOf(CtrlBuf), 0);
    Msg.msg_iov        := @Iov;
    Msg.msg_iovlen     := 1;
    Msg.msg_control    := @CtrlBuf[0];
    Msg.msg_controllen := SizeOf(CtrlBuf);

    N := Int32(libc_recvmsg(FFd, @Msg, LIBC_MSG_CMSG_CLOEXEC));
    if N > 0 then
    begin
      CtrlLen := Int32(Msg.msg_controllen);
      Off := 0;
      while Off + 16 <= CtrlLen do
      begin
        PCSize := Pointer(@CtrlBuf[Off]);
        CmsgLen := PCSize^;
        if (CmsgLen < 16) or (Off + Int32(CmsgLen) > CtrlLen) then Break;
        PFdPtr := Pointer(@CtrlBuf[Off + 8]);
        CmsgLevel := PFdPtr^;
        PFdPtr := Pointer(@CtrlBuf[Off + 12]);
        CmsgType := PFdPtr^;
        if (CmsgLevel = LIBC_SOL_SOCKET) and (CmsgType = LIBC_SCM_RIGHTS) then
        begin
          NFds := (Int32(CmsgLen) - 16) div SizeOf(cint);
          for I := 0 to NFds - 1 do
          begin
            PFdPtr := Pointer(@CtrlBuf[Off + 16 + I * SizeOf(cint)]);
            PushReceivedFd(PFdPtr^);
          end;
        end;
        Off := Off + ((Int32(CmsgLen) + 7) and (not 7));
      end;

      Inc(FReadLen, N);
      Result := True;
      if (N < Space) and (CtrlLen = 0) then Break;
      Continue;
    end;
    if N = 0 then
    begin
      FConnected := False;
      FLastError := 'X11 server closed socket';
      Break;
    end;
    Err := LastErrno();
    if Err = LIBC_EINTR then Continue;
    if Err = LIBC_EAGAIN then Break;
    FConnected := False;
    FLastError := 'Socket read failed with errno ' + IntToStr(Err);
    Break;
  end;
end;

function TX11Connection.DispatchBufferedPackets(): Boolean;
var
  Avail, TotalPktLen, SlotIdx: Int32;
  PktType: Byte;
  ExtraWords: UInt32;
  WireSeq16: UInt16;
  Seq64: UInt64;
  Pkt: TBytes;
begin
  Result := False;
  while (FReadLen - FReadPos) >= 32 do
  begin
    Avail := FReadLen - FReadPos;
    PktType := FReadBuf[FReadPos];

    if (PktType = 1) or ((PktType and $7F) = 35) then
    begin
      ExtraWords := UInt32(FReadBuf[FReadPos + 4]) or
                    (UInt32(FReadBuf[FReadPos + 5]) shl 8) or
                    (UInt32(FReadBuf[FReadPos + 6]) shl 16) or
                    (UInt32(FReadBuf[FReadPos + 7]) shl 24);
      TotalPktLen := 32 + Int32(ExtraWords) * 4;
    end
    else
      TotalPktLen := 32;

    if Avail < TotalPktLen then
      Break;

    SetLength(Pkt, TotalPktLen);
    Move(FReadBuf[FReadPos], Pkt[0], TotalPktLen);
    Inc(FReadPos, TotalPktLen);
    Result := True;

    if PktType = 0 then
    begin
      WireSeq16 := ReadU16LE(Pkt, 2);
      Seq64 := WidenSeq(WireSeq16);
      if Seq64 > FCompletedSeq then FCompletedSeq := Seq64;
      SlotIdx := FindSlot(Seq64);
      if SlotIdx >= 0 then
      begin
        if FPending[SlotIdx].InternalDiscard then
          FPending[SlotIdx].Active := False
        else
        begin
          FPending[SlotIdx].IsError := True;
          FPending[SlotIdx].ErrorPkt := Pkt;
          FPending[SlotIdx].Done := True;
        end;
      end
      else
        PushAsyncError(Seq64, Pkt);
    end
    else if PktType = 1 then
    begin
      WireSeq16 := ReadU16LE(Pkt, 2);
      Seq64 := WidenSeq(WireSeq16);
      if Seq64 > FCompletedSeq then FCompletedSeq := Seq64;
      SlotIdx := FindSlot(Seq64);
      if SlotIdx >= 0 then
      begin
        if FPending[SlotIdx].InternalDiscard then
          FPending[SlotIdx].Active := False
        else
        begin
          FPending[SlotIdx].IsError := False;
          FPending[SlotIdx].Reply := Pkt;
          FPending[SlotIdx].Done := True;
        end;
      end;
    end
    else
    begin
      if (PktType and $7F) >= 2 then
      begin
        WireSeq16 := ReadU16LE(Pkt, 2);
        Seq64 := WidenSeq(WireSeq16);
        if Seq64 > FCompletedSeq then FCompletedSeq := Seq64;
      end;
      PushEventPacket(Pkt);
    end;
  end;
end;

function TX11Connection.AwaitReply(ACookie: TX11Cookie; out AReply: TBytes; out AErr: TX11RawError): Boolean;
var
  SlotIdx: Int32;
  Pfd: TPollFD;
  PollRet: cint;
begin
  Result := False;
  SetLength(AReply, 0);
  FillByte(AErr, SizeOf(AErr), 0);

  if not Flush() then Exit(False);

  SlotIdx := FindSlot(ACookie);
  if SlotIdx < 0 then
  begin
    FLastError := 'Unknown X11 cookie sequence';
    Exit(False);
  end;

  while True do
  begin
    DispatchBufferedPackets();
    if FPending[SlotIdx].Done then
    begin
      if FPending[SlotIdx].IsError then
      begin
        AErr.Sequence    := FPending[SlotIdx].Sequence;
        AErr.ErrorCode   := FPending[SlotIdx].ErrorPkt[1];
        AErr.ResourceId  := ReadU32LE(FPending[SlotIdx].ErrorPkt, 4);
        AErr.MinorOpcode := ReadU16LE(FPending[SlotIdx].ErrorPkt, 8);
        AErr.MajorOpcode := FPending[SlotIdx].ErrorPkt[10];
        FPending[SlotIdx].Active := False;
        Exit(False);
      end
      else
      begin
        AReply := FPending[SlotIdx].Reply;
        FPending[SlotIdx].Active := False;
        Exit(True);
      end;
    end;

    if not FConnected then Exit(False);
    if not DrainSocketOnce() then
    begin
      if not FConnected then Exit(False);
      Pfd.fd := FFd;
      Pfd.events := LIBC_POLLIN;
      Pfd.revents := 0;
      PollRet := libc_poll(@Pfd, 1, 5000);
      if PollRet <= 0 then
      begin
        FLastError := 'Timed out waiting for X11 reply';
        Exit(False);
      end;
    end;
  end;
end;

function TX11Connection.AwaitReplyWithFds(ACookie: TX11Cookie; out AReply: TBytes;
  out AFds: TX11FdArray; out AErr: TX11RawError): Boolean;
var
  NFd: Int32;
begin
  SetLength(AFds, 0);
  Result := AwaitReply(ACookie, AReply, AErr);
  if not Result then Exit;
  if Length(AReply) < 2 then Exit;
  NFd := Int32(AReply[1]);
  if NFd > 0 then
    Result := TakeReceivedFds(NFd, AFds);
end;

function TX11Connection.CheckRequest(ACookie: TX11Cookie; out AErr: TX11RawError): Boolean;
var
  Dummy: TBytes;
  SyncCookie: TX11Cookie;
  SyncErr: TX11RawError;
  SlotIdx: Int32;
begin
  FillByte(AErr, SizeOf(AErr), 0);
  if not SendRequest(X11_OP_GET_INPUT_FOCUS, 0, nil, 0, xrkReply, SyncCookie) then
    Exit(False);
  if not AwaitReply(SyncCookie, Dummy, SyncErr) then
  begin
    AErr := SyncErr;
    Exit(False);
  end;

  SlotIdx := FindSlot(ACookie);
  if SlotIdx >= 0 then
  begin
    if FPending[SlotIdx].Done and FPending[SlotIdx].IsError then
    begin
      AErr.Sequence    := FPending[SlotIdx].Sequence;
      AErr.ErrorCode   := FPending[SlotIdx].ErrorPkt[1];
      AErr.ResourceId  := ReadU32LE(FPending[SlotIdx].ErrorPkt, 4);
      AErr.MinorOpcode := ReadU16LE(FPending[SlotIdx].ErrorPkt, 8);
      AErr.MajorOpcode := FPending[SlotIdx].ErrorPkt[10];
      FPending[SlotIdx].Active := False;
      Exit(False);
    end;
    FPending[SlotIdx].Active := False;
  end;
  Result := True;
end;

function TX11Connection.PumpEvents(): Int32;
begin
  Flush();
  DrainSocketOnce();
  DispatchBufferedPackets();
  Result := FEventCount;
end;

function TX11Connection.PollRawEvent(out AEventPkt: TBytes): Boolean;
begin
  if FEventCount = 0 then
  begin
    Flush();
    DrainSocketOnce();
    DispatchBufferedPackets();
  end;
  if FEventCount = 0 then
  begin
    SetLength(AEventPkt, 0);
    Exit(False);
  end;
  AEventPkt := FEventQueue[FEventHead];
  SetLength(FEventQueue[FEventHead], 0);
  FEventHead := (FEventHead + 1) mod Length(FEventQueue);
  Dec(FEventCount);
  Result := True;
end;

function TX11Connection.WaitRawEvent(out AEventPkt: TBytes; ATimeoutMs: Int32): Boolean;
var
  Pfd: TPollFD;
  Ret: cint;
begin
  if PollRawEvent(AEventPkt) then Exit(True);
  if not FConnected then Exit(False);

  Pfd.fd := FFd;
  Pfd.events := LIBC_POLLIN;
  Pfd.revents := 0;
  Ret := libc_poll(@Pfd, 1, ATimeoutMs);
  if Ret <= 0 then Exit(False);

  Result := PollRawEvent(AEventPkt);
end;

function TX11Connection.PopAsyncError(out AErr: TX11RawError): Boolean;
var
  I: Int32;
begin
  if Length(FAsyncErrors) = 0 then Exit(False);
  AErr := FAsyncErrors[0];
  for I := 0 to High(FAsyncErrors) - 1 do
    FAsyncErrors[I] := FAsyncErrors[I + 1];
  SetLength(FAsyncErrors, Length(FAsyncErrors) - 1);
  Result := True;
end;

function TX11Connection.QueryExtensionAsync(const AName: string): TX11Cookie;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (not FConnected) or (AName = '') then Exit;
  W.Reset(32);
  W.WriteU16(UInt16(Length(AName)));
  W.WriteU16(0);
  W.WriteStr(AName);
  W.Pad4();
  SendRequest(X11_OP_QUERY_EXTENSION, 0, @W.Buf[0], W.Len, xrkReply, Result);
end;

function TX11Connection.QueryExtensionAwait(ACookie: TX11Cookie): TX11ExtensionInfo;
var
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result.Present := False;
  Result.MajorOpcode := 0;
  Result.FirstEvent := 0;
  Result.FirstError := 0;
  if (ACookie = 0) or (not AwaitReply(ACookie, Reply, Err)) then Exit;
  if Length(Reply) >= 12 then
  begin
    Result.Present     := Reply[8] <> 0;
    Result.MajorOpcode := Reply[9];
    Result.FirstEvent  := Reply[10];
    Result.FirstError  := Reply[11];
  end;
end;

function TX11Connection.QueryExtensionSync(const AName: string): TX11ExtensionInfo;
var
  Cookie: TX11Cookie;
begin
  Cookie := QueryExtensionAsync(AName);
  Result := QueryExtensionAwait(Cookie);
end;

function TX11Connection.QueryExtensionsBatch(const ANames: array of string): TX11ExtensionArray;
var
  Cookies: array of TX11Cookie;
  I: Int32;
begin
  SetLength(Result, Length(ANames));
  if Length(ANames) = 0 then Exit;
  SetLength(Cookies, Length(ANames));
  for I := 0 to High(ANames) do
    Cookies[I] := QueryExtensionAsync(ANames[I]);
  Flush();
  for I := 0 to High(ANames) do
    Result[I] := QueryExtensionAwait(Cookies[I]);
end;

procedure TX11Connection.EnableBigRequests();
var
  Ext: TX11ExtensionInfo;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FBigRequestsEnabled := False;
  Ext := QueryExtensionSync('BIG-REQUESTS');
  if not Ext.Present then Exit;

  if SendRequest(Ext.MajorOpcode, 0, nil, 0, xrkReply, Cookie) and
     AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12) then
  begin
    FMaxRequestLen4 := ReadU32LE(Reply, 8);
    FBigRequestsEnabled := True;
  end;
end;

procedure X11CloseFd(AFd: cint);
begin
  if AFd >= 0 then
    libc_close(AFd);
end;

end.
