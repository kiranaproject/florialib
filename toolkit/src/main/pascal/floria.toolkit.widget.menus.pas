unit Floria.Toolkit.Widget.Menus;


interface

uses
  SysUtils, Classes, Generics.Collections, Floria.Canvas.CPU, Floria.Toolkit.Canvas, Floria.Font, Floria.Toolkit.Types, Floria.Toolkit.Widget, Floria.Toolkit.Theme;

type
  TFtMenuClickEvent = TNotifyEvent;

  { TFtMenuItem }
  TFtMenuItem = class
  private
    FText: string;
    FShortcut: string;
    FEnabled: Boolean;
    FChecked: Boolean;
    FCheckable: Boolean;
    FIsSeparator: Boolean;
    FSubMenu: TObject; // TFtContextMenu
    FParentMenu: TFtWidget;
    FOnClick: TNotifyEvent;
    FTag: Int64;
    procedure SetText(const AValue: string);
    procedure SetEnabled(AValue: Boolean);
    procedure SetChecked(AValue: Boolean);
  public
    X, Y, Width, Height: Int32;

    constructor Create(AParentMenu: TFtWidget); virtual;
    destructor Destroy(); override;

    procedure Click(); virtual;
    function HasSubMenu(): Boolean;

    property Text: string read FText write SetText;
    property Shortcut: string read FShortcut write FShortcut;
    property Enabled: Boolean read FEnabled write SetEnabled;
    property Checked: Boolean read FChecked write SetChecked;
    property Checkable: Boolean read FCheckable write FCheckable;
    property IsSeparator: Boolean read FIsSeparator write FIsSeparator;
    property SubMenu: TObject read FSubMenu write FSubMenu;
    property ParentMenu: TFtWidget read FParentMenu;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
    property Tag: Int64 read FTag write FTag;
  end;

  { TFtContextMenu }
  TFtContextMenu = class(TFtWidget)
  private
    FPopupWindow: TFtWidget;
    FOwnerWidget: TFtWidget;
    FParentMainMenu: TObject; // TFtMainMenu
    FItems: TList<TFtMenuItem>;
    FActiveSubMenu: TFtContextMenu;
    FParentContextMenu: TFtContextMenu;
    FParentMenuItem: TFtMenuItem;
    FHoverIndex: Int32;
    FPressedIndex: Int32;
    FIsOpen: Boolean;
    FItemHeight: Int32;
    FMinWidth: Int32;
    FCornerRadius: Float64;
  public
    constructor Create(AParent: TFtWidget);
    destructor Destroy(); override;

    function AddItem(const ACaption: string; AOnClick: TNotifyEvent = nil): TFtMenuItem;
    function AddCheckItem(const ACaption: string; AChecked: Boolean; AOnClick: TNotifyEvent = nil): TFtMenuItem;
    function AddSeparator(): TFtMenuItem;
    function AddSubMenu(const ACaption: string; ASubMenu: TFtContextMenu): TFtMenuItem;
    function ItemCount(): Int32;
    function GetItem(AIndex: Int32): TFtMenuItem;
    procedure Clear();

    procedure RecalcLayout();
    procedure Popup(AX, AY: Int32);
    procedure Show(AX, AY: Int32); reintroduce; overload;
    procedure Close();
    procedure DismissAll();

    procedure Draw(Canvas: TFtCanvas); override;
    procedure DrawCascade(Canvas: TFtCanvas);
    function HitTest(AX, AY: Int32): TFtWidget; override;
    function HitTestCascade(AX, AY: Int32; out HitPopup: TFtContextMenu; out HitItem: TFtMenuItem): Boolean;
    function ItemAt(AX, AY: Int32): Int32;

    procedure MouseMove(AX, AY: Int32); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure Click(); override;

    procedure SelectNext();
    procedure SelectPrev();
    procedure ActivateSelected();

    property PopupWindow: TFtWidget read FPopupWindow;
    property ParentMainMenu: TObject read FParentMainMenu write FParentMainMenu;
    property Items: TList<TFtMenuItem> read FItems;
    property IsOpen: Boolean read FIsOpen;
    property ActiveSubMenu: TFtContextMenu read FActiveSubMenu;
    property ParentPopupMenu: TFtContextMenu read FParentContextMenu;
    property ParentMenuItem: TFtMenuItem read FParentMenuItem;
    property HoverIndex: Int32 read FHoverIndex write FHoverIndex;
    property ItemHeight: Int32 read FItemHeight write FItemHeight;
    property MinWidth: Int32 read FMinWidth write FMinWidth;
    property CornerRadius: Float64 read FCornerRadius write FCornerRadius;
    property OwnerWidget: TFtWidget read FOwnerWidget write FOwnerWidget;
  end;

  { TFtMainMenu }
  TFtMainMenu = class(TFtWidget)
  private
    FItems: TList<TFtMenuItem>;
    FHoverIndex: Int32;
    FActiveIndex: Int32;
  public
    constructor Create(AParent: TFtWidget);
    destructor Destroy(); override;

    function AddMenu(const ACaption: string): TFtContextMenu;
    function AddItem(const ACaption: string; ASubMenu: TFtContextMenu): TFtMenuItem;
    function ItemCount(): Int32;
    function GetItem(AIndex: Int32): TFtMenuItem;
    procedure Clear();

    procedure RecalcLayout();
    procedure OpenMenuAt(AIndex: Int32; ASelectFirst: Boolean = False);
    procedure OpenNextMenu(ASelectFirst: Boolean = True);
    procedure OpenPrevMenu(ASelectFirst: Boolean = True);
    procedure CloseMenu();

    procedure SetBounds(AX, AY, AW, AH: Int32); override;
    procedure Draw(Canvas: TFtCanvas); override;
    function HitTest(AX, AY: Int32): TFtWidget; override;
    function ItemAt(AX, AY: Int32): Int32;

    procedure MouseMove(AX, AY: Int32); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure MouseLeave(); override;

    property Items: TList<TFtMenuItem> read FItems;
    property HoverIndex: Int32 read FHoverIndex;
    property ActiveIndex: Int32 read FActiveIndex;
  end;

