unit Floria.Toolkit.Widget.Tabs;


interface

uses
  SysUtils, Classes, Math, Generics.Collections,
  Floria.Image.Core, Floria.Toolkit.Canvas, Floria.Font, Floria.Toolkit.Widget, Floria.Toolkit.Widget.Containers, Floria.Toolkit.Widget.Buttons, Floria.Toolkit.Theme, Floria.Toolkit.CSS;

type
  TFtTabChangeEvent = procedure(Sender: TObject; NewIndex, OldIndex: Int32) of object;
  TFtTabCloseEvent = procedure(Sender: TObject; TabIndex: Int32; var CanClose: Boolean) of object;

  TFtTabPage = class(TFtContainer)
  private
    FTitle: string;
    FCloseable: Boolean;
    FIcon: TFloriaImage;
    FNotebook: TObject; // TFtNotebook
    procedure SetTitle(const AValue: string);
    procedure SetCloseable(AValue: Boolean);
    procedure SetIcon(AValue: TFloriaImage);
  public
    constructor Create(AParent: TFtWidget);
    function GetElementType(): string; override;

    property Title: string read FTitle write SetTitle;
    property Closeable: Boolean read FCloseable write SetCloseable;
    property Icon: TFloriaImage read FIcon write SetIcon;
    property Notebook: TObject read FNotebook write FNotebook;
  end;

  TFtNotebook = class(TFtWidget)
  private
    FPages: TList<TFtTabPage>;
    FActiveIndex: Int32;
    FTabHeight: Float64;
    FMaxTabWidth: Float64;
    FMinTabWidth: Float64;
    FScrollOffset: Float64;
    FMaxScrollOffset: Float64;
    FScrollButtonsVisible: Boolean;
    FHoveredScrollButton: Int32; // 0=none, 1=left, 2=right
    FPressedScrollButton: Int32; // 0=none, 1=left, 2=right
    FHoveredIndex: Int32;
    FHoveredClose: Boolean;
    FPressedCloseIndex: Int32;
    FDropHighlightIndex: Int32;
    FShowTabBar: Boolean;
    FAutoHideSingleTab: Boolean;
    FOnTabChange: TFtTabChangeEvent;
    FOnTabClose: TFtTabCloseEvent;

    procedure SetDropHighlightIndex(AValue: Int32);
    procedure SetShowTabBar(AValue: Boolean);
    procedure SetAutoHideSingleTab(AValue: Boolean);
    procedure SetActiveIndex(AValue: Int32);
    procedure SetTabHeight(AValue: Float64);
    procedure SetMaxTabWidth(AValue: Float64);
    procedure SetMinTabWidth(AValue: Float64);
    procedure SetScrollOffset(AValue: Float64);
    function GetPageCount(): Int32;
    function GetTotalTabsWidth(): Float64;
    procedure GetTabsArea(out AX, AW: Float64);
    function ScrollButtonAt(AX, AY: Int32): Int32;
  protected
    procedure DrawTabStrip(Canvas: TFtCanvas); virtual;
  public
    constructor Create(AParent: TFtWidget);
    constructor CreateBounds(AParent: TFtWidget; AX, AY, AW, AH: Int32);
    destructor Destroy(); override;
    function GetElementType(): string; override;
    function GetEffectiveHint(): string; override;

    function CalculateTabWidth(AIndex: Int32): Float64;
    function GetTabRect(AIndex: Int32; out RX, RY, RW, RH: Float64): Boolean;
    function GetCloseButtonRect(AIndex: Int32; out CX, CY, CW, CH: Float64): Boolean;
    function GetLeftScrollButtonRect(out BX, BY, BW, BH: Float64): Boolean;
    function GetRightScrollButtonRect(out BX, BY, BW, BH: Float64): Boolean;
    function TabIndexAt(AX, AY: Int32; out InCloseBtn: Boolean): Int32;
    function IsTabBarVisible(): Boolean;
    function EffectiveTabHeight(): Float64;

    procedure UpdateScrollLimits();
    procedure ScrollBy(ADelta: Float64);
    procedure EnsureTabVisible(AIndex: Int32);

    procedure UpdateLayout(); override;
    procedure SetBounds(AX, AY, AW, AH: Int32); override;
    function GetPage(AIndex: Int32): TFtTabPage;
    function AddTab(const ATitle: string; ACloseable: Boolean = False): TFtTabPage;
    procedure RemoveTab(AIndex: Int32; FreePage: Boolean = True);
    procedure Clear();

    procedure Draw(Canvas: TFtCanvas); override;
    function HitTest(AX, AY: Int32): TFtWidget; override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure MouseMove(AX, AY: Int32); override;
    procedure MouseLeave(); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;

    property ActiveIndex: Int32 read FActiveIndex write SetActiveIndex;
    property PageCount: Int32 read GetPageCount;
    property Pages[AIndex: Int32]: TFtTabPage read GetPage;
    property TabHeight: Float64 read FTabHeight write SetTabHeight;
    property ShowTabBar: Boolean read FShowTabBar write SetShowTabBar;
    property AutoHideSingleTab: Boolean read FAutoHideSingleTab write SetAutoHideSingleTab;
    property MaxTabWidth: Float64 read FMaxTabWidth write SetMaxTabWidth;
    property MinTabWidth: Float64 read FMinTabWidth write SetMinTabWidth;
    property ScrollOffset: Float64 read FScrollOffset write SetScrollOffset;
    property MaxScrollOffset: Float64 read FMaxScrollOffset;
    property ScrollButtonsVisible: Boolean read FScrollButtonsVisible;
    property DropHighlightIndex: Int32 read FDropHighlightIndex write SetDropHighlightIndex;
    property OnTabChange: TFtTabChangeEvent read FOnTabChange write FOnTabChange;
    property OnTabClose: TFtTabCloseEvent read FOnTabClose write FOnTabClose;
  end;

