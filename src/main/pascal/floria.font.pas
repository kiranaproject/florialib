unit Floria.Font;

// Floria.Font
// ===========
// FreeType font engine and cache manager built on top of AggPas
// (agg_font_freetype, agg_font_cache_manager).
// Supports DPI scaling, stem darkening (gamma correction), system font detection,
// fontconfig matching, and fallback font chaining (e.g. CJK glyph fallback).

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Process, Math,
  agg_gamma_functions,
  agg_font_freetype,
  agg_font_cache_manager,
  Floria.Unicode.BiDi;

const
  FT_LAYOUT_CACHE_BUCKETS = 64;
  FT_LAYOUT_CACHE_WAYS    = 4;
  FT_LAYOUT_CACHE_SLOTS   = FT_LAYOUT_CACHE_BUCKETS * FT_LAYOUT_CACHE_WAYS;

type
  // Forward declarations
  TFloriaFont = class;
  TFloriaFontManager = class;

  TFloriaLayoutCluster = record
    VisualLeft   : Double;
    VisualRight  : Double;
    LogicalStart : Integer;
    LogicalEnd   : Integer;
    Direction    : TFloriaBiDiDirection;
  end;
  TFloriaLayoutClusterArray = array of TFloriaLayoutCluster;

  TFloriaTextLayout = record
    TotalWidth  : Double;
    VisualText  : string;
    DetectedDir : TFloriaBiDiDirection;
    CharCount   : Integer;
    Clusters    : TFloriaLayoutClusterArray;
  end;

  TFloriaTextSpan = record
    Left  : Double;
    Right : Double;
  end;
  TFloriaTextSpanArray = array of TFloriaTextSpan;

  TFloriaTextLayoutCacheSlot = record
    Valid   : Boolean;
    Hash    : Cardinal;
    BaseDir : TFloriaBiDiBaseDir;
    Text    : string;
    Layout  : TFloriaTextLayout;
    Stamp   : QWord;
  end;

  // TFloriaFont: Encapsulates a loaded FreeType font with metrics and cache
  TFloriaFont = class
  private
    FFamilyName  : string;
    FSize        : Double;   // Font size in points (pt)
    FDPI         : Double;   // Monitor DPI
    FGamma       : Double;   // Stem gamma factor for FreeType rasterizer
    FBold        : Boolean;
    FItalic      : Boolean;
    FFontPath    : string;
    FFaceIndex   : Cardinal;
    FFontDesc    : string;
    FGamPower    : gamma_power;
    FEngine      : font_engine_freetype_int32;
    FCacheManager: font_cache_manager;
    FLoaded          : Boolean;
    FAscent          : Double;   // In device pixels
    FDescent         : Double;   // In device pixels
    FHeight          : Double;   // In device pixels
    FFallbackFont    : TFloriaFont;
    FFallbackIndex   : Integer;
    FDynamicLatinFont: TFloriaFont;
    FLayoutCache     : array[0..FT_LAYOUT_CACHE_SLOTS - 1] of TFloriaTextLayoutCacheSlot;
    FLayoutCacheClock: QWord;
    procedure LoadFont();
    procedure SetGamma(AValue: Double);
    function GetFallbackFont(): TFloriaFont;
    function GetDynamicLatinFont(): TFloriaFont;
    function MeasureClusterAdvance(const AClusterText: string; ATargetH: Integer;
                                   ALatinCM: font_cache_manager_ptr;
                                   var APrevCM: font_cache_manager_ptr;
                                   var AFirst: Boolean;
                                   var AX, AY: Double): Double;
    function ComputeTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir): TFloriaTextLayout;
  public
    constructor Create(const AFamily: string; ASize: Double; ABold, AItalic: Boolean;
                       const APath: string; AFaceIndex: Cardinal = 0; ADPI: Double = 96.0; AGamma: Double = 0.75);
    destructor Destroy(); override;

    procedure ClearLayoutCache();
    function GetTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir = fbbAuto): TFloriaTextLayout;
    function GetTextWidth(const AText: string): Double;
    function CacheManagerPtr(): font_cache_manager_ptr;

    property FamilyName      : string       read FFamilyName;
    property Size            : Double       read FSize;
    property DPI             : Double       read FDPI;
    property Gamma           : Double       read FGamma write SetGamma;
    property Bold            : Boolean      read FBold;
    property Italic          : Boolean      read FItalic;
    property FontPath        : string       read FFontPath;
    property FaceIndex       : Cardinal     read FFaceIndex;
    property FontDesc        : string       read FFontDesc;
    property Loaded          : Boolean      read FLoaded;
    property Ascent          : Double       read FAscent;
    property Descent         : Double       read FDescent;
    property Height          : Double       read FHeight;
    property FallbackFont    : TFloriaFont  read GetFallbackFont write FFallbackFont;
    property FallbackIndex   : Integer      read FFallbackIndex write FFallbackIndex;
    property DynamicLatinFont: TFloriaFont  read GetDynamicLatinFont;
  end;

  // TFloriaFontManager: Centralized font management, DPI scaling, and persistent cache
  TFloriaFontManager = class
  private
    FCache                   : TFPList;
    FDefaultFontDesc         : string;
    FSystemFont              : TFloriaFont;
    FScreenDPI               : Double;
    FFontGamma               : Double;
    FDynamicLatinSwap        : Boolean;
    FFallbackFamilies        : TStringList;
    FResolvedFiles           : TStringList;
    function DetectScreenDPI(): Double;
    function DetectSystemFontDesc(): string;
    function DetectFallbackFontFamily(): string;
    function DetectSymbolFallbackFontFamily(): string;
    function ResolveFontFile(const AFamily: string; ABold, AItalic: Boolean; out AFaceIndex: Cardinal): string;
    function BuildCanonicalDesc(const AFamily: string; ASize: Double; ABold, AItalic: Boolean; AFaceIndex: Cardinal): string;
    procedure ParseFontDesc(ADesc: string; out AFamily: string; out ASize: Double; out ABold, AItalic: Boolean);
    procedure SetScreenDPI(AValue: Double);
    procedure SetFontGamma(AValue: Double);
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
    function GetFallbackFont(ASize: Double): TFloriaFont;
    function GetSymbolFallbackFont(ASize: Double): TFloriaFont;
    function FallbackFontCount(): Integer;
    function GetFallbackFontAt(AIndex: Integer; ASize: Double): TFloriaFont;
    function IndexOfFallbackFamily(const AFamily: string): Integer;
    procedure SetSystemFontDesc(const AFontDesc: string);

    property SystemFont              : TFloriaFont read GetSystemFont;
    property DefaultFontDesc         : string      read FDefaultFontDesc write SetSystemFontDesc;
    property ScreenDPI               : Double      read FScreenDPI write SetScreenDPI;
    property FontGamma               : Double      read FFontGamma write SetFontGamma;
    property DynamicLatinSwap        : Boolean     read FDynamicLatinSwap write FDynamicLatinSwap;
    property FallbackFontFamily      : string      read GetFallbackFontFamily write SetFallbackFontFamily;
    property SymbolFallbackFontFamily: string      read GetSymbolFallbackFontFamily write SetSymbolFallbackFontFamily;
  end;

  // Backward-compatibility aliases
  TFtFont = TFloriaFont;
  TFtFontManager = TFloriaFontManager;