implementation

uses
  Floria.Geometry, Floria.Toolkit.Window;

{ TFtMenuItem }

constructor TFtMenuItem.Create(AParentMenu: TFtWidget);
begin
  inherited Create();
  FParentMenu := AParentMenu;
  FText := '';
  FShortcut := '';
  FEnabled := True;
  FChecked := False;
  FCheckable := False;
  FIsSeparator := False;
  FSubMenu := nil;
  FOnClick := nil;
  FTag := 0;
  X := 0;
  Y := 0;
  Width := 0;
  Height := 0;
end;

destructor TFtMenuItem.Destroy();
begin
  if Assigned(FSubMenu) then
  begin
    FSubMenu := nil;
    FSubMenu := nil;
  end;
  inherited Destroy();
end;

procedure TFtMenuItem.SetText(const AValue: string);
begin
  FText := AValue;
  if FText = '-' then
    FIsSeparator := True;
end;

procedure TFtMenuItem.SetEnabled(AValue: Boolean);
begin
  if FEnabled <> AValue then
  begin
    FEnabled := AValue;
    if Assigned(FParentMenu) then
      FParentMenu.Invalidate();
  end;
end;

procedure TFtMenuItem.SetChecked(AValue: Boolean);
begin
  if FChecked <> AValue then
  begin
    FChecked := AValue;
    FCheckable := True;
    if Assigned(FParentMenu) then
      FParentMenu.Invalidate();
  end;
end;

function TFtMenuItem.HasSubMenu(): Boolean;
begin
  Result := Assigned(FSubMenu) and (TFtContextMenu(FSubMenu).ItemCount() > 0);
end;

procedure TFtMenuItem.Click();
begin
  if not FEnabled or FIsSeparator then Exit;

  if FCheckable then
    FChecked := not FChecked;

  if Assigned(FOnClick) then
    FOnClick(Self);
end;

{ TFtContextMenu }

constructor TFtContextMenu.Create(AParent: TFtWidget);
var
  popWin: TFtCustomWindow;
