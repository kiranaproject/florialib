unit Floria.Font.Engine.Test;


interface

uses
  Classes, SysUtils, blaise.testing,
  Floria.Compression.BitStream,
  Floria.Font,
  Floria.Font.Outline,
  Floria.Font.SFNT,
  Floria.Font.Raster,
  Floria.Font.Engine;

type
  TFloriaFontEngineTest = class(TTestCase)
  published
    procedure TestTrueTypeGlyphMetricsAndRaster();
    procedure TestGlyphOutlineExtraction();
    procedure TestCFFCJKFont();
    procedure TestVariableTrueTypeFont();
    procedure TestColorEmojiBitmap();
    procedure TestKerningTable();
    procedure TestSyntheticTTFCompositeAndUnload();
    procedure TestSyntheticCFFOperatorsAndCID();
    procedure TestSyntheticCBDTCBLCStrikes();
    procedure TestMalformedFontBoundsSafety();
    procedure TestRasterizerLeftEdgeAndOutlineReuse();
  end;

implementation

const
  DEJAVU_SANS = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
  NOTO_SANS_CJK = '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc';
  NOTO_COLOR_EMOJI = '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf';
  UBUNTU_VARIABLE = '/usr/share/fonts/truetype/ubuntu/Ubuntu[wdth,wght].ttf';

function CountInk(const AGlyph: PFloriaCachedGlyph): Int32;
var
  I: Int32;
begin
  Result := 0;
  if not Assigned(AGlyph) then Exit;
  for I := 0 to High(AGlyph^.GrayData) do
    if AGlyph^.GrayData[I] > 32 then
      Inc(Result);
end;

procedure TFloriaFontEngineTest.TestTrueTypeGlyphMetricsAndRaster();
var
  Engine: TFloriaFontEngine;
  GlyphA, GlyphM: PFloriaCachedGlyph;
begin
  if not FileExists(DEJAVU_SANS) then Exit;
  Engine := TFloriaFontEngine.Create();
  try
    AssertTrue('DejaVu Sans loaded', Engine.LoadFont(DEJAVU_SANS, 0, 32.0, 0.75, True));
    AssertTrue('Ascender positive', Engine.Ascender > 0.0);
    AssertTrue('Height positive', Engine.Height > 0.0);

    GlyphA := Engine.GetGlyph(Ord('A'));
    AssertTrue('Glyph A present', GlyphA <> nil);
    AssertTrue('Glyph A mapped', GlyphA^.GlyphIndex > 0);
    AssertTrue('Glyph A advance positive', GlyphA^.AdvanceX > 5.0);
    AssertTrue('Glyph A bitmap width positive', GlyphA^.Width > 0);
    AssertTrue('Glyph A bitmap height positive', GlyphA^.Height > 0);
    AssertEquals('Glyph A gray data size', GlyphA^.Width * GlyphA^.Height, Length(GlyphA^.GrayData));
    AssertTrue('Glyph A has ink', CountInk(GlyphA) > 20);

    GlyphM := Engine.GetGlyph(Ord('M'));
    AssertTrue('Glyph M advance wider than A', GlyphM^.AdvanceX > GlyphA^.AdvanceX);
    AssertTrue('Glyph M distinct raster', CountInk(GlyphM) <> CountInk(GlyphA));
  finally
    Engine := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestGlyphOutlineExtraction();
var
  Engine: TFloriaFontEngine;
  Glyph: PFloriaCachedGlyph;
  Outline: TFloriaGlyphOutline;
begin
  if not FileExists(DEJAVU_SANS) then Exit;
  Engine := TFloriaFontEngine.Create();
  try
    AssertTrue('DejaVu Sans loaded', Engine.LoadFont(DEJAVU_SANS, 0, 24.0, 0.75, True));
    Glyph := Engine.GetGlyph(Ord('B'), True);
    AssertTrue('Glyph B present', Glyph <> nil);
    Outline := Glyph^.Outline;
    AssertTrue('Glyph B outline present', Outline <> nil);
    AssertTrue('Glyph B outline has vertices', Outline.Count > 8);
    AssertTrue('First outline command is MoveTo', Outline.VertexAt(0).Cmd = fgocMoveTo);
  finally
    Engine := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestCFFCJKFont();
var
  Face: TFloriaFontFace;
  Path: TFloriaFontPath;
  Engine: TFloriaFontEngine;
  Glyph: PFloriaCachedGlyph;
  Gid: UInt32;
begin
  if not FileExists(NOTO_SANS_CJK) then Exit;
  Face := TFloriaFontFace.Create();
  try
    AssertTrue('Noto Sans CJK TTC loaded', Face.LoadFromFile(NOTO_SANS_CJK, 0));
    AssertTrue('Noto Sans CJK uses CFF outlines', Face.IsCFF);
    Gid := Face.GetGlyphIndex($65E5); // Japanese ideograph 'nichi'
    AssertTrue('CJK ideograph mapped', Gid > 0);
    AssertTrue('CJK advance positive', Face.GetAdvanceWidthDesign(Gid) > 100);
    Path := TFloriaFontPath.Create();
    try
      AssertTrue('CJK glyph path extracted', Face.GetGlyphPath(Gid, Path));
      AssertTrue('CJK glyph path has vertices', Path.Count > 8);
    finally
      Path := nil;
    end;
  finally
    Face := nil;
  end;

  Engine := TFloriaFontEngine.Create();
  try
    AssertTrue('CJK engine loaded', Engine.LoadFont(NOTO_SANS_CJK, 0, 24.0, 0.75, True));
    Glyph := Engine.GetGlyph($65E5);
    AssertTrue('CJK glyph present', Glyph <> nil);
    AssertTrue('CJK glyph advance positive', Glyph^.AdvanceX > 10.0);
    AssertTrue('CJK glyph raster has ink', CountInk(Glyph) > 20);

    // Also exercise CJK glyphs in FD 12 / complex curves (callsubr + rlinecurve)
    Glyph := Engine.GetGlyph($8A9E);
    AssertTrue('CJK glyph U+8A9E present', Glyph <> nil);
    AssertTrue('CJK glyph U+8A9E mapped', Glyph^.GlyphIndex > 0);
    AssertTrue('CJK glyph U+8A9E raster has ink', CountInk(Glyph) > 20);
  finally
    Engine := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestVariableTrueTypeFont();
var
  Engine: TFloriaFontEngine;
  Glyph: PFloriaCachedGlyph;
begin
  if not FileExists(UBUNTU_VARIABLE) then Exit;
  Engine := TFloriaFontEngine.Create();
  try
    AssertTrue('Ubuntu variable font loaded', Engine.LoadFont(UBUNTU_VARIABLE, 0, 20.0, 0.75, True));
    Glyph := Engine.GetGlyph(Ord('g'));
    AssertTrue('Variable font glyph present', Glyph <> nil);
    AssertTrue('Variable font glyph mapped', Glyph^.GlyphIndex > 0);
    AssertTrue('Variable font glyph rendered', CountInk(Glyph) > 10);
  finally
    Engine := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestColorEmojiBitmap();
var
  Face: TFloriaFontFace;
  Gid: UInt32;
  W, H, Adv: Int32;
  Png: TBytes;
