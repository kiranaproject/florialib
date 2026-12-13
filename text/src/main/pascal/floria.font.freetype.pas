unit Floria.Font.FreeType;

// Floria.Font.FreeType
// ====================
// First-party dynamic loader for libfreetype.so.6 via dynlibs, paired with
// an in-memory 8-bit grayscale and vector glyph cache with gamma adjustment.

interface

uses
  SysUtils, Math, Floria.DynLib;

const
  FT_LOAD_DEFAULT    = 0;
  FT_LOAD_NO_SCALE   = 1 shl 0;
  FT_LOAD_NO_HINTING = 1 shl 1;
  FT_LOAD_NO_BITMAP  = 1 shl 3;
  FT_LOAD_COLOR      = 1 shl 20;

  FT_FACE_FLAG_KERNING = 1 shl 6;
  FT_FACE_FLAG_COLOR   = 1 shl 14;

  FT_RENDER_MODE_NORMAL = 0;
  FT_KERNING_DEFAULT    = 0;

  FT_PIXEL_MODE_MONO = 1;
  FT_PIXEL_MODE_GRAY = 2;
  FT_PIXEL_MODE_BGRA = 7;

type
  FT_Error  = cint;
  FT_Int    = cint;
  FT_UInt   = cuint;
  FT_Int32  = cint32;
  FT_Short  = cshort;
  FT_UShort = cushort;
  FT_Long   = clong;
  FT_ULong  = culong;
  FT_Fixed  = clong;
  FT_Pos    = clong;

  FT_Library = Pointer;
  PFT_Library = ^FT_Library;

  FT_Face = ^FT_FaceRec;
  PFT_Face = ^FT_Face;

  FT_Size = ^FT_SizeRec;
  FT_GlyphSlot = ^FT_GlyphSlotRec;

  PFT_Vector = ^FT_Vector;
  FT_Vector = record
    x: FT_Pos;
    y: FT_Pos;
  end;

  FT_BBox = record
    xMin, yMin, xMax, yMax: FT_Pos;
  end;

  FT_Generic_Finalizer = procedure(AObject: Pointer); cdecl;
  FT_Generic = record
    data      : Pointer;
    finalizer : FT_Generic_Finalizer;
  end;

  FT_Glyph_Metrics = record
    width        : FT_Pos;
    height       : FT_Pos;
    horiBearingX : FT_Pos;
    horiBearingY : FT_Pos;
    horiAdvance  : FT_Pos;
    vertBearingX : FT_Pos;
    vertBearingY : FT_Pos;
    vertAdvance  : FT_Pos;
  end;

  FT_Bitmap = record
    rows         : cuint;
    width        : cuint;
    pitch        : cint;
    buffer       : PByte;
    num_grays    : cushort;
    pixel_mode   : cuchar;
    palette_mode : cuchar;
    palette      : Pointer;
  end;

  PFT_Outline = ^FT_Outline;
  FT_Outline = record
    n_contours : cushort;
    n_points   : cushort;
    points     : PFT_Vector;
    tags       : PByte;
    contours   : Pcushort;
    flags      : cint;
  end;

  FT_Size_Metrics = record
    x_ppem      : FT_UShort;
    y_ppem      : FT_UShort;
    x_scale     : FT_Fixed;
    y_scale     : FT_Fixed;
    ascender    : FT_Pos;
    descender   : FT_Pos;
    height      : FT_Pos;
    max_advance : FT_Pos;
  end;

  FT_SizeRec = record
    face     : FT_Face;
    generic  : FT_Generic;
    metrics  : FT_Size_Metrics;
    internal : Pointer;
  end;

  FT_GlyphSlotRec = record
    library_          : FT_Library;
    face              : FT_Face;
    next              : FT_GlyphSlot;
    glyph_index       : FT_UInt;
    generic           : FT_Generic;
    metrics           : FT_Glyph_Metrics;
    linearHoriAdvance : FT_Fixed;
    linearVertAdvance : FT_Fixed;
    advance           : FT_Vector;
    format            : culong;
    bitmap            : FT_Bitmap;
    bitmap_left       : FT_Int;
    bitmap_top        : FT_Int;
    outline           : FT_Outline;
    num_subglyphs     : FT_UInt;
    subglyphs         : Pointer;
    control_data      : Pointer;
    control_len       : clong;
    lsb_delta         : FT_Pos;
    rsb_delta         : FT_Pos;
    other             : Pointer;
    internal          : Pointer;
  end;

  FT_FaceRec = record
    num_faces           : FT_Long;
    face_index          : FT_Long;
    face_flags          : FT_Long;
    style_flags         : FT_Long;
    num_glyphs          : FT_Long;
    family_name         : PChar;
    style_name          : PChar;
    num_fixed_sizes     : FT_Int;
    available_sizes     : Pointer;
    num_charmaps        : FT_Int;
    charmaps            : Pointer;
    generic             : FT_Generic;
    bbox                : FT_BBox;
    units_per_EM        : FT_UShort;
    ascender            : FT_Short;
    descender           : FT_Short;
    height              : FT_Short;
    max_advance_width   : FT_Short;
    max_advance_height  : FT_Short;
    underline_position  : FT_Short;
    underline_thickness : FT_Short;
    glyph               : FT_GlyphSlot;
    size                : FT_Size;
    charmap             : Pointer;
  end;

  FT_Outline_MoveToFunc  = function(const to_: PFT_Vector; user: Pointer): cint; cdecl;
  FT_Outline_LineToFunc  = function(const to_: PFT_Vector; user: Pointer): cint; cdecl;
  FT_Outline_ConicToFunc = function(const control, to_: PFT_Vector; user: Pointer): cint; cdecl;
  FT_Outline_CubicToFunc = function(const control1, control2, to_: PFT_Vector; user: Pointer): cint; cdecl;

  PFT_Outline_Funcs = ^FT_Outline_Funcs;
  FT_Outline_Funcs = record
    move_to  : FT_Outline_MoveToFunc;
    line_to  : FT_Outline_LineToFunc;
    conic_to : FT_Outline_ConicToFunc;
    cubic_to : FT_Outline_CubicToFunc;
    shift    : cint;
    delta    : FT_Pos;
  end;

  TFT_Init_FreeType     = function(alibrary: PFT_Library): FT_Error; cdecl;
  TFT_Done_FreeType     = function(alibrary: FT_Library): FT_Error; cdecl;
  TFT_New_Face          = function(alibrary: FT_Library; filepathname: PChar; face_index: FT_Long; aface: PFT_Face): FT_Error; cdecl;
  TFT_Done_Face         = function(face: FT_Face): FT_Error; cdecl;
  TFT_Set_Pixel_Sizes   = function(face: FT_Face; pixel_width, pixel_height: FT_UInt): FT_Error; cdecl;
  TFT_Set_Char_Size     = function(face: FT_Face; char_width, char_height: FT_Fixed; horz_resolution, vert_resolution: FT_UInt): FT_Error; cdecl;
  TFT_Select_Size       = function(face: FT_Face; strike_index: FT_Int): FT_Error; cdecl;
  TFT_Get_Char_Index    = function(face: FT_Face; charcode: FT_ULong): FT_UInt; cdecl;
  TFT_Load_Glyph        = function(face: FT_Face; glyph_index: FT_UInt; load_flags: FT_Int32): FT_Error; cdecl;
  TFT_Render_Glyph      = function(slot: FT_GlyphSlot; render_mode: cint): FT_Error; cdecl;
  TFT_Get_Kerning       = function(face: FT_Face; left_glyph, right_glyph, kern_mode: FT_UInt; akerning: PFT_Vector): FT_Error; cdecl;
  TFT_Outline_Decompose = function(outline: PFT_Outline; const func_interface: PFT_Outline_Funcs; user: Pointer): FT_Error; cdecl;

