unit Floria.Font.CFF;

// Floria.Font.CFF
// ===============
// Pure Object Pascal Compact Font Format (CFF 1) parser and Type 2
// charstring interpreter. Supports both name-keyed and CID-keyed fonts
// (FDArray/FDSelect), global/local subroutines, hint masks, and cubic
// outline extraction into TFloriaFontPath in font design units.


interface

uses
  SysUtils, Math,
  Floria.Compression.BitStream,
  Floria.Font.Outline;

type
  TCFFFont = class
  private
    type
      TIndex = record
        Valid      : Boolean;
        Count      : Int32;
        OffSize    : Int32;
        OffsetsPos : Int32;
        DataPos    : Int32;
      end;

      TDictOp = record
        Op          : Int32;
        Op2         : Int32;
        Operands    : array[0..63] of Float64;
        NumOperands : Int32;
      end;
      TDictOpArray = array of TDictOp;

      TSubFont = record
        DefaultWidthX : Float64;
        NominalWidthX : Float64;
        LocalSubrs    : TIndex;
        HasFontMatrix : Boolean;
        FontMatrix    : array[0..5] of Float64;
      end;

      TExecState = record
        Path       : TFloriaFontPath;
        CurX       : Float64;
        CurY       : Float64;
        Width      : Float64;
        WidthSeen  : Boolean;
        NumStems   : Int32;
        Transient  : array[0..31] of Float64;
        Ended      : Boolean;
        HasSubpath : Boolean;
      end;

      TStack = array[0..127] of Float64;

    FData         : TBytes;
    FBase         : Int32;
    FSize         : Int32;
    FUnitsPerEm   : Int32;
    FCharStrings  : TIndex;
    FGlobalSubrs  : TIndex;
    FSubFonts     : array of TSubFont;
    FFDSelect     : array of Byte;
    FHasFDSelect  : Boolean;
    FMatA, FMatB  : Float64;
    FMatC, FMatD  : Float64;
    FMatE, FMatF  : Float64;

    function ReadU8(const AOffset: Int32): Byte; inline;
    function ReadI8(const AOffset: Int32): Int8; inline;
    function ReadU16(const AOffset: Int32): UInt16; inline;
    function ReadI16(const AOffset: Int32): Int16; inline;
    function ReadU32(const AOffset: Int32): UInt32; inline;
    function ReadUInt(const AOffset, ACount: Int32): UInt32;
    function ParseIndex(const APos: Int32; out AIndex: TIndex): Int32;
    function IndexOffset(const AIndex: TIndex; const AItem: Int32): UInt32;
    function IndexStart(const AIndex: TIndex; const AItem: Int32): Int32;
    function IndexEnd(const AIndex: TIndex; const AItem: Int32): Int32;
    procedure ParseDict(const AStart, AEnd: Int32; out AOps: TDictOpArray);
    function ParseReal(const AStart: Int32; out ANext: Int32): Float64;
    procedure ParsePrivateDict(const APrivateStart, APrivateSize: Int32;
      var ASubFont: TSubFont; out AHasSubrs: Boolean; out ASubrsOffset: Int32);
    function FDIndexForGlyph(const AGlyphIndex: Int32): Int32;
    function SubrBias(const ACount: Int32): Int32;
    procedure EmitMove(var AState: TExecState; const AX, AY: Float64);
    procedure EmitLine(var AState: TExecState; const ADX, ADY: Float64);
    procedure EmitCurve(var AState: TExecState;
      const ADX1, ADY1, ADX2, ADY2, ADX3, ADY3: Float64);
    procedure ExecuteCharString(const AStart, AEnd, ADepth, AFD: Int32;
      var AState: TExecState; var AStack: TStack; var ATop: Int32);
  public
    constructor Create();
    function Load(const AData: TBytes; const ABase, ASize, AUnitsPerEm: Int32): Boolean;
    function GlyphCount(): Int32;
    function GetGlyphPath(const AGlyphIndex: UInt32; APath: TFloriaFontPath): Boolean;
  end;

implementation

const
  CFF_MAX_RECURSION = 16;

constructor TCFFFont.Create();
begin
  inherited Create();
  FBase := 0;
  FSize := 0;
  FUnitsPerEm := 1000;
  FCharStrings.Valid := False;
  FCharStrings.Count := 0;
  FGlobalSubrs.Valid := False;
  FGlobalSubrs.Count := 0;
  FHasFDSelect := False;
  FMatA := 0.001;
  FMatB := 0.0;
  FMatC := 0.0;
  FMatD := 0.001;
  FMatE := 0.0;
  FMatF := 0.0;
end;

function TCFFFont.ReadU8(const AOffset: Int32): Byte;
begin
  if (AOffset < 0) or (AOffset >= Length(FData)) then
    Result := 0
  else
    Result := FData[AOffset];
end;

function TCFFFont.ReadI8(const AOffset: Int32): Int8;
begin
  Result := Int8(ReadU8(AOffset));
end;

function TCFFFont.ReadU16(const AOffset: Int32): UInt16;
begin
  Result := (UInt16(ReadU8(AOffset)) shl 8) or UInt16(ReadU8(AOffset + 1));
end;

function TCFFFont.ReadI16(const AOffset: Int32): Int16;
begin
  Result := Int16(ReadU16(AOffset));
end;

