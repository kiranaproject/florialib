unit Floria.X11.WM.Compositor;

// Floria.X11.WM.Compositor
// ========================
// Pure Pascal X11 Composite + DAMAGE compositing subsystem for Floria.X11.WM:
// offscreen redirection, surface/damage tracking, soft drop shadows, backdrop
// blur, rounded clip compositing, and partial screen presentation.

interface

uses
  Classes, SysUtils, Contnrs, Math,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.Composite,
  Floria.X11.Damage,
  Floria.X11.WM,
  Floria.Image.Core,
  Floria.Image.Blur,
  Floria.Canvas.CPU;

type
  PUInt32 = ^UInt32;

  TX11WindowShadowConfig = record
    Enabled : Boolean;
    Radius  : Int32;
    OffsetY : Int32;
    Opacity : Float32;
    static function Create(const AEnabled: Boolean = True; const ARadius: Int32 = 12;
                           const AOffsetY: Int32 = 1; const AOpacity: Float32 = 0.22): TX11WindowShadowConfig;
  end;

  TX11CompositedWindow = class
  private
    FCompositor     : TObject; // TX11Compositor
    FWindow         : UInt32;
    FClientWindow   : UInt32;

    // Surface 1: primary (frame)
    FPixmap         : UInt32;
    FDamage         : UInt32;
    FImage          : TFloriaImage;
    FIsDirty        : Boolean;

    // Surface 2: client
    FClientPixmap   : UInt32;
    FClientDamage   : UInt32;
    FClientImage    : TFloriaImage;
    FClientDirty    : Boolean;
    FClientOffset   : TX11WMPoint;
    FClientHasAlpha : Boolean;

    FGeometry           : TX11WMRect;
    FOpacity            : Float32;
    FShadowConfig       : TX11WindowShadowConfig;
    FHasBackdropBlur    : Boolean;
    FBlurRadius         : Int32;
    FCornerRadius       : Int32;
    FBottomCornerRadius : Int32;
    FIsVisible          : Boolean;
    FHasAlphaChannel    : Boolean;

    FShadowImage      : TFloriaImage;
    FShadowMargin     : Int32;
    FShadowKeyW       : Int32;
    FShadowKeyH       : Int32;
    FShadowKeyRad     : Int32;
    FShadowKeyOffY    : Int32;
    FShadowKeyBlur    : Int32;
    FShadowKeyOpa     : Float32;
    FShadowBuildCount : Int32;

    procedure InvalidateShadowCache();
    function GetHasClient(): Boolean;
    function FetchSurface(const APixmap: UInt32;
                          const AWidth, AHeight: Int32;
                          const AHasAlpha: Boolean;
                          var AImage: TFloriaImage): Boolean;
  public
    constructor Create(const ACompositor: TObject; const AWindow: UInt32;
                       const AGeometry: TX11WMRect; const AClientWindow: UInt32 = 0);
    destructor Destroy(); override;

    function EnsureShadowCache(): Boolean;
    procedure UpdateGeometry(const AX, AY, AWidth, AHeight: Int32);
    procedure UpdateSurfaces();
    function FetchImages(): Boolean;
    procedure MarkDamaged();
    procedure MarkFrameDamaged();
    procedure MarkClientDamaged();
    procedure SubtractDamage();
    procedure ClearDamage();
    function PaintedRect(): TX11WMRect;

    property ShadowImage          : TFloriaImage          read FShadowImage;
    property ShadowMargin         : Int32                 read FShadowMargin;
    property ShadowBuildCount     : Int32                 read FShadowBuildCount;
    property Window               : UInt32                read FWindow;
    property ClientWindow         : UInt32                read FClientWindow write FClientWindow;
    property HasClient            : Boolean               read GetHasClient;
    property Pixmap               : UInt32                read FPixmap;
    property ClientPixmap         : UInt32                read FClientPixmap;
    property Damage               : UInt32                read FDamage;
    property ClientDamage         : UInt32                read FClientDamage;
    property Geometry             : TX11WMRect            read FGeometry write FGeometry;
    property Opacity              : Float32               read FOpacity write FOpacity;
    property ShadowConfig         : TX11WindowShadowConfig read FShadowConfig write FShadowConfig;
    property HasBackdropBlur      : Boolean               read FHasBackdropBlur write FHasBackdropBlur;
    property BlurRadius           : Int32                 read FBlurRadius write FBlurRadius;
    property CornerRadius         : Int32                 read FCornerRadius write FCornerRadius;
    property BottomCornerRadius   : Int32                 read FBottomCornerRadius write FBottomCornerRadius;
    property IsDirty              : Boolean               read FIsDirty write FIsDirty;
    property ClientIsDirty        : Boolean               read FClientDirty write FClientDirty;
    property IsVisible            : Boolean               read FIsVisible write FIsVisible;
    property FrameImage           : TFloriaImage          read FImage write FImage;
    property ClientImage          : TFloriaImage          read FClientImage write FClientImage;
    property ClientOffset         : TX11WMPoint           read FClientOffset;
    property HasAlphaChannel      : Boolean               read FHasAlphaChannel write FHasAlphaChannel;
    property ClientHasAlphaChannel: Boolean               read FClientHasAlpha write FClientHasAlpha;
  end;

  TX11CompositorPaintEvent = procedure(ASender: TObject; ACanvas: TFloriaCanvasCPU; const ASceneRect: TX11WMRect) of object;
  TX11WindowOverlayPaintEvent = procedure(ASender: TObject; AWindow: TX11CompositedWindow; ACanvas: TFloriaCanvasCPU; const ARect: TX11WMRect) of object;
  TX11CompositorLogEvent = procedure(const AMessage: string) of object;

  TX11SceneEntry = record
    Window             : UInt32;
    ClientWindow       : UInt32;
    ClientOffset       : TX11WMPoint;
    Geometry           : TX11WMRect;
    Visible            : Boolean;
    Opacity            : Float32;
    CornerRadius       : Int32;
    BottomCornerRadius : Int32;
    ShadowEnabled      : Boolean;
    ShadowRadius       : Int32;
    ShadowOffsetY      : Int32;
    ShadowOpacity      : Float32;
    BlurEnabled        : Boolean;
    BlurRadius         : Int32;
  end;
  TX11SceneEntryArray = array of TX11SceneEntry;

  TX11Compositor = class
  private
    FConn                  : TX11Connection;
    FRootWindow            : UInt32;
    FOverlayWindow         : UInt32;
    FGC                    : UInt32;
    FIsActive              : Boolean;
    FCompositeInfo         : TX11CompositeInfo;
    FDamageInfo            : TX11DamageInfo;
    FHasComposite          : Boolean;
    FHasDamage             : Boolean;
    FCompositeMajor        : UInt32;
    FCompositeMinor        : UInt32;
    FDamageMajor           : UInt32;
    FDamageMinor           : UInt32;
    FDamageEventBase       : Byte;
    FDamageErrorBase       : Byte;
    FScreenWidth           : Int32;
    FScreenHeight          : Int32;
    FWindows               : TObjectList;
    FSceneImage            : TFloriaImage;
    FSceneCanvas           : TFloriaCanvasCPU;
    FWallpaper             : TFloriaImage;
    FBgR                   : Byte;
    FBgG                   : Byte;
    FBgB                   : Byte;
    FBgA                   : Byte;
    FOnBeforeRender        : TX11CompositorPaintEvent;
    FOnAfterRender         : TX11CompositorPaintEvent;
    FOnWindowOverlayRender : TX11WindowOverlayPaintEvent;
    FDebugLog              : TX11CompositorLogEvent;

    FDirtyRect             : TX11WMRect;
    FDirtyValid            : Boolean;
    FSceneSnapshot         : TX11SceneEntryArray;
    FSnapshotValid         : Boolean;
    FStructuralChange      : Boolean;

    FLastPresentRect       : TX11WMRect;
    FLastPresentBytes      : UInt32;
    FPresentCount          : Int32;
    FFullPresentCount      : Int32;
    FPartialPresentCount   : Int32;
    FDamageSubtractCount   : Int32;

    FOverlayRect           : TX11WMRect;
    FPrevOverlayRect       : TX11WMRect;
    FLastComposeRect       : TX11WMRect;

    function QueryExtensions(): Boolean;
    procedure EnsureGC();
    function WindowHasAlpha(const AWindow: UInt32): Boolean;
    procedure RedirectClient(const AWindow: UInt32; const AEnable: Boolean);
    procedure AddDirty(const ARect: TX11WMRect);
    procedure ClearDirty();
    function BuildSnapshot(): TX11SceneEntryArray;
    function SnapshotChanged(const ANew: TX11SceneEntryArray): Boolean;
    procedure UploadRect(const ARect: TX11WMRect; const ATarget: UInt32);
    function ComputePresentRect(): TX11WMRect;
  public
    constructor Create(AConn: TX11Connection; const ARoot: UInt32;
                       const AWidth: Int32 = 1920; const AHeight: Int32 = 1080);
    destructor Destroy(); override;

    function EnableCompositing(): Boolean;
    procedure DisableCompositing();

    function RegisterWindow(const AWindow: UInt32; const AGeometry: TX11WMRect;
                            const AClientWindow: UInt32 = 0): TX11CompositedWindow;
    procedure UnregisterWindow(const AWindow: UInt32);
    function FindWindow(const AWindow: UInt32): TX11CompositedWindow;

    function HandleDamageNotify(const AEvent: TX11DamageNotifyEvent): Boolean;
    function IsDamageNotify(const ARaw: TBytes): Boolean;
    function HandleRawEvent(const ARaw: TBytes): Boolean;
    procedure CompositeScene();
    procedure PresentToScreen(const ATargetDrawable: UInt32 = 0);
    procedure Resize(const AWidth, AHeight: Int32);

    procedure SetWallpaper(const AImage: TFloriaImage);
    procedure SetBackgroundColor(const R, G, B: Byte; const A: Byte = 255);
    procedure SetWindowOpacity(const AWindow: UInt32; const AOpacity: Float32);
    procedure SetWindowBackdropBlur(const AWindow: UInt32; const AEnabled: Boolean; const ARadius: Int32 = 15);
    procedure SetWindowShadow(const AWindow: UInt32; const AEnabled: Boolean;
                              const ARadius: Int32 = 12; const AOffsetY: Int32 = 4; const AOpacity: Float32 = 0.35);
    procedure SetWindowCornerRadius(const AWindow: UInt32; const ARadius: Int32); overload;
    procedure SetWindowCornerRadius(const AWindow: UInt32; const ATopRadius, ABottomRadius: Int32); overload;

    procedure Invalidate();
    procedure ResetPresentStats();
    procedure SetOverlayRect(const ARect: TX11WMRect);

    property Connection     : TX11Connection              read FConn;
    property CompositeInfo  : TX11CompositeInfo           read FCompositeInfo;
    property DamageInfo     : TX11DamageInfo              read FDamageInfo;
    property RootWindow     : UInt32                      read FRootWindow;
    property OverlayWindow  : UInt32                      read FOverlayWindow;
    property IsActive       : Boolean                     read FIsActive;
    property HasComposite   : Boolean                     read FHasComposite;
    property HasDamage      : Boolean                     read FHasDamage;
    property DamageEventBase: Byte                        read FDamageEventBase;
    property ScreenWidth    : Int32                       read FScreenWidth write FScreenWidth;
    property ScreenHeight   : Int32                       read FScreenHeight write FScreenHeight;
    property Windows        : TObjectList                 read FWindows;
    property SceneImage     : TFloriaImage                read FSceneImage;
    property SceneCanvas    : TFloriaCanvasCPU            read FSceneCanvas;
    property Wallpaper      : TFloriaImage                read FWallpaper;

    property OnBeforeRender        : TX11CompositorPaintEvent     read FOnBeforeRender write FOnBeforeRender;
    property OnAfterRender         : TX11CompositorPaintEvent     read FOnAfterRender write FOnAfterRender;
    property OnWindowOverlayRender : TX11WindowOverlayPaintEvent  read FOnWindowOverlayRender write FOnWindowOverlayRender;
    property OnDebugLog            : TX11CompositorLogEvent       read FDebugLog write FDebugLog;
    property OverlayRect           : TX11WMRect                   read FOverlayRect;
    property LastComposeRect       : TX11WMRect                   read FLastComposeRect;

    property DirtyRect          : TX11WMRect read FDirtyRect;
    property DirtyValid         : Boolean    read FDirtyValid;
    property LastPresentRect    : TX11WMRect read FLastPresentRect;
    property LastPresentBytes   : UInt32     read FLastPresentBytes;
    property PresentCount       : Int32      read FPresentCount;
    property FullPresentCount   : Int32      read FFullPresentCount;
    property PartialPresentCount: Int32      read FPartialPresentCount;
    property DamageSubtractCount: Int32      read FDamageSubtractCount;
  end;