var
  FT_Init_FreeType    : TFT_Init_FreeType = nil;
  FT_Done_FreeType    : TFT_Done_FreeType = nil;
  FT_New_Face         : TFT_New_Face = nil;
  FT_Done_Face        : TFT_Done_Face = nil;
  FT_Set_Pixel_Sizes  : TFT_Set_Pixel_Sizes = nil;
  FT_Set_Char_Size    : TFT_Set_Char_Size = nil;
  FT_Select_Size      : TFT_Select_Size = nil;
  FT_Get_Char_Index   : TFT_Get_Char_Index = nil;
  FT_Load_Glyph       : TFT_Load_Glyph = nil;
  FT_Render_Glyph     : TFT_Render_Glyph = nil;
  FT_Get_Kerning      : TFT_Get_Kerning = nil;
  FT_Outline_Decompose: TFT_Outline_Decompose = nil;

function EnsureFreeTypeLoaded(): Boolean;
function IsFreeTypeAvailable(): Boolean;

type
  TFloriaGlyphOutlineCmd = (
    fgocMoveTo,
    fgocLineTo,
    fgocCurve3,
    fgocCurve4
  );

  TFloriaGlyphOutlineVertex = record
    Cmd : TFloriaGlyphOutlineCmd;
    X   : Float64;
    Y   : Float64;
  end;

  TFloriaGlyphOutline = class
  private
    FVertices: array of TFloriaGlyphOutlineVertex;
    FCount   : Int32;
    procedure Append(const ACmd: TFloriaGlyphOutlineCmd; const AX, AY: Float64);
  public
    constructor Create();
    procedure MoveTo(const AX, AY: Float64);
    procedure LineTo(const AX, AY: Float64);
    procedure Curve3(const Cx, Cy, AX, AY: Float64);
    procedure Curve4(const C1x, C1y, C2x, C2y, AX, AY: Float64);
    function VertexAt(const Index: Int32): TFloriaGlyphOutlineVertex; inline;
    property Count: Int32 read FCount;
  end;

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

  // Loads a FreeType face at pixel size, extracts & caches grayscale bitmaps
  // with gamma LUT applied, provides kerning queries and outline paths.
  TFloriaFreeTypeFont = class
  private
    FLibrary    : FT_Library;
    FFace       : FT_Face;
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
    FBuckets    : array[0..511] of array of Int32; // hash buckets into FGlyphs
    procedure ClearGlyphs();
    function FindCachedGlyph(const ACharCode: UInt32): PFloriaCachedGlyph;
    procedure InsertCachedGlyph(G: PFloriaCachedGlyph);
    function RasterizeGlyph(const ACharCode: UInt32; const WithOutline: Boolean): PFloriaCachedGlyph;
  public
    constructor Create();
    destructor Destroy(); override;

    function LoadFont(const AFontPath: string; const AFaceIndex: UInt32;
      const APixelHeight: Float64; const AGamma: Float64 = 0.75; const AHinting: Boolean = True): Boolean;
    procedure SetPixelHeight(const APixelHeight: Float64);
    procedure SetGamma(const AGamma: Float64);
    procedure Unload();

    function GetGlyph(const ACharCode: UInt32; const NeedOutline: Boolean = False): PFloriaCachedGlyph;
    procedure AddKerning(const APrevGlyphIdx, ACurGlyphIdx: UInt32; var AX, AY: Float64); inline;

    property Loaded   : Boolean read FLoaded;
    property Ascender : Float64  read FAscender;
    property Descent  : Float64  read FDescent;
    property Height   : Float64  read FHeight;
    property Face     : FT_Face read FFace;
  end;

