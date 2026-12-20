unit Floria.Font.SFNT;

// Floria.Font.SFNT
// ================
// Pure Object Pascal OpenType/TrueType container parser. Reads TTF/OTF and
// TTC collections, OpenType cmap tables, TrueType glyf/loca outlines,
// CFF outlines, hmtx metrics, legacy kern pairs, and CBDT/CBLC color bitmaps.
// Font outlines are exposed in design units through Floria.Font.Outline.


interface

uses
  SysUtils, Math, Streams,
  Floria.Compression.BitStream,
  Floria.Font.Outline,
  Floria.Font.CFF;

type
  TFloriaFontFace = class
  private
    type
      TTableEntry = record
        Tag    : UInt32;
        Offset : UInt32;
        Length : UInt32;
      end;

    FData           : TBytes;
    FLoaded         : Boolean;
    FTables         : array of TTableEntry;
    FTableCount     : Int32;
    FUnitsPerEm     : Int32;
    FNumGlyphs      : Int32;
    FAscender       : Int32;
    FDescender      : Int32;
    FLineGap        : Int32;
    FNumHMetrics    : Int32;
    FHmtxOffset     : Int32;
    FLocaOffset     : Int32;
    FGlyfOffset     : Int32;
    FLocaByteScale  : Int32;
    FCFF            : TCFFFont;
    FIsCFF          : Boolean;

    FCmapFormat     : Int32;
    FCmapSubOffset  : Int32;
    FSegCount       : Int32;
    FEndCodeOffset  : Int32;
    FStartCodeOffset: Int32;
    FDeltaOffset    : Int32;
    FRangeOffset    : Int32;
    FGroupCount     : Int32;
    FGroupsOffset   : Int32;
    FFirstCode      : Int32;
    FEntryCount     : Int32;
    FGlyphIdOffset  : Int32;

    FHasKern        : Boolean;
    FKernPairsOff   : Int32;
    FKernPairCount  : Int32;

    FHasColor       : Boolean;
    FCblcOffset     : Int32;
    FCbdtOffset     : Int32;

    function ReadU8(const AOffset: Int32): Byte; inline;
    function ReadI8(const AOffset: Int32): Int8; inline;
    function ReadU16(const AOffset: Int32): UInt16; inline;
    function ReadI16(const AOffset: Int32): Int16; inline;
    function ReadU32(const AOffset: Int32): UInt32; inline;
    function FindTable(const ATag: UInt32): Int32;
    function TableOffset(const ATag: UInt32): Int32;
    function TableLength(const ATag: UInt32): Int32;
    procedure ParseTables(const AFaceOffset: Int32);
    procedure ParseHead();
    procedure ParseMaxp();
    procedure ParseHhea();
    procedure ParseCmap();
    procedure ParseKern();
    procedure ParseColorTables();
    procedure ParseCompositeGlyph(const AGlyphPos, AEndPos: Int32;
      APath: TFloriaFontPath;
      const AA, AB, AC, AD, AE, AF: Float64; const ADepth: Int32);
    procedure ParseSimpleGlyph(const AGlyphPos, AEndPos: Int32;
      const ANumContours: Int32; APath: TFloriaFontPath;
      const AA, AB, AC, AD, AE, AF: Float64);
    procedure ParseGlyfGlyph(const AGlyphIndex: Int32; APath: TFloriaFontPath;
      const AA, AB, AC, AD, AE, AF: Float64; const ADepth: Int32);
    function LocaEntry(const AGlyphIndex: Int32): Int32;
    function CmapLookupFormat4(const ACode: UInt32): UInt32;
    function CmapLookupFormat12(const ACode: UInt32): UInt32;
    function CmapLookupFormat6(const ACode: UInt32): UInt32;
    function CmapLookupFormat0(const ACode: UInt32): UInt32;
    function GetColorBitmapData(const AGlyphIndex: Int32; out AImageFormat: Int32;
      out AWidth, AHeight, AAdvance: Int32; out ADataOffset: Int32; out ADataLen: Int32;
      const ATargetPpem: Int32 = 0): Boolean;
  public
    constructor Create();
    destructor Destroy(); override;
    function LoadFromBytes(const AData: TBytes; const AFaceIndex: UInt32 = 0): Boolean;
    function LoadFromFile(const APath: string; const AFaceIndex: UInt32 = 0): Boolean;
    procedure Unload();

    function GetGlyphIndex(const ACodePoint: UInt32): UInt32;
    function GetAdvanceWidthDesign(const AGlyphIndex: UInt32): Int32;
    function GetKerningDesign(const ALeftGlyph, ARightGlyph: UInt32): Int32;
    function GetGlyphPath(const AGlyphIndex: UInt32; APath: TFloriaFontPath): Boolean;
    function GetColorBitmapPng(const AGlyphIndex: UInt32;
      out AWidth, AHeight, AAdvance: Int32; out APng: TBytes;
      const ATargetPpem: Int32 = 0): Boolean;

    property Loaded: Boolean read FLoaded;
    property UnitsPerEm: Int32 read FUnitsPerEm;
    property NumGlyphs: Int32 read FNumGlyphs;
    property Ascender: Int32 read FAscender;
    property Descender: Int32 read FDescender;
    property LineGap: Int32 read FLineGap;
    property IsCFF: Boolean read FIsCFF;
    property HasColorBitmaps: Boolean read FHasColor;
    property HasKerning: Boolean read FHasKern;
  end;

implementation

const
  TAG_HEAD = $68656164; // head
  TAG_MAXP = $6D617870; // maxp
  TAG_HHEA = $68686561; // hhea
  TAG_HMTX = $686D7478; // hmtx
  TAG_CMAP = $636D6170; // cmap
  TAG_LOCA = $6C6F6361; // loca
  TAG_GLYF = $676C7966; // glyf
  TAG_CFF  = $43464620; // CFF
  TAG_KERN = $6B65726E; // kern
  TAG_CBLC = $43424C43; // CBLC
  TAG_CBDT = $43424454; // CBDT
  TAG_TTCF = $74746366; // ttcf

  ARG_1_AND_2_ARE_WORDS    = $0001;
  ARGS_ARE_XY_VALUES       = $0002;
  WE_HAVE_A_SCALE          = $0008;
  MORE_COMPONENTS          = $0020;
  WE_HAVE_AN_X_AND_Y_SCALE = $0040;
  WE_HAVE_A_TWO_BY_TWO     = $0080;
  WE_HAVE_INSTRUCTIONS     = $0100;
  SCALED_COMPONENT_OFFSET  = $0800;