implementation

function RectUnion(const ARectA, ARectB: TX11WMRect): TX11WMRect;
var
  l, t, r, bot: Int32;
begin
  if (ARectA.Width <= 0) or (ARectA.Height <= 0) then Exit(ARectB);
  if (ARectB.Width <= 0) or (ARectB.Height <= 0) then Exit(ARectA);

  l := Min(ARectA.X, ARectB.X);
  t := Min(ARectA.Y, ARectB.Y);
  r := Max(ARectA.Right(), ARectB.Right());
  bot := Max(ARectA.Bottom(), ARectB.Bottom());
  Result := TX11WMRect.Create(l, t, r - l, bot - t);
end;

function RectClampToScreen(const ARect: TX11WMRect; const AScreenW, AScreenH: Int32): TX11WMRect;
var
  l, t, r, bot: Int32;
begin
  l := ARect.X;
  t := ARect.Y;
  r := ARect.Right();
  bot := ARect.Bottom();

  if l < 0 then l := 0;
  if t < 0 then t := 0;
  if r > AScreenW then r := AScreenW;
  if bot > AScreenH then bot := AScreenH;

  if (r <= l) or (bot <= t) then
    Exit(TX11WMRect.Create(0, 0, 0, 0));
  Result := TX11WMRect.Create(l, t, r - l, bot - t);
