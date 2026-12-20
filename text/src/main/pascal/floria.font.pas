unit Floria.Font;

// Floria.Font
// ===========
// First-party pure Object Pascal font engine and glyph cache manager via Floria.Font.Engine.
// Supports DPI scaling, stem darkening (gamma correction), system font detection,
// fontconfig matching, and fallback font chaining (e.g. CJK glyph fallback).


interface

uses
  SysUtils, Classes, StrUtils, Math, Generics.Collections,
  Floria.DynLib,
  Floria.Unicode.BiDi,
  Floria.Font.Engine;

const
  FT_LAYOUT_CACHE_BUCKETS = 64;
  FT_LAYOUT_CACHE_WAYS    = 4;
  FT_LAYOUT_CACHE_SLOTS   = FT_LAYOUT_CACHE_BUCKETS * FT_LAYOUT_CACHE_WAYS;

type
  TFloriaLayoutCluster = record
    VisualLeft   : Float64;
    VisualRight  : Float64;
    LogicalStart : Int32;
    LogicalEnd   : Int32;
    Direction    : TFloriaBiDiDirection;
  end;
  TFloriaLayoutClusterArray = array of TFloriaLayoutCluster;

  TFloriaTextLayout = record
    TotalWidth  : Float64;
    VisualText  : string;
    DetectedDir : TFloriaBiDiDirection;
    CharCount   : Int32;
    Clusters    : TFloriaLayoutClusterArray;
  end;

  TFloriaTextSpan = record
    Left  : Float64;
    Right : Float64;
  end;
  TFloriaTextSpanArray = array of TFloriaTextSpan;

  TFloriaTextLayoutCacheSlot = record
    Valid   : Boolean;
    Hash    : UInt32;
    BaseDir : TFloriaBiDiBaseDir;
    Text    : string;
    Layout  : TFloriaTextLayout;
    Stamp   : UInt64;
  end;

  // TFloriaFont: Encapsulates a loaded font with metrics and glyph cache
  TFloriaFont = class
  private
    FFamilyName  : string;
    FSize        : Float64;   // Font size in points (pt)
    FDPI         : Float64;   // Monitor DPI
    FGamma       : Float64;   // Stem gamma factor for glyph rasterizer
    FBold        : Boolean;
    FItalic      : Boolean;
    FFontPath    : string;
    FFaceIndex   : UInt32;
    FFontDesc    : string;
    FFreeType    : TFloriaFreeTypeFont;
    FLoaded          : Boolean;
    FAscent          : Float64;   // In device pixels
    FDescent         : Float64;   // In device pixels
    FHeight          : Float64;   // In device pixels
    FFallbackFont    : TFloriaFont;
    FFallbackIndex   : Int32;
    FDynamicLatinFont: TFloriaFont;
    FLayoutCache     : array[0..FT_LAYOUT_CACHE_SLOTS - 1] of TFloriaTextLayoutCacheSlot;
    FLayoutCacheClock: UInt64;
    procedure LoadFont();
    procedure SetGamma(AValue: Float64);
    function GetFallbackFont(): TFloriaFont;
    function GetDynamicLatinFont(): TFloriaFont;
    function MeasureClusterAdvance(const AClusterText: string; ATargetH: Int32;
                                   var APrevEngine: TFloriaFreeTypeFont;
                                   var APrevGlyphIdx: UInt32;
                                   var AFirst: Boolean;
                                   var AX, AY: Float64): Float64;
    function ComputeTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir): TFloriaTextLayout;
  public
    constructor Create(const AFamily: string; ASize: Float64; ABold, AItalic: Boolean;
                       const APath: string; AFaceIndex: UInt32 = 0; ADPI: Float64 = 96.0; AGamma: Float64 = 0.75);
    destructor Destroy(); override;

    procedure ClearLayoutCache();
    function GetTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir = fbbAuto): TFloriaTextLayout;
    function GetTextWidth(const AText: string): Float64;
    function ResolveGlyph(const ACharCode: UInt32; out AOwnerEngine: TFloriaFreeTypeFont): PFloriaCachedGlyph;
    function FreeTypeFont(): TFloriaFreeTypeFont; inline;

    property FamilyName      : string       read FFamilyName;
    property Size            : Float64       read FSize;
    property DPI             : Float64       read FDPI;
    property Gamma           : Float64       read FGamma write SetGamma;
    property Bold            : Boolean      read FBold;
    property Italic          : Boolean      read FItalic;
    property FontPath        : string       read FFontPath;
    property FaceIndex       : UInt32     read FFaceIndex;
    property FontDesc        : string       read FFontDesc;
    property Loaded          : Boolean      read FLoaded;
    property Ascent          : Float64       read FAscent;
    property Descent         : Float64       read FDescent;
    property Height          : Float64       read FHeight;
    property FallbackFont    : TFloriaFont  read GetFallbackFont write FFallbackFont;
    property FallbackIndex   : Int32      read FFallbackIndex write FFallbackIndex;
    property DynamicLatinFont: TFloriaFont  read GetDynamicLatinFont;
  end;

  // TFloriaFontManager: Centralized font management, DPI scaling, and persistent cache
  TFloriaFontManager = class
  private
    FCache                   : TList<TFloriaFont>;
    FDefaultFontDesc         : string;
    FSystemFont              : TFloriaFont;
    FScreenDPI               : Float64;
    FFontGamma               : Float64;
    FDynamicLatinSwap        : Boolean;
    FFallbackFamilies        : TStringList;
    FResolvedFiles           : TDictionary<string, string>;
    function DetectScreenDPI(): Float64;
    function DetectSystemFontDesc(): string;
    function DetectFallbackFontFamily(): string;
    function DetectSymbolFallbackFontFamily(): string;
    function ResolveFontFile(const AFamily: string; ABold, AItalic: Boolean; out AFaceIndex: UInt32): string;
    function BuildCanonicalDesc(const AFamily: string; ASize: Float64; ABold, AItalic: Boolean; AFaceIndex: UInt32): string;
    procedure ParseFontDesc(ADesc: string; out AFamily: string; out ASize: Float64; out ABold, AItalic: Boolean);
    procedure SetScreenDPI(AValue: Float64);
    procedure SetFontGamma(AValue: Float64);
    procedure AddFallbackIfAvailable(const AFamily: string);
    procedure InitFallbackFamilies();
    function GetFallbackFontFamily(): string;
    procedure SetFallbackFontFamily(const AValue: string);
    function GetSymbolFallbackFontFamily(): string;
    procedure SetSymbolFallbackFontFamily(const AValue: string);
  public
    constructor Create();
    destructor Destroy(); override;

    function GetFont(const AFontDesc: string): TFloriaFont;
    function GetSystemFont(): TFloriaFont;
    function GetFallbackFont(ASize: Float64): TFloriaFont;
    function GetSymbolFallbackFont(ASize: Float64): TFloriaFont;
    function FallbackFontCount(): Int32;
    function GetFallbackFontAt(AIndex: Int32; ASize: Float64): TFloriaFont;
    function IndexOfFallbackFamily(const AFamily: string): Int32;
    procedure SetSystemFontDesc(const AFontDesc: string);

    property SystemFont              : TFloriaFont read GetSystemFont;
    property DefaultFontDesc         : string      read FDefaultFontDesc write SetSystemFontDesc;
    property ScreenDPI               : Float64      read FScreenDPI write SetScreenDPI;
    property FontGamma               : Float64      read FFontGamma write SetFontGamma;
    property DynamicLatinSwap        : Boolean     read FDynamicLatinSwap write FDynamicLatinSwap;
    property FallbackFontFamily      : string      read GetFallbackFontFamily write SetFallbackFontFamily;
    property SymbolFallbackFontFamily: string      read GetSymbolFallbackFontFamily write SetSymbolFallbackFontFamily;
  end;

  // Backward-compatibility aliases
  TFtFont = TFloriaFont;
  TFtFontManager = TFloriaFontManager;

function FloriaSlicePChar(const ABase, AEnd: PChar): string;
function UTF8CharToUnicode(p: PChar; out CharLen: Int32): UInt32;
function FloriaUTF8CharCount(const AText: string): Int32;
function FloriaUTF8CharIdxToByteOffset(const AText: string; ACharIdx: Int32): Int32; // 1-based byte offset
function FloriaUTF8ByteOffsetToCharIdx(const AText: string; AByteOffset0: Int32): Int32; // 0-based byte -> 0-based char
function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Float64; out AUpstream: Boolean): Int32; overload;
function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Float64): Int32; overload;
function FloriaLayoutGetCaretX(const ALayout: TFloriaTextLayout; ACursorPos: Int32; AUpstream: Boolean = False): Float64;
procedure FloriaLayoutVisualStep(const ALayout: TFloriaTextLayout; ACursorPos: Int32; AUpstream: Boolean;
                                 ADirDelta: Int32; out ANewPos: Int32; out ANewUpstream: Boolean);
function FloriaLayoutStepClusterPos(const ALayout: TFloriaTextLayout; ACursorPos: Int32; AForward: Boolean): Int32;
function FloriaLayoutGetSelectionSpans(const ALayout: TFloriaTextLayout; ASelStart, ASelEnd: Int32): TFloriaTextSpanArray;