implementation

var
  GFreeTypeHandle: TLibHandle = nil;
  GFreeTypeTried : Boolean = False;
  GFreeTypeAvail : Boolean = False;

function EnsureFreeTypeLoaded(): Boolean;
begin
  if GFreeTypeTried then
    Exit(GFreeTypeAvail);

  GFreeTypeTried := True;
  GFreeTypeAvail := False;

  GFreeTypeHandle := LoadLibrary('libfreetype.so.6');
  if GFreeTypeHandle = NilHandle then
    GFreeTypeHandle := LoadLibrary('libfreetype.so');
  if GFreeTypeHandle = NilHandle then
    Exit(False);

  FT_Init_FreeType     := TFT_Init_FreeType(GetProcedureAddress(GFreeTypeHandle, 'FT_Init_FreeType'));
  FT_Done_FreeType     := TFT_Done_FreeType(GetProcedureAddress(GFreeTypeHandle, 'FT_Done_FreeType'));
  FT_New_Face          := TFT_New_Face(GetProcedureAddress(GFreeTypeHandle, 'FT_New_Face'));
  FT_Done_Face         := TFT_Done_Face(GetProcedureAddress(GFreeTypeHandle, 'FT_Done_Face'));
  FT_Set_Pixel_Sizes   := TFT_Set_Pixel_Sizes(GetProcedureAddress(GFreeTypeHandle, 'FT_Set_Pixel_Sizes'));
  FT_Set_Char_Size     := TFT_Set_Char_Size(GetProcedureAddress(GFreeTypeHandle, 'FT_Set_Char_Size'));
  FT_Select_Size       := TFT_Select_Size(GetProcedureAddress(GFreeTypeHandle, 'FT_Select_Size'));
  FT_Get_Char_Index    := TFT_Get_Char_Index(GetProcedureAddress(GFreeTypeHandle, 'FT_Get_Char_Index'));
  FT_Load_Glyph        := TFT_Load_Glyph(GetProcedureAddress(GFreeTypeHandle, 'FT_Load_Glyph'));
  FT_Render_Glyph      := TFT_Render_Glyph(GetProcedureAddress(GFreeTypeHandle, 'FT_Render_Glyph'));
  FT_Get_Kerning       := TFT_Get_Kerning(GetProcedureAddress(GFreeTypeHandle, 'FT_Get_Kerning'));
  FT_Outline_Decompose := TFT_Outline_Decompose(GetProcedureAddress(GFreeTypeHandle, 'FT_Outline_Decompose'));

  GFreeTypeAvail :=
    Assigned(FT_Init_FreeType) and Assigned(FT_Done_FreeType) and
    Assigned(FT_New_Face) and Assigned(FT_Done_Face) and
    Assigned(FT_Set_Pixel_Sizes) and Assigned(FT_Set_Char_Size) and
    Assigned(FT_Select_Size) and Assigned(FT_Get_Char_Index) and
    Assigned(FT_Load_Glyph) and Assigned(FT_Render_Glyph) and
    Assigned(FT_Get_Kerning) and Assigned(FT_Outline_Decompose);

  Result := GFreeTypeAvail;