begin
  inherited Create(nil);
  FOwnerWidget := AParent;
  FParentMainMenu := nil;
  FItems := TList<TFtMenuItem>.Create();
  FActiveSubMenu := nil;
  FParentContextMenu := nil;
  FParentMenuItem := nil;
  FHoverIndex := -1;
  FPressedIndex := -1;
  FIsOpen := False;
  FItemHeight := 28;
  FMinWidth := 160;
  FCornerRadius := 0.0;

  { Create native borderless popup window }
  popWin := FtCreateWindow(FMinWidth, 50, '', ftwtPopupMenu);
  popWin.Borderless := True;
  popWin.SkipTaskbar := True;
  popWin.Visible := False;
  // Render popup menus on the software path, deliberately (WM-29). A menu is a
  // short-lived override-redirect window that is created and destroyed far more
  // often than any other window. On the EGL path its teardown (CleanupGLPipeline
  // + eglDestroySurface/eglDestroyContext) corrupts the redirected storage of the
  // OTHER EGL windows in the same process — measurably, destroying a task's
  // context menu blanks the shellsama bottom panel under any compositor. Menus
  // are small and drawn once per open, so software rendering is free.
  popWin.SetHardwareAccelerated(False);
  FPopupWindow := popWin;

  Self.X := 0;
  Self.Y := 0;
  Self.Parent := popWin;
  popWin.Children.Add(Self);
  Visible := False;
end;

destructor TFtContextMenu.Destroy();
var
  idx: Int32;
begin
  if Assigned(FParentMenuItem) and (FParentMenuItem.FSubMenu = Self) then
  begin
    FParentMenuItem.FSubMenu := nil;
    FParentMenuItem := nil;
  end;
  if FIsOpen then DismissAll();
  Clear();
  FItems := nil;
  if Assigned(FPopupWindow) then
  begin
    idx := FPopupWindow.Children.IndexOf(Self);
    if idx >= 0 then
      FPopupWindow.Children.Delete(idx);
    Self.Parent := nil;
    FPopupWindow := nil;
    FPopupWindow := nil;
  end;
  inherited Destroy();
end;

function TFtContextMenu.AddItem(const ACaption: string; AOnClick: TNotifyEvent): TFtMenuItem;
var
  item: TFtMenuItem;
begin
  item := TFtMenuItem.Create(Self);
  item.Text := ACaption;
  item.OnClick := AOnClick;
  FItems.Add(item);
  Result := item;
end;

function TFtContextMenu.AddCheckItem(const ACaption: string; AChecked: Boolean; AOnClick: TNotifyEvent): TFtMenuItem;
var
  item: TFtMenuItem;
begin
  item := TFtMenuItem.Create(Self);
  item.Text := ACaption;
  item.Checkable := True;
  item.Checked := AChecked;
  item.OnClick := AOnClick;
  FItems.Add(item);
  Result := item;
end;

function TFtContextMenu.AddSeparator(): TFtMenuItem;
var
  item: TFtMenuItem;
begin
  item := TFtMenuItem.Create(Self);
  item.Text := '-';
  item.IsSeparator := True;
  FItems.Add(item);
  Result := item;
end;

function TFtContextMenu.AddSubMenu(const ACaption: string; ASubMenu: TFtContextMenu): TFtMenuItem;
var
  item: TFtMenuItem;
begin
  item := TFtMenuItem.Create(Self);
  item.Text := ACaption;
  item.SubMenu := ASubMenu;
  if Assigned(ASubMenu) then
  begin
    ASubMenu.FParentContextMenu := Self;
    ASubMenu.FParentMenuItem := item;
  end;
  FItems.Add(item);
  Result := item;
end;

function TFtContextMenu.ItemCount(): Int32;
begin
  Result := FItems.Count;
end;

function TFtContextMenu.GetItem(AIndex: Int32): TFtMenuItem;
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
    Result := TFtMenuItem(FItems[AIndex])
  else
    Result := nil;
end;

procedure TFtContextMenu.Clear();
begin
  Close();
  FItems.Clear();
end;

procedure TFtContextMenu.RecalcLayout();
var
  I: Int32;
  item: TFtMenuItem;
  fnt: TFtFont;
  maxCapW, maxShortW, curCapW, curShortW: Float64;
  hasSub: Boolean;
  calcW: Float64;
  curY: Int32;
  effItemH: Int32;
