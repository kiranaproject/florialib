unit Floria.Toolkit.Widget;


interface

uses
  SysUtils, Classes, Generics.Collections, Floria.Canvas.CPU, Floria.Toolkit.Types, Floria.Toolkit.Canvas,
  Floria.Font, Floria.Toolkit.CSS, Floria.Toolkit.Animation;

const
  FT_CURSOR_DEFAULT   = Floria.Toolkit.Types.FT_CURSOR_DEFAULT;
  FT_CURSOR_IBEAM     = Floria.Toolkit.Types.FT_CURSOR_IBEAM;
  FT_CURSOR_SIZE_H    = Floria.Toolkit.Types.FT_CURSOR_SIZE_H;
  FT_CURSOR_SIZE_V    = Floria.Toolkit.Types.FT_CURSOR_SIZE_V;
  FT_CURSOR_HAND      = Floria.Toolkit.Types.FT_CURSOR_HAND;
  FT_CURSOR_CROSSHAIR = Floria.Toolkit.Types.FT_CURSOR_CROSSHAIR;
  FT_CURSOR_MOVE      = Floria.Toolkit.Types.FT_CURSOR_MOVE;

  FT_KEY_MOD_SHIFT   = Floria.Toolkit.Types.FT_KEY_MOD_SHIFT;
  FT_KEY_MOD_LOCK    = Floria.Toolkit.Types.FT_KEY_MOD_LOCK;
  FT_KEY_MOD_CONTROL = Floria.Toolkit.Types.FT_KEY_MOD_CONTROL;
  FT_KEY_MOD_ALT     = Floria.Toolkit.Types.FT_KEY_MOD_ALT;

var
  GCurrentKeyboardModifiers: UInt32 = 0;
  GAllWidgets: TList<Pointer> = nil;

function FtGetKeyboardModifiers(): UInt32;
procedure FtSetKeyboardModifiers(AModifiers: UInt32);
function FtIsValidWidget(AWidget: Pointer): Boolean;

type
  TFtAlignSelf   = Floria.Toolkit.Types.TFtAlignSelf;
  TFtOrientation = Floria.Toolkit.Types.TFtOrientation;

const
  ftasAuto    = Floria.Toolkit.Types.ftasAuto;
  ftasStretch = Floria.Toolkit.Types.ftasStretch;
  ftasStart   = Floria.Toolkit.Types.ftasStart;
  ftasCenter  = Floria.Toolkit.Types.ftasCenter;
  ftasEnd     = Floria.Toolkit.Types.ftasEnd;

  ftoHorizontal = Floria.Toolkit.Types.ftoHorizontal;
  ftoVertical   = Floria.Toolkit.Types.ftoVertical;