function FloriaFontManager(): TFloriaFontManager;
function FloriaGetSystemFont(): TFloriaFont;
function FloriaGetFallbackFont(ASize: Float64): TFloriaFont;
function FloriaGetSymbolFallbackFont(ASize: Float64): TFloriaFont;
function FloriaGetScreenDPI(): Float64;
procedure FloriaSetScreenDPI(ADPI: Float64);
function FloriaGetFontGamma(): Float64;
procedure FloriaSetFontGamma(AGamma: Float64);

// Backward-compatibility alias functions
function FtFontManager(): TFtFontManager;
function FtGetSystemFont(): TFtFont;
function FtGetFallbackFont(ASize: Float64): TFtFont;
function FtGetSymbolFallbackFont(ASize: Float64): TFtFont;
function FtGetScreenDPI(): Float64;
procedure FtSetScreenDPI(ADPI: Float64);
function FtGetFontGamma(): Float64;
procedure FtSetFontGamma(AGamma: Float64);

implementation

uses
  Floria.Image.Core,
  Floria.Text.Emoji;

var
  uFontManager: TFloriaFontManager = nil;

function FloriaSlicePChar(const ABase, AEnd: PChar): string;
var
  PB: PByte;
  I, N: Int32;
begin
  Result := '';
  if (ABase = nil) or (AEnd = nil) then Exit;
  N := Int32(PByte(AEnd) - PByte(ABase));
  if N <= 0 then Exit;
  PB := PByte(ABase);
  for I := 0 to N - 1 do
    Result := Result + Chr((PB + I)^);
end;

function UTF8CharToUnicode(p: PChar; out CharLen: Int32): UInt32;
var
  PB: PByte;
  B0, B1, B2, B3: Byte;
begin
  if p = nil then
  begin
    CharLen := 0;
    Exit(0);
  end;
  PB := PByte(p);
  B0 := PB^;
  if B0 < %11000000 then
  begin
    Result := B0;
    CharLen := 1;
    Exit;
  end
  else if ((B0 and %11100000) = %11000000) then
  begin
    B1 := (PB + 1)^;
    if (B1 and %11000000) = %10000000 then
    begin
      Result := ((B0 and %00011111) shl 6) or (B1 and %00111111);
      CharLen := 2;
      Exit;
    end;
  end
  else if ((B0 and %11110000) = %11100000) then
  begin
    B1 := (PB + 1)^;
    B2 := (PB + 2)^;
    if ((B1 and %11000000) = %10000000) and
       ((B2 and %11000000) = %10000000) then
    begin
      Result := ((B0 and %00001111) shl 12) or
                ((B1 and %00111111) shl 6) or
                (B2 and %00111111);
      CharLen := 3;
      Exit;
    end;
  end
  else if ((B0 and %11111000) = %11110000) then
  begin
    B1 := (PB + 1)^;
    B2 := (PB + 2)^;
    B3 := (PB + 3)^;
    if ((B1 and %11000000) = %10000000) and
       ((B2 and %11000000) = %10000000) and
       ((B3 and %11000000) = %10000000) then
    begin
      Result := ((B0 and %00000111) shl 18) or
                ((B1 and %00111111) shl 12) or
                ((B2 and %00111111) shl 6) or
                (B3 and %00111111);
      CharLen := 4;
      Exit;
    end;
  end;
  Result := B0;
  CharLen := 1;
end;

function FindLastChar(const S: string; Ch: Byte): Int32;
var
  i: Int32;
begin
  for i := Length(S) - 1 downto 0 do
    if S[i] = Ch then Exit(i);
  Result := -1;
end;

// ============================================================================
// TFloriaFont
// ============================================================================

constructor TFloriaFont.Create(const AFamily: string; ASize: Float64; ABold, AItalic: Boolean;
                              const APath: string; AFaceIndex: UInt32 = 0; ADPI: Float64 = 96.0; AGamma: Float64 = 0.75);
var
  px: Float64;
begin
  inherited Create();
  FFamilyName := AFamily;
  FSize := ASize;
  FDPI := ADPI;
  FGamma := AGamma;
  FBold := ABold;
  FItalic := AItalic;
  FFontPath := APath;
  FFaceIndex := AFaceIndex;
  FFallbackFont := nil;
  FFallbackIndex := -1;
  FDynamicLatinFont := nil;
  FLoaded := False;
  FLayoutCacheClock := 0;

  px := FSize * (FDPI / 72.0);
  FAscent := px * 0.8;
  FDescent := px * 0.2;
  FHeight := px;

  FFreeType := TFloriaFreeTypeFont.Create();
  ClearLayoutCache();

  if FFontPath <> '' then
    LoadFont();
end;

destructor TFloriaFont.Destroy();
begin
  ClearLayoutCache();
  FFreeType := nil;
  inherited Destroy();
end;

procedure TFloriaFont.ClearLayoutCache();
var
  I: Int32;
begin
  for I := 0 to FT_LAYOUT_CACHE_SLOTS - 1 do
  begin
    FLayoutCache[I].Valid := False;
    FLayoutCache[I].Text := '';
    FLayoutCache[I].Layout.VisualText := '';
    SetLength(FLayoutCache[I].Layout.Clusters, 0);
  end;
end;

procedure TFloriaFont.LoadFont();
var
  pixelHeight: Float64;
begin
  if not FileExists(FFontPath) then Exit;

  pixelHeight := FSize * (FDPI / 72.0);
  FLoaded := FFreeType.LoadFont(FFontPath, FFaceIndex, pixelHeight, FGamma, True);
  if FLoaded then
  begin
    FAscent := FFreeType.Ascender;
    FDescent := FFreeType.Descent;
    FHeight := FFreeType.Height;
  end;
end;

procedure TFloriaFont.SetGamma(AValue: Float64);
begin
  if (AValue <= 0.0) or (Abs(FGamma - AValue) < 0.001) then Exit;
  FGamma := AValue;
  if FLoaded then
  begin
    FFreeType.SetGamma(FGamma);
    ClearLayoutCache();
  end;
end;

function TFloriaFont.GetFallbackFont(): TFloriaFont;
var
  mgr: TFloriaFontManager;
  nextIdx: Int32;
begin
  if Assigned(FFallbackFont) then
    Exit(FFallbackFont);

  mgr := FloriaFontManager();
  if FFallbackIndex >= 0 then
  begin
    nextIdx := FFallbackIndex + 1;
    if nextIdx < mgr.FallbackFontCount() then
      FFallbackFont := mgr.GetFallbackFontAt(nextIdx, FSize)
    else
      FFallbackFont := nil;
  end
  else
  begin
    // Check if this font family matches one of the fallback families
    nextIdx := mgr.IndexOfFallbackFamily(FFamilyName);
    if nextIdx >= 0 then
    begin
      Inc(nextIdx);
      if nextIdx < mgr.FallbackFontCount() then
        FFallbackFont := mgr.GetFallbackFontAt(nextIdx, FSize)
      else
        FFallbackFont := nil;
    end
    else
      FFallbackFont := mgr.GetFallbackFontAt(0, FSize);
  end;

  Result := FFallbackFont;
end;

function TFloriaFont.GetDynamicLatinFont(): TFloriaFont;
var
  mgr: TFloriaFontManager;
  sysFont: TFloriaFont;
  famLower: string;
  isScript: Boolean;
begin
  if Assigned(FDynamicLatinFont) then
    Exit(FDynamicLatinFont);

  mgr := FloriaFontManager();
  if not mgr.DynamicLatinSwap then
    Exit(nil);

  sysFont := mgr.GetSystemFont();
  if not Assigned(sysFont) or not sysFont.Loaded then
    Exit(nil);

  // If this font itself IS the system font (e.g. Ubuntu), no swap needed
  if SameText(FFamilyName, sysFont.FamilyName) then
    Exit(nil);

  famLower := LowerCase(FFamilyName);
  isScript := (Pos('cjk', famLower) >= 0) or
              (Pos('thai', famLower) >= 0) or
              (Pos('arabic', famLower) >= 0) or
              (Pos('devanagari', famLower) >= 0) or
              (Pos('hebrew', famLower) >= 0) or
              (Pos('korean', famLower) >= 0) or
              (Pos('japanese', famLower) >= 0) or
              (Pos('chinese', famLower) >= 0) or
              (Pos('hangul', famLower) >= 0) or
              (Pos('bengali', famLower) >= 0) or
              (Pos('tamil', famLower) >= 0) or
              (Pos('telugu', famLower) >= 0) or
              (Pos('gujarati', famLower) >= 0) or
              (Pos('kannada', famLower) >= 0) or
              (Pos('malayalam', famLower) >= 0) or
              (Pos('myanmar', famLower) >= 0) or
              (Pos('khmer', famLower) >= 0) or
              (Pos('sinhala', famLower) >= 0) or
              (Pos('gurmukhi', famLower) >= 0) or
              (Pos('takao', famLower) >= 0) or
              (Pos('droid sans fallback', famLower) >= 0);

  if isScript then
  begin
    // Resolve system font at the exact size and style of this font
    FDynamicLatinFont := mgr.GetFont(mgr.BuildCanonicalDesc(sysFont.FamilyName, FSize, FBold, FItalic, 0));
    Result := FDynamicLatinFont;
  end
  else
    Result := nil;
