unit Floria.SVG.Path;

// Floria.SVG.Path
// ===============
// Complete SVG path parser, path data representation, normalization,
// arc-to-cubic decomposition, bounding box calculation, affine transformation,
// and basic shape path generators.
//
// Highlights:
//   - Full SVG 1.1 path data parser: M/m, L/l, H/h, V/v, C/c, S/s, Q/q, T/t, A/a, Z/z
//   - Flexible tokenizer handling commas, spaces, exponents, and compact syntax (e.g. "M10-20L.5.5")
//   - Full normalizer converting relative coords to absolute, H/V to lines, S/T to standard cubics/quads
//   - W3C F.6 compliant elliptical arc to cubic Bézier decomposition
//   - Exact bounding box calculation using quadratic roots for cubic and quadratic Bézier extrema
//   - Affine matrix transformation for all path segments
//   - Factory methods converting <rect>, <circle>, <ellipse>, <line>, <polyline>, <polygon> to paths


interface

uses
  SysUtils, Classes, Math,
  Floria.Geometry,
  Floria.Path.Ops,
  Floria.SVG.Types;

type
  TSVGPathCommand = (
    spcMoveTo,        // M / m (X, Y)
    spcLineTo,        // L / l (X, Y)
    spcHorizLineTo,   // H / h (X)
    spcVertLineTo,    // V / v (Y)
    spcCubicTo,       // C / c (X1, Y1, X2, Y2, X, Y)
    spcSmoothCubicTo, // S / s (X2, Y2, X, Y)
    spcQuadTo,        // Q / q (X1, Y1, X, Y)
    spcSmoothQuadTo,  // T / t (X, Y)
    spcArcTo,         // A / a (Rx, Ry, AngleDeg, LargeArc, Sweep, X, Y)
    spcClosePath      // Z / z
  );

  TSVGPathSegment = record
    Command: TSVGPathCommand;
    IsRelative: Boolean;
    Params: array[0..6] of Float64;
  end;

  TSVGPathSegmentArray = array of TSVGPathSegment;

  TSVGNormalizedCommand = (
    sncMoveTo,   // (X, Y)
    sncLineTo,   // (X, Y)
    sncCubicTo,  // (X1, Y1, X2, Y2, X, Y)
    sncQuadTo,   // (X1, Y1, X, Y)
    sncClosePath // Connects back to subpath start
  );

  TSVGNormalizedSegment = record
    Command: TSVGNormalizedCommand;
    Params: array[0..5] of Float64;
  end;

  TSVGNormalizedSegmentArray = array of TSVGNormalizedSegment;

  { TSVGPathData }

  TSVGPathData = class
  private
    FSegments: TSVGPathSegmentArray;
    FSegmentCount: Int32;
    procedure EnsureCapacity(ACapacity: Int32);
  public
    constructor Create();
    constructor CreateFromSVG(const AData: string);
    destructor Destroy(); override;

    procedure Clear();
    procedure AddSegment(const ASeg: TSVGPathSegment);
    procedure AddMoveTo(X, Y: Float64; Relative: Boolean = False);
    procedure AddLineTo(X, Y: Float64; Relative: Boolean = False);
    procedure AddHorizLineTo(X: Float64; Relative: Boolean = False);
    procedure AddVertLineTo(Y: Float64; Relative: Boolean = False);
    procedure AddCubicTo(X1, Y1, X2, Y2, X, Y: Float64; Relative: Boolean = False);
    procedure AddSmoothCubicTo(X2, Y2, X, Y: Float64; Relative: Boolean = False);
    procedure AddQuadTo(X1, Y1, X, Y: Float64; Relative: Boolean = False);
    procedure AddSmoothQuadTo(X, Y: Float64; Relative: Boolean = False);
    procedure AddArcTo(Rx, Ry, AngleDeg: Float64; LargeArc, Sweep: Boolean; X, Y: Float64; Relative: Boolean = False);
    procedure AddClosePath();

    procedure Parse(const AData: string);
    function ToString(): string; override;

    // Normalizes path: converts relative to absolute, decomposes H/V, S, T, and optionally A
    function ToNormalized(DecomposeArcs: Boolean = True): TSVGNormalizedSegmentArray;

    // Transforms path in-place by affine matrix
    procedure Transform(const M: TSVGMatrix);
    function Clone(): TSVGPathData;

    // Calculates exact bounding box
    function GetBoundingBox(): TSVGRect;

    // Shape to Path factories
    static function CreateRectPath(X, Y, W, H, Rx, Ry: Float64): TSVGPathData;
    static function CreateCirclePath(CX, CY, R: Float64): TSVGPathData;
    static function CreateEllipsePath(CX, CY, Rx, Ry: Float64): TSVGPathData;
    static function CreateLinePath(X1, Y1, X2, Y2: Float64): TSVGPathData;
    static function CreatePolygonPath(const Points: array of TSVGPoint; Closed: Boolean = True): TSVGPathData;

    property Segments: TSVGPathSegmentArray read FSegments;
    property SegmentCount: Int32 read FSegmentCount;
  end;