end;

function ClampVal(const v, minv, maxv: Float64): Float64; inline;
begin
  if v < minv then Exit(minv);
  if v > maxv then Exit(maxv);
  Result := v;
end;

static function TX11WindowShadowConfig.Create(const AEnabled: Boolean; const ARadius: Int32;
                                              const AOffsetY: Int32; const AOpacity: Float32): TX11WindowShadowConfig;
begin
  Result.Enabled := AEnabled;
  Result.Radius := ARadius;
  Result.OffsetY := AOffsetY;
  Result.Opacity := AOpacity;
end;

constructor TX11CompositedWindow.Create(const ACompositor: TObject; const AWindow: UInt32;
                                        const AGeometry: TX11WMRect; const AClientWindow: UInt32);
var
  Comp: TX11Compositor;
begin
  inherited Create();
  FCompositor := ACompositor;
  FWindow := AWindow;
  FClientWindow := AClientWindow;
  FGeometry := AGeometry;
  FOpacity := 1.0;
  FShadowConfig := TX11WindowShadowConfig.Create(True, 12, 1, 0.22);
  FHasBackdropBlur := False;
  FBlurRadius := 15;
  FCornerRadius := 10;
  FBottomCornerRadius := 10;
  FIsDirty := True;
  FClientDirty := True;
  FIsVisible := True;
  FHasAlphaChannel := False;
  FPixmap := 0;
  FDamage := 0;
  FImage := nil;

  FClientPixmap := 0;
  FClientDamage := 0;
  FClientImage := nil;
  FClientOffset := TX11WMPoint.Create(0, 0);
  FClientHasAlpha := False;

  FShadowImage := nil;
  FShadowMargin := 0;
  FShadowKeyW := -1;
  FShadowKeyH := -1;
  FShadowKeyRad := -1;
  FShadowKeyOffY := 0;
  FShadowKeyBlur := -1;
  FShadowKeyOpa := -1.0;
  FShadowBuildCount := 0;

  Comp := TX11Compositor(FCompositor);
  if (Comp <> nil) and (Comp.Connection <> nil) and Comp.Connection.Connected and (FWindow <> 0) then
  begin
    FHasAlphaChannel := Comp.WindowHasAlpha(FWindow);

    if Comp.DamageInfo.Available then
      FDamage := X11DamageCreate(Comp.Connection, Comp.DamageInfo, FWindow, X11_DAMAGE_REPORT_NON_EMPTY);

    if (FClientWindow <> 0) and (FClientWindow <> FWindow) then
    begin
      FClientHasAlpha := Comp.WindowHasAlpha(FClientWindow);
      Comp.RedirectClient(FClientWindow, True);
      if Comp.DamageInfo.Available then
        FClientDamage := X11DamageCreate(Comp.Connection, Comp.DamageInfo, FClientWindow, X11_DAMAGE_REPORT_NON_EMPTY);
    end;

    UpdateSurfaces();
  end;
end;

destructor TX11CompositedWindow.Destroy();
var
  Comp: TX11Compositor;
begin
  Comp := TX11Compositor(FCompositor);
  if (Comp <> nil) and (Comp.Connection <> nil) and Comp.Connection.Connected then
  begin
    if (FClientDamage <> 0) and Comp.DamageInfo.Available then
    begin
      X11DamageDestroy(Comp.Connection, Comp.DamageInfo, FClientDamage);
      FClientDamage := 0;
    end;
    if (FDamage <> 0) and Comp.DamageInfo.Available then
    begin
      X11DamageDestroy(Comp.Connection, Comp.DamageInfo, FDamage);
      FDamage := 0;
    end;
    if FClientPixmap <> 0 then
    begin
      X11FreePixmap(Comp.Connection, FClientPixmap);
      FClientPixmap := 0;
    end;
    if FPixmap <> 0 then
    begin
      X11FreePixmap(Comp.Connection, FPixmap);
      FPixmap := 0;
    end;

    if (FClientWindow <> 0) and (FClientWindow <> FWindow) then
      Comp.RedirectClient(FClientWindow, False);
  end;

  FClientImage := nil;
  FImage := nil;
  InvalidateShadowCache();
  inherited Destroy();
end;

procedure TX11CompositedWindow.UpdateGeometry(const AX, AY, AWidth, AHeight: Int32);
var
  dimsChanged: Boolean;
begin
  dimsChanged := (FGeometry.Width <> AWidth) or (FGeometry.Height <> AHeight);
  FGeometry.X := AX;
  FGeometry.Y := AY;
  FGeometry.Width := AWidth;
  FGeometry.Height := AHeight;

  if dimsChanged then
  begin
    UpdateSurfaces();
    FIsDirty := True;
    FClientDirty := True;
  end;
end;

procedure TX11CompositedWindow.UpdateSurfaces();
var
  Geom: TX11Geometry;
  Comp: TX11Compositor;