type

  TFtWidget = class
  private
    FFont: TFtFont;
  protected
    FVisible: Boolean;
    FFocusable: Boolean;
    FAcceptsTab: Boolean;
    FFocused: Boolean;
    FEnabled: Boolean;
    FContextMenu: TFtWidget;
    FStyleClass: string;
    FStyleId: string;
    FInlineStyle: string;
    FResolvedStyle: TFtWidgetStyle;
    FHasResolvedStyle: Boolean;
    FStyleInitialized: Boolean;
    FOpacity: Float64;
    FHint: string;
    FShowHint: Boolean;
    FFlexGrow: Float64;
    FFlexShrink: Float64;
    FFlexBasis: Float64;
    FAlignSelf: TFtAlignSelf;
    FMarginLeft: Int32;
    FMarginTop: Int32;
    FMarginRight: Int32;
    FMarginBottom: Int32;
    FPreferredWidth: Int32;
    FPreferredHeight: Int32;
    FGridColumn: Int32;
    FGridRow: Int32;
    FGridColSpan: Int32;
    FGridRowSpan: Int32;
    FLayoutUpdateDepth: Int32;
    FLayoutDirty: Boolean;
    FTag: Int;
    FOnDestroy: TNotifyEvent;
    function GetFont(): TFtFont; virtual;
    procedure SetFont(AValue: TFtFont); virtual;
    function GetFontDesc(): string; virtual;
    procedure SetFontDesc(const AValue: string); virtual;
    function GetContextMenu(): TFtWidget; virtual;
    procedure SetContextMenu(AValue: TFtWidget); virtual;
    procedure SetEnabled(AValue: Boolean); virtual;
    procedure SetStyleClass(const AValue: string); virtual;
    procedure SetStyleId(const AValue: string); virtual;
    procedure SetInlineStyle(const AValue: string); virtual;
    function GetOpacity(): Float64; virtual;
    procedure SetOpacity(AValue: Float64); virtual;
    procedure SetHint(const AValue: string); virtual;
    procedure SetShowHint(AValue: Boolean); virtual;
    procedure SetFlexGrow(AValue: Float64); virtual;
    procedure SetFlexShrink(AValue: Float64); virtual;
    procedure SetFlexBasis(AValue: Float64); virtual;
    procedure SetAlignSelf(AValue: TFtAlignSelf); virtual;
    procedure SetMarginLeft(AValue: Int32); virtual;
    procedure SetMarginTop(AValue: Int32); virtual;
    procedure SetMarginRight(AValue: Int32); virtual;
    procedure SetMarginBottom(AValue: Int32); virtual;
    procedure SetGridColumn(AValue: Int32); virtual;
    procedure SetGridRow(AValue: Int32); virtual;
    procedure SetGridColSpan(AValue: Int32); virtual;
    procedure SetGridRowSpan(AValue: Int32); virtual;
    procedure SetVisible(AValue: Boolean); virtual;
  public
    X, Y, Width, Height: Int32;
    [Weak] Parent: TFtWidget;
    Children: TList<TFtWidget>;
    function IsShowing(): Boolean; virtual;
    property Visible: Boolean read FVisible write SetVisible;
    property Showing: Boolean read IsShowing;
    constructor Create(AParent: TFtWidget);
    destructor Destroy(); override;
    procedure Draw(Canvas: TFtCanvas); virtual;
    function HitTest(AX, AY: Int32): TFtWidget; virtual;
    procedure Click(); virtual;
    procedure Invalidate(); virtual;
    procedure InvalidateRect(AX, AY, AW, AH: Int32); virtual;

    procedure MouseEnter(); virtual;
    procedure MouseLeave(); virtual;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); virtual;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); virtual;
    procedure MouseMove(AX, AY: Int32); virtual;
    procedure NotifyPointerActivity(); virtual;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); virtual;
    function GetCursor(): Int32; virtual;
    procedure WidgetDestroyed(AWidget: TFtWidget); virtual;
    function GetRootWidget(): TFtWidget; virtual;
    procedure RequestFocus(AWidget: TFtWidget); virtual;

    function CanFocus(): Boolean; virtual;
    procedure SetFocus(); virtual;
    procedure KillFocus(); virtual;
    procedure GotFocus(); virtual;
    procedure LostFocus(); virtual;
    procedure KeyUp(AKeySym: UInt32; AState: UInt32); virtual;

    procedure SetFocusable(AValue: Boolean); virtual;

    function GetElementType(): string; virtual;
    function GetStatePseudoClass(): string; virtual;
    function GetResolvedStyle(): TFtWidgetStyle; virtual;
    procedure InvalidateStyle(); virtual;
    function GetEffectiveHint(): string; virtual;

    function HasBackdropBlur(): Boolean; virtual;
    function IsBackdropCacheValid(): Boolean; virtual;
    procedure InvalidateBackdropCache(); virtual;

    function GetChildRenderArea(out AX, AY, AW, AH, ARadius: Float64): Boolean; virtual;
    function GetParentRenderArea(out AX, AY, AW, AH, ARadius: Float64): Boolean; virtual;

    procedure SetBounds(AX, AY, AW, AH: Int32); virtual;
    procedure GetBounds(out AX, AY, AW, AH: Int32); virtual;
    procedure UpdateLayout(); virtual;
    procedure BeginLayoutUpdate(); virtual;
    procedure EndLayoutUpdate(); virtual;
    procedure MarkLayoutDirty(); virtual;
    procedure SetMargin(ALeft, ATop, ARight, ABottom: Int32); virtual;
    procedure SetMarginAll(AMargin: Int32); virtual;
    procedure SetGridCell(ACol, ARow: Int32; AColSpan: Int32 = 1; ARowSpan: Int32 = 1); virtual;
    function HasExplicitPreferredWidth(): Boolean; virtual;
    function HasExplicitPreferredHeight(): Boolean; virtual;
    function GetPreferredWidth(): Int32; virtual;
    function GetPreferredHeight(): Int32; virtual;

    property Font: TFtFont read GetFont write SetFont;
    property FontDesc: string read GetFontDesc write SetFontDesc;
    property Focusable: Boolean read FFocusable write SetFocusable;
    { When True, Tab is delivered to this widget's KeyDown instead of moving
      focus to the next widget. Used by terminal/editor views. }
    property AcceptsTab: Boolean read FAcceptsTab write FAcceptsTab;
    property Focused: Boolean read FFocused;
    property Enabled: Boolean read FEnabled write SetEnabled;
    property ContextMenu: TFtWidget read GetContextMenu write SetContextMenu;
    property StyleClass: string read FStyleClass write SetStyleClass;
    property StyleId: string read FStyleId write SetStyleId;
    property InlineStyle: string read FInlineStyle write SetInlineStyle;
    property Style: string read FInlineStyle write SetInlineStyle;
    property Opacity: Float64 read GetOpacity write SetOpacity;
    property Hint: string read FHint write SetHint;
    property ShowHint: Boolean read FShowHint write SetShowHint;
    property FlexGrow: Float64 read FFlexGrow write SetFlexGrow;
    property FlexShrink: Float64 read FFlexShrink write SetFlexShrink;
    property FlexBasis: Float64 read FFlexBasis write SetFlexBasis;
    property AlignSelf: TFtAlignSelf read FAlignSelf write SetAlignSelf;
    property MarginLeft: Int32 read FMarginLeft write SetMarginLeft;
    property MarginTop: Int32 read FMarginTop write SetMarginTop;
    property MarginRight: Int32 read FMarginRight write SetMarginRight;
    property MarginBottom: Int32 read FMarginBottom write SetMarginBottom;
    property PreferredWidth: Int32 read GetPreferredWidth write FPreferredWidth;
    property PreferredHeight: Int32 read GetPreferredHeight write FPreferredHeight;
    property GridColumn: Int32 read FGridColumn write SetGridColumn;
    property GridRow: Int32 read FGridRow write SetGridRow;
    property GridColSpan: Int32 read FGridColSpan write SetGridColSpan;
    property GridRowSpan: Int32 read FGridRowSpan write SetGridRowSpan;
    property Tag: Int read FTag write FTag;
    property OnDestroy: TNotifyEvent read FOnDestroy write FOnDestroy;
  end;