end;

function IsFreeTypeAvailable(): Boolean;
begin
  Result := EnsureFreeTypeLoaded();
end;

procedure BuildFreeTypeGamma(var ATab: array of Byte; const AGamma: Float64);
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

constructor TFloriaGlyphOutline.Create();
begin
  inherited Create();
  SetLength(FVertices, 0);
  FCount := 0;
end;

procedure TFloriaGlyphOutline.Append(const ACmd: TFloriaGlyphOutlineCmd; const AX, AY: Float64);
var
  NewCap: Int32;
begin
  if FCount >= Length(FVertices) then
  begin
    NewCap := Length(FVertices) * 2;
    if NewCap < 32 then NewCap := 32;
    SetLength(FVertices, NewCap);
  end;
  FVertices[FCount].Cmd := ACmd;
  FVertices[FCount].X := AX;
  FVertices[FCount].Y := AY;
  Inc(FCount);
end;

procedure TFloriaGlyphOutline.MoveTo(const AX, AY: Float64);
begin
  Append(fgocMoveTo, AX, AY);
end;

procedure TFloriaGlyphOutline.LineTo(const AX, AY: Float64);
begin
  Append(fgocLineTo, AX, AY);
end;

procedure TFloriaGlyphOutline.Curve3(const Cx, Cy, AX, AY: Float64);
begin
  Append(fgocCurve3, Cx, Cy);
  Append(fgocCurve3, AX, AY);