function TCFFFont.ReadU32(const AOffset: Int32): UInt32;
begin
  Result := (UInt32(ReadU8(AOffset)) shl 24) or
            (UInt32(ReadU8(AOffset + 1)) shl 16) or
            (UInt32(ReadU8(AOffset + 2)) shl 8) or
            UInt32(ReadU8(AOffset + 3));
end;

function TCFFFont.ReadUInt(const AOffset, ACount: Int32): UInt32;
var
  I: Int32;
begin
  Result := 0;
  for I := 0 to ACount - 1 do
    Result := (Result shl 8) or UInt32(ReadU8(AOffset + I));
end;

function TCFFFont.ParseIndex(const APos: Int32; out AIndex: TIndex): Int32;
var
  Count, OffSize, OffPos, DataPos: Int32;
  LastOff: UInt32;
begin
  AIndex.Valid := False;
  AIndex.Count := 0;
  AIndex.OffSize := 0;
  AIndex.OffsetsPos := 0;
  AIndex.DataPos := 0;
  Result := APos;

  if (APos < FBase) or (APos + 2 > FBase + FSize) then Exit;
  Count := ReadU16(APos);
  if Count = 0 then
  begin
    AIndex.Valid := True;
    Result := APos + 2;
    Exit;
  end;
  if APos + 3 > FBase + FSize then Exit;
  OffSize := ReadU8(APos + 2);
  if (OffSize < 1) or (OffSize > 4) then Exit;
  OffPos := APos + 3;
  DataPos := OffPos + (Count + 1) * OffSize;
  if DataPos > FBase + FSize then Exit;

  LastOff := ReadUInt(OffPos + Count * OffSize, OffSize);
  if (LastOff = 0) or (DataPos + Int32(LastOff) - 1 > FBase + FSize) then Exit;

  AIndex.Valid := True;
  AIndex.Count := Count;
  AIndex.OffSize := OffSize;
  AIndex.OffsetsPos := OffPos;
  AIndex.DataPos := DataPos;
  Result := DataPos + Int32(LastOff) - 1;
end;

function TCFFFont.IndexOffset(const AIndex: TIndex; const AItem: Int32): UInt32;
begin
  if (not AIndex.Valid) or (AItem < 0) or (AItem > AIndex.Count) then
    Exit(0);
  Result := ReadUInt(AIndex.OffsetsPos + AItem * AIndex.OffSize, AIndex.OffSize);
end;

function TCFFFont.IndexStart(const AIndex: TIndex; const AItem: Int32): Int32;
begin
  Result := AIndex.DataPos + Int32(IndexOffset(AIndex, AItem)) - 1;
end;

function TCFFFont.IndexEnd(const AIndex: TIndex; const AItem: Int32): Int32;
begin
  Result := AIndex.DataPos + Int32(IndexOffset(AIndex, AItem + 1)) - 1;
end;

function ParseInvariantFloat(const S: string): Float64;
var
  I, Len, Sign, ExpSign, ExpVal: Int32;
  IntPart, FracPart, Divisor: Float64;
  HasFrac, HasExp: Boolean;
begin
  Result := 0.0;
  Len := Length(S);
  if Len = 0 then Exit;
  I := 0;
  Sign := 1;
  if S[0] = Ord('-') then
  begin
    Sign := -1;
    Inc(I);
  end
  else if S[0] = Ord('+') then
    Inc(I);

  IntPart := 0.0;
  FracPart := 0.0;
  Divisor := 1.0;
  HasFrac := False;
  HasExp := False;
  ExpSign := 1;
  ExpVal := 0;

  while (I < Len) and not HasExp do
  begin
    if (S[I] >= Ord('0')) and (S[I] <= Ord('9')) then
    begin
      if not HasFrac then
        IntPart := IntPart * 10.0 + (S[I] - Ord('0'))
      else
      begin
        Divisor := Divisor * 10.0;
        FracPart := FracPart + (S[I] - Ord('0')) / Divisor;
      end;
      Inc(I);
    end
    else if (S[I] = Ord('.')) and not HasFrac then
    begin
      HasFrac := True;
      Inc(I);
    end
    else if (S[I] = Ord('E')) or (S[I] = Ord('e')) then
    begin
      HasExp := True;
      Inc(I);
      Break;
    end
    else
      Break;
  end;

  Result := Sign * (IntPart + FracPart);

  if HasExp and (I < Len) then
  begin
    if S[I] = Ord('-') then
    begin
      ExpSign := -1;
      Inc(I);
    end
    else if S[I] = Ord('+') then
      Inc(I);

    while (I < Len) and (S[I] >= Ord('0')) and (S[I] <= Ord('9')) do
    begin
      ExpVal := ExpVal * 10 + (S[I] - Ord('0'));
      Inc(I);
    end;

    if ExpVal <> 0 then
      Result := Result * Power(10.0, ExpSign * ExpVal);
  end;
end;

function TCFFFont.ParseReal(const AStart: Int32; out ANext: Int32): Float64;
var
  P: Int32;
  B: Byte;
  Nib: Int32;
  S: string;
  Nibbles: array[0..1] of Int32;
  K: Int32;
  Done: Boolean;
begin
  S := '';
  P := AStart;
  Done := False;
  while (P < FBase + FSize) and not Done do
  begin
    B := ReadU8(P);
    Inc(P);
    Nibbles[0] := (B shr 4) and $F;
    Nibbles[1] := B and $F;
    for K := 0 to 1 do
    begin
      Nib := Nibbles[K];
      if Nib = 15 then
      begin
        Done := True;
        Break;
      end
      else if Nib <= 9 then
        S := S + Chr(Ord('0') + Nib)
      else if Nib = 10 then
        S := S + '.'
      else if Nib = 11 then
        S := S + 'E'
      else if Nib = 12 then
        S := S + 'E-'
      else if Nib = 14 then
        S := S + '-';
    end;
  end;
  ANext := P;
  Result := ParseInvariantFloat(S);