implementation

uses
  Floria.Toolkit.Theme;

constructor TFtWidget.Create(AParent: TFtWidget);
begin
  if not Assigned(GAllWidgets) then
    GAllWidgets := TList<Pointer>.Create();
  GAllWidgets.Add(Pointer(Self));
  FOnDestroy := nil;

  Parent := AParent;
  Children := TList<TFtWidget>.Create();
  FVisible := True;
  FFocusable := False;
  FAcceptsTab := False;
  FFocused := False;
  FEnabled := True;
  FContextMenu := nil;
  FFont := nil; { Follows parent or system font by default }
  FStyleClass := '';
  FStyleId := '';
  FInlineStyle := '';
  FHasResolvedStyle := False;
  FStyleInitialized := False;
  FResolvedStyle.Init();
  FOpacity := 1.0;
  FHint := '';
  FShowHint := True;
  FFlexGrow := 0.0;
  FFlexShrink := 1.0;
  FFlexBasis := -1.0;
  FAlignSelf := ftasAuto;
  FMarginLeft := 0;
  FMarginTop := 0;
  FMarginRight := 0;
  FMarginBottom := 0;
  FPreferredWidth := 0;
  FPreferredHeight := 0;
  FGridColumn := -1;
  FGridRow := -1;
  FGridColSpan := 1;
  FGridRowSpan := 1;
  FLayoutUpdateDepth := 0;
  FLayoutDirty := False;
  if Assigned(Parent) then
    Parent.Children.Add(Self);
end;

destructor TFtWidget.Destroy();
var
  w: TFtWidget;
  idx: Int32;