begin
  Comp := TX11Compositor(FCompositor);
  if (Comp = nil) or (Comp.Connection = nil) or (not Comp.Connection.Connected) or (FWindow = 0) then Exit;

  if FPixmap <> 0 then
  begin
    X11FreePixmap(Comp.Connection, FPixmap);
    FPixmap := 0;
  end;

  if (FGeometry.Width > 0) and (FGeometry.Height > 0) and Comp.CompositeInfo.Available then
    FPixmap := X11CompositeNameWindowPixmap(Comp.Connection, Comp.CompositeInfo, FWindow);

  if FClientPixmap <> 0 then
  begin
    X11FreePixmap(Comp.Connection, FClientPixmap);
    FClientPixmap := 0;
  end;

  if (FClientWindow = 0) or (FClientWindow = FWindow) then Exit;

  if X11GetGeometrySync(Comp.Connection, FClientWindow, Geom) then
  begin
    FClientOffset := TX11WMPoint.Create(Geom.X, Geom.Y);
    if (Geom.Width > 0) and (Geom.Height > 0) and Comp.CompositeInfo.Available then
      FClientPixmap := X11CompositeNameWindowPixmap(Comp.Connection, Comp.CompositeInfo, FClientWindow);
  end;
end;

function TX11CompositedWindow.FetchSurface(const APixmap: UInt32;
                                           const AWidth, AHeight: Int32;
                                           const AHasAlpha: Boolean;
                                           var AImage: TFloriaImage): Boolean;
var
  Pixels: TBytes;
  X, Y, RowBytes: Int32;
  SrcRow, DstRow: PByte;
  Comp: TX11Compositor;
begin
  Result := False;
  Comp := TX11Compositor(FCompositor);
  if (Comp = nil) or (Comp.Connection = nil) or (not Comp.Connection.Connected) or (APixmap = 0) then Exit;
  if (AWidth <= 0) or (AHeight <= 0) then Exit;

  if not X11GetImageZPixmap(Comp.Connection, APixmap, 0, 0, UInt16(AWidth), UInt16(AHeight),
                            UInt32($FFFFFFFF), Pixels) then
    Exit;

  RowBytes := AWidth * 4;
  if Length(Pixels) < RowBytes * AHeight then Exit;

  if (AImage = nil) or (AImage.Width <> AWidth) or (AImage.Height <> AHeight) then
  begin
    AImage := nil;
    AImage := TFloriaImage.Create(AWidth, AHeight);
  end;
  AImage.IsPremultiplied := AHasAlpha;

  for Y := 0 to AHeight - 1 do
  begin
    SrcRow := @Pixels[Y * RowBytes];
    DstRow := PByte(AImage.Scanline[Y]);
    if AHasAlpha then
      Move(SrcRow^, DstRow^, RowBytes)
    else
      for X := 0 to AWidth - 1 do
        PUInt32(DstRow + (X * 4))^ := PUInt32(SrcRow + (X * 4))^ or UInt32($FF000000);
  end;

  Result := True;
end;

function TX11CompositedWindow.FetchImages(): Boolean;
var
  Geom: TX11Geometry;
  cw, ch: Int32;
  Comp: TX11Compositor;
begin
  Result := False;
  Comp := TX11Compositor(FCompositor);
  if (Comp = nil) or (Comp.Connection = nil) then Exit;

  if FIsDirty and (FPixmap <> 0) then
  begin
    if FetchSurface(FPixmap, FGeometry.Width, FGeometry.Height, FHasAlphaChannel, FImage) then
      Result := True;
    FIsDirty := False;
  end;

  if FClientDirty and (FClientPixmap <> 0) and (FClientWindow <> 0) then
  begin
    cw := 0;
    ch := 0;
    if X11GetGeometrySync(Comp.Connection, FClientWindow, Geom) then
    begin
      cw := Int32(Geom.Width);
      ch := Int32(Geom.Height);
      FClientOffset := TX11WMPoint.Create(Geom.X, Geom.Y);
    end;

    if (cw > 0) and (ch > 0) then
    begin
      if (FClientImage = nil) or (FClientImage.Width <> cw) or (FClientImage.Height <> ch) then
      begin
        X11FreePixmap(Comp.Connection, FClientPixmap);
        FClientPixmap := 0;
        if Comp.CompositeInfo.Available then
          FClientPixmap := X11CompositeNameWindowPixmap(Comp.Connection, Comp.CompositeInfo, FClientWindow);
      end;
      if (FClientPixmap <> 0) and FetchSurface(FClientPixmap, cw, ch, FClientHasAlpha, FClientImage) then
        Result := True;
    end;
    FClientDirty := False;
  end;
end;

procedure TX11CompositedWindow.MarkDamaged();
begin
  FIsDirty := True;
  FClientDirty := True;
  if FCompositor <> nil then
    TX11Compositor(FCompositor).AddDirty(FGeometry);
end;

procedure TX11CompositedWindow.MarkFrameDamaged();
begin
  FIsDirty := True;
  if FCompositor <> nil then
    TX11Compositor(FCompositor).AddDirty(FGeometry);
end;

procedure TX11CompositedWindow.MarkClientDamaged();
begin
  FClientDirty := True;
  if FCompositor <> nil then
    TX11Compositor(FCompositor).AddDirty(FGeometry);
end;

procedure TX11CompositedWindow.SubtractDamage();
var
  Comp: TX11Compositor;
begin
  Comp := TX11Compositor(FCompositor);
  if Comp <> nil then
    Inc(Comp.FDamageSubtractCount);
  if (Comp <> nil) and (Comp.Connection <> nil) and Comp.DamageInfo.Available then
  begin
    if FDamage <> 0 then
      X11DamageSubtract(Comp.Connection, Comp.DamageInfo, FDamage, 0, 0);
    if FClientDamage <> 0 then
      X11DamageSubtract(Comp.Connection, Comp.DamageInfo, FClientDamage, 0, 0);
  end;
end;

procedure TX11CompositedWindow.ClearDamage();
begin
  SubtractDamage();
  FIsDirty := False;
  FClientDirty := False;
end;

function TX11CompositedWindow.GetHasClient(): Boolean;
begin
  Result := (FClientWindow <> 0) and (FClientWindow <> FWindow);
end;

procedure TX11CompositedWindow.InvalidateShadowCache();
begin
  FShadowImage := nil;
  FShadowMargin := 0;
  FShadowKeyW := -1;
  FShadowKeyH := -1;
  FShadowKeyRad := -1;
  FShadowKeyOffY := 0;
  FShadowKeyBlur := -1;
  FShadowKeyOpa := -1.0;
end;

function TX11CompositedWindow.EnsureShadowCache(): Boolean;
var
  need: Boolean;
  w, h, rad, offY, blur, margin: Int32;
  opa: Float32;
  shadowCanvas: TFloriaCanvasCPU;