begin
  if not FileExists(NOTO_COLOR_EMOJI) then Exit;
  Face := TFloriaFontFace.Create();
  try
    AssertTrue('Noto Color Emoji loaded', Face.LoadFromFile(NOTO_COLOR_EMOJI, 0));
    AssertTrue('Color bitmap tables exposed', Face.HasColorBitmaps);
    Gid := Face.GetGlyphIndex($1F4C1);
    AssertTrue('Emoji glyph mapped', Gid > 0);
    AssertTrue('Emoji PNG extracted', Face.GetColorBitmapPng(Gid, W, H, Adv, Png));
    AssertTrue('Emoji bitmap dimensions positive', (W > 0) and (H > 0));
    AssertTrue('Emoji PNG signature present', (Length(Png) > 8) and
      (Png[0] = $89) and (Png[1] = $50) and (Png[2] = $4E) and (Png[3] = $47));
  finally
    Face := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestKerningTable();
var
  Face: TFloriaFontFace;
  GidA, GidV: UInt32;
begin
  if not FileExists(DEJAVU_SANS) then Exit;
  Face := TFloriaFontFace.Create();
  try
    AssertTrue('DejaVu Sans loaded', Face.LoadFromFile(DEJAVU_SANS, 0));
    if Face.HasKerning then
    begin
      GidA := Face.GetGlyphIndex(Ord('A'));
      GidV := Face.GetGlyphIndex(Ord('V'));
      AssertTrue('AV kerning strictly negative', Face.GetKerningDesign(GidA, GidV) < 0);
    end;
  finally
    Face := nil;
  end;
end;

type
  TSynthTable = record
    Tag  : UInt32;
    Data : TBytes;
  end;

  TByteBuf = record
    Data : TBytes;
    Len  : Int32;
  end;

procedure BufInit(var ABuf: TByteBuf);
begin
  SetLength(ABuf.Data, 64);
  ABuf.Len := 0;
end;

procedure BufEnsure(var ABuf: TByteBuf; const AExtra: Int32);
var
  Cap: Int32;
begin
  Cap := Length(ABuf.Data);
  while ABuf.Len + AExtra > Cap do
  begin
    if Cap < 64 then Cap := 64 else Cap := Cap * 2;
    SetLength(ABuf.Data, Cap);
  end;
end;

procedure BufU8(var ABuf: TByteBuf; const AV: Byte);
begin
  BufEnsure(ABuf, 1);
  ABuf.Data[ABuf.Len] := AV;
  Inc(ABuf.Len);
end;

procedure BufU16(var ABuf: TByteBuf; const AV: UInt16);
begin
  BufU8(ABuf, Byte((AV shr 8) and $FF));
  BufU8(ABuf, Byte(AV and $FF));
end;

procedure BufI16(var ABuf: TByteBuf; const AV: Int16);
begin
  BufU16(ABuf, UInt16(AV));
end;

procedure BufU32(var ABuf: TByteBuf; const AV: UInt32);
begin
  BufU8(ABuf, Byte((AV shr 24) and $FF));
  BufU8(ABuf, Byte((AV shr 16) and $FF));
  BufU8(ABuf, Byte((AV shr 8) and $FF));
  BufU8(ABuf, Byte(AV and $FF));
end;

procedure BufBytes(var ABuf: TByteBuf; const ABytes: TBytes);
var
  I: Int32;
begin
  if Length(ABytes) = 0 then Exit;
  BufEnsure(ABuf, Length(ABytes));
  for I := 0 to High(ABytes) do
  begin
    ABuf.Data[ABuf.Len] := ABytes[I];
    Inc(ABuf.Len);
  end;
end;

procedure BufPatchU32(var ABuf: TByteBuf; const APos: Int32; const AV: UInt32);
begin
  ABuf.Data[APos]     := Byte((AV shr 24) and $FF);
  ABuf.Data[APos + 1] := Byte((AV shr 16) and $FF);
  ABuf.Data[APos + 2] := Byte((AV shr 8) and $FF);
  ABuf.Data[APos + 3] := Byte(AV and $FF);
end;

function BufFinish(const ABuf: TByteBuf): TBytes;
var
  I: Int32;
begin
  SetLength(Result, ABuf.Len);
  for I := 0 to ABuf.Len - 1 do
    Result[I] := ABuf.Data[I];
end;

function BuildSFNTBlob(const ASig: UInt32; const ATables: array of TSynthTable): TBytes;
var
  Buf: TByteBuf;
  N, I, CurOff, Pad: Int32;
begin
  BufInit(Buf);
  N := Length(ATables);
  BufU32(Buf, ASig);
  BufU16(Buf, UInt16(N));
  BufU16(Buf, 16);
  BufU16(Buf, 0);
  BufU16(Buf, 0);

  CurOff := 12 + N * 16;
  for I := 0 to N - 1 do
  begin
    BufU32(Buf, ATables[I].Tag);
    BufU32(Buf, 0);
    BufU32(Buf, UInt32(CurOff));
    BufU32(Buf, UInt32(Length(ATables[I].Data)));
    Pad := (Length(ATables[I].Data) + 3) and (not 3);
    Inc(CurOff, Pad);
  end;

  for I := 0 to N - 1 do
  begin
    BufBytes(Buf, ATables[I].Data);
    while (Buf.Len and 3) <> 0 do
      BufU8(Buf, 0);
  end;

  Result := BufFinish(Buf);
end;

function BuildHeadTable(const AUnitsPerEm: UInt16; const AShortLoca: Boolean): TBytes;
var
  Buf: TByteBuf;
  I: Int32;
begin
  BufInit(Buf);
  for I := 0 to 53 do BufU8(Buf, 0);
  Buf.Data[18] := Byte((AUnitsPerEm shr 8) and $FF);
  Buf.Data[19] := Byte(AUnitsPerEm and $FF);
  if not AShortLoca then
    Buf.Data[51] := 1;
  Result := BufFinish(Buf);
end;

function BuildMaxpTable(const ANumGlyphs: UInt16): TBytes;
var
  Buf: TByteBuf;
begin
  BufInit(Buf);
  BufU32(Buf, $00005000);
  BufU16(Buf, ANumGlyphs);
  Result := BufFinish(Buf);
end;

function BuildHheaTable(const ANumHMetrics: UInt16): TBytes;
var
  Buf: TByteBuf;
  I: Int32;
begin
  BufInit(Buf);
  for I := 0 to 35 do BufU8(Buf, 0);
  Buf.Data[4] := Byte((800 shr 8) and $FF);
  Buf.Data[5] := Byte(800 and $FF);
  Buf.Data[6] := Byte((UInt16(Int16(-200)) shr 8) and $FF);
  Buf.Data[7] := Byte(UInt16(Int16(-200)) and $FF);
  Buf.Data[34] := Byte((ANumHMetrics shr 8) and $FF);
  Buf.Data[35] := Byte(ANumHMetrics and $FF);
  Result := BufFinish(Buf);
end;

function BuildHmtxTable(const ANumGlyphs: Int32; const AAdvance: UInt16): TBytes;
var
  Buf: TByteBuf;
  I: Int32;
begin
  BufInit(Buf);
  for I := 0 to ANumGlyphs - 1 do
  begin
    BufU16(Buf, AAdvance);
    BufI16(Buf, 0);
  end;
  Result := BufFinish(Buf);