begin
  fnt := GetFont();
  maxCapW := 0.0;
  maxShortW := 0.0;
  hasSub := False;

  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    if item.IsSeparator then Continue;

    if item.HasSubMenu() then
      hasSub := True;

    if Assigned(fnt) then
    begin
      curCapW := fnt.GetTextWidth(item.Text);
      if curCapW > maxCapW then maxCapW := curCapW;

      if item.Shortcut <> '' then
      begin
        curShortW := fnt.GetTextWidth(item.Shortcut);
        if curShortW > maxShortW then maxShortW := curShortW;
      end;
    end;
  end;

  effItemH := FItemHeight;
  if Assigned(fnt) and (Round(fnt.Size + 14) > effItemH) then
    effItemH := Round(fnt.Size + 14);

  calcW := 32.0 + maxCapW; // left check/padding + text
  if maxShortW > 0.0 then
    calcW := calcW + 24.0 + maxShortW;
  if hasSub then
    calcW := calcW + 20.0
  else
    calcW := calcW + 12.0;

  if calcW < FMinWidth then
    calcW := FMinWidth;

  Width := Round(calcW);

  curY := 2;
  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    item.X := 1;
    item.Width := Width - 2;
    item.Y := curY;
    if item.IsSeparator then
      item.Height := 8
    else
      item.Height := effItemH;
    curY := curY + item.Height;
  end;

  Height := curY + 2;

  if Assigned(FPopupWindow) then
  begin
    Self.Width := Width;
    Self.Height := Height;
    TFtCustomWindow(FPopupWindow).Resize(Width, Height);
  end;
end;

procedure TFtContextMenu.Popup(AX, AY: Int32);
var
  popWin: TFtCustomWindow;
  screenW, screenH: Int32;
begin
  RecalcLayout();

  popWin := TFtCustomWindow(FPopupWindow);
  if Assigned(popWin) then
  begin
    screenW := popWin.ScreenWidth;
    screenH := popWin.ScreenHeight;

    if AX + Width > screenW then
      AX := screenW - Width - 2;
    if AY + Height > screenH then
      AY := screenH - Height - 2;
    if AX < 0 then AX := 0;
    if AY < 0 then AY := 0;

    popWin.SetPosition(AX, AY);
    popWin.Show();
  end;

  X := 0;
  Y := 0;
  FIsOpen := True;
  Visible := True;
  FHoverIndex := -1;
  FPressedIndex := -1;

  if not Assigned(FParentContextMenu) then
  begin
    GGrabbedPopup := Self;
    if Assigned(popWin) then
      FtGrabMenuInput(popWin);
  end;

  if Assigned(popWin) then
    popWin.Repaint();
end;

procedure TFtContextMenu.Show(AX, AY: Int32);
begin
  Popup(AX, AY);
end;

procedure TFtContextMenu.Close();
var
  popWin: TFtCustomWindow;
begin
  if not FIsOpen then Exit;
  if Assigned(FActiveSubMenu) then
  begin
    FActiveSubMenu.Close();
    FActiveSubMenu := nil;
  end;
  FIsOpen := False;
  Visible := False;
  FHoverIndex := -1;
  FPressedIndex := -1;
  popWin := TFtCustomWindow(FPopupWindow);
  if Assigned(popWin) then
    popWin.Hide();
end;

procedure TFtContextMenu.DismissAll();
var
  rootPop: TFtContextMenu;
  popWin: TFtCustomWindow;
begin
  rootPop := Self;
  while Assigned(rootPop.FParentContextMenu) do
    rootPop := rootPop.FParentContextMenu;

  if GGrabbedPopup = rootPop then
  begin
    popWin := TFtCustomWindow(rootPop.FPopupWindow);
    if Assigned(popWin) then
      FtUngrabMenuInput(popWin);
    GGrabbedPopup := nil;
  end;

  rootPop.Close();

  if Assigned(rootPop.FParentMainMenu) then
    TFtMainMenu(rootPop.FParentMainMenu).CloseMenu();