implementation

{ TFtTabPage }

constructor TFtTabPage.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FTitle := 'Tab';
  FCloseable := False;
  FIcon := nil;
  FNotebook := nil;
  FDrawFrame := False;
  FPaddingX := 0.0;
  FPaddingY := 0.0;
end;

function TFtTabPage.GetElementType(): string;
begin
  Result := 'tabpage';
end;

procedure TFtTabPage.SetTitle(const AValue: string);
begin
  if FTitle <> AValue then
  begin
    FTitle := AValue;
    if Assigned(FNotebook) then
      TFtNotebook(FNotebook).Invalidate();
  end;
end;

procedure TFtTabPage.SetCloseable(AValue: Boolean);
begin
  if FCloseable <> AValue then
  begin
    FCloseable := AValue;
    if Assigned(FNotebook) then
      TFtNotebook(FNotebook).Invalidate();
  end;
end;

procedure TFtTabPage.SetIcon(AValue: TFloriaImage);
begin
  if FIcon <> AValue then
  begin
    FIcon := AValue;
    if Assigned(FNotebook) then
      TFtNotebook(FNotebook).Invalidate();
  end;
end;

{ TFtNotebook }

constructor TFtNotebook.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FPages := TList<TFtTabPage>.Create();
  FActiveIndex := -1;
  FTabHeight := 36.0;
  FMaxTabWidth := 200.0;
  FMinTabWidth := 70.0;
  FScrollOffset := 0.0;
  FMaxScrollOffset := 0.0;
  FScrollButtonsVisible := False;
  FHoveredScrollButton := 0;
  FPressedScrollButton := 0;
  FHoveredIndex := -1;
  FHoveredClose := False;
  FPressedCloseIndex := -1;
  FDropHighlightIndex := -1;
  FShowTabBar := True;
  FAutoHideSingleTab := False;
  FOnTabChange := nil;
  FOnTabClose := nil;
  FFocusable := True;
end;

constructor TFtNotebook.CreateBounds(AParent: TFtWidget; AX, AY, AW, AH: Int32);
begin
  Create(AParent);
  SetBounds(AX, AY, AW, AH);
end;

procedure TFtNotebook.SetDropHighlightIndex(AValue: Int32);
begin
  if FDropHighlightIndex <> AValue then
  begin
    FDropHighlightIndex := AValue;
    Invalidate();
  end;
end;

destructor TFtNotebook.Destroy();
begin
  Clear();
  FPages := nil;
  inherited Destroy();
end;

function TFtNotebook.GetElementType(): string;
begin
  Result := 'notebook';
end;

function TFtNotebook.GetEffectiveHint(): string;
var
  page: TFtTabPage;
  rx, ry, rw, rh, twText: Float64;
  fnt: TFtFont;
