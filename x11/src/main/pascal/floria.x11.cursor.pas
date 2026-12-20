unit Floria.X11.Cursor;

// Floria.X11.Cursor
// =================
// Pure Pascal Xcursor binary file parser, XDG icon theme resolver, and RENDER
// RGBA cursor / glyph cursor creator replacing libxcb-cursor.

interface

uses
  SysUtils, Streams, IO.Files, Floria.X11.Wire, Floria.X11.Core, Floria.X11.Render;

const
  X11_XC_CROSSHAIR         = 34;
  X11_XC_FLEUR             = 52;
  X11_XC_HAND2             = 60;
  X11_XC_LEFT_PTR          = 68;
  X11_XC_SB_H_DOUBLE_ARROW = 108;
  X11_XC_SB_V_DOUBLE_ARROW = 116;
  X11_XC_WATCH             = 150;
  X11_XC_XTERM             = 152;

type
  TX11XCursorImage = record
    Width  : UInt32;
    Height : UInt32;
    XHot   : UInt32;
    YHot   : UInt32;
    DelayMs: UInt32;
    Pixels : TBytes; // ARGB32 premultiplied
  end;
  TX11XCursorImageArray = array of TX11XCursorImage;

  TX11CursorContext = class
  private
    FConn       : TX11Connection;
    FRender     : TX11RenderInfo;
    FFontId     : UInt32;
    FThemeName  : string;
    FCursorSize : Int32;
    FSearchDirs : array of string;
    function DetectDefaultTheme(): string;
    procedure BuildSearchDirs();
    function FindCursorFile(const AName: string): string;
    function FallbackGlyphCodeForName(const AName: string): UInt16;
  public
    constructor Create(AConn: TX11Connection; const ARender: TX11RenderInfo;
      const AThemeName: string = ''; ACursorSize: Int32 = 24);
    destructor Destroy(); override;

    function LoadCursor(const AName: string): UInt32;
    function LoadCursorAny(const ANames: array of string): UInt32;
    function LoadGlyphCursor(AGlyphChar: UInt16): UInt32;

    property ThemeName: string read FThemeName;
    property CursorSize: Int32 read FCursorSize;
  end;

function ParseXCursorBytes(const ARaw: TBytes; ANominalSize: Int32;
  out AImages: TX11XCursorImageArray): Boolean;

implementation

const
  XCURSOR_MAGIC = $72756358; // 'Xcur' LE
  XCURSOR_IMAGE_TYPE = $FFFD0002;

function ParseXCursorBytes(const ARaw: TBytes; ANominalSize: Int32;
  out AImages: TX11XCursorImageArray): Boolean;
var
  TotalLen, NToc, I, Off, BestSize, BestDiff, Diff, Cnt: Int32;
  HdrLen, ChunkType, SubType, ChunkPos, Version, ImgW, ImgH: UInt32;
  PixBytes: Int32;
  Img: TX11XCursorImage;