end;

procedure TFtContextMenu.Draw(Canvas: TFtCanvas);
var
  I: Int32;
  item: TFtMenuItem;
  fnt: TFtFont;
begin
  if not FIsOpen or not Visible then Exit;

  { Flat rectangular plate (rounded corners & shadows handled natively by X11 compositor) }
  FtGetTheme().DrawPopupMenuPlate(Canvas, 0, 0, Width, Height, 0.0);

  fnt := GetFont();

  { Draw items }
  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    if item.IsSeparator then
      FtGetTheme().DrawMenuSeparator(Canvas, item.X, item.Y, item.Width)
    else
      FtGetTheme().DrawPopupMenuItem(Canvas, item.X, item.Y, item.Width, item.Height,
                                     item.Text, item.Shortcut, fnt,
                                     (FHoverIndex = I), item.Enabled, item.Checked, item.HasSubMenu());
  end;
end;

procedure TFtContextMenu.DrawCascade(Canvas: TFtCanvas);
begin
  if not FIsOpen then Exit;
  Self.Draw(Canvas);
end;

function TFtContextMenu.HitTest(AX, AY: Int32): TFtWidget;
begin
  Result := nil;
  if not FIsOpen or not Visible then Exit;
  if (AX >= 0) and (AX < Width) and (AY >= 0) and (AY < Height) then
    Result := Self;
end;

function TFtContextMenu.HitTestCascade(AX, AY: Int32; out HitPopup: TFtContextMenu; out HitItem: TFtMenuItem): Boolean;
begin
  HitPopup := nil;
  HitItem := nil;
  Result := False;
end;

function TFtContextMenu.ItemAt(AX, AY: Int32): Int32;
var
  I: Int32;
  item: TFtMenuItem;
begin
  Result := -1;
  if not FIsOpen then Exit;
  if (AX < 0) or (AX >= Width) or (AY < 0) or (AY >= Height) then
    Exit;

  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    if (AY >= item.Y) and (AY < item.Y + item.Height) then
      Exit(I);
  end;
end;

procedure TFtContextMenu.MouseMove(AX, AY: Int32);
var
  newIdx: Int32;
  item: TFtMenuItem;
  subX, subY: Int32;
  popWin: TFtCustomWindow;
  screenNum, screenW: Int32;
begin
  newIdx := ItemAt(AX, AY);

  if (newIdx >= 0) and TFtMenuItem(FItems[newIdx]).IsSeparator then
    newIdx := -1;

  if newIdx <> FHoverIndex then
  begin
    FHoverIndex := newIdx;

    if FHoverIndex >= 0 then
    begin
      item := TFtMenuItem(FItems[FHoverIndex]);
      if item.Enabled and item.HasSubMenu() then
      begin
        if FActiveSubMenu <> TFtContextMenu(item.SubMenu) then
        begin
          if Assigned(FActiveSubMenu) then
            FActiveSubMenu.Close();
          FActiveSubMenu := TFtContextMenu(item.SubMenu);
          FActiveSubMenu.FParentContextMenu := Self;
          FActiveSubMenu.FParentMenuItem := item;
          FActiveSubMenu.RecalcLayout();

          popWin := TFtCustomWindow(FPopupWindow);
          subX := popWin.X + Width - 2;
          subY := popWin.Y + item.Y - 2;

          screenW := popWin.ScreenWidth;
          if subX + FActiveSubMenu.Width > screenW then
            subX := popWin.X - FActiveSubMenu.Width + 2;

          FActiveSubMenu.Popup(subX, subY);
        end;
      end
      else
      begin
        if Assigned(FActiveSubMenu) then
        begin
          FActiveSubMenu.Close();
          FActiveSubMenu := nil;
        end;
      end;
    end
    else
    begin
      if Assigned(FActiveSubMenu) then
      begin
        FActiveSubMenu.Close();
        FActiveSubMenu := nil;
      end;
    end;

    if Assigned(FPopupWindow) then
      TFtCustomWindow(FPopupWindow).Repaint();
  end;
end;

procedure TFtContextMenu.MouseDown(AX, AY: Int32; AButton: Int32);
var
  idx: Int32;