begin
  if not FShowHint or not Visible then Exit('');
  if (FHoveredIndex >= 0) and (FHoveredIndex < FPages.Count) then
  begin
    if FHoveredClose then
      Exit('Close Tab');
    page := GetPage(FHoveredIndex);
    if Assigned(page) then
    begin
      if page.Hint <> '' then
        Exit(page.Hint);
      fnt := Font;
      if not Assigned(fnt) then fnt := FtGetSystemFont();
      if Assigned(fnt) then
        twText := fnt.GetTextWidth(page.Title)
      else
        twText := Length(page.Title) * 8.5;
      if GetTabRect(FHoveredIndex, rx, ry, rw, rh) then
      begin
        if (rx + rw > X + Width) or (rw < twText + 20.0) then
          Exit(page.Title);
      end;
    end;
  end;
  Result := inherited GetEffectiveHint();
end;

function TFtNotebook.GetPageCount(): Int32;
begin
  Result := FPages.Count;
end;

function TFtNotebook.GetPage(AIndex: Int32): TFtTabPage;
begin
  if (AIndex >= 0) and (AIndex < FPages.Count) then
    Result := TFtTabPage(FPages[AIndex])
  else
    Result := nil;
end;

procedure TFtNotebook.SetBounds(AX, AY, AW, AH: Int32);
begin
  inherited SetBounds(AX, AY, AW, AH);
  UpdateLayout();
end;

procedure TFtNotebook.SetMaxTabWidth(AValue: Float64);
begin
  if AValue < 0.0 then AValue := 0.0;
  if FMaxTabWidth <> AValue then
  begin
    FMaxTabWidth := AValue;
    UpdateScrollLimits();
    Invalidate();
  end;
end;

procedure TFtNotebook.SetMinTabWidth(AValue: Float64);
begin
  if AValue < 20.0 then AValue := 20.0;
  if FMinTabWidth <> AValue then
  begin
    FMinTabWidth := AValue;
    UpdateScrollLimits();
    Invalidate();
  end;
end;

procedure TFtNotebook.SetScrollOffset(AValue: Float64);
begin
  UpdateScrollLimits();
  if AValue < 0.0 then AValue := 0.0;
  if AValue > FMaxScrollOffset then AValue := FMaxScrollOffset;
  if FScrollOffset <> AValue then
  begin
    FScrollOffset := AValue;
    Invalidate();
  end;
end;

procedure TFtNotebook.ScrollBy(ADelta: Float64);
begin
  SetScrollOffset(FScrollOffset + ADelta);
end;

function TFtNotebook.CalculateTabWidth(AIndex: Int32): Float64;
var
  page: TFtTabPage;
  fnt: TFtFont;
  twText: Float64;
begin
  Result := FMinTabWidth;
  if (AIndex < 0) or (AIndex >= FPages.Count) then Exit;
  page := TFtTabPage(FPages[AIndex]);
  if Assigned(Font) then fnt := Font else fnt := FtGetSystemFont();

  if Assigned(fnt) then
    twText := fnt.GetTextWidth(page.Title)
  else
    twText := Length(page.Title) * 8.5;

  Result := Math.Max(FMinTabWidth, twText + 28.0);
  if page.Closeable then
    Result := Result + 22.0;

  if (FMaxTabWidth > 0.0) and (Result > FMaxTabWidth) then
    Result := Math.Max(FMinTabWidth, FMaxTabWidth);
end;

function TFtNotebook.GetTotalTabsWidth(): Float64;
var
  i: Int32;
begin
  Result := 0.0;
  for i := 0 to FPages.Count - 1 do
    Result := Result + CalculateTabWidth(i) + 4.0;
end;

procedure TFtNotebook.GetTabsArea(out AX, AW: Float64);
begin
  AX := X + 4.0;
  if FScrollButtonsVisible then
    AW := Math.Max(50.0, Width - 8.0 - 48.0)
  else
    AW := Math.Max(50.0, Width - 8.0);
end;

procedure TFtNotebook.UpdateScrollLimits();
var
  totalW, availW, tabsAreaX, tabsAreaW: Float64;
begin
  totalW := GetTotalTabsWidth();
  availW := Width - 8.0;
  if (Width > 0) and (totalW > availW) then
  begin
    FScrollButtonsVisible := True;
    tabsAreaW := Math.Max(50.0, availW - 48.0);
    FMaxScrollOffset := Math.Max(0.0, totalW - tabsAreaW);
  end
  else
  begin
    FScrollButtonsVisible := False;
    FMaxScrollOffset := 0.0;
    FScrollOffset := 0.0;
  end;

  if FScrollOffset > FMaxScrollOffset then
    FScrollOffset := FMaxScrollOffset;
  if FScrollOffset < 0.0 then
    FScrollOffset := 0.0;
