unit Floria.Path.Engine.Boolean;

// Floria.Path.Engine.Boolean
// ==========================
// First-party boolean operations on polygon sets: union, difference,
// intersection, and exclusive-or, under all four fill rules.
//
// Strategy
// --------
// This is a planar-arrangement approach rather than a Vatti-style sweep:
//
//   1. Snap every input to a fixed integer grid (10^precision).
//   2. Split every edge at each intersection with any other edge, so the
//      resulting segments never cross except at shared endpoints.
//   3. For each candidate segment, sample a point just off each side and
//      evaluate the fill rule of the original subject and clip contours
//      there. The segment is part of the result boundary only when the
//      "inside" verdict differs across it.
//   4. Keep boundary segments oriented with the interior on their left, then
//      chain them into closed contours.
//
// Classifying against the *original* contours (not the split ones) keeps the
// winding computation exact and independent of the splitting step. The only
// approximation is the perpendicular sampling distance, which is half a grid
// unit — well below the resolution the grid already imposes.
//
// Complexity is O(n^2) in the edge count for the intersection pass. That is
// deliberate: it is simple enough to verify, and adequate for UI-scale paths.
// A sweep-line broadphase is the obvious next optimisation if profiling
// demands it.


interface

uses
  SysUtils, Math,
  Floria.Geometry,
  Floria.Errors,
  Floria.Path.Engine;

// Applies AOp to ASubject and AClip. Returns freshly allocated geometry owned
// by the caller. Never returns a partially computed result.
function FloriaBooleanOp(AOp: TPathBooleanOp;
  const ASubject, AClip: TPathsD;
  AFillRule: TFillRule = frNonZero;
  APrecision: Int32 = 2): TPathsD;

// Normalises a path set: resolves self-intersections and applies the fill
// rule. This is what a self-union does.
function FloriaNormalizePaths(const APaths: TPathsD;
  AFillRule: TFillRule = frNonZero;
  APrecision: Int32 = 2): TPathsD;

const
  // Perpendicular sampling distance, in grid units. Inputs live on an integer
  // grid, so any distinct edges are at least one unit apart; half a unit keeps
  // the sample strictly inside the thinner of two adjacent regions.
  BOOLEAN_SAMPLE_OFFSET = 0.5;

  MAX_PATH_PRECISION = 8;
  MAX_PATH_COORD = 1000000000;

implementation

type
  TGridPt = record
    X, Y: Int64;
  end;

  TGridPath  = array of TGridPt;
  TGridPaths = array of TGridPath;

  TSegment = record
    A, B: TGridPt;
  end;

  TSegmentArray = array of TSegment;

  TPointArray = array of TGridPt;

// ---------------------------------------------------------------------------
// Grid conversion
// ---------------------------------------------------------------------------

procedure ValidatePrecision(APrecision: Int32);
begin
  if (APrecision < 0) or (APrecision > MAX_PATH_PRECISION) then
    raise EPathEngineError.CreateFmt('precision out of range: %d', [APrecision]);
end;

function ScaleToGrid(const APaths: TPathsD; AScale: Float64): TGridPaths;
var
  I, J: Int32;
  V: Float64;
begin
  SetLength(Result, Length(APaths));
  for I := 0 to High(APaths) do
  begin
    SetLength(Result[I], Length(APaths[I]));
    for J := 0 to High(APaths[I]) do
    begin
      V := APaths[I][J].X * AScale;
      if (V > MAX_PATH_COORD) or (V < -MAX_PATH_COORD) then
        raise EPathEngineError.CreateFmt(
          'coordinate out of range after scaling: %f', [APaths[I][J].X]);
      Result[I][J].X := Round(V);

      V := APaths[I][J].Y * AScale;
      if (V > MAX_PATH_COORD) or (V < -MAX_PATH_COORD) then
        raise EPathEngineError.CreateFmt(
          'coordinate out of range after scaling: %f', [APaths[I][J].Y]);
      Result[I][J].Y := Round(V);
    end;
  end;
end;

function UnscaleFromGrid(const APaths: TGridPaths; AInvScale: Float64): TPathsD;
var
  I, J: Int32;
begin
  SetLength(Result, Length(APaths));
  for I := 0 to High(APaths) do
  begin
    SetLength(Result[I], Length(APaths[I]));
    for J := 0 to High(APaths[I]) do
    begin
      Result[I][J].X := APaths[I][J].X * AInvScale;
      Result[I][J].Y := APaths[I][J].Y * AInvScale;
    end;
  end;
end;

// Drops consecutive duplicates, including a duplicate closing point. A closing
// point is implicit, so keeping it would create a zero-length edge.
function CleanGridPath(const APath: TGridPath): TGridPath;
var
  I, Count: Int32;
begin
  SetLength(Result, Length(APath));
  Count := 0;
  for I := 0 to High(APath) do
  begin
    if (Count > 0) and
       (Result[Count - 1].X = APath[I].X) and
       (Result[Count - 1].Y = APath[I].Y) then
      Continue;
    Result[Count] := APath[I];
    Inc(Count);
  end;

  // Drop a closing point identical to the start.
  if (Count > 1) and
     (Result[Count - 1].X = Result[0].X) and
     (Result[Count - 1].Y = Result[0].Y) then
    Dec(Count);

  SetLength(Result, Count);