begin
  Result := False;
  if not FShadowConfig.Enabled then Exit;
  if (FGeometry.Width <= 0) or (FGeometry.Height <= 0) then Exit;

  w := FGeometry.Width;
  h := FGeometry.Height;
  rad := FCornerRadius;
  offY := FShadowConfig.OffsetY;
  blur := FShadowConfig.Radius;
  opa := FShadowConfig.Opacity;

  if blur <= 0 then Exit;
  if opa <= 0 then Exit;

  margin := (blur div 2) + 2 + Abs(offY);

  need := (FShadowImage = nil) or
          (FShadowKeyW <> w) or (FShadowKeyH <> h) or
          (FShadowKeyRad <> rad) or (FShadowKeyOffY <> offY) or
          (FShadowKeyBlur <> blur) or (FShadowKeyOpa <> opa) or
          (FShadowMargin <> margin);

  if need then
  begin
    InvalidateShadowCache();
    FShadowImage := TFloriaImage.Create(w + margin * 2, h + margin * 2);
    FShadowImage.Clear(0, 0, 0, 0);
    shadowCanvas := TFloriaCanvasCPU.Create(FShadowImage);
    try
      shadowCanvas.DrawShadow(margin, margin, w, h, rad, 0, offY, blur,
                              0.0, 0.0, 0.0, opa);
    finally
      shadowCanvas := nil;
    end;

    Inc(FShadowBuildCount);
    FShadowMargin := margin;
    FShadowKeyW := w;
    FShadowKeyH := h;
    FShadowKeyRad := rad;
    FShadowKeyOffY := offY;
    FShadowKeyBlur := blur;
    FShadowKeyOpa := opa;
  end;

  Result := FShadowImage <> nil;
end;

function TX11CompositedWindow.PaintedRect(): TX11WMRect;
var
  margin: Int32;
begin
  margin := 0;
  if FShadowConfig.Enabled and (FShadowConfig.Radius > 0) then
    margin := (FShadowConfig.Radius div 2) + 2 + Abs(FShadowConfig.OffsetY);

  Result := TX11WMRect.Create(FGeometry.X - margin,
                              FGeometry.Y - margin,
                              FGeometry.Width + margin * 2,
                              FGeometry.Height + margin * 2);
end;

constructor TX11Compositor.Create(AConn: TX11Connection; const ARoot: UInt32;
                                  const AWidth: Int32; const AHeight: Int32);
begin
  inherited Create();
  FConn := AConn;
  FRootWindow := ARoot;
  FOverlayWindow := 0;
  FGC := 0;
  FIsActive := False;
  FillByte(FCompositeInfo, SizeOf(FCompositeInfo), 0);
  FillByte(FDamageInfo, SizeOf(FDamageInfo), 0);
  FHasComposite := False;
  FHasDamage := False;
  FCompositeMajor := 0;
  FCompositeMinor := 0;
  FDamageMajor := 0;
  FDamageMinor := 0;
  FDamageEventBase := 0;
  FDamageErrorBase := 0;
  FScreenWidth := Max(1, AWidth);
  FScreenHeight := Max(1, AHeight);
  FWindows := TObjectList.Create(True);
  FWallpaper := nil;
  FBgR := 30;
  FBgG := 34;
  FBgB := 42;
  FBgA := 255;

  FSceneImage := TFloriaImage.Create(FScreenWidth, FScreenHeight);
  FSceneImage.Clear(FBgR, FBgG, FBgB, FBgA);
  FSceneCanvas := TFloriaCanvasCPU.Create(FSceneImage);

  FDirtyRect := TX11WMRect.Create(0, 0, 0, 0);
  FDirtyValid := False;
  SetLength(FSceneSnapshot, 0);
  FSnapshotValid := False;
  FStructuralChange := True;

  FLastPresentRect := TX11WMRect.Create(0, 0, 0, 0);
  FLastPresentBytes := 0;
  FPresentCount := 0;
  FFullPresentCount := 0;
  FPartialPresentCount := 0;
  FDamageSubtractCount := 0;

  FOverlayRect := TX11WMRect.Create(0, 0, 0, 0);
  FPrevOverlayRect := TX11WMRect.Create(0, 0, 0, 0);
  FLastComposeRect := TX11WMRect.Create(0, 0, 0, 0);

  QueryExtensions();
end;

destructor TX11Compositor.Destroy();
begin
  DisableCompositing();
  FWindows := nil;
  FSceneCanvas := nil;
  FSceneImage := nil;
  FWallpaper := nil;

  if (FConn <> nil) and FConn.Connected and (FGC <> 0) then
  begin
    X11FreeGC(FConn, FGC);
    FGC := 0;
  end;

  inherited Destroy();
end;

function TX11Compositor.QueryExtensions(): Boolean;
begin
  Result := False;
  if (FConn = nil) or (not FConn.Connected) then Exit;

  FCompositeInfo := X11QueryCompositeExtension(FConn, 0, 4);
  FHasComposite := FCompositeInfo.Available;
  FCompositeMajor := FCompositeInfo.MajorVersion;
  FCompositeMinor := FCompositeInfo.MinorVersion;

  FDamageInfo := X11QueryDamageExtension(FConn, 1, 1);
  if FDamageInfo.Available and (FDamageInfo.FirstEvent <> 0) then
  begin
    FDamageMajor := FDamageInfo.MajorVersion;
    FDamageMinor := FDamageInfo.MinorVersion;
    FDamageEventBase := FDamageInfo.FirstEvent;
    FDamageErrorBase := FDamageInfo.FirstError;
    FHasDamage := True;
  end;

  Result := FHasComposite and FHasDamage;
end;

function TX11Compositor.WindowHasAlpha(const AWindow: UInt32): Boolean;
var
  Geom: TX11Geometry;
begin
  Result := False;
  if (FConn = nil) or (not FConn.Connected) or (AWindow = 0) then Exit;
  if X11GetGeometrySync(FConn, AWindow, Geom) then
    Result := Geom.Depth = 32;
end;

procedure TX11Compositor.RedirectClient(const AWindow: UInt32; const AEnable: Boolean);
var
  Ok: Boolean;
  Err: TX11RawError;
begin
  if (FConn = nil) or (not FConn.Connected) or (AWindow = 0) then Exit;
  if not FHasComposite then Exit;

  if AEnable then
    Ok := X11CompositeRedirectWindowChecked(FConn, FCompositeInfo, AWindow, X11_COMPOSITE_REDIRECT_MANUAL, Err)
  else
    Ok := X11CompositeUnredirectWindowChecked(FConn, FCompositeInfo, AWindow, X11_COMPOSITE_REDIRECT_MANUAL, Err);

  if (not Ok) and (Err.ErrorCode <> 0) then
  begin
    if FDebugLog <> nil then
      FDebugLog(Format('RedirectClient(0x%.x, %s) failed: error %d',
        [AWindow, BoolToStr(AEnable, 'on', 'off'), Err.ErrorCode]));
  end;

  FConn.Flush();