constructor TFloriaFontFace.Create();
begin
  inherited Create();
  FData := nil;
  FLoaded := False;
  FTableCount := 0;
  FUnitsPerEm := 1000;
  FNumGlyphs := 0;
  FAscender := 0;
  FDescender := 0;
  FLineGap := 0;
  FNumHMetrics := 0;
  FHmtxOffset := -1;
  FLocaOffset := -1;
  FGlyfOffset := -1;
  FLocaByteScale := 1;
  FCFF := nil;
  FIsCFF := False;
  FCmapFormat := -1;
  FCmapSubOffset := -1;
  FHasKern := False;
  FKernPairsOff := -1;
  FKernPairCount := 0;
  FHasColor := False;
  FCblcOffset := -1;
  FCbdtOffset := -1;
end;

destructor TFloriaFontFace.Destroy();
begin
  Unload();
  inherited Destroy();
end;

procedure TFloriaFontFace.Unload();
begin
  FData := nil;
  SetLength(FTables, 0);
  FTableCount := 0;
  FUnitsPerEm := 1000;
  FNumGlyphs := 0;
  FAscender := 0;
  FDescender := 0;
  FLineGap := 0;
  FNumHMetrics := 0;
  FHmtxOffset := -1;
  FLocaOffset := -1;
  FGlyfOffset := -1;
  FLocaByteScale := 1;
  FCFF := nil;
  FLoaded := False;
  FIsCFF := False;
  FCmapFormat := -1;
  FCmapSubOffset := -1;
  FSegCount := 0;
  FEndCodeOffset := -1;
  FStartCodeOffset := -1;
  FDeltaOffset := -1;
  FRangeOffset := -1;
  FGroupCount := 0;
  FGroupsOffset := -1;
  FFirstCode := 0;
  FEntryCount := 0;
  FGlyphIdOffset := -1;
  FHasKern := False;
  FKernPairsOff := -1;
  FKernPairCount := 0;
  FHasColor := False;
  FCblcOffset := -1;
  FCbdtOffset := -1;
end;

function TFloriaFontFace.ReadU8(const AOffset: Int32): Byte;
begin
  if (AOffset < 0) or (AOffset >= Length(FData)) then
    Result := 0
  else
    Result := FData[AOffset];
end;

function TFloriaFontFace.ReadI8(const AOffset: Int32): Int8;
begin
  Result := Int8(ReadU8(AOffset));
end;

function TFloriaFontFace.ReadU16(const AOffset: Int32): UInt16;
begin
  Result := (UInt16(ReadU8(AOffset)) shl 8) or UInt16(ReadU8(AOffset + 1));
end;

function TFloriaFontFace.ReadI16(const AOffset: Int32): Int16;
begin
  Result := Int16(ReadU16(AOffset));
end;

function TFloriaFontFace.ReadU32(const AOffset: Int32): UInt32;
begin
  Result := (UInt32(ReadU8(AOffset)) shl 24) or
            (UInt32(ReadU8(AOffset + 1)) shl 16) or
            (UInt32(ReadU8(AOffset + 2)) shl 8) or
            UInt32(ReadU8(AOffset + 3));
end;

function TFloriaFontFace.FindTable(const ATag: UInt32): Int32;
var
  I: Int32;
begin
  for I := 0 to FTableCount - 1 do
    if FTables[I].Tag = ATag then
      Exit(I);
  Result := -1;
end;

function TFloriaFontFace.TableOffset(const ATag: UInt32): Int32;
var
  Idx: Int32;
begin
  Idx := FindTable(ATag);
  if Idx < 0 then
    Result := -1
  else
    Result := Int32(FTables[Idx].Offset);
end;

function TFloriaFontFace.TableLength(const ATag: UInt32): Int32;
var
  Idx: Int32;
begin
  Idx := FindTable(ATag);
  if Idx < 0 then
    Result := 0
  else
    Result := Int32(FTables[Idx].Length);
end;

procedure TFloriaFontFace.ParseTables(const AFaceOffset: Int32);
var
  I, ValidCount: Int32;
  Pos: Int32;
  MaxTables: Int32;
  TagVal, OffVal, LenVal: UInt32;
  DataLen: Int64;
begin
  SetLength(FTables, 0);
  FTableCount := 0;
  DataLen := Length(FData);
  if (AFaceOffset < 0) or (Int64(AFaceOffset) + 12 > DataLen) then Exit;

  FTableCount := ReadU16(AFaceOffset + 4);
  if FTableCount < 0 then FTableCount := 0;
  if FTableCount > 1024 then FTableCount := 1024;
  MaxTables := Int32((DataLen - (Int64(AFaceOffset) + 12)) div 16);
  if MaxTables < 0 then MaxTables := 0;
  if FTableCount > MaxTables then FTableCount := MaxTables;

  SetLength(FTables, FTableCount);
  ValidCount := 0;
  Pos := AFaceOffset + 12;
  for I := 0 to FTableCount - 1 do
  begin
    TagVal := ReadU32(Pos);
    OffVal := ReadU32(Pos + 8);
    LenVal := ReadU32(Pos + 12);
    Inc(Pos, 16);
    if (OffVal <= UInt32(High(Int32))) and (LenVal <= UInt32(High(Int32))) and
       (Int64(OffVal) + Int64(LenVal) <= DataLen) then
    begin
      FTables[ValidCount].Tag := TagVal;
      FTables[ValidCount].Offset := OffVal;
      FTables[ValidCount].Length := LenVal;
      Inc(ValidCount);
    end;
  end;
  FTableCount := ValidCount;
  SetLength(FTables, FTableCount);
end;

procedure TFloriaFontFace.ParseHead();
var
  Off: Int32;
begin
  Off := TableOffset(TAG_HEAD);
  if (Off < 0) or (TableLength(TAG_HEAD) < 54) then Exit;
  FUnitsPerEm := ReadU16(Off + 18);
  if FUnitsPerEm <= 0 then FUnitsPerEm := 1000;
  if ReadI16(Off + 50) = 0 then
    FLocaByteScale := 2
  else
    FLocaByteScale := 1;