end;

function CleanGridPaths(const APaths: TGridPaths): TGridPaths;
var
  I, Count: Int32;
begin
  SetLength(Result, Length(APaths));
  Count := 0;
  for I := 0 to High(APaths) do
  begin
    Result[Count] := CleanGridPath(APaths[I]);
    if Length(Result[Count]) >= 3 then
      Inc(Count);
  end;
  SetLength(Result, Count);
end;

// ---------------------------------------------------------------------------
// Winding and crossing counts
// ---------------------------------------------------------------------------

function IsLeft(const A, B, P: TGridPt): Float64;
begin
  Result := (B.X - A.X) * (P.Y - A.Y) - (P.X - A.X) * (B.Y - A.Y);
end;

// Accumulates winding number and ray-crossing count of APt over every contour.
// APt is expected to lie strictly off any edge.
procedure WindingOf(const APaths: TGridPaths; const APt: TGridPt;
  out AWinding, ACrossings: Int32);
var
  I, J, N, Prev: Int32;
  A, B: TGridPt;
  XIntersect: Float64;
begin
  AWinding := 0;
  ACrossings := 0;

  for I := 0 to High(APaths) do
  begin
    N := Length(APaths[I]);
    if N < 3 then
      Continue;

    Prev := N - 1;
    for J := 0 to N - 1 do
    begin
      A := APaths[I][Prev];
      B := APaths[I][J];

      // Even-odd: count crossings of a ray towards +X.
      if ((A.Y <= APt.Y) and (B.Y > APt.Y)) or
         ((B.Y <= APt.Y) and (A.Y > APt.Y)) then
      begin
        XIntersect := A.X + (APt.Y - A.Y) * (B.X - A.X) / (B.Y - A.Y);
        if XIntersect > APt.X then
          Inc(ACrossings);
      end;

      // Nonzero: signed crossings.
      if A.Y <= APt.Y then
      begin
        if (B.Y > APt.Y) and (IsLeft(A, B, APt) > 0) then
          Inc(AWinding);
      end
      else
      begin
        if (B.Y <= APt.Y) and (IsLeft(A, B, APt) < 0) then
          Dec(AWinding);
      end;

      Prev := J;
    end;
  end;
end;

function InsideByRule(AWinding, ACrossings: Int32; ARule: TFillRule): Boolean;
begin
  case ARule of
    frEvenOdd : Result := (ACrossings mod 2) <> 0;
    frNonZero : Result := AWinding <> 0;
    frPositive: Result := AWinding > 0;
    frNegative: Result := AWinding < 0;
  else
    Result := AWinding <> 0;
  end;
end;

function IsInside(const APaths: TGridPaths; const APt: TGridPt;
  ARule: TFillRule): Boolean;
var
  W, C: Int32;
begin
  WindingOf(APaths, APt, W, C);
  Result := InsideByRule(W, C, ARule);
end;

// Same accumulation as WindingOf, but the query point may lie between grid
// coordinates. Classification samples must not be rounded onto the integer
// grid: a rounded sample can leave a thin feature and drop it from the result.
procedure WindingOfPoint(const APaths: TGridPaths; const APtX, APtY: Float64;
  out AWinding, ACrossings: Int32);
var
  I, J, N, Prev: Int32;
  A, B: TGridPt;
  XIntersect, Side: Float64;
begin
  AWinding := 0;
  ACrossings := 0;

  for I := 0 to High(APaths) do
  begin
    N := Length(APaths[I]);
    if N < 3 then
      Continue;

    Prev := N - 1;
    for J := 0 to N - 1 do
    begin
      A := APaths[I][Prev];
      B := APaths[I][J];

      if ((A.Y <= APtY) and (B.Y > APtY)) or
         ((B.Y <= APtY) and (A.Y > APtY)) then
      begin
        XIntersect := A.X + (APtY - A.Y) * (B.X - A.X) / (B.Y - A.Y);
        if XIntersect > APtX then
          Inc(ACrossings);
      end;

      Side := (B.X - A.X) * (APtY - A.Y) - (APtX - A.X) * (B.Y - A.Y);

      if A.Y <= APtY then
      begin
        if (B.Y > APtY) and (Side > 0) then
          Inc(AWinding);
      end
      else
      begin
        if (B.Y <= APtY) and (Side < 0) then
          Dec(AWinding);
      end;

      Prev := J;
    end;
  end;
end;

function IsInsidePoint(const APaths: TGridPaths; APtX, APtY: Float64;
  ARule: TFillRule): Boolean;
var
  W, C: Int32;
begin
  WindingOfPoint(APaths, APtX, APtY, W, C);
  Result := InsideByRule(W, C, ARule);
end;


// ---------------------------------------------------------------------------
// Y-bucketed edge index
// ---------------------------------------------------------------------------

