unit Floria.Font.Engine;

// Floria.Font.Engine
// ==================
// Pure Object Pascal font engine and glyph cache. Replaces the former
// dynamically loaded C FreeType binding with first-party sfnt/TrueType/CFF
// parsing and analytic glyph rasterization. The public TFloriaFontEngine class
// keeps the API expected by Floria.Font, Floria.Canvas.CPU, and downstream
// code. TFloriaFreeTypeFont remains as a source-compatibility alias.


interface

uses
  SysUtils, Math,
  Floria.Compression.BitStream,
  Floria.Font.Outline,
  Floria.Font.SFNT,
  Floria.Font.Raster;

type
  PFloriaCachedGlyph = ^TFloriaCachedGlyph;
  TFloriaCachedGlyph = record
    CharCode   : UInt32;
    GlyphIndex : UInt32;
    AdvanceX   : Float64;
    AdvanceY   : Float64;
    OffsetX    : Int32; // bitmap_left
    OffsetY    : Int32; // -bitmap_top (screen Y-down offset from baseline)
    Width      : Int32;
    Height     : Int32;
    GrayData   : array of Byte; // Width * Height gamma-adjusted alpha mask
    Outline    : TFloriaGlyphOutline;
  end;

  TFloriaFontEngine = class
  private
    FFace       : TFloriaFontFace;
    FLoaded     : Boolean;
    FPixelSize  : Float64;
    FHinting    : Boolean;
    FAscender   : Float64;
    FDescent    : Float64;
    FHeight     : Float64;
    FGamma      : Float64;
    FGammaTable : array[Byte] of Byte;
    FGlyphs     : array of PFloriaCachedGlyph;
    FHasBuckets : Boolean;
    FBuckets    : array[0..511] of array of Int32;
    FRasterizer : TGlyphRasterizer;
    FScratchPath: TFloriaFontPath;
    procedure ClearGlyphs();
    function FindCachedGlyph(const ACharCode: UInt32): PFloriaCachedGlyph;
    procedure InsertCachedGlyph(const AGlyph: PFloriaCachedGlyph);
    function BuildOutline(const AGlyphIndex: UInt32): TFloriaGlyphOutline;
    function BuildOutlineFromPath(const APath: TFloriaFontPath): TFloriaGlyphOutline;
    function RasterizeGlyph(const ACharCode: UInt32; const AWithOutline: Boolean): PFloriaCachedGlyph;
  public
    constructor Create();
    destructor Destroy(); override;

    function LoadFont(const AFontPath: string; const AFaceIndex: UInt32;
      const APixelHeight: Float64; const AGamma: Float64 = 0.75; const AHinting: Boolean = True): Boolean;
    function LoadFontFromBytes(const AData: TBytes; const AFaceIndex: UInt32;
      const APixelHeight: Float64; const AGamma: Float64 = 0.75; const AHinting: Boolean = True): Boolean;
    procedure SetPixelHeight(const APixelHeight: Float64);
    procedure SetGamma(const AGamma: Float64);
    procedure Unload();

    function GetGlyph(const ACharCode: UInt32; const ANeedOutline: Boolean = False): PFloriaCachedGlyph;
    procedure AddKerning(const APrevGlyphIdx, ACurGlyphIdx: UInt32; var AX, AY: Float64); inline;

    property Loaded   : Boolean read FLoaded;
    property Ascender : Float64 read FAscender;
    property Descent  : Float64 read FDescent;
    property Height   : Float64 read FHeight;
    property FontFace : TFloriaFontFace read FFace;
  end;

  TFloriaFreeTypeFont = TFloriaFontEngine;

implementation

procedure BuildEngineGamma(var ATab: array of Byte; const AGamma: Float64);
var
  I, V: Int32;
begin
  if AGamma <= 0.0 then
  begin
    for I := 0 to 255 do
      ATab[I] := Byte(I);
    Exit;
  end;
  ATab[0] := 0;
  for I := 1 to 255 do
  begin
    V := Round(Power(I / 255.0, AGamma) * 255.0);
    if V < 0 then V := 0
    else if V > 255 then V := 255;
    ATab[I] := Byte(V);
  end;
end;

constructor TFloriaFontEngine.Create();
begin
  inherited Create();
  FFace := nil;
  FLoaded := False;
  FPixelSize := 16.0;
  FHinting := True;
  FAscender := 0.0;
  FDescent := 0.0;
  FHeight := 0.0;
  FGamma := 0.75;
  BuildEngineGamma(FGammaTable, FGamma);
  FHasBuckets := False;
  FRasterizer := TGlyphRasterizer.Create();
  FScratchPath := TFloriaFontPath.Create();
end;

destructor TFloriaFontEngine.Destroy();
begin
  Unload();
  FRasterizer := nil;
  FScratchPath := nil;
  inherited Destroy();
end;