end;

procedure TFloriaGlyphOutline.Curve4(const C1x, C1y, C2x, C2y, AX, AY: Float64);
begin
  Append(fgocCurve4, C1x, C1y);
  Append(fgocCurve4, C2x, C2y);
  Append(fgocCurve4, AX, AY);
end;

function TFloriaGlyphOutline.VertexAt(const Index: Int32): TFloriaGlyphOutlineVertex;
begin
  Result := FVertices[Index];
end;

function FTDecompMoveTo(const to_: PFT_Vector; user: Pointer): cint; cdecl;
begin
  TFloriaGlyphOutline(user).MoveTo(to_^.x / 64.0, -to_^.y / 64.0);
  Result := 0;
end;

function FTDecompLineTo(const to_: PFT_Vector; user: Pointer): cint; cdecl;
begin
  TFloriaGlyphOutline(user).LineTo(to_^.x / 64.0, -to_^.y / 64.0);
  Result := 0;
end;

function FTDecompConicTo(const control, to_: PFT_Vector; user: Pointer): cint; cdecl;
begin
  TFloriaGlyphOutline(user).Curve3(control^.x / 64.0, -control^.y / 64.0, to_^.x / 64.0, -to_^.y / 64.0);
  Result := 0;
end;

function FTDecompCubicTo(const control1, control2, to_: PFT_Vector; user: Pointer): cint; cdecl;
begin
  TFloriaGlyphOutline(user).Curve4(
    control1^.x / 64.0, -control1^.y / 64.0,
    control2^.x / 64.0, -control2^.y / 64.0,
    to_^.x / 64.0, -to_^.y / 64.0);
  Result := 0;
end;

{ TFloriaFreeTypeFont }

constructor TFloriaFreeTypeFont.Create();
begin
  inherited Create();
  FLibrary := nil;
  FFace := nil;
  FLoaded := False;
  FPixelSize := 16.0;
  FHinting := True;
  FAscender := 0.0;
  FDescent := 0.0;
  FHeight := 0.0;
  FGamma := 0.75;
  BuildFreeTypeGamma(FGammaTable, FGamma);
  FHasBuckets := False;
end;

destructor TFloriaFreeTypeFont.Destroy();
begin
  Unload();
  inherited Destroy();
end;

procedure TFloriaFreeTypeFont.ClearGlyphs();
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

procedure TFloriaFreeTypeFont.Unload();
begin
  ClearGlyphs();
  if FFace <> nil then
  begin
    if EnsureFreeTypeLoaded() then
      FT_Done_Face(FFace);
    FFace := nil;
  end;
  if FLibrary <> nil then
  begin
    if EnsureFreeTypeLoaded() then
      FT_Done_FreeType(FLibrary);
    FLibrary := nil;
  end;
  FLoaded := False;
end;

function TFloriaFreeTypeFont.LoadFont(const AFontPath: string; const AFaceIndex: UInt32;
  const APixelHeight: Float64; const AGamma: Float64; const AHinting: Boolean): Boolean;
begin
  Unload();
  Result := False;
  if (AFontPath = '') or not FileExists(AFontPath) then Exit;
  if not EnsureFreeTypeLoaded() then Exit;

  if FT_Init_FreeType(@FLibrary) <> 0 then
  begin
    FLibrary := nil;
    Exit;
  end;

  if FT_New_Face(FLibrary, PChar(AFontPath), FT_Long(AFaceIndex), @FFace) <> 0 then
  begin
    FFace := nil;
    FT_Done_FreeType(FLibrary);
    FLibrary := nil;
    Exit;
  end;

  FHinting := AHinting;
  FGamma := AGamma;
  BuildFreeTypeGamma(FGammaTable, FGamma);

  FLoaded := True;
  SetPixelHeight(APixelHeight);
  Result := True;