begin
  if Assigned(FOnDestroy) then
  begin
    FOnDestroy(Self);
    FOnDestroy := nil;
  end;
  if Assigned(GAllWidgets) then
  begin
    idx := GAllWidgets.IndexOf(Pointer(Self));
    if idx >= 0 then
      GAllWidgets.Delete(idx);
  end;

  FtGetAnimator().StopTransitions(Self);
  FtGetAnimator().UnregisterContinuous(Self);
  FContextMenu := nil;
  FFont := nil;
  // Destroy children while this widget is still attached to its parent so the
  // window's focused/hovered/pressed pointers get cleared for them too.
  if Assigned(Children) then
  begin
    while Children.Count > 0 do
      begin
      w := TFtWidget(Children[Children.Count - 1]);
      Children.Delete(Children.Count - 1);
      if Assigned(w.Parent) then
        w.Parent.WidgetDestroyed(w);
      w.Parent := nil;
      w := nil;
    end;
    Children := nil;
  end;
  if Assigned(Parent) then
  begin
    if Assigned(Parent.Children) then
    begin
      idx := Parent.Children.IndexOf(Self);
      if idx >= 0 then
        Parent.Children.Delete(idx);
    end;
    Parent.WidgetDestroyed(Self);
    Parent := nil;
  end;
  inherited Destroy();
end;

function TFtWidget.GetOpacity(): Float64;
var
  st: TFtWidgetStyle;
begin
  st := GetResolvedStyle();
  if st.HasOpacity then
    Result := st.Opacity * FOpacity
  else
    Result := FOpacity;
end;

procedure TFtWidget.SetOpacity(AValue: Float64);
begin
  if AValue < 0.0 then AValue := 0.0;
  if AValue > 1.0 then AValue := 1.0;
  if Abs(FOpacity - AValue) > 1e-4 then
  begin
    FOpacity := AValue;
    Invalidate();
  end;
end;

procedure TFtWidget.SetHint(const AValue: string);
begin
  FHint := AValue;
end;

procedure TFtWidget.SetShowHint(AValue: Boolean);
begin
  FShowHint := AValue;
end;

function TFtWidget.GetEffectiveHint(): string;
begin
  if not FShowHint or not Visible then Exit('');
  Result := FHint;
end;

function TFtWidget.GetFont(): TFtFont;
begin
  if Assigned(FFont) then
    Result := FFont
  else if Assigned(Parent) then
    Result := Parent.GetFont()
  else
    Result := FtGetSystemFont();
end;

procedure TFtWidget.SetFont(AValue: TFtFont);
begin
  FFont := AValue;
end;

function TFtWidget.GetFontDesc(): string;
begin
  Result := GetFont().FontDesc;
end;

procedure TFtWidget.SetFontDesc(const AValue: string);
begin
  if AValue = '' then
    FFont := nil
  else
    FFont := FtFontManager().GetFont(AValue);
end;

function TFtWidget.GetContextMenu(): TFtWidget;
begin
  Result := FContextMenu;
end;

procedure TFtWidget.SetContextMenu(AValue: TFtWidget);
begin
  FContextMenu := AValue;
end;

procedure TFtWidget.Draw(Canvas: TFtCanvas);
var
  I: Int32;
  child: TFtWidget;
  chOpac: Float64;
begin
  if not Visible then Exit;
  for I := 0 to Children.Count - 1 do
  begin
    child := TFtWidget(Children[I]);
    if child.Visible and Canvas.IntersectsClip(child.X - 4, child.Y - 4, child.Width + 8, child.Height + 8) then
    begin
      chOpac := child.Opacity;
      if chOpac <= 0.0 then Continue;
      if chOpac < 0.999 then
      begin
        Canvas.PushAlpha(chOpac);
        try
          child.Draw(Canvas);
        finally
          Canvas.PopAlpha();
        end;
      end
      else
        child.Draw(Canvas);
    end;
  end;
end;

function TFtWidget.HitTest(AX, AY: Int32): TFtWidget;
var
  I: Int32;
  Target: TFtWidget;
begin
  Result := nil;
  if not Visible then Exit;

  for I := Children.Count - 1 downto 0 do
  begin
    Target := TFtWidget(Children[I]).HitTest(AX, AY);
    if Assigned(Target) then
      Exit(Target);
  end;

  if (AX >= X) and (AX <= X + Width) and (AY >= Y) and (AY <= Y + Height) then
    Result := Self;
end;

procedure TFtWidget.Click();
begin
end;

procedure TFtWidget.Invalidate();
begin
  if not Visible then Exit;
  InvalidateRect(X - 4, Y - 4, Width + 8, Height + 8);
end;