end;

function BuildCmapFormat4Range(const AStartChar, AEndChar: UInt16; const AStartGid: UInt16): TBytes;
var
  Buf: TByteBuf;
  Delta: Int16;
begin
  // Format 4 with 2 segments: [AStartChar..AEndChar] and sentinel $FFFF
  BufInit(Buf);
  BufU16(Buf, 0); // version
  BufU16(Buf, 1); // numTables
  BufU16(Buf, 3); // platformID = Windows
  BufU16(Buf, 1); // encodingID = Unicode BMP
  BufU32(Buf, 12); // subtable offset

  BufU16(Buf, 4); // format = 4
  BufU16(Buf, 32); // length
  BufU16(Buf, 0); // language
  BufU16(Buf, 4); // segCountX2 (2 segments)
  BufU16(Buf, 4); // searchRange
  BufU16(Buf, 1); // entrySelector
  BufU16(Buf, 0); // rangeShift

  // endCode[2]
  BufU16(Buf, AEndChar);
  BufU16(Buf, $FFFF);
  BufU16(Buf, 0); // reservedPad
  // startCode[2]
  BufU16(Buf, AStartChar);
  BufU16(Buf, $FFFF);
  // idDelta[2]
  Delta := Int16(Int32(AStartGid) - Int32(AStartChar));
  BufI16(Buf, Delta);
  BufI16(Buf, 1);
  // idRangeOffset[2]
  BufU16(Buf, 0);
  BufU16(Buf, 0);

  Result := BufFinish(Buf);
end;

procedure CffWriteInt(var ABuf: TByteBuf; const AV: Int32);
begin
  if (AV >= -107) and (AV <= 107) then
    BufU8(ABuf, Byte(AV + 139))
  else if (AV >= -32768) and (AV <= 32767) then
  begin
    BufU8(ABuf, 28);
    BufI16(ABuf, Int16(AV));
  end
  else
  begin
    BufU8(ABuf, 29);
    BufU32(ABuf, UInt32(AV));
  end;
end;

procedure CffWriteInt32Fixed5(var ABuf: TByteBuf; const AV: Int32);
begin
  BufU8(ABuf, 29);
  BufU32(ABuf, UInt32(AV));
end;

procedure CffWriteIndex(var ABuf: TByteBuf; const AItems: array of TBytes);
var
  Count, I, Off: Int32;
begin
  Count := Length(AItems);
  BufU16(ABuf, UInt16(Count));
  if Count = 0 then Exit;
  BufU8(ABuf, 4); // offSize = 4 for simplicity
  Off := 1;
  BufU32(ABuf, UInt32(Off));
  for I := 0 to Count - 1 do
  begin
    Inc(Off, Length(AItems[I]));
    BufU32(ABuf, UInt32(Off));
  end;
  for I := 0 to Count - 1 do
    BufBytes(ABuf, AItems[I]);
end;

procedure TFloriaFontEngineTest.TestSyntheticTTFCompositeAndUnload();
var
  Tables: array of TSynthTable;
  Glyf, Loca, Kern: TByteBuf;
  GOffsets: array[0..5] of Int32;
  G1, G2, G3, G4: TByteBuf;
  Face: TFloriaFontFace;
  Path: TFloriaFontPath;
  V: TFloriaFontPathVertex;
  I: Int32;
  FoundTransformedY: Boolean;
  MaxX, MaxY: Float64;
  Blob: TBytes;