begin
  Result := False;
  SetLength(AImages, 0);
  TotalLen := Length(ARaw);
  if TotalLen < 16 then Exit;
  if ReadU32LE(ARaw, 0) <> XCURSOR_MAGIC then Exit;

  HdrLen := ReadU32LE(ARaw, 4);
  if (HdrLen < 16) or (Int32(HdrLen) > TotalLen) then Exit;
  NToc := Int32(ReadU32LE(ARaw, 12));
  Off := Int32(HdrLen);

  // First pass: find closest nominal size among image chunks
  BestSize := -1;
  BestDiff := $7FFFFFFF;
  for I := 0 to NToc - 1 do
  begin
    if Off + 12 > TotalLen then Break;
    ChunkType := ReadU32LE(ARaw, Off + 0);
    SubType   := ReadU32LE(ARaw, Off + 4);
    if ChunkType = XCURSOR_IMAGE_TYPE then
    begin
      Diff := Int32(SubType) - ANominalSize;
      if Diff < 0 then Diff := -Diff;
      if (BestSize < 0) or (Diff < BestDiff) then
      begin
        BestDiff := Diff;
        BestSize := Int32(SubType);
      end;
    end;
    Inc(Off, 12);
  end;

  if BestSize < 0 then Exit;

  // Second pass: decode all frames matching BestSize
  Off := Int32(HdrLen);
  for I := 0 to NToc - 1 do
  begin
    if Off + 12 > TotalLen then Break;
    ChunkType := ReadU32LE(ARaw, Off + 0);
    SubType   := ReadU32LE(ARaw, Off + 4);
    ChunkPos  := ReadU32LE(ARaw, Off + 8);
    Inc(Off, 12);

    if (ChunkType = XCURSOR_IMAGE_TYPE) and (Int32(SubType) = BestSize) then
    begin
      if Int32(ChunkPos) + 36 > TotalLen then Continue;
      HdrLen := ReadU32LE(ARaw, Int32(ChunkPos) + 0);
      Version := ReadU32LE(ARaw, Int32(ChunkPos) + 12);
      if (HdrLen < 36) or (Version <> 1) then Continue;

      ImgW := ReadU32LE(ARaw, Int32(ChunkPos) + 16);
      ImgH := ReadU32LE(ARaw, Int32(ChunkPos) + 20);
      if (ImgW = 0) or (ImgH = 0) or (ImgW > 512) or (ImgH > 512) then Continue;

      PixBytes := Int32(ImgW) * Int32(ImgH) * 4;
      if Int32(ChunkPos) + 36 + PixBytes > TotalLen then Continue;

      Img.Width   := ImgW;
      Img.Height  := ImgH;
      Img.XHot    := ReadU32LE(ARaw, Int32(ChunkPos) + 24);
      Img.YHot    := ReadU32LE(ARaw, Int32(ChunkPos) + 28);
      Img.DelayMs := ReadU32LE(ARaw, Int32(ChunkPos) + 32);
      SetLength(Img.Pixels, PixBytes);
      Move(ARaw[Int32(ChunkPos) + 36], Img.Pixels[0], PixBytes);

      Cnt := Length(AImages);
      SetLength(AImages, Cnt + 1);
      AImages[Cnt] := Img;
    end;
  end;

  Result := Length(AImages) > 0;
end;

function ReadAllFileBytes(const APath: string; out ABytes: TBytes): Boolean;
var
  FS: TFileInputStream;
  Len, Got, N: Int32;
begin
  Result := False;
  SetLength(ABytes, 0);
  if not FileExists(APath) then Exit;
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
      if Got < Len then SetLength(ABytes, Got);
    end;
    Result := Length(ABytes) > 0;
  finally
    FS := nil;
  end;
end;

function ParseInheritsFromTheme(const AIndexPath: string): string;
var
  B: TBytes;
  S, Line: string;
  P, StartPos, EqPos: Int32;