begin
  if AButton = 1 then
  begin
    idx := ItemAt(AX, AY);
    if (idx >= 0) and not TFtMenuItem(FItems[idx]).IsSeparator and TFtMenuItem(FItems[idx]).Enabled then
    begin
      FPressedIndex := idx;
      FHoverIndex := idx;
      if Assigned(FPopupWindow) then
        TFtCustomWindow(FPopupWindow).Repaint();
    end;
  end;
end;

procedure TFtContextMenu.MouseUp(AX, AY: Int32; AButton: Int32);
var
  idx: Int32;
  item: TFtMenuItem;
begin
  if (AButton = 1) and (FPressedIndex >= 0) then
  begin
    idx := ItemAt(AX, AY);
    if idx = FPressedIndex then
    begin
      item := TFtMenuItem(FItems[idx]);
      if item.Enabled and not item.IsSeparator then
      begin
        if not item.HasSubMenu() then
        begin
          DismissAll();
          item.Click();
        end;
      end;
    end;
    FPressedIndex := -1;
    if Assigned(FPopupWindow) then
      TFtCustomWindow(FPopupWindow).Repaint();
  end;
end;

procedure TFtContextMenu.Click();
begin
  { Click dispatch handled through MouseUp or KeyPress }
end;

procedure TFtContextMenu.SelectNext();
var
  step, idx, cnt: Int32;
  item: TFtMenuItem;
begin
  cnt := FItems.Count;
  if cnt = 0 then Exit;
  idx := FHoverIndex;
  for step := 1 to cnt do
  begin
    idx := (idx + 1) mod cnt;
    item := TFtMenuItem(FItems[idx]);
    if item.Enabled and not item.IsSeparator then
    begin
      FHoverIndex := idx;
      if Assigned(FPopupWindow) then
        TFtCustomWindow(FPopupWindow).Repaint();
      Exit;
    end;
  end;
end;

procedure TFtContextMenu.SelectPrev();
var
  step, idx, cnt: Int32;
  item: TFtMenuItem;
begin
  cnt := FItems.Count;
  if cnt = 0 then Exit;
  idx := FHoverIndex;
  if idx < 0 then idx := 0;
  for step := 1 to cnt do
  begin
    idx := (idx - 1 + cnt) mod cnt;
    item := TFtMenuItem(FItems[idx]);
    if item.Enabled and not item.IsSeparator then
    begin
      FHoverIndex := idx;
      if Assigned(FPopupWindow) then
        TFtCustomWindow(FPopupWindow).Repaint();
      Exit;
    end;
  end;
end;

procedure TFtContextMenu.ActivateSelected();
var
  item: TFtMenuItem;
begin
  if (FHoverIndex >= 0) and (FHoverIndex < FItems.Count) then
  begin
    item := TFtMenuItem(FItems[FHoverIndex]);
    if item.Enabled and not item.IsSeparator then
    begin
      if item.HasSubMenu() then
      begin
        MouseMove(item.X + 10, item.Y + 4);
        if Assigned(FActiveSubMenu) then
          FActiveSubMenu.SelectNext();
      end
      else
      begin
        DismissAll();
        item.Click();
      end;
    end;
  end;
end;

{ TFtMainMenu }

constructor TFtMainMenu.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FItems := TList<TFtMenuItem>.Create();
  FHoverIndex := -1;
  FActiveIndex := -1;
  X := 0;
  Y := 0;
  if Assigned(AParent) then
  begin
    Width := AParent.Width;
    if AParent is TFtCustomWindow then
      TFtCustomWindow(AParent).MainMenu := Self;
  end
  else
    Width := 800;
  Height := 28;
  Visible := True;
end;

destructor TFtMainMenu.Destroy();
begin
  CloseMenu();
  FItems.Clear();
  FItems := nil;
  inherited Destroy();
end;

function TFtMainMenu.AddMenu(const ACaption: string): TFtContextMenu;
var
  pop: TFtContextMenu;
  item: TFtMenuItem;