begin
  // Glyph 0: empty
  // Glyph 1: simple square (0,0)-(100,200)
  BufInit(G1);
  BufI16(G1, 1); // numContours = 1
  BufI16(G1, 0); BufI16(G1, 0); BufI16(G1, 100); BufI16(G1, 200);
  BufU16(G1, 3); // endPts[0] = 3
  BufU16(G1, 0); // instructionLength = 0
  // flags: all on-curve + x-short + x-positive (except x=0 same), use 16-bit signed dx/dy for clarity:
  // flag = $01 (on curve only)
  BufU8(G1, $01); BufU8(G1, $01); BufU8(G1, $01); BufU8(G1, $01);
  // dx: 0, 100, 0, -100
  BufI16(G1, 0); BufI16(G1, 100); BufI16(G1, 0); BufI16(G1, -100);
  // dy: 0, 0, 200, 0
  BufI16(G1, 0); BufI16(G1, 0); BufI16(G1, 200); BufI16(G1, 0);
  while (G1.Len and 1) <> 0 do BufU8(G1, 0);

  // Glyph 2: composite referencing Glyph 1 with WE_HAVE_A_TWO_BY_TWO:
  // xscale=1.0 (16384), scale01=0.5 (8192), scale10=0.0 (0), yscale=1.0 (16384)
  // ARGS_ARE_XY_VALUES ($0002) | WE_HAVE_A_TWO_BY_TWO ($0080) = $0082
  BufInit(G2);
  BufI16(G2, -1); // composite
  BufI16(G2, 0); BufI16(G2, 0); BufI16(G2, 100); BufI16(G2, 250);
  BufU16(G2, $0082);
  BufU16(G2, 1); // comp glyph 1
  BufU8(G2, 0); BufU8(G2, 0); // dx=0, dy=0
  BufI16(G2, 16384); // xscale = 1.0
  BufI16(G2, 8192);  // scale01 = 0.5 -> y' = 0.5*x + y
  BufI16(G2, 0);     // scale10 = 0.0 -> x' = x + 0*y
  BufI16(G2, 16384); // yscale = 1.0
  while (G2.Len and 1) <> 0 do BufU8(G2, 0);

  // Glyph 3: composite referencing Glyph 1 with ARGS_ARE_XY_VALUES CLEAR (point indices 99, 77)
  BufInit(G3);
  BufI16(G3, -1);
  BufI16(G3, 0); BufI16(G3, 0); BufI16(G3, 100); BufI16(G3, 200);
  BufU16(G3, $0000); // ARGS_ARE_XY_VALUES clear
  BufU16(G3, 1);
  BufU8(G3, 99); BufU8(G3, 77);
  while (G3.Len and 1) <> 0 do BufU8(G3, 0);

  // Glyph 4: malformed non-monotonic endPtsOfContours [3, 1, 5]
  BufInit(G4);
  BufI16(G4, 3); // 3 contours
  BufI16(G4, 0); BufI16(G4, 0); BufI16(G4, 50); BufI16(G4, 50);
  BufU16(G4, 3); BufU16(G4, 1); BufU16(G4, 5); // non-monotonic!
  BufU16(G4, 0); // instrLen
  for I := 0 to 5 do BufU8(G4, $01);
  for I := 0 to 5 do BufI16(G4, 10);
  for I := 0 to 5 do BufI16(G4, 10);
  while (G4.Len and 1) <> 0 do BufU8(G4, 0);

  BufInit(Glyf);
  GOffsets[0] := 0;
  GOffsets[1] := 0;
  BufBytes(Glyf, BufFinish(G1)); GOffsets[2] := Glyf.Len;
  BufBytes(Glyf, BufFinish(G2)); GOffsets[3] := Glyf.Len;
  BufBytes(Glyf, BufFinish(G3)); GOffsets[4] := Glyf.Len;
  BufBytes(Glyf, BufFinish(G4)); GOffsets[5] := Glyf.Len;

  BufInit(Loca);
  for I := 0 to 5 do
    BufU16(Loca, UInt16(GOffsets[I] div 2));

  // kern table v0 format 0: pair (1, 2) -> -42
  BufInit(Kern);
  BufU16(Kern, 0); // version
  BufU16(Kern, 1); // nTables
  BufU16(Kern, 0); // subtable version
  BufU16(Kern, 20); // length (14 + 6)
  BufU16(Kern, $0001); // format 0, horizontal
  BufU16(Kern, 1); // nPairs
  BufU16(Kern, 6); // searchRange
  BufU16(Kern, 0); // entrySelector
  BufU16(Kern, 0); // rangeShift
  BufU16(Kern, 1); // left
  BufU16(Kern, 2); // right
  BufI16(Kern, -42); // value

  SetLength(Tables, 8);
  Tables[0].Tag := $68656164; Tables[0].Data := BuildHeadTable(1000, True);
  Tables[1].Tag := $6D617870; Tables[1].Data := BuildMaxpTable(5);
  Tables[2].Tag := $68686561; Tables[2].Data := BuildHheaTable(5);
  Tables[3].Tag := $686D7478; Tables[3].Data := BuildHmtxTable(5, 600);
  Tables[4].Tag := $636D6170; Tables[4].Data := BuildCmapFormat4Range(Ord('A'), Ord('D'), 1);
  Tables[5].Tag := $6C6F6361; Tables[5].Data := BufFinish(Loca);
  Tables[6].Tag := $676C7966; Tables[6].Data := BufFinish(Glyf);
  Tables[7].Tag := $6B65726E; Tables[7].Data := BufFinish(Kern);

  Blob := BuildSFNTBlob($00010000, Tables);

  Face := TFloriaFontFace.Create();
  Path := TFloriaFontPath.Create();
  try
    AssertTrue('Synthetic TTF loaded', Face.LoadFromBytes(Blob, 0));
    AssertEquals('Glyph A index', 1, Int32(Face.GetGlyphIndex(Ord('A'))));
    AssertEquals('Glyph B index', 2, Int32(Face.GetGlyphIndex(Ord('B'))));
    AssertEquals('Kern A-B', -42, Face.GetKerningDesign(1, 2));

    // Check Glyph 2 composite 2x2 matrix: (100, 200) -> (100, 250)
    AssertTrue('Composite glyph 2 extracted', Face.GetGlyphPath(2, Path));
    FoundTransformedY := False;
    MaxX := -1.0e9;
    MaxY := -1.0e9;
    for I := 0 to Path.Count - 1 do
    begin
      V := Path.VertexAt(I);
      if V.Cmd = fpcClose then Continue;
      if V.X > MaxX then MaxX := V.X;
      if V.Y > MaxY then MaxY := V.Y;
      if (Abs(V.X - 100.0) < 0.01) and (Abs(V.Y - 250.0) < 0.01) then
        FoundTransformedY := True;
    end;
    AssertTrue('Composite 2x2 not transposed (100,250 present)', FoundTransformedY);
    AssertTrue('Composite MaxX stays 100 (no x-shear from scale01)', Abs(MaxX - 100.0) < 0.01);
    AssertTrue('Composite MaxY reaches 250', Abs(MaxY - 250.0) < 0.01);

    // Check Glyph 3 (ARGS_ARE_XY_VALUES clear) falls back to (0, 0) instead of (99, 77)
    AssertTrue('Point-match fallback glyph 3 extracted', Face.GetGlyphPath(3, Path));
    MaxX := -1.0e9;
    for I := 0 to Path.Count - 1 do
    begin
      V := Path.VertexAt(I);
      if (V.Cmd <> fpcClose) and (V.X > MaxX) then MaxX := V.X;
    end;
    AssertTrue('Point-match fallback MaxX is 100', Abs(MaxX - 100.0) < 0.01);

    // Check Glyph 4 malformed non-monotonic endPts does not crash
    AssertTrue('Malformed contour glyph 4 handled', Face.GetGlyphPath(4, Path));

    // Check Unload resets state and GetGlyphIndex checks FLoaded
    Face.Unload();
    AssertFalse('Unloaded flag false', Face.Loaded);
    AssertEquals('GetGlyphIndex after Unload returns 0', 0, Int32(Face.GetGlyphIndex(Ord('A'))));
  finally
    Path := nil;
    Face := nil;
  end;
end;

function BuildSyntheticCFFBlob(const AUseFDSelectFormat0: Boolean): TBytes;
var
  CFF, TopDict, FD0, FD1, Priv1, Subr0, FDSelectBuf: TByteBuf;
  CS0, CS1, CS2, CS3, CS4: TByteBuf;
  TopDictBytes, FD0Bytes, FD1Bytes, Priv1Bytes: TBytes;
  CSItems, FDItems, SubrItems, NameItems, EmptyItems: array of TBytes;
  CSPatchPos, FDArrayPatchPos, FDSelectPatchPos, PrivOffPatchPos, SubrRelPatchPos: Int32;
  CSOffset, FDArrayOffset, FDSelectOffset, Priv1Offset, SubrsOffset: Int32;
  Tables: array of TSynthTable;
