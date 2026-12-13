unit Floria.Canvas;

// Floria.Canvas
// =============
// Unified abstract 2D drawing canvas interface for Floria.
// All UI widgets and themes render strictly against TFloriaCanvas, making them
// completely decoupled from the underlying rasterization engine (CPU AggPas vs GPU OpenGL).


interface

uses
  SysUtils, Math,
  Floria.Geometry,
  Floria.Path.Ops,
  Floria.Image.Core,
  Floria.Font,
  Floria.Blend;

type
  TFtClipRect = record
    X1, Y1, X2, Y2: Int32;
  end;

  TFloriaCanvas = class
  protected
    FWidth       : Int32;
    FHeight      : Int32;
    FCurrentAlpha: Float64;
    FBlendMode   : TFloriaBlendMode;

    function GetWidth(): Int32; virtual;
    function GetHeight(): Int32; virtual;
    function GetCurrentAlpha(): Float64; virtual;
    function GetBlendMode(): TFloriaBlendMode; virtual;
    procedure SetBlendMode(AMode: TFloriaBlendMode); virtual;
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Resize(AWidth, AHeight: Int32); virtual; abstract;

    procedure Clear(R, G, B: Float64); virtual; abstract;
    procedure DrawRect(X, Y, W, H: Int32; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawRoundedRect(X, Y, W, H: Float64; Radius: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawRoundedRectOutline(X, Y, W, H: Float64; Radius: Float64; BorderWidth: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawShadow(X, Y, W, H: Float64; Radius: Float64; OffsetX, OffsetY: Float64; BlurRadius: Float64; ShadowR, ShadowG, ShadowB, ShadowOpacity: Float64); virtual; abstract;
    procedure BlurRoundedRect(X, Y, W, H: Float64; Radius: Float64; BlurRadius: Float64); virtual;
    procedure BlurRect(X, Y, W, H: Float64; BlurRadius: Float64); virtual;

    procedure PushClipRect(X, Y, W, H: Int32); virtual; abstract;
    procedure PopClipRect(); virtual; abstract;
    procedure PushClipRoundedRect(X, Y, W, H: Float64; Radius: Float64);
    procedure PushClipRoundedRectRadii(X, Y, W, H: Float64; TopRadius, BottomRadius: Float64); virtual; abstract;
    procedure PopClipRoundedRect(); virtual; abstract;
    procedure SetClipRect(X, Y, W, H: Int32); virtual; abstract;
    procedure ResetClipRect(); virtual; abstract;
    procedure ResetAllClipping(); virtual; abstract;
    function GetClipRect(out X, Y, W, H: Int32): Boolean; virtual; abstract;
    function IntersectsClip(X, Y, W, H: Int32): Boolean; virtual; abstract;

    procedure PushAlpha(AAlpha: Float64); virtual; abstract;
    procedure PopAlpha(); virtual; abstract;
    procedure ResetAlpha(); virtual; abstract;

    procedure DrawText(X, Y: Float64; const AText: string; AFont: TFloriaFont; R, G, B: Float64); virtual; abstract;
    procedure DrawTextCentered(X, Y, W, H: Int32; const AText: string; AFont: TFloriaFont; R, G, B: Float64); virtual; abstract;
    procedure DrawTextLeft(X, Y, W, H: Float64; const AText: string; AFont: TFloriaFont; R, G, B: Float64); virtual; abstract;
    procedure DrawTextRotated(X, Y: Float64; const AText: string; AFont: TFloriaFont; AngleDeg: Float64; R, G, B: Float64); virtual;
    procedure DrawTextRotatedSized(X, Y: Float64; const AText: string; ASize: Float64; AngleDeg: Float64; R, G, B: Float64); virtual;

    procedure DrawCheckMark(CX, CY: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawSubMenuArrow(CX, CY: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawCircle(CX, CY, Radius: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawCircleOutline(CX, CY, Radius, BorderWidth: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;
    procedure DrawLine(X1, Y1, X2, Y2, LineWidth: Float64; R, G, B: Float64; A: Float64 = 1.0); virtual; abstract;

    // Image & Bitmap Drawing
    procedure DrawImage(X, Y: Float64; AImage: TFloriaImage; AOpacity: Float64 = 1.0); virtual; abstract;
    procedure DrawImageScaled(X, Y, W, H: Float64; AImage: TFloriaImage; AOpacity: Float64 = 1.0); virtual; abstract;
    procedure DrawImagePart(X, Y, W, H: Float64; AImage: TFloriaImage; SrcX, SrcY, SrcW, SrcH: Int32; AOpacity: Float64 = 1.0); virtual; abstract;

    // Vector Path Drawing
    procedure DrawPath(APath: TFloriaPath; const AStyle: TFloriaPathStyle); virtual;

    // Font size convenience methods
    procedure DrawTextSized(X, Y: Float64; const AText: string; ASize: Float64; R, G, B: Float64); virtual;
    procedure DrawTextCenteredSized(X, Y, W, H: Int32; const AText: string; ASize: Float64; R, G, B: Float64); virtual;

    property Width       : Int32 read GetWidth;
    property Height      : Int32 read GetHeight;
    property CurrentAlpha: Float64 read GetCurrentAlpha;
    property BlendMode   : TFloriaBlendMode read GetBlendMode write SetBlendMode;
  end;

  // Backward-compatibility alias
  TFtCanvas = TFloriaCanvas;

implementation

constructor TFloriaCanvas.Create();
begin
  inherited Create();
  FWidth := 0;
  FHeight := 0;
  FCurrentAlpha := 1.0;
  FBlendMode := fbmSrcOver;
end;

destructor TFloriaCanvas.Destroy();
begin
  inherited Destroy();
end;

function TFloriaCanvas.GetWidth(): Int32;
begin
  Result := FWidth;
end;

function TFloriaCanvas.GetHeight(): Int32;
begin
  Result := FHeight;
end;

function TFloriaCanvas.GetCurrentAlpha(): Float64;
begin
  Result := FCurrentAlpha;
end;

function TFloriaCanvas.GetBlendMode(): TFloriaBlendMode;
begin
  Result := FBlendMode;
end;

procedure TFloriaCanvas.SetBlendMode(AMode: TFloriaBlendMode);
begin
  FBlendMode := AMode;
end;

procedure TFloriaCanvas.BlurRoundedRect(X, Y, W, H: Float64; Radius: Float64; BlurRadius: Float64);
begin
  // Base stub
end;

procedure TFloriaCanvas.BlurRect(X, Y, W, H: Float64; BlurRadius: Float64);
begin
  // Base stub
end;

procedure TFloriaCanvas.DrawPath(APath: TFloriaPath; const AStyle: TFloriaPathStyle);
begin
  // Base stub
end;

procedure TFloriaCanvas.PushClipRoundedRect(X, Y, W, H: Float64; Radius: Float64);
begin
  PushClipRoundedRectRadii(X, Y, W, H, Radius, Radius);
end;

procedure TFloriaCanvas.DrawTextSized(X, Y: Float64; const AText: string; ASize: Float64; R, G, B: Float64);
var
  f: TFloriaFont;
begin
  f := FloriaFontManager().GetFont('Sans-' + FloatToStr(ASize));
  DrawText(X, Y, AText, f, R, G, B);
end;

procedure TFloriaCanvas.DrawTextCenteredSized(X, Y, W, H: Int32; const AText: string; ASize: Float64; R, G, B: Float64);
var
  f: TFloriaFont;
begin
  f := FloriaFontManager().GetFont('Sans-' + FloatToStr(ASize));
  DrawTextCentered(X, Y, W, H, AText, f, R, G, B);
end;

procedure TFloriaCanvas.DrawTextRotated(X, Y: Float64; const AText: string; AFont: TFloriaFont; AngleDeg: Float64; R, G, B: Float64);
begin
  DrawText(X, Y, AText, AFont, R, G, B);
end;

procedure TFloriaCanvas.DrawTextRotatedSized(X, Y: Float64; const AText: string; ASize: Float64; AngleDeg: Float64; R, G, B: Float64);
var
  f: TFloriaFont;
begin
  f := FloriaFontManager().GetFont('Sans-' + FloatToStr(ASize));
  DrawTextRotated(X, Y, AText, f, AngleDeg, R, G, B);
end;

end.