procedure TFloriaFontEngine.ClearGlyphs();
var
  I: Int32;
begin
  for I := 0 to High(FGlyphs) do
  begin
    if Assigned(FGlyphs[I]) then
    begin
      if Assigned(FGlyphs[I]^.Outline) then
        FGlyphs[I]^.Outline := nil;
      SetLength(FGlyphs[I]^.GrayData, 0);
      Dispose(FGlyphs[I]);
    end;
  end;
  SetLength(FGlyphs, 0);
  for I := 0 to High(FBuckets) do
    SetLength(FBuckets[I], 0);
  FHasBuckets := False;
end;

procedure TFloriaFontEngine.Unload();
begin
  ClearGlyphs();
  FFace := nil;
  FLoaded := False;
end;

function TFloriaFontEngine.LoadFontFromBytes(const AData: TBytes; const AFaceIndex: UInt32;
  const APixelHeight: Float64; const AGamma: Float64; const AHinting: Boolean): Boolean;
var
  NewFace: TFloriaFontFace;
begin
  Unload();
  Result := False;
  if Length(AData) < 12 then Exit;

  NewFace := TFloriaFontFace.Create();
  if not NewFace.LoadFromBytes(AData, AFaceIndex) then
  begin
    NewFace := nil;
    Exit;
  end;
  FFace := NewFace;
  FHinting := AHinting;
  FGamma := AGamma;
  BuildEngineGamma(FGammaTable, FGamma);
  FLoaded := True;
  SetPixelHeight(APixelHeight);
  Result := True;
end;

function TFloriaFontEngine.LoadFont(const AFontPath: string; const AFaceIndex: UInt32;
  const APixelHeight: Float64; const AGamma: Float64; const AHinting: Boolean): Boolean;
var
  NewFace: TFloriaFontFace;
begin
  Unload();
  Result := False;
  if (AFontPath = '') or (not FileExists(AFontPath)) then Exit;

  NewFace := TFloriaFontFace.Create();
  if not NewFace.LoadFromFile(AFontPath, AFaceIndex) then
  begin
    NewFace := nil;
    Exit;
  end;
  FFace := NewFace;
  FHinting := AHinting;
  FGamma := AGamma;
  BuildEngineGamma(FGammaTable, FGamma);
  FLoaded := True;
  SetPixelHeight(APixelHeight);
  Result := True;
end;

procedure TFloriaFontEngine.SetPixelHeight(const APixelHeight: Float64);
var
  DesignSpan: Float64;
begin
  // Glyph rasterization is intentionally unhinted; FHinting preserves the
  // historical API contract without applying grid-fitting.
  if (not FLoaded) or (not Assigned(FFace)) then Exit;
  FPixelSize := Max(1.0, APixelHeight);
  FHeight := FPixelSize;
  FAscender := 0.0;
  FDescent := 0.0;
  DesignSpan := FFace.Ascender - FFace.Descender;
  if DesignSpan > 0.0 then
  begin
    FAscender := (FFace.Ascender / DesignSpan) * FHeight;
    FDescent := (Abs(FFace.Descender) / DesignSpan) * FHeight;
  end
  else
  begin
    FAscender := FHeight * 0.8;
    FDescent := FHeight * 0.2;
  end;
  ClearGlyphs();
end;

procedure TFloriaFontEngine.SetGamma(const AGamma: Float64);
begin
  BuildEngineGamma(FGammaTable, AGamma);
  FGamma := AGamma;
  ClearGlyphs();
end;

function TFloriaFontEngine.FindCachedGlyph(const ACharCode: UInt32): PFloriaCachedGlyph;
var
  BIdx, I, GIdx: Int32;
begin
  Result := nil;
  if not FHasBuckets then Exit;
  BIdx := Int32(ACharCode and 511);
  for I := 0 to High(FBuckets[BIdx]) do
  begin
    GIdx := FBuckets[BIdx][I];
    if FGlyphs[GIdx]^.CharCode = ACharCode then
      Exit(FGlyphs[GIdx]);
  end;
end;

procedure TFloriaFontEngine.InsertCachedGlyph(const AGlyph: PFloriaCachedGlyph);
var
  Idx, BIdx, Len: Int32;
begin
  Idx := Length(FGlyphs);
  SetLength(FGlyphs, Idx + 1);
  FGlyphs[Idx] := AGlyph;
  BIdx := Int32(AGlyph^.CharCode and 511);
  Len := Length(FBuckets[BIdx]);
  SetLength(FBuckets[BIdx], Len + 1);
  FBuckets[BIdx][Len] := Idx;
  FHasBuckets := True;
end;

function TFloriaFontEngine.BuildOutlineFromPath(const APath: TFloriaFontPath): TFloriaGlyphOutline;
var
  I, N: Int32;
  Scale: Float64;
  V1, V2, V3: TFloriaFontPathVertex;