begin
  Result := '';
  if not ReadAllFileBytes(AIndexPath, B) then Exit;
  S := ReadStrBytes(B, 0, Length(B));
  StartPos := 0;
  while StartPos < Length(S) do
  begin
    P := StartPos;
    while (P < Length(S)) and (S[P] <> #10) and (S[P] <> #13) do Inc(P);
    Line := Trim(Copy(S, StartPos, P - StartPos));
    StartPos := P + 1;
    EqPos := Pos('=', Line);
    if EqPos > 0 then
    begin
      if LowerCase(Trim(Copy(Line, 0, EqPos))) = 'inherits' then
      begin
        Result := Trim(Copy(Line, EqPos + 1, Length(Line) - (EqPos + 1)));
        Exit;
      end;
    end;
  end;
end;

{ TX11CursorContext }

constructor TX11CursorContext.Create(AConn: TX11Connection; const ARender: TX11RenderInfo;
  const AThemeName: string; ACursorSize: Int32);
var
  EnvSize: string;
  ParsedSize: Int32;
begin
  inherited Create();
  FConn := AConn;
  FRender := ARender;
  FFontId := 0;
  if ACursorSize > 0 then FCursorSize := ACursorSize else FCursorSize := 24;

  EnvSize := Trim(GetEnvironmentVariable('XCURSOR_SIZE'));
  if (EnvSize <> '') and TryStrToInt(EnvSize, ParsedSize) and (ParsedSize > 0) then
    FCursorSize := ParsedSize;

  FThemeName := Trim(AThemeName);
  if FThemeName = '' then
    FThemeName := DetectDefaultTheme();

  BuildSearchDirs();
end;

destructor TX11CursorContext.Destroy();
begin
  if (FFontId <> 0) and (FConn <> nil) and FConn.Connected then
  begin
    X11CloseFont(FConn, FFontId);
    FFontId := 0;
  end;
  SetLength(FSearchDirs, 0);
  inherited Destroy();
end;

function TX11CursorContext.DetectDefaultTheme(): string;
var
  Home: string;
begin
  Result := Trim(GetEnvironmentVariable('XCURSOR_THEME'));
  if Result <> '' then Exit;

  Home := GetEnvironmentVariable('HOME');
  if Home <> '' then
  begin
    Result := ParseInheritsFromTheme(IncludeTrailingPathDelimiter(Home) + '.icons/default/index.theme');
    if Result <> '' then Exit;
  end;
  Result := ParseInheritsFromTheme('/usr/share/icons/default/index.theme');
  if Result = '' then Result := 'default';
end;

procedure TX11CursorContext.BuildSearchDirs();
var
  Home, EnvPath, Cur: string;
  ColonIdx, StartIdx, N: Int32;

  procedure AddDir(const D: string);
  begin
    if D = '' then Exit;
    N := Length(FSearchDirs);
    SetLength(FSearchDirs, N + 1);
    FSearchDirs[N] := ExcludeTrailingPathDelimiter(D);
  end;

begin
  SetLength(FSearchDirs, 0);
  EnvPath := Trim(GetEnvironmentVariable('XCURSOR_PATH'));
  if EnvPath <> '' then
  begin
    StartIdx := 0;
    while StartIdx < Length(EnvPath) do
    begin
      ColonIdx := StartIdx;
      while (ColonIdx < Length(EnvPath)) and (EnvPath[ColonIdx] <> ':') do Inc(ColonIdx);
      Cur := Trim(Copy(EnvPath, StartIdx, ColonIdx - StartIdx));
      if (Length(Cur) >= 2) and (Cur[0] = '~') and (Cur[1] = '/') then
        Cur := GetEnvironmentVariable('HOME') + Copy(Cur, 1, Length(Cur) - 1);
      AddDir(Cur);
      StartIdx := ColonIdx + 1;
    end;
    if Length(FSearchDirs) > 0 then Exit;
  end;

  Home := GetEnvironmentVariable('HOME');
  if Home <> '' then
  begin
    AddDir(IncludeTrailingPathDelimiter(Home) + '.icons');
    AddDir(IncludeTrailingPathDelimiter(Home) + '.local/share/icons');
  end;
  AddDir('/usr/share/icons');
  AddDir('/usr/share/pixmaps');
  AddDir('/usr/X11R6/lib/X11/icons');
end;

function TX11CursorContext.FindCursorFile(const AName: string): string;
var
  Visited: array of string;
  Queue: array of string;
  QHead, DIdx: Int32;
  CurTheme, BaseDir, Candidate, Inh, Part: string;
  CommaIdx, StartIdx, I: Int32;
  Already: Boolean;

  procedure Enqueue(const T: string);
  var
    K: Int32;
  begin
    if T = '' then Exit;
    for K := 0 to High(Queue) do
      if Queue[K] = T then Exit;
    K := Length(Queue);
    SetLength(Queue, K + 1);
    Queue[K] := T;
  end;

begin
  Result := '';
  if AName = '' then Exit;
  SetLength(Visited, 0);
  SetLength(Queue, 0);
  Enqueue(FThemeName);
  Enqueue('default');

  QHead := 0;
  while (QHead < Length(Queue)) and (QHead < 16) do
  begin
    CurTheme := Queue[QHead];
    Inc(QHead);

    Already := False;
    for I := 0 to High(Visited) do
      if Visited[I] = CurTheme then
      begin
        Already := True;
        Break;
      end;
    if Already then Continue;

    I := Length(Visited);
    SetLength(Visited, I + 1);
    Visited[I] := CurTheme;

    for DIdx := 0 to High(FSearchDirs) do
    begin
      BaseDir := FSearchDirs[DIdx] + '/' + CurTheme;
      Candidate := BaseDir + '/cursors/' + AName;
      if FileExists(Candidate) then Exit(Candidate);

      Inh := ParseInheritsFromTheme(BaseDir + '/index.theme');
      if Inh <> '' then
      begin
        StartIdx := 0;
        while StartIdx < Length(Inh) do
        begin
          CommaIdx := StartIdx;
          while (CommaIdx < Length(Inh)) and (Inh[CommaIdx] <> ',') do Inc(CommaIdx);
          Part := Trim(Copy(Inh, StartIdx, CommaIdx - StartIdx));
          Enqueue(Part);
          StartIdx := CommaIdx + 1;
        end;
      end;
    end;
  end;
end;

function TX11CursorContext.FallbackGlyphCodeForName(const AName: string): UInt16;
begin
  if AName = 'xterm' then Exit(X11_XC_XTERM);
  if (AName = 'pointer') or (AName = 'hand2') then Exit(X11_XC_HAND2);
  if (AName = 'col-resize') or (AName = 'ew-resize') or (AName = 'sb_h_double_arrow') then
    Exit(X11_XC_SB_H_DOUBLE_ARROW);
  if (AName = 'row-resize') or (AName = 'ns-resize') or (AName = 'sb_v_double_arrow') then
    Exit(X11_XC_SB_V_DOUBLE_ARROW);
  if AName = 'crosshair' then Exit(X11_XC_CROSSHAIR);
  if (AName = 'fleur') or (AName = 'move') then Exit(X11_XC_FLEUR);
  if (AName = 'watch') or (AName = 'wait') then Exit(X11_XC_WATCH);
  Result := X11_XC_LEFT_PTR;
end;

function TX11CursorContext.LoadGlyphCursor(AGlyphChar: UInt16): UInt32;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) then Exit;
  if FFontId = 0 then
    FFontId := X11OpenFont(FConn, 'cursor');
  if FFontId <> 0 then
    Result := X11CreateGlyphCursor(FConn, FFontId, FFontId, AGlyphChar, AGlyphChar + 1,
      $FFFF, $FFFF, $FFFF, 0, 0, 0);