end;

procedure TFtNotebook.EnsureTabVisible(AIndex: Int32);
var
  i: Int32;
  curX, tabW, tabsAreaX, tabsAreaW: Float64;
  tabLeft, tabRight: Float64;
begin
  if (AIndex < 0) or (AIndex >= FPages.Count) then Exit;
  UpdateScrollLimits();
  if not FScrollButtonsVisible then Exit;

  GetTabsArea(tabsAreaX, tabsAreaW);

  curX := 0.0;
  for i := 0 to AIndex - 1 do
    curX := curX + CalculateTabWidth(i) + 4.0;
  tabW := CalculateTabWidth(AIndex);
  tabLeft := curX;
  tabRight := curX + tabW;

  if tabLeft < FScrollOffset then
    SetScrollOffset(tabLeft)
  else if tabRight > FScrollOffset + tabsAreaW then
    SetScrollOffset(tabRight - tabsAreaW);
end;

procedure TFtNotebook.UpdateLayout();
var
  i: Int32;
  page: TFtTabPage;
  headerH, pageX, pageY, pageW, pageH: Int32;
begin
  UpdateScrollLimits();
  headerH := Round(EffectiveTabHeight());
  pageX := X;
  pageY := Y + headerH;
  pageW := Width;
  pageH := Height - headerH;
  if pageH < 0 then pageH := 0;

  for i := 0 to FPages.Count - 1 do
  begin
    page := TFtTabPage(FPages[i]);
    page.SetBounds(pageX, pageY, pageW, pageH);
    page.Visible := (i = FActiveIndex);
  end;
  Invalidate();
end;

function TFtNotebook.GetTabRect(AIndex: Int32; out RX, RY, RW, RH: Float64): Boolean;
var
  i: Int32;
  curX: Float64;
  tabW: Float64;
begin
  Result := False;
  if (AIndex < 0) or (AIndex >= FPages.Count) then Exit;

  UpdateScrollLimits();
  curX := X + 4.0 - FScrollOffset;
  for i := 0 to FPages.Count - 1 do
  begin
    tabW := CalculateTabWidth(i);
    if i = AIndex then
    begin
      RX := curX;
      RY := Y;
      RW := tabW;
      RH := FTabHeight;
      Exit(True);
    end;
    curX := curX + tabW + 4.0;
  end;
end;

function TFtNotebook.GetCloseButtonRect(AIndex: Int32; out CX, CY, CW, CH: Float64): Boolean;
var
  tx, ty, tw, th: Float64;
  page: TFtTabPage;
begin
  Result := False;
  if not GetTabRect(AIndex, tx, ty, tw, th) then Exit;
  page := GetPage(AIndex);
  if not Assigned(page) or not page.Closeable then Exit;

  CW := 18.0;
  CH := 18.0;
  CX := tx + tw - 24.0;
  CY := ty + (th - CH) * 0.5;
  Result := True;
end;

function TFtNotebook.GetLeftScrollButtonRect(out BX, BY, BW, BH: Float64): Boolean;
begin
  if not FScrollButtonsVisible then Exit(False);
  BW := 20.0;
  BH := 20.0;
  BX := X + Width - 46.0;
  BY := Y + (FTabHeight - BH) * 0.5;
  Result := True;
end;

function TFtNotebook.GetRightScrollButtonRect(out BX, BY, BW, BH: Float64): Boolean;
begin
  if not FScrollButtonsVisible then Exit(False);
  BW := 20.0;
  BH := 20.0;
  BX := X + Width - 23.0;
  BY := Y + (FTabHeight - BH) * 0.5;
  Result := True;
end;

function TFtNotebook.ScrollButtonAt(AX, AY: Int32): Int32;
var
  bx, by, bw, bh: Float64;
begin
  Result := 0;
  if (not IsTabBarVisible()) or (not FScrollButtonsVisible) then Exit;
  if GetLeftScrollButtonRect(bx, by, bw, bh) then
    if (AX >= bx) and (AX <= bx + bw) and (AY >= by) and (AY <= by + bh) then
      Exit(1);
  if GetRightScrollButtonRect(bx, by, bw, bh) then
    if (AX >= bx) and (AX <= bx + bw) and (AY >= by) and (AY <= by + bh) then
      Exit(2);