end;

procedure TFloriaFreeTypeFont.SetPixelHeight(const APixelHeight: Float64);
var
  H64: FT_Fixed;
  DesignSpan: Float64;
begin
  if not FLoaded or (FFace = nil) then Exit;
  FPixelSize := Max(1.0, APixelHeight);
  H64 := Round(FPixelSize * 64.0);
  FT_Set_Char_Size(FFace, 0, H64, 72, 72);

  FHeight := H64 / 64.0;
  DesignSpan := FFace^.ascender - FFace^.descender;
  if DesignSpan > 0.0 then
  begin
    FAscender := (FFace^.ascender / DesignSpan) * FHeight;
    FDescent := (Abs(FFace^.descender) / DesignSpan) * FHeight;
  end
  else if FFace^.size <> nil then
  begin
    FAscender := FFace^.size^.metrics.ascender / 64.0;
    FDescent := Abs(FFace^.size^.metrics.descender / 64.0);
  end;
  ClearGlyphs();
end;

procedure TFloriaFreeTypeFont.SetGamma(const AGamma: Float64);
begin
  BuildFreeTypeGamma(FGammaTable, AGamma);
  FGamma := AGamma;
  ClearGlyphs();
end;

function TFloriaFreeTypeFont.FindCachedGlyph(const ACharCode: UInt32): PFloriaCachedGlyph;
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

procedure TFloriaFreeTypeFont.InsertCachedGlyph(G: PFloriaCachedGlyph);
var
  Idx, BIdx, Len: Int32;
begin
  Idx := Length(FGlyphs);
  SetLength(FGlyphs, Idx + 1);
  FGlyphs[Idx] := G;
  BIdx := Int32(G^.CharCode and 511);
  Len := Length(FBuckets[BIdx]);
  SetLength(FBuckets[BIdx], Len + 1);
  FBuckets[BIdx][Len] := Idx;
  FHasBuckets := True;
end;

function TFloriaFreeTypeFont.RasterizeGlyph(const ACharCode: UInt32; const WithOutline: Boolean): PFloriaCachedGlyph;
var
  GIdx: FT_UInt;
  LoadFlags: FT_Int32;
  Slot: FT_GlyphSlot;
  BW, BH, Pitch, Y, X: Int32;
  SrcRow: PByte;
  BitByte, V: Byte;
  Funcs: FT_Outline_Funcs;
