unit Floria.Font.Outline;

// Floria.Font.Outline
// ===================
// Pure Object Pascal glyph outline containers shared by the sfnt/CFF font
// parsers, the glyph rasterizer, and the public glyph outline API.


interface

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

  // Decomposed glyph outline in pixel coordinates (Y grows downward).
  TFloriaGlyphOutline = class
  private
    FVertices: array of TFloriaGlyphOutlineVertex;
    FCount   : Int32;
    procedure Append(const ACmd: TFloriaGlyphOutlineCmd; const AX, AY: Float64);
  public
    constructor Create();
    procedure Clear();
    procedure MoveTo(const AX, AY: Float64);
    procedure LineTo(const AX, AY: Float64);
    procedure Curve3(const ACx, ACy, AX, AY: Float64);
    procedure Curve4(const AC1x, AC1y, AC2x, AC2y, AX, AY: Float64);
    function VertexAt(const AIndex: Int32): TFloriaGlyphOutlineVertex; inline;
    property Count: Int32 read FCount;
  end;

  TFloriaFontPathCmd = (
    fpcMoveTo,
    fpcLineTo,
    fpcCurve3,
    fpcCurve4,
    fpcClose
  );

  TFloriaFontPathVertex = record
    X   : Float64;
    Y   : Float64;
    Cmd : TFloriaFontPathCmd;
  end;

  // Font-unit path container. Quadratic and cubic commands store their
  // control points on the same command kind as the endpoint, matching the
  // conventions used by Floria.Raster.Path.
  TFloriaFontPath = class
  private
    FVertices : array of TFloriaFontPathVertex;
    FCount    : Int32;
    procedure AppendVertex(const AX, AY: Float64; const ACmd: TFloriaFontPathCmd);
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Clear();
    procedure MoveTo(const AX, AY: Float64);
    procedure LineTo(const AX, AY: Float64);
    procedure Curve3(const ACX, ACY, AX, AY: Float64);
    procedure Curve4(const AC1X, AC1Y, AC2X, AC2Y, AX, AY: Float64);
    procedure ClosePolygon();
    procedure AppendPath(const ASource: TFloriaFontPath);
    procedure Transform(const AA, AB, AC, AD, AE, AF: Float64);

    property Count: Int32 read FCount;
    function VertexAt(const AIndex: Int32): TFloriaFontPathVertex; inline;
  end;

implementation

constructor TFloriaGlyphOutline.Create();
begin
  inherited Create();
  SetLength(FVertices, 0);
  FCount := 0;
end;

procedure TFloriaGlyphOutline.Clear();
begin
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

procedure TFloriaGlyphOutline.Curve3(const ACx, ACy, AX, AY: Float64);
begin
  Append(fgocCurve3, ACx, ACy);
  Append(fgocCurve3, AX, AY);
end;

procedure TFloriaGlyphOutline.Curve4(const AC1x, AC1y, AC2x, AC2y, AX, AY: Float64);
begin
  Append(fgocCurve4, AC1x, AC1y);
  Append(fgocCurve4, AC2x, AC2y);
  Append(fgocCurve4, AX, AY);
end;

function TFloriaGlyphOutline.VertexAt(const AIndex: Int32): TFloriaGlyphOutlineVertex;
begin
  Result := FVertices[AIndex];
end;

constructor TFloriaFontPath.Create();
begin
  inherited Create();
  SetLength(FVertices, 64);
  FCount := 0;
end;

destructor TFloriaFontPath.Destroy();
begin
  SetLength(FVertices, 0);
  inherited Destroy();
end;

procedure TFloriaFontPath.Clear();
begin
  FCount := 0;
end;

procedure TFloriaFontPath.AppendVertex(const AX, AY: Float64; const ACmd: TFloriaFontPathCmd);
var
  NewCap: Int32;
begin
  if FCount >= Length(FVertices) then
  begin
    NewCap := Length(FVertices) * 2;
    if NewCap < 64 then NewCap := 64;
    SetLength(FVertices, NewCap);
  end;
  FVertices[FCount].X := AX;
  FVertices[FCount].Y := AY;
  FVertices[FCount].Cmd := ACmd;
  Inc(FCount);
end;

procedure TFloriaFontPath.MoveTo(const AX, AY: Float64);
begin
  AppendVertex(AX, AY, fpcMoveTo);
end;

procedure TFloriaFontPath.LineTo(const AX, AY: Float64);
begin
  AppendVertex(AX, AY, fpcLineTo);
end;

procedure TFloriaFontPath.Curve3(const ACX, ACY, AX, AY: Float64);
begin
  AppendVertex(ACX, ACY, fpcCurve3);
  AppendVertex(AX, AY, fpcCurve3);
end;

procedure TFloriaFontPath.Curve4(const AC1X, AC1Y, AC2X, AC2Y, AX, AY: Float64);
begin
  AppendVertex(AC1X, AC1Y, fpcCurve4);
  AppendVertex(AC2X, AC2Y, fpcCurve4);
  AppendVertex(AX, AY, fpcCurve4);
end;

procedure TFloriaFontPath.ClosePolygon();
begin
  if (FCount > 0) and (FVertices[FCount - 1].Cmd <> fpcClose) then
    AppendVertex(0.0, 0.0, fpcClose);
end;

procedure TFloriaFontPath.AppendPath(const ASource: TFloriaFontPath);
var
  I: Int32;
begin
  if not Assigned(ASource) then Exit;
  for I := 0 to ASource.Count - 1 do
    AppendVertex(ASource.VertexAt(I).X, ASource.VertexAt(I).Y, ASource.VertexAt(I).Cmd);
end;

procedure TFloriaFontPath.Transform(const AA, AB, AC, AD, AE, AF: Float64);
var
  I: Int32;
  X, Y, NX, NY: Float64;
begin
  for I := 0 to FCount - 1 do
  begin
    if FVertices[I].Cmd = fpcClose then Continue;
    X := FVertices[I].X;
    Y := FVertices[I].Y;
    NX := AA * X + AC * Y + AE;
    NY := AB * X + AD * Y + AF;
    FVertices[I].X := NX;
    FVertices[I].Y := NY;
  end;
end;

function TFloriaFontPath.VertexAt(const AIndex: Int32): TFloriaFontPathVertex;
begin
  Result := FVertices[AIndex];
end;

end.