function UTF8CharToUnicode(p: PChar; out CharLen: LongInt): Cardinal;
function FloriaUTF8CharCount(const AText: string): Integer;
function FloriaUTF8CharIdxToByteOffset(const AText: string; ACharIdx: Integer): Integer; // 1-based byte offset
function FloriaUTF8ByteOffsetToCharIdx(const AText: string; AByteOffset0: Integer): Integer; // 0-based byte -> 0-based char
function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Double; out AUpstream: Boolean): Integer; overload;
function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Double): Integer; overload;
function FloriaLayoutGetCaretX(const ALayout: TFloriaTextLayout; ACursorPos: Integer; AUpstream: Boolean = False): Double;
procedure FloriaLayoutVisualStep(const ALayout: TFloriaTextLayout; ACursorPos: Integer; AUpstream: Boolean;
                                 ADirDelta: Integer; out ANewPos: Integer; out ANewUpstream: Boolean);
function FloriaLayoutStepClusterPos(const ALayout: TFloriaTextLayout; ACursorPos: Integer; AForward: Boolean): Integer;
function FloriaLayoutGetSelectionSpans(const ALayout: TFloriaTextLayout; ASelStart, ASelEnd: Integer): TFloriaTextSpanArray;

function FloriaFontManager(): TFloriaFontManager;
function FloriaGetSystemFont(): TFloriaFont;
function FloriaGetFallbackFont(ASize: Double): TFloriaFont;
function FloriaGetSymbolFallbackFont(ASize: Double): TFloriaFont;
function FloriaGetScreenDPI(): Double;
procedure FloriaSetScreenDPI(ADPI: Double);
function FloriaGetFontGamma(): Double;
procedure FloriaSetFontGamma(AGamma: Double);

// Backward-compatibility alias functions
function FtFontManager(): TFtFontManager;
function FtGetSystemFont(): TFtFont;
function FtGetFallbackFont(ASize: Double): TFtFont;
function FtGetSymbolFallbackFont(ASize: Double): TFtFont;
function FtGetScreenDPI(): Double;
procedure FtSetScreenDPI(ADPI: Double);
function FtGetFontGamma(): Double;
procedure FtSetFontGamma(AGamma: Double);

implementation

uses
  Floria.Image.Core,
  Floria.Text.Emoji;

var
  uFontManager: TFloriaFontManager = nil;