end;

procedure TCFFFont.ParseDict(const AStart, AEnd: Int32; out AOps: TDictOpArray);
var
  P, K, OpCount: Int32;
  B: Byte;
  Operands: array[0..63] of Float64;
  Top: Int32;
  CurOp, CurOp2: Int32;
  V, NextP: Int32;
  R: Float64;
begin
  SetLength(AOps, 0);
  OpCount := 0;
  Top := 0;
  P := AStart;
  while P < AEnd do
  begin
    B := ReadU8(P);
    if B <= 21 then
    begin
      CurOp := B;
      CurOp2 := 0;
      Inc(P);
      if B = 12 then
      begin
        if P >= AEnd then Break;
        CurOp2 := ReadU8(P);
        Inc(P);
      end;
      SetLength(AOps, OpCount + 1);
      AOps[OpCount].Op := CurOp;
      AOps[OpCount].Op2 := CurOp2;
      AOps[OpCount].NumOperands := Top;
      for K := 0 to Top - 1 do
        AOps[OpCount].Operands[K] := Operands[K];
      Inc(OpCount);
      Top := 0;
    end
    else if B = 28 then
    begin
      if P + 3 > AEnd then Break;
      if Top < 64 then
      begin
        Operands[Top] := ReadI16(P + 1);
        Inc(Top);
      end;
      Inc(P, 3);
    end
    else if B = 29 then
    begin
      if P + 5 > AEnd then Break;
      if Top < 64 then
      begin
        V := Int32(ReadU32(P + 1));
        Operands[Top] := V;
        Inc(Top);
      end;
      Inc(P, 5);
    end
    else if B = 30 then
    begin
      R := ParseReal(P + 1, NextP);
      if Top < 64 then
      begin
        Operands[Top] := R;
        Inc(Top);
      end;
      P := NextP;
    end
    else if (B >= 32) and (B <= 246) then
    begin
      if Top < 64 then
      begin
        Operands[Top] := Int32(B) - 139;
        Inc(Top);
      end;
      Inc(P);
    end
    else if (B >= 247) and (B <= 250) then
    begin
      if P + 2 > AEnd then Break;
      if Top < 64 then
      begin
        Operands[Top] := (Int32(B) - 247) * 256 + Int32(ReadU8(P + 1)) + 108;
        Inc(Top);
      end;
      Inc(P, 2);
    end
    else if (B >= 251) and (B <= 254) then
    begin
      if P + 2 > AEnd then Break;
      if Top < 64 then
      begin
        Operands[Top] := -(Int32(B) - 251) * 256 - Int32(ReadU8(P + 1)) - 108;
        Inc(Top);
      end;
      Inc(P, 2);
    end
    else
      Inc(P);
  end;
end;

procedure TCFFFont.ParsePrivateDict(const APrivateStart, APrivateSize: Int32;
  var ASubFont: TSubFont; out AHasSubrs: Boolean; out ASubrsOffset: Int32);
var
  Ops: TDictOpArray;
  I: Int32;
begin
  AHasSubrs := False;
  ASubrsOffset := 0;
  ASubFont.DefaultWidthX := 0.0;
  ASubFont.NominalWidthX := 0.0;
  ASubFont.LocalSubrs.Valid := False;
  ASubFont.LocalSubrs.Count := 0;
  if (APrivateSize <= 0) then Exit;

  ParseDict(APrivateStart, APrivateStart + APrivateSize, Ops);
  for I := 0 to High(Ops) do
  begin
    if (Ops[I].Op = 19) and (Ops[I].NumOperands >= 1) then
    begin
      AHasSubrs := True;
      ASubrsOffset := Round(Ops[I].Operands[0]);
    end
    else if (Ops[I].Op = 20) and (Ops[I].NumOperands >= 1) then
      ASubFont.DefaultWidthX := Ops[I].Operands[0]
    else if (Ops[I].Op = 21) and (Ops[I].NumOperands >= 1) then
      ASubFont.NominalWidthX := Ops[I].Operands[0];
  end;
end;

function TCFFFont.FDIndexForGlyph(const AGlyphIndex: Int32): Int32;
begin
  Result := 0;
  if FHasFDSelect and (AGlyphIndex >= 0) and (AGlyphIndex < Length(FFDSelect)) then
    Result := FFDSelect[AGlyphIndex];
  if (Result < 0) or (Result >= Length(FSubFonts)) then
    Result := 0;
end;

function TCFFFont.Load(const AData: TBytes; const ABase, ASize, AUnitsPerEm: Int32): Boolean;
var
  P, TopStart, TopEnd, CSOff, FDArrayOff, FDSelectOff: Int32;
  NameIdx, TopIdx, StrIdx: TIndex;
  TopOps, FDOps: TDictOpArray;
  I, J, IdxCount, PrivSize, PrivOff, SubrsOff, Count, First, NextFirst, SEnt: Int32;
  IsCID: Boolean;
  FDArrayIdx: TIndex;
  HasSubrs: Boolean;
  FDOffsets: array of Int32;

  procedure ApplyMatrixOperands(const AOps: TDictOpArray; const AOpIdx: Int32);
  begin
    if (AOps[AOpIdx].NumOperands >= 6) then
    begin
      FMatA := AOps[AOpIdx].Operands[0];
      FMatB := AOps[AOpIdx].Operands[1];
      FMatC := AOps[AOpIdx].Operands[2];
      FMatD := AOps[AOpIdx].Operands[3];
      FMatE := AOps[AOpIdx].Operands[4];
      FMatF := AOps[AOpIdx].Operands[5];
    end;
  end;