end;

function TFtNotebook.TabIndexAt(AX, AY: Int32; out InCloseBtn: Boolean): Int32;
var
  i: Int32;
  tx, ty, tw, th, cx, cy, cw, ch: Float64;
  tabsAreaX, tabsAreaW: Float64;
begin
  InCloseBtn := False;
  Result := -1;
  if not IsTabBarVisible() then Exit;
  if (AY < Y) or (AY > Y + FTabHeight) then Exit;

  if ScrollButtonAt(AX, AY) > 0 then Exit;

  GetTabsArea(tabsAreaX, tabsAreaW);
  if (AX < tabsAreaX) or (AX > tabsAreaX + tabsAreaW) then Exit;

  for i := 0 to FPages.Count - 1 do
  begin
    if GetTabRect(i, tx, ty, tw, th) then
    begin
      if (AX >= tx) and (AX <= tx + tw) and (AY >= ty) and (AY <= ty + th) then
      begin
        Result := i;
        if GetCloseButtonRect(i, cx, cy, cw, ch) then
        begin
          if (AX >= cx) and (AX <= cx + cw) and (AY >= cy) and (AY <= cy + ch) then
            InCloseBtn := True;
        end;
        Exit;
      end;
    end;
  end;
end;

procedure TFtNotebook.SetActiveIndex(AValue: Int32);
var
  oldIdx: Int32;
begin
  if (AValue < 0) and (FPages.Count > 0) then AValue := 0;
  if AValue >= FPages.Count then AValue := FPages.Count - 1;

  if FActiveIndex <> AValue then
  begin
    oldIdx := FActiveIndex;
    FActiveIndex := AValue;
    UpdateLayout();
    EnsureTabVisible(FActiveIndex);

    if Assigned(FOnTabChange) then
      FOnTabChange(Self, FActiveIndex, oldIdx);
  end;
end;

procedure TFtNotebook.SetTabHeight(AValue: Float64);
begin
  if AValue < 20.0 then AValue := 20.0;
  if FTabHeight <> AValue then
  begin
    FTabHeight := AValue;
    UpdateLayout();
  end;
end;

function TFtNotebook.IsTabBarVisible(): Boolean;
begin
  Result := FShowTabBar and ((not FAutoHideSingleTab) or (FPages.Count > 1));
end;

function TFtNotebook.EffectiveTabHeight(): Float64;
begin
  if IsTabBarVisible() then
    Result := FTabHeight
  else
    Result := 0.0;
end;

procedure TFtNotebook.SetShowTabBar(AValue: Boolean);
begin
  if FShowTabBar <> AValue then
  begin
    FShowTabBar := AValue;
    UpdateLayout();
  end;
end;

procedure TFtNotebook.SetAutoHideSingleTab(AValue: Boolean);
begin
  if FAutoHideSingleTab <> AValue then
  begin
    FAutoHideSingleTab := AValue;
    UpdateLayout();
  end;
end;

function TFtNotebook.AddTab(const ATitle: string; ACloseable: Boolean = False): TFtTabPage;
begin
  Result := TFtTabPage.Create(Self);
  Result.Title := ATitle;
  Result.Closeable := ACloseable;
  Result.Notebook := Self;
  FPages.Add(Result);

  if FActiveIndex < 0 then
    FActiveIndex := 0;

  UpdateLayout();
  EnsureTabVisible(FActiveIndex);
end;

procedure TFtNotebook.RemoveTab(AIndex: Int32; FreePage: Boolean = True);
var
  page: TFtTabPage;
begin
  if (AIndex < 0) or (AIndex >= FPages.Count) then Exit;
  page := TFtTabPage(FPages[AIndex]);
  FPages.Delete(AIndex);

  if FreePage then
    page := nil;

  if FActiveIndex >= FPages.Count then
    FActiveIndex := FPages.Count - 1;

  UpdateLayout();
  if FActiveIndex >= 0 then
    EnsureTabVisible(FActiveIndex);
end;

procedure TFtNotebook.Clear();
var
  i: Int32;
begin
  for i := 0 to FPages.Count - 1 do
    TFtTabPage(FPages[i]).Free();
  FPages.Clear();
  FActiveIndex := -1;
  FScrollOffset := 0.0;
  FMaxScrollOffset := 0.0;
  FScrollButtonsVisible := False;
  Invalidate();