end;

procedure TFloriaFontFace.ParseMaxp();
var
  Off: Int32;
begin
  Off := TableOffset(TAG_MAXP);
  if (Off < 0) or (TableLength(TAG_MAXP) < 6) then Exit;
  FNumGlyphs := ReadU16(Off + 4);
end;

procedure TFloriaFontFace.ParseHhea();
var
  Off: Int32;
begin
  Off := TableOffset(TAG_HHEA);
  if (Off < 0) or (TableLength(TAG_HHEA) < 36) then Exit;
  FAscender := ReadI16(Off + 4);
  FDescender := ReadI16(Off + 6);
  FLineGap := ReadI16(Off + 8);
  FNumHMetrics := ReadU16(Off + 34);
  if FNumHMetrics <= 0 then FNumHMetrics := 1;
  if FNumHMetrics > FNumGlyphs then FNumHMetrics := FNumGlyphs;
  FHmtxOffset := TableOffset(TAG_HMTX);
end;

procedure TFloriaFontFace.ParseCmap();
var
  CmapOff, CmapLen, Num, MaxRecs, I, RecPos: Int32;
  Plat, Enc: UInt16;
  SubRel, GroupCountU: UInt32;
  SubAbs64, CmapEnd64, MaxGroups64: Int64;
  SubAbs, Format, Score, BestScore, BestAbs, BestFmt: Int32;
  SegX2, MaxEntries: Int32;
begin
  FCmapFormat := -1;
  FCmapSubOffset := -1;
  CmapOff := TableOffset(TAG_CMAP);
  CmapLen := TableLength(TAG_CMAP);
  if (CmapOff < 0) or (CmapLen < 4) then Exit;
  CmapEnd64 := Int64(CmapOff) + Int64(CmapLen);
  Num := ReadU16(CmapOff + 2);
  if Num > 128 then Num := 128;
  MaxRecs := (CmapLen - 4) div 8;
  if Num > MaxRecs then Num := MaxRecs;

  BestScore := -1;
  BestAbs := -1;
  BestFmt := -1;
  RecPos := CmapOff + 4;
  for I := 0 to Num - 1 do
  begin
    Plat := ReadU16(RecPos);
    Enc := ReadU16(RecPos + 2);
    SubRel := ReadU32(RecPos + 4);
    Inc(RecPos, 8);
    SubAbs64 := Int64(CmapOff) + Int64(SubRel);
    if (SubAbs64 < Int64(CmapOff)) or (SubAbs64 + 4 > CmapEnd64) then Continue;
    SubAbs := Int32(SubAbs64);
    Format := ReadU16(SubAbs);
    Score := -1;
    if Format = 12 then
    begin
      if (Plat = 3) and (Enc = 10) then Score := 120
      else if (Plat = 0) and ((Enc = 4) or (Enc = 6)) then Score := 110;
    end
    else if Format = 4 then
    begin
      if (Plat = 3) and (Enc = 1) then Score := 100
      else if (Plat = 0) and ((Enc = 3) or (Enc = 4)) then Score := 90
      else if (Plat = 3) and (Enc = 0) then Score := 50;
    end
    else if Format = 6 then
    begin
      if (Plat = 3) and (Enc = 1) then Score := 70
      else if Plat = 0 then Score := 60;
    end
    else if Format = 0 then
    begin
      if Plat = 0 then Score := 30
      else if Plat = 3 then Score := 20;
    end;
    if Score > BestScore then
    begin
      BestScore := Score;
      BestAbs := SubAbs;
      BestFmt := Format;
    end;
  end;

  if BestAbs < 0 then Exit;
  case BestFmt of
    4:
      begin
        if Int64(BestAbs) + 14 > CmapEnd64 then Exit;
        SegX2 := ReadU16(BestAbs + 6);
        if (SegX2 < 2) or (Int64(BestAbs) + 16 + Int64(SegX2) * 4 > CmapEnd64) then Exit;
        FCmapFormat := BestFmt;
        FCmapSubOffset := BestAbs;
        FSegCount := SegX2 div 2;
        FEndCodeOffset := BestAbs + 14;
        FStartCodeOffset := FEndCodeOffset + SegX2 + 2;
        FDeltaOffset := FStartCodeOffset + SegX2;
        FRangeOffset := FDeltaOffset + SegX2;
      end;
    12:
      begin
        if Int64(BestAbs) + 16 > CmapEnd64 then Exit;
        GroupCountU := ReadU32(BestAbs + 12);
        FGroupsOffset := BestAbs + 16;
        MaxGroups64 := (CmapEnd64 - Int64(FGroupsOffset)) div 12;
        if MaxGroups64 < 0 then MaxGroups64 := 0;
        if Int64(GroupCountU) > MaxGroups64 then
          FGroupCount := Int32(MaxGroups64)
        else
          FGroupCount := Int32(GroupCountU);
        FCmapFormat := BestFmt;
        FCmapSubOffset := BestAbs;
      end;
    6:
      begin
        if Int64(BestAbs) + 10 > CmapEnd64 then Exit;
        FFirstCode := ReadU16(BestAbs + 6);
        FEntryCount := ReadU16(BestAbs + 8);
        FGlyphIdOffset := BestAbs + 10;
        MaxEntries := Int32((CmapEnd64 - Int64(FGlyphIdOffset)) div 2);
        if MaxEntries < 0 then MaxEntries := 0;
        if FEntryCount > MaxEntries then FEntryCount := MaxEntries;
        FCmapFormat := BestFmt;
        FCmapSubOffset := BestAbs;
      end;
    0:
      begin
        if Int64(BestAbs) + 6 + 256 > CmapEnd64 then Exit;
        FCmapFormat := BestFmt;
        FCmapSubOffset := BestAbs;
        FEntryCount := 256;
        FGlyphIdOffset := BestAbs + 6;
      end;
  end;
end;

procedure TFloriaFontFace.ParseKern();
var
  KernOff, KernLen, KernEnd, Version, NumTables, P, I, SubLen, Coverage, Format, NPairs, MaxPairs: Int32;