// Classifying a candidate segment needs the winding number of a probe point,
// which the naive implementation answered by scanning every vertex of the
// operand. That made classification O(split segments * vertices) and dominated
// the cost of large booleans.
//
// A ray-cast crossing test only ever looks at edges whose Y range spans the
// query point, so bucketing edges by Y turns each query into a scan of the few
// edges near that height. For typical path data that is one or two edges
// instead of thousands.
//
// An edge is registered in every bucket its Y range touches, so a bucket
// lookup cannot miss an edge that actually spans the query height.
type
  TYEdgeIndex = record
    YLo, YHi: Float64;
    BucketHeight: Float64;
    Buckets: array of array of Int32;
    EdgeA: array of TGridPt;
    EdgeB: array of TGridPt;
  end;

procedure BuildYIndex(out AIndex: TYEdgeIndex; const APaths: TGridPaths);
var
  I, J, N, Prev, EdgeCount, BucketCount, B0, B1, B: Int32;
  YMin, YMax, H: Float64;
  Ax, Ay, Bx, By: Int64;
begin
  EdgeCount := 0;
  YMin := 0;
  YMax := 0;
  for I := 0 to High(APaths) do
  begin
    N := Length(APaths[I]);
    if N < 3 then
      Continue;
    for J := 0 to N - 1 do
    begin
      Ax := APaths[I][J].X;
      Ay := APaths[I][J].Y;
      if EdgeCount = 0 then
      begin
        YMin := Ay;
        YMax := Ay;
      end
      else
      begin
        if Ay < YMin then YMin := Ay;
        if Ay > YMax then YMax := Ay;
      end;
      Inc(EdgeCount);
    end;
  end;

  SetLength(AIndex.EdgeA, EdgeCount);
  SetLength(AIndex.EdgeB, EdgeCount);

  EdgeCount := 0;
  for I := 0 to High(APaths) do
  begin
    N := Length(APaths[I]);
    if N < 3 then
      Continue;
    Prev := N - 1;
    for J := 0 to N - 1 do
    begin
      AIndex.EdgeA[EdgeCount] := APaths[I][Prev];
      AIndex.EdgeB[EdgeCount] := APaths[I][J];
      if APaths[I][J].Y < YMin then YMin := APaths[I][J].Y;
      if APaths[I][J].Y > YMax then YMax := APaths[I][J].Y;
      Inc(EdgeCount);
      Prev := J;
    end;
  end;

  AIndex.YLo := YMin;
  AIndex.YHi := YMax;

  if EdgeCount = 0 then
  begin
    AIndex.BucketHeight := 1;
    SetLength(AIndex.Buckets, 0);
    Exit;
  end;

  // Roughly one edge per two buckets keeps occupancy low without wasting
  // memory on very small inputs.
  BucketCount := EdgeCount div 2;
  if BucketCount < 16 then
    BucketCount := 16;
  if BucketCount > 8192 then
    BucketCount := 8192;

  H := (YMax - YMin) / BucketCount;
  if H <= 0 then
    H := 1;
  AIndex.BucketHeight := H;
  SetLength(AIndex.Buckets, BucketCount);

  for B := 0 to EdgeCount - 1 do
  begin
    if AIndex.EdgeA[B].Y < AIndex.EdgeB[B].Y then
    begin
      Ay := AIndex.EdgeA[B].Y;
      By := AIndex.EdgeB[B].Y;
    end
    else
    begin
      Ay := AIndex.EdgeB[B].Y;
      By := AIndex.EdgeA[B].Y;
    end;

    B0 := Trunc((Ay - YMin) / H);
    B1 := Trunc((By - YMin) / H);
    if B0 < 0 then B0 := 0;
    if B1 < 0 then B1 := 0;
    if B0 > BucketCount - 1 then B0 := BucketCount - 1;
    if B1 > BucketCount - 1 then B1 := BucketCount - 1;

    for J := B0 to B1 do
    begin
      SetLength(AIndex.Buckets[J], Length(AIndex.Buckets[J]) + 1);
      AIndex.Buckets[J][High(AIndex.Buckets[J])] := B;
    end;
  end;
end;

// Winding number and ray-crossing count at (APtX, APtY), consulting only the
// edges that can span that height.
procedure WindingIndexed(const AIndex: TYEdgeIndex;
  const APtX, APtY: Float64; out AWinding, ACrossings: Int32);
var
  K, B, BucketCount, Count: Int32;
  A, E: TGridPt;
  XIntersect, Side: Float64;