begin
  Result := False;
  FData := AData;
  FBase := ABase;
  FSize := ASize;
  FUnitsPerEm := AUnitsPerEm;
  SetLength(FSubFonts, 0);
  SetLength(FFDSelect, 0);
  FHasFDSelect := False;
  FMatA := 0.001;
  FMatB := 0.0;
  FMatC := 0.0;
  FMatD := 0.001;
  FMatE := 0.0;
  FMatF := 0.0;

  if (FSize < 4) or (Length(FData) < FBase + FSize) then Exit;
  if ReadU8(FBase) <> 1 then Exit;
  P := FBase + ReadU8(FBase + 2);

  P := ParseIndex(P, NameIdx);
  if not NameIdx.Valid then Exit;
  P := ParseIndex(P, TopIdx);
  if (not TopIdx.Valid) or (TopIdx.Count < 1) then Exit;
  TopStart := IndexStart(TopIdx, 0);
  TopEnd := IndexEnd(TopIdx, 0);
  P := ParseIndex(P, StrIdx);
  if not StrIdx.Valid then Exit;
  P := ParseIndex(P, FGlobalSubrs);

  ParseDict(TopStart, TopEnd, TopOps);

  CSOff := -1;
  FDArrayOff := -1;
  FDSelectOff := -1;
  PrivSize := 0;
  PrivOff := 0;
  IsCID := False;
  for I := 0 to High(TopOps) do
  begin
    if (TopOps[I].Op = 12) and (TopOps[I].Op2 = 7) then
      ApplyMatrixOperands(TopOps, I)
    else if (TopOps[I].Op = 12) and (TopOps[I].Op2 = 30) then
      IsCID := True
    else if (TopOps[I].Op = 12) and (TopOps[I].Op2 = 36) and (TopOps[I].NumOperands >= 1) then
      FDArrayOff := Round(TopOps[I].Operands[0])
    else if (TopOps[I].Op = 12) and (TopOps[I].Op2 = 37) and (TopOps[I].NumOperands >= 1) then
      FDSelectOff := Round(TopOps[I].Operands[0])
    else if (TopOps[I].Op = 17) and (TopOps[I].NumOperands >= 1) then
      CSOff := Round(TopOps[I].Operands[0])
    else if (TopOps[I].Op = 18) and (TopOps[I].NumOperands >= 2) then
    begin
      PrivSize := Round(TopOps[I].Operands[0]);
      PrivOff := Round(TopOps[I].Operands[1]);
    end;
  end;

  if CSOff < 0 then Exit;
  ParseIndex(FBase + CSOff, FCharStrings);
  if (not FCharStrings.Valid) or (FCharStrings.Count <= 0) then Exit;

  if not IsCID then
  begin
    SetLength(FSubFonts, 1);
    FSubFonts[0].HasFontMatrix := False;
    ParsePrivateDict(FBase + PrivOff, PrivSize, FSubFonts[0], HasSubrs, SubrsOff);
    if HasSubrs then
      ParseIndex(FBase + PrivOff + SubrsOff, FSubFonts[0].LocalSubrs);
    Exit(True);
  end;

  if FDArrayOff < 0 then Exit;
  ParseIndex(FBase + FDArrayOff, FDArrayIdx);
  if not FDArrayIdx.Valid then Exit;
  IdxCount := FDArrayIdx.Count;
  SetLength(FSubFonts, IdxCount);
  SetLength(FDOffsets, IdxCount);
  for I := 0 to IdxCount - 1 do
  begin
    ParseDict(IndexStart(FDArrayIdx, I), IndexEnd(FDArrayIdx, I), FDOps);
    PrivSize := 0;
    PrivOff := 0;
    FSubFonts[I].HasFontMatrix := False;
    for J := 0 to High(FDOps) do
    begin
      if (FDOps[J].Op = 18) and (FDOps[J].NumOperands >= 2) then
      begin
        PrivSize := Round(FDOps[J].Operands[0]);
        PrivOff := Round(FDOps[J].Operands[1]);
      end
      else if (FDOps[J].Op = 12) and (FDOps[J].Op2 = 7) and (FDOps[J].NumOperands >= 6) then
      begin
        FSubFonts[I].HasFontMatrix := True;
        FSubFonts[I].FontMatrix[0] := FDOps[J].Operands[0];
        FSubFonts[I].FontMatrix[1] := FDOps[J].Operands[1];
        FSubFonts[I].FontMatrix[2] := FDOps[J].Operands[2];
        FSubFonts[I].FontMatrix[3] := FDOps[J].Operands[3];
        FSubFonts[I].FontMatrix[4] := FDOps[J].Operands[4];
        FSubFonts[I].FontMatrix[5] := FDOps[J].Operands[5];
      end;
    end;
    ParsePrivateDict(FBase + PrivOff, PrivSize, FSubFonts[I], HasSubrs, SubrsOff);
    FDOffsets[I] := FBase + PrivOff + SubrsOff;
    if HasSubrs then
      ParseIndex(FDOffsets[I], FSubFonts[I].LocalSubrs);
  end;

  if (FDSelectOff >= 0) and (FBase + FDSelectOff < FBase + FSize) then
  begin
    P := FBase + FDSelectOff;
    if (ReadU8(P) = 0) and (P + 1 + FCharStrings.Count <= FBase + FSize) then
    begin
      FHasFDSelect := True;
      SetLength(FFDSelect, FCharStrings.Count);
      for I := 0 to FCharStrings.Count - 1 do
        FFDSelect[I] := ReadU8(P + 1 + I);
    end
    else if (ReadU8(P) = 3) and (P + 3 <= FBase + FSize) then
    begin
      Count := ReadU16(P + 1);
      if (Count > 0) and (P + 3 + Count * 3 + 2 <= FBase + FSize) then
      begin
        FHasFDSelect := True;
        SetLength(FFDSelect, FCharStrings.Count);
        P := P + 3;
        SEnt := ReadU16(P + Count * 3);
        for I := 0 to Count - 1 do
        begin
          First := ReadU16(P + I * 3);
          if I + 1 < Count then
            NextFirst := ReadU16(P + (I + 1) * 3)
          else
            NextFirst := SEnt;
          for J := First to NextFirst - 1 do
            if (J >= 0) and (J < FCharStrings.Count) then
              FFDSelect[J] := ReadU8(P + I * 3 + 2);
        end;
      end;
    end;
  end;

  Result := True;