end;

function FloriaHashTextLayoutKey(const AText: string; ABaseDir: TFloriaBiDiBaseDir): UInt32;
var
  I: Int32;
begin
  Result := 2166136261;
  for I := 0 to Length(AText) - 1 do
  begin
    Result := Result xor UInt32(AText[I]);
    Result := Result * 16777619;
  end;
  Result := Result xor UInt32(Ord(ABaseDir));
  Result := Result * 16777619;
end;

function FloriaUTF8CharCount(const AText: string): Int32;
var
  P: PChar;
  CLen: Int32;
begin
  Result := 0;
  if AText = '' then Exit;
  P := PChar(AText);
  while PByte(P)^ <> 0 do
  begin
    UTF8CharToUnicode(P, CLen);
    if CLen <= 0 then Break;
    P := PChar(PByte(P) + CLen);
    Inc(Result);
  end;
end;

function FloriaUTF8CharIdxToByteOffset(const AText: string; ACharIdx: Int32): Int32;
var
  P: PChar;
  CLen: Int32;
  CurChar, ByteOff: Int32;
begin
  if (ACharIdx <= 0) or (AText = '') then Exit(1);
  P := PChar(AText);
  CurChar := 0;
  ByteOff := 1;
  while (PByte(P)^ <> 0) and (CurChar < ACharIdx) do
  begin
    UTF8CharToUnicode(P, CLen);
    if CLen <= 0 then Break;
    P := PChar(PByte(P) + CLen);
    Inc(ByteOff, CLen);
    Inc(CurChar);
  end;
  Result := ByteOff;
end;

function FloriaUTF8ByteOffsetToCharIdx(const AText: string; AByteOffset0: Int32): Int32;
var
  P: PChar;
  CLen: Int32;
  ByteOff: Int32;
begin
  Result := 0;
  if (AByteOffset0 <= 0) or (AText = '') then Exit(0);
  P := PChar(AText);
  ByteOff := 0;
  while (PByte(P)^ <> 0) and (ByteOff < AByteOffset0) do
  begin
    UTF8CharToUnicode(P, CLen);
    if CLen <= 0 then Break;
    P := PChar(PByte(P) + CLen);
    Inc(ByteOff, CLen);
    Inc(Result);
  end;
end;

function TFloriaFont.MeasureClusterAdvance(const AClusterText: string; ATargetH: Int32;
                                           var APrevEngine: TFloriaFreeTypeFont;
                                           var APrevGlyphIdx: UInt32;
                                           var AFirst: Boolean;
                                           var AX, AY: Float64): Float64;
var
  StartX: Float64;
  Str_: PChar;
  CharLen: Int32;
  CharId: UInt32;
  Glyph: PFloriaCachedGlyph;
  CurEngine: TFloriaFreeTypeFont;
  EmojiImg: TFloriaImage;
begin
  StartX := AX;
  Str_ := PChar(AClusterText);
  while PByte(Str_)^ <> 0 do
  begin
    CharId := UTF8CharToUnicode(Str_, CharLen);
    if CharLen <= 0 then Break;
    Str_ := PChar(PByte(Str_) + CharLen);

    if FloriaEmojiEngine().HasEmoji(CharId) then
    begin
      EmojiImg := FloriaEmojiEngine().GetEmojiImage(CharId, ATargetH);
      if Assigned(EmojiImg) then
        AX := AX + EmojiImg.Width + 2.0
      else
        AX := AX + ATargetH * 1.05 + 2.0;
      AFirst := True;
      APrevEngine := nil;
      APrevGlyphIdx := 0;
      Continue;
    end;

    Glyph := ResolveGlyph(CharId, CurEngine);
    if Glyph <> nil then
    begin
      if (not AFirst) and (APrevEngine = CurEngine) and Assigned(CurEngine) then
        CurEngine.AddKerning(APrevGlyphIdx, Glyph^.GlyphIndex, AX, AY);
      AFirst := False;
      APrevEngine := CurEngine;
      APrevGlyphIdx := Glyph^.GlyphIndex;
      AX := AX + Glyph^.AdvanceX;
    end;
  end;
  Result := AX - StartX;
end;

function TFloriaFont.ComputeTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir): TFloriaTextLayout;
var
  VC: TFloriaVisualClusterArray;
  P, MarkP: PChar;
  CharLen: Int32;
  CP: UInt32;
  N, CCount, I, MaxEnd: Int32;
  X, Y, ClusterLeft, FallbackCharW: Float64;
  First: Boolean;
  PrevEngine: TFloriaFreeTypeFont;
  PrevGlyphIdx: UInt32;
  TargetH: Int32;
  HasBiDi: Boolean;
  ClusterStr: string;
  StartPos: Int32;
begin
  Result.TotalWidth := 0.0;
  Result.VisualText := '';
  Result.DetectedDir := TFloriaBiDi.DetectBaseDirection(AText, ABaseDir);
  Result.CharCount := 0;
  SetLength(Result.Clusters, 0);

  if AText = '' then Exit;

  if not FLoaded then
  begin
    FallbackCharW := (FSize * (FDPI / 72.0)) * 0.55;
    TFloriaBiDi.BuildVisualClusters(AText, ABaseDir, VC, Result.VisualText, Result.DetectedDir);
    SetLength(Result.Clusters, Length(VC));
    X := 0.0;
    MaxEnd := 0;
    for I := 0 to High(VC) do
    begin
      ClusterLeft := X;
      X := X + Length(VC[I].Text) * FallbackCharW;
      Result.Clusters[I].VisualLeft   := ClusterLeft;
      Result.Clusters[I].VisualRight  := X;
      Result.Clusters[I].LogicalStart := VC[I].LogicalStart;
      Result.Clusters[I].LogicalEnd   := VC[I].LogicalEnd;
      Result.Clusters[I].Direction    := VC[I].Direction;
      if VC[I].LogicalEnd > MaxEnd then MaxEnd := VC[I].LogicalEnd;
    end;
    Result.CharCount := MaxEnd;
    Result.TotalWidth := X;
    Exit;
  end;

  TargetH := Round(FHeight * 0.95);
  if TargetH < 8 then TargetH := 8;

  X := 0.0;
  Y := 0.0;
  First := True;
  PrevEngine := nil;
  PrevGlyphIdx := 0;

  HasBiDi := (ABaseDir = fbbRTL) or TFloriaBiDi.HasRTL(AText);
  if not HasBiDi then
  begin
    // Fast path for pure LTR strings: group base + combining marks cleanly in one pass
    Result.DetectedDir := fbdLTR;
    Result.VisualText := AText;
    SetLength(Result.Clusters, Length(AText));
    CCount := 0;
    N := 0;
    P := PChar(AText);
    while PByte(P)^ <> 0 do
    begin
      StartPos := N;
      MarkP := P;
      CP := UTF8CharToUnicode(P, CharLen);
      if CharLen <= 0 then Break;
      P := PChar(PByte(P) + CharLen);
      Inc(N);

      if not TFloriaBiDi.IsCombiningMark(CP) then
      begin
        while PByte(P)^ <> 0 do
        begin
          CP := UTF8CharToUnicode(P, CharLen);
          if (CharLen <= 0) or (not TFloriaBiDi.IsCombiningMark(CP)) then Break;
          P := PChar(PByte(P) + CharLen);
          Inc(N);
        end;
      end;

      ClusterStr := Copy(AText, Int32(PByte(MarkP) - PByte(PChar(AText))), Int32(PByte(P) - PByte(MarkP)));
      ClusterLeft := X;
      MeasureClusterAdvance(ClusterStr, TargetH, PrevEngine, PrevGlyphIdx, First, X, Y);
      if X < ClusterLeft then X := ClusterLeft;

      Result.Clusters[CCount].VisualLeft   := ClusterLeft;
      Result.Clusters[CCount].VisualRight  := X;
      Result.Clusters[CCount].LogicalStart := StartPos;
      Result.Clusters[CCount].LogicalEnd   := N;
      Result.Clusters[CCount].Direction    := fbdLTR;
      Inc(CCount);
    end;
    SetLength(Result.Clusters, CCount);
    Result.CharCount := N;
    Result.TotalWidth := X;
    Exit;
  end;

  // Mixed / RTL BiDi path
  TFloriaBiDi.BuildVisualClusters(AText, ABaseDir, VC, Result.VisualText, Result.DetectedDir);
  SetLength(Result.Clusters, Length(VC));
  MaxEnd := 0;
  for I := 0 to High(VC) do
  begin
    ClusterLeft := X;
    MeasureClusterAdvance(VC[I].Text, TargetH, PrevEngine, PrevGlyphIdx, First, X, Y);
    if X < ClusterLeft then X := ClusterLeft;

    Result.Clusters[I].VisualLeft   := ClusterLeft;
    Result.Clusters[I].VisualRight  := X;
    Result.Clusters[I].LogicalStart := VC[I].LogicalStart;
    Result.Clusters[I].LogicalEnd   := VC[I].LogicalEnd;
    Result.Clusters[I].Direction    := VC[I].Direction;
    if VC[I].LogicalEnd > MaxEnd then MaxEnd := VC[I].LogicalEnd;
  end;
  Result.CharCount := MaxEnd;
  Result.TotalWidth := X;