function UTF8CharToUnicode(p: PChar; out CharLen: LongInt): Cardinal;
begin
  if p = nil then
  begin
    CharLen := 0;
    Exit(0);
  end;
  if Ord(p^) < %11000000 then
  begin
    Result := Ord(p^);
    CharLen := 1;
    Exit;
  end
  else if ((Ord(p^) and %11100000) = %11000000) then
  begin
    if (Ord(p[1]) and %11000000) = %10000000 then
    begin
      Result := ((Ord(p^) and %00011111) shl 6) or (Ord(p[1]) and %00111111);
      CharLen := 2;
      Exit;
    end;
  end
  else if ((Ord(p^) and %11110000) = %11100000) then
  begin
    if ((Ord(p[1]) and %11000000) = %10000000) and
       ((Ord(p[2]) and %11000000) = %10000000) then
    begin
      Result := ((Ord(p^) and %00001111) shl 12) or
                ((Ord(p[1]) and %00111111) shl 6) or
                (Ord(p[2]) and %00111111);
      CharLen := 3;
      Exit;
    end;
  end
  else if ((Ord(p^) and %11111000) = %11110000) then
  begin
    if ((Ord(p[1]) and %11000000) = %10000000) and
       ((Ord(p[2]) and %11000000) = %10000000) and
       ((Ord(p[3]) and %11000000) = %10000000) then
    begin
      Result := ((Ord(p^) and %00000111) shl 18) or
                ((Ord(p[1]) and %00111111) shl 12) or
                ((Ord(p[2]) and %00111111) shl 6) or
                (Ord(p[3]) and %00111111);
      CharLen := 4;
      Exit;
    end;
  end;
  Result := Ord(p^);
  CharLen := 1;
end;

function FindLastChar(const S: string; Ch: Char): Integer;
var
  i: Integer;
begin
  for i := Length(S) downto 1 do
    if S[i] = Ch then Exit(i);
  Result := 0;
end;

// ============================================================================
// TFloriaFont
// ============================================================================

constructor TFloriaFont.Create(const AFamily: string; ASize: Double; ABold, AItalic: Boolean;
                              const APath: string; AFaceIndex: Cardinal = 0; ADPI: Double = 96.0; AGamma: Double = 0.75);
var
  px: Double;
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

  FEngine.Construct();
  FCacheManager.Construct(@FEngine);
  ClearLayoutCache();

  if FFontPath <> '' then
    LoadFont();
end;

destructor TFloriaFont.Destroy();
begin
  ClearLayoutCache();
  FCacheManager.Destruct();
  FEngine.Destruct();
  inherited Destroy();
end;

procedure TFloriaFont.ClearLayoutCache();
var
  I: Integer;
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
  pixelHeight: Double;
begin
  if not FileExists(FFontPath) then Exit;

  FLoaded := FEngine.load_font(PChar(FFontPath), FFaceIndex, glyph_ren_agg_gray8);
  if FLoaded then
  begin
    // Convert point size (pt) to device pixel height based on screen DPI
    pixelHeight := FSize * (FDPI / 72.0);
    FEngine.height_(pixelHeight);
    FEngine.flip_y_(True);
    FEngine.hinting_(True);

    // Stem darkening / gamma correction for solid font strokes matching desktop standards
    if FGamma > 0.0 then
    begin
      FGamPower.Construct(FGamma);
      FEngine.gamma_(@FGamPower);
    end;

    FAscent := FEngine._ascender();
    FDescent := Abs(FEngine._descender());
    FHeight := FEngine._height();
  end;
end;

procedure TFloriaFont.SetGamma(AValue: Double);
begin
  if (AValue <= 0.0) or (Abs(FGamma - AValue) < 0.001) then Exit;
  FGamma := AValue;
  if FLoaded then
  begin
    FGamPower.Construct(FGamma);
    FEngine.gamma_(@FGamPower);
    // Reset cache so existing glyphs are re-rasterized with the new gamma
    FCacheManager.Destruct();
    FCacheManager.Construct(@FEngine);
    ClearLayoutCache();
  end;
end;

function TFloriaFont.GetFallbackFont(): TFloriaFont;
var
  mgr: TFloriaFontManager;
  nextIdx: Integer;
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
  isScript := (Pos('cjk', famLower) > 0) or
              (Pos('thai', famLower) > 0) or
              (Pos('arabic', famLower) > 0) or
              (Pos('devanagari', famLower) > 0) or
              (Pos('hebrew', famLower) > 0) or
              (Pos('korean', famLower) > 0) or
              (Pos('japanese', famLower) > 0) or
              (Pos('chinese', famLower) > 0) or
              (Pos('hangul', famLower) > 0) or
              (Pos('bengali', famLower) > 0) or
              (Pos('tamil', famLower) > 0) or
              (Pos('telugu', famLower) > 0) or
              (Pos('gujarati', famLower) > 0) or
              (Pos('kannada', famLower) > 0) or
              (Pos('malayalam', famLower) > 0) or
              (Pos('myanmar', famLower) > 0) or
              (Pos('khmer', famLower) > 0) or
              (Pos('sinhala', famLower) > 0) or
              (Pos('gurmukhi', famLower) > 0) or
              (Pos('takao', famLower) > 0) or
              (Pos('droid sans fallback', famLower) > 0);

  if isScript then
  begin
    // Resolve system font at the exact size and style of this font
    FDynamicLatinFont := mgr.GetFont(mgr.BuildCanonicalDesc(sysFont.FamilyName, FSize, FBold, FItalic, 0));
    Result := FDynamicLatinFont;
  end
  else
    Result := nil;