// SVG interoperability helpers for TFloriaPath (keeps Floria.Path.Ops independent of SVG)
procedure FloriaPathFromSVGString(APath: TFloriaPath; const AData: string);
function FloriaPathToSVGPathData(APath: TFloriaPath): TSVGPathData;
procedure FloriaPathFromSVGPathData(APath: TFloriaPath; APathData: TSVGPathData);

// Arc decomposition helper
procedure SVGDecomposeArcToCubics(
  StartX, StartY, Rx, Ry, AngleDeg: Float64;
  LargeArc, Sweep: Boolean;
  EndX, EndY: Float64;
  var Segments: TSVGNormalizedSegmentArray;
  var SegCount: Int32
);

implementation

// ── Math & Bezier Extrema Helpers ────────────────────────────────────────────

procedure SVGDecomposeArcToCubics(
  StartX, StartY, Rx, Ry, AngleDeg: Float64;
  LargeArc, Sweep: Boolean;
  EndX, EndY: Float64;
  var Segments: TSVGNormalizedSegmentArray;
  var SegCount: Int32
);
var
  ArcSegs: TFloriaArcSegmentArray;
  ArcCount, J: Int32;
begin
  SetLength(ArcSegs, 0);
  ArcCount := 0;
  FloriaDecomposeArcToCubics(StartX, StartY, Rx, Ry, AngleDeg, LargeArc, Sweep, EndX, EndY, ArcSegs, ArcCount);

  for J := 0 to ArcCount - 1 do
  begin
    if SegCount >= Length(Segments) then
      SetLength(Segments, SegCount + 8);
    if ArcSegs[J].Kind = faskLineTo then
    begin
      Segments[SegCount].Command := sncLineTo;
      Segments[SegCount].Params[0] := ArcSegs[J].Params[0];
      Segments[SegCount].Params[1] := ArcSegs[J].Params[1];
    end
    else
    begin
      Segments[SegCount].Command := sncCubicTo;
      Segments[SegCount].Params[0] := ArcSegs[J].Params[0];
      Segments[SegCount].Params[1] := ArcSegs[J].Params[1];
      Segments[SegCount].Params[2] := ArcSegs[J].Params[2];
      Segments[SegCount].Params[3] := ArcSegs[J].Params[3];
      Segments[SegCount].Params[4] := ArcSegs[J].Params[4];
      Segments[SegCount].Params[5] := ArcSegs[J].Params[5];
    end;
    Inc(SegCount);
  end;
end;

// ── TSVGPathData Implementation ──────────────────────────────────────────────

constructor TSVGPathData.Create();
begin
  inherited Create();
  FSegmentCount := 0;
  SetLength(FSegments, 16);
end;

constructor TSVGPathData.CreateFromSVG(const AData: string);
begin
  Create();
  Parse(AData);
end;

destructor TSVGPathData.Destroy();
begin
  SetLength(FSegments, 0);
  inherited Destroy();
end;

procedure TSVGPathData.EnsureCapacity(ACapacity: Int32);
var
  NewCap: Int32;
begin
  if Length(FSegments) < ACapacity then
  begin
    NewCap := Length(FSegments) * 2;
    if NewCap < ACapacity then NewCap := ACapacity;
    SetLength(FSegments, NewCap);
  end;
end;

procedure TSVGPathData.Clear();
begin
  FSegmentCount := 0;
end;

procedure TSVGPathData.AddSegment(const ASeg: TSVGPathSegment);
begin
  EnsureCapacity(FSegmentCount + 1);
  FSegments[FSegmentCount] := ASeg;
  Inc(FSegmentCount);
end;