begin
  AWinding := 0;
  ACrossings := 0;

  BucketCount := Length(AIndex.Buckets);
  if BucketCount = 0 then
    Exit;

  B := Trunc((APtY - AIndex.YLo) / AIndex.BucketHeight);
  if B < 0 then B := 0;
  if B > BucketCount - 1 then B := BucketCount - 1;

  Count := Length(AIndex.Buckets[B]);
  for K := 0 to Count - 1 do
  begin
    A := AIndex.EdgeA[AIndex.Buckets[B][K]];
    E := AIndex.EdgeB[AIndex.Buckets[B][K]];

    if ((A.Y <= APtY) and (E.Y > APtY)) or
       ((E.Y <= APtY) and (A.Y > APtY)) then
    begin
      XIntersect := A.X + (APtY - A.Y) * (E.X - A.X) / (E.Y - A.Y);
      if XIntersect > APtX then
        Inc(ACrossings);
    end;

    Side := (E.X - A.X) * (APtY - A.Y) - (APtX - A.X) * (E.Y - A.Y);

    if A.Y <= APtY then
    begin
      if (E.Y > APtY) and (Side > 0) then
        Inc(AWinding);
    end
    else
    begin
      if (E.Y <= APtY) and (Side < 0) then
        Dec(AWinding);
    end;
  end;
end;

function IsInsideIndexed(const AIndex: TYEdgeIndex;
  const APtX, APtY: Float64; ARule: TFillRule): Boolean;
var
  W, C: Int32;
begin
  WindingIndexed(AIndex, APtX, APtY, W, C);
  Result := InsideByRule(W, C, ARule);
end;

// ---------------------------------------------------------------------------
// Intersections
// ---------------------------------------------------------------------------

type
  TSegSweepEntry = record
    Idx  : Int32;
    MinX : Int64;
    MaxX : Int64;
    MinY : Int64;
    MaxY : Int64;
  end;

  TParamBucket = record
    Count  : Int32;
    Cap    : Int32;
    Values : array of Float64;
  end;

procedure AddInteriorParam(var ABucket: TParamBucket; AValue: Float64);
var
  K, NewCap: Int32;
begin
  if (AValue < 1e-9) or (AValue > 1.0 - 1e-9) then
    Exit;
  for K := 0 to ABucket.Count - 1 do
    if Abs(ABucket.Values[K] - AValue) < 1e-9 then
      Exit;
  if ABucket.Count >= ABucket.Cap then
  begin
    if ABucket.Cap = 0 then NewCap := 4 else NewCap := ABucket.Cap * 2;
    ABucket.Cap := NewCap;
    SetLength(ABucket.Values, NewCap);
  end;
  ABucket.Values[ABucket.Count] := AValue;
  Inc(ABucket.Count);
end;

procedure SortSweepEntries(var AEntries: array of TSegSweepEntry; ALo, AHi: Int32);
var
  I, J: Int32;
  Pivot: Int64;
  Tmp: TSegSweepEntry;
begin
  while ALo < AHi do
  begin
    Pivot := AEntries[(ALo + AHi) div 2].MinY;
    I := ALo;
    J := AHi;
    repeat
      while AEntries[I].MinY < Pivot do Inc(I);
      while AEntries[J].MinY > Pivot do Dec(J);
      if I <= J then
      begin
        Tmp := AEntries[I];
        AEntries[I] := AEntries[J];
        AEntries[J] := Tmp;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    if ALo < J then
      SortSweepEntries(AEntries, ALo, J);
    ALo := I;
  end;
end;

procedure SplitAllSegments(const AAll: TSegmentArray;
  var AOutput: TSegmentArray; out AOutputCount: Int32);
var
  N, K, M, I, J, PCnt: Int32;
  Entries: array of TSegSweepEntry;
  Buckets: array of TParamBucket;
  EK, EM: TSegSweepEntry;
  P, Q, R, S: TGridPt;
  DX1, DY1, DX2, DY2, RXPX, RYPY, Denom, T, U, Tmp: Float64;
  PrevT, CurT: Float64;
  PrevX, PrevY, CurX, CurY: Int64;

  procedure EmitSeg(const AX1, AY1, AX2, AY2: Int64);
  begin
    if AOutputCount >= Length(AOutput) then
      SetLength(AOutput, Max(16, Length(AOutput) * 2));
    AOutput[AOutputCount].A.X := AX1;
    AOutput[AOutputCount].A.Y := AY1;
    AOutput[AOutputCount].B.X := AX2;
    AOutput[AOutputCount].B.Y := AY2;
    Inc(AOutputCount);
  end;