end;

function TCFFFont.GlyphCount(): Int32;
begin
  if FCharStrings.Valid then
    Result := FCharStrings.Count
  else
    Result := 0;
end;

function TCFFFont.SubrBias(const ACount: Int32): Int32;
begin
  if ACount < 1240 then
    Result := 107
  else if ACount < 33900 then
    Result := 1131
  else
    Result := 32768;
end;

procedure TCFFFont.EmitMove(var AState: TExecState; const AX, AY: Float64);
begin
  if AState.HasSubpath then
    AState.Path.ClosePolygon();
  AState.CurX := AX;
  AState.CurY := AY;
  AState.Path.MoveTo(AX, AY);
  AState.HasSubpath := True;
end;

procedure TCFFFont.EmitLine(var AState: TExecState; const ADX, ADY: Float64);
begin
  AState.CurX := AState.CurX + ADX;
  AState.CurY := AState.CurY + ADY;
  AState.Path.LineTo(AState.CurX, AState.CurY);
end;

procedure TCFFFont.EmitCurve(var AState: TExecState;
  const ADX1, ADY1, ADX2, ADY2, ADX3, ADY3: Float64);
var
  C1X, C1Y, C2X, C2Y, EX, EY: Float64;
begin
  C1X := AState.CurX + ADX1;
  C1Y := AState.CurY + ADY1;
  C2X := C1X + ADX2;
  C2Y := C1Y + ADY2;
  EX := C2X + ADX3;
  EY := C2Y + ADY3;
  AState.Path.Curve4(C1X, C1Y, C2X, C2Y, EX, EY);
  AState.CurX := EX;
  AState.CurY := EY;
end;

procedure TCFFFont.ExecuteCharString(const AStart, AEnd, ADepth, AFD: Int32;
  var AState: TExecState; var AStack: TStack; var ATop: Int32);
var
  P, Op, I, K, MaskBytes, SubrIdx: Int32;
  B: Byte;
  Fixed: Int32;
  VFloat, VFloat2: Float64;
  V1, V2, S1, S2: Float64;
  RollCount, RollShift: Int32;
  RotateBuf: array[0..127] of Float64;

  function PushVal(const AValue: Float64): Boolean;
  begin
    if ATop >= Length(AStack) then
      Exit(False);
    AStack[ATop] := AValue;
    Inc(ATop);
    Result := True;
  end;

  function PopVal(): Float64;
  begin
    if ATop <= 0 then
    begin
      Result := 0.0;
      Exit;
    end;
    Dec(ATop);
    Result := AStack[ATop];
  end;

  procedure ClearStack();
  begin
    ATop := 0;
  end;

  procedure CheckWidthStemArgs();
  begin
    if (not AState.WidthSeen) and ((ATop and 1) = 1) then
    begin
      AState.Width := AStack[0];
      AState.WidthSeen := True;
    end;
    Inc(AState.NumStems, ATop div 2);
    ClearStack();
  end;

  procedure CheckWidthMoveArgs(const AArgCount: Int32);
  begin
    if (not AState.WidthSeen) and (ATop > AArgCount) then
    begin
      AState.Width := AStack[0];
      AState.WidthSeen := True;
    end
    else if not AState.WidthSeen then
    begin
      AState.Width := 0.0;
      AState.WidthSeen := True;
    end;
  end;