begin
  FHasKern := False;
  FKernPairsOff := -1;
  FKernPairCount := 0;
  KernOff := TableOffset(TAG_KERN);
  KernLen := TableLength(TAG_KERN);
  if (KernOff < 0) or (KernLen < 4) then Exit;
  KernEnd := KernOff + KernLen;
  Version := ReadU16(KernOff);
  if Version <> 0 then Exit;
  NumTables := ReadU16(KernOff + 2);
  P := KernOff + 4;
  for I := 0 to NumTables - 1 do
  begin
    if P + 6 > KernEnd then Break;
    SubLen := ReadU16(P + 2);
    if (SubLen < 6) or (P + SubLen > KernEnd) then Break;
    Coverage := ReadU16(P + 4);
    Format := (Coverage shr 8) and $FF;
    if (Format = 0) and ((Coverage and 1) <> 0) then
    begin
      if P + 14 > P + SubLen then Break;
      NPairs := ReadU16(P + 6);
      MaxPairs := (P + SubLen - (P + 14)) div 6;
      if MaxPairs < 0 then MaxPairs := 0;
      if NPairs > MaxPairs then NPairs := MaxPairs;
      FKernPairsOff := P + 14;
      FKernPairCount := NPairs;
      FHasKern := (NPairs > 0);
      Exit;
    end;
    Inc(P, SubLen);
  end;
end;

procedure TFloriaFontFace.ParseColorTables();
begin
  FCblcOffset := TableOffset(TAG_CBLC);
  FCbdtOffset := TableOffset(TAG_CBDT);
  FHasColor := (FCblcOffset >= 0) and (FCbdtOffset >= 0) and
               (TableLength(TAG_CBLC) >= 8) and (TableLength(TAG_CBDT) >= 4) and
               (ReadU16(FCblcOffset + 0) >= 2) and
               (ReadU32(FCblcOffset + 4) > 0);
end;

function TFloriaFontFace.CmapLookupFormat4(const ACode: UInt32): UInt32;
var
  Lo, Hi, Mid, Idx, Code: Int32;
  EndC, StartC, Delta, RangeOff: UInt32;
  Addr, Gid: Int32;
begin
  Result := 0;
  if (FSegCount <= 0) or (ACode > $FFFF) then Exit;
  Code := Int32(ACode);
  Lo := 0;
  Hi := FSegCount - 1;
  Idx := -1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) shr 1;
    EndC := ReadU16(FEndCodeOffset + Mid * 2);
    if EndC < ACode then
      Lo := Mid + 1
    else
    begin
      Idx := Mid;
      Hi := Mid - 1;
    end;
  end;
  if Idx < 0 then Exit;
  StartC := ReadU16(FStartCodeOffset + Idx * 2);
  if ACode < StartC then Exit;
  Delta := ReadU16(FDeltaOffset + Idx * 2);
  RangeOff := ReadU16(FRangeOffset + Idx * 2);
  if RangeOff = 0 then
    Result := (ACode + Delta) and $FFFF
  else
  begin
    Addr := FRangeOffset + Idx * 2 + Int32(RangeOff) + (Code - Int32(StartC)) * 2;
    if (Addr < 0) or (Addr + 2 > Length(FData)) then Exit;
    Gid := ReadU16(Addr);
    if Gid <> 0 then
      Result := (UInt32(Gid) + Delta) and $FFFF
    else
      Result := 0;
  end;
end;

function TFloriaFontFace.CmapLookupFormat12(const ACode: UInt32): UInt32;
var
  Lo, Hi, Mid, GroupPos: Int32;
  StartC, EndC, StartGid: UInt32;
begin
  Result := 0;
  if FGroupCount <= 0 then Exit;
  Lo := 0;
  Hi := FGroupCount - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) shr 1;
    GroupPos := FGroupsOffset + Mid * 12;
    StartC := ReadU32(GroupPos);
    EndC := ReadU32(GroupPos + 4);
    if ACode < StartC then
      Hi := Mid - 1
    else if ACode > EndC then
      Lo := Mid + 1
    else
    begin
      StartGid := ReadU32(GroupPos + 8);
      Result := StartGid + (ACode - StartC);
      Exit;
    end;
  end;
end;

function TFloriaFontFace.CmapLookupFormat6(const ACode: UInt32): UInt32;
begin
  Result := 0;
  if (ACode < UInt32(FFirstCode)) or (ACode >= UInt32(FFirstCode + FEntryCount)) then Exit;
  Result := ReadU16(FGlyphIdOffset + (Int32(ACode) - FFirstCode) * 2);
end;

function TFloriaFontFace.CmapLookupFormat0(const ACode: UInt32): UInt32;
begin
  Result := 0;
  if ACode >= 256 then Exit;
  Result := ReadU8(FGlyphIdOffset + Int32(ACode));
end;

function TFloriaFontFace.GetGlyphIndex(const ACodePoint: UInt32): UInt32;
begin
  if not FLoaded then Exit(0);
  case FCmapFormat of
    4: Result := CmapLookupFormat4(ACodePoint);
    12: Result := CmapLookupFormat12(ACodePoint);
    6: Result := CmapLookupFormat6(ACodePoint);
    0: Result := CmapLookupFormat0(ACodePoint);
  else
    Result := 0;
  end;
  if Result >= UInt32(FNumGlyphs) then
    Result := 0;
end;

function TFloriaFontFace.GetAdvanceWidthDesign(const AGlyphIndex: UInt32): Int32;
var
  Idx: Int32;
begin
  if (not FLoaded) or (FHmtxOffset < 0) or (FNumHMetrics <= 0) then
    Exit(0);
  Idx := Int32(AGlyphIndex);
  if Idx >= FNumHMetrics then Idx := FNumHMetrics - 1;
  if Idx < 0 then Idx := 0;
  Result := ReadU16(FHmtxOffset + Idx * 4);
end;

function TFloriaFontFace.GetKerningDesign(const ALeftGlyph, ARightGlyph: UInt32): Int32;
var
  Lo, Hi, Mid, PairPos: Int32;
  L, R: UInt16;
begin
  Result := 0;
  if (not FHasKern) or (FKernPairsOff < 0) or (FKernPairCount <= 0) then Exit;
  Lo := 0;
  Hi := FKernPairCount - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) shr 1;
    PairPos := FKernPairsOff + Mid * 6;
    L := ReadU16(PairPos);
    R := ReadU16(PairPos + 2);
    if (UInt32(L) < ALeftGlyph) or ((UInt32(L) = ALeftGlyph) and (UInt32(R) < ARightGlyph)) then
      Lo := Mid + 1
    else if (UInt32(L) > ALeftGlyph) or ((UInt32(L) = ALeftGlyph) and (UInt32(R) > ARightGlyph)) then
      Hi := Mid - 1
    else
    begin
      Result := ReadI16(PairPos + 4);
      Exit;
    end;
  end;