begin
  AOutputCount := 0;
  N := Length(AAll);
  if N = 0 then Exit;

  SetLength(Entries, N);
  SetLength(Buckets, N);
  for I := 0 to N - 1 do
  begin
    P := AAll[I].A;
    Q := AAll[I].B;
    Entries[I].Idx := I;
    if P.X < Q.X then begin Entries[I].MinX := P.X; Entries[I].MaxX := Q.X; end
    else begin Entries[I].MinX := Q.X; Entries[I].MaxX := P.X; end;
    if P.Y < Q.Y then begin Entries[I].MinY := P.Y; Entries[I].MaxY := Q.Y; end
    else begin Entries[I].MinY := Q.Y; Entries[I].MaxY := P.Y; end;
    Buckets[I].Count := 0;
    Buckets[I].Cap := 0;
    SetLength(Buckets[I].Values, 0);
  end;

  if N > 1 then
    SortSweepEntries(Entries, 0, N - 1);

  for K := 0 to N - 1 do
  begin
    EK := Entries[K];
    P := AAll[EK.Idx].A;
    Q := AAll[EK.Idx].B;
    DX1 := Float64(Q.X - P.X);
    DY1 := Float64(Q.Y - P.Y);

    for M := K + 1 to N - 1 do
    begin
      EM := Entries[M];
      if EM.MinY > EK.MaxY then
        Break;
      if (EK.MaxX < EM.MinX) or (EK.MinX > EM.MaxX) then
        Continue;

      R := AAll[EM.Idx].A;
      S := AAll[EM.Idx].B;
      DX2 := Float64(S.X - R.X);
      DY2 := Float64(S.Y - R.Y);
      RXPX := Float64(R.X - P.X);
      RYPY := Float64(R.Y - P.Y);

      Denom := DX1 * DY2 - DY1 * DX2;
      if Abs(Denom) < 1e-12 then
      begin
        if Abs(RXPX * DY1 - RYPY * DX1) < 1e-9 then
        begin
          if DX1 <> 0.0 then
          begin
            AddInteriorParam(Buckets[EK.Idx], RXPX / DX1);
            AddInteriorParam(Buckets[EK.Idx], Float64(S.X - P.X) / DX1);
          end
          else if DY1 <> 0.0 then
          begin
            AddInteriorParam(Buckets[EK.Idx], RYPY / DY1);
            AddInteriorParam(Buckets[EK.Idx], Float64(S.Y - P.Y) / DY1);
          end;
        end;
        if Abs((-RXPX) * DY2 - (-RYPY) * DX2) < 1e-9 then
        begin
          if DX2 <> 0.0 then
          begin
            AddInteriorParam(Buckets[EM.Idx], (-RXPX) / DX2);
            AddInteriorParam(Buckets[EM.Idx], Float64(Q.X - R.X) / DX2);
          end
          else if DY2 <> 0.0 then
          begin
            AddInteriorParam(Buckets[EM.Idx], (-RYPY) / DY2);
            AddInteriorParam(Buckets[EM.Idx], Float64(Q.Y - R.Y) / DY2);
          end;
        end;
        Continue;
      end;

      T := (RXPX * DY2 - RYPY * DX2) / Denom;
      if (T < -1e-12) or (T > 1.0 + 1e-12) then
        Continue;
      U := (RXPX * DY1 - RYPY * DX1) / Denom;
      if (U < -1e-12) or (U > 1.0 + 1e-12) then
        Continue;

      AddInteriorParam(Buckets[EK.Idx], T);
      AddInteriorParam(Buckets[EM.Idx], U);
    end;
  end;

  for I := 0 to N - 1 do
  begin
    PCnt := Buckets[I].Count;
    if PCnt = 0 then
    begin
      EmitSeg(AAll[I].A.X, AAll[I].A.Y, AAll[I].B.X, AAll[I].B.Y);
      Continue;
    end;

    // Sort interior parameters
    for K := 1 to PCnt - 1 do
    begin
      Tmp := Buckets[I].Values[K];
      J := K - 1;
      while (J >= 0) and (Buckets[I].Values[J] > Tmp) do
      begin
        Buckets[I].Values[J + 1] := Buckets[I].Values[J];
        Dec(J);
      end;
      Buckets[I].Values[J + 1] := Tmp;
    end;

    P := AAll[I].A;
    Q := AAll[I].B;
    DX1 := Float64(Q.X - P.X);
    DY1 := Float64(Q.Y - P.Y);

    PrevT := 0.0;
    PrevX := P.X;
    PrevY := P.Y;
    for K := 0 to PCnt - 1 do
    begin
      CurT := Buckets[I].Values[K];
      if CurT - PrevT >= 1e-12 then
      begin
        CurX := Round(P.X + DX1 * CurT);
        CurY := Round(P.Y + DY1 * CurT);
        EmitSeg(PrevX, PrevY, CurX, CurY);
        PrevX := CurX;
        PrevY := CurY;
      end;
      PrevT := CurT;
    end;
    if 1.0 - PrevT >= 1e-12 then
      EmitSeg(PrevX, PrevY, Q.X, Q.Y);
    SetLength(Buckets[I].Values, 0);
  end;

  SetLength(Buckets, 0);
  SetLength(Entries, 0);
end;

// ---------------------------------------------------------------------------
// Boundary extraction
// ---------------------------------------------------------------------------

type
  TOpPredicate = function(AInSubject, AInClip: Boolean): Boolean;

function PredUnion(AInSubject, AInClip: Boolean): Boolean;
begin
  Result := AInSubject or AInClip;
end;

function PredDifference(AInSubject, AInClip: Boolean): Boolean;
begin
  Result := AInSubject and not AInClip;
end;

function PredIntersect(AInSubject, AInClip: Boolean): Boolean;
begin
  Result := AInSubject and AInClip;
end;

function PredXor(AInSubject, AInClip: Boolean): Boolean;
begin
  Result := AInSubject xor AInClip;
end;

function PredicateFor(AOp: TPathBooleanOp): TOpPredicate;
begin
  case AOp of
    pboUnion     : Result := @PredUnion;
    pboDifference: Result := @PredDifference;
    pboIntersect : Result := @PredIntersect;
    pboXor       : Result := @PredXor;
  else
    raise EPathEngineError.Create('unsupported boolean operation');
  end;