end;

procedure TFtNotebook.DrawTabStrip(Canvas: TFtCanvas);
var
  theme: TFtTheme;
  i: Int32;
  page: TFtTabPage;
  tx, ty, tw, th, cx, cy, cw, ch: Float64;
  isActive, isHovered, isCloseHover, isClosePressed: Boolean;
  pillR, pillG, pillB, pillAlpha: Float64;
  textR, textG, textB: Float64;
  rad: Float64;
  btnState: TFtButtonState;
  textStartX, textAvailW, iconW, iconH, iconY: Float64;
  tabsAreaX, tabsAreaW: Float64;
  fitTitle: string;
  bx, by, bw, bh: Float64;

  procedure DrawScrollButton(IsLeft, CanScroll, BtnHover, BtnPress: Boolean; AX, AY, AW, AH: Float64);
  var
    bgR, bgG, bgB, bgAlpha: Float64;
    fgR, fgG, fgB, fgAlpha: Float64;
    arrowCX, arrowCY, dir: Float64;
  begin
    if CanScroll and (BtnPress or BtnHover) then
    begin
      if theme.DarkMode then
      begin
        if BtnPress then
        begin bgR := 0.28; bgG := 0.30; bgB := 0.38; bgAlpha := 0.85; end
        else
        begin bgR := 0.25; bgG := 0.26; bgB := 0.32; bgAlpha := 0.55; end;
      end
      else
      begin
        if BtnPress then
        begin bgR := 0.80; bgG := 0.83; bgB := 0.88; bgAlpha := 0.85; end
        else
        begin bgR := 0.86; bgG := 0.88; bgB := 0.93; bgAlpha := 0.55; end;
      end;
      Canvas.DrawRoundedRect(AX, AY, AW, AH, 6.0, bgR, bgG, bgB, bgAlpha);
    end;

    if theme.DarkMode then
    begin fgR := 0.85; fgG := 0.85; fgB := 0.85; end
    else
    begin fgR := 0.20; fgG := 0.25; fgB := 0.35; end;

    if CanScroll then fgAlpha := 1.0 else fgAlpha := 0.3;
    if IsLeft then dir := -1.0 else dir := 1.0;

    arrowCX := AX + AW * 0.5 - dir * 1.0;
    arrowCY := AY + AH * 0.5;
    Canvas.DrawLine(arrowCX - dir * 2.0, arrowCY - 4.5, arrowCX + dir * 2.5, arrowCY, 1.6, fgR, fgG, fgB, fgAlpha);
    Canvas.DrawLine(arrowCX + dir * 2.5, arrowCY, arrowCX - dir * 2.0, arrowCY + 4.5, 1.6, fgR, fgG, fgB, fgAlpha);
  end;