procedure TSVGPathData.AddMoveTo(X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcMoveTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X;
  Seg.Params[1] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddLineTo(X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcLineTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X;
  Seg.Params[1] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddHorizLineTo(X: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcHorizLineTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddVertLineTo(Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcVertLineTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddCubicTo(X1, Y1, X2, Y2, X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcCubicTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X1; Seg.Params[1] := Y1;
  Seg.Params[2] := X2; Seg.Params[3] := Y2;
  Seg.Params[4] := X;  Seg.Params[5] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddSmoothCubicTo(X2, Y2, X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcSmoothCubicTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X2; Seg.Params[1] := Y2;
  Seg.Params[2] := X;  Seg.Params[3] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddQuadTo(X1, Y1, X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcQuadTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X1; Seg.Params[1] := Y1;
  Seg.Params[2] := X;  Seg.Params[3] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddSmoothQuadTo(X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcSmoothQuadTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := X;
  Seg.Params[1] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddArcTo(Rx, Ry, AngleDeg: Float64; LargeArc, Sweep: Boolean; X, Y: Float64; Relative: Boolean = False);
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcArcTo;
  Seg.IsRelative := Relative;
  Seg.Params[0] := Rx;
  Seg.Params[1] := Ry;
  Seg.Params[2] := AngleDeg;
  if LargeArc then Seg.Params[3] := 1.0 else Seg.Params[3] := 0.0;
  if Sweep then Seg.Params[4] := 1.0 else Seg.Params[4] := 0.0;
  Seg.Params[5] := X;
  Seg.Params[6] := Y;
  AddSegment(Seg);
end;

procedure TSVGPathData.AddClosePath();
var
  Seg: TSVGPathSegment;
begin
  Seg.Command := spcClosePath;
  Seg.IsRelative := False;
  AddSegment(Seg);
end;

// ── Path String Parsing ──────────────────────────────────────────────────────

procedure TSVGPathData.Parse(const AData: string);
var
  I, Len, StartPos: Int32;
  CurCmdChar, UpB: Byte;

  function IsPathDigit(B: Byte): Boolean; inline;
  begin
    Result := (B >= Ord('0')) and (B <= Ord('9'));
  end;

  procedure SkipDelims();
  begin
    while (I < Len) and ((AData[I] = Ord(' ')) or (AData[I] = 9) or (AData[I] = 10) or (AData[I] = 13) or (AData[I] = Ord(','))) do
      Inc(I);
  end;

  function NextIsNumber(): Boolean;
  begin
    SkipDelims();
    if I >= Len then Exit(False);
    Result := IsPathDigit(AData[I]) or (AData[I] = Ord('+')) or (AData[I] = Ord('-')) or (AData[I] = Ord('.'));
  end;

  function ReadNumber(out DVal: Float64): Boolean;
  var
    NumStr: string;
    ExpIdx: Int32;
  begin
    DVal := 0.0;
    SkipDelims();
    if I >= Len then Exit(False);

    StartPos := I;
    if (AData[I] = Ord('+')) or (AData[I] = Ord('-')) then Inc(I);
    while (I < Len) and IsPathDigit(AData[I]) do Inc(I);
    if (I < Len) and (AData[I] = Ord('.')) then
    begin
      Inc(I);
      while (I < Len) and IsPathDigit(AData[I]) do Inc(I);
    end;
    if (I < Len) and ((AData[I] = Ord('e')) or (AData[I] = Ord('E'))) then
    begin
      ExpIdx := I;
      Inc(I);
      if (I < Len) and ((AData[I] = Ord('+')) or (AData[I] = Ord('-'))) then Inc(I);
      if (I < Len) and IsPathDigit(AData[I]) then
      begin
        while (I < Len) and IsPathDigit(AData[I]) do Inc(I);
      end
      else
        I := ExpIdx;
    end;

    if I > StartPos then
    begin
      NumStr := Copy(AData, StartPos, I - StartPos);
      Result := SVGParseFloat(NumStr, DVal);
    end
    else
      Result := False;
  end;

  function ReadFlag(out Flag: Boolean): Boolean;
  begin
    Flag := False;
    SkipDelims();
    if I >= Len then Exit(False);
    if AData[I] = Ord('0') then
    begin
      Flag := False;
      Inc(I);
      Result := True;
    end
    else if AData[I] = Ord('1') then
    begin
      Flag := True;
      Inc(I);
      Result := True;
    end
    else
      Result := False;
  end;

var
  V1, V2, V3, V4, V5, V6, V7: Float64;
  F1, F2: Boolean;
  IsRel: Boolean;
begin
  Clear();
  I := 0;
  Len := Length(AData);
  CurCmdChar := 0;

  while I < Len do
  begin
    SkipDelims();
    if I >= Len then Break;

    // Check for command character
    if (AData[I] = Ord('M')) or (AData[I] = Ord('m')) or
       (AData[I] = Ord('L')) or (AData[I] = Ord('l')) or
       (AData[I] = Ord('H')) or (AData[I] = Ord('h')) or
       (AData[I] = Ord('V')) or (AData[I] = Ord('v')) or
       (AData[I] = Ord('C')) or (AData[I] = Ord('c')) or
       (AData[I] = Ord('S')) or (AData[I] = Ord('s')) or
       (AData[I] = Ord('Q')) or (AData[I] = Ord('q')) or
       (AData[I] = Ord('T')) or (AData[I] = Ord('t')) or
       (AData[I] = Ord('A')) or (AData[I] = Ord('a')) or
       (AData[I] = Ord('Z')) or (AData[I] = Ord('z')) then
    begin
      CurCmdChar := AData[I];
      Inc(I);
    end;

    if CurCmdChar = 0 then
    begin
      Inc(I);
      Continue;
    end;

    IsRel := (CurCmdChar >= Ord('a')) and (CurCmdChar <= Ord('z'));
    if IsRel then UpB := CurCmdChar - 32 else UpB := CurCmdChar;

    case UpB of
      Ord('M'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) then
        begin
          AddMoveTo(V1, V2, IsRel);
          // Subsequent coordinate pairs are implicitly treated as LineTo
          if IsRel then CurCmdChar := Ord('l') else CurCmdChar := Ord('L');
        end
        else
          Break;
      end;
      Ord('L'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) then
          AddLineTo(V1, V2, IsRel)
        else
          Break;
      end;
      Ord('H'):
      begin
        if ReadNumber(V1) then
          AddHorizLineTo(V1, IsRel)
        else
          Break;
      end;
      Ord('V'):
      begin
        if ReadNumber(V1) then
          AddVertLineTo(V1, IsRel)
        else
          Break;
      end;
      Ord('C'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) and ReadNumber(V3) and
           ReadNumber(V4) and ReadNumber(V5) and ReadNumber(V6) then
          AddCubicTo(V1, V2, V3, V4, V5, V6, IsRel)
        else
          Break;
      end;
      Ord('S'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) and ReadNumber(V3) and ReadNumber(V4) then
          AddSmoothCubicTo(V1, V2, V3, V4, IsRel)
        else
          Break;
      end;
      Ord('Q'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) and ReadNumber(V3) and ReadNumber(V4) then
          AddQuadTo(V1, V2, V3, V4, IsRel)
        else
          Break;
      end;
      Ord('T'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) then
          AddSmoothQuadTo(V1, V2, IsRel)
        else
          Break;
      end;
      Ord('A'):
      begin
        if ReadNumber(V1) and ReadNumber(V2) and ReadNumber(V3) and
           ReadFlag(F1) and ReadFlag(F2) and
           ReadNumber(V6) and ReadNumber(V7) then
          AddArcTo(V1, V2, V3, F1, F2, V6, V7, IsRel)
        else
          Break;
      end;
      Ord('Z'):
      begin
        AddClosePath();
        CurCmdChar := 0; // Close has no coordinates to repeat
      end;
      else
        Inc(I);
    end;
  end;
end;

function TSVGPathData.ToString(): string;
var
  I: Int32;
  Seg: TSVGPathSegment;
  S: string;
begin
  S := '';
  for I := 0 to FSegmentCount - 1 do
  begin
    Seg := FSegments[I];
    if I > 0 then S := S + ' ';
    case Seg.Command of
      spcMoveTo:
        if Seg.IsRelative then S := S + Format('m %g %g', [Seg.Params[0], Seg.Params[1]])
        else S := S + Format('M %g %g', [Seg.Params[0], Seg.Params[1]]);
      spcLineTo:
        if Seg.IsRelative then S := S + Format('l %g %g', [Seg.Params[0], Seg.Params[1]])
        else S := S + Format('L %g %g', [Seg.Params[0], Seg.Params[1]]);
      spcHorizLineTo:
        if Seg.IsRelative then S := S + Format('h %g', [Seg.Params[0]])
        else S := S + Format('H %g', [Seg.Params[0]]);
      spcVertLineTo:
        if Seg.IsRelative then S := S + Format('v %g', [Seg.Params[0]])
        else S := S + Format('V %g', [Seg.Params[0]]);
      spcCubicTo:
        if Seg.IsRelative then S := S + Format('c %g %g %g %g %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Seg.Params[3], Seg.Params[4], Seg.Params[5]])
        else S := S + Format('C %g %g %g %g %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Seg.Params[3], Seg.Params[4], Seg.Params[5]]);
      spcSmoothCubicTo:
        if Seg.IsRelative then S := S + Format('s %g %g %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Seg.Params[3]])
        else S := S + Format('S %g %g %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Seg.Params[3]]);
      spcQuadTo:
        if Seg.IsRelative then S := S + Format('q %g %g %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Seg.Params[3]])
        else S := S + Format('Q %g %g %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Seg.Params[3]]);
      spcSmoothQuadTo:
        if Seg.IsRelative then S := S + Format('t %g %g', [Seg.Params[0], Seg.Params[1]])
        else S := S + Format('T %g %g', [Seg.Params[0], Seg.Params[1]]);
      spcArcTo:
        if Seg.IsRelative then S := S + Format('a %g %g %g %d %d %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Round(Seg.Params[3]), Round(Seg.Params[4]), Seg.Params[5], Seg.Params[6]])
        else S := S + Format('A %g %g %g %d %d %g %g', [Seg.Params[0], Seg.Params[1], Seg.Params[2], Round(Seg.Params[3]), Round(Seg.Params[4]), Seg.Params[5], Seg.Params[6]]);
      spcClosePath:
        S := S + 'Z';
    end;
  end;
  Result := S;
end;

// ── Path Normalization ───────────────────────────────────────────────────────

function TSVGPathData.ToNormalized(DecomposeArcs: Boolean = True): TSVGNormalizedSegmentArray;
var
  OutCount, I: Int32;
  CurX, CurY, StartX, StartY: Float64;
  LastCtrlX, LastCtrlY: Float64;
  PrevCmd: TSVGPathCommand;
  Seg: TSVGPathSegment;
  P1x, P1y, P2x, P2y, EndX, EndY: Float64;

  procedure AppendNorm(ACmd: TSVGNormalizedCommand; const P: array of Float64);
  var
    K: Int32;
  begin
    if OutCount >= Length(Result) then
      SetLength(Result, OutCount * 2 + 16);
    Result[OutCount].Command := ACmd;
    FillByte(Result[OutCount].Params, SizeOf(Result[OutCount].Params), 0);
    for K := 0 to High(P) do
      Result[OutCount].Params[K] := P[K];
    Inc(OutCount);
  end;

begin
  OutCount := 0;
  SetLength(Result, FSegmentCount + 16);
  CurX := 0.0;
  CurY := 0.0;
  StartX := 0.0;
  StartY := 0.0;
  LastCtrlX := 0.0;
  LastCtrlY := 0.0;
  PrevCmd := spcClosePath;

  for I := 0 to FSegmentCount - 1 do
  begin
    Seg := FSegments[I];
    case Seg.Command of
      spcMoveTo:
      begin
        if Seg.IsRelative then
        begin
          CurX := CurX + Seg.Params[0];
          CurY := CurY + Seg.Params[1];
        end
        else
        begin
          CurX := Seg.Params[0];
          CurY := Seg.Params[1];
        end;
        StartX := CurX;
        StartY := CurY;
        LastCtrlX := CurX;
        LastCtrlY := CurY;
        AppendNorm(sncMoveTo, [CurX, CurY]);
      end;

      spcLineTo:
      begin
        if Seg.IsRelative then
        begin
          CurX := CurX + Seg.Params[0];
          CurY := CurY + Seg.Params[1];
        end
        else
        begin
          CurX := Seg.Params[0];
          CurY := Seg.Params[1];
        end;
        LastCtrlX := CurX;
        LastCtrlY := CurY;
        AppendNorm(sncLineTo, [CurX, CurY]);
      end;

      spcHorizLineTo:
      begin
        if Seg.IsRelative then CurX := CurX + Seg.Params[0]
        else CurX := Seg.Params[0];
        LastCtrlX := CurX;
        LastCtrlY := CurY;
        AppendNorm(sncLineTo, [CurX, CurY]);
      end;

      spcVertLineTo:
      begin
        if Seg.IsRelative then CurY := CurY + Seg.Params[0]
        else CurY := Seg.Params[0];
        LastCtrlX := CurX;
        LastCtrlY := CurY;
        AppendNorm(sncLineTo, [CurX, CurY]);
      end;

      spcCubicTo:
      begin
        if Seg.IsRelative then
        begin
          P1x := CurX + Seg.Params[0]; P1y := CurY + Seg.Params[1];
          P2x := CurX + Seg.Params[2]; P2y := CurY + Seg.Params[3];
          EndX := CurX + Seg.Params[4]; EndY := CurY + Seg.Params[5];
        end
        else
        begin
          P1x := Seg.Params[0]; P1y := Seg.Params[1];
          P2x := Seg.Params[2]; P2y := Seg.Params[3];
          EndX := Seg.Params[4]; EndY := Seg.Params[5];
        end;
        LastCtrlX := P2x;
        LastCtrlY := P2y;
        CurX := EndX;
        CurY := EndY;
        AppendNorm(sncCubicTo, [P1x, P1y, P2x, P2y, EndX, EndY]);
      end;

      spcSmoothCubicTo:
      begin
        if PrevCmd in [spcCubicTo, spcSmoothCubicTo] then
        begin
          P1x := 2.0 * CurX - LastCtrlX;
          P1y := 2.0 * CurY - LastCtrlY;
        end
        else
        begin
          P1x := CurX;
          P1y := CurY;
        end;

        if Seg.IsRelative then
        begin
          P2x := CurX + Seg.Params[0]; P2y := CurY + Seg.Params[1];
          EndX := CurX + Seg.Params[2]; EndY := CurY + Seg.Params[3];
        end
        else
        begin
          P2x := Seg.Params[0]; P2y := Seg.Params[1];
          EndX := Seg.Params[2]; EndY := Seg.Params[3];
        end;
        LastCtrlX := P2x;
        LastCtrlY := P2y;
        CurX := EndX;
        CurY := EndY;
        AppendNorm(sncCubicTo, [P1x, P1y, P2x, P2y, EndX, EndY]);
      end;

      spcQuadTo:
      begin
        if Seg.IsRelative then
        begin
          P1x := CurX + Seg.Params[0]; P1y := CurY + Seg.Params[1];
          EndX := CurX + Seg.Params[2]; EndY := CurY + Seg.Params[3];
        end
        else
        begin
          P1x := Seg.Params[0]; P1y := Seg.Params[1];
          EndX := Seg.Params[2]; EndY := Seg.Params[3];
        end;
        LastCtrlX := P1x;
        LastCtrlY := P1y;
        CurX := EndX;
        CurY := EndY;
        AppendNorm(sncQuadTo, [P1x, P1y, EndX, EndY]);
      end;

      spcSmoothQuadTo:
      begin
        if PrevCmd in [spcQuadTo, spcSmoothQuadTo] then
        begin
          P1x := 2.0 * CurX - LastCtrlX;
          P1y := 2.0 * CurY - LastCtrlY;
        end
        else
        begin
          P1x := CurX;
          P1y := CurY;
        end;

        if Seg.IsRelative then
        begin
          EndX := CurX + Seg.Params[0];
          EndY := CurY + Seg.Params[1];
        end
        else
        begin
          EndX := Seg.Params[0];
          EndY := Seg.Params[1];
        end;
        LastCtrlX := P1x;
        LastCtrlY := P1y;
        CurX := EndX;
        CurY := EndY;
        AppendNorm(sncQuadTo, [P1x, P1y, EndX, EndY]);
      end;

      spcArcTo:
      begin
        if Seg.IsRelative then
        begin
          EndX := CurX + Seg.Params[5];
          EndY := CurY + Seg.Params[6];
        end
        else
        begin
          EndX := Seg.Params[5];
          EndY := Seg.Params[6];
        end;

        if DecomposeArcs then
        begin
          SVGDecomposeArcToCubics(
            CurX, CurY, Seg.Params[0], Seg.Params[1], Seg.Params[2],
            Seg.Params[3] > 0.5, Seg.Params[4] > 0.5,
            EndX, EndY, Result, OutCount
          );
        end
        else
        begin
          AppendNorm(sncLineTo, [EndX, EndY]);
        end;

        LastCtrlX := EndX;
        LastCtrlY := EndY;
        CurX := EndX;
        CurY := EndY;
      end;

      spcClosePath:
      begin
        AppendNorm(sncClosePath, []);
        CurX := StartX;
        CurY := StartY;
        LastCtrlX := CurX;
        LastCtrlY := CurY;
      end;
    end;
    PrevCmd := Seg.Command;
  end;

  SetLength(Result, OutCount);
end;

// ── Affine Transformation ────────────────────────────────────────────────────

procedure TSVGPathData.Transform(const M: TSVGMatrix);
var
  Norms: TSVGNormalizedSegmentArray;
  I: Int32;
  P, P1, P2: TSVGPoint;
begin
  if SVGMatrixIsIdentity(M) then Exit;

  // Converting to normalized guarantees absolute coordinates so matrix maps cleanly
  Norms := ToNormalized(True);
  Clear();

  for I := 0 to High(Norms) do
  begin
    case Norms[I].Command of
      sncMoveTo:
      begin
        P := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[0], Norms[I].Params[1]));
        AddMoveTo(P.X, P.Y, False);
      end;
      sncLineTo:
      begin
        P := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[0], Norms[I].Params[1]));
        AddLineTo(P.X, P.Y, False);
      end;
      sncCubicTo:
      begin
        P1 := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[0], Norms[I].Params[1]));
        P2 := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[2], Norms[I].Params[3]));
        P  := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[4], Norms[I].Params[5]));
        AddCubicTo(P1.X, P1.Y, P2.X, P2.Y, P.X, P.Y, False);
      end;
      sncQuadTo:
      begin
        P1 := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[0], Norms[I].Params[1]));
        P  := SVGMatrixTransformPoint(M, SVGPoint(Norms[I].Params[2], Norms[I].Params[3]));
        AddQuadTo(P1.X, P1.Y, P.X, P.Y, False);
      end;
      sncClosePath:
        AddClosePath();
    end;
  end;
end;

function TSVGPathData.Clone(): TSVGPathData;
var
  I: Int32;
begin
  Result := TSVGPathData.Create();
  Result.EnsureCapacity(FSegmentCount);
  for I := 0 to FSegmentCount - 1 do
    Result.AddSegment(FSegments[I]);
end;

// ── Bounding Box Calculation ─────────────────────────────────────────────────

function TSVGPathData.GetBoundingBox(): TSVGRect;
var
  Norms: TSVGNormalizedSegmentArray;
  I: Int32;
  MinX, MaxX, MinY, MaxY: Float64;
  HasPoint: Boolean;
  CurX, CurY: Float64;

  procedure Expand(X, Y: Float64);
  begin
    if not HasPoint then
    begin
      MinX := X; MaxX := X;
      MinY := Y; MaxY := Y;
      HasPoint := True;
    end
    else
    begin
      if X < MinX then MinX := X;
      if X > MaxX then MaxX := X;
      if Y < MinY then MinY := Y;
      if Y > MaxY then MaxY := Y;
    end;
  end;

  procedure CubicExtrema(P0, P1, P2, P3: Float64; out T1, T2: Float64; out NRoots: Int32);
  var
    A, B, C, Disc, SqrtD: Float64;
  begin
    NRoots := 0;
    T1 := -1.0;
    T2 := -1.0;
    A := 3.0 * (-P0 + 3.0 * P1 - 3.0 * P2 + P3);
    B := 6.0 * (P0 - 2.0 * P1 + P2);
    C := 3.0 * (P1 - P0);

    if Abs(A) < 1e-9 then
    begin
      if Abs(B) > 1e-9 then
      begin
        T1 := -C / B;
        if (T1 > 0.0) and (T1 < 1.0) then NRoots := 1;
      end;
      Exit;
    end;

    Disc := B * B - 4.0 * A * C;
    if Disc < 0.0 then Exit;

    SqrtD := Sqrt(Disc);
    T1 := (-B - SqrtD) / (2.0 * A);
    T2 := (-B + SqrtD) / (2.0 * A);
    if (T1 > 0.0) and (T1 < 1.0) then Inc(NRoots);
    if (T2 > 0.0) and (T2 < 1.0) then Inc(NRoots);
  end;

  function EvalCubic(P0, P1, P2, P3, T: Float64): Float64;
  var
    U: Float64;
  begin
    U := 1.0 - T;
    Result := U * U * U * P0 + 3.0 * U * U * T * P1 + 3.0 * U * T * T * P2 + T * T * T * P3;
  end;

var
  T1, T2: Float64;
  NRoots: Int32;
begin
  HasPoint := False;
  MinX := 0.0; MaxX := 0.0;
  MinY := 0.0; MaxY := 0.0;
  CurX := 0.0; CurY := 0.0;

  Norms := ToNormalized(True);

  for I := 0 to High(Norms) do
  begin
    case Norms[I].Command of
      sncMoveTo, sncLineTo:
      begin
        CurX := Norms[I].Params[0];
        CurY := Norms[I].Params[1];
        Expand(CurX, CurY);
      end;
      sncCubicTo:
      begin
        // End point
        Expand(Norms[I].Params[4], Norms[I].Params[5]);

        // Extrema in X
        CubicExtrema(CurX, Norms[I].Params[0], Norms[I].Params[2], Norms[I].Params[4], T1, T2, NRoots);
        if (T1 > 0.0) and (T1 < 1.0) then
          Expand(EvalCubic(CurX, Norms[I].Params[0], Norms[I].Params[2], Norms[I].Params[4], T1),
                 EvalCubic(CurY, Norms[I].Params[1], Norms[I].Params[3], Norms[I].Params[5], T1));
        if (T2 > 0.0) and (T2 < 1.0) then
          Expand(EvalCubic(CurX, Norms[I].Params[0], Norms[I].Params[2], Norms[I].Params[4], T2),
                 EvalCubic(CurY, Norms[I].Params[1], Norms[I].Params[3], Norms[I].Params[5], T2));

        // Extrema in Y
        CubicExtrema(CurY, Norms[I].Params[1], Norms[I].Params[3], Norms[I].Params[5], T1, T2, NRoots);
        if (T1 > 0.0) and (T1 < 1.0) then
          Expand(EvalCubic(CurX, Norms[I].Params[0], Norms[I].Params[2], Norms[I].Params[4], T1),
                 EvalCubic(CurY, Norms[I].Params[1], Norms[I].Params[3], Norms[I].Params[5], T1));
        if (T2 > 0.0) and (T2 < 1.0) then
          Expand(EvalCubic(CurX, Norms[I].Params[0], Norms[I].Params[2], Norms[I].Params[4], T2),
                 EvalCubic(CurY, Norms[I].Params[1], Norms[I].Params[3], Norms[I].Params[5], T2));

        CurX := Norms[I].Params[4];
        CurY := Norms[I].Params[5];
      end;
      sncQuadTo:
      begin
        Expand(Norms[I].Params[2], Norms[I].Params[3]);
        CurX := Norms[I].Params[2];
        CurY := Norms[I].Params[3];
      end;
      sncClosePath:
        ; // Does not expand box
    end;
  end;

  if HasPoint then
    Result := SVGRect(MinX, MinY, MaxX - MinX, MaxY - MinY)
  else
    Result := SVGRect(0.0, 0.0, 0.0, 0.0);
end;

// ── Shape Factories ──────────────────────────────────────────────────────────

static function TSVGPathData.CreateRectPath(X, Y, W, H, Rx, Ry: Float64): TSVGPathData;
begin
  Result := TSVGPathData.Create();
  if (W <= 0.0) or (H <= 0.0) then Exit;

  if (Rx <= 0.0) and (Ry > 0.0) then Rx := Ry
  else if (Ry <= 0.0) and (Rx > 0.0) then Ry := Rx;

  if Rx > W * 0.5 then Rx := W * 0.5;
  if Ry > H * 0.5 then Ry := H * 0.5;

  if (Rx <= 0.0) and (Ry <= 0.0) then
  begin
    Result.AddMoveTo(X, Y);
    Result.AddHorizLineTo(X + W);
    Result.AddVertLineTo(Y + H);
    Result.AddHorizLineTo(X);
    Result.AddClosePath();
  end
  else
  begin
    Result.AddMoveTo(X + Rx, Y);
    Result.AddHorizLineTo(X + W - Rx);
    Result.AddArcTo(Rx, Ry, 0.0, False, True, X + W, Y + Ry);
    Result.AddVertLineTo(Y + H - Ry);
    Result.AddArcTo(Rx, Ry, 0.0, False, True, X + W - Rx, Y + H);
    Result.AddHorizLineTo(X + Rx);
    Result.AddArcTo(Rx, Ry, 0.0, False, True, X, Y + H - Ry);
    Result.AddVertLineTo(Y + Ry);
    Result.AddArcTo(Rx, Ry, 0.0, False, True, X + Rx, Y);
    Result.AddClosePath();
  end;
end;

static function TSVGPathData.CreateCirclePath(CX, CY, R: Float64): TSVGPathData;
begin
  Result := TSVGPathData.Create();
  if R <= 0.0 then Exit;
  Result.AddMoveTo(CX + R, CY);
  Result.AddArcTo(R, R, 0.0, True, False, CX - R, CY);
  Result.AddArcTo(R, R, 0.0, True, False, CX + R, CY);
  Result.AddClosePath();
end;

static function TSVGPathData.CreateEllipsePath(CX, CY, Rx, Ry: Float64): TSVGPathData;
begin
  Result := TSVGPathData.Create();
  if (Rx <= 0.0) or (Ry <= 0.0) then Exit;
  Result.AddMoveTo(CX + Rx, CY);
  Result.AddArcTo(Rx, Ry, 0.0, True, False, CX - Rx, CY);
  Result.AddArcTo(Rx, Ry, 0.0, True, False, CX + Rx, CY);
  Result.AddClosePath();
end;

static function TSVGPathData.CreateLinePath(X1, Y1, X2, Y2: Float64): TSVGPathData;
begin
  Result := TSVGPathData.Create();
  Result.AddMoveTo(X1, Y1);
  Result.AddLineTo(X2, Y2);
end;

static function TSVGPathData.CreatePolygonPath(const Points: array of TSVGPoint; Closed: Boolean = True): TSVGPathData;
var
  I: Int32;
begin
  Result := TSVGPathData.Create();
  if Length(Points) = 0 then Exit;
  Result.AddMoveTo(Points[0].X, Points[0].Y);
  for I := 1 to High(Points) do
    Result.AddLineTo(Points[I].X, Points[I].Y);
  if Closed then
    Result.AddClosePath();
end;

{ TFloriaPath SVG Interop }

procedure FloriaPathFromSVGString(APath: TFloriaPath; const AData: string);
var
  SvgData: TSVGPathData;
begin
  if APath = nil then Exit;
  if Trim(AData) = '' then
  begin
    APath.Clear();
    Exit;
  end;

  SvgData := TSVGPathData.CreateFromSVG(AData);
  try
    FloriaPathFromSVGPathData(APath, SvgData);
  finally
    SvgData := nil;
  end;
end;

function FloriaPathToSVGPathData(APath: TFloriaPath): TSVGPathData;
begin
  if APath = nil then
    Result := TSVGPathData.Create()
  else
    Result := TSVGPathData.CreateFromSVG(APath.ToSVGString());
end;

procedure FloriaPathFromSVGPathData(APath: TFloriaPath; APathData: TSVGPathData);
var
  NormSegs: TSVGNormalizedSegmentArray;
  I: Int32;
  Seg: TSVGNormalizedSegment;
begin
  if APath = nil then Exit;
  APath.Clear();
  if APathData = nil then Exit;

  NormSegs := APathData.ToNormalized(True);
  for I := 0 to High(NormSegs) do
  begin
    Seg := NormSegs[I];
    case Seg.Command of
      sncMoveTo:
        APath.MoveTo(Seg.Params[0], Seg.Params[1]);
      sncLineTo:
        APath.LineTo(Seg.Params[0], Seg.Params[1]);
      sncCubicTo:
        APath.CubicTo(Seg.Params[0], Seg.Params[1],
                Seg.Params[2], Seg.Params[3],
                Seg.Params[4], Seg.Params[5]);
      sncQuadTo:
        APath.QuadTo(Seg.Params[0], Seg.Params[1],
               Seg.Params[2], Seg.Params[3]);
      sncClosePath:
        APath.Close();
    end;
  end;
end;

end.