procedure TFtWidget.InvalidateRect(AX, AY, AW, AH: Int32);
begin
  if not Visible then Exit;
  if Assigned(Parent) then
    Parent.InvalidateRect(AX, AY, AW, AH);
end;

procedure TFtWidget.MouseEnter();
begin
end;

procedure TFtWidget.MouseLeave();
begin
end;

procedure TFtWidget.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  if Assigned(Parent) then
    Parent.MouseDown(AX, AY, AButton);
end;

procedure TFtWidget.MouseUp(AX, AY: Int32; AButton: Int32);
begin
end;

procedure TFtWidget.MouseMove(AX, AY: Int32);
begin
end;

procedure TFtWidget.NotifyPointerActivity();
begin
end;

procedure TFtWidget.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
begin
end;

function TFtWidget.GetCursor(): Int32;
begin
  Result := 0;
end;

procedure TFtWidget.WidgetDestroyed(AWidget: TFtWidget);
begin
  if FContextMenu = AWidget then
    FContextMenu := nil;
  if Assigned(Parent) then
    Parent.WidgetDestroyed(AWidget);
end;

function TFtWidget.GetRootWidget(): TFtWidget;
var
  w: TFtWidget;
begin
  w := Self;
  while Assigned(w.Parent) do
    w := w.Parent;
  Result := w;
end;

procedure TFtWidget.RequestFocus(AWidget: TFtWidget);
begin
  if Assigned(Parent) then
    Parent.RequestFocus(AWidget);
end;

function TFtWidget.CanFocus(): Boolean;
begin
  Result := Visible and FFocusable;
end;

procedure TFtWidget.SetFocus();
begin
  if CanFocus() then
    RequestFocus(Self);
end;

procedure TFtWidget.KillFocus();
begin
  if FFocused then
    RequestFocus(nil);
end;

procedure TFtWidget.GotFocus();
begin
  FFocused := True;
  InvalidateStyle();
  Invalidate();
end;

procedure TFtWidget.LostFocus();
begin
  FFocused := False;
  InvalidateStyle();
  Invalidate();
end;

procedure TFtWidget.KeyUp(AKeySym: UInt32; AState: UInt32);
begin
end;

procedure TFtWidget.SetFocusable(AValue: Boolean);
begin
  if FFocusable <> AValue then
  begin
    FFocusable := AValue;
    if not FFocusable and FFocused then
      KillFocus();
    Invalidate();
  end;
end;

procedure TFtWidget.SetEnabled(AValue: Boolean);
begin
  if FEnabled <> AValue then
  begin
    FEnabled := AValue;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtWidget.SetStyleClass(const AValue: string);
begin
  if FStyleClass <> AValue then
  begin
    FStyleClass := AValue;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtWidget.SetStyleId(const AValue: string);
begin
  if FStyleId <> AValue then
  begin
    FStyleId := AValue;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtWidget.SetInlineStyle(const AValue: string);
begin
  if FInlineStyle <> AValue then
  begin
    FInlineStyle := AValue;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtWidget.InvalidateStyle();
var
  I: Int32;
begin
  FHasResolvedStyle := False;
  for I := 0 to Children.Count - 1 do
    TFtWidget(Children[I]).InvalidateStyle();
end;

function TFtWidget.GetElementType(): string;
begin
  Result := 'widget';
end;

function TFtWidget.GetStatePseudoClass(): string;
begin
  if not FEnabled then
    Result := ':disabled'
  else if FFocused then
    Result := ':focus'
  else
    Result := '';
end;

function TFtWidget.HasBackdropBlur(): Boolean;
begin
  Result := False;
end;

function TFtWidget.IsBackdropCacheValid(): Boolean;
begin
  Result := False;
end;

procedure TFtWidget.InvalidateBackdropCache();
begin
end;

function TFtWidget.GetResolvedStyle(): TFtWidgetStyle;
var
  newStyle, animStyle: TFtWidgetStyle;
  transProp, transTiming: string;
  transDur: Int32;
  effectiveClasses: string;