end;

function TFloriaFontFace.LocaEntry(const AGlyphIndex: Int32): Int32;
var
  Off: Int32;
begin
  if (FLocaOffset < 0) or (AGlyphIndex < 0) or (AGlyphIndex > FNumGlyphs) then
    Exit(0);
  if FLocaByteScale = 2 then
  begin
    Off := ReadU16(FLocaOffset + AGlyphIndex * 2);
    Result := Off * 2;
  end
  else
    Result := Int32(ReadU32(FLocaOffset + AGlyphIndex * 4));
end;

procedure TFloriaFontFace.ParseSimpleGlyph(const AGlyphPos, AEndPos: Int32;
  const ANumContours: Int32; APath: TFloriaFontPath;
  const AA, AB, AC, AD, AE, AF: Float64);
type
  TGlyphPoint = record
    X       : Float64;
    Y       : Float64;
    OnCurve : Boolean;
  end;
var
  P, I, J, PointCount, InstrLen, ContourStart, ContourEnd: Int32;
  Flags: array of Byte;
  EndPts: array of Int32;
  PtX, PtY: array of Float64;
  Points: array of TGlyphPoint;
  Flag, Rep: Byte;
  PrevX, PrevY, DX, DY: Int32;
  Count, FirstOn, Idx, K: Int32;
  PendingX, PendingY, MidX, MidY, StartX, StartY: Float64;
  HasPending: Boolean;

  procedure EmitMoveRaw(const RX, RY: Float64);
  var
    TX, TY: Float64;
  begin
    TX := AA * RX + AC * RY + AE;
    TY := AB * RX + AD * RY + AF;
    APath.MoveTo(TX, TY);
  end;

  procedure EmitLineRaw(const RX, RY: Float64);
  var
    TX, TY: Float64;
  begin
    TX := AA * RX + AC * RY + AE;
    TY := AB * RX + AD * RY + AF;
    APath.LineTo(TX, TY);
  end;

  procedure EmitCurveRaw(const CX, CY, EX, EY: Float64);
  var
    TCX, TCY, TEX, TEY: Float64;
  begin
    TCX := AA * CX + AC * CY + AE;
    TCY := AB * CX + AD * CY + AF;
    TEX := AA * EX + AC * EY + AE;
    TEY := AB * EX + AD * EY + AF;
    APath.Curve3(TCX, TCY, TEX, TEY);
  end;

begin
  if ANumContours <= 0 then Exit;
  P := AGlyphPos + 10;

  if P + ANumContours * 2 + 2 > AEndPos then Exit;
  SetLength(EndPts, ANumContours);
  for I := 0 to ANumContours - 1 do
  begin
    EndPts[I] := ReadU16(P);
    Inc(P, 2);
  end;
  PointCount := EndPts[ANumContours - 1] + 1;
  if (PointCount <= 0) or (PointCount > 65536) then Exit;

  InstrLen := ReadU16(P);
  Inc(P, 2);
  Inc(P, InstrLen);
  if P >= AEndPos then Exit;

  SetLength(Flags, PointCount);
  I := 0;
  while I < PointCount do
  begin
    if P >= AEndPos then Exit;
    Flag := ReadU8(P);
    Inc(P);
    Flags[I] := Flag;
    Inc(I);
    if (Flag and 8) <> 0 then
    begin
      if P >= AEndPos then Exit;
      Rep := ReadU8(P);
      Inc(P);
      while (Rep > 0) and (I < PointCount) do
      begin
        Flags[I] := Flag;
        Inc(I);
        Dec(Rep);
      end;
    end;
  end;

  SetLength(PtX, PointCount);
  PrevX := 0;
  for I := 0 to PointCount - 1 do
  begin
    Flag := Flags[I];
    if (Flag and 2) <> 0 then
    begin
      if P >= AEndPos then Exit;
      DX := ReadU8(P);
      Inc(P);
      if (Flag and 16) = 0 then DX := -DX;
    end
    else if (Flag and 16) <> 0 then
      DX := 0
    else
    begin
      if P + 2 > AEndPos then Exit;
      DX := ReadI16(P);
      Inc(P, 2);
    end;
    PrevX := PrevX + DX;
    PtX[I] := PrevX;
  end;

  SetLength(PtY, PointCount);
  PrevY := 0;
  for I := 0 to PointCount - 1 do
  begin
    Flag := Flags[I];
    if (Flag and 4) <> 0 then
    begin
      if P >= AEndPos then Exit;
      DY := ReadU8(P);
      Inc(P);
      if (Flag and 32) = 0 then DY := -DY;
    end
    else if (Flag and 32) <> 0 then
      DY := 0
    else
    begin
      if P + 2 > AEndPos then Exit;
      DY := ReadI16(P);
      Inc(P, 2);
    end;
    PrevY := PrevY + DY;
    PtY[I] := PrevY;
  end;

  SetLength(Points, PointCount);
  for I := 0 to PointCount - 1 do
  begin
    Points[I].X := PtX[I];
    Points[I].Y := PtY[I];
    Points[I].OnCurve := (Flags[I] and 1) <> 0;
  end;

  ContourStart := 0;
  for J := 0 to ANumContours - 1 do
  begin
    ContourEnd := EndPts[J];
    if ContourEnd >= PointCount then ContourEnd := PointCount - 1;
    Count := ContourEnd - ContourStart + 1;
    if Count > 0 then
    begin
      FirstOn := -1;
      for I := ContourStart to ContourEnd do
        if Points[I].OnCurve then
        begin
          FirstOn := I;
          Break;
        end;

      if FirstOn < 0 then
      begin
        // All points are off-curve: start at the implied midpoint between
        // the last and first control points.
        StartX := (Points[ContourStart].X + Points[ContourEnd].X) * 0.5;
        StartY := (Points[ContourStart].Y + Points[ContourEnd].Y) * 0.5;
        EmitMoveRaw(StartX, StartY);
        for I := ContourStart to ContourEnd do
        begin
          if I < ContourEnd then
          begin
            MidX := (Points[I].X + Points[I + 1].X) * 0.5;
            MidY := (Points[I].Y + Points[I + 1].Y) * 0.5;
          end
          else
          begin
            MidX := StartX;
            MidY := StartY;
          end;
          EmitCurveRaw(Points[I].X, Points[I].Y, MidX, MidY);
        end;
      end
      else
      begin
        EmitMoveRaw(Points[FirstOn].X, Points[FirstOn].Y);
        HasPending := False;
        PendingX := 0.0;
        PendingY := 0.0;
        for K := 1 to Count do
        begin
          Idx := ContourStart + ((FirstOn - ContourStart + K) mod Count);
          if Points[Idx].OnCurve then
          begin
            if HasPending then
            begin
              EmitCurveRaw(PendingX, PendingY, Points[Idx].X, Points[Idx].Y);
              HasPending := False;
            end
            else
              EmitLineRaw(Points[Idx].X, Points[Idx].Y);
          end
          else
          begin
            if HasPending then
            begin
              MidX := (PendingX + Points[Idx].X) * 0.5;
              MidY := (PendingY + Points[Idx].Y) * 0.5;
              EmitCurveRaw(PendingX, PendingY, MidX, MidY);
            end;
            PendingX := Points[Idx].X;
            PendingY := Points[Idx].Y;
            HasPending := True;
          end;
        end;
      end;
      APath.ClosePolygon();
      ContourStart := ContourEnd + 1;
    end;
  end;