begin
  if (ADepth > CFF_MAX_RECURSION) or AState.Ended then Exit;

  P := AStart;
  while (P < AEnd) and (not AState.Ended) do
  begin
    B := ReadU8(P);
    Inc(P);
    if (B >= 32) and (B <= 246) then
    begin
      PushVal(Int32(B) - 139);
    end
    else if (B >= 247) and (B <= 250) then
    begin
      if P >= AEnd then Break;
      PushVal((Int32(B) - 247) * 256 + Int32(ReadU8(P)) + 108);
      Inc(P);
    end
    else if (B >= 251) and (B <= 254) then
    begin
      if P >= AEnd then Break;
      PushVal(-(Int32(B) - 251) * 256 - Int32(ReadU8(P)) - 108);
      Inc(P);
    end
    else if B = 28 then
    begin
      if P + 2 > AEnd then Break;
      PushVal(ReadI16(P));
      Inc(P, 2);
    end
    else if B = 255 then
    begin
      if P + 4 > AEnd then Break;
      Fixed := Int32(ReadU32(P));
      PushVal(Fixed / 65536.0);
      Inc(P, 4);
    end
    else
    begin
      Op := B;
      if Op = 12 then
      begin
        if P >= AEnd then Break;
        Op := 1200 + Int32(ReadU8(P));
        Inc(P);
      end;

      case Op of
        1, 3, 18, 23: // hstem, vstem, hstemhm, vstemhm
          CheckWidthStemArgs();
        19, 20: // hintmask, cntrmask
          begin
            if (not AState.WidthSeen) and ((ATop and 1) = 1) then
            begin
              AState.Width := AStack[0];
              AState.WidthSeen := True;
            end;
            Inc(AState.NumStems, ATop div 2);
            ClearStack();
            MaskBytes := (AState.NumStems + 7) div 8;
            Inc(P, MaskBytes);
          end;
        4: // vmoveto
          begin
            CheckWidthMoveArgs(1);
            if ATop >= 1 then
              EmitMove(AState, AState.CurX, AState.CurY + AStack[ATop - 1]);
            ClearStack();
          end;
        22: // hmoveto
          begin
            CheckWidthMoveArgs(1);
            if ATop >= 1 then
              EmitMove(AState, AState.CurX + AStack[ATop - 1], AState.CurY);
            ClearStack();
          end;
        21: // rmoveto
          begin
            CheckWidthMoveArgs(2);
            if ATop >= 2 then
              EmitMove(AState, AState.CurX + AStack[ATop - 2],
                AState.CurY + AStack[ATop - 1]);
            ClearStack();
          end;
        5: // rlineto
          begin
            I := 0;
            while I + 1 < ATop do
            begin
              EmitLine(AState, AStack[I], AStack[I + 1]);
              Inc(I, 2);
            end;
            ClearStack();
          end;
        6: // hlineto
          begin
            I := 0;
            K := 0;
            while I < ATop do
            begin
              if (K and 1) = 0 then
                EmitLine(AState, AStack[I], 0.0)
              else
                EmitLine(AState, 0.0, AStack[I]);
              Inc(I);
              Inc(K);
            end;
            ClearStack();
          end;
        7: // vlineto
          begin
            I := 0;
            K := 0;
            while I < ATop do
            begin
              if (K and 1) = 0 then
                EmitLine(AState, 0.0, AStack[I])
              else
                EmitLine(AState, AStack[I], 0.0);
              Inc(I);
              Inc(K);
            end;
            ClearStack();
          end;
        8: // rrcurveto
          begin
            I := 0;
            while I + 5 < ATop do
            begin
              EmitCurve(AState, AStack[I], AStack[I + 1], AStack[I + 2],
                AStack[I + 3], AStack[I + 4], AStack[I + 5]);
              Inc(I, 6);
            end;
            ClearStack();
          end;
        24: // rcurveline
          begin
            I := 0;
            while I + 7 < ATop do
            begin
              EmitCurve(AState, AStack[I], AStack[I + 1], AStack[I + 2],
                AStack[I + 3], AStack[I + 4], AStack[I + 5]);
              Inc(I, 6);
            end;
            if I + 1 < ATop then
              EmitLine(AState, AStack[I], AStack[I + 1]);
            ClearStack();
          end;
        25: // rlinecurve
          begin
            I := 0;
            while (ATop - I) > 6 do
            begin
              EmitLine(AState, AStack[I], AStack[I + 1]);
              Inc(I, 2);
            end;
            if I + 5 < ATop then
              EmitCurve(AState, AStack[I], AStack[I + 1], AStack[I + 2],
                AStack[I + 3], AStack[I + 4], AStack[I + 5]);
            ClearStack();
          end;
        26: // vvcurveto
          begin
            I := 0;
            if (ATop and 3) = 1 then
            begin
              VFloat := AStack[0];
              Inc(I);
            end
            else
              VFloat := 0.0;
            while I + 3 < ATop do
            begin
              EmitCurve(AState, VFloat, AStack[I], AStack[I + 1],
                AStack[I + 2], 0.0, AStack[I + 3]);
              VFloat := 0.0;
              Inc(I, 4);
            end;
            ClearStack();
          end;
        27: // hhcurveto
          begin
            I := 0;
            if (ATop and 3) = 1 then
            begin
              VFloat := AStack[0];
              Inc(I);
            end
            else
              VFloat := 0.0;
            while I + 3 < ATop do
            begin
              EmitCurve(AState, AStack[I], VFloat, AStack[I + 1],
                AStack[I + 2], AStack[I + 3], 0.0);
              VFloat := 0.0;
              Inc(I, 4);
            end;
            ClearStack();
          end;
        30, 31: // vhcurveto, hvcurveto
          begin
            I := 0;
            K := 0;
            while (ATop - I) >= 4 do
            begin
              if Op = 31 then
              begin
                if (K and 1) = 0 then
                begin
                  // horizontal start
                  if (ATop - I) = 5 then
                    EmitCurve(AState, AStack[I], 0.0, AStack[I + 1],
                      AStack[I + 2], AStack[I + 4], AStack[I + 3])
                  else
                    EmitCurve(AState, AStack[I], 0.0, AStack[I + 1],
                      AStack[I + 2], 0.0, AStack[I + 3]);
                end
                else
                begin
                  if (ATop - I) = 5 then
                    EmitCurve(AState, 0.0, AStack[I], AStack[I + 1],
                      AStack[I + 2], AStack[I + 3], AStack[I + 4])
                  else
                    EmitCurve(AState, 0.0, AStack[I], AStack[I + 1],
                      AStack[I + 2], AStack[I + 3], 0.0);
                end;
              end
              else
              begin
                if (K and 1) = 0 then
                begin
                  // vertical start
                  if (ATop - I) = 5 then
                    EmitCurve(AState, 0.0, AStack[I], AStack[I + 1],
                      AStack[I + 2], AStack[I + 3], AStack[I + 4])
                  else
                    EmitCurve(AState, 0.0, AStack[I], AStack[I + 1],
                      AStack[I + 2], AStack[I + 3], 0.0);
                end
                else
                begin
                  if (ATop - I) = 5 then
                    EmitCurve(AState, AStack[I], 0.0, AStack[I + 1],
                      AStack[I + 2], AStack[I + 4], AStack[I + 3])
                  else
                    EmitCurve(AState, AStack[I], 0.0, AStack[I + 1],
                      AStack[I + 2], 0.0, AStack[I + 3]);
                end;
              end;
              if (ATop - I) = 5 then
                Inc(I, 5)
              else
                Inc(I, 4);
              Inc(K);
            end;
            ClearStack();
          end;
        10: // callsubr
          begin
            SubrIdx := Round(PopVal());
            if (AFD >= 0) and (AFD < Length(FSubFonts)) then
            begin
              SubrIdx := SubrIdx + SubrBias(FSubFonts[AFD].LocalSubrs.Count);
              if (SubrIdx >= 0) and (SubrIdx < FSubFonts[AFD].LocalSubrs.Count) then
              begin
                ExecuteCharString(
                  IndexStart(FSubFonts[AFD].LocalSubrs, SubrIdx),
                  IndexEnd(FSubFonts[AFD].LocalSubrs, SubrIdx),
                  ADepth + 1, AFD, AState, AStack, ATop);
                if AState.Ended then Exit;
              end;
            end;
          end;
        29: // callgsubr
          begin
            SubrIdx := Round(PopVal());
            SubrIdx := SubrIdx + SubrBias(FGlobalSubrs.Count);
            if (SubrIdx >= 0) and (SubrIdx < FGlobalSubrs.Count) then
            begin
              ExecuteCharString(
                IndexStart(FGlobalSubrs, SubrIdx),
                IndexEnd(FGlobalSubrs, SubrIdx),
                ADepth + 1, AFD, AState, AStack, ATop);
              if AState.Ended then Exit;
            end;
          end;
        11: // return
          Exit;
        14: // endchar
          begin
            if (not AState.WidthSeen) and ((ATop = 1) or (ATop = 5)) then
            begin
              AState.Width := AStack[0];
              AState.WidthSeen := True;
            end;
            if AState.HasSubpath then
            begin
              AState.Path.ClosePolygon();
              AState.HasSubpath := False;
            end;
            AState.Ended := True;
            Exit;
          end;
        1203: // and
          begin
            VFloat := PopVal();
            if PopVal() <> 0 then
              if VFloat <> 0 then PushVal(1) else PushVal(0)
            else
              PushVal(0);
          end;
        1204: // or
          begin
            VFloat := PopVal();
            if (PopVal() <> 0) or (VFloat <> 0) then PushVal(1) else PushVal(0);
          end;
        1205: // not
          begin
            if PopVal() = 0 then PushVal(1) else PushVal(0);
          end;
        1209: // abs
          PushVal(Abs(PopVal()));
        1210: // add
          begin
            VFloat := PopVal();
            PushVal(PopVal() + VFloat);
          end;
        1211: // sub
          begin
            VFloat := PopVal();
            PushVal(PopVal() - VFloat);
          end;
        1212: // div
          begin
            VFloat := PopVal();
            VFloat2 := PopVal();
            if VFloat = 0.0 then PushVal(0) else PushVal(VFloat2 / VFloat);
          end;
        1214: // neg
          PushVal(-PopVal());
        1215: // eq
          begin
            VFloat := PopVal();
            if PopVal() = VFloat then PushVal(1) else PushVal(0);
          end;
        1218: // drop
          PopVal();
        1220: // put
          begin
            I := Round(PopVal());
            VFloat := PopVal();
            if (I >= 0) and (I < 32) then
              AState.Transient[I] := VFloat;
          end;
        1221: // get
          begin
            I := Round(PopVal());
            if (I >= 0) and (I < 32) then
              PushVal(AState.Transient[I])
            else
              PushVal(0);
          end;
        1222: // ifelse
          begin
            V2 := PopVal();
            V1 := PopVal();
            S2 := PopVal();
            S1 := PopVal();
            if V1 <= V2 then PushVal(S1) else PushVal(S2);
          end;
        1223: // random
          PushVal(0.5);
        1224: // mul
          begin
            VFloat := PopVal();
            PushVal(PopVal() * VFloat);
          end;
        1226: // sqrt
          begin
            VFloat := PopVal();
            if VFloat > 0.0 then PushVal(Sqrt(VFloat)) else PushVal(0.0);
          end;
        1227: // dup
          begin
            VFloat := PopVal();
            PushVal(VFloat);
            PushVal(VFloat);
          end;
        1228: // exch
          begin
            VFloat := PopVal();
            VFloat2 := PopVal();
            PushVal(VFloat);
            PushVal(VFloat2);
          end;
        1229: // index
          begin
            I := Round(PopVal());
            if I < 0 then I := 0;
            if ATop - 1 - I >= 0 then
              PushVal(AStack[ATop - 1 - I])
            else
              PushVal(0);
          end;
        1230: // roll
          begin
            RollShift := Round(PopVal());
            RollCount := Round(PopVal());
            if (RollCount > 0) and (RollCount <= ATop) then
            begin
              RollShift := RollShift mod RollCount;
              if RollShift < 0 then RollShift := RollShift + RollCount;
              if RollShift <> 0 then
              begin
                for I := 0 to RollCount - 1 do
                  RotateBuf[I] := AStack[ATop - RollCount + I];
                for I := 0 to RollCount - 1 do
                  AStack[ATop - RollCount + ((I + RollShift) mod RollCount)] := RotateBuf[I];
              end;
            end;
          end;
        1234: // hflex
          begin
            if ATop >= 7 then
            begin
              EmitCurve(AState, AStack[0], 0.0, AStack[1], AStack[2], AStack[3], 0.0);
              EmitCurve(AState, AStack[4], 0.0, AStack[5], -AStack[2], AStack[6], 0.0);
            end;
            ClearStack();
          end;
        1235: // flex
          begin
            if ATop >= 13 then
            begin
              EmitCurve(AState, AStack[0], AStack[1], AStack[2], AStack[3],
                AStack[4], AStack[5]);
              EmitCurve(AState, AStack[6], AStack[7], AStack[8], AStack[9],
                AStack[10], AStack[11]);
            end;
            ClearStack();
          end;
        1236: // hflex1
          begin
            if ATop >= 9 then
            begin
              EmitCurve(AState, AStack[0], AStack[1], AStack[2], AStack[3],
                AStack[4], -(AStack[1] + AStack[3]));
              EmitCurve(AState, AStack[5], 0.0, AStack[6], AStack[7],
                AStack[8], -AStack[7]);
            end;
            ClearStack();
          end;
        1237: // flex1
          begin
            if ATop >= 11 then
            begin
              VFloat := AStack[0] + AStack[2] + AStack[4] + AStack[6] + AStack[8];
              VFloat2 := AStack[1] + AStack[3] + AStack[5] + AStack[7] + AStack[9];
              EmitCurve(AState, AStack[0], AStack[1], AStack[2], AStack[3],
                AStack[4], AStack[5]);
              if Abs(VFloat) > Abs(VFloat2) then
                EmitCurve(AState, AStack[6], AStack[7], AStack[8], AStack[9],
                  AStack[10], -VFloat2)
              else
                EmitCurve(AState, AStack[6], AStack[7], AStack[8], AStack[9],
                  -VFloat, AStack[10]);
            end;
            ClearStack();
          end;
      else
        // Unknown operator: ignore operands.
        ClearStack();
      end;
    end;
  end;