begin
  theme := FtGetTheme();
  rad := 8.0;

  UpdateScrollLimits();
  GetTabsArea(tabsAreaX, tabsAreaW);

  // Clip the tab strip to tabsArea to prevent tabs spilling into scroll buttons or window edges
  Canvas.PushClipRect(Round(tabsAreaX), Round(Y), Round(tabsAreaW), Round(FTabHeight + 2.0));
  try
    // Draw floating pill tabs (neutral pill with higher opacity when active)
    for i := 0 to FPages.Count - 1 do
    begin
      page := TFtTabPage(FPages[i]);
      if not GetTabRect(i, tx, ty, tw, th) then Continue;

      // Cull completely invisible tabs
      if (tx + tw < tabsAreaX) or (tx > tabsAreaX + tabsAreaW) then Continue;

      isActive := (i = FActiveIndex);
      isHovered := (not isActive) and (i = FHoveredIndex) and not FHoveredClose;

      // Floating pill vertical geometry centered within FTabHeight
      ty := Y + 2.0;
      th := FTabHeight - 4.0;

      if theme.DarkMode then
      begin
        pillR := 0.25; pillG := 0.26; pillB := 0.32;
        if isActive then
        begin
          pillAlpha := 1.0;
          textR := 0.98; textG := 0.98; textB := 0.99;
        end
        else if isHovered then
        begin
          pillAlpha := 0.55;
          textR := 0.90; textG := 0.90; textB := 0.90;
        end
        else
        begin
          pillAlpha := 0.0;
          textR := 0.72; textG := 0.75; textB := 0.80;
        end;
      end
      else
      begin
        pillR := 0.86; pillG := 0.88; pillB := 0.93;
        if isActive then
        begin
          pillAlpha := 1.0;
          textR := 0.08; textG := 0.10; textB := 0.15;
        end
        else if isHovered then
        begin
          pillAlpha := 0.55;
          textR := 0.12; textG := 0.14; textB := 0.18;
        end
        else
        begin
          pillAlpha := 0.0;
          textR := 0.28; textG := 0.32; textB := 0.38;
        end;
      end;

      if pillAlpha > 0.0 then
        Canvas.DrawRoundedRect(tx, ty, tw, th, rad, pillR, pillG, pillB, pillAlpha);
      if i = FDropHighlightIndex then
        Canvas.DrawRoundedRectOutline(tx, ty, tw, th, rad, 1.5,
          theme.GetAccentColor().R, theme.GetAccentColor().G, theme.GetAccentColor().B, 0.90);

      // Tab Title Text & Icon
      textStartX := tx + 12.0;
      textAvailW := tw - 24.0;
      if page.Closeable then
        textAvailW := tw - 38.0;

      if Assigned(page.Icon) and (page.Icon.Width > 0) and (page.Icon.Height > 0) then
      begin
        iconH := Min(th - 6.0, 16.0);
        iconW := (page.Icon.Width / page.Icon.Height) * iconH;
        iconY := Round(ty + (th - iconH) * 0.5);
        Canvas.DrawImageScaled(Round(textStartX), iconY, Round(iconW), Round(iconH), page.Icon, 1.0);
        textStartX := Round(textStartX + iconW + 6.0);
        textAvailW := textAvailW - (iconW + 6.0);
      end;

      if textAvailW > 0.0 then
      begin
        fitTitle := FtFitTextWithEllipsis(page.Title, Font, textAvailW);
        if (not page.Closeable) and not Assigned(page.Icon) and (fitTitle = page.Title) then
          Canvas.DrawTextCentered(Round(tx), Round(ty), Round(tw), Round(th), fitTitle, Font, textR, textG, textB)
        else
          Canvas.DrawTextLeft(textStartX, ty, textAvailW, th, fitTitle, Font, textR, textG, textB);
      end;

      // Tab Close Button
      if page.Closeable and GetCloseButtonRect(i, cx, cy, cw, ch) then
      begin
        isCloseHover := (i = FHoveredIndex) and FHoveredClose;
        isClosePressed := isCloseHover and (i = FPressedCloseIndex);
        btnState := ftbsNormal;
        if isClosePressed then
          btnState := ftbsPressed
        else if isCloseHover then
          btnState := ftbsHovered;

        TFtWindowButton.DrawWindowButton(
          Canvas,
          cx, cy, cw, ch,
          ftwbClose,
          ftwsCircle,
          btnState,
          theme.DarkMode,
          2.5
        );
      end;
    end;
  finally
    Canvas.PopClipRect();
  end;

  // Draw Scroll Navigation Buttons if overflow occurs
  if FScrollButtonsVisible then
  begin
    if GetLeftScrollButtonRect(bx, by, bw, bh) then
      DrawScrollButton(True, FScrollOffset > 1.0, FHoveredScrollButton = 1, FPressedScrollButton = 1, bx, by, bw, bh);

    if GetRightScrollButtonRect(bx, by, bw, bh) then
      DrawScrollButton(False, FScrollOffset < FMaxScrollOffset - 1.0, FHoveredScrollButton = 2, FPressedScrollButton = 2, bx, by, bw, bh);
  end;
end;

procedure TFtNotebook.Draw(Canvas: TFtCanvas);
var
  activePage: TFtTabPage;
begin
  if not Visible then Exit;

  // 1. Draw Tab Strip
  if IsTabBarVisible() then
    DrawTabStrip(Canvas);

  // 2. Draw Active Page
  activePage := GetPage(FActiveIndex);
  if Assigned(activePage) and activePage.Visible then
    activePage.Draw(Canvas);
end;

function TFtNotebook.HitTest(AX, AY: Int32): TFtWidget;
var
  activePage: TFtTabPage;