end;

function TX11CursorContext.LoadCursor(const AName: string): UInt32;
var
  Path: string;
  Raw: TBytes;
  Images: TX11XCursorImageArray;
  Pm, GC, Pic, FrameCur, RootWin: UInt32;
  Frames: array of TX11AnimCursorElt;
  I: Int32;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) then Exit;
  RootWin := FConn.RootWindow;

  if FRender.Available and (FRender.Argb32Format <> 0) then
  begin
    Path := FindCursorFile(AName);
    if (Path <> '') and ReadAllFileBytes(Path, Raw) and
       ParseXCursorBytes(Raw, FCursorSize, Images) then
    begin
      if Length(Images) = 1 then
      begin
        Pm := X11CreatePixmap(FConn, RootWin, 32,
          UInt16(Images[0].Width), UInt16(Images[0].Height));
        GC := X11CreateGC(FConn, Pm);
        X11PutImageZPixmap(FConn, Pm, GC, 32, Int32(Images[0].Width), Int32(Images[0].Height),
          0, 0, @Images[0].Pixels[0]);
        Pic := X11RenderCreatePicture(FConn, FRender, Pm, FRender.Argb32Format, 0, []);
        Result := X11RenderCreateCursor(FConn, FRender, Pic,
          UInt16(Images[0].XHot), UInt16(Images[0].YHot));
        X11RenderFreePicture(FConn, FRender, Pic);
        X11FreeGC(FConn, GC);
        X11FreePixmap(FConn, Pm);
        Exit;
      end
      else if Length(Images) > 1 then
      begin
        SetLength(Frames, Length(Images));
        for I := 0 to High(Images) do
        begin
          Pm := X11CreatePixmap(FConn, RootWin, 32,
            UInt16(Images[I].Width), UInt16(Images[I].Height));
          GC := X11CreateGC(FConn, Pm);
          X11PutImageZPixmap(FConn, Pm, GC, 32, Int32(Images[I].Width), Int32(Images[I].Height),
            0, 0, @Images[I].Pixels[0]);
          Pic := X11RenderCreatePicture(FConn, FRender, Pm, FRender.Argb32Format, 0, []);
          FrameCur := X11RenderCreateCursor(FConn, FRender, Pic,
            UInt16(Images[I].XHot), UInt16(Images[I].YHot));
          X11RenderFreePicture(FConn, FRender, Pic);
          X11FreeGC(FConn, GC);
          X11FreePixmap(FConn, Pm);
          Frames[I].Cursor := FrameCur;
          if Images[I].DelayMs > 0 then Frames[I].DelayMs := Images[I].DelayMs
          else Frames[I].DelayMs := 50;
        end;
        Result := X11RenderCreateAnimCursor(FConn, FRender, Frames);
        for I := 0 to High(Frames) do
          X11FreeCursor(FConn, Frames[I].Cursor);
        Exit;
      end;
    end;
  end;

  Result := LoadGlyphCursor(FallbackGlyphCodeForName(AName));
end;

function TX11CursorContext.LoadCursorAny(const ANames: array of string): UInt32;
var
  I: Int32;
  Path: string;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) or (Length(ANames) = 0) then Exit;
  if FRender.Available and (FRender.Argb32Format <> 0) then
  begin
    for I := 0 to High(ANames) do
    begin
      Path := FindCursorFile(ANames[I]);
      if Path <> '' then
      begin
        Result := LoadCursor(ANames[I]);
        if Result <> 0 then Exit;
      end;
    end;
  end;
  Result := LoadGlyphCursor(FallbackGlyphCodeForName(ANames[0]));
end;

end.