end;

procedure TFloriaFontFace.ParseCompositeGlyph(const AGlyphPos, AEndPos: Int32;
  APath: TFloriaFontPath;
  const AA, AB, AC, AD, AE, AF: Float64; const ADepth: Int32);
var
  P, Flags, CompGid, XArg, YArg: Int32;
  MA, MB, MC, MD, S, DX, DY: Float64;
  NA, NB, NC, ND, NE, NF: Float64;
begin
  if ADepth > 8 then Exit;
  P := AGlyphPos + 10;
  while P + 4 <= AEndPos do
  begin
    Flags := ReadU16(P);
    CompGid := ReadU16(P + 2);
    Inc(P, 4);
    if (Flags and ARG_1_AND_2_ARE_WORDS) <> 0 then
    begin
      XArg := ReadI16(P);
      YArg := ReadI16(P + 2);
      Inc(P, 4);
    end
    else
    begin
      XArg := ReadI8(P);
      YArg := ReadI8(P + 1);
      Inc(P, 2);
    end;

    MA := 1.0; MB := 0.0; MC := 0.0; MD := 1.0;
    if (Flags and WE_HAVE_A_SCALE) <> 0 then
    begin
      S := ReadI16(P) / 16384.0;
      Inc(P, 2);
      MA := S; MD := S;
    end
    else if (Flags and WE_HAVE_AN_X_AND_Y_SCALE) <> 0 then
    begin
      MA := ReadI16(P) / 16384.0;
      MD := ReadI16(P + 2) / 16384.0;
      Inc(P, 4);
    end
    else if (Flags and WE_HAVE_A_TWO_BY_TWO) <> 0 then
    begin
      MA := ReadI16(P) / 16384.0;
      MB := ReadI16(P + 2) / 16384.0;
      MC := ReadI16(P + 4) / 16384.0;
      MD := ReadI16(P + 6) / 16384.0;
      Inc(P, 8);
    end;

    if (Flags and ARGS_ARE_XY_VALUES) <> 0 then
    begin
      DX := XArg;
      DY := YArg;
      if (Flags and SCALED_COMPONENT_OFFSET) <> 0 then
      begin
        S := MA * DX + MC * DY;
        DY := MB * DX + MD * DY;
        DX := S;
      end;
    end
    else
    begin
      // When ARGS_ARE_XY_VALUES is clear, XArg and YArg are point indices,
      // not translation offsets. Fall back to unshifted component.
      DX := 0.0;
      DY := 0.0;
    end;

    NA := AA * MA + AC * MB;
    NB := AB * MA + AD * MB;
    NC := AA * MC + AC * MD;
    ND := AB * MC + AD * MD;
    NE := AA * DX + AC * DY + AE;
    NF := AB * DX + AD * DY + AF;

    ParseGlyfGlyph(CompGid, APath, NA, NB, NC, ND, NE, NF, ADepth + 1);

    if (Flags and MORE_COMPONENTS) = 0 then
      Break;
  end;
end;

procedure TFloriaFontFace.ParseGlyfGlyph(const AGlyphIndex: Int32; APath: TFloriaFontPath;
  const AA, AB, AC, AD, AE, AF: Float64; const ADepth: Int32);
var
  StartOff, EndOff, GlyphPos, EndPos: Int32;
  NumContours: Int32;
begin
  if (FLocaOffset < 0) or (FGlyfOffset < 0) then Exit;
  if (AGlyphIndex < 0) or (AGlyphIndex >= FNumGlyphs) then Exit;
  StartOff := LocaEntry(AGlyphIndex);
  EndOff := LocaEntry(AGlyphIndex + 1);
  if EndOff <= StartOff then Exit;
  GlyphPos := FGlyfOffset + StartOff;
  EndPos := FGlyfOffset + EndOff;
  if GlyphPos + 10 > Length(FData) then Exit;
  if EndPos > Length(FData) then EndPos := Length(FData);
  NumContours := ReadI16(GlyphPos);
  if NumContours >= 0 then
    ParseSimpleGlyph(GlyphPos, EndPos, NumContours, APath, AA, AB, AC, AD, AE, AF)
  else
    ParseCompositeGlyph(GlyphPos, EndPos, APath, AA, AB, AC, AD, AE, AF, ADepth);
end;

function TFloriaFontFace.GetGlyphPath(const AGlyphIndex: UInt32; APath: TFloriaFontPath): Boolean;
begin
  Result := False;
  if (not FLoaded) or (not Assigned(APath)) then Exit;
  APath.Clear();
  if FIsCFF and Assigned(FCFF) then
  begin
    Result := FCFF.GetGlyphPath(AGlyphIndex, APath);
    Exit;
  end;
  if Int32(AGlyphIndex) >= FNumGlyphs then Exit;
  ParseGlyfGlyph(Int32(AGlyphIndex), APath, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0);
  Result := True;