end;

procedure TX11Compositor.EnsureGC();
begin
  if (FConn = nil) or (not FConn.Connected) or (FGC <> 0) or (FRootWindow = 0) then Exit;
  FGC := X11CreateGC(FConn, FRootWindow, 0);
end;

procedure TX11Compositor.ResetPresentStats();
begin
  FPresentCount := 0;
  FFullPresentCount := 0;
  FPartialPresentCount := 0;
  FDamageSubtractCount := 0;
  FLastPresentBytes := 0;
  FLastPresentRect := TX11WMRect.Create(0, 0, 0, 0);
end;

procedure TX11Compositor.SetOverlayRect(const ARect: TX11WMRect);
begin
  FOverlayRect := ARect;
end;

procedure TX11Compositor.Invalidate();
begin
  FDirtyValid := False;
  FSnapshotValid := False;
end;

procedure TX11Compositor.AddDirty(const ARect: TX11WMRect);
var
  l, t, r, b: Int32;
begin
  if (ARect.Width <= 0) or (ARect.Height <= 0) then Exit;

  l := ARect.X;
  t := ARect.Y;
  r := ARect.Right();
  b := ARect.Bottom();

  if l < 0 then l := 0;
  if t < 0 then t := 0;
  if r > FScreenWidth then r := FScreenWidth;
  if b > FScreenHeight then b := FScreenHeight;
  if (r <= l) or (b <= t) then Exit;

  if not FDirtyValid then
  begin
    FDirtyRect := TX11WMRect.Create(l, t, r - l, b - t);
    FDirtyValid := True;
    Exit;
  end;

  if l < FDirtyRect.X then FDirtyRect.X := l;
  if t < FDirtyRect.Y then FDirtyRect.Y := t;
  if r > FDirtyRect.Right() then
    FDirtyRect.Width := r - FDirtyRect.X;
  if b > FDirtyRect.Bottom() then
    FDirtyRect.Height := b - FDirtyRect.Y;
end;

procedure TX11Compositor.ClearDirty();
begin
  FDirtyValid := False;
  FDirtyRect := TX11WMRect.Create(0, 0, 0, 0);
end;

function TX11Compositor.BuildSnapshot(): TX11SceneEntryArray;
var
  i: Int32;
  w: TX11CompositedWindow;
begin
  SetLength(Result, FWindows.Count);
  for i := 0 to FWindows.Count - 1 do
  begin
    w := TX11CompositedWindow(FWindows[i]);
    Result[i].Window := w.Window;
    Result[i].ClientWindow := w.ClientWindow;
    Result[i].ClientOffset := w.ClientOffset;
    Result[i].Geometry := w.Geometry;
    Result[i].Visible := w.IsVisible;
    Result[i].Opacity := w.Opacity;
    Result[i].CornerRadius := w.CornerRadius;
    Result[i].BottomCornerRadius := w.BottomCornerRadius;
    Result[i].ShadowEnabled := w.ShadowConfig.Enabled;
    Result[i].ShadowRadius := w.ShadowConfig.Radius;
    Result[i].ShadowOffsetY := w.ShadowConfig.OffsetY;
    Result[i].ShadowOpacity := w.ShadowConfig.Opacity;
    Result[i].BlurEnabled := w.HasBackdropBlur;
    Result[i].BlurRadius := w.BlurRadius;
  end;
end;

function TX11Compositor.SnapshotChanged(const ANew: TX11SceneEntryArray): Boolean;
var
  i: Int32;
  a, b: TX11SceneEntry;
begin
  Result := True;
  if not FSnapshotValid then Exit;
  if Length(ANew) <> Length(FSceneSnapshot) then Exit;

  for i := 0 to High(ANew) do
  begin
    a := ANew[i];
    b := FSceneSnapshot[i];
    if (a.Window <> b.Window) or
       (a.ClientWindow <> b.ClientWindow) or
       (a.ClientOffset.X <> b.ClientOffset.X) or
       (a.ClientOffset.Y <> b.ClientOffset.Y) or
       (a.Geometry.X <> b.Geometry.X) or
       (a.Geometry.Y <> b.Geometry.Y) or
       (a.Geometry.Width <> b.Geometry.Width) or
       (a.Geometry.Height <> b.Geometry.Height) or
       (a.Visible <> b.Visible) or
       (a.Opacity <> b.Opacity) or
       (a.CornerRadius <> b.CornerRadius) or
       (a.BottomCornerRadius <> b.BottomCornerRadius) or
       (a.ShadowEnabled <> b.ShadowEnabled) or
       (a.ShadowRadius <> b.ShadowRadius) or
       (a.ShadowOffsetY <> b.ShadowOffsetY) or
       (a.ShadowOpacity <> b.ShadowOpacity) or
       (a.BlurEnabled <> b.BlurEnabled) or
       (a.BlurRadius <> b.BlurRadius) then
      Exit;
  end;

  Result := False;
end;

procedure TX11Compositor.UploadRect(const ARect: TX11WMRect; const ATarget: UInt32);
var
  rowBytes: UInt32;
  dataLen: UInt32;
  y: Int32;
  buf: TBytes;
  src: PByte;
begin
  if (FSceneImage = nil) or (FConn = nil) or (not FConn.Connected) or (ATarget = 0) then Exit;
  if (ARect.Width <= 0) or (ARect.Height <= 0) then Exit;

  rowBytes := UInt32(ARect.Width) * 4;
  dataLen := rowBytes * UInt32(ARect.Height);
  SetLength(buf, Int32(dataLen));

  for y := 0 to ARect.Height - 1 do
  begin
    src := PByte(FSceneImage.Scanline[ARect.Y + y]) + ARect.X * 4;
    Move(src^, buf[UInt32(y) * rowBytes], rowBytes);
  end;

  X11PutImageZPixmap(FConn, ATarget, FGC, 24, ARect.Width, ARect.Height,
                     Int16(ARect.X), Int16(ARect.Y), @buf[0]);
  FLastPresentBytes := dataLen;
end;

function TX11Compositor.EnableCompositing(): Boolean;
begin
  Result := False;
  if FIsActive then Exit(True);
  if (FConn = nil) or (not FConn.Connected) or (FRootWindow = 0) then Exit;

  if not QueryExtensions() then Exit(False);

  X11CompositeRedirectSubwindows(FConn, FCompositeInfo, FRootWindow, X11_COMPOSITE_REDIRECT_MANUAL);
  FOverlayWindow := 0;
  EnsureGC();
  FIsActive := True;
  Result := True;
end;