begin
  pop := TFtContextMenu.Create(Self);
  pop.ParentMainMenu := Self;
  item := TFtMenuItem.Create(Self);
  item.Text := ACaption;
  item.SubMenu := pop;
  pop.FParentMenuItem := item;
  FItems.Add(item);
  RecalcLayout();
  Result := pop;
end;

function TFtMainMenu.AddItem(const ACaption: string; ASubMenu: TFtContextMenu): TFtMenuItem;
var
  item: TFtMenuItem;
begin
  item := TFtMenuItem.Create(Self);
  item.Text := ACaption;
  item.SubMenu := ASubMenu;
  if Assigned(ASubMenu) then
  begin
    ASubMenu.FParentMenuItem := item;
    ASubMenu.ParentMainMenu := Self;
  end;
  FItems.Add(item);
  RecalcLayout();
  Result := item;
end;

function TFtMainMenu.ItemCount(): Int32;
begin
  Result := FItems.Count;
end;

function TFtMainMenu.GetItem(AIndex: Int32): TFtMenuItem;
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
    Result := TFtMenuItem(FItems[AIndex])
  else
    Result := nil;
end;

procedure TFtMainMenu.Clear();
var
  I: Int32;
begin
  CloseMenu();
  for I := 0 to FItems.Count - 1 do
    TFtMenuItem(FItems[I]).Free();
  FItems.Clear();
end;

procedure TFtMainMenu.RecalcLayout();
var
  I: Int32;
  item: TFtMenuItem;
  fnt: TFtFont;
  curX: Int32;
  tw: Float64;
begin
  fnt := GetFont();
  curX := 0;

  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    if Assigned(fnt) then
      tw := fnt.GetTextWidth(item.Text)
    else
      tw := Length(item.Text) * 8.0;

    item.X := curX;
    item.Y := 0;
    item.Width := Round(tw) + 20;
    item.Height := Height - 1;
    curX := curX + item.Width;
  end;
end;

procedure TFtMainMenu.OpenMenuAt(AIndex: Int32; ASelectFirst: Boolean = False);
var
  item: TFtMenuItem;
  rootWin: TFtWidget;
  pt: TPoint;
begin
  if (AIndex < 0) or (AIndex >= FItems.Count) then Exit;

  if FActiveIndex >= 0 then
    CloseMenu();

  FActiveIndex := AIndex;
  FHoverIndex := AIndex;
  item := TFtMenuItem(FItems[AIndex]);
  if Assigned(item.SubMenu) then
  begin
    TFtContextMenu(item.SubMenu).ParentMainMenu := Self;
    rootWin := GetRootWidget();
    if Assigned(rootWin) and (rootWin is TFtCustomWindow) then
      pt := TFtCustomWindow(rootWin).ClientToScreen(X + item.X, Y + Height)
    else
    begin
      pt.X := X + item.X;
      pt.Y := Y + Height;
    end;
    TFtContextMenu(item.SubMenu).Popup(pt.X, pt.Y);
    if ASelectFirst then
      TFtContextMenu(item.SubMenu).SelectNext();
  end;
  Invalidate();
end;

procedure TFtMainMenu.OpenNextMenu(ASelectFirst: Boolean = True);
var
  cnt, step, idx: Int32;
  item: TFtMenuItem;
begin
  cnt := FItems.Count;
  if cnt <= 1 then Exit;
  idx := FActiveIndex;
  if idx < 0 then idx := 0;
  for step := 1 to cnt do
  begin
    idx := (idx + 1) mod cnt;
    item := TFtMenuItem(FItems[idx]);
    if Assigned(item) and item.Enabled and not item.IsSeparator and Assigned(item.SubMenu) then
    begin
      OpenMenuAt(idx, ASelectFirst);
      Exit;
    end;
  end;
end;

procedure TFtMainMenu.OpenPrevMenu(ASelectFirst: Boolean = True);
var
  cnt, step, idx: Int32;
  item: TFtMenuItem;
begin
  cnt := FItems.Count;
  if cnt <= 1 then Exit;
  idx := FActiveIndex;
  if idx < 0 then idx := 0;
  for step := 1 to cnt do
  begin
    idx := (idx - 1 + cnt) mod cnt;
    item := TFtMenuItem(FItems[idx]);
    if Assigned(item) and item.Enabled and not item.IsSeparator and Assigned(item.SubMenu) then
    begin
      OpenMenuAt(idx, ASelectFirst);
      Exit;
    end;
  end;