end;

function TFloriaFont.GetTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir): TFloriaTextLayout;
var
  H: UInt32;
  BucketBase, I, Victim: Int32;
  MinStamp: UInt64;
begin
  if AText = '' then
  begin
    Result.TotalWidth := 0.0;
    Result.VisualText := '';
    Result.DetectedDir := TFloriaBiDi.DetectBaseDirection('', ABaseDir);
    Result.CharCount := 0;
    SetLength(Result.Clusters, 0);
    Exit;
  end;

  if Length(AText) > 4096 then
    Exit(ComputeTextLayout(AText, ABaseDir));

  H := FloriaHashTextLayoutKey(AText, ABaseDir);
  BucketBase := Int32(H and (FT_LAYOUT_CACHE_BUCKETS - 1)) * FT_LAYOUT_CACHE_WAYS;
  Inc(FLayoutCacheClock);

  Victim := BucketBase;
  MinStamp := High(UInt64);
  for I := BucketBase to BucketBase + FT_LAYOUT_CACHE_WAYS - 1 do
  begin
    if FLayoutCache[I].Valid then
    begin
      if (FLayoutCache[I].Hash = H) and
         (FLayoutCache[I].BaseDir = ABaseDir) and
         (FLayoutCache[I].Text = AText) then
      begin
        FLayoutCache[I].Stamp := FLayoutCacheClock;
        Exit(FLayoutCache[I].Layout);
      end;
      if FLayoutCache[I].Stamp < MinStamp then
      begin
        MinStamp := FLayoutCache[I].Stamp;
        Victim := I;
      end;
    end
    else
    begin
      Victim := I;
      MinStamp := 0;
    end;
  end;

  Result := ComputeTextLayout(AText, ABaseDir);
  FLayoutCache[Victim].Valid   := True;
  FLayoutCache[Victim].Hash    := H;
  FLayoutCache[Victim].BaseDir := ABaseDir;
  FLayoutCache[Victim].Text    := AText;
  FLayoutCache[Victim].Layout  := Result;
  FLayoutCache[Victim].Stamp   := FLayoutCacheClock;
end;

function TFloriaFont.GetTextWidth(const AText: string): Float64;
begin
  if AText = '' then Exit(0.0);
  if not FLoaded then
    Exit(Length(AText) * (FSize * (FDPI / 72.0)) * 0.55);
  Result := GetTextLayout(AText, fbbAuto).TotalWidth;
end;

function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Float64; out AUpstream: Boolean): Int32;
var
  Lo, Hi, Mid, Count: Int32;
  C: TFloriaLayoutCluster;
begin
  Count := Length(ALayout.Clusters);
  if Count = 0 then
  begin
    AUpstream := False;
    Exit(0);
  end;

  if ARelX <= ALayout.Clusters[0].VisualLeft then
  begin
    C := ALayout.Clusters[0];
    if C.Direction = fbdRTL then
    begin
      AUpstream := True;
      Exit(C.LogicalEnd);
    end
    else
    begin
      AUpstream := False;
      Exit(C.LogicalStart);
    end;
  end;

  if ARelX >= ALayout.TotalWidth then
  begin
    C := ALayout.Clusters[Count - 1];
    if C.Direction = fbdRTL then
    begin
      AUpstream := False;
      Exit(C.LogicalStart);
    end
    else
    begin
      AUpstream := True;
      Exit(C.LogicalEnd);
    end;
  end;

  Lo := 0;
  Hi := Count - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) shr 1;
    C := ALayout.Clusters[Mid];
    if ARelX < C.VisualLeft then
      Hi := Mid - 1
    else if ARelX > C.VisualRight then
      Lo := Mid + 1
    else
    begin
      if ARelX < (C.VisualLeft + C.VisualRight) * 0.5 then
      begin
        if C.Direction = fbdRTL then
        begin
          AUpstream := True;
          Exit(C.LogicalEnd);
        end
        else
        begin
          AUpstream := False;
          Exit(C.LogicalStart);
        end;
      end
      else
      begin
        if C.Direction = fbdRTL then
        begin
          AUpstream := False;
          Exit(C.LogicalStart);
        end
        else
        begin
          AUpstream := True;
          Exit(C.LogicalEnd);
        end;
      end;
    end;
  end;

  AUpstream := True;
  Result := ALayout.CharCount;
end;

function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Float64): Int32;
var
  DummyUpstream: Boolean;
begin
  Result := FloriaLayoutHitTest(ALayout, ARelX, DummyUpstream);
end;

function FindCaretXPass(const ALayout: TFloriaTextLayout; ACursorPos: Int32;
                        AUpstream: Boolean; out AX: Float64): Boolean;
var
  I, SpanLen: Int32;
  C: TFloriaLayoutCluster;
  Frac: Float64;
begin
  for I := 0 to High(ALayout.Clusters) do
  begin
    C := ALayout.Clusters[I];
    SpanLen := C.LogicalEnd - C.LogicalStart;
    if AUpstream then
    begin
      if (ACursorPos > C.LogicalStart) and (ACursorPos <= C.LogicalEnd) then
      begin
        if (ACursorPos = C.LogicalEnd) or (SpanLen <= 1) then
        begin
          if C.Direction = fbdRTL then AX := C.VisualLeft else AX := C.VisualRight;
        end
        else
        begin
          Frac := (ACursorPos - C.LogicalStart) / SpanLen;
          if C.Direction = fbdRTL then
            AX := C.VisualRight - Frac * (C.VisualRight - C.VisualLeft)
          else
            AX := C.VisualLeft + Frac * (C.VisualRight - C.VisualLeft);
        end;
        Exit(True);
      end;
    end
    else
    begin
      if (ACursorPos >= C.LogicalStart) and (ACursorPos < C.LogicalEnd) then
      begin
        if (ACursorPos = C.LogicalStart) or (SpanLen <= 1) then
        begin
          if C.Direction = fbdRTL then AX := C.VisualRight else AX := C.VisualLeft;
        end
        else
        begin
          Frac := (ACursorPos - C.LogicalStart) / SpanLen;
          if C.Direction = fbdRTL then
            AX := C.VisualRight - Frac * (C.VisualRight - C.VisualLeft)
          else
            AX := C.VisualLeft + Frac * (C.VisualRight - C.VisualLeft);
        end;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function FloriaLayoutGetCaretX(const ALayout: TFloriaTextLayout; ACursorPos: Int32; AUpstream: Boolean): Float64;
begin
  if Length(ALayout.Clusters) = 0 then Exit(0.0);
  if ACursorPos < 0 then ACursorPos := 0;
  if ACursorPos > ALayout.CharCount then ACursorPos := ALayout.CharCount;

  if FindCaretXPass(ALayout, ACursorPos, AUpstream, Result) then Exit;
  if FindCaretXPass(ALayout, ACursorPos, not AUpstream, Result) then Exit;

  if ALayout.DetectedDir = fbdRTL then
    Result := 0.0
  else
    Result := ALayout.TotalWidth;
end;

procedure FloriaLayoutVisualStep(const ALayout: TFloriaTextLayout; ACursorPos: Int32; AUpstream: Boolean;
                                 ADirDelta: Int32; out ANewPos: Int32; out ANewUpstream: Boolean);
var
  CurX, MidX: Float64;
  I: Int32;
  C: TFloriaLayoutCluster;
begin
  ANewPos := ACursorPos;
  ANewUpstream := AUpstream;
  if Length(ALayout.Clusters) = 0 then Exit;

  CurX := FloriaLayoutGetCaretX(ALayout, ACursorPos, AUpstream);

  if ADirDelta > 0 then
  begin
    for I := 0 to High(ALayout.Clusters) do
    begin
      C := ALayout.Clusters[I];
      MidX := (C.VisualLeft + C.VisualRight) * 0.5;
      if MidX > CurX + 0.1 then
      begin
        if C.Direction = fbdRTL then
        begin
          ANewPos := C.LogicalStart;
          ANewUpstream := False;
        end
        else
        begin
          ANewPos := C.LogicalEnd;
          ANewUpstream := True;
        end;
        Exit;
      end;
    end;
  end
  else if ADirDelta < 0 then
  begin
    for I := High(ALayout.Clusters) downto 0 do
    begin
      C := ALayout.Clusters[I];
      MidX := (C.VisualLeft + C.VisualRight) * 0.5;
      if MidX < CurX - 0.1 then
      begin
        if C.Direction = fbdRTL then
        begin
          ANewPos := C.LogicalEnd;
          ANewUpstream := True;
        end
        else
        begin
          ANewPos := C.LogicalStart;
          ANewUpstream := False;
        end;
        Exit;
      end;
    end;
  end;
end;

function FloriaLayoutStepClusterPos(const ALayout: TFloriaTextLayout; ACursorPos: Int32; AForward: Boolean): Int32;
var
  I: Int32;
  C: TFloriaLayoutCluster;