begin
  // Build CharStrings
  // CS0: .notdef
  BufInit(CS0);
  BufU8(CS0, 14);

  // CS1: rlinecurve (op 25): 0 0 rmoveto, 100 0 (line), 0 100 100 100 100 0 (curve), endchar
  BufInit(CS1);
  CffWriteInt(CS1, 0); CffWriteInt(CS1, 0); BufU8(CS1, 21); // rmoveto
  CffWriteInt(CS1, 100); CffWriteInt(CS1, 0);
  CffWriteInt(CS1, 0); CffWriteInt(CS1, 100);
  CffWriteInt(CS1, 100); CffWriteInt(CS1, 100);
  CffWriteInt(CS1, 100); CffWriteInt(CS1, 0);
  BufU8(CS1, 25); // rlinecurve
  BufU8(CS1, 14); // endchar

  // CS2 (FD 1): sqrt(-4), put(150, 3), ifelse(30.5, 50, 10, 20), get(3), callsubr(0) -> endchar inside subr
  BufInit(CS2);
  CffWriteInt(CS2, -4); BufU8(CS2, 12); BufU8(CS2, 26); // sqrt(-4) -> 0
  BufU8(CS2, 12); BufU8(CS2, 18); // drop
  CffWriteInt(CS2, 150); CffWriteInt(CS2, 3); BufU8(CS2, 12); BufU8(CS2, 20); // put: Transient[3] := 150
  // ifelse: push 30.5, 50, 10, 20 -> returns 30.5 since 10 <= 20
  BufU8(CS2, 255); BufU32(CS2, UInt32(Round(30.5 * 65536.0)));
  CffWriteInt(CS2, 50);
  CffWriteInt(CS2, 10);
  CffWriteInt(CS2, 20);
  BufU8(CS2, 12); BufU8(CS2, 22); // ifelse -> 30.5
  CffWriteInt(CS2, 0); // dx = 0, dy = 30.5 -> rmoveto(0, 30.5)
  // swap via exch so dx=0, dy=30.5:
  BufU8(CS2, 12); BufU8(CS2, 28); // exch
  BufU8(CS2, 21); // rmoveto(0, 30.5)
  CffWriteInt(CS2, 3); BufU8(CS2, 12); BufU8(CS2, 21); // get(3) -> 150
  BufU8(CS2, 6); // hlineto(150) -> (150, 30.5) in charstring units -> (300, 61) with 2x FD1 FontMatrix!
  CffWriteInt(CS2, -107); // subr 0 (bias 107 for < 1240 subrs)
  BufU8(CS2, 10); // callsubr
  // Trailing line that MUST NOT execute after endchar inside subr:
  CffWriteInt(CS2, 500); CffWriteInt(CS2, 500); BufU8(CS2, 5);
  BufU8(CS2, 14);

  // CS3: two contours to check fpcClose between contours
  BufInit(CS3);
  CffWriteInt(CS3, 0); CffWriteInt(CS3, 0); BufU8(CS3, 21);
  CffWriteInt(CS3, 50); CffWriteInt(CS3, 0); BufU8(CS3, 5);
  CffWriteInt(CS3, 0); CffWriteInt(CS3, 50); BufU8(CS3, 5);
  CffWriteInt(CS3, 100); CffWriteInt(CS3, 100); BufU8(CS3, 21);
  CffWriteInt(CS3, 40); CffWriteInt(CS3, 0); BufU8(CS3, 5);
  BufU8(CS3, 14);

  // CS4: flex1 with fractional 0.5 dy sum
  BufInit(CS4);
  CffWriteInt(CS4, 0); CffWriteInt(CS4, 0); BufU8(CS4, 21);
  CffWriteInt(CS4, 10); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 10); BufU8(CS4, 255); BufU32(CS4, 32768); // 0.5
  CffWriteInt(CS4, 10); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 10); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 10); BufU8(CS4, 255); BufU32(CS4, UInt32(Int32(-32768))); // -0.5
  CffWriteInt(CS4, 10); // dx6 (sum dx = 50 > sum dy = 0,Wait: let's make sum dy = 0.5!)
  BufU8(CS4, 12); BufU8(CS4, 37); // flex1
  BufU8(CS4, 14);

  // Fix CS4 so dy sum is fractional 0.5 (not 0):
  BufInit(CS4);
  CffWriteInt(CS4, 0); CffWriteInt(CS4, 0); BufU8(CS4, 21);
  CffWriteInt(CS4, 20); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 20); BufU8(CS4, 255); BufU32(CS4, 32768); // +0.5
  CffWriteInt(CS4, 20); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 20); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 20); CffWriteInt(CS4, 0);
  CffWriteInt(CS4, 20); // dx6 -> final point y = -(0.5) = -0.5!
  BufU8(CS4, 12); BufU8(CS4, 37);
  BufU8(CS4, 14);

  SetLength(CSItems, 5);
  CSItems[0] := BufFinish(CS0);
  CSItems[1] := BufFinish(CS1);
  CSItems[2] := BufFinish(CS2);
  CSItems[3] := BufFinish(CS3);
  CSItems[4] := BufFinish(CS4);

  // Local Subr 0 for FD1: 0 50 rlineto endchar
  BufInit(Subr0);
  CffWriteInt(Subr0, 0); CffWriteInt(Subr0, 50); BufU8(Subr0, 5);
  BufU8(Subr0, 14);
  SetLength(SubrItems, 1);
  SubrItems[0] := BufFinish(Subr0);

  // Priv1: LocalSubrs (op 19) with 5-byte offset placeholder
  BufInit(Priv1);
  SubrRelPatchPos := 0;
  CffWriteInt32Fixed5(Priv1, 0);
  BufU8(Priv1, 19);
  Priv1Bytes := BufFinish(Priv1);

  // FD0 dict: Private (18) = 0, 0
  BufInit(FD0);
  CffWriteInt(FD0, 0); CffWriteInt(FD0, 0); BufU8(FD0, 18);
  FD0Bytes := BufFinish(FD0);

  // FD1 dict: FontMatrix (12 7) = [0.002 0 0 0.002 0 0] + Private (18)
  // Wait: Top DICT default matrix is [0.001 0 0 0.001 0 0], so if FD1 has [2 0 0 2 0 0],
  // combined with Top DICT [0.001 ...] * UnitsPerEm(1000) -> 2x scale!
  BufInit(FD1);
  CffWriteInt(FD1, 2); CffWriteInt(FD1, 0); CffWriteInt(FD1, 0);
  CffWriteInt(FD1, 2); CffWriteInt(FD1, 0); CffWriteInt(FD1, 0);
  BufU8(FD1, 12); BufU8(FD1, 7);
  CffWriteInt(FD1, Length(Priv1Bytes));
  PrivOffPatchPos := FD1.Len;
  CffWriteInt32Fixed5(FD1, 0);
  BufU8(FD1, 18);
  FD1Bytes := BufFinish(FD1);

  SetLength(FDItems, 2);
  FDItems[0] := FD0Bytes;
  FDItems[1] := FD1Bytes;

  // Top DICT: ROS (12 30), CharStrings (17), FDArray (12 36), FDSelect (12 37)
  BufInit(TopDict);
  CffWriteInt(TopDict, 391); CffWriteInt(TopDict, 392); CffWriteInt(TopDict, 0);
  BufU8(TopDict, 12); BufU8(TopDict, 30);
  CSPatchPos := TopDict.Len;
  CffWriteInt32Fixed5(TopDict, 0); BufU8(TopDict, 17);
  FDArrayPatchPos := TopDict.Len;
  CffWriteInt32Fixed5(TopDict, 0); BufU8(TopDict, 12); BufU8(TopDict, 36);
  FDSelectPatchPos := TopDict.Len;
  CffWriteInt32Fixed5(TopDict, 0); BufU8(TopDict, 12); BufU8(TopDict, 37);
  TopDictBytes := BufFinish(TopDict);

  // FDSelect
  BufInit(FDSelectBuf);
  if AUseFDSelectFormat0 then
  begin
    BufU8(FDSelectBuf, 0);
    BufU8(FDSelectBuf, 0); // gid 0 -> FD 0
    BufU8(FDSelectBuf, 0); // gid 1 -> FD 0
    BufU8(FDSelectBuf, 1); // gid 2 -> FD 1
    BufU8(FDSelectBuf, 0); // gid 3 -> FD 0
    BufU8(FDSelectBuf, 0); // gid 4 -> FD 0
  end
  else
  begin
    BufU8(FDSelectBuf, 3);
    BufU16(FDSelectBuf, 3); // 3 ranges
    BufU16(FDSelectBuf, 0); BufU8(FDSelectBuf, 0); // 0..1 -> FD 0
    BufU16(FDSelectBuf, 2); BufU8(FDSelectBuf, 1); // 2..2 -> FD 1
    BufU16(FDSelectBuf, 3); BufU8(FDSelectBuf, 0); // 3..4 -> FD 0
    BufU16(FDSelectBuf, 5); // sentinel
  end;

  // Assemble CFF
  BufInit(CFF);
  BufU8(CFF, 1); BufU8(CFF, 0); BufU8(CFF, 4); BufU8(CFF, 1); // header
  SetLength(NameItems, 1);
  SetLength(NameItems[0], 4);
  NameItems[0][0] := Ord('T'); NameItems[0][1] := Ord('e');
  NameItems[0][2] := Ord('s'); NameItems[0][3] := Ord('t');
  CffWriteIndex(CFF, NameItems);

  // Top DICT INDEX (remember exact offset of TopDictBytes inside CFF)
  BufU16(CFF, 1);
  BufU8(CFF, 4);
  BufU32(CFF, 1);
  BufU32(CFF, UInt32(1 + Length(TopDictBytes)));
  // Adjust patch positions to CFF coordinates:
  CSPatchPos := CFF.Len + CSPatchPos;
  FDArrayPatchPos := CFF.Len + FDArrayPatchPos;
  FDSelectPatchPos := CFF.Len + FDSelectPatchPos;
  BufBytes(CFF, TopDictBytes);

  SetLength(EmptyItems, 0);
  CffWriteIndex(CFF, EmptyItems); // String INDEX
  CffWriteIndex(CFF, EmptyItems); // Global Subrs INDEX

  CSOffset := CFF.Len;
  CffWriteIndex(CFF, CSItems);

  // Priv1 + LocalSubrs
  Priv1Offset := CFF.Len;
  SubrRelPatchPos := CFF.Len + SubrRelPatchPos;
  BufBytes(CFF, Priv1Bytes);
  SubrsOffset := CFF.Len;
  CffWriteIndex(CFF, SubrItems);

  // Patch Priv1 LocalSubrs relative offset (relative to Priv1Offset)
  BufPatchU32(CFF, SubrRelPatchPos + 1, UInt32(SubrsOffset - Priv1Offset));

  // Patch FD1 Private offset inside FDItems[1] before writing FDArray
  FD1Bytes[PrivOffPatchPos + 1] := Byte((UInt32(Priv1Offset) shr 24) and $FF);
  FD1Bytes[PrivOffPatchPos + 2] := Byte((UInt32(Priv1Offset) shr 16) and $FF);
  FD1Bytes[PrivOffPatchPos + 3] := Byte((UInt32(Priv1Offset) shr 8) and $FF);
  FD1Bytes[PrivOffPatchPos + 4] := Byte(UInt32(Priv1Offset) and $FF);
  FDItems[1] := FD1Bytes;

  FDArrayOffset := CFF.Len;
  CffWriteIndex(CFF, FDItems);

  FDSelectOffset := CFF.Len;
  BufBytes(CFF, BufFinish(FDSelectBuf));

  // Patch Top DICT offsets
  BufPatchU32(CFF, CSPatchPos + 1, UInt32(CSOffset));
  BufPatchU32(CFF, FDArrayPatchPos + 1, UInt32(FDArrayOffset));
  BufPatchU32(CFF, FDSelectPatchPos + 1, UInt32(FDSelectOffset));

  SetLength(Tables, 6);
  Tables[0].Tag := $68656164; Tables[0].Data := BuildHeadTable(1000, True);
  Tables[1].Tag := $6D617870; Tables[1].Data := BuildMaxpTable(5);
  Tables[2].Tag := $68686561; Tables[2].Data := BuildHheaTable(5);
  Tables[3].Tag := $686D7478; Tables[3].Data := BuildHmtxTable(5, 600);
  Tables[4].Tag := $636D6170; Tables[4].Data := BuildCmapFormat4Range(Ord('A'), Ord('D'), 1);
  Tables[5].Tag := $43464620; Tables[5].Data := BufFinish(CFF);

  Result := BuildSFNTBlob($4F54544F, Tables);