end;

// True when the two directed segments are identical.
function SameSegment(const A, B: TSegment): Boolean;
begin
  Result := (A.A.X = B.A.X) and (A.A.Y = B.A.Y) and
            (A.B.X = B.B.X) and (A.B.Y = B.B.Y);
end;

// Sorts segments by (A, B) and drops adjacent duplicates.
//
// Deduplicating as a post-pass rather than by scanning what has been kept so
// far matters: the previous version compared every candidate against every
// already-kept segment, which is another O(n^2) over the edge count and showed
// up clearly once classification was made cheap.
procedure SortAndDedupeSegments(var ASegs: TSegmentArray; var ACount: Int32);
var
  Tmp: TSegment;
  OutCount, I: Int32;

  function Before(const L, R: TSegment): Boolean;
  begin
    if L.A.X <> R.A.X then Exit(L.A.X < R.A.X);
    if L.A.Y <> R.A.Y then Exit(L.A.Y < R.A.Y);
    if L.B.X <> R.B.X then Exit(L.B.X < R.B.X);
    Result := L.B.Y < R.B.Y;
  end;

  procedure Sort(ALo, AHi: Int32);
  var
    I2, J2: Int32;
    Pivot: TSegment;
  begin
    if ALo >= AHi then
      Exit;
    Pivot := ASegs[(ALo + AHi) div 2];
    I2 := ALo;
    J2 := AHi;
    repeat
      while Before(ASegs[I2], Pivot) do Inc(I2);
      while Before(Pivot, ASegs[J2]) do Dec(J2);
      if I2 <= J2 then
      begin
        Tmp := ASegs[I2];
        ASegs[I2] := ASegs[J2];
        ASegs[J2] := Tmp;
        Inc(I2);
        Dec(J2);
      end;
    until I2 > J2;
    if ALo < J2 then Sort(ALo, J2);
    if I2 < AHi then Sort(I2, AHi);
  end;

begin
  if ACount = 0 then
    Exit;

  Sort(0, ACount - 1);

  OutCount := 1;
  for I := 1 to ACount - 1 do
    if not SameSegment(ASegs[I], ASegs[OutCount - 1]) then
    begin
      ASegs[OutCount] := ASegs[I];
      Inc(OutCount);
    end;

  ACount := OutCount;
end;

// Index sort of ASegs by start vertex, so the chaining walk can find the
// segments that begin at a given point without scanning the whole array.
//
// Before this, every step of every walk scanned all segments to find a
// successor, which made chaining O(n^2) on its own and dominated the cost of
// large booleans.
procedure SortSegmentOrder(var AOrder: array of Int32;
  const ASegs: TSegmentArray; ALo, AHi: Int32);
var
  I, J, Pivot, Tmp: Int32;

  function Less(ALeft, ARight: Int32): Boolean;
  begin
    if ASegs[AOrder[ALeft]].A.X <> ASegs[AOrder[ARight]].A.X then
      Exit(ASegs[AOrder[ALeft]].A.X < ASegs[AOrder[ARight]].A.X);
    if ASegs[AOrder[ALeft]].A.Y <> ASegs[AOrder[ARight]].A.Y then
      Exit(ASegs[AOrder[ALeft]].A.Y < ASegs[AOrder[ARight]].A.Y);
    Result := AOrder[ALeft] < AOrder[ARight];
  end;

begin
  if ALo >= AHi then
    Exit;

  // Insertion sort is faster for the short runs quicksort bottoms out on.
  if AHi - ALo < 12 then
  begin
    for I := ALo + 1 to AHi do
    begin
      Tmp := AOrder[I];
      J := I - 1;
      while (J >= ALo) and (ASegs[AOrder[J]].A.X > ASegs[Tmp].A.X) do
      begin
        AOrder[J + 1] := AOrder[J];
        Dec(J);
      end;
      while (J >= ALo) and (ASegs[AOrder[J]].A.X = ASegs[Tmp].A.X) and
            (ASegs[AOrder[J]].A.Y > ASegs[Tmp].A.Y) do
      begin
        AOrder[J + 1] := AOrder[J];
        Dec(J);
      end;
      AOrder[J + 1] := Tmp;
    end;
    Exit;
  end;

  Pivot := AOrder[(ALo + AHi) div 2];
  I := ALo;
  J := AHi;
  repeat
    while (ASegs[AOrder[I]].A.X < ASegs[Pivot].A.X) or
          ((ASegs[AOrder[I]].A.X = ASegs[Pivot].A.X) and
           (ASegs[AOrder[I]].A.Y < ASegs[Pivot].A.Y)) do
      Inc(I);
    while (ASegs[AOrder[J]].A.X > ASegs[Pivot].A.X) or
          ((ASegs[AOrder[J]].A.X = ASegs[Pivot].A.X) and
           (ASegs[AOrder[J]].A.Y > ASegs[Pivot].A.Y)) do
      Dec(J);
    if I <= J then
    begin
      Tmp := AOrder[I];
      AOrder[I] := AOrder[J];
      AOrder[J] := Tmp;
      Inc(I);
      Dec(J);
    end;
  until I > J;

  if ALo < J then
    SortSegmentOrder(AOrder, ASegs, ALo, J);
  if I < AHi then
    SortSegmentOrder(AOrder, ASegs, I, AHi);