begin
  if Length(ALayout.Clusters) = 0 then Exit(0);
  if AForward then
  begin
    if ACursorPos >= ALayout.CharCount then Exit(ALayout.CharCount);
    for I := 0 to High(ALayout.Clusters) do
    begin
      C := ALayout.Clusters[I];
      if (ACursorPos >= C.LogicalStart) and (ACursorPos < C.LogicalEnd) then
        Exit(C.LogicalEnd);
    end;
    Result := Math.Min(ACursorPos + 1, ALayout.CharCount);
  end
  else
  begin
    if ACursorPos <= 0 then Exit(0);
    for I := 0 to High(ALayout.Clusters) do
    begin
      C := ALayout.Clusters[I];
      if (ACursorPos > C.LogicalStart) and (ACursorPos <= C.LogicalEnd) then
        Exit(C.LogicalStart);
    end;
    Result := Math.Max(ACursorPos - 1, 0);
  end;
end;

function FloriaLayoutGetSelectionSpans(const ALayout: TFloriaTextLayout; ASelStart, ASelEnd: Int32): TFloriaTextSpanArray;
var
  Count, I, CStart, CEnd, SpanLen: Int32;
  S, E: Int32;
  C: TFloriaLayoutCluster;
  SL, SR, F1, F2, CW: Float64;
begin
  SetLength(Result, 0);
  if (ASelStart >= ASelEnd) or (Length(ALayout.Clusters) = 0) then Exit;

  SetLength(Result, Length(ALayout.Clusters));
  Count := 0;

  for I := 0 to High(ALayout.Clusters) do
  begin
    C := ALayout.Clusters[I];
    S := Math.Max(ASelStart, C.LogicalStart);
    E := Math.Min(ASelEnd, C.LogicalEnd);
    if S >= E then Continue;

    CStart := C.LogicalStart;
    CEnd := C.LogicalEnd;
    SpanLen := CEnd - CStart;
    if (S = CStart) and (E = CEnd) or (SpanLen <= 1) then
    begin
      SL := C.VisualLeft;
      SR := C.VisualRight;
    end
    else
    begin
      CW := C.VisualRight - C.VisualLeft;
      F1 := (S - CStart) / SpanLen;
      F2 := (E - CStart) / SpanLen;
      if C.Direction = fbdRTL then
      begin
        SL := C.VisualRight - F2 * CW;
        SR := C.VisualRight - F1 * CW;
      end
      else
      begin
        SL := C.VisualLeft + F1 * CW;
        SR := C.VisualLeft + F2 * CW;
      end;
    end;

    if SR <= SL then Continue;

    // Coalesce touching visual spans into one rectangle
    if (Count > 0) and (Abs(Result[Count - 1].Right - SL) < 0.05) then
      Result[Count - 1].Right := Math.Max(Result[Count - 1].Right, SR)
    else
    begin
      Result[Count].Left := SL;
      Result[Count].Right := SR;
      Inc(Count);
    end;
  end;

  SetLength(Result, Count);
end;

function TFloriaFont.ResolveGlyph(const ACharCode: UInt32; out AOwnerEngine: TFloriaFreeTypeFont): PFloriaCachedGlyph;
var
  LatinFont, Fb: TFloriaFont;
  OrigGlyph, FbGlyph, LatinGlyph: PFloriaCachedGlyph;
  Depth: Int32;
begin
  Result := nil;
  AOwnerEngine := FFreeType;
  if not FLoaded then Exit;

  if (ACharCode >= 33) and (ACharCode <= 255) then
  begin
    LatinFont := DynamicLatinFont;
    if Assigned(LatinFont) and LatinFont.Loaded then
    begin
      LatinGlyph := LatinFont.FFreeType.GetGlyph(ACharCode);
      if (LatinGlyph <> nil) and (LatinGlyph^.GlyphIndex <> 0) then
      begin
        AOwnerEngine := LatinFont.FFreeType;
        Exit(LatinGlyph);
      end;
    end;
  end;

  OrigGlyph := FFreeType.GetGlyph(ACharCode);
  if (OrigGlyph <> nil) and (OrigGlyph^.GlyphIndex <> 0) then
  begin
    AOwnerEngine := FFreeType;
    Exit(OrigGlyph);
  end;

  Fb := FallbackFont;
  Depth := 0;
  while Assigned(Fb) and Fb.Loaded and (Fb <> Self) and (Depth < 16) do
  begin
    FbGlyph := Fb.FFreeType.GetGlyph(ACharCode);
    if (FbGlyph <> nil) and (FbGlyph^.GlyphIndex <> 0) then
    begin
      AOwnerEngine := Fb.FFreeType;
      Exit(FbGlyph);
    end;
    Fb := Fb.FallbackFont;
    Inc(Depth);
  end;

  Result := OrigGlyph;
end;

function TFloriaFont.FreeTypeFont(): TFloriaFreeTypeFont;
begin
  Result := FFreeType;
end;

// ============================================================================
// TFloriaFontManager
// ============================================================================

constructor TFloriaFontManager.Create();
var
  envVal: string;
  valDbl: Float64;
begin
  inherited Create();
  FCache := TList<TFloriaFont>.Create();
  FResolvedFiles := TDictionary<string, string>.Create();
  FScreenDPI := DetectScreenDPI();
  FDefaultFontDesc := DetectSystemFontDesc();
  FSystemFont := nil;
  FFontGamma := 0.75;

  envVal := GetEnvironmentVariable('FT_FONT_GAMMA');
  if envVal <> '' then
  begin
    if TryStrToFloat(envVal, valDbl) and (valDbl > 0.05) and (valDbl < 5.0) then
      FFontGamma := valDbl;
  end;

  FDynamicLatinSwap := True;
  envVal := GetEnvironmentVariable('FT_DYNAMIC_LATIN_SWAP');
  if (envVal = '0') or SameText(envVal, 'false') or SameText(envVal, 'no') then
    FDynamicLatinSwap := False;

  InitFallbackFamilies();
end;

destructor TFloriaFontManager.Destroy();
begin
  FFallbackFamilies := nil;
  FResolvedFiles := nil;
  if Assigned(FCache) then
  begin
    FCache.Clear();
    FCache := nil;
  end;
  inherited Destroy();
end;

function TFloriaFontManager.DetectScreenDPI(): Float64;
var
  envVal: string;
  valDbl: Float64;
  outStr: string;
  lines: TList<string>;
  i, p: Int32;
  line, dpiStr: string;
begin
  Result := 96.0;

  // 1. Explicit environment overrides: FT_DPI or FT_SCALE_FACTOR
  envVal := GetEnvironmentVariable('FT_DPI');
  if envVal <> '' then
  begin
    if TryStrToFloat(envVal, valDbl) and (valDbl > 0) then Exit(valDbl);
  end;

  envVal := GetEnvironmentVariable('FT_SCALE_FACTOR');
  if envVal <> '' then
  begin
    if TryStrToFloat(envVal, valDbl) and (valDbl > 0) then Exit(96.0 * valDbl);
  end;

  envVal := GetEnvironmentVariable('GDK_SCALE');
  if envVal <> '' then
  begin
    if TryStrToFloat(envVal, valDbl) and (valDbl > 0) then Exit(96.0 * valDbl);
  end;

  envVal := GetEnvironmentVariable('QT_SCALE_FACTOR');
  if envVal <> '' then
  begin
    if TryStrToFloat(envVal, valDbl) and (valDbl > 0) then Exit(96.0 * valDbl);
  end;

  // 2. Query Xft.dpi from xrdb
  if RunCommand('xrdb', ['-query'], outStr) and (outStr <> '') then
  begin
    lines := SplitChar(outStr, 10);
    try
      for i := 0 to lines.Count - 1 do
      begin
        line := lines[i];
        p := Pos('Xft.dpi:', line);
        if p >= 0 then
        begin
          dpiStr := Trim(Copy(line, p + Length('Xft.dpi:'), Length(line)));
          if TryStrToFloat(dpiStr, valDbl) and (valDbl > 0) then
          begin
            Result := valDbl;
            Exit;
          end;
        end;
      end;
    finally
      lines := nil;
    end;
  end;
end;

procedure TFloriaFontManager.SetScreenDPI(AValue: Float64);
begin
  if AValue <= 0 then Exit;
  if Abs(FScreenDPI - AValue) < 0.1 then Exit;
  FScreenDPI := AValue;
  FCache.Clear();
  FSystemFont := nil;
end;

function TFloriaFontManager.DetectSystemFontDesc(): string;
{$IFDEF WINDOWS}
begin
  Result := 'Segoe UI-11';
end;
{$ELSE}
var
  outStr: string;