end;

procedure TFloriaFontEngineTest.TestSyntheticCFFOperatorsAndCID();
var
  Blob3, Blob0: TBytes;
  Face: TFloriaFontFace;
  Path: TFloriaFontPath;
  V: TFloriaFontPathVertex;
  I, CloseCount, Curve4Count: Int32;
  Found300_61, Found300_161, Found500, FoundFracFlex: Boolean;
begin
  Blob3 := BuildSyntheticCFFBlob(False);
  Blob0 := BuildSyntheticCFFBlob(True);

  Face := TFloriaFontFace.Create();
  Path := TFloriaFontPath.Create();
  try
    AssertTrue('Synthetic CFF (FDSelect fmt 3) loaded', Face.LoadFromBytes(Blob3, 0));
    AssertTrue('IsCFF true', Face.IsCFF);

    // 1. rlinecurve (glyph 1): must emit line AND trailing curve4
    AssertTrue('Glyph 1 path extracted', Face.GetGlyphPath(1, Path));
    Curve4Count := 0;
    for I := 0 to Path.Count - 1 do
      if Path.VertexAt(I).Cmd = fpcCurve4 then
        Inc(Curve4Count);
    AssertTrue('rlinecurve emitted cubic curve4', Curve4Count = 3);

    // 2. FDSelect fmt 3 + FD1 FontMatrix(2x) + put/get + ifelse(30.5) + sqrt(-4) + callsubr(endchar)
    AssertTrue('Glyph 2 path extracted', Face.GetGlyphPath(2, Path));
    Found300_61 := False;
    Found300_161 := False;
    Found500 := False;
    for I := 0 to Path.Count - 1 do
    begin
      V := Path.VertexAt(I);
      if V.Cmd = fpcClose then Continue;
      // (150, 30.5) * 2 = (300, 61); after subr rlineto(0, 50) -> (150, 80.5) * 2 = (300, 161)
      if (Abs(V.X - 300.0) < 0.1) and (Abs(V.Y - 61.0) < 0.1) then
        Found300_61 := True;
      if (Abs(V.X - 300.0) < 0.1) and (Abs(V.Y - 161.0) < 0.1) then
        Found300_161 := True;
      if V.X > 500.0 then
        Found500 := True;
    end;
    AssertTrue('FD1 put/get/ifelse/FontMatrix reached (300, 61)', Found300_61);
    AssertTrue('FD1 callsubr reached (300, 161)', Found300_161);
    AssertFalse('endchar inside callsubr halted trailing rlineto', Found500);

    // 3. Implicit ClosePolygon between two subpaths
    AssertTrue('Glyph 3 path extracted', Face.GetGlyphPath(3, Path));
    CloseCount := 0;
    for I := 0 to Path.Count - 1 do
      if Path.VertexAt(I).Cmd = fpcClose then
        Inc(CloseCount);
    AssertEquals('Two subpaths emit 2 fpcClose markers', 2, CloseCount);

    // 4. flex1 preserves fractional 0.5 coordinate
    AssertTrue('Glyph 4 path extracted', Face.GetGlyphPath(4, Path));
    FoundFracFlex := False;
    for I := 0 to Path.Count - 1 do
    begin
      V := Path.VertexAt(I);
      if (V.Cmd = fpcCurve4) and (Abs(V.X - 120.0) < 0.05) and (Abs(V.Y) < 0.05) then
        FoundFracFlex := True;
    end;
    AssertTrue('flex1 returns to baseline (120, 0) via fractional -0.5 dy', FoundFracFlex);

    // 5. FDSelect Format 0 maps gid 2 to FD 1 as well
    AssertTrue('Synthetic CFF (FDSelect fmt 0) loaded', Face.LoadFromBytes(Blob0, 0));
    AssertTrue('Glyph 2 (fmt 0) path extracted', Face.GetGlyphPath(2, Path));
    Found300_161 := False;
    for I := 0 to Path.Count - 1 do
    begin
      V := Path.VertexAt(I);
      if (V.Cmd <> fpcClose) and (Abs(V.X - 300.0) < 0.1) and (Abs(V.Y - 161.0) < 0.1) then
        Found300_161 := True;
    end;
    AssertTrue('FDSelect Format 0 routed gid 2 to FD 1', Found300_161);
  finally
    Path := nil;
    Face := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestSyntheticCBDTCBLCStrikes();
var
  Cblc, Cbdt: TByteBuf;
  Png1, Png2, OutPng: TBytes;
  Tables: array of TSynthTable;
  Blob: TBytes;
  Face: TFloriaFontFace;
  W, H, Adv, I: Int32;
  IdxArr0Off, IdxArr1Off, Img2Off: Int32;
begin
  // Minimal valid-looking PNG signature payloads (differentiated by byte[8])
  SetLength(Png1, 12);
  Png1[0] := $89; Png1[1] := $50; Png1[2] := $4E; Png1[3] := $47;
  Png1[4] := $0D; Png1[5] := $0A; Png1[6] := $1A; Png1[7] := $0A;
  Png1[8] := $11; Png1[9] := $22; Png1[10] := $33; Png1[11] := $44;

  SetLength(Png2, 16);
  for I := 0 to 7 do Png2[I] := Png1[I];
  Png2[8] := $AA; Png2[9] := $BB; Png2[10] := $CC; Png2[11] := $DD;
  Png2[12] := $EE; Png2[13] := $FF; Png2[14] := $01; Png2[15] := $02;

  // CBDT: 4-byte version ($00020000)
  BufInit(Cbdt);
  BufU32(Cbdt, $00020000);
  // Strike 0 glyph 1: Format 19 (uint32 dataLen + PNG)
  BufU32(Cbdt, UInt32(Length(Png1)));
  BufBytes(Cbdt, Png1);
  // Strike 1 glyph 1: Format 18 (bigGlyphMetrics 8 bytes + uint32 dataLen + PNG)
  Img2Off := Cbdt.Len;
  BufU8(Cbdt, 96); // height
  BufU8(Cbdt, 96); // width
  BufU8(Cbdt, 0);  // horiBearingX
  BufU8(Cbdt, 80); // horiBearingY
  BufU8(Cbdt, 200); // horiAdvance (> 127, unsigned!)
  BufU8(Cbdt, 0); BufU8(Cbdt, 0); BufU8(Cbdt, 0);
  BufU32(Cbdt, UInt32(Length(Png2)));
  BufBytes(Cbdt, Png2);

  // CBLC: 2 strikes (header 8 bytes + 2 * 48 = 104 bytes)
  IdxArr0Off := 104;
  IdxArr1Off := 104 + 8 + 20; // 1 entry (8) + fmt 2 subtable (20) = 28

  BufInit(Cblc);
  BufU32(Cblc, $00020000); // version 2.0
  BufU32(Cblc, 2); // numSizes

  // Strike 0 (32 ppem): CBLC Format 2 + CBDT Format 19
  BufU32(Cblc, UInt32(IdxArr0Off));
  BufU32(Cblc, 28); // indexTablesSize
  BufU32(Cblc, 1);  // numberOfIndexSubTables
  BufU32(Cblc, 0);  // colorRef
  for I := 0 to 23 do BufU8(Cblc, 0); // hori + vert SbitLineMetrics
  BufU16(Cblc, 1); BufU16(Cblc, 1); // startGlyph=1, endGlyph=1
  BufU8(Cblc, 32); BufU8(Cblc, 32); // ppemX, ppemY
  BufU8(Cblc, 32); BufU8(Cblc, 1);  // bitDepth, flags

  // Strike 1 (96 ppem): CBLC Format 4 + CBDT Format 18
  BufU32(Cblc, UInt32(IdxArr1Off));
  BufU32(Cblc, 28);
  BufU32(Cblc, 1);
  BufU32(Cblc, 0);
  for I := 0 to 23 do BufU8(Cblc, 0);
  BufU16(Cblc, 1); BufU16(Cblc, 1);
  BufU8(Cblc, 96); BufU8(Cblc, 96);
  BufU8(Cblc, 32); BufU8(Cblc, 1);

  // IndexSubTableArray 0 (at 104)
  BufU16(Cblc, 1); BufU16(Cblc, 1); BufU32(Cblc, 8);
  // IndexSubTable Format 2 (at 112)
  BufU16(Cblc, 2);  // indexFormat = 2
  BufU16(Cblc, 19); // imageFormat = 19
  BufU32(Cblc, 4);  // imageDataOffset
  BufU32(Cblc, UInt32(4 + Length(Png1))); // imageSize
  BufU8(Cblc, 32); BufU8(Cblc, 32); BufU8(Cblc, 0); BufU8(Cblc, 28);
  BufU8(Cblc, 160); // horiAdvance = 160 (> 127, unsigned!)
  BufU8(Cblc, 0); BufU8(Cblc, 0); BufU8(Cblc, 0);

  // IndexSubTableArray 1 (at 132)
  BufU16(Cblc, 1); BufU16(Cblc, 1); BufU32(Cblc, 8);
  // IndexSubTable Format 4 (at 140)
  BufU16(Cblc, 4);  // indexFormat = 4
  BufU16(Cblc, 18); // imageFormat = 18
  BufU32(Cblc, UInt32(Img2Off)); // imageDataOffset
  BufU32(Cblc, 1);  // numGlyphs = 1
  BufU16(Cblc, 1); BufU16(Cblc, 0); // glyph 1 at rel 0
  BufU16(Cblc, 0); BufU16(Cblc, UInt16(12 + Length(Png2))); // sentinel pair!

  SetLength(Tables, 6);
  Tables[0].Tag := $68656164; Tables[0].Data := BuildHeadTable(1000, True);
  Tables[1].Tag := $6D617870; Tables[1].Data := BuildMaxpTable(2);
  Tables[2].Tag := $68686561; Tables[2].Data := BuildHheaTable(2);
  Tables[3].Tag := $686D7478; Tables[3].Data := BuildHmtxTable(2, 1000);
  Tables[4].Tag := $43424C43; Tables[4].Data := BufFinish(Cblc);
  Tables[5].Tag := $43424454; Tables[5].Data := BufFinish(Cbdt);

  Blob := BuildSFNTBlob($00010000, Tables);
  Face := TFloriaFontFace.Create();
  try
    AssertTrue('Synthetic CBDT/CBLC font loaded', Face.LoadFromBytes(Blob, 0));
    AssertTrue('HasColorBitmaps true', Face.HasColorBitmaps);

    // Target 30 ppem -> picks Strike 0 (32 ppem, Format 19, unsigned advance 160)
    AssertTrue('Strike 32 extracted', Face.GetColorBitmapPng(1, W, H, Adv, OutPng, 30));
    AssertEquals('Strike 32 width', 32, W);
    AssertEquals('Strike 32 height', 32, H);
    AssertEquals('Strike 32 unsigned advance', 160, Adv);
    AssertEquals('Strike 32 PNG len', Length(Png1), Length(OutPng));
    AssertEquals('Strike 32 PNG payload byte', $11, OutPng[8]);

    // Target 90 ppem -> picks Strike 1 (96 ppem, Format 18, Format 4, unsigned advance 200)
    AssertTrue('Strike 96 extracted', Face.GetColorBitmapPng(1, W, H, Adv, OutPng, 90));
    AssertEquals('Strike 96 width', 96, W);
    AssertEquals('Strike 96 height', 96, H);
    AssertEquals('Strike 96 unsigned advance', 200, Adv);
    AssertEquals('Strike 96 PNG len', Length(Png2), Length(OutPng));
    AssertEquals('Strike 96 PNG payload byte', $AA, OutPng[8]);
  finally
    Face := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestMalformedFontBoundsSafety();
var
  Buf, CmapBuf, KernBuf, GlyfBuf, LocaBuf: TByteBuf;
  Tables: array of TSynthTable;
  Blob: TBytes;
  Face: TFloriaFontFace;
  Path: TFloriaFontPath;
begin
  // Build SFNT with crafted overflow-prone cmap, truncated kern, and truncated glyf
  BufInit(CmapBuf);
  BufU16(CmapBuf, 0); BufU16(CmapBuf, 1);
  BufU16(CmapBuf, 3); BufU16(CmapBuf, 10);
  BufU32(CmapBuf, $7FFFFFFF); // huge SubRel!

  BufInit(KernBuf);
  BufU16(KernBuf, 0); BufU16(KernBuf, 1);
  BufU16(KernBuf, 0); BufU16(KernBuf, 20);
  BufU16(KernBuf, 1); BufU16(KernBuf, 5000); // NPairs exceeds table length

  // Truncated simple glyph claiming 100 points in 2 bytes
  BufInit(GlyfBuf);
  BufI16(GlyfBuf, 1);
  BufI16(GlyfBuf, 0); BufI16(GlyfBuf, 0); BufI16(GlyfBuf, 10); BufI16(GlyfBuf, 10);
  BufU16(GlyfBuf, 99); // endPts[0] = 99
  BufU16(GlyfBuf, 0);  // instrLen = 0
  BufU8(GlyfBuf, $01); // only 1 flag byte

  BufInit(LocaBuf);
  BufU16(LocaBuf, 0);
  BufU16(LocaBuf, 0);
  BufU16(LocaBuf, UInt16(GlyfBuf.Len div 2));

  SetLength(Tables, 8);
  Tables[0].Tag := $68656164; Tables[0].Data := BuildHeadTable(1000, True);
  Tables[1].Tag := $6D617870; Tables[1].Data := BuildMaxpTable(2);
  Tables[2].Tag := $68686561; Tables[2].Data := BuildHheaTable(2);
  Tables[3].Tag := $686D7478; Tables[3].Data := BuildHmtxTable(2, 500);
  Tables[4].Tag := $636D6170; Tables[4].Data := BufFinish(CmapBuf);
  Tables[5].Tag := $6B65726E; Tables[5].Data := BufFinish(KernBuf);
  Tables[6].Tag := $6C6F6361; Tables[6].Data := BufFinish(LocaBuf);
  Tables[7].Tag := $676C7966; Tables[7].Data := BufFinish(GlyfBuf);

  Blob := BuildSFNTBlob($00010000, Tables);
  Face := TFloriaFontFace.Create();
  Path := TFloriaFontPath.Create();
  try
    AssertTrue('Malformed cmap/kern/glyf font loaded safely', Face.LoadFromBytes(Blob, 0));
    AssertEquals('Crafted cmap lookup returns 0', 0, Int32(Face.GetGlyphIndex(Ord('A'))));
    AssertEquals('Truncated kern lookup returns 0', 0, Face.GetKerningDesign(0, 1));
    Face.GetGlyphPath(1, Path);
    AssertTrue('Truncated glyf did not crash', True);

    // Out-of-bounds table directory entry
    BufInit(Buf);
    BufU32(Buf, $00010000);
    BufU16(Buf, 1); BufU16(Buf, 16); BufU16(Buf, 0); BufU16(Buf, 0);
    BufU32(Buf, $68656164); BufU32(Buf, 0);
    BufU32(Buf, $FFFFFFFF); BufU32(Buf, 100);
    AssertFalse('Font with out-of-bounds table rejected', Face.LoadFromBytes(BufFinish(Buf), 0));
  finally
    Path := nil;
    Face := nil;
  end;
end;

procedure TFloriaFontEngineTest.TestRasterizerLeftEdgeAndOutlineReuse();
var
  Path: TFloriaFontPath;
  Bmp: TFloriaGlyphBitmap;
  Row, Col, RightEdgeInk: Int32;
  Blob: TBytes;
  Engine: TFloriaFontEngine;
  G1, G2: PFloriaCachedGlyph;
begin
  // Path with left edge at X = 0.0 (winding must close cleanly at right edge, no bleed to width)
  Path := TFloriaFontPath.Create();
  try
    Path.MoveTo(0.0, 0.0);
    Path.LineTo(0.0, 1000.0);
    Path.LineTo(500.0, 1000.0);
    Path.LineTo(500.0, 0.0);
    Path.ClosePolygon();
    Bmp := FloriaRasterizeGlyphPath(Path, 0.02); // 10 x 20 px
    AssertTrue('Rasterized bitmap non-empty', (Bmp.Width >= 10) and (Bmp.Height >= 20));
    RightEdgeInk := 0;
    for Row := 0 to Bmp.Height - 1 do
    begin
      Col := Bmp.Width - 1;
      if Bmp.Data[Row * Bmp.Width + Col] > 200 then
        Inc(RightEdgeInk);
    end;
    AssertTrue('Rasterized rectangle interior solid', Bmp.Data[(Bmp.Height div 2) * Bmp.Width + (Bmp.Width div 2)] > 200);
    AssertTrue('Rasterizer left-edge winding balanced', RightEdgeInk = Bmp.Height);
  finally
    Path := nil;
  end;

  // Test TFloriaFontEngine.LoadFontFromBytes with WithOutline=True and reusable rasterizer
  Blob := BuildSyntheticCFFBlob(False);
  Engine := TFloriaFontEngine.Create();
  try
    AssertTrue('Engine LoadFontFromBytes succeeded', Engine.LoadFontFromBytes(Blob, 0, 32.0, 0.75, True));
    G1 := Engine.GetGlyph(Ord('A'), True);
    AssertTrue('Glyph A cached with outline', (G1 <> nil) and Assigned(G1^.Outline));
    AssertTrue('Glyph A rasterized', (G1^.Width > 0) and (G1^.Height > 0));
    G2 := Engine.GetGlyph(Ord('B'), True);
    AssertTrue('Glyph B cached with outline', (G2 <> nil) and Assigned(G2^.Outline));
    AssertTrue('Glyph B rasterized', (G2^.Width > 0) and (G2^.Height > 0));
  finally
    Engine := nil;
  end;
end;

initialization
  RegisterTest(TFloriaFontEngineTest);

end.