end;

procedure TFtMainMenu.CloseMenu();
var
  item: TFtMenuItem;
  rootPop: TFtContextMenu;
  popWin: TFtCustomWindow;
begin
  if FActiveIndex >= 0 then
  begin
    item := TFtMenuItem(FItems[FActiveIndex]);
    if Assigned(item.SubMenu) then
    begin
      rootPop := TFtContextMenu(item.SubMenu);
      while Assigned(rootPop.FParentContextMenu) do
        rootPop := rootPop.FParentContextMenu;

      if GGrabbedPopup = rootPop then
      begin
        popWin := TFtCustomWindow(rootPop.FPopupWindow);
        if Assigned(popWin) then
          FtUngrabMenuInput(popWin);
        GGrabbedPopup := nil;
      end;
      TFtContextMenu(item.SubMenu).Close();
    end;
    FActiveIndex := -1;
    FHoverIndex := -1;
    Invalidate();
  end
  else if FHoverIndex >= 0 then
  begin
    FHoverIndex := -1;
    Invalidate();
  end;
end;

procedure TFtMainMenu.SetBounds(AX, AY, AW, AH: Int32);
begin
  inherited SetBounds(AX, AY, AW, AH);
  RecalcLayout();
end;

procedure TFtMainMenu.Draw(Canvas: TFtCanvas);
var
  I: Int32;
  item: TFtMenuItem;
  fnt: TFtFont;
begin
  if not Visible then Exit;

  { Draw menu bar plate background }
  FtGetTheme().DrawMenuBar(Canvas, X, Y, Width, Height);

  fnt := GetFont();

  { Draw top level items }
  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    FtGetTheme().DrawMenuBarItem(Canvas, X + item.X, Y + item.Y, item.Width, item.Height,
                                 item.Text, fnt,
                                 (FHoverIndex = I), (FActiveIndex = I));
  end;
end;

function TFtMainMenu.HitTest(AX, AY: Int32): TFtWidget;
begin
  Result := nil;
  if not Visible then Exit;

  if (AX >= X) and (AX < X + Width) and (AY >= Y) and (AY < Y + Height) then
    Result := Self;
end;

function TFtMainMenu.ItemAt(AX, AY: Int32): Int32;
var
  relX, relY: Int32;
  I: Int32;
  item: TFtMenuItem;
begin
  Result := -1;
  relX := AX - X;
  relY := AY - Y;
  if (relY < 0) or (relY >= Height) then Exit;

  for I := 0 to FItems.Count - 1 do
  begin
    item := TFtMenuItem(FItems[I]);
    if (relX >= item.X) and (relX < item.X + item.Width) then
      Exit(I);
  end;
end;

procedure TFtMainMenu.MouseMove(AX, AY: Int32);
var
  newIdx: Int32;
begin
  newIdx := ItemAt(AX, AY);

  if FActiveIndex >= 0 then
  begin
    { Dropdown already open: hovering over another top-level switches immediately }
    if (newIdx >= 0) and (newIdx <> FActiveIndex) then
      OpenMenuAt(newIdx, False);
  end
  else
  begin
    if newIdx <> FHoverIndex then
    begin
      FHoverIndex := newIdx;
      Invalidate();
    end;
  end;
end;

procedure TFtMainMenu.MouseDown(AX, AY: Int32; AButton: Int32);
var
  idx: Int32;
begin
  if AButton = 1 then
  begin
    idx := ItemAt(AX, AY);
    if idx >= 0 then
    begin
      if idx = FActiveIndex then
        { Clicking the already open dropdown closes it }
        CloseMenu()
      else
        OpenMenuAt(idx, False);
    end;
  end;
end;

procedure TFtMainMenu.MouseUp(AX, AY: Int32; AButton: Int32);
begin
end;

procedure TFtMainMenu.MouseLeave();
begin
  if FActiveIndex < 0 then
  begin
    FHoverIndex := -1;
    Invalidate();
  end;
end;

end.