end;

function FloriaHashTextLayoutKey(const AText: string; ABaseDir: TFloriaBiDiBaseDir): Cardinal;
var
  I: Integer;
begin
  Result := 2166136261;
  for I := 1 to Length(AText) do
  begin
    Result := Result xor Byte(AText[I]);
    Result := Result * 16777619;
  end;
  Result := Result xor Cardinal(Ord(ABaseDir));
  Result := Result * 16777619;
end;

function FloriaUTF8CharCount(const AText: string): Integer;
var
  P: PChar;
  CLen: LongInt;
begin
  Result := 0;
  if AText = '' then Exit;
  P := PChar(AText);
  while P^ <> #0 do
  begin
    UTF8CharToUnicode(P, CLen);
    if CLen <= 0 then Break;
    Inc(P, CLen);
    Inc(Result);
  end;
end;

function FloriaUTF8CharIdxToByteOffset(const AText: string; ACharIdx: Integer): Integer;
var
  P: PChar;
  CLen: LongInt;
  CurChar, ByteOff: Integer;
begin
  if (ACharIdx <= 0) or (AText = '') then Exit(1);
  P := PChar(AText);
  CurChar := 0;
  ByteOff := 1;
  while (P^ <> #0) and (CurChar < ACharIdx) do
  begin
    UTF8CharToUnicode(P, CLen);
    if CLen <= 0 then Break;
    Inc(P, CLen);
    Inc(ByteOff, CLen);
    Inc(CurChar);
  end;
  Result := ByteOff;
end;

function FloriaUTF8ByteOffsetToCharIdx(const AText: string; AByteOffset0: Integer): Integer;
var
  P: PChar;
  CLen: LongInt;
  ByteOff: Integer;
begin
  Result := 0;
  if (AByteOffset0 <= 0) or (AText = '') then Exit(0);
  P := PChar(AText);
  ByteOff := 0;
  while (P^ <> #0) and (ByteOff < AByteOffset0) do
  begin
    UTF8CharToUnicode(P, CLen);
    if CLen <= 0 then Break;
    Inc(P, CLen);
    Inc(ByteOff, CLen);
    Inc(Result);
  end;
end;

function TFloriaFont.MeasureClusterAdvance(const AClusterText: string; ATargetH: Integer;
                                           ALatinCM: font_cache_manager_ptr;
                                           var APrevCM: font_cache_manager_ptr;
                                           var AFirst: Boolean;
                                           var AX, AY: Double): Double;
var
  StartX: Double;
  Str_: PChar;
  CharLen: LongInt;
  CharId: Cardinal;
  Glyph, OrigGlyph, FbGlyph, LatinGlyph: glyph_cache_ptr;
  Fb: TFloriaFont;
  CurCM: font_cache_manager_ptr;
  Depth: Integer;
  FoundFb: Boolean;
  EmojiImg: TFloriaImage;
begin
  StartX := AX;
  Str_ := PChar(AClusterText);
  while Str_^ <> #0 do
  begin
    CharId := UTF8CharToUnicode(Str_, CharLen);
    if CharLen <= 0 then Break;
    Inc(Str_, CharLen);

    if FloriaEmojiEngine.HasEmoji(CharId) then
    begin
      EmojiImg := FloriaEmojiEngine.GetEmojiImage(CharId, ATargetH);
      if Assigned(EmojiImg) then
        AX := AX + EmojiImg.Width + 2.0
      else
        AX := AX + ATargetH * 1.05 + 2.0;
      AFirst := True;
      APrevCM := nil;
      Continue;
    end;

    Glyph := nil;
    CurCM := @FCacheManager;

    if (ALatinCM <> nil) and (CharId >= 33) and (CharId <= 255) then
    begin
      LatinGlyph := ALatinCM^.glyph(CharId);
      if (LatinGlyph <> nil) and (LatinGlyph^.glyph_index <> 0) then
      begin
        Glyph := LatinGlyph;
        CurCM := ALatinCM;
      end;
    end;

    if Glyph = nil then
    begin
      Glyph := FCacheManager.glyph(CharId);
      CurCM := @FCacheManager;
      if (Glyph = nil) or (Glyph^.glyph_index = 0) then
      begin
        OrigGlyph := Glyph;
        Fb := FallbackFont;
        Depth := 0;
        FoundFb := False;
        while Assigned(Fb) and Fb.Loaded and (Fb <> Self) and (Depth < 16) do
        begin
          FbGlyph := Fb.CacheManagerPtr()^.glyph(CharId);
          if (FbGlyph <> nil) and (FbGlyph^.glyph_index <> 0) then
          begin
            Glyph := FbGlyph;
            CurCM := Fb.CacheManagerPtr();
            FoundFb := True;
            Break;
          end;
          Fb := Fb.FallbackFont;
          Inc(Depth);
        end;
        if not FoundFb then
        begin
          Glyph := OrigGlyph;
          CurCM := @FCacheManager;
        end;
      end;
    end;

    if Glyph <> nil then
    begin
      if (not AFirst) and (APrevCM = CurCM) then
        CurCM^.add_kerning(@AX, @AY);
      AFirst := False;
      APrevCM := CurCM;
      AX := AX + Glyph^.advance_x;
    end;
  end;
  Result := AX - StartX;
end;

function TFloriaFont.ComputeTextLayout(const AText: string; ABaseDir: TFloriaBiDiBaseDir): TFloriaTextLayout;
var
  VC: TFloriaVisualClusterArray;
  P, MarkP: PChar;
  CharLen: LongInt;
  CP: Cardinal;
  N, CCount, I, MaxEnd: Integer;
  X, Y, ClusterLeft, FallbackCharW: Double;
  First: Boolean;
  PrevCM, LatinCM: font_cache_manager_ptr;
  LatinFont: TFloriaFont;
  TargetH: Integer;
  HasBiDi: Boolean;
  ClusterStr: string;
  StartPos: Integer;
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

  LatinFont := DynamicLatinFont;
  if Assigned(LatinFont) and LatinFont.Loaded then
    LatinCM := LatinFont.CacheManagerPtr()
  else
    LatinCM := nil;

  X := 0.0;
  Y := 0.0;
  First := True;
  PrevCM := nil;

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
    while P^ <> #0 do
    begin
      StartPos := N;
      MarkP := P;
      CP := UTF8CharToUnicode(P, CharLen);
      if CharLen <= 0 then Break;
      Inc(P, CharLen);
      Inc(N);

      if not TFloriaBiDi.IsCombiningMark(CP) then
      begin
        while P^ <> #0 do
        begin
          CP := UTF8CharToUnicode(P, CharLen);
          if (CharLen <= 0) or (not TFloriaBiDi.IsCombiningMark(CP)) then Break;
          Inc(P, CharLen);
          Inc(N);
        end;
      end;

      SetString(ClusterStr, MarkP, P - MarkP);
      ClusterLeft := X;
      MeasureClusterAdvance(ClusterStr, TargetH, LatinCM, PrevCM, First, X, Y);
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
    MeasureClusterAdvance(VC[I].Text, TargetH, LatinCM, PrevCM, First, X, Y);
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
  H: Cardinal;
  BucketBase, I, Victim: Integer;
  MinStamp: QWord;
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
  BucketBase := Integer(H and (FT_LAYOUT_CACHE_BUCKETS - 1)) * FT_LAYOUT_CACHE_WAYS;
  Inc(FLayoutCacheClock);

  Victim := BucketBase;
  MinStamp := High(QWord);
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

function TFloriaFont.GetTextWidth(const AText: string): Double;
begin
  if AText = '' then Exit(0.0);
  if not FLoaded then
    Exit(Length(AText) * (FSize * (FDPI / 72.0)) * 0.55);
  Result := GetTextLayout(AText, fbbAuto).TotalWidth;
end;

function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Double; out AUpstream: Boolean): Integer;
var
  Lo, Hi, Mid, Count: Integer;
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

function FloriaLayoutHitTest(const ALayout: TFloriaTextLayout; ARelX: Double): Integer;
var
  DummyUpstream: Boolean;
begin
  Result := FloriaLayoutHitTest(ALayout, ARelX, DummyUpstream);
end;

function FindCaretXPass(const ALayout: TFloriaTextLayout; ACursorPos: Integer;
                        AUpstream: Boolean; out AX: Double): Boolean;
var
  I, SpanLen: Integer;
  C: TFloriaLayoutCluster;
  Frac: Double;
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

function FloriaLayoutGetCaretX(const ALayout: TFloriaTextLayout; ACursorPos: Integer; AUpstream: Boolean): Double;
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

procedure FloriaLayoutVisualStep(const ALayout: TFloriaTextLayout; ACursorPos: Integer; AUpstream: Boolean;
                                 ADirDelta: Integer; out ANewPos: Integer; out ANewUpstream: Boolean);
var
  CurX, MidX: Double;
  I: Integer;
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

function FloriaLayoutStepClusterPos(const ALayout: TFloriaTextLayout; ACursorPos: Integer; AForward: Boolean): Integer;
var
  I: Integer;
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

function FloriaLayoutGetSelectionSpans(const ALayout: TFloriaTextLayout; ASelStart, ASelEnd: Integer): TFloriaTextSpanArray;
var
  Count, I, CStart, CEnd, SpanLen: Integer;
  S, E: Integer;
  C: TFloriaLayoutCluster;
  SL, SR, F1, F2, CW: Double;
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

function TFloriaFont.CacheManagerPtr(): font_cache_manager_ptr;
begin
  Result := @FCacheManager;
end;

// ============================================================================
// TFloriaFontManager
// ============================================================================

constructor TFloriaFontManager.Create();
var
  envVal: string;
  valDbl: Double;
  code: Integer;
begin
  inherited Create();
  FCache := TFPList.Create();
  FResolvedFiles := TStringList.Create();
  FScreenDPI := DetectScreenDPI();
  FDefaultFontDesc := DetectSystemFontDesc();
  FSystemFont := nil;
  FFontGamma := 0.75;

  envVal := GetEnvironmentVariable('FT_FONT_GAMMA');
  if envVal <> '' then
  begin
    Val(envVal, valDbl, code);
    if (code = 0) and (valDbl > 0.05) and (valDbl < 5.0) then
      FFontGamma := valDbl;
  end;

  FDynamicLatinSwap := True;
  envVal := GetEnvironmentVariable('FT_DYNAMIC_LATIN_SWAP');
  if (envVal = '0') or SameText(envVal, 'false') or SameText(envVal, 'no') then
    FDynamicLatinSwap := False;

  InitFallbackFamilies();
end;

destructor TFloriaFontManager.Destroy();
var
  i: Integer;
begin
  if Assigned(FFallbackFamilies) then
  begin
    FFallbackFamilies.Free();
    FFallbackFamilies := nil;
  end;

  if Assigned(FResolvedFiles) then
  begin
    FResolvedFiles.Free();
    FResolvedFiles := nil;
  end;

  for i := 0 to FCache.Count - 1 do
    TFloriaFont(FCache[i]).Free();
  FCache.Free();
  inherited Destroy();
end;

function TFloriaFontManager.DetectScreenDPI(): Double;
var
  envVal: string;
  valDbl: Double;
  outStr: string;
  lines: TStringList;
  i, p: Integer;
  line, dpiStr: string;
  code: Integer;
begin
  Result := 96.0;

  // 1. Explicit environment overrides: FT_DPI or FT_SCALE_FACTOR
  envVal := GetEnvironmentVariable('FT_DPI');
  if envVal <> '' then
  begin
    Val(envVal, valDbl, code);
    if (code = 0) and (valDbl > 0) then Exit(valDbl);
  end;

  envVal := GetEnvironmentVariable('FT_SCALE_FACTOR');
  if envVal <> '' then
  begin
    Val(envVal, valDbl, code);
    if (code = 0) and (valDbl > 0) then Exit(96.0 * valDbl);
  end;

  envVal := GetEnvironmentVariable('GDK_SCALE');
  if envVal <> '' then
  begin
    Val(envVal, valDbl, code);
    if (code = 0) and (valDbl > 0) then Exit(96.0 * valDbl);
  end;

  envVal := GetEnvironmentVariable('QT_SCALE_FACTOR');
  if envVal <> '' then
  begin
    Val(envVal, valDbl, code);
    if (code = 0) and (valDbl > 0) then Exit(96.0 * valDbl);
  end;

  // 2. Query Xft.dpi from xrdb
  if RunCommand('xrdb', ['-query'], outStr) and (outStr <> '') then
  begin
    lines := TStringList.Create();
    try
      lines.Text := outStr;
      for i := 0 to lines.Count - 1 do
      begin
        line := lines[i];
        p := Pos('Xft.dpi:', line);
        if p > 0 then
        begin
          dpiStr := Trim(Copy(line, p + Length('Xft.dpi:'), Length(line)));
          Val(dpiStr, valDbl, code);
          if (code = 0) and (valDbl > 0) then
          begin
            Result := valDbl;
            Exit;
          end;
        end;
      end;
    finally
      lines.Free();
    end;
  end;
end;

procedure TFloriaFontManager.SetScreenDPI(AValue: Double);
var
  i: Integer;
begin
  if AValue <= 0 then Exit;
  if Abs(FScreenDPI - AValue) < 0.1 then Exit;
  FScreenDPI := AValue;
  for i := 0 to FCache.Count - 1 do
    TFloriaFont(FCache[i]).Free();
  FCache.Clear();
  FSystemFont := nil;
end;

function TFloriaFontManager.DetectSystemFontDesc(): string;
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
  if (Length(Result) >= 2) and (Result[1] in ['''', '"']) and (Result[Length(Result)] = Result[1]) then
    Result := Copy(Result, 2, Length(Result) - 2);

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

function TFloriaFontManager.BuildCanonicalDesc(const AFamily: string; ASize: Double; ABold, AItalic: Boolean; AFaceIndex: Cardinal): string;
begin
  Result := Format('%s-%.1f', [AFamily, ASize]);
  if AFaceIndex > 0 then Result := Result + Format(':face%d', [AFaceIndex]);
  if ABold then Result := Result + ':bold';
  if AItalic then Result := Result + ':italic';
end;

procedure TFloriaFontManager.ParseFontDesc(ADesc: string; out AFamily: string; out ASize: Double; out ABold, AItalic: Boolean);
var
  Parts: TStringList;
  Base: string;
  i, LastDash, LastSpace: Integer;
  Attr: string;
  SizeStr: string;
begin
  ADesc := Trim(ADesc);
  if (Length(ADesc) >= 2) and (ADesc[1] in ['''', '"']) and (ADesc[Length(ADesc)] = ADesc[1]) then
    ADesc := Copy(ADesc, 2, Length(ADesc) - 2);

  AFamily := 'Ubuntu';
  ASize := 11.0;
  ABold := False;
  AItalic := False;

  if ADesc = '' then Exit;

  Parts := TStringList.Create();
  try
    Parts.Delimiter := ':';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := ADesc;

    if Parts.Count > 0 then
    begin
      Base := Trim(Parts[0]);
      for i := 1 to Parts.Count - 1 do
      begin
        Attr := LowerCase(Trim(Parts[i]));
        if Pos('bold', Attr) > 0 then ABold := True;
        if Pos('italic', Attr) > 0 then AItalic := True;
      end;

      LastDash := FindLastChar(Base, '-');
      if LastDash > 0 then
      begin
        SizeStr := Copy(Base, LastDash + 1, Length(Base));
        if TryStrToFloat(SizeStr, ASize) then
          AFamily := Trim(Copy(Base, 1, LastDash - 1))
        else
          AFamily := Base;
      end
      else
      begin
        LastSpace := FindLastChar(Base, ' ');
        if LastSpace > 0 then
        begin
          SizeStr := Copy(Base, LastSpace + 1, Length(Base));
          if TryStrToFloat(SizeStr, ASize) then
            AFamily := Trim(Copy(Base, 1, LastSpace - 1))
          else
            AFamily := Base;
        end
        else
          AFamily := Base;
      end;
    end;
  finally
    Parts.Free();
  end;
end;

function TFloriaFontManager.ResolveFontFile(const AFamily: string; ABold, AItalic: Boolean; out AFaceIndex: Cardinal): string;
var
  Pattern: string;
  outPath, filePath, idxStr: string;
  colonPos: Integer;
  valIdx: LongInt;
const
  StandardDirs: array[0..10] of string = (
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
var
  i: Integer;
begin
  Result := '';
  AFaceIndex := 0;
  Pattern := AFamily;
  if ABold then Pattern := Pattern + ':bold';
  if AItalic then Pattern := Pattern + ':italic';

  // Fast check in memory cache
  if Assigned(FResolvedFiles) then
  begin
    outPath := FResolvedFiles.Values[Pattern];
    if outPath <> '' then
    begin
      colonPos := FindLastChar(outPath, ':');
      if colonPos > 0 then
      begin
        idxStr := Copy(outPath, colonPos + 1, Length(outPath));
        filePath := Copy(outPath, 1, colonPos - 1);
        if TryStrToInt(idxStr, valIdx) and (valIdx >= 0) then
          AFaceIndex := Cardinal(valIdx)
        else
          AFaceIndex := 0;
        Exit(filePath);
      end
      else
        Exit(outPath);
    end;
  end;

  // Query fontconfig
  if RunCommand('fc-match', ['-f', '%{file}:%{index}', Pattern], outPath) then
  begin
    outPath := Trim(outPath);
    colonPos := FindLastChar(outPath, ':');
    if colonPos > 0 then
    begin
      idxStr := Copy(outPath, colonPos + 1, Length(outPath));
      filePath := Copy(outPath, 1, colonPos - 1);
      if TryStrToInt(idxStr, valIdx) and (valIdx >= 0) then
        AFaceIndex := Cardinal(valIdx)
      else
        AFaceIndex := 0;
      outPath := filePath;
    end;

    if (outPath <> '') and FileExists(outPath) then
    begin
      if Assigned(FResolvedFiles) then
        FResolvedFiles.Values[Pattern] := outPath + ':' + IntToStr(AFaceIndex);
      Exit(outPath);
    end;
  end;

  // Fallback to standard directories
  for i := Low(StandardDirs) to High(StandardDirs) do
    if FileExists(StandardDirs[i]) then
    begin
      if Assigned(FResolvedFiles) then
        FResolvedFiles.Values[Pattern] := StandardDirs[i] + ':0';
      Exit(StandardDirs[i]);
    end;
end;

function TFloriaFontManager.DetectFallbackFontFamily(): string;
var
  outStr, lang: string;
  isJa, isKo, isZh: Boolean;
begin
  Result := '';
  lang := LowerCase(GetEnvironmentVariable('LC_ALL'));
  if lang = '' then lang := LowerCase(GetEnvironmentVariable('LC_MESSAGES'));
  if lang = '' then lang := LowerCase(GetEnvironmentVariable('LANG'));

  isJa := (Pos('ja', lang) > 0) or (Pos('jp', lang) > 0);
  isKo := (Pos('ko', lang) > 0) or (Pos('kr', lang) > 0);
  isZh := (Pos('zh', lang) > 0) or (Pos('cn', lang) > 0) or (Pos('tw', lang) > 0) or (Pos('hk', lang) > 0);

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
    if (Pos('tw', lang) > 0) or (Pos('hk', lang) > 0) then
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

function TFloriaFontManager.DetectSymbolFallbackFontFamily(): string;
var
  outStr: string;
const
  CandidateFamilies: array[0..3] of string = (
    'DejaVu Sans',
    'Noto Sans Symbols2',
    'FreeSans',
    'DejaVu Sans Condensed'
  );
var
  i: Integer;
begin
  Result := '';
  // 1. Try fontconfig match for heavy checkmark (U+2714) specifically
  if RunCommand('fc-match', ['-f', '%{family}', ':charset=2714'], outStr) and (Trim(outStr) <> '') then
    Exit(Trim(outStr));

  // 2. Try known ubiquitous Linux symbol font candidates
  for i := Low(CandidateFamilies) to High(CandidateFamilies) do
  begin
    if RunCommand('fc-match', ['-f', '%{family}', CandidateFamilies[i]], outStr) and (Trim(outStr) <> '') then
      Exit(Trim(outStr));
  end;

  // 3. Fallback default
  Result := 'DejaVu Sans';
end;

procedure TFloriaFontManager.AddFallbackIfAvailable(const AFamily: string);
var
  dummyIdx: Cardinal;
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

  isJa := (Pos('ja', lang) > 0) or (Pos('jp', lang) > 0);
  isKo := (Pos('ko', lang) > 0) or (Pos('kr', lang) > 0);
  isZh := (Pos('zh', lang) > 0) or (Pos('cn', lang) > 0) or (Pos('tw', lang) > 0) or (Pos('hk', lang) > 0);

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
    if (Pos('tw', lang) > 0) or (Pos('hk', lang) > 0) then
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

function TFloriaFontManager.FallbackFontCount(): Integer;
begin
  if Assigned(FFallbackFamilies) then
    Result := FFallbackFamilies.Count
  else
    Result := 0;
end;

function TFloriaFontManager.GetFallbackFontAt(AIndex: Integer; ASize: Double): TFloriaFont;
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

function TFloriaFontManager.IndexOfFallbackFamily(const AFamily: string): Integer;
var
  i: Integer;
  famLower, candLower: string;
begin
  famLower := LowerCase(AFamily);
  if Assigned(FFallbackFamilies) and (famLower <> '') then
  begin
    for i := 0 to FFallbackFamilies.Count - 1 do
    begin
      candLower := LowerCase(FFallbackFamilies[i]);
      if (famLower = candLower) or (Pos(candLower, famLower) > 0) then
        Exit(i);
    end;
  end;
  Result := -1;
end;

function TFloriaFontManager.GetFallbackFont(ASize: Double): TFloriaFont;
begin
  Result := GetFallbackFontAt(0, ASize);
end;

function TFloriaFontManager.GetSymbolFallbackFont(ASize: Double): TFloriaFont;
begin
  Result := GetFallbackFontAt(5, ASize);
end;

function TFloriaFontManager.GetFont(const AFontDesc: string): TFloriaFont;
var
  Fam: string;
  Sz: Double;
  B, It: Boolean;
  CanonKey: string;
  i: Integer;
  FontPath: string;
  FaceIdx: Cardinal;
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

procedure TFloriaFontManager.SetFontGamma(AValue: Double);
var
  i: Integer;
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

function FloriaGetScreenDPI(): Double;
begin
  Result := FloriaFontManager().ScreenDPI;
end;

procedure FloriaSetScreenDPI(ADPI: Double);
begin
  FloriaFontManager().ScreenDPI := ADPI;
end;

function FloriaGetFontGamma(): Double;
begin
  Result := FloriaFontManager().FontGamma;
end;

procedure FloriaSetFontGamma(AGamma: Double);
begin
  FloriaFontManager().FontGamma := AGamma;
end;

function FloriaGetFallbackFont(ASize: Double): TFloriaFont;
begin
  Result := FloriaFontManager().GetFallbackFont(ASize);
end;

function FloriaGetSymbolFallbackFont(ASize: Double): TFloriaFont;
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

function FtGetFallbackFont(ASize: Double): TFtFont;
begin
  Result := FloriaGetFallbackFont(ASize);
end;

function FtGetSymbolFallbackFont(ASize: Double): TFtFont;
begin
  Result := FloriaGetSymbolFallbackFont(ASize);
end;

function FtGetScreenDPI(): Double;
begin
  Result := FloriaGetScreenDPI();
end;

procedure FtSetScreenDPI(ADPI: Double);
begin
  FloriaSetScreenDPI(ADPI);
end;

function FtGetFontGamma(): Double;
begin
  Result := FloriaGetFontGamma();
end;

procedure FtSetFontGamma(AGamma: Double);
begin
  FloriaSetFontGamma(AGamma);
end;

finalization
  if Assigned(uFontManager) then
  begin
    uFontManager.Free();
    uFontManager := nil;
  end;

end.