procedure TX11Compositor.DisableCompositing();
begin
  if not FIsActive then Exit;

  if (FConn <> nil) and FConn.Connected and (FRootWindow <> 0) then
  begin
    if FHasComposite then
      X11CompositeUnredirectSubwindows(FConn, FCompositeInfo, FRootWindow, X11_COMPOSITE_REDIRECT_MANUAL);

    if (FOverlayWindow <> 0) and (FOverlayWindow <> FRootWindow) and FHasComposite then
    begin
      X11CompositeReleaseOverlayWindow(FConn, FCompositeInfo, FRootWindow);
      FOverlayWindow := 0;
    end;
  end;

  FIsActive := False;
end;

function TX11Compositor.RegisterWindow(const AWindow: UInt32; const AGeometry: TX11WMRect;
                                       const AClientWindow: UInt32): TX11CompositedWindow;
begin
  Result := FindWindow(AWindow);
  if Result <> nil then
  begin
    Result.UpdateGeometry(AGeometry.X, AGeometry.Y, AGeometry.Width, AGeometry.Height);
    Result.ClientWindow := AClientWindow;
    Result.HasAlphaChannel := WindowHasAlpha(AWindow);
    if AClientWindow <> 0 then
      Result.ClientHasAlphaChannel := WindowHasAlpha(AClientWindow);
    Result.UpdateSurfaces();
    Exit;
  end;

  Result := TX11CompositedWindow.Create(Self, AWindow, AGeometry, AClientWindow);
  FWindows.Add(Result);
end;

procedure TX11Compositor.UnregisterWindow(const AWindow: UInt32);
var
  i: Int32;
  w: TX11CompositedWindow;
begin
  for i := FWindows.Count - 1 downto 0 do
  begin
    w := TX11CompositedWindow(FWindows[i]);
    if (w.Window = AWindow) or (w.ClientWindow = AWindow) then
    begin
      FWindows.Delete(i);
      Exit;
    end;
  end;
end;

function TX11Compositor.FindWindow(const AWindow: UInt32): TX11CompositedWindow;
var
  i: Int32;
  w: TX11CompositedWindow;
begin
  Result := nil;
  for i := 0 to FWindows.Count - 1 do
  begin
    w := TX11CompositedWindow(FWindows[i]);
    if (w.Window = AWindow) or (w.ClientWindow = AWindow) then
      Exit(w);
  end;
end;

function TX11Compositor.HandleDamageNotify(const AEvent: TX11DamageNotifyEvent): Boolean;
var
  w: TX11CompositedWindow;
begin
  Result := False;
  if AEvent.Drawable = 0 then Exit;

  w := FindWindow(AEvent.Drawable);
  if w = nil then Exit;

  if (w.ClientWindow <> 0) and (AEvent.Drawable = w.ClientWindow) then
    w.MarkClientDamaged()
  else
    w.MarkFrameDamaged();

  Result := True;
end;

function TX11Compositor.IsDamageNotify(const ARaw: TBytes): Boolean;
begin
  Result := False;
  if (not FHasDamage) or (FDamageEventBase = 0) then Exit;
  Result := X11IsDamageNotify(FDamageInfo, ARaw);
end;

function TX11Compositor.HandleRawEvent(const ARaw: TBytes): Boolean;
var
  Ev: TX11DamageNotifyEvent;
begin
  Result := False;
  if IsDamageNotify(ARaw) and X11DecodeDamageNotify(FDamageInfo, ARaw, Ev) then
    Result := HandleDamageNotify(Ev);
end;

procedure TX11Compositor.SetWallpaper(const AImage: TFloriaImage);
begin
  FWallpaper := AImage;
  Invalidate();
end;

procedure TX11Compositor.SetBackgroundColor(const R, G, B: Byte; const A: Byte);
begin
  FBgR := R;
  FBgG := G;
  FBgB := B;
  FBgA := A;
  Invalidate();
end;

procedure TX11Compositor.SetWindowOpacity(const AWindow: UInt32; const AOpacity: Float32);
var
  w: TX11CompositedWindow;
begin
  w := FindWindow(AWindow);
  if w <> nil then
    w.Opacity := ClampVal(AOpacity, 0.0, 1.0);
end;

procedure TX11Compositor.SetWindowBackdropBlur(const AWindow: UInt32; const AEnabled: Boolean; const ARadius: Int32);
var
  w: TX11CompositedWindow;
begin
  w := FindWindow(AWindow);
  if w <> nil then
  begin
    w.HasBackdropBlur := AEnabled;
    w.BlurRadius := Max(1, ARadius);
  end;
end;

procedure TX11Compositor.SetWindowShadow(const AWindow: UInt32; const AEnabled: Boolean;
                                         const ARadius: Int32; const AOffsetY: Int32; const AOpacity: Float32);
var
  w: TX11CompositedWindow;
begin
  w := FindWindow(AWindow);
  if w <> nil then
    w.ShadowConfig := TX11WindowShadowConfig.Create(AEnabled, ARadius, AOffsetY, AOpacity);
end;

procedure TX11Compositor.SetWindowCornerRadius(const AWindow: UInt32; const ARadius: Int32);
begin
  SetWindowCornerRadius(AWindow, ARadius, ARadius);
end;

procedure TX11Compositor.SetWindowCornerRadius(const AWindow: UInt32; const ATopRadius, ABottomRadius: Int32);
var
  w: TX11CompositedWindow;
begin
  w := FindWindow(AWindow);
  if w <> nil then
  begin
    w.CornerRadius := Max(0, ATopRadius);
    w.BottomCornerRadius := Max(0, ABottomRadius);
  end;
end;

procedure TX11Compositor.CompositeScene();
var
  i: Int32;
  w: TX11CompositedWindow;
  rect: TX11WMRect;
  backdropImg: TFloriaImage;
  srcX, srcY, bw, bh: Int32;
  newSnapshot: TX11SceneEntryArray;
  fullRect, composeRect: TX11WMRect;
