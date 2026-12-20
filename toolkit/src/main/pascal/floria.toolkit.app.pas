{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Object Pascal Application Singleton & Lifecycle       }
{                                                                          }
{   Manages the Floria Toolkit application lifecycle, main event loop,     }
{   display/screen queries, themes, clipboard, CSS stylesheets, and icons. }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.App;


interface

uses
  Classes, SysUtils, Math,
  {$IFNDEF WINDOWS}
  Floria.X11.Wire, Floria.X11.Keyboard,
  Floria.Toolkit.Backend.X11,
  {$ENDIF}
  Floria.Font, Floria.Image.Core,
  Floria.Toolkit.Types, Floria.Toolkit.Canvas, Floria.Toolkit.Widget,
  Floria.Toolkit.Window, Floria.Toolkit.Backend,
  Floria.Toolkit.Theme, Floria.Toolkit.CSS, Floria.Toolkit.Icons,
  Floria.Toolkit.Animation, Floria.Toolkit.GPU;

type
  TFtWindow = Floria.Toolkit.Backend.TFtWindow;
  TFtCustomWindow = Floria.Toolkit.Window.TFtCustomWindow;

  { TFtApp — Main application controller singleton }
  TFtApp = class
  private
    FInitialized: Boolean;

    function  GetScreenWidth(): Int32;
    function  GetScreenHeight(): Int32;
    function  GetScreenDPI(): Float64;
    procedure SetScreenDPI(AValue: Float64);

    function  GetSystemFont(): string;
    procedure SetSystemFont(const AValue: string);
    function  GetFontGamma(): Float64;
    procedure SetFontGamma(AValue: Float64);
    function  GetAnimationRunning(): Boolean;

    function  GetTheme(): string;
    procedure SetTheme(const AValue: string);
    function  GetAvailableThemes(): string;
    function  GetCornerRadius(): Float64;
    procedure SetCornerRadius(AValue: Float64);
    function  GetShadow(): Boolean;
    procedure SetShadow(AValue: Boolean);
    function  GetDarkMode(): Boolean;
    procedure SetDarkMode(AValue: Boolean);
    function  GetExplicitDarkMode(): Boolean;

    function  GetClipboardText(): string;
    procedure SetClipboardText(const AValue: string);

    function  GetEglAvailable(): Boolean;
    function  GetEglEnabled(): Boolean;
    procedure SetEglEnabled(AValue: Boolean);
    function  GetGpuAvailable(): Boolean;
  public
    constructor Create();
    destructor Destroy(); override;

    { Lifecycle & Event Loop }
    procedure Initialize();
    procedure Run();
    procedure ProcessEvents();
    procedure Terminate();
    procedure Quit();

    { Event Loop Hooks & X11 Backend Access }
    procedure SetTickCallback(ACallback: TFtTickProc); overload;
    procedure SetTickCallback(ACallback: TFtTickEvent); overload;
    procedure ClearTickCallback();
    procedure SetTimer(AIntervalMs: Int32; ACallback: TFtTickProc); overload;
    procedure SetTimer(AIntervalMs: Int32; ACallback: TFtTickEvent); overload;
    procedure ClearTimer();
    procedure RegisterEventFilter(AFilter: TFtEventFilterFunc); overload;
    procedure RegisterEventFilter(AFilter: TFtEventFilterEvent); overload;
    procedure ClearEventFilter();
    static procedure RegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
    static procedure UnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
    {$IFNDEF WINDOWS}
    function  X11Connection(): TX11Connection;
    function  X11Screen(): TX11ScreenInfo;
    function  X11KeySymbols(): TX11KeySymbols;
    {$ENDIF}

    { Themes & Styling }
    function  HasDarkMode(const AThemeName: string): Boolean;
    function  LoadThemeFile(const AFilePath: string): Boolean;
    function  LoadThemeDir(const ADirPath: string): Boolean;
    function  LoadCssFile(const AFilePath: string): Boolean;
    function  LoadCssString(const ACssString: string): Boolean;
    function  AppendCssString(const ACssString: string): Boolean;

    { Icon Registry }
    function  GetIconSvg(const AName: string; ADarkMode: Boolean = False): string;
    function  GetIconBitmap(const AName: string; AWidth, AHeight: Int32; ADarkMode: Boolean = False): TFtBitmap;
    function  GetKeyboardModifiers(): UInt32;
    procedure RegisterIcon(const AName, ASvgLight: string; const ASvgDark: string = '');
    function  HasIcon(const AName: string): Boolean;
    procedure SetIconMonochromeColors(const ALightColor, ADarkColor: string);

    { Properties }
    property Initialized: Boolean read FInitialized;
    property ScreenWidth: Int32 read GetScreenWidth;
    property ScreenHeight: Int32 read GetScreenHeight;
    property ScreenDPI: Float64 read GetScreenDPI write SetScreenDPI;

    property SystemFont: string read GetSystemFont write SetSystemFont;
    property FontGamma: Float64 read GetFontGamma write SetFontGamma;
    property AnimationRunning: Boolean read GetAnimationRunning;

    property Theme: string read GetTheme write SetTheme;
    property AvailableThemes: string read GetAvailableThemes;
    property CornerRadius: Float64 read GetCornerRadius write SetCornerRadius;
    property Shadow: Boolean read GetShadow write SetShadow;
    property DarkMode: Boolean read GetDarkMode write SetDarkMode;
    property ExplicitDarkMode: Boolean read GetExplicitDarkMode;

    property ClipboardText: string read GetClipboardText write SetClipboardText;

    property EglAvailable: Boolean read GetEglAvailable;
    property EglEnabled: Boolean read GetEglEnabled write SetEglEnabled;
    property GpuAvailable: Boolean read GetGpuAvailable;
  end;

{ Global Application Instance Accessor }
function FtApp(): TFtApp;

var
  Application: TFtApp = nil;

implementation

var
  gAppInstance: TFtApp = nil;

function FtApp(): TFtApp;
begin
  if gAppInstance = nil then
    gAppInstance := TFtApp.Create();
  Result := gAppInstance;
end;

{ TFtApp }

constructor TFtApp.Create();
begin
  inherited Create();
  if gAppInstance = nil then
    gAppInstance := Self;
  if Application = nil then
    Application := Self;
  Initialize();
end;

destructor TFtApp.Destroy();
begin
  if FInitialized then
  begin
    FtBackendCleanup();
    FInitialized := False;
  end;
  if gAppInstance = Self then
    gAppInstance := nil;
  if Application = Self then
    Application := nil;
  inherited Destroy();
end;

procedure TFtApp.Initialize();
begin
  if not FInitialized then
  begin
    if (not FtBackendIsReady()) and FtBackendCanAutoInit() then
    begin
      try
        FtBackendInit();
      except
        { Allow headless test runners without a live display to continue }
      end;
    end;
    FInitialized := True;
  end;
end;

procedure TFtApp.Run();
begin
  if not FInitialized then
    Initialize();
  if not FtBackendIsReady() then
    FtBackendInit();
  FtBackendMainLoop();
end;

procedure TFtApp.ProcessEvents();
begin
  if not FInitialized then
    Initialize();
  if FtBackendIsReady() then
    FtBackendProcessEvents();
end;

procedure TFtApp.Terminate();
begin
  FtBackendQuit();
end;

procedure TFtApp.Quit();
begin
  FtBackendQuit();
end;

procedure TFtApp.SetTickCallback(ACallback: TFtTickProc);
begin
  Floria.Toolkit.Backend.FtSetTickCallback(ACallback);
end;

procedure TFtApp.SetTickCallback(ACallback: TFtTickEvent);
begin
  Floria.Toolkit.Backend.FtSetTickCallback(ACallback);
end;

procedure TFtApp.ClearTickCallback();
begin
  Floria.Toolkit.Backend.FtClearTickCallback();
end;

procedure TFtApp.SetTimer(AIntervalMs: Int32; ACallback: TFtTickProc);
begin
  Floria.Toolkit.Backend.FtSetTimer(AIntervalMs, ACallback);
end;

procedure TFtApp.SetTimer(AIntervalMs: Int32; ACallback: TFtTickEvent);
begin
  Floria.Toolkit.Backend.FtSetTimer(AIntervalMs, ACallback);
end;

procedure TFtApp.ClearTimer();
begin
  Floria.Toolkit.Backend.FtClearTimer();
end;

procedure TFtApp.RegisterEventFilter(AFilter: TFtEventFilterFunc);
begin
  Floria.Toolkit.Backend.FtRegisterEventFilter(AFilter);
end;

procedure TFtApp.RegisterEventFilter(AFilter: TFtEventFilterEvent);
begin
  Floria.Toolkit.Backend.FtRegisterEventFilter(AFilter);
end;

static procedure TFtApp.RegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
begin
  Floria.Toolkit.Backend.FtRegisterRuntimeTick(ACallback);
end;

static procedure TFtApp.UnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
begin
  Floria.Toolkit.Backend.FtUnregisterRuntimeTick(ACallback);
end;

procedure TFtApp.ClearEventFilter();
begin
  FtClearEventFilter();
end;

{$IFNDEF WINDOWS}
function TFtApp.X11Connection(): TX11Connection;
begin
  Result := GConnection;
end;

function TFtApp.X11Screen(): TX11ScreenInfo;
begin
  Result := GScreen;
end;

function TFtApp.X11KeySymbols(): TX11KeySymbols;
begin
  Result := GKeySymbols;
end;
{$ENDIF}

function TFtApp.GetScreenWidth(): Int32;
begin
  Result := FtGetScreenWidth();
end;

function TFtApp.GetScreenHeight(): Int32;
begin
  Result := FtGetScreenHeight();
end;

function TFtApp.GetScreenDPI(): Float64;
begin
  Result := FtGetScreenDPI();
end;

procedure TFtApp.SetScreenDPI(AValue: Float64);
begin
  FtSetScreenDPI(AValue);
end;

function TFtApp.GetSystemFont(): string;
begin
  Result := FloriaFontManager().DefaultFontDesc;
end;

procedure TFtApp.SetSystemFont(const AValue: string);
begin
  FloriaFontManager().DefaultFontDesc := AValue;
end;

function TFtApp.GetFontGamma(): Float64;
begin
  Result := FtGetFontGamma();
end;

procedure TFtApp.SetFontGamma(AValue: Float64);
begin
  FtSetFontGamma(AValue);
end;

function TFtApp.GetAnimationRunning(): Boolean;
begin
  Result := FtGetAnimator().HasActiveAnimations();
end;

function TFtApp.GetTheme(): string;
begin
  Result := FtGetThemeName();
end;

procedure TFtApp.SetTheme(const AValue: string);
begin
  FtSetTheme(AValue);
end;

function TFtApp.GetAvailableThemes(): string;
begin
  Result := FtGetAvailableThemes();
end;

function TFtApp.GetCornerRadius(): Float64;
begin
  Result := FtGetCornerRadius();
end;

procedure TFtApp.SetCornerRadius(AValue: Float64);
begin
  FtSetCornerRadius(AValue);
end;

function TFtApp.GetShadow(): Boolean;
begin
  Result := FtGetEnableShadow();
end;

procedure TFtApp.SetShadow(AValue: Boolean);
begin
  FtSetEnableShadow(AValue);
end;

function TFtApp.GetDarkMode(): Boolean;
begin
  Result := FtGetDarkMode();
end;

procedure TFtApp.SetDarkMode(AValue: Boolean);
begin
  FtSetDarkMode(AValue);
end;

function TFtApp.GetExplicitDarkMode(): Boolean;
begin
  Result := FtThemeIsExplicitDarkMode();
end;

function TFtApp.GetClipboardText(): string;
begin
  Result := FtGetClipboardText();
end;

procedure TFtApp.SetClipboardText(const AValue: string);
begin
  FtSetClipboardText(AValue);
end;

function TFtApp.GetEglAvailable(): Boolean;
begin
  Result := FtEGLIsAvailable();
end;

function TFtApp.GetEglEnabled(): Boolean;
begin
  Result := FtIsEGLEnabled();
end;

procedure TFtApp.SetEglEnabled(AValue: Boolean);
begin
  FtEnableEGLBackend(AValue);
end;

function TFtApp.GetGpuAvailable(): Boolean;
begin
  Result := FtGpuIsAvailable();
end;

function TFtApp.HasDarkMode(const AThemeName: string): Boolean;
begin
  Result := FtThemeHasDarkMode(AThemeName);
end;

function TFtApp.LoadThemeFile(const AFilePath: string): Boolean;
begin
  Result := FtThemeLoadFile(AFilePath);
end;

function TFtApp.LoadThemeDir(const ADirPath: string): Boolean;
begin
  Result := FtThemeLoadDir(ADirPath) >= 0;
end;

function TFtApp.LoadCssFile(const AFilePath: string): Boolean;
begin
  Result := FtLoadStyleSheet(AFilePath);
end;

function TFtApp.LoadCssString(const ACssString: string): Boolean;
begin
  Result := FtLoadStyleSheetString(ACssString);
end;

function TFtApp.AppendCssString(const ACssString: string): Boolean;
begin
  Result := FtAppendStyleSheet(ACssString);
end;

function TFtApp.GetIconSvg(const AName: string; ADarkMode: Boolean): string;
begin
  Result := FtGetIconSvg(AName, ADarkMode);
end;

function TFtApp.GetIconBitmap(const AName: string; AWidth, AHeight: Int32; ADarkMode: Boolean): TFtBitmap;
begin
  Result := FtGetIconBitmap(AName, AWidth, AHeight, ADarkMode);
end;

function TFtApp.GetKeyboardModifiers(): UInt32;
begin
  Result := FtGetKeyboardModifiers();
end;

procedure TFtApp.RegisterIcon(const AName, ASvgLight: string; const ASvgDark: string);
begin
  FtRegisterIcon(AName, ASvgLight, ASvgDark);
end;

function TFtApp.HasIcon(const AName: string): Boolean;
begin
  Result := FtIconManager().HasIcon(AName);
end;

procedure TFtApp.SetIconMonochromeColors(const ALightColor, ADarkColor: string);
begin
  FtIconManager().SetMonochromeColors(ALightColor, ADarkColor);
end;

initialization

finalization
  if gAppInstance <> nil then
  begin
    gAppInstance := nil;
    gAppInstance := nil;
  end;

end.