begin
  Result := '';

  // 1. Try desktop settings (MATE / GNOME / Cinnamon)
  if RunCommand('gsettings', ['get', 'org.mate.interface', 'font-name'], outStr) and (Trim(outStr) <> '') then
    Result := Trim(outStr)
  else if RunCommand('gsettings', ['get', 'org.gnome.desktop.interface', 'font-name'], outStr) and (Trim(outStr) <> '') then
    Result := Trim(outStr);

  // Strip single/double quotes if present
  if (Length(Result) >= 2) and ((Result[0] = Ord('''')) or (Result[0] = Ord('"'))) and (Result[Length(Result) - 1] = Result[0]) then
    Result := Copy(Result, 1, Length(Result) - 2);

  if Result <> '' then Exit;

  // 2. Try fontconfig default sans-serif
  if RunCommand('fc-match', ['-f', '%{family}-%{size}', 'sans-serif'], outStr) and (Trim(outStr) <> '') then
  begin
    Result := Trim(outStr);
    if Result <> '' then Exit;
  end;

  // 3. Fallback default
  Result := 'Ubuntu-11';
end;
{$ENDIF}

function TFloriaFontManager.BuildCanonicalDesc(const AFamily: string; ASize: Float64; ABold, AItalic: Boolean; AFaceIndex: UInt32): string;
begin
  Result := Format('%s-%.1f', [AFamily, ASize]);
  if AFaceIndex > 0 then Result := Result + Format(':face%d', [AFaceIndex]);
  if ABold then Result := Result + ':bold';
  if AItalic then Result := Result + ':italic';
end;

procedure TFloriaFontManager.ParseFontDesc(ADesc: string; out AFamily: string; out ASize: Float64; out ABold, AItalic: Boolean);
var
  Parts: TList<string>;
  Base: string;
  i, LastDash, LastSpace: Int32;
  Attr: string;
  SizeStr: string;
begin
  ADesc := Trim(ADesc);
  if (Length(ADesc) >= 2) and ((ADesc[0] = Ord('''')) or (ADesc[0] = Ord('"'))) and (ADesc[Length(ADesc) - 1] = ADesc[0]) then
    ADesc := Copy(ADesc, 1, Length(ADesc) - 2);

  AFamily := 'Ubuntu';
  ASize := 11.0;
  ABold := False;
  AItalic := False;

  if ADesc = '' then Exit;

  Parts := SplitChar(ADesc, Ord(':'));
  try
    if Parts.Count > 0 then
    begin
      Base := Trim(Parts[0]);
      for i := 1 to Parts.Count - 1 do
      begin
        Attr := LowerCase(Trim(Parts[i]));
        if Pos('bold', Attr) >= 0 then ABold := True;
        if Pos('italic', Attr) >= 0 then AItalic := True;
      end;

      LastDash := FindLastChar(Base, Ord('-'));
      if LastDash >= 0 then
      begin
        SizeStr := Copy(Base, LastDash + 1, Length(Base));
        if TryStrToFloat(SizeStr, ASize) then
          AFamily := Trim(Copy(Base, 0, LastDash))
        else
          AFamily := Base;
      end
      else
      begin
        LastSpace := FindLastChar(Base, Ord(' '));
        if LastSpace >= 0 then
        begin
          SizeStr := Copy(Base, LastSpace + 1, Length(Base));
          if TryStrToFloat(SizeStr, ASize) then
            AFamily := Trim(Copy(Base, 0, LastSpace))
          else
            AFamily := Base;
        end
        else
          AFamily := Base;
      end;
    end;
  finally
    Parts := nil;
  end;
end;

const
  StandardFontFiles: array[0..10] of string = (
    '/usr/share/fonts/truetype/ubuntu/Ubuntu[wdth,wght].ttf',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/truetype/takao-gothic/TakaoPGothic.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansThai-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansHebrew-Regular.ttf',
    '/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf',
    '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    '/usr/share/fonts/truetype/freefont/FreeSans.ttf'
  );

{$IFDEF WINDOWS}
function FindWindowsFontInDirs(const AFileName: string): string;
var
  winDir, localAppData, cand: string;
begin
  Result := '';
  if AFileName = '' then Exit;

  winDir := GetEnvironmentVariable('WINDIR');
  if winDir = '' then winDir := GetEnvironmentVariable('SystemRoot');
  if winDir = '' then winDir := 'C:\Windows';
  cand := IncludeTrailingPathDelimiter(winDir) + 'Fonts\' + AFileName;
  if FileExists(cand) then Exit(cand);

  localAppData := GetEnvironmentVariable('LOCALAPPDATA');
  if localAppData <> '' then
  begin
    cand := IncludeTrailingPathDelimiter(localAppData) + 'Microsoft\Windows\Fonts\' + AFileName;
    if FileExists(cand) then Exit(cand);
  end;
end;

function UnixToWinePath(const AUnixPath: string): string;
var
  i: Int32;
begin
  Result := 'Z:' + AUnixPath;
  for i := 0 to Length(Result) - 1 do
    if Result[i] = Ord('/') then
      Result[i] := Ord('\');
end;

function ResolveWindowsFontFile(const AFamily: string; ABold, AItalic: Boolean): string;
var
  lowFam, cand: string;
  i: Int32;

  function TryPair(const AReg, ABoldF, AItalF, ABoldItalF: string): string;
  begin
    Result := '';
    if ABold and AItalic and (ABoldItalF <> '') then
      Result := FindWindowsFontInDirs(ABoldItalF);
    if (Result = '') and ABold and (ABoldF <> '') then
      Result := FindWindowsFontInDirs(ABoldF);
    if (Result = '') and AItalic and (AItalF <> '') then
      Result := FindWindowsFontInDirs(AItalF);
    if (Result = '') and (AReg <> '') then
      Result := FindWindowsFontInDirs(AReg);
  end;

const
  WinFallbackFiles: array[0..8] of string = (
    'segoeui.ttf',
    'arial.ttf',
    'tahoma.ttf',
    'consola.ttf',
    'YuGothR.ttc',
    'meiryo.ttc',
    'msyh.ttc',
    'malgun.ttf',
    'seguisym.ttf'
  );
begin
  Result := '';
  if (AFamily <> '') and FileExists(AFamily) then
    Exit(AFamily);

  lowFam := LowerCase(Trim(AFamily));

  if (lowFam = 'segoe ui') or (lowFam = 'sans') or (lowFam = 'sans-serif') or (lowFam = 'ubuntu') or (lowFam = 'system') then
    Result := TryPair('segoeui.ttf', 'segoeuib.ttf', 'segoeuii.ttf', 'segoeuiz.ttf')
  else if (lowFam = 'arial') or (lowFam = 'helvetica') then
    Result := TryPair('arial.ttf', 'arialbd.ttf', 'ariali.ttf', 'arialbi.ttf')
  else if lowFam = 'tahoma' then
    Result := TryPair('tahoma.ttf', 'tahomabd.ttf', '', '')
  else if lowFam = 'verdana' then
    Result := TryPair('verdana.ttf', 'verdanab.ttf', 'verdanai.ttf', 'verdanaz.ttf')
  else if (lowFam = 'consolas') or (lowFam = 'monospace') or (lowFam = 'mono') or (lowFam = 'dejavu sans mono') then
    Result := TryPair('consola.ttf', 'consolab.ttf', 'consolai.ttf', 'consolaz.ttf')
  else if (lowFam = 'courier new') or (lowFam = 'courier') then
    Result := TryPair('cour.ttf', 'courbd.ttf', 'couri.ttf', 'courbi.ttf')
  else if (lowFam = 'georgia') or (lowFam = 'serif') then
    Result := TryPair('georgia.ttf', 'georgiab.ttf', 'georgiai.ttf', 'georgiaz.ttf')
  else if (lowFam = 'times new roman') or (lowFam = 'times') then
    Result := TryPair('times.ttf', 'timesbd.ttf', 'timesi.ttf', 'timesbi.ttf')
  else if (lowFam = 'yu gothic') or (lowFam = 'yu gothic ui') then
    Result := TryPair('YuGothR.ttc', 'YuGothB.ttc', '', '')
  else if lowFam = 'meiryo' then
    Result := TryPair('meiryo.ttc', 'meiryob.ttc', '', '')
  else if lowFam = 'microsoft yahei' then
    Result := TryPair('msyh.ttc', 'msyhbd.ttc', '', '')
  else if lowFam = 'malgun gothic' then
    Result := TryPair('malgun.ttf', 'malgunbd.ttf', '', '')
  else if lowFam = 'segoe ui symbol' then
    Result := FindWindowsFontInDirs('seguisym.ttf');

  if Result <> '' then Exit;

  // Direct filename probe in Windows Fonts directories
  if lowFam <> '' then
  begin
    cand := FindWindowsFontInDirs(AFamily + '.ttf');
    if cand <> '' then Exit(cand);
    cand := FindWindowsFontInDirs(AFamily + '.otf');
    if cand <> '' then Exit(cand);
    cand := FindWindowsFontInDirs(AFamily + '.ttc');
    if cand <> '' then Exit(cand);
  end;

  // Fallback to ubiquitous Windows fonts
  for i := Low(WinFallbackFiles) to High(WinFallbackFiles) do
  begin
    cand := FindWindowsFontInDirs(WinFallbackFiles[i]);
    if cand <> '' then Exit(cand);
  end;

  // Wine on Linux fallback: probe Linux system fonts via Z: drive
  if DirectoryExists('Z:\usr\share\fonts') then
  begin
    for i := Low(StandardFontFiles) to High(StandardFontFiles) do
    begin
      cand := UnixToWinePath(StandardFontFiles[i]);
      if FileExists(cand) then Exit(cand);
    end;
  end;
end;
{$ENDIF}

function TFloriaFontManager.ResolveFontFile(const AFamily: string; ABold, AItalic: Boolean; out AFaceIndex: UInt32): string;
var
  Pattern: string;
  outPath, filePath, idxStr: string;
  colonPos: Int32;
  valIdx: Int32;
  i: Int32;
begin
  Result := '';
  AFaceIndex := 0;
  Pattern := AFamily;
  if ABold then Pattern := Pattern + ':bold';
  if AItalic then Pattern := Pattern + ':italic';

  // Fast check in memory cache
  if Assigned(FResolvedFiles) and FResolvedFiles.TryGetValue(Pattern, outPath) and (outPath <> '') then
  begin
    colonPos := FindLastChar(outPath, Ord(':'));
    if colonPos > 1 then
    begin
      idxStr := Copy(outPath, colonPos + 1, Length(outPath));
      filePath := Copy(outPath, 0, colonPos);
      if TryStrToInt(idxStr, valIdx) and (valIdx >= 0) then
      begin
        AFaceIndex := UInt32(valIdx);
        Exit(filePath);
      end;
    end;
    Exit(outPath);
  end;

  {$IFDEF WINDOWS}
  outPath := ResolveWindowsFontFile(AFamily, ABold, AItalic);
  if (outPath <> '') and FileExists(outPath) then
  begin
    if Assigned(FResolvedFiles) then
      FResolvedFiles[Pattern] := outPath + ':0';
    Exit(outPath);
  end;
  {$ELSE}
  // Query fontconfig
  if RunCommand('fc-match', ['-f', '%{file}:%{index}', Pattern], outPath) then
  begin
    outPath := Trim(outPath);
    colonPos := FindLastChar(outPath, Ord(':'));
    if colonPos > 1 then
    begin
      idxStr := Copy(outPath, colonPos + 1, Length(outPath));
      filePath := Copy(outPath, 0, colonPos);
      if TryStrToInt(idxStr, valIdx) and (valIdx >= 0) then
      begin
        AFaceIndex := UInt32(valIdx);
        outPath := filePath;
      end;
    end;

    if (outPath <> '') and FileExists(outPath) then
    begin
      if Assigned(FResolvedFiles) then
        FResolvedFiles[Pattern] := outPath + ':' + IntToStr(AFaceIndex);
      Exit(outPath);
    end;
  end;

  // Fallback to standard directories
  for i := Low(StandardFontFiles) to High(StandardFontFiles) do
    if FileExists(StandardFontFiles[i]) then
    begin
      if Assigned(FResolvedFiles) then
        FResolvedFiles[Pattern] := StandardFontFiles[i] + ':0';
      Exit(StandardFontFiles[i]);
    end;
  {$ENDIF}
end;

function TFloriaFontManager.DetectFallbackFontFamily(): string;
{$IFDEF WINDOWS}
begin
  if FindWindowsFontInDirs('YuGothR.ttc') <> '' then Exit('Yu Gothic');
  if FindWindowsFontInDirs('meiryo.ttc') <> '' then Exit('Meiryo');
  if FindWindowsFontInDirs('msyh.ttc') <> '' then Exit('Microsoft YaHei');
  if FindWindowsFontInDirs('malgun.ttf') <> '' then Exit('Malgun Gothic');
  Result := 'Segoe UI';
end;
{$ELSE}
var
  outStr, lang: string;
  isJa, isKo, isZh: Boolean;
begin
  Result := '';
  lang := LowerCase(GetEnvironmentVariable('LC_ALL'));
  if lang = '' then lang := LowerCase(GetEnvironmentVariable('LC_MESSAGES'));
  if lang = '' then lang := LowerCase(GetEnvironmentVariable('LANG'));

  isJa := (Pos('ja', lang) >= 0) or (Pos('jp', lang) >= 0);
  isKo := (Pos('ko', lang) >= 0) or (Pos('kr', lang) >= 0);
  isZh := (Pos('zh', lang) >= 0) or (Pos('cn', lang) >= 0) or (Pos('tw', lang) >= 0) or (Pos('hk', lang) >= 0);

  if isJa then
  begin
    if RunCommand('fc-match', ['-f', '%{family}', 'Noto Sans CJK JP'], outStr) and (Trim(outStr) <> '') then
      Exit(Trim(outStr));
    if RunCommand('fc-match', ['-f', '%{family}', 'TakaoPGothic'], outStr) and (Trim(outStr) <> '') then
      Exit(Trim(outStr));
  end
  else if isKo then
  begin
    if RunCommand('fc-match', ['-f', '%{family}', 'Noto Sans CJK KR'], outStr) and (Trim(outStr) <> '') then
      Exit(Trim(outStr));
  end
  else if isZh then
  begin
    if (Pos('tw', lang) >= 0) or (Pos('hk', lang) >= 0) then
    begin
      if RunCommand('fc-match', ['-f', '%{family}', 'Noto Sans CJK TC'], outStr) and (Trim(outStr) <> '') then
        Exit(Trim(outStr));
    end
    else
    begin
      if RunCommand('fc-match', ['-f', '%{family}', 'Noto Sans CJK SC'], outStr) and (Trim(outStr) <> '') then
        Exit(Trim(outStr));
    end;
  end;

  if RunCommand('fc-match', ['-f', '%{family}', 'Noto Sans CJK JP'], outStr) and (Trim(outStr) <> '') then
    Exit(Trim(outStr));
  if RunCommand('fc-match', ['-f', '%{family}', 'Noto Sans CJK SC'], outStr) and (Trim(outStr) <> '') then
    Exit(Trim(outStr));
  if RunCommand('fc-match', ['-f', '%{family}', 'Droid Sans Fallback'], outStr) and (Trim(outStr) <> '') then
    Exit(Trim(outStr));
  if RunCommand('fc-match', ['-f', '%{family}', ':charset=4f60'], outStr) and (Trim(outStr) <> '') then
    Exit(Trim(outStr));
  Result := 'Noto Sans CJK JP';
end;
{$ENDIF}

const
  SymbolCandidateFamilies: array[0..3] of string = (
    'DejaVu Sans',
    'Noto Sans Symbols2',
    'FreeSans',
    'DejaVu Sans Condensed'
  );

function TFloriaFontManager.DetectSymbolFallbackFontFamily(): string;
{$IFDEF WINDOWS}
begin
  if FindWindowsFontInDirs('seguisym.ttf') <> '' then Exit('Segoe UI Symbol');
  Result := 'Segoe UI';
end;
{$ELSE}
var
  outStr: string;
  i: Int32;
begin
  Result := '';
  // 1. Try fontconfig match for heavy checkmark (U+2714) specifically
  if RunCommand('fc-match', ['-f', '%{family}', ':charset=2714'], outStr) and (Trim(outStr) <> '') then
    Exit(Trim(outStr));

  // 2. Try known ubiquitous Linux symbol font candidates
  for i := Low(SymbolCandidateFamilies) to High(SymbolCandidateFamilies) do
  begin
    if RunCommand('fc-match', ['-f', '%{family}', SymbolCandidateFamilies[i]], outStr) and (Trim(outStr) <> '') then
      Exit(Trim(outStr));
  end;

  // 3. Fallback default
  Result := 'DejaVu Sans';
end;
{$ENDIF}

procedure TFloriaFontManager.AddFallbackIfAvailable(const AFamily: string);
var
  dummyIdx: UInt32;
  p: string;
begin
  if not Assigned(FFallbackFamilies) or (AFamily = '') then Exit;
  if IndexOfFallbackFamily(AFamily) >= 0 then Exit;
  p := ResolveFontFile(AFamily, False, False, dummyIdx);
  if (p <> '') and FileExists(p) then
    FFallbackFamilies.Add(AFamily);
end;

procedure TFloriaFontManager.InitFallbackFamilies();
var
  lang: string;
  isJa, isKo, isZh: Boolean;
begin
  if not Assigned(FFallbackFamilies) then
    FFallbackFamilies := TStringList.Create();
  FFallbackFamilies.Clear();

  lang := LowerCase(GetEnvironmentVariable('LC_ALL'));
  if lang = '' then lang := LowerCase(GetEnvironmentVariable('LC_MESSAGES'));
  if lang = '' then lang := LowerCase(GetEnvironmentVariable('LANG'));

  isJa := (Pos('ja', lang) >= 0) or (Pos('jp', lang) >= 0);
  isKo := (Pos('ko', lang) >= 0) or (Pos('kr', lang) >= 0);
  isZh := (Pos('zh', lang) >= 0) or (Pos('cn', lang) >= 0) or (Pos('tw', lang) >= 0) or (Pos('hk', lang) >= 0);

  // 1. CJK (Chinese / Japanese / Korean ideographs & kana/hangul)
  if isJa then
  begin
    AddFallbackIfAvailable('Noto Sans CJK JP');
    AddFallbackIfAvailable('TakaoPGothic');
    AddFallbackIfAvailable('TakaoGothic');
    AddFallbackIfAvailable('Noto Sans CJK SC');
    AddFallbackIfAvailable('Noto Sans CJK TC');
    AddFallbackIfAvailable('Noto Sans CJK KR');
  end
  else if isKo then
  begin
    AddFallbackIfAvailable('Noto Sans CJK KR');
    AddFallbackIfAvailable('Noto Sans CJK JP');
    AddFallbackIfAvailable('Noto Sans CJK SC');
    AddFallbackIfAvailable('Noto Sans CJK TC');
  end
  else if isZh then
  begin
    if (Pos('tw', lang) >= 0) or (Pos('hk', lang) >= 0) then
    begin
      AddFallbackIfAvailable('Noto Sans CJK TC');
      AddFallbackIfAvailable('Noto Sans CJK HK');
      AddFallbackIfAvailable('Noto Sans CJK SC');
      AddFallbackIfAvailable('Noto Sans CJK JP');
      AddFallbackIfAvailable('Noto Sans CJK KR');
    end
    else
    begin
      AddFallbackIfAvailable('Noto Sans CJK SC');
      AddFallbackIfAvailable('Noto Sans CJK TC');
      AddFallbackIfAvailable('Noto Sans CJK JP');
      AddFallbackIfAvailable('Noto Sans CJK KR');
    end;
  end
  else
  begin
    AddFallbackIfAvailable('Noto Sans CJK JP');
    AddFallbackIfAvailable('Noto Sans CJK SC');
    AddFallbackIfAvailable('Noto Sans CJK TC');
    AddFallbackIfAvailable('Noto Sans CJK KR');
    AddFallbackIfAvailable('TakaoPGothic');
  end;
  AddFallbackIfAvailable('Droid Sans Fallback');
  if FFallbackFamilies.Count = 0 then
    FFallbackFamilies.Add(DetectFallbackFontFamily());

  // 2. Thai
  AddFallbackIfAvailable('Noto Sans Thai');
  // 3. Devanagari (Hindi, Sanskrit, Marathi)
  AddFallbackIfAvailable('Noto Sans Devanagari');
  // 4. Arabic (Arabic, Persian, Urdu)
  AddFallbackIfAvailable('Noto Sans Arabic');
  // 5. Hebrew (Hebrew, Yiddish)
  AddFallbackIfAvailable('Noto Sans Hebrew');
  // 6. Symbols, Dingbats, Checkmarks, Math
  FFallbackFamilies.Add(DetectSymbolFallbackFontFamily());
  // 7. Universal Wide Unicode
  AddFallbackIfAvailable('FreeSans');
end;

function TFloriaFontManager.GetFallbackFontFamily(): string;
begin
  if Assigned(FFallbackFamilies) and (FFallbackFamilies.Count > 0) then
    Result := FFallbackFamilies[0]
  else
    Result := 'Noto Sans CJK SC';
end;

procedure TFloriaFontManager.SetFallbackFontFamily(const AValue: string);
begin
  if Assigned(FFallbackFamilies) and (FFallbackFamilies.Count > 0) then
    FFallbackFamilies[0] := AValue;
end;

function TFloriaFontManager.GetSymbolFallbackFontFamily(): string;
begin
  if Assigned(FFallbackFamilies) and (FFallbackFamilies.Count > 5) then
    Result := FFallbackFamilies[5]
  else
    Result := 'DejaVu Sans';
end;

procedure TFloriaFontManager.SetSymbolFallbackFontFamily(const AValue: string);
begin
  if Assigned(FFallbackFamilies) and (FFallbackFamilies.Count > 5) then
    FFallbackFamilies[5] := AValue;
end;

function TFloriaFontManager.FallbackFontCount(): Int32;
begin
  if Assigned(FFallbackFamilies) then
    Result := FFallbackFamilies.Count
  else
    Result := 0;
end;

function TFloriaFontManager.GetFallbackFontAt(AIndex: Int32; ASize: Float64): TFloriaFont;
var
  Desc: string;
  F: TFloriaFont;
begin
  if not Assigned(FFallbackFamilies) or (AIndex < 0) or (AIndex >= FFallbackFamilies.Count) then
    Exit(nil);
  Desc := Format('%s-%.1f', [FFallbackFamilies[AIndex], ASize]);
  F := GetFont(Desc);
  if Assigned(F) then
    F.FFallbackIndex := AIndex;
  Result := F;
end;

function TFloriaFontManager.IndexOfFallbackFamily(const AFamily: string): Int32;
var
  i: Int32;
  famLower, candLower: string;
begin
  famLower := LowerCase(AFamily);
  if Assigned(FFallbackFamilies) and (famLower <> '') then
  begin
    for i := 0 to FFallbackFamilies.Count - 1 do
    begin
      candLower := LowerCase(FFallbackFamilies[i]);
      if (famLower = candLower) or (Pos(candLower, famLower) >= 0) then
        Exit(i);
    end;
  end;
  Result := -1;
end;

function TFloriaFontManager.GetFallbackFont(ASize: Float64): TFloriaFont;
begin
  Result := GetFallbackFontAt(0, ASize);
end;

function TFloriaFontManager.GetSymbolFallbackFont(ASize: Float64): TFloriaFont;
begin
  Result := GetFallbackFontAt(5, ASize);
end;

function TFloriaFontManager.GetFont(const AFontDesc: string): TFloriaFont;
var
  Fam: string;
  Sz: Float64;
  B, It: Boolean;
  CanonKey: string;
  i: Int32;
  FontPath: string;
  FaceIdx: UInt32;
  NewFont: TFloriaFont;
begin
  if AFontDesc = '' then
    Exit(GetSystemFont());

  ParseFontDesc(AFontDesc, Fam, Sz, B, It);

  // 1. Fast-path cache lookup by parsed font properties (0 ms, avoids process spawns)
  for i := 0 to FCache.Count - 1 do
  begin
    NewFont := TFloriaFont(FCache[i]);
    if SameText(NewFont.FamilyName, Fam) and
       (Abs(NewFont.Size - Sz) < 0.001) and
       (NewFont.Bold = B) and
       (NewFont.Italic = It) and
       (Abs(NewFont.DPI - FScreenDPI) < 0.1) then
      Exit(NewFont);
  end;

  FontPath := ResolveFontFile(Fam, B, It, FaceIdx);
  CanonKey := BuildCanonicalDesc(Fam, Sz, B, It, FaceIdx);

  // 2. Search cache by canonical key in case family alias matched
  for i := 0 to FCache.Count - 1 do
  begin
    NewFont := TFloriaFont(FCache[i]);
    if SameText(NewFont.FontDesc, CanonKey) and (Abs(NewFont.DPI - FScreenDPI) < 0.1) then
      Exit(NewFont);
  end;

  // Resolve font path and create
  NewFont := TFloriaFont.Create(Fam, Sz, B, It, FontPath, FaceIdx, FScreenDPI, FFontGamma);
  NewFont.FFontDesc := CanonKey;
  FCache.Add(NewFont);

  Result := NewFont;
end;

procedure TFloriaFontManager.SetFontGamma(AValue: Float64);
var
  i: Int32;
begin
  if (AValue <= 0.0) or (Abs(FFontGamma - AValue) < 0.001) then Exit;
  FFontGamma := AValue;
  for i := 0 to FCache.Count - 1 do
    TFloriaFont(FCache[i]).Gamma := AValue;
end;

function TFloriaFontManager.GetSystemFont(): TFloriaFont;
begin
  if not Assigned(FSystemFont) then
    FSystemFont := GetFont(FDefaultFontDesc);
  Result := FSystemFont;
end;

procedure TFloriaFontManager.SetSystemFontDesc(const AFontDesc: string);
begin
  FDefaultFontDesc := AFontDesc;
  FSystemFont := nil; // Invalidate system font pointer to reload on next access
end;

function FloriaFontManager(): TFloriaFontManager;
begin
  if not Assigned(uFontManager) then
    uFontManager := TFloriaFontManager.Create();
  Result := uFontManager;
end;

function FloriaGetSystemFont(): TFloriaFont;
begin
  Result := FloriaFontManager().GetSystemFont();
end;

function FloriaGetScreenDPI(): Float64;
begin
  Result := FloriaFontManager().ScreenDPI;
end;

procedure FloriaSetScreenDPI(ADPI: Float64);
begin
  FloriaFontManager().ScreenDPI := ADPI;
end;

function FloriaGetFontGamma(): Float64;
begin
  Result := FloriaFontManager().FontGamma;
end;

procedure FloriaSetFontGamma(AGamma: Float64);
begin
  FloriaFontManager().FontGamma := AGamma;
end;

function FloriaGetFallbackFont(ASize: Float64): TFloriaFont;
begin
  Result := FloriaFontManager().GetFallbackFont(ASize);
end;

function FloriaGetSymbolFallbackFont(ASize: Float64): TFloriaFont;
begin
  Result := FloriaFontManager().GetSymbolFallbackFont(ASize);
end;

// Backward-compatibility wrappers
function FtFontManager(): TFtFontManager;
begin
  Result := FloriaFontManager();
end;

function FtGetSystemFont(): TFtFont;
begin
  Result := FloriaGetSystemFont();
end;

function FtGetFallbackFont(ASize: Float64): TFtFont;
begin
  Result := FloriaGetFallbackFont(ASize);
end;

function FtGetSymbolFallbackFont(ASize: Float64): TFtFont;
begin
  Result := FloriaGetSymbolFallbackFont(ASize);
end;

function FtGetScreenDPI(): Float64;
begin
  Result := FloriaGetScreenDPI();
end;

procedure FtSetScreenDPI(ADPI: Float64);
begin
  FloriaSetScreenDPI(ADPI);
end;

function FtGetFontGamma(): Float64;
begin
  Result := FloriaGetFontGamma();
end;

procedure FtSetFontGamma(AGamma: Float64);
begin
  FloriaSetFontGamma(AGamma);
end;

finalization
  uFontManager := nil;

end.