end;

function TFloriaFontFace.GetColorBitmapData(const AGlyphIndex: Int32; out AImageFormat: Int32;
  out AWidth, AHeight, AAdvance: Int32; out ADataOffset: Int32; out ADataLen: Int32;
  const ATargetPpem: Int32): Boolean;
var
  NumSizes, I, J, K, StrikePos, IdxArrayOff, NumSub, StartGlyph, EndGlyph: Int32;
  EntryPos, FirstGlyph, LastGlyph, SubPos, Fmt, OffsetPos: Int32;
  Addr, ImageDataOffset, Rel0, Rel1, ImageSize, PairsCount, MaxPairs, P: Int32;
  FoundOff, DataLen: Int32;
  StrikePpem, Diff, BestDiff: Int32;
  CandFmt, CandW, CandH, CandAdv, CandDataOff, CandDataLen: Int32;
  MaxNumSizes, MaxNumSub: Int32;
begin
  Result := False;
  AImageFormat := 0;
  AWidth := 0;
  AHeight := 0;
  AAdvance := 0;
  ADataOffset := 0;
  ADataLen := 0;
  DataLen := Length(FData);
  if (not FHasColor) or (FCblcOffset < 0) or (FCbdtOffset < 0) then Exit;
  if FCblcOffset + 8 > DataLen then Exit;

  NumSizes := Int32(ReadU32(FCblcOffset + 4));
  MaxNumSizes := (DataLen - (FCblcOffset + 8)) div 48;
  if (NumSizes <= 0) or (MaxNumSizes <= 0) then Exit;
  if NumSizes > MaxNumSizes then NumSizes := MaxNumSizes;

  BestDiff := High(Int32);
  for I := 0 to NumSizes - 1 do
  begin
    StrikePos := FCblcOffset + 8 + I * 48;
    if StrikePos + 48 > DataLen then Break;
    IdxArrayOff := Int32(ReadU32(StrikePos));
    NumSub := Int32(ReadU32(StrikePos + 8));
    StartGlyph := ReadU16(StrikePos + 40);
    EndGlyph := ReadU16(StrikePos + 42);
    if (AGlyphIndex < StartGlyph) or (AGlyphIndex > EndGlyph) then Continue;
    if (IdxArrayOff < 0) or (FCblcOffset + IdxArrayOff > DataLen) then Continue;
    MaxNumSub := (DataLen - (FCblcOffset + IdxArrayOff)) div 8;
    if (NumSub <= 0) or (MaxNumSub <= 0) then Continue;
    if NumSub > MaxNumSub then NumSub := MaxNumSub;

    StrikePpem := ReadU8(StrikePos + 45);
    if StrikePpem = 0 then StrikePpem := ReadU8(StrikePos + 44);
    if ATargetPpem > 0 then
      Diff := Abs(StrikePpem - ATargetPpem)
    else
      Diff := 0;
    if Result and (Diff >= BestDiff) then Continue;

    for J := 0 to NumSub - 1 do
    begin
      EntryPos := FCblcOffset + IdxArrayOff + J * 8;
      if EntryPos + 8 > DataLen then Break;
      FirstGlyph := ReadU16(EntryPos);
      LastGlyph := ReadU16(EntryPos + 2);
      Addr := Int32(ReadU32(EntryPos + 4));
      if (AGlyphIndex < FirstGlyph) or (AGlyphIndex > LastGlyph) then Continue;

      SubPos := FCblcOffset + IdxArrayOff + Addr;
      if (SubPos < FCblcOffset) or (SubPos + 8 > DataLen) then Continue;
      Fmt := ReadU16(SubPos);
      CandFmt := ReadU16(SubPos + 2);
      ImageDataOffset := Int32(ReadU32(SubPos + 4));
      FoundOff := -1;
      CandDataLen := 0;
      CandW := 0;
      CandH := 0;
      CandAdv := 0;

      if Fmt = 1 then
      begin
        OffsetPos := SubPos + 8;
        if OffsetPos + (AGlyphIndex - FirstGlyph + 2) * 4 > DataLen then Continue;
        Rel0 := Int32(ReadU32(OffsetPos + (AGlyphIndex - FirstGlyph) * 4));
        Rel1 := Int32(ReadU32(OffsetPos + (AGlyphIndex - FirstGlyph + 1) * 4));
        FoundOff := FCbdtOffset + ImageDataOffset + Rel0;
        CandDataLen := Rel1 - Rel0;
      end
      else if Fmt = 3 then
      begin
        OffsetPos := SubPos + 8;
        if OffsetPos + (AGlyphIndex - FirstGlyph + 2) * 2 > DataLen then Continue;
        Rel0 := ReadU16(OffsetPos + (AGlyphIndex - FirstGlyph) * 2);
        Rel1 := ReadU16(OffsetPos + (AGlyphIndex - FirstGlyph + 1) * 2);
        FoundOff := FCbdtOffset + ImageDataOffset + Rel0;
        CandDataLen := Rel1 - Rel0;
      end
      else if Fmt = 2 then
      begin
        if SubPos + 20 > DataLen then Continue;
        ImageSize := Int32(ReadU32(SubPos + 8));
        CandH := ReadU8(SubPos + 12);
        CandW := ReadU8(SubPos + 12 + 1);
        CandAdv := ReadU8(SubPos + 12 + 4);
        FoundOff := FCbdtOffset + ImageDataOffset + (AGlyphIndex - FirstGlyph) * ImageSize;
        CandDataLen := ImageSize;
      end
      else if Fmt = 4 then
      begin
        if SubPos + 12 > DataLen then Continue;
        PairsCount := Int32(ReadU32(SubPos + 8));
        P := SubPos + 12;
        MaxPairs := (DataLen - P) div 4 - 1;
        if (PairsCount <= 0) or (MaxPairs <= 0) then Continue;
        if PairsCount > MaxPairs then PairsCount := MaxPairs;
        for K := 0 to PairsCount - 1 do
        begin
          if ReadU16(P + K * 4) = AGlyphIndex then
          begin
            Rel0 := ReadU16(P + K * 4 + 2);
            Rel1 := ReadU16(P + (K + 1) * 4 + 2);
            FoundOff := FCbdtOffset + ImageDataOffset + Rel0;
            if Rel1 > Rel0 then
              CandDataLen := Rel1 - Rel0
            else
              CandDataLen := 0;
            Break;
          end;
        end;
      end;

      if (FoundOff < 0) or (FoundOff + 4 > DataLen) then Continue;
      if CandDataLen <= 0 then CandDataLen := DataLen - FoundOff;
      if FoundOff + CandDataLen > DataLen then CandDataLen := DataLen - FoundOff;

      if CandFmt = 17 then
      begin
        if CandDataLen < 9 then Continue;
        CandH := ReadU8(FoundOff);
        CandW := ReadU8(FoundOff + 1);
        CandAdv := ReadU8(FoundOff + 4);
        Rel0 := Int32(ReadU32(FoundOff + 5));
        CandDataOff := FoundOff + 9;
        CandDataLen := Rel0;
      end
      else if CandFmt = 18 then
      begin
        if CandDataLen < 12 then Continue;
        CandH := ReadU8(FoundOff);
        CandW := ReadU8(FoundOff + 1);
        CandAdv := ReadU8(FoundOff + 4);
        Rel0 := Int32(ReadU32(FoundOff + 8));
        CandDataOff := FoundOff + 12;
        CandDataLen := Rel0;
      end
      else if CandFmt = 19 then
      begin
        if CandDataLen < 4 then Continue;
        Rel0 := Int32(ReadU32(FoundOff));
        CandDataOff := FoundOff + 4;
        CandDataLen := Rel0;
      end
      else
        Continue;

      if (CandDataLen <= 0) or (CandDataOff < 0) or (CandDataOff + CandDataLen > DataLen) then Continue;

      AImageFormat := CandFmt;
      AWidth := CandW;
      AHeight := CandH;
      AAdvance := CandAdv;
      ADataOffset := CandDataOff;
      ADataLen := CandDataLen;
      BestDiff := Diff;
      Result := True;
      if (ATargetPpem <= 0) or (BestDiff = 0) then Exit;
      Break;
    end;
  end;