begin
  Result := nil;
  if (not Assigned(APath)) or (APath.Count <= 0) or (not FLoaded) or (not Assigned(FFace)) then Exit;
  Scale := FPixelSize / FFace.UnitsPerEm;
  Result := TFloriaGlyphOutline.Create();
  I := 0;
  N := APath.Count;
  while I < N do
  begin
    V1 := APath.VertexAt(I);
    case V1.Cmd of
      fpcMoveTo:
        begin
          Result.MoveTo(V1.X * Scale, -V1.Y * Scale);
          Inc(I);
        end;
      fpcLineTo:
        begin
          Result.LineTo(V1.X * Scale, -V1.Y * Scale);
          Inc(I);
        end;
      fpcCurve3:
        begin
          if I + 1 < N then
          begin
            V2 := APath.VertexAt(I + 1);
            Result.Curve3(V1.X * Scale, -V1.Y * Scale,
              V2.X * Scale, -V2.Y * Scale);
          end;
          Inc(I, 2);
        end;
      fpcCurve4:
        begin
          if I + 2 < N then
          begin
            V2 := APath.VertexAt(I + 1);
            V3 := APath.VertexAt(I + 2);
            Result.Curve4(V1.X * Scale, -V1.Y * Scale,
              V2.X * Scale, -V2.Y * Scale,
              V3.X * Scale, -V3.Y * Scale);
          end;
          Inc(I, 3);
        end;
      fpcClose:
        Inc(I);
    else
      Inc(I);
    end;
  end;
  if Result.Count = 0 then
    Result := nil;
end;

function TFloriaFontEngine.BuildOutline(const AGlyphIndex: UInt32): TFloriaGlyphOutline;
begin
  Result := nil;
  if (not FLoaded) or (not Assigned(FFace)) then Exit;
  FScratchPath.Clear();
  if not FFace.GetGlyphPath(AGlyphIndex, FScratchPath) then Exit;
  Result := BuildOutlineFromPath(FScratchPath);
end;

function TFloriaFontEngine.RasterizeGlyph(const ACharCode: UInt32; const AWithOutline: Boolean): PFloriaCachedGlyph;
var
  GIdx: UInt32;
  Scale: Float64;
  CovPtr: PByte;
  OffX, OffY, W, H, Total, I: Int32;
begin
  Result := nil;
  if (not FLoaded) or (not Assigned(FFace)) then Exit;

  GIdx := FFace.GetGlyphIndex(ACharCode);
  Scale := FPixelSize / FFace.UnitsPerEm;

  New(Result);
  Result^.CharCode := ACharCode;
  Result^.GlyphIndex := GIdx;
  Result^.AdvanceX := FFace.GetAdvanceWidthDesign(GIdx) * Scale;
  Result^.AdvanceY := 0.0;
  Result^.OffsetX := 0;
  Result^.OffsetY := 0;
  Result^.Width := 0;
  Result^.Height := 0;
  Result^.Outline := nil;

  FScratchPath.Clear();
  FFace.GetGlyphPath(GIdx, FScratchPath);
  if AWithOutline and (FScratchPath.Count > 0) then
    Result^.Outline := BuildOutlineFromPath(FScratchPath);

  CovPtr := FRasterizer.RasterizeRaw(FScratchPath, Scale, OffX, OffY, W, H);
  if Assigned(CovPtr) and (W > 0) and (H > 0) then
  begin
    Result^.OffsetX := OffX;
    Result^.OffsetY := OffY;
    Result^.Width := W;
    Result^.Height := H;
    Total := W * H;
    SetLength(Result^.GrayData, Total);
    for I := 0 to Total - 1 do
    begin
      Result^.GrayData[I] := FGammaTable[CovPtr^];
      Inc(CovPtr);
    end;
  end;

  InsertCachedGlyph(Result);
end;

function TFloriaFontEngine.GetGlyph(const ACharCode: UInt32; const ANeedOutline: Boolean): PFloriaCachedGlyph;
begin
  Result := FindCachedGlyph(ACharCode);
  if Assigned(Result) then
  begin
    if ANeedOutline and (Result^.Outline = nil) and FLoaded and Assigned(FFace) then
      Result^.Outline := BuildOutline(Result^.GlyphIndex);
    Exit;
  end;
  Result := RasterizeGlyph(ACharCode, ANeedOutline);
end;

procedure TFloriaFontEngine.AddKerning(const APrevGlyphIdx, ACurGlyphIdx: UInt32; var AX, AY: Float64);
var
  KernDesign: Int32;
begin
  if (not FLoaded) or (not Assigned(FFace)) or (APrevGlyphIdx = 0) or (ACurGlyphIdx = 0) then Exit;
  KernDesign := FFace.GetKerningDesign(APrevGlyphIdx, ACurGlyphIdx);
  if KernDesign <> 0 then
    AX := AX + KernDesign * (FPixelSize / FFace.UnitsPerEm);
end;

end.