begin
  if (FSceneImage = nil) or (FSceneCanvas = nil) then Exit;

  newSnapshot := BuildSnapshot();
  FStructuralChange := SnapshotChanged(newSnapshot);

  fullRect := TX11WMRect.Create(0, 0, FScreenWidth, FScreenHeight);
  if FStructuralChange or (not FDirtyValid) then
    composeRect := fullRect
  else
  begin
    composeRect := FDirtyRect;
    if FPrevOverlayRect.Width > 0 then
      composeRect := RectUnion(composeRect, FPrevOverlayRect);
  end;

  composeRect := RectClampToScreen(composeRect, FScreenWidth, FScreenHeight);
  FLastComposeRect := composeRect;

  if FWallpaper <> nil then
    FSceneCanvas.DrawImage(0, 0, FWallpaper)
  else
    FSceneImage.ClearRect(composeRect.X, composeRect.Y,
                          composeRect.Width, composeRect.Height,
                          FBgR, FBgG, FBgB, FBgA);

  rect := fullRect;
  if Assigned(FOnBeforeRender) then
    FOnBeforeRender(Self, FSceneCanvas, rect);

  FOverlayRect := TX11WMRect.Create(0, 0, 0, 0);

  FSceneCanvas.PushClipRect(composeRect.X, composeRect.Y,
                            composeRect.Width, composeRect.Height);

  for i := 0 to FWindows.Count - 1 do
  begin
    w := TX11CompositedWindow(FWindows[i]);
    w.SubtractDamage();

    if not w.IsVisible or (w.Geometry.Width <= 0) or (w.Geometry.Height <= 0) then
      Continue;

    w.FetchImages();

    if w.EnsureShadowCache() then
      FSceneCanvas.DrawImage(w.Geometry.X - w.ShadowMargin,
                             w.Geometry.Y - w.ShadowMargin,
                             w.ShadowImage);

    if w.HasBackdropBlur and (w.Geometry.Width > 0) and (w.Geometry.Height > 0) then
    begin
      srcX := Max(0, w.Geometry.X);
      srcY := Max(0, w.Geometry.Y);
      bw := Min(w.Geometry.Width, FScreenWidth - srcX);
      bh := Min(w.Geometry.Height, FScreenHeight - srcY);

      if (bw > 0) and (bh > 0) then
      begin
        backdropImg := TFloriaImage.Create(bw, bh);
        try
          backdropImg.CopyFrom(FSceneImage, srcX, srcY, 0, 0, bw, bh);
          FloriaFastBlur(backdropImg, 0, 0, bw, bh, w.CornerRadius, w.BlurRadius);
          FSceneCanvas.DrawImage(srcX, srcY, backdropImg);
        finally
          backdropImg := nil;
        end;
      end;
    end;

    if (w.FrameImage <> nil) or (w.ClientImage <> nil) then
    begin
      if ((w.CornerRadius > 0) or (w.BottomCornerRadius > 0)) and
         (w.Geometry.Width > Max(w.CornerRadius, w.BottomCornerRadius) * 2) and
         (w.Geometry.Height > Max(w.CornerRadius, w.BottomCornerRadius) * 2) then
      begin
        FSceneCanvas.PushClipRoundedRectRadii(w.Geometry.X, w.Geometry.Y, w.Geometry.Width, w.Geometry.Height,
                                               w.CornerRadius, w.BottomCornerRadius);
        if w.FrameImage <> nil then
          FSceneCanvas.DrawImage(w.Geometry.X, w.Geometry.Y, w.FrameImage, w.Opacity);
        if w.ClientImage <> nil then
          FSceneCanvas.DrawImage(w.Geometry.X + w.ClientOffset.X,
                                 w.Geometry.Y + w.ClientOffset.Y,
                                 w.ClientImage, w.Opacity);
        if Assigned(FOnWindowOverlayRender) then
          FOnWindowOverlayRender(Self, w, FSceneCanvas, w.Geometry);
        FSceneCanvas.PopClipRoundedRect();
      end
      else
      begin
        if w.FrameImage <> nil then
          FSceneCanvas.DrawImage(w.Geometry.X, w.Geometry.Y, w.FrameImage, w.Opacity);
        if w.ClientImage <> nil then
          FSceneCanvas.DrawImage(w.Geometry.X + w.ClientOffset.X,
                                 w.Geometry.Y + w.ClientOffset.Y,
                                 w.ClientImage, w.Opacity);
        if Assigned(FOnWindowOverlayRender) then
          FOnWindowOverlayRender(Self, w, FSceneCanvas, w.Geometry);
      end;
    end;
  end;

  FSceneCanvas.PopClipRect();

  if Assigned(FOnAfterRender) then
    FOnAfterRender(Self, FSceneCanvas, rect);

  if (FPrevOverlayRect.Width > 0) or (FOverlayRect.Width > 0) then
  begin
    if (FOverlayRect.Width <> FPrevOverlayRect.Width) or
       (FOverlayRect.Height <> FPrevOverlayRect.Height) or
       (FOverlayRect.X <> FPrevOverlayRect.X) or
       (FOverlayRect.Y <> FPrevOverlayRect.Y) then
    begin
      AddDirty(FPrevOverlayRect);
      AddDirty(FOverlayRect);
    end;
  end;
  FPrevOverlayRect := FOverlayRect;

  FSceneSnapshot := newSnapshot;
  FSnapshotValid := True;
end;

function TX11Compositor.ComputePresentRect(): TX11WMRect;
begin
  if FDirtyValid and (not FStructuralChange) and
     (FDirtyRect.Width > 0) and (FDirtyRect.Height > 0) then
  begin
    Result := FDirtyRect;
    Inc(FPartialPresentCount);
  end
  else
  begin
    Result := TX11WMRect.Create(0, 0, FScreenWidth, FScreenHeight);
    Inc(FFullPresentCount);
  end;

  FLastPresentRect := Result;
end;

procedure TX11Compositor.PresentToScreen(const ATargetDrawable: UInt32);
var
  target: UInt32;
  presentRect: TX11WMRect;
begin
  if FSceneImage = nil then Exit;

  presentRect := ComputePresentRect();
  Inc(FPresentCount);

  if ATargetDrawable <> 0 then
    target := ATargetDrawable
  else if FOverlayWindow <> 0 then
    target := FOverlayWindow
  else
    target := FRootWindow;

  if (FConn <> nil) and FConn.Connected then
  begin
    EnsureGC();
    UploadRect(presentRect, target);
    FConn.Flush();
  end;

  ClearDirty();
  FStructuralChange := False;
end;

procedure TX11Compositor.Resize(const AWidth, AHeight: Int32);
var
  newW, newH: Int32;
begin
  newW := Max(1, AWidth);
  newH := Max(1, AHeight);
  if (FScreenWidth = newW) and (FScreenHeight = newH) then Exit;

  FScreenWidth := newW;
  FScreenHeight := newH;

  FSceneCanvas := nil;
  FSceneImage := nil;

  FSceneImage := TFloriaImage.Create(FScreenWidth, FScreenHeight);
  FSceneImage.Clear(FBgR, FBgG, FBgB, FBgA);
  FSceneCanvas := TFloriaCanvasCPU.Create(FSceneImage);

  Invalidate();
end;

end.