end;

function TFloriaFontFace.GetColorBitmapPng(const AGlyphIndex: UInt32;
  out AWidth, AHeight, AAdvance: Int32; out APng: TBytes;
  const ATargetPpem: Int32): Boolean;
var
  ImgFmt, DataOff, DataLen, I: Int32;
begin
  Result := False;
  AWidth := 0;
  AHeight := 0;
  AAdvance := 0;
  SetLength(APng, 0);
  if not GetColorBitmapData(Int32(AGlyphIndex), ImgFmt, AWidth, AHeight, AAdvance,
    DataOff, DataLen, ATargetPpem) then Exit;
  if (DataLen <= 0) or (DataOff + DataLen > Length(FData)) then Exit;
  SetLength(APng, DataLen);
  for I := 0 to DataLen - 1 do
    APng[I] := FData[DataOff + I];
  Result := True;
end;

function TFloriaFontFace.LoadFromBytes(const AData: TBytes; const AFaceIndex: UInt32): Boolean;
var
  FaceOffset: Int32;
  Sig: UInt32;
  NumFonts: UInt32;
  HeadOff, MaxpOff, HheaOff, LocaOff, GlyfOff, CffOff, CffLen: Int32;
begin
  Unload();
  Result := False;
  if Length(AData) < 12 then Exit;
  FData := AData;

  Sig := ReadU32(0);
  if Sig = TAG_TTCF then
  begin
    NumFonts := ReadU32(8);
    if (AFaceIndex >= NumFonts) or (12 + Int64(AFaceIndex) * 4 + 4 > Length(FData)) then
    begin
      Unload();
      Exit;
    end;
    FaceOffset := Int32(ReadU32(12 + Int32(AFaceIndex) * 4));
  end
  else
  begin
    if AFaceIndex <> 0 then
    begin
      Unload();
      Exit;
    end;
    FaceOffset := 0;
  end;
  if (FaceOffset < 0) or (FaceOffset + 12 > Length(FData)) then
  begin
    Unload();
    Exit;
  end;
  Sig := ReadU32(FaceOffset);
  if (Sig <> $00010000) and (Sig <> $4F54544F) and
     (Sig <> $74727565) and (Sig <> $74797031) then
  begin
    Unload();
    Exit;
  end;

  ParseTables(FaceOffset);
  ParseHead();
  ParseMaxp();
  ParseHhea();
  ParseCmap();
  ParseKern();
  ParseColorTables();

  HeadOff := TableOffset(TAG_HEAD);
  MaxpOff := TableOffset(TAG_MAXP);
  HheaOff := TableOffset(TAG_HHEA);
  LocaOff := TableOffset(TAG_LOCA);
  GlyfOff := TableOffset(TAG_GLYF);
  CffOff := TableOffset(TAG_CFF);
  CffLen := TableLength(TAG_CFF);
  if (HeadOff < 0) or (MaxpOff < 0) or (HheaOff < 0) then
  begin
    Unload();
    Exit;
  end;

  FLocaOffset := LocaOff;
  FGlyfOffset := GlyfOff;
  if (CffOff >= 0) and (CffLen > 4) then
  begin
    FCFF := TCFFFont.Create();
    if FCFF.Load(FData, CffOff, CffLen, FUnitsPerEm) then
    begin
      FIsCFF := True;
      if (FNumGlyphs <= 0) or (FCFF.GlyphCount() < FNumGlyphs) then
        FNumGlyphs := FCFF.GlyphCount();
    end
    else
      FCFF := nil;
  end;
  if (not FIsCFF) and ((FLocaOffset < 0) or (FGlyfOffset < 0)) then
  begin
    // Bitmap-only fonts such as CBDT emoji have no outline tables; keep loaded.
    if not FHasColor then
    begin
      Unload();
      Exit;
    end;
  end;

  FLoaded := True;
  Result := True;
end;

function TFloriaFontFace.LoadFromFile(const APath: string; const AFaceIndex: UInt32): Boolean;
var
  FS: TFileInputStream;
  Raw: TBytes;
begin
  Unload();
  Result := False;
  if (APath = '') or (not FileExists(APath)) then Exit;
  try
    FS := TFileInputStream.Create(APath);
    try
      Raw := StreamReadAllBytes(FS);
    finally
      FS.Close();
      FS := nil;
    end;
  except
    Exit;
  end;
  Result := LoadFromBytes(Raw, AFaceIndex);
end;

end.