end;

function TCFFFont.GetGlyphPath(const AGlyphIndex: UInt32; APath: TFloriaFontPath): Boolean;
var
  Gid, FD: Int32;
  State: TExecState;
  Stack: TStack;
  Top: Int32;
  Scale: Float64;
  Fa, Fb, Fc, FdVal, Fe, Ff: Float64;
  MA, MB, MC, MD, ME, MF: Float64;
begin
  Result := False;
  if (not Assigned(APath)) or (not FCharStrings.Valid) then Exit;
  Gid := Int32(AGlyphIndex);
  if (Gid < 0) or (Gid >= FCharStrings.Count) then Exit;

  FD := FDIndexForGlyph(Gid);
  APath.Clear();
  State.Path := APath;
  State.CurX := 0.0;
  State.CurY := 0.0;
  State.Width := 0.0;
  State.WidthSeen := False;
  State.NumStems := 0;
  State.Ended := False;
  State.HasSubpath := False;
  Top := 0;
  ExecuteCharString(IndexStart(FCharStrings, Gid), IndexEnd(FCharStrings, Gid),
    0, FD, State, Stack, Top);
  if State.HasSubpath then
  begin
    APath.ClosePolygon();
    State.HasSubpath := False;
  end;

  if (FD >= 0) and (FD < Length(FSubFonts)) and FSubFonts[FD].HasFontMatrix then
  begin
    Fa := FSubFonts[FD].FontMatrix[0];
    Fb := FSubFonts[FD].FontMatrix[1];
    Fc := FSubFonts[FD].FontMatrix[2];
    FdVal := FSubFonts[FD].FontMatrix[3];
    Fe := FSubFonts[FD].FontMatrix[4];
    Ff := FSubFonts[FD].FontMatrix[5];

    MA := FMatA * Fa + FMatC * Fb;
    MB := FMatB * Fa + FMatD * Fb;
    MC := FMatA * Fc + FMatC * FdVal;
    MD := FMatB * Fc + FMatD * FdVal;
    ME := FMatA * Fe + FMatC * Ff + FMatE;
    MF := FMatB * Fe + FMatD * Ff + FMatF;
  end
  else
  begin
    MA := FMatA;
    MB := FMatB;
    MC := FMatC;
    MD := FMatD;
    ME := FMatE;
    MF := FMatF;
  end;

  Scale := FUnitsPerEm;
  APath.Transform(MA * Scale, MB * Scale, MC * Scale,
    MD * Scale, ME * Scale, MF * Scale);
  Result := True;
end;

end.