end;

// Chains directed boundary segments into closed contours.
//
// Segments are grouped by their start vertex. At a junction the most clockwise
// outgoing edge is chosen (smallest signed turn), which keeps the filled
// region on the left and traces one region's boundary at a time.
//
// Each iteration appends the start vertex of the segment it consumes, and the
// closing segment is consumed explicitly before the walk ends. Recording the
// final vertex is what makes the contour geometrically closed; exiting the
// loop as soon as the end vertex matched the start used to drop the last
// corner and silently shrink the result.
function ChainSegments(const ASegments: TSegmentArray): TGridPaths;
var
  Used: array of Boolean;
  Order: array of Int32;
  I, J, Current, NextIdx, Count, OutCount, Steps: Int32;
  Contour: TGridPath;
  BestAngle, Angle: Float64;
  DX, DY, EX, EY, Cross, Dot: Float64;
  Found, Closed: Boolean;
  ScanFrom, ScanTo: Int32;

  // First position in Order whose segment starts at or after (AX, AY).
  function LowerBound(AX, AY: Int64): Int32;
  var
    Lo, Hi, Mid: Int32;
  begin
    Lo := 0;
    Hi := Length(Order);
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if (ASegments[Order[Mid]].A.X < AX) or
         ((ASegments[Order[Mid]].A.X = AX) and (ASegments[Order[Mid]].A.Y < AY)) then
        Lo := Mid + 1
      else
        Hi := Mid;
    end;
    Result := Lo;
  end;

begin
  SetLength(Result, 0);
  if Length(ASegments) = 0 then
    Exit;

  SetLength(Used, Length(ASegments));
  for I := 0 to High(Used) do
    Used[I] := False;

  SetLength(Order, Length(ASegments));
  for I := 0 to High(Order) do
    Order[I] := I;
  SortSegmentOrder(Order, ASegments, 0, High(Order));

  OutCount := 0;
  for I := 0 to High(ASegments) do
  begin
    if Used[I] then
      Continue;

    SetLength(Contour, 0);
    Count := 0;
    Current := I;
    Steps := 0;
    Closed := False;

    while True do
    begin
      Used[Current] := True;
      SetLength(Contour, Count + 1);
      Contour[Count] := ASegments[Current].A;
      Inc(Count);
      Inc(Steps);

      if Steps > Length(ASegments) then
        Break;

      DX := ASegments[Current].B.X - ASegments[Current].A.X;
      DY := ASegments[Current].B.Y - ASegments[Current].A.Y;

      NextIdx := -1;
      BestAngle := 0.0;
      Found := False;

      // Only segments starting exactly at the current end vertex are
      // candidates; the sorted index turns that into a contiguous run.
      ScanFrom := LowerBound(ASegments[Current].B.X, ASegments[Current].B.Y);
      ScanTo := ScanFrom;
      while (ScanTo < Length(Order)) and
            (ASegments[Order[ScanTo]].A.X = ASegments[Current].B.X) and
            (ASegments[Order[ScanTo]].A.Y = ASegments[Current].B.Y) do
        Inc(ScanTo);

      for J := ScanFrom to ScanTo - 1 do
      begin
        if Used[Order[J]] then
          Continue;

        EX := ASegments[Order[J]].B.X - ASegments[Order[J]].A.X;
        EY := ASegments[Order[J]].B.Y - ASegments[Order[J]].A.Y;
        Cross := DX * EY - DY * EX;
        Dot := DX * EX + DY * EY;
        Angle := ArcTan2(Cross, Dot);

        if (not Found) or (Angle < BestAngle) then
        begin
          NextIdx := Order[J];
          BestAngle := Angle;
          Found := True;
        end;
      end;

      if not Found then
        Break;

      if (ASegments[NextIdx].B.X = ASegments[I].A.X) and
         (ASegments[NextIdx].B.Y = ASegments[I].A.Y) then
      begin
        Used[NextIdx] := True;
        SetLength(Contour, Count + 1);
        Contour[Count] := ASegments[NextIdx].A;
        Inc(Count);
        Closed := True;
        Break;
      end;

      Current := NextIdx;
    end;

    if Closed and (Count >= 3) then
    begin
      SetLength(Result, OutCount + 1);
      Result[OutCount] := Contour;
      Inc(OutCount);
    end;
  end;

  SetLength(Result, OutCount);
end;

// ---------------------------------------------------------------------------
// Entry points
// ---------------------------------------------------------------------------

function FloriaNormalizePaths(const APaths: TPathsD;
  AFillRule: TFillRule; APrecision: Int32): TPathsD;
begin
  Result := FloriaBooleanOp(pboUnion, APaths, nil, AFillRule, APrecision);
end;