begin
  Result := nil;
  if not FLoaded or (FFace = nil) then Exit;

  GIdx := FT_Get_Char_Index(FFace, ACharCode);
  LoadFlags := FT_LOAD_DEFAULT;
  if not FHinting then
    LoadFlags := LoadFlags or FT_LOAD_NO_HINTING;

  if FT_Load_Glyph(FFace, GIdx, LoadFlags) <> 0 then Exit;

  Slot := FFace^.glyph;
  New(Result);
  Result^.CharCode := ACharCode;
  Result^.GlyphIndex := GIdx;
  Result^.AdvanceX := Slot^.advance.x / 64.0;
  Result^.AdvanceY := Slot^.advance.y / 64.0;
  Result^.OffsetX := 0;
  Result^.OffsetY := 0;
  Result^.Width := 0;
  Result^.Height := 0;
  Result^.Outline := nil;

  if WithOutline and (Slot^.outline.n_contours > 0) then
  begin
    Result^.Outline := TFloriaGlyphOutline.Create();
    Funcs.move_to := @FTDecompMoveTo;
    Funcs.line_to := @FTDecompLineTo;
    Funcs.conic_to := @FTDecompConicTo;
    Funcs.cubic_to := @FTDecompCubicTo;
    Funcs.shift := 0;
    Funcs.delta := 0;
    FT_Outline_Decompose(@Slot^.outline, @Funcs, Result^.Outline);
  end;

  if FT_Render_Glyph(Slot, FT_RENDER_MODE_NORMAL) = 0 then
  begin
    BW := Int32(Slot^.bitmap.width);
    BH := Int32(Slot^.bitmap.rows);
    Pitch := Int32(Slot^.bitmap.pitch);
    if (BW > 0) and (BH > 0) and (Slot^.bitmap.buffer <> nil) then
    begin
      Result^.OffsetX := Slot^.bitmap_left;
      Result^.OffsetY := -Slot^.bitmap_top;
      Result^.Width := BW;
      Result^.Height := BH;
      SetLength(Result^.GrayData, BW * BH);

      for Y := 0 to BH - 1 do
      begin
        if Pitch >= 0 then
          SrcRow := Slot^.bitmap.buffer + (Y * Pitch)
        else
          SrcRow := Slot^.bitmap.buffer + ((BH - 1 - Y) * (-Pitch));

        if Slot^.bitmap.pixel_mode = FT_PIXEL_MODE_MONO then
        begin
          for X := 0 to BW - 1 do
          begin
            BitByte := (SrcRow + (X shr 3))^;
            if (BitByte and ($80 shr (X and 7))) <> 0 then
              V := 255
            else
              V := 0;
            Result^.GrayData[Y * BW + X] := FGammaTable[V];
          end;
        end
        else
        begin
          for X := 0 to BW - 1 do
            Result^.GrayData[Y * BW + X] := FGammaTable[(SrcRow + X)^];
        end;
      end;
    end;
  end;

  InsertCachedGlyph(Result);
end;

function TFloriaFreeTypeFont.GetGlyph(const ACharCode: UInt32; const NeedOutline: Boolean): PFloriaCachedGlyph;
var
  Slot: FT_GlyphSlot;
  LoadFlags: FT_Int32;
  Funcs: FT_Outline_Funcs;
begin
  Result := FindCachedGlyph(ACharCode);
  if Assigned(Result) then
  begin
    if NeedOutline and (Result^.Outline = nil) and FLoaded and (FFace <> nil) then
    begin
      LoadFlags := FT_LOAD_DEFAULT;
      if not FHinting then LoadFlags := LoadFlags or FT_LOAD_NO_HINTING;
      if FT_Load_Glyph(FFace, Result^.GlyphIndex, LoadFlags) = 0 then
      begin
        Slot := FFace^.glyph;
        if Slot^.outline.n_contours > 0 then
        begin
          Result^.Outline := TFloriaGlyphOutline.Create();
          Funcs.move_to := @FTDecompMoveTo;
          Funcs.line_to := @FTDecompLineTo;
          Funcs.conic_to := @FTDecompConicTo;
          Funcs.cubic_to := @FTDecompCubicTo;
          Funcs.shift := 0;
          Funcs.delta := 0;
          FT_Outline_Decompose(@Slot^.outline, @Funcs, Result^.Outline);
        end;
      end;
    end;
    Exit;
  end;

  Result := RasterizeGlyph(ACharCode, NeedOutline);
end;

procedure TFloriaFreeTypeFont.AddKerning(const APrevGlyphIdx, ACurGlyphIdx: UInt32; var AX, AY: Float64);
var
  Vec: FT_Vector;
begin
  if (not FLoaded) or (FFace = nil) or (APrevGlyphIdx = 0) or (ACurGlyphIdx = 0) then Exit;
  if (FFace^.face_flags and FT_FACE_FLAG_KERNING) = 0 then Exit;
  if FT_Get_Kerning(FFace, APrevGlyphIdx, ACurGlyphIdx, FT_KERNING_DEFAULT, @Vec) = 0 then
  begin
    AX := AX + Vec.x / 64.0;
    AY := AY + Vec.y / 64.0;
  end;
end;

end.