begin
  Result := nil;
  if not Visible or not Enabled then Exit;

  // Tab strip header area
  if IsTabBarVisible() and (AX >= X) and (AX <= X + Width) and (AY >= Y) and (AY <= Y + FTabHeight) then
    Exit(Self);

  // Body container area: delegate to active page
  activePage := GetPage(FActiveIndex);
  if Assigned(activePage) and activePage.Visible then
    Result := activePage.HitTest(AX, AY);

  if not Assigned(Result) and (AX >= X) and (AX <= X + Width) and (AY >= Y) and (AY <= Y + Height) then
    Result := Self;
end;

procedure TFtNotebook.MouseDown(AX, AY: Int32; AButton: Int32);
var
  idx: Int32;
  inClose: Boolean;
  btnIdx: Int32;
begin
  inherited MouseDown(AX, AY, AButton);

  if not IsTabBarVisible() then Exit;

  // Mouse wheel over tab strip
  if (AY >= Y) and (AY <= Y + FTabHeight) and (AButton in [4, 5, 6, 7]) then
  begin
    if AButton in [4, 6] then
      ScrollBy(-40.0)
    else if AButton in [5, 7] then
      ScrollBy(40.0);
    Exit;
  end;

  if AButton = 1 then
  begin
    btnIdx := ScrollButtonAt(AX, AY);
    if btnIdx > 0 then
    begin
      FPressedScrollButton := btnIdx;
      if btnIdx = 1 then
        ScrollBy(-60.0)
      else
        ScrollBy(60.0);
      Invalidate();
      Exit;
    end;

    idx := TabIndexAt(AX, AY, inClose);
    if idx >= 0 then
    begin
      if inClose then
      begin
        FPressedCloseIndex := idx;
        Invalidate();
      end
      else
      begin
        FPressedCloseIndex := -1;
        ActiveIndex := idx;
      end;
    end
    else
      FPressedCloseIndex := -1;
  end;
end;

procedure TFtNotebook.MouseUp(AX, AY: Int32; AButton: Int32);
var
  idx: Int32;
  inClose: Boolean;
  canClose: Boolean;
begin
  inherited MouseUp(AX, AY, AButton);

  if FPressedScrollButton > 0 then
  begin
    FPressedScrollButton := 0;
    Invalidate();
    Exit;
  end;

  if (AButton = 1) and (FPressedCloseIndex >= 0) then
  begin
    idx := TabIndexAt(AX, AY, inClose);
    if (idx = FPressedCloseIndex) and inClose then
    begin
      canClose := True;
      if Assigned(FOnTabClose) then
        FOnTabClose(Self, idx, canClose);
      if canClose then
        RemoveTab(idx, True);
    end;
    FPressedCloseIndex := -1;
    Invalidate();
  end;
end;

procedure TFtNotebook.MouseMove(AX, AY: Int32);
var
  oldHover, newHover: Int32;
  oldClose, newClose: Boolean;
  oldBtn, newBtn: Int32;
begin
  inherited MouseMove(AX, AY);

  oldHover := FHoveredIndex;
  oldClose := FHoveredClose;
  oldBtn := FHoveredScrollButton;

  newBtn := ScrollButtonAt(AX, AY);
  FHoveredScrollButton := newBtn;

  if newBtn > 0 then
  begin
    newHover := -1;
    newClose := False;
  end
  else
    newHover := TabIndexAt(AX, AY, newClose);

  if (oldHover <> newHover) or (oldClose <> newClose) or (oldBtn <> newBtn) then
  begin
    FHoveredIndex := newHover;
    FHoveredClose := newClose;
    Invalidate();
  end;
end;

procedure TFtNotebook.MouseLeave();
begin
  inherited MouseLeave();
  if (FHoveredIndex >= 0) or FHoveredClose or (FPressedCloseIndex >= 0) or
     (FHoveredScrollButton > 0) or (FPressedScrollButton > 0) then
  begin
    FHoveredIndex := -1;
    FHoveredClose := False;
    FPressedCloseIndex := -1;
    FHoveredScrollButton := 0;
    FPressedScrollButton := 0;
    Invalidate();
  end;
end;

procedure TFtNotebook.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
begin
  inherited KeyDown(AKeySym, AState, AChar);

  // Left Arrow ($FF51): Previous Tab
  if (AKeySym = $FF51) and (FActiveIndex > 0) then
    ActiveIndex := FActiveIndex - 1
  // Right Arrow ($FF53): Next Tab
  else if (AKeySym = $FF53) and (FActiveIndex < FPages.Count - 1) then
    ActiveIndex := FActiveIndex + 1;
end;

end.
