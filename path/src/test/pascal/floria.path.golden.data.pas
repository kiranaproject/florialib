unit Floria.Path.Golden.Data;

// Floria.Path.Golden.Data
// =======================
// GENERATED FILE - do not edit by hand.
//
// Frozen expected results for the path-engine regression corpus, captured
// from the reference implementation (clipper2) before it was removed.
// Regenerate with tools/pathgolden while a reference backend still exists.
//
// Each row records the total absolute area and the bounds of the result.
// Area is the primary invariant. Bounds are only meaningful when area is
// non-zero, and catch translated or clipped geometry that happens to
// preserve area.
//
// ContourCount is recorded for diagnostics but is NOT asserted: backends
// may legitimately differ in how they split zero-area remnants, and the
// reference engine sometimes returns a degenerate contour where a
// first-party engine returns none.


interface

type
  TGoldenResult = record
    Name        : string;
    Area        : Float64;
    ContourCount: Int32;
    Left        : Float64;
    Top         : Float64;
    Right       : Float64;
    Bottom      : Float64;
  end;

const
  GOLDEN_COUNT = 33;

// Returns the recorded result for AName. Raises if the name is unknown, so a
// renamed or removed corpus case fails loudly instead of silently skipping.
function GoldenResult(const AName: string): TGoldenResult;

implementation

uses
  SysUtils,
  Floria.Path.Engine;

var
  GOLDEN: array[0..GOLDEN_COUNT - 1] of TGoldenResult;
  GGoldenInit: Boolean = False;

procedure SetGolden(Idx: Int32; const AName: string; AArea: Float64;
  AContourCount: Int32; ALeft, ATop, ARight, ABottom: Float64);
begin
  GOLDEN[Idx].Name := AName;
  GOLDEN[Idx].Area := AArea;
  GOLDEN[Idx].ContourCount := AContourCount;
  GOLDEN[Idx].Left := ALeft;
  GOLDEN[Idx].Top := ATop;
  GOLDEN[Idx].Right := ARight;
  GOLDEN[Idx].Bottom := ABottom;
end;

procedure EnsureGoldenInit();
begin
  if GGoldenInit then Exit;
  GGoldenInit := True;
  SetGolden(0, 'bool.union.overlap', 15000.0, 1, 0.0, 0.0, 150.0, 100.0);
  SetGolden(1, 'bool.difference.overlap', 5000.0, 1, 0.0, 0.0, 50.0, 100.0);
  SetGolden(2, 'bool.intersect.overlap', 5000.0, 1, 50.0, 0.0, 100.0, 100.0);
  SetGolden(3, 'bool.xor.overlap', 10000.0, 2, 0.0, 0.0, 150.0, 100.0);
  SetGolden(4, 'bool.union.disjoint', 20000.0, 2, 0.0, 0.0, 300.0, 100.0);
  SetGolden(5, 'bool.intersect.disjoint', 0.0, 0, 0.0, 0.0, 0.0, 0.0);
  SetGolden(6, 'bool.union.nested', 10000.0, 1, 0.0, 0.0, 100.0, 100.0);
  SetGolden(7, 'bool.difference.nested', 7500.0, 2, 0.0, 0.0, 100.0, 100.0);
  SetGolden(8, 'bool.intersect.nested', 2500.0, 1, 25.0, 25.0, 75.0, 75.0);
  SetGolden(9, 'bool.union.identical', 10000.0, 1, 0.0, 0.0, 100.0, 100.0);
  SetGolden(10, 'bool.intersect.identical', 10000.0, 1, 0.0, 0.0, 100.0, 100.0);
  SetGolden(11, 'bool.difference.identical', 0.0, 0, 0.0, 0.0, 0.0, 0.0);
  SetGolden(12, 'bool.union.triangle-square', 6250.0, 1, 0.0, 0.0, 100.0, 100.0);
  SetGolden(13, 'bool.intersect.triangle-square', 3750.0, 1, 0.0, 0.0, 100.0, 50.0);
  SetGolden(14, 'bool.difference.triangle-square', 1250.0, 1, 25.0, 50.0, 75.0, 100.0);
  SetGolden(15, 'bool.xor.triangle-square', 2500.0, 3, 0.0, 0.0, 100.0, 100.0);
  SetGolden(16, 'bool.union.collinear', 20000.0, 1, 0.0, 0.0, 200.0, 100.0);
  SetGolden(17, 'bool.union.corner-touch', 20000.0, 2, 0.0, 0.0, 200.0, 200.0);
  SetGolden(18, 'bool.intersect.corner-touch', 0.0, 0, 0.0, 0.0, 0.0, 0.0);
  SetGolden(19, 'bool.selfunion.nonzero', 10000.0, 1, 0.0, 0.0, 100.0, 100.0);
  SetGolden(20, 'bool.selfunion.evenodd', 7500.0, 2, 0.0, 0.0, 100.0, 100.0);
  SetGolden(21, 'offset.inflate.miter', 12100.0, 1, -5.0, -5.0, 105.0, 105.0);
  SetGolden(22, 'offset.inflate.bevel', 12050.0, 1, -5.0, -5.0, 105.0, 105.0);
  SetGolden(23, 'offset.inflate.square', 12082.8302, 1, -5.0, -5.0, 105.0, 105.0);
  SetGolden(24, 'offset.inflate.round', 12078.292, 1, -5.0, -5.0, 105.0, 105.0);
  SetGolden(25, 'offset.deflate.miter', 6400.0, 1, 10.0, 10.0, 90.0, 90.0);
  SetGolden(26, 'offset.deflate.deep', 2500.0, 1, 25.0, 25.0, 75.0, 75.0);
  SetGolden(27, 'offset.deflate.collapse', 0.0, 0, 0.0, 0.0, 0.0, 0.0);
  SetGolden(28, 'offset.stroke.butt', 1000.0, 1, 0.0, -5.0, 100.0, 5.0);
  SetGolden(29, 'offset.stroke.square', 1100.0, 1, -5.0, -5.0, 105.0, 5.0);
  SetGolden(30, 'offset.stroke.round', 1078.3022, 1, -4.99, -5.0, 104.99, 5.0);
  SetGolden(31, 'simplify.closed-collinear', 5000.0, 1, 0.0, 0.0, 100.0, 50.0);
  SetGolden(32, 'simplify.open-line', 0.0, 0, 0.0, 0.0, 0.0, 0.0);
end;

function GoldenResult(const AName: string): TGoldenResult;
var
  I: Int32;
begin
  EnsureGoldenInit();
  for I := 0 to High(GOLDEN) do
    if GOLDEN[I].Name = AName then
      Exit(GOLDEN[I]);

  raise EPathEngineError.CreateFmt('no golden result recorded for "%s"', [AName]);
end;

end.