function FloriaBooleanOp(AOp: TPathBooleanOp;
  const ASubject, AClip: TPathsD;
  AFillRule: TFillRule; APrecision: Int32): TPathsD;
var
  Scale, InvScale: Float64;
  SubjGrid, ClipGrid: TGridPaths;
  SubjIndex, ClipIndex: TYEdgeIndex;
  AllSegments: TSegmentArray;
  SplitSegments: TSegmentArray;
  SplitCount, I, J, K: Int32;
  Boundary: TSegmentArray;
  BoundaryCount: Int32;
  MidX, MidY, NX, NY, Len: Float64;
  InSubjL, InClipL, InSubjR, InClipR: Boolean;
  InsideL, InsideR: Boolean;
  Found: Boolean;
  OpPred: TOpPredicate;
  Chained: TGridPaths;
  CleanResult: TGridPaths;
begin
  ValidatePrecision(APrecision);

  Scale := Power(10, APrecision);
  InvScale := 1.0 / Scale;

  SubjGrid := CleanGridPaths(ScaleToGrid(ASubject, Scale));
  ClipGrid := CleanGridPaths(ScaleToGrid(AClip, Scale));

  BuildYIndex(SubjIndex, SubjGrid);
  BuildYIndex(ClipIndex, ClipGrid);

  // Collect every edge from both operands.
  SetLength(AllSegments, 0);
  SplitCount := 0;
  for I := 0 to High(SubjGrid) do
    for J := 0 to High(SubjGrid[I]) do
    begin
      if SplitCount >= Length(AllSegments) then
        SetLength(AllSegments, Max(16, Length(AllSegments) * 2));
      AllSegments[SplitCount].A := SubjGrid[I][J];
      if J = High(SubjGrid[I]) then
        AllSegments[SplitCount].B := SubjGrid[I][0]
      else
        AllSegments[SplitCount].B := SubjGrid[I][J + 1];
      Inc(SplitCount);
    end;

  for I := 0 to High(ClipGrid) do
    for J := 0 to High(ClipGrid[I]) do
    begin
      if SplitCount >= Length(AllSegments) then
        SetLength(AllSegments, Max(16, Length(AllSegments) * 2));
      AllSegments[SplitCount].A := ClipGrid[I][J];
      if J = High(ClipGrid[I]) then
        AllSegments[SplitCount].B := ClipGrid[I][0]
      else
        AllSegments[SplitCount].B := ClipGrid[I][J + 1];
      Inc(SplitCount);
    end;

  SetLength(AllSegments, SplitCount);

  // Split at every intersection via Y-sweep broadphase.
  SetLength(SplitSegments, Max(16, SplitCount * 2));
  SplitAllSegments(AllSegments, SplitSegments, SplitCount);
  SetLength(SplitSegments, SplitCount);

  // Classify each piece and keep the ones on the result boundary.
  OpPred := PredicateFor(AOp);
  SetLength(Boundary, Length(SplitSegments));
  BoundaryCount := 0;

  for I := 0 to High(SplitSegments) do
  begin
    // Skip zero-length pieces.
    if (SplitSegments[I].A.X = SplitSegments[I].B.X) and
       (SplitSegments[I].A.Y = SplitSegments[I].B.Y) then
      Continue;

    MidX := (SplitSegments[I].A.X + SplitSegments[I].B.X) * 0.5;
    MidY := (SplitSegments[I].A.Y + SplitSegments[I].B.Y) * 0.5;

    NX := -(SplitSegments[I].B.Y - SplitSegments[I].A.Y);
    NY :=  (SplitSegments[I].B.X - SplitSegments[I].A.X);
    Len := Sqrt(NX * NX + NY * NY);
    if Len = 0 then
      Continue;
    NX := NX / Len * BOOLEAN_SAMPLE_OFFSET;
    NY := NY / Len * BOOLEAN_SAMPLE_OFFSET;

    InSubjL := IsInsideIndexed(SubjIndex, MidX + NX, MidY + NY, AFillRule);
    InClipL := IsInsideIndexed(ClipIndex, MidX + NX, MidY + NY, AFillRule);
    InsideL := OpPred(InSubjL, InClipL);

    InSubjR := IsInsideIndexed(SubjIndex, MidX - NX, MidY - NY, AFillRule);
    InClipR := IsInsideIndexed(ClipIndex, MidX - NX, MidY - NY, AFillRule);
    InsideR := OpPred(InSubjR, InClipR);

    if InsideL = InsideR then
      Continue;

    // Orient so the filled side is on the left.
    if InsideL then
      Boundary[BoundaryCount] := SplitSegments[I]
    else
    begin
      Boundary[BoundaryCount].A := SplitSegments[I].B;
      Boundary[BoundaryCount].B := SplitSegments[I].A;
    end;
    Inc(BoundaryCount);
  end;

  SortAndDedupeSegments(Boundary, BoundaryCount);
  SetLength(Boundary, BoundaryCount);
  Chained := ChainSegments(Boundary);
  CleanResult := CleanGridPaths(Chained);

  Result := UnscaleFromGrid(CleanResult, InvScale);
end;

end.