begin
  if not FHasResolvedStyle then
  begin
    effectiveClasses := FStyleClass;
    if FtGetDarkMode() then
    begin
      if effectiveClasses <> '' then
        effectiveClasses := effectiveClasses + ' dark'
      else
        effectiveClasses := 'dark';
    end;
    newStyle := FtGetStyleSheet().ResolveStyle(GetElementType(), FStyleId, effectiveClasses, GetStatePseudoClass(), FInlineStyle);

    if FStyleInitialized then
    begin
      transProp := '';
      transDur := 0;
      transTiming := 'ease';

      if newStyle.HasTransition and (newStyle.TransitionDurationMs > 0) then
      begin
        transProp := newStyle.TransitionProp;
        transDur := newStyle.TransitionDurationMs;
        transTiming := newStyle.TransitionTiming;
      end
      else if FResolvedStyle.HasTransition and (FResolvedStyle.TransitionDurationMs > 0) then
      begin
        transProp := FResolvedStyle.TransitionProp;
        transDur := FResolvedStyle.TransitionDurationMs;
        transTiming := FResolvedStyle.TransitionTiming;
      end;

      if (transDur > 0) and not FtStylesEqual(FResolvedStyle, newStyle) then
      begin
        FtGetAnimator().StartTransition(Self, FResolvedStyle, newStyle, transProp, transDur, transTiming);
      end;
    end
    else
      FStyleInitialized := True;

    FResolvedStyle := newStyle;
    FHasResolvedStyle := True;
  end;

  if FtGetAnimator().GetAnimatedStyle(Self, animStyle) then
    Result := animStyle
  else
    Result := FResolvedStyle;
end;

function TFtWidget.GetChildRenderArea(out AX, AY, AW, AH, ARadius: Float64): Boolean;
begin
  AX := 0.0; AY := 0.0; AW := 0.0; AH := 0.0; ARadius := 0.0;
  Result := False;
end;

function TFtWidget.GetParentRenderArea(out AX, AY, AW, AH, ARadius: Float64): Boolean;
begin
  if Assigned(Parent) then
    Result := Parent.GetChildRenderArea(AX, AY, AW, AH, ARadius)
  else
  begin
    AX := 0.0; AY := 0.0; AW := 0.0; AH := 0.0; ARadius := 0.0;
    Result := False;
  end;
end;

procedure TFtWidget.SetFlexGrow(AValue: Float64);
begin
  if Abs(FFlexGrow - AValue) > 1e-6 then
  begin
    FFlexGrow := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetFlexShrink(AValue: Float64);
begin
  if Abs(FFlexShrink - AValue) > 1e-6 then
  begin
    FFlexShrink := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetFlexBasis(AValue: Float64);
begin
  if Abs(FFlexBasis - AValue) > 1e-6 then
  begin
    FFlexBasis := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetAlignSelf(AValue: TFtAlignSelf);
begin
  if FAlignSelf <> AValue then
  begin
    FAlignSelf := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetMarginLeft(AValue: Int32);
begin
  if FMarginLeft <> AValue then
  begin
    FMarginLeft := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetMarginTop(AValue: Int32);
begin
  if FMarginTop <> AValue then
  begin
    FMarginTop := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetMarginRight(AValue: Int32);
begin
  if FMarginRight <> AValue then
  begin
    FMarginRight := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetMarginBottom(AValue: Int32);
begin
  if FMarginBottom <> AValue then
  begin
    FMarginBottom := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetMargin(ALeft, ATop, ARight, ABottom: Int32);
begin
  FMarginLeft := ALeft;
  FMarginTop := ATop;
  FMarginRight := ARight;
  FMarginBottom := ABottom;
  if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
end;

procedure TFtWidget.SetMarginAll(AMargin: Int32);
begin
  SetMargin(AMargin, AMargin, AMargin, AMargin);
end;

procedure TFtWidget.SetGridColumn(AValue: Int32);
begin
  if FGridColumn <> AValue then
  begin
    FGridColumn := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetGridRow(AValue: Int32);
begin
  if FGridRow <> AValue then
  begin
    FGridRow := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetGridColSpan(AValue: Int32);
begin
  if AValue < 1 then AValue := 1;
  if FGridColSpan <> AValue then
  begin
    FGridColSpan := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetGridRowSpan(AValue: Int32);
begin
  if AValue < 1 then AValue := 1;
  if FGridRowSpan <> AValue then
  begin
    FGridRowSpan := AValue;
    if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
  end;
end;

procedure TFtWidget.SetGridCell(ACol, ARow: Int32; AColSpan: Int32; ARowSpan: Int32);
begin
  if AColSpan < 1 then AColSpan := 1;
  if ARowSpan < 1 then ARowSpan := 1;
  FGridColumn := ACol;
  FGridRow := ARow;
  FGridColSpan := AColSpan;
  FGridRowSpan := ARowSpan;
  if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then Parent.MarkLayoutDirty();
end;

procedure TFtWidget.SetBounds(AX, AY, AW, AH: Int32);
var
  sizeChanged: Boolean;
begin
  sizeChanged := (Width <> AW) or (Height <> AH);
  X := AX;
  Y := AY;
  Width := AW;
  Height := AH;
  if sizeChanged then
    MarkLayoutDirty();
  Invalidate();
end;

procedure TFtWidget.GetBounds(out AX, AY, AW, AH: Int32);
begin
  AX := X;
  AY := Y;
  AW := Width;
  AH := Height;
end;

procedure TFtWidget.SetVisible(AValue: Boolean);
var
  oldX, oldY, oldW, oldH: Int32;
begin
  if FVisible = AValue then Exit;

  if not AValue then
  begin
    oldX := X - 4;
    oldY := Y - 4;
    oldW := Width + 8;
    oldH := Height + 8;
    if Assigned(Parent) then
      Parent.InvalidateRect(oldX, oldY, oldW, oldH);

    if FFocused and Assigned(Parent) then
      Parent.RequestFocus(nil);
  end;

  FVisible := AValue;

  if AValue then
    Invalidate();

  if Assigned(Parent) and (Parent.Width > 0) and (Parent.Height > 0) then
    Parent.MarkLayoutDirty();
end;

function TFtWidget.IsShowing(): Boolean;
begin
  if not FVisible then Exit(False);
  if Assigned(Parent) then
    Result := Parent.IsShowing()
  else
    Result := True;
end;

procedure TFtWidget.BeginLayoutUpdate();
begin
  Inc(FLayoutUpdateDepth);
end;

procedure TFtWidget.EndLayoutUpdate();
begin
  if FLayoutUpdateDepth > 0 then
  begin
    Dec(FLayoutUpdateDepth);
    if (FLayoutUpdateDepth = 0) and FLayoutDirty then
    begin
      FLayoutDirty := False;
      UpdateLayout();
    end;
  end;
end;

procedure TFtWidget.MarkLayoutDirty();
begin
  if FLayoutUpdateDepth > 0 then
    FLayoutDirty := True
  else
    UpdateLayout();
end;

procedure TFtWidget.UpdateLayout();
var
  i: Int32;
begin
  if FLayoutUpdateDepth > 0 then
  begin
    FLayoutDirty := True;
    Exit;
  end;
  if Assigned(Children) then
    for i := 0 to Children.Count - 1 do
      TFtWidget(Children[i]).UpdateLayout();
end;

function TFtWidget.HasExplicitPreferredWidth(): Boolean;
begin
  Result := FPreferredWidth > 0;
end;

function TFtWidget.HasExplicitPreferredHeight(): Boolean;
begin
  Result := FPreferredHeight > 0;
end;

function TFtWidget.GetPreferredWidth(): Int32;
begin
  if FPreferredWidth > 0 then
    Result := FPreferredWidth
  else
    Result := Width;
end;

function TFtWidget.GetPreferredHeight(): Int32;
begin
  if FPreferredHeight > 0 then
    Result := FPreferredHeight
  else
    Result := Height;
end;

procedure InvalidateWidgetAnim(AWidget: Pointer);
begin
  if Assigned(AWidget) and (TObject(AWidget) is TFtWidget) then
  begin
    if TFtWidget(AWidget).Visible then
      TFtWidget(AWidget).Invalidate();
  end;
end;

function FtGetKeyboardModifiers(): UInt32;
begin
  Result := GCurrentKeyboardModifiers;
end;

procedure FtSetKeyboardModifiers(AModifiers: UInt32);
begin
  GCurrentKeyboardModifiers := AModifiers;
end;

function FtIsValidWidget(AWidget: Pointer): Boolean;
begin
  Result := Assigned(AWidget) and Assigned(GAllWidgets) and (GAllWidgets.IndexOf(AWidget) >= 0);
end;

initialization
  GCurrentKeyboardModifiers := 0;
  FtSetInvalidateWidgetProc(@InvalidateWidgetAnim);

finalization
  if Assigned(GAllWidgets) then
    GAllWidgets := nil;

end.