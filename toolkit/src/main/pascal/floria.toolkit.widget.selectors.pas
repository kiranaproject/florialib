unit Floria.Toolkit.Widget.Selectors;


interface

uses
  SysUtils, Classes, Math, Floria.Geometry, Floria.Toolkit.Canvas, Floria.Toolkit.Types, Floria.Font, Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.CSS,
  Floria.Toolkit.Widget.Menus, Floria.Toolkit.Window;

type
  TFtCheckChangeEvent    = procedure(Sender: TObject; Checked: Boolean) of object;
  TFtRadioChangeEvent    = procedure(Sender: TObject; Checked: Boolean) of object;
  TFtComboChangeEvent    = procedure(Sender: TObject; SelectedIndex: Int32; const Text: string) of object;
  TFtSegmentSelectEvent  = procedure(Sender: TObject; SelectedIndex: Int32; const Text: string) of object;

  TFtSegmentItem = record
    Text: string;
    Icon: string;
    Enabled: Boolean;
  end;

  { TFtCheckBox }
  TFtCheckBox = class(TFtWidget)
  private
    FChecked: Boolean;
    FState: TFtButtonState;
    FIsMouseDown: Boolean;
    FCornerRadius: Float64;
    FText: string;
    FOnChange: TFtCheckChangeEvent;
    procedure SetChecked(AValue: Boolean);
    procedure SetText(const AValue: string);
    procedure SetCornerRadius(AValue: Float64);
  public
    constructor Create(AParent: TFtWidget);
    constructor CreateBoundsWithCaption(AParent: TFtWidget; AX, AY, AW, AH: Int32; const ACaption: string = '');

    procedure SetEnabled(AValue: Boolean); override;
    procedure Draw(Canvas: TFtCanvas); override;
    procedure Click(); override;
    procedure MouseEnter(); override;
    procedure MouseLeave(); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;

    procedure Toggle();
    function GetElementType(): string; override;
    function GetStatePseudoClass(): string; override;
    function GetEffectiveHint(): string; override;
    function GetPreferredWidth(): Int32; override;
    function GetPreferredHeight(): Int32; override;

    property Checked: Boolean read FChecked write SetChecked;
    property Text: string read FText write SetText;
    property State: TFtButtonState read FState;
    property CornerRadius: Float64 read FCornerRadius write SetCornerRadius;
    property OnChange: TFtCheckChangeEvent read FOnChange write FOnChange;
  end;

  { TFtRadioButton }
  TFtRadioButton = class(TFtWidget)
  private
    FChecked: Boolean;
    FState: TFtButtonState;
    FIsMouseDown: Boolean;
    FGroupId: Int32;
    FText: string;
    FOnChange: TFtRadioChangeEvent;
    procedure SetChecked(AValue: Boolean);
    procedure SetText(const AValue: string);
    procedure SetGroupId(AValue: Int32);
    procedure UncheckOthersInGroup();
  public
    constructor Create(AParent: TFtWidget);
    constructor CreateBoundsWithGroup(AParent: TFtWidget; AX, AY, AW, AH: Int32; const ACaption: string = ''; AGroupId: Int32 = 0);

    procedure SetEnabled(AValue: Boolean); override;
    procedure Draw(Canvas: TFtCanvas); override;
    procedure Click(); override;
    procedure MouseEnter(); override;
    procedure MouseLeave(); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;

    function GetElementType(): string; override;
    function GetStatePseudoClass(): string; override;
    function GetEffectiveHint(): string; override;

    property Checked: Boolean read FChecked write SetChecked;
    property Text: string read FText write SetText;
    property GroupId: Int32 read FGroupId write SetGroupId;
    property State: TFtButtonState read FState;
    property OnChange: TFtRadioChangeEvent read FOnChange write FOnChange;
  end;

  { TFtComboBox }
  TFtComboBox = class(TFtWidget)
  private
    FItems: TStringList;
    FSelectedIndex: Int32;
    FText: string;
    FPlaceholder: string;
    FEditable: Boolean;
    FState: TFtButtonState;
    FIsMouseDown: Boolean;
    FCornerRadius: Float64;
    FPopupMenu: TFtContextMenu;
    FOnChange: TFtComboChangeEvent;
    procedure SetSelectedIndex(AValue: Int32);
    procedure SetText(const AValue: string);
    procedure SetPlaceholder(const AValue: string);
    procedure SetCornerRadius(AValue: Float64);
    procedure RebuildPopupMenu();
    procedure HandleItemClick(Sender: TObject);
  public
    constructor Create(AParent: TFtWidget);
    constructor CreateBounds(AParent: TFtWidget; AX, AY, AW, AH: Int32);
    destructor Destroy(); override;

    procedure Draw(Canvas: TFtCanvas); override;
    procedure Click(); override;
    procedure MouseEnter(); override;
    procedure MouseLeave(); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;

    function AddItem(const AItem: string): Int32;
    procedure Clear();
    function GetItem(AIndex: Int32): string;
    function GetItemCount(): Int32;
    procedure Popup();

    function GetElementType(): string; override;
    function GetStatePseudoClass(): string; override;

    property Items: TStringList read FItems;
    property SelectedIndex: Int32 read FSelectedIndex write SetSelectedIndex;
    property Text: string read FText write SetText;
    property Placeholder: string read FPlaceholder write SetPlaceholder;
    property Editable: Boolean read FEditable write FEditable;
    property CornerRadius: Float64 read FCornerRadius write SetCornerRadius;
    property OnChange: TFtComboChangeEvent read FOnChange write FOnChange;
  end;

  { TFtSegmentedControl — multi-segment option and view switcher }
  TFtSegmentedControl = class(TFtWidget)
  private
    FSegments: array of TFtSegmentItem;
    FSelectedIndex: Int32;
    FHoverIndex: Int32;
    FPressedIndex: Int32;
    FIsMouseDown: Boolean;
    FCornerRadius: Float64;
    FAttachedNotebook: TFtWidget;
    FOnSelect: TFtSegmentSelectEvent;

    procedure SetSelectedIndex(AValue: Int32);
    procedure SetCornerRadius(AValue: Float64);
    function  GetSegmentCount(): Int32;
    function  GetItemsText(): string;
    procedure SetItemsText(const AValue: string);
    function  GetSelectedText(): string;
    procedure DoSelect(AIndex: Int32);
  public
    constructor Create(AParent: TFtWidget);
    constructor CreateBounds(AParent: TFtWidget; AX, AY, AW, AH: Int32);
    destructor Destroy(); override;

    function  AddSegment(const AText: string; const AIcon: string = ''): Int32;
    procedure SetSegment(AIndex: Int32; const AText: string; const AIcon: string = '');
    procedure InsertSegment(AIndex: Int32; const AText: string; const AIcon: string = '');
    procedure RemoveSegment(AIndex: Int32);
    procedure ClearSegments();
    procedure Clear();

    function  GetSegmentText(AIndex: Int32): string;
    procedure SetSegmentText(AIndex: Int32; const AText: string);
    function  GetSegmentIcon(AIndex: Int32): string;
    procedure SetSegmentIcon(AIndex: Int32; const AIcon: string);
    function  GetSegmentEnabled(AIndex: Int32): Boolean;
    procedure SetSegmentEnabled(AIndex: Int32; AEnabled: Boolean);

    function  HitTestSegment(AX, AY: Int32): Int32;
    function  GetSegmentRect(AIndex: Int32; out RX, RY, RW, RH: Float64): Boolean;
    procedure AttachToNotebook(ANotebook: TFtWidget);

    procedure Draw(Canvas: TFtCanvas); override;
    procedure MouseEnter(); override;
    procedure MouseLeave(); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure MouseMove(AX, AY: Int32); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;

    function  GetElementType(): string; override;
    function  GetStatePseudoClass(): string; override;
    function  GetEffectiveHint(): string; override;
    function  GetPreferredWidth(): Int32; override;
    function  GetPreferredHeight(): Int32; override;

    property SegmentCount: Int32 read GetSegmentCount;
    property SelectedIndex: Int32 read FSelectedIndex write SetSelectedIndex;
    property SelectedText: string read GetSelectedText;
    property ItemsText: string read GetItemsText write SetItemsText;
    property CornerRadius: Float64 read FCornerRadius write SetCornerRadius;
    property OnSelect: TFtSegmentSelectEvent read FOnSelect write FOnSelect;
  end;

implementation

uses
  Floria.Image.Core, Floria.Toolkit.Icons, Floria.Toolkit.Widget.Tabs;

function GetWidgetScreenPosition(AWidget: TFtWidget): TPoint;
var
  rootWin: TFtWidget;
begin
  if Assigned(AWidget) then
  begin
    rootWin := AWidget.GetRootWidget();
    if Assigned(rootWin) and (rootWin is TFtCustomWindow) then
      Exit(TFtCustomWindow(rootWin).ClientToScreen(AWidget.X, AWidget.Y));
    Result.X := AWidget.X;
    Result.Y := AWidget.Y;
  end
  else
  begin
    Result.X := 0;
    Result.Y := 0;
  end;
end;

{ TFtCheckBox }

constructor TFtCheckBox.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FFocusable := True;
  FChecked := False;
  FState := ftbsNormal;
  FIsMouseDown := False;
  FCornerRadius := 4.0;
  FText := '';
  FOnChange := nil;
  Width := 120;
  Height := 24;
end;

constructor TFtCheckBox.CreateBoundsWithCaption(AParent: TFtWidget; AX, AY, AW, AH: Int32; const ACaption: string);
begin
  Create(AParent);
  FText := ACaption;
  SetBounds(AX, AY, AW, AH);
end;

procedure TFtCheckBox.SetText(const AValue: string);
begin
  if FText <> AValue then
  begin
    FText := AValue;
    Invalidate();
  end;
end;

procedure TFtCheckBox.SetCornerRadius(AValue: Float64);
begin
  if Abs(FCornerRadius - AValue) > 1e-4 then
  begin
    FCornerRadius := AValue;
    Invalidate();
  end;
end;

procedure TFtCheckBox.SetChecked(AValue: Boolean);
begin
  if FChecked <> AValue then
  begin
    FChecked := AValue;
    InvalidateStyle();
    Invalidate();
    if Assigned(FOnChange) then
      FOnChange(Self, FChecked);
  end;
end;

procedure TFtCheckBox.Toggle();
begin
  Checked := not FChecked;
end;

procedure TFtCheckBox.SetEnabled(AValue: Boolean);
begin
  inherited SetEnabled(AValue);
  if not FEnabled then
  begin
    FState := ftbsNormal;
    FIsMouseDown := False;
  end;
end;

procedure TFtCheckBox.Click();
begin
  if not FEnabled then Exit;
  inherited Click();
  Toggle();
end;

function TFtCheckBox.GetElementType(): string;
begin
  Result := 'checkbox';
end;

function TFtCheckBox.GetStatePseudoClass(): string;
begin
  Result := '';
  if FChecked then
    Result := ':checked';
  if not FEnabled then
    Result := Result + ':disabled'
  else if FState = ftbsPressed then
    Result := Result + ':active'
  else if FState = ftbsHovered then
    Result := Result + ':hover'
  else if FFocused then
    Result := Result + ':focus';
end;

function TFtCheckBox.GetEffectiveHint(): string;
var
  f: TFtFont;
begin
  if not FShowHint or not Visible then Exit('');
  if FHint <> '' then Exit(FHint);
  if FText = '' then Exit('');
  f := GetFont();
  if not Assigned(f) then f := FtGetSystemFont();
  if Assigned(f) and (Width > 0) and (f.GetTextWidth(FText) > (Width - 28.0)) then
    Result := FText
  else
    Result := '';
end;

function TFtCheckBox.GetPreferredWidth(): Int32;
var
  f: TFtFont;
begin
  if FPreferredWidth > 0 then
    Exit(FPreferredWidth);
  f := GetFont();
  if not Assigned(f) then f := FtGetSystemFont();
  if Assigned(f) and (FText <> '') then
    Result := 26 + Round(f.GetTextWidth(FText)) + 8
  else
    Result := 26;
end;

function TFtCheckBox.GetPreferredHeight(): Int32;
begin
  if FPreferredHeight > 0 then
    Exit(FPreferredHeight);
  Result := 24;
end;

procedure TFtCheckBox.MouseEnter();
begin
  inherited MouseEnter();
  if not FEnabled then Exit;
  if FState <> ftbsPressed then
  begin
    FState := ftbsHovered;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtCheckBox.MouseLeave();
begin
  inherited MouseLeave();
  FIsMouseDown := False;
  if FState <> ftbsNormal then
  begin
    FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtCheckBox.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  if (AButton in [4, 5, 6, 7]) and Assigned(Parent) then
    Parent.MouseDown(AX, AY, AButton);
  if (AButton = 1) and FEnabled then
  begin
    FIsMouseDown := True;
    FState := ftbsPressed;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtCheckBox.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  if (AButton = 1) and FIsMouseDown and FEnabled then
  begin
    FIsMouseDown := False;
    if (AX >= X) and (AX < X + Width) and (AY >= Y) and (AY < Y + Height) then
      FState := ftbsHovered
    else
      FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtCheckBox.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
begin
  inherited KeyDown(AKeySym, AState, AChar);
  if not FEnabled then Exit;
  if (AKeySym = 32) or (AKeySym = $FF0D) or (AKeySym = $FF8D) then // Space or Return/KP_Enter
    Click();
end;

procedure TFtCheckBox.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  boxSize, boxX, boxY, rad: Float64;
  bgR, bgG, bgB, bgA: Float64;
  bdR, bdG, bdB, bdA: Float64;
  txR, txG, txB: Float64;
  bw: Float64;
  fnt: TFtFont;
  accent: TFtRgbColor;
begin
  if not Visible then Exit;

  st := GetResolvedStyle();
  boxSize := 18.0;
  boxX := X + 2.0;
  boxY := Y + (Height - boxSize) / 2.0;

  if FCornerRadius >= 0.0 then
    rad := FCornerRadius
  else if st.HasBorderRadius then
    rad := st.BorderRadius
  else
    rad := 4.0;

  accent := FtGetTheme().GetAccentColor();

  // Resolve Box Colors
  if FChecked then
  begin
    if st.HasBgColor then
    begin
      bgR := st.BgColor.R; bgG := st.BgColor.G; bgB := st.BgColor.B; bgA := st.BgColor.A;
    end
    else
    begin
      bgR := accent.R; bgG := accent.G; bgB := accent.B; bgA := 1.0;
    end;

    if st.HasBorderColor then
    begin
      bdR := st.BorderColor.R; bdG := st.BorderColor.G; bdB := st.BorderColor.B; bdA := st.BorderColor.A;
    end
    else
    begin
      bdR := bgR * 0.85; bdG := bgG * 0.85; bdB := bgB * 0.85; bdA := 1.0;
    end;
  end
  else
  begin
    if st.HasBgColor then
    begin
      bgR := st.BgColor.R; bgG := st.BgColor.G; bgB := st.BgColor.B; bgA := st.BgColor.A;
    end
    else if FtGetDarkMode() then
    begin
      bgR := 0.16; bgG := 0.18; bgB := 0.20; bgA := 1.0;
    end
    else
    begin
      bgR := 1.0; bgG := 1.0; bgB := 1.0; bgA := 1.0;
    end;

    if st.HasBorderColor then
    begin
      bdR := st.BorderColor.R; bdG := st.BorderColor.G; bdB := st.BorderColor.B; bdA := st.BorderColor.A;
    end
    else if FtGetDarkMode() then
    begin
      bdR := 0.35; bdG := 0.38; bdB := 0.42; bdA := 1.0;
    end
    else
    begin
      bdR := 0.75; bdG := 0.78; bdB := 0.82; bdA := 1.0;
    end;
  end;

  bw := 1.2;
  if st.HasBorderWidth then bw := st.BorderWidth;

  // Draw Box Plate
  Canvas.DrawRoundedRect(boxX, boxY, boxSize, boxSize, rad, bgR, bgG, bgB, bgA);
  Canvas.DrawRoundedRectOutline(boxX, boxY, boxSize, boxSize, rad, bw, bdR, bdG, bdB, bdA);

  // Draw Checkmark if Checked
  if FChecked then
  begin
    // Checkmark legs: (boxX+4, boxY+9.5) -> (boxX+7.5, boxY+13.5) -> (boxX+14, boxY+5.5)
    Canvas.DrawLine(boxX + 4.0, boxY + 9.5, boxX + 7.5, boxY + 13.5, 2.2, 1.0, 1.0, 1.0, 1.0);
    Canvas.DrawLine(boxX + 7.5, boxY + 13.5, boxX + 14.0, boxY + 5.5, 2.2, 1.0, 1.0, 1.0, 1.0);
  end;

  // Draw Focus Ring
  if FFocused then
    FtGetTheme().DrawFocusRing(Canvas, boxX, boxY, boxSize, boxSize, rad);

  // Draw Text Label
  if FText <> '' then
  begin
    if st.HasTextColor then
    begin
      txR := st.TextColor.R; txG := st.TextColor.G; txB := st.TextColor.B;
    end
    else
    begin
      accent := FtGetTheme().GetTextColor();
      txR := accent.R; txG := accent.G; txB := accent.B;
    end;

    fnt := GetFont();
    Canvas.DrawTextLeft(boxX + boxSize + 8.0, Y, Width - (boxSize + 10.0), Height, FText, fnt, txR, txG, txB);
  end;
end;

{ TFtRadioButton }

constructor TFtRadioButton.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FFocusable := True;
  FChecked := False;
  FState := ftbsNormal;
  FIsMouseDown := False;
  FGroupId := 0;
  FText := '';
  FOnChange := nil;
  Width := 120;
  Height := 24;
end;

constructor TFtRadioButton.CreateBoundsWithGroup(AParent: TFtWidget; AX, AY, AW, AH: Int32; const ACaption: string; AGroupId: Int32);
begin
  Create(AParent);
  FText := ACaption;
  FGroupId := AGroupId;
  SetBounds(AX, AY, AW, AH);
end;

procedure TFtRadioButton.SetText(const AValue: string);
begin
  if FText <> AValue then
  begin
    FText := AValue;
    Invalidate();
  end;
end;

procedure TFtRadioButton.SetGroupId(AValue: Int32);
begin
  if FGroupId <> AValue then
  begin
    FGroupId := AValue;
    Invalidate();
  end;
end;

procedure TFtRadioButton.UncheckOthersInGroup();
var
  i: Int32;
  child: TFtWidget;
  radio: TFtRadioButton;
begin
  if not Assigned(Parent) then Exit;
  for i := 0 to Parent.Children.Count - 1 do
  begin
    child := TFtWidget(Parent.Children[i]);
    if (child is TFtRadioButton) and (child <> Self) then
    begin
      radio := TFtRadioButton(child);
      if (radio.GroupId = FGroupId) and radio.Checked then
      begin
        radio.FChecked := False;
        radio.InvalidateStyle();
        radio.Invalidate();
        if Assigned(radio.FOnChange) then
          radio.FOnChange(radio, False);
      end;
    end;
  end;
end;

procedure TFtRadioButton.SetChecked(AValue: Boolean);
begin
  if FChecked <> AValue then
  begin
    FChecked := AValue;
    if FChecked then
      UncheckOthersInGroup();
    InvalidateStyle();
    Invalidate();
    if Assigned(FOnChange) then
      FOnChange(Self, FChecked);
  end;
end;

procedure TFtRadioButton.SetEnabled(AValue: Boolean);
begin
  inherited SetEnabled(AValue);
  if not FEnabled then
  begin
    FState := ftbsNormal;
    FIsMouseDown := False;
  end;
end;

procedure TFtRadioButton.Click();
begin
  if not FEnabled then Exit;
  inherited Click();
  if not FChecked then
    Checked := True;
end;

function TFtRadioButton.GetElementType(): string;
begin
  Result := 'radio';
end;

function TFtRadioButton.GetStatePseudoClass(): string;
begin
  Result := '';
  if FChecked then
    Result := ':checked';
  if not FEnabled then
    Result := Result + ':disabled'
  else if FState = ftbsPressed then
    Result := Result + ':active'
  else if FState = ftbsHovered then
    Result := Result + ':hover'
  else if FFocused then
    Result := Result + ':focus';
end;

function TFtRadioButton.GetEffectiveHint(): string;
var
  f: TFtFont;
begin
  if not FShowHint or not Visible then Exit('');
  if FHint <> '' then Exit(FHint);
  if FText = '' then Exit('');
  f := GetFont();
  if not Assigned(f) then f := FtGetSystemFont();
  if Assigned(f) and (Width > 0) and (f.GetTextWidth(FText) > (Width - 28.0)) then
    Result := FText
  else
    Result := '';
end;

procedure TFtRadioButton.MouseEnter();
begin
  inherited MouseEnter();
  if not FEnabled then Exit;
  if FState <> ftbsPressed then
  begin
    FState := ftbsHovered;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtRadioButton.MouseLeave();
begin
  inherited MouseLeave();
  FIsMouseDown := False;
  if FState <> ftbsNormal then
  begin
    FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtRadioButton.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  if (AButton in [4, 5, 6, 7]) and Assigned(Parent) then
    Parent.MouseDown(AX, AY, AButton);
  if (AButton = 1) and FEnabled then
  begin
    FIsMouseDown := True;
    FState := ftbsPressed;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtRadioButton.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  if (AButton = 1) and FIsMouseDown and FEnabled then
  begin
    FIsMouseDown := False;
    if (AX >= X) and (AX < X + Width) and (AY >= Y) and (AY < Y + Height) then
      FState := ftbsHovered
    else
      FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtRadioButton.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
begin
  inherited KeyDown(AKeySym, AState, AChar);
  if not FEnabled then Exit;
  if (AKeySym = 32) or (AKeySym = $FF0D) or (AKeySym = $FF8D) then
    Click();
end;

procedure TFtRadioButton.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  diameter, circleX, circleY, centerX, centerY, radius: Float64;
  bgR, bgG, bgB, bgA: Float64;
  bdR, bdG, bdB, bdA: Float64;
  bulletR, bulletG, bulletB: Float64;
  txR, txG, txB: Float64;
  bw: Float64;
  fnt: TFtFont;
  accent: TFtRgbColor;
begin
  if not Visible then Exit;

  st := GetResolvedStyle();
  diameter := 18.0;
  radius := diameter / 2.0;
  circleX := X + 2.0;
  circleY := Y + (Height - diameter) / 2.0;
  centerX := circleX + radius;
  centerY := circleY + radius;

  accent := FtGetTheme().GetAccentColor();

  if FChecked then
  begin
    if st.HasBorderColor then
    begin
      bdR := st.BorderColor.R; bdG := st.BorderColor.G; bdB := st.BorderColor.B; bdA := st.BorderColor.A;
    end
    else
    begin
      bdR := accent.R; bdG := accent.G; bdB := accent.B; bdA := 1.0;
    end;

    bulletR := bdR; bulletG := bdG; bulletB := bdB;
  end
  else
  begin
    if st.HasBorderColor then
    begin
      bdR := st.BorderColor.R; bdG := st.BorderColor.G; bdB := st.BorderColor.B; bdA := st.BorderColor.A;
    end
    else if FtGetDarkMode() then
    begin
      bdR := 0.35; bdG := 0.38; bdB := 0.42; bdA := 1.0;
    end
    else
    begin
      bdR := 0.75; bdG := 0.78; bdB := 0.82; bdA := 1.0;
    end;

    bulletR := 0.0; bulletG := 0.0; bulletB := 0.0;
  end;

  if st.HasBgColor then
  begin
    bgR := st.BgColor.R; bgG := st.BgColor.G; bgB := st.BgColor.B; bgA := st.BgColor.A;
  end
  else if FtGetDarkMode() then
  begin
    bgR := 0.16; bgG := 0.18; bgB := 0.20; bgA := 1.0;
  end
  else
  begin
    bgR := 1.0; bgG := 1.0; bgB := 1.0; bgA := 1.0;
  end;

  bw := 1.5;
  if st.HasBorderWidth then bw := st.BorderWidth;

  // Outer circle plate
  Canvas.DrawCircle(centerX, centerY, radius, bgR, bgG, bgB, bgA);
  Canvas.DrawCircleOutline(centerX, centerY, radius, bw, bdR, bdG, bdB, bdA);

  // Inner bullet if checked
  if FChecked then
    Canvas.DrawCircle(centerX, centerY, 4.5, bulletR, bulletG, bulletB, 1.0);

  // Focus Ring
  if FFocused then
    FtGetTheme().DrawFocusRing(Canvas, circleX, circleY, diameter, diameter, radius);

  // Text Label
  if FText <> '' then
  begin
    if st.HasTextColor then
    begin
      txR := st.TextColor.R; txG := st.TextColor.G; txB := st.TextColor.B;
    end
    else
    begin
      accent := FtGetTheme().GetTextColor();
      txR := accent.R; txG := accent.G; txB := accent.B;
    end;

    fnt := GetFont();
    Canvas.DrawTextLeft(circleX + diameter + 8.0, Y, Width - (diameter + 10.0), Height, FText, fnt, txR, txG, txB);
  end;
end;

{ TFtComboBox }

constructor TFtComboBox.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FFocusable := True;
  FItems := TStringList.Create();
  FSelectedIndex := -1;
  FText := '';
  FPlaceholder := 'Select...';
  FEditable := False;
  FState := ftbsNormal;
  FIsMouseDown := False;
  FCornerRadius := 6.0;
  FPopupMenu := nil;
  FOnChange := nil;
  Width := 160;
  Height := 32;
end;

constructor TFtComboBox.CreateBounds(AParent: TFtWidget; AX, AY, AW, AH: Int32);
begin
  Create(AParent);
  SetBounds(AX, AY, AW, AH);
end;

destructor TFtComboBox.Destroy();
begin
  FItems := nil;
  if Assigned(FPopupMenu) then
    FPopupMenu := nil;
  inherited Destroy();
end;

procedure TFtComboBox.SetSelectedIndex(AValue: Int32);
begin
  if (AValue >= -1) and (AValue < FItems.Count) and (FSelectedIndex <> AValue) then
  begin
    FSelectedIndex := AValue;
    if (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) then
      FText := FItems[FSelectedIndex];
    Invalidate();
    if Assigned(FOnChange) then
      FOnChange(Self, FSelectedIndex, FText);
  end;
end;

procedure TFtComboBox.SetText(const AValue: string);
begin
  if FText <> AValue then
  begin
    FText := AValue;
    FSelectedIndex := FItems.IndexOf(FText);
    Invalidate();
    if Assigned(FOnChange) then
      FOnChange(Self, FSelectedIndex, FText);
  end;
end;

procedure TFtComboBox.SetPlaceholder(const AValue: string);
begin
  if FPlaceholder <> AValue then
  begin
    FPlaceholder := AValue;
    Invalidate();
  end;
end;

procedure TFtComboBox.SetCornerRadius(AValue: Float64);
begin
  if Abs(FCornerRadius - AValue) > 1e-4 then
  begin
    FCornerRadius := AValue;
    Invalidate();
  end;
end;

function TFtComboBox.AddItem(const AItem: string): Int32;
begin
  FItems.Add(AItem);
  Result := FItems.Count - 1;
  if (FSelectedIndex = -1) and (FItems.Count = 1) then
  begin
    FSelectedIndex := 0;
    FText := AItem;
  end;
  Invalidate();
end;

procedure TFtComboBox.Clear();
begin
  FItems.Clear();
  FSelectedIndex := -1;
  FText := '';
  Invalidate();
end;

function TFtComboBox.GetItem(AIndex: Int32): string;
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
    Result := FItems[AIndex]
  else
    Result := '';
end;

function TFtComboBox.GetItemCount(): Int32;
begin
  Result := FItems.Count;
end;

procedure TFtComboBox.HandleItemClick(Sender: TObject);
var
  Item: TFtMenuItem;
begin
  if Assigned(Sender) and (Sender is TFtMenuItem) then
  begin
    Item := TFtMenuItem(Sender);
    SetSelectedIndex(Int32(Item.Tag));
  end;
end;

procedure TFtComboBox.RebuildPopupMenu();
var
  i: Int32;
  item: TFtMenuItem;
begin
  if Assigned(FPopupMenu) then
    FPopupMenu := nil;

  FPopupMenu := TFtContextMenu.Create(Self);
  FPopupMenu.MinWidth := Width;

  for i := 0 to FItems.Count - 1 do
  begin
    item := FPopupMenu.AddItem(FItems[i]);
    item.Tag := i;
    item.OnClick := @HandleItemClick;
  end;
end;

procedure TFtComboBox.Popup();
var
  pt: TPoint;
begin
  if FItems.Count = 0 then Exit;
  RebuildPopupMenu();
  pt := GetWidgetScreenPosition(Self);
  FPopupMenu.Popup(pt.X, pt.Y + Height + 2);
end;

procedure TFtComboBox.Click();
begin
  inherited Click();
  Popup();
end;

function TFtComboBox.GetElementType(): string;
begin
  Result := 'combobox';
end;

function TFtComboBox.GetStatePseudoClass(): string;
begin
  if not FEnabled then
    Result := ':disabled'
  else if FState = ftbsPressed then
    Result := ':active'
  else if FState = ftbsHovered then
    Result := ':hover'
  else if FFocused then
    Result := ':focus'
  else
    Result := '';
end;

procedure TFtComboBox.MouseEnter();
begin
  inherited MouseEnter();
  if FState <> ftbsPressed then
  begin
    FState := ftbsHovered;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtComboBox.MouseLeave();
begin
  inherited MouseLeave();
  FIsMouseDown := False;
  if FState <> ftbsNormal then
  begin
    FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtComboBox.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseDown(AX, AY, AButton);
  if (AButton = 1) and FEnabled then
  begin
    FIsMouseDown := True;
    FState := ftbsPressed;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtComboBox.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  if (AButton = 1) and FIsMouseDown and FEnabled then
  begin
    FIsMouseDown := False;
    if (AX >= X) and (AX < X + Width) and (AY >= Y) and (AY < Y + Height) then
      FState := ftbsHovered
    else
      FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtComboBox.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
begin
  inherited KeyDown(AKeySym, AState, AChar);
  if not FEnabled then Exit;
  if (AKeySym = 32) or (AKeySym = $FF0D) or (AKeySym = $FF8D) or (AKeySym = $FF54) then // Space, Enter, Down Arrow
    Popup()
  else if (AKeySym = $FF52) and (FSelectedIndex > 0) then // Up Arrow
    SetSelectedIndex(FSelectedIndex - 1)
  else if (AKeySym = $FF54) and (FSelectedIndex < FItems.Count - 1) then // Down Arrow
    SetSelectedIndex(FSelectedIndex + 1);
end;

procedure TFtComboBox.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  rad, bw: Float64;
  bgR, bgG, bgB, bgA: Float64;
  bdR, bdG, bdB, bdA: Float64;
  txR, txG, txB: Float64;
  arrowX, arrowY: Float64;
  dispText: string;
  isPlaceholder: Boolean;
  fnt: TFtFont;
  accent: TFtRgbColor;
begin
  if not Visible then Exit;

  st := GetResolvedStyle();

  if FCornerRadius >= 0.0 then
    rad := FCornerRadius
  else if st.HasBorderRadius then
    rad := st.BorderRadius
  else
    rad := 6.0;

  accent := FtGetTheme().GetAccentColor();

  if st.HasBgColor then
  begin
    bgR := st.BgColor.R; bgG := st.BgColor.G; bgB := st.BgColor.B; bgA := st.BgColor.A;
  end
  else if FtGetDarkMode() then
  begin
    bgR := 0.16; bgG := 0.18; bgB := 0.20; bgA := 1.0;
  end
  else
  begin
    bgR := 1.0; bgG := 1.0; bgB := 1.0; bgA := 1.0;
  end;

  if FFocused then
  begin
    bdR := accent.R; bdG := accent.G; bdB := accent.B; bdA := 1.0;
  end
  else if st.HasBorderColor then
  begin
    bdR := st.BorderColor.R; bdG := st.BorderColor.G; bdB := st.BorderColor.B; bdA := st.BorderColor.A;
  end
  else if FtGetDarkMode() then
  begin
    bdR := 0.30; bdG := 0.33; bdB := 0.38; bdA := 1.0;
  end
  else
  begin
    bdR := 0.80; bdG := 0.82; bdB := 0.85; bdA := 1.0;
  end;

  bw := 1.0;
  if st.HasBorderWidth then bw := st.BorderWidth;

  // Drop Shadow
  if (st.HasShadow and st.EnableShadow) or (not st.HasShadow and FtGetTheme().EnableShadow) then
    Canvas.DrawShadow(X, Y, Width, Height, rad, 0.0, 1.5, 5.0, 0.0, 0.0, 0.0, 0.06);

  // Background plate
  Canvas.DrawRoundedRect(X, Y, Width, Height, rad, bgR, bgG, bgB, bgA);
  Canvas.DrawRoundedRectOutline(X, Y, Width, Height, rad, bw, bdR, bdG, bdB, bdA);

  // Focus Ring
  if FFocused then
    FtGetTheme().DrawFocusRing(Canvas, X, Y, Width, Height, rad);

  // Determine display text
  isPlaceholder := False;
  if FText <> '' then
    dispText := FText
  else if (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) then
    dispText := FItems[FSelectedIndex]
  else
  begin
    dispText := FPlaceholder;
    isPlaceholder := True;
  end;

  // Text Color
  if isPlaceholder then
  begin
    txR := 0.55; txG := 0.58; txB := 0.62;
  end
  else if st.HasTextColor then
  begin
    txR := st.TextColor.R; txG := st.TextColor.G; txB := st.TextColor.B;
  end
  else
  begin
    accent := FtGetTheme().GetTextColor();
    txR := accent.R; txG := accent.G; txB := accent.B;
  end;

  fnt := GetFont();
  if dispText <> '' then
    Canvas.DrawTextLeft(X + 10.0, Y, Width - 32.0, Height, dispText, fnt, txR, txG, txB);

  // Dropdown Chevron Arrow
  arrowX := X + Width - 18.0;
  arrowY := Y + (Height / 2.0) - 1.5;
  Canvas.DrawLine(arrowX - 4.0, arrowY - 2.0, arrowX, arrowY + 2.5, 1.8, txR, txG, txB, 0.75);
  Canvas.DrawLine(arrowX, arrowY + 2.5, arrowX + 4.0, arrowY - 2.0, 1.8, txR, txG, txB, 0.75);
end;

{ TFtSegmentedControl }

constructor TFtSegmentedControl.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FFocusable := True;
  SetLength(FSegments, 0);
  FSelectedIndex := -1;
  FHoverIndex := -1;
  FPressedIndex := -1;
  FIsMouseDown := False;
  FCornerRadius := 6.0;
  FAttachedNotebook := nil;
  FOnSelect := nil;
  Width := 200;
  Height := 34;
end;

constructor TFtSegmentedControl.CreateBounds(AParent: TFtWidget; AX, AY, AW, AH: Int32);
begin
  Create(AParent);
  SetBounds(AX, AY, AW, AH);
end;

procedure TFtSegmentedControl.Clear();
begin
  ClearSegments();
end;

destructor TFtSegmentedControl.Destroy();
begin
  SetLength(FSegments, 0);
  inherited Destroy();
end;

function TFtSegmentedControl.GetSegmentCount(): Int32;
begin
  Result := Length(FSegments);
end;

function TFtSegmentedControl.AddSegment(const AText: string; const AIcon: string): Int32;
var
  idx: Int32;
begin
  idx := Length(FSegments);
  SetLength(FSegments, idx + 1);
  FSegments[idx].Text := AText;
  FSegments[idx].Icon := AIcon;
  FSegments[idx].Enabled := True;
  if (FSelectedIndex = -1) and (idx = 0) then
    FSelectedIndex := 0;
  Invalidate();
  Result := idx;
end;

procedure TFtSegmentedControl.SetSegment(AIndex: Int32; const AText: string; const AIcon: string);
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
  begin
    FSegments[AIndex].Text := AText;
    FSegments[AIndex].Icon := AIcon;
    Invalidate();
  end;
end;

procedure TFtSegmentedControl.InsertSegment(AIndex: Int32; const AText: string; const AIcon: string);
var
  i, count: Int32;
begin
  count := Length(FSegments);
  if AIndex < 0 then AIndex := 0;
  if AIndex > count then AIndex := count;

  SetLength(FSegments, count + 1);
  for i := count downto AIndex + 1 do
    FSegments[i] := FSegments[i - 1];

  FSegments[AIndex].Text := AText;
  FSegments[AIndex].Icon := AIcon;
  FSegments[AIndex].Enabled := True;

  if FSelectedIndex >= AIndex then
    Inc(FSelectedIndex)
  else if FSelectedIndex = -1 then
    FSelectedIndex := 0;

  Invalidate();
end;

procedure TFtSegmentedControl.RemoveSegment(AIndex: Int32);
var
  i, count: Int32;
begin
  count := Length(FSegments);
  if (AIndex < 0) or (AIndex >= count) then Exit;

  for i := AIndex to count - 2 do
    FSegments[i] := FSegments[i + 1];
  SetLength(FSegments, count - 1);

  if FSelectedIndex = AIndex then
  begin
    if Length(FSegments) = 0 then
      FSelectedIndex := -1
    else if FSelectedIndex >= Length(FSegments) then
      SetSelectedIndex(Length(FSegments) - 1)
    else
      DoSelect(FSelectedIndex);
  end
  else if FSelectedIndex > AIndex then
    Dec(FSelectedIndex);

  Invalidate();
end;

procedure TFtSegmentedControl.ClearSegments();
begin
  SetLength(FSegments, 0);
  FSelectedIndex := -1;
  FHoverIndex := -1;
  FPressedIndex := -1;
  Invalidate();
end;

function TFtSegmentedControl.GetSegmentText(AIndex: Int32): string;
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
    Result := FSegments[AIndex].Text
  else
    Result := '';
end;

procedure TFtSegmentedControl.SetSegmentText(AIndex: Int32; const AText: string);
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
  begin
    FSegments[AIndex].Text := AText;
    Invalidate();
  end;
end;

function TFtSegmentedControl.GetSegmentIcon(AIndex: Int32): string;
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
    Result := FSegments[AIndex].Icon
  else
    Result := '';
end;

procedure TFtSegmentedControl.SetSegmentIcon(AIndex: Int32; const AIcon: string);
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
  begin
    FSegments[AIndex].Icon := AIcon;
    Invalidate();
  end;
end;

function TFtSegmentedControl.GetSegmentEnabled(AIndex: Int32): Boolean;
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
    Result := FSegments[AIndex].Enabled
  else
    Result := False;
end;

procedure TFtSegmentedControl.SetSegmentEnabled(AIndex: Int32; AEnabled: Boolean);
begin
  if (AIndex >= 0) and (AIndex < Length(FSegments)) then
  begin
    FSegments[AIndex].Enabled := AEnabled;
    Invalidate();
  end;
end;

function TFtSegmentedControl.GetSelectedText(): string;
begin
  Result := GetSegmentText(FSelectedIndex);
end;

function TFtSegmentedControl.GetItemsText(): string;
var
  i: Int32;
begin
  Result := '';
  for i := 0 to High(FSegments) do
  begin
    if i > 0 then Result := Result + ', ';
    Result := Result + FSegments[i].Text;
  end;
end;

procedure TFtSegmentedControl.SetItemsText(const AValue: string);
var
  s, item: string;
  p: Int32;
begin
  ClearSegments();
  s := AValue;
  while s <> '' do
  begin
    p := Pos(',', s);
    if p >= 0 then
    begin
      item := Trim(Copy(s, 0, p));
      Delete(s, 0, p + 1);
    end
    else
    begin
      item := Trim(s);
      s := '';
    end;
    if item <> '' then
      AddSegment(item);
  end;
  if (Length(FSegments) > 0) and (FSelectedIndex < 0) then
    FSelectedIndex := 0;
  Invalidate();
end;

procedure TFtSegmentedControl.SetSelectedIndex(AValue: Int32);
begin
  if (AValue < -1) or (AValue >= Length(FSegments)) then Exit;
  if FSelectedIndex <> AValue then
  begin
    FSelectedIndex := AValue;
    DoSelect(FSelectedIndex);
    Invalidate();
  end;
end;

procedure TFtSegmentedControl.SetCornerRadius(AValue: Float64);
begin
  if Abs(FCornerRadius - AValue) > 1e-4 then
  begin
    FCornerRadius := AValue;
    Invalidate();
  end;
end;

procedure TFtSegmentedControl.DoSelect(AIndex: Int32);
var
  txt: string;
begin
  if (FAttachedNotebook <> nil) and (FAttachedNotebook is TFtNotebook) then
  begin
    if (AIndex >= 0) and (AIndex < TFtNotebook(FAttachedNotebook).PageCount) then
      TFtNotebook(FAttachedNotebook).ActiveIndex := AIndex;
  end;

  if Assigned(FOnSelect) then
  begin
    if (AIndex >= 0) and (AIndex < Length(FSegments)) then
      txt := FSegments[AIndex].Text
    else
      txt := '';
    FOnSelect(Self, AIndex, txt);
  end;
end;

function TFtSegmentedControl.HitTestSegment(AX, AY: Int32): Int32;
var
  count: Int32;
  segW, localX, localY: Float64;
  idx: Int32;
begin
  count := Length(FSegments);
  if count = 0 then Exit(-1);

  localX := AX - X;
  localY := AY - Y;

  if (localX < 0.0) or (localX >= Width) or (localY < 0.0) or (localY >= Height) then
  begin
    if ((X <> 0) or (Y <> 0)) and (AX >= 0) and (AX < Width) and (AY >= 0) and (AY < Height) then
    begin
      localX := AX;
      localY := AY;
    end
    else
      Exit(-1);
  end;

  segW := Width / count;
  if segW <= 0.0 then Exit(-1);

  idx := Floor(localX / segW);
  if idx < 0 then idx := 0;
  if idx >= count then idx := count - 1;
  Result := idx;
end;

function TFtSegmentedControl.GetSegmentRect(AIndex: Int32; out RX, RY, RW, RH: Float64): Boolean;
var
  count: Int32;
  segW: Float64;
begin
  count := Length(FSegments);
  if (AIndex < 0) or (AIndex >= count) then
  begin
    RX := 0.0; RY := 0.0; RW := 0.0; RH := 0.0;
    Exit(False);
  end;

  segW := Width / count;
  RX := X + AIndex * segW;
  RY := Y;
  RW := segW;
  RH := Height;
  Result := True;
end;

procedure TFtSegmentedControl.AttachToNotebook(ANotebook: TFtWidget);
var
  nb: TFtNotebook;
  i: Int32;
begin
  FAttachedNotebook := ANotebook;
  if (ANotebook <> nil) and (ANotebook is TFtNotebook) then
  begin
    nb := TFtNotebook(ANotebook);
    if Length(FSegments) = 0 then
    begin
      for i := 0 to nb.PageCount - 1 do
        AddSegment(nb.GetPage(i).Title);
    end;
    if (FSelectedIndex >= 0) and (FSelectedIndex < nb.PageCount) then
      nb.ActiveIndex := FSelectedIndex
    else if nb.PageCount > 0 then
      FSelectedIndex := nb.ActiveIndex;
    Invalidate();
  end;
end;

procedure TFtSegmentedControl.MouseEnter();
begin
  inherited MouseEnter();
end;

procedure TFtSegmentedControl.MouseLeave();
begin
  inherited MouseLeave();
  FIsMouseDown := False;
  FHoverIndex := -1;
  FPressedIndex := -1;
  Invalidate();
end;

procedure TFtSegmentedControl.MouseMove(AX, AY: Int32);
var
  oldHover: Int32;
begin
  inherited MouseMove(AX, AY);
  oldHover := FHoverIndex;
  FHoverIndex := HitTestSegment(AX, AY);
  if oldHover <> FHoverIndex then
    Invalidate();
end;

procedure TFtSegmentedControl.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  if (AButton in [4, 5, 6, 7]) and Assigned(Parent) then
    Parent.MouseDown(AX, AY, AButton);

  if (AButton = 1) and FEnabled then
  begin
    FIsMouseDown := True;
    FPressedIndex := HitTestSegment(AX, AY);
    Invalidate();
  end;
end;

procedure TFtSegmentedControl.MouseUp(AX, AY: Int32; AButton: Int32);
var
  seg: Int32;
begin
  if (AButton = 1) and FEnabled and FIsMouseDown then
  begin
    FIsMouseDown := False;
    seg := HitTestSegment(AX, AY);
    if (seg >= 0) and (seg = FPressedIndex) and FSegments[seg].Enabled then
      SetSelectedIndex(seg);
    FPressedIndex := -1;
    Invalidate();
  end;
end;

procedure TFtSegmentedControl.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
var
  count, newIdx: Int32;
begin
  inherited KeyDown(AKeySym, AState, AChar);
  if not FEnabled then Exit;
  count := Length(FSegments);
  if count = 0 then Exit;

  case AKeySym of
    $FF51: // Left Arrow
    begin
      newIdx := FSelectedIndex - 1;
      while (newIdx >= 0) and not FSegments[newIdx].Enabled do
        Dec(newIdx);
      if newIdx >= 0 then
        SetSelectedIndex(newIdx);
    end;
    $FF53: // Right Arrow
    begin
      newIdx := FSelectedIndex + 1;
      while (newIdx < count) and not FSegments[newIdx].Enabled do
        Inc(newIdx);
      if newIdx < count then
        SetSelectedIndex(newIdx);
    end;
    $FF50: // Home
    begin
      newIdx := 0;
      while (newIdx < count) and not FSegments[newIdx].Enabled do
        Inc(newIdx);
      if newIdx < count then
        SetSelectedIndex(newIdx);
    end;
    $FF57: // End
    begin
      newIdx := count - 1;
      while (newIdx >= 0) and not FSegments[newIdx].Enabled do
        Dec(newIdx);
      if newIdx >= 0 then
        SetSelectedIndex(newIdx);
    end;
  end;
end;

function TFtSegmentedControl.GetElementType(): string;
begin
  Result := 'segmentedcontrol';
end;

function TFtSegmentedControl.GetStatePseudoClass(): string;
begin
  if not FEnabled then
    Result := ':disabled'
  else if FFocused then
    Result := ':focus'
  else
    Result := '';
end;

function TFtSegmentedControl.GetEffectiveHint(): string;
begin
  if not FShowHint or not Visible then Exit('');
  if (FHoverIndex >= 0) and (FHoverIndex < Length(FSegments)) and (FSegments[FHoverIndex].Text <> '') then
    Result := FSegments[FHoverIndex].Text
  else
    Result := FHint;
end;

function TFtSegmentedControl.GetPreferredWidth(): Int32;
var
  i, count: Int32;
  fnt: TFtFont;
  maxSegW, segW: Float64;
begin
  count := Length(FSegments);
  if count = 0 then Exit(120);

  fnt := GetFont();
  if fnt = nil then fnt := FtGetSystemFont();

  maxSegW := 40.0;
  for i := 0 to count - 1 do
  begin
    segW := 24.0;
    if FSegments[i].Icon <> '' then segW := segW + 20.0;
    if Assigned(fnt) and (FSegments[i].Text <> '') then
      segW := segW + fnt.GetTextWidth(FSegments[i].Text);
    if segW > maxSegW then maxSegW := segW;
  end;
  Result := Round(maxSegW * count);
end;

function TFtSegmentedControl.GetPreferredHeight(): Int32;
begin
  Result := 34;
end;

procedure TFtSegmentedControl.Draw(Canvas: TFtCanvas);
var
  i, count: Int32;
  rad, pillRad: Float64;
  segW, segX, segY, segWidth, segHeight: Float64;
  bgR, bgG, bgB, bgA: Float64;
  bdR, bdG, bdB, bdA: Float64;
  divX, divY1, divY2: Float64;
  txR, txG, txB: Float64;
  fnt: TFtFont;
  textW, textX, textY: Float64;
  dispText: string;
  isDark: Boolean;
  hasIcon: Boolean;
  iconImg: TFloriaImage;
  iconW, iconH, iconX, iconY: Float64;
  totalContentW: Float64;
  accent: TFtRgbColor;
begin
  if not Visible then Exit;

  isDark := FtGetDarkMode();
  count := Length(FSegments);

  if FCornerRadius < 0.0 then
    rad := Height / 2.0
  else
    rad := FCornerRadius;

  // Outer Trough colors
  if isDark then
  begin
    bgR := 0.13; bgG := 0.13; bgB := 0.16; bgA := 1.0;
    bdR := 0.25; bdG := 0.25; bdB := 0.30; bdA := 1.0;
  end
  else
  begin
    bgR := 0.92; bgG := 0.93; bgB := 0.95; bgA := 1.0;
    bdR := 0.82; bdG := 0.84; bdB := 0.88; bdA := 1.0;
  end;

  // Draw Outer Trough
  Canvas.DrawRoundedRect(X, Y, Width, Height, rad, bgR, bgG, bgB, bgA);
  Canvas.DrawRoundedRectOutline(X, Y, Width, Height, rad, 1.0, bdR, bdG, bdB, bdA);

  if count = 0 then Exit;

  segW := Width / count;
  pillRad := Math.Max(2.0, rad - 2.0);

  // Inactive segment dividers
  for i := 0 to count - 2 do
  begin
    if (i <> FSelectedIndex) and (i + 1 <> FSelectedIndex) and
       (i <> FHoverIndex) and (i + 1 <> FHoverIndex) then
    begin
      divX := X + (i + 1) * segW;
      divY1 := Y + 6.0;
      divY2 := Y + Height - 6.0;
      if isDark then
        Canvas.DrawLine(divX, divY1, divX, divY2, 1.0, 0.28, 0.28, 0.34, 0.9)
      else
        Canvas.DrawLine(divX, divY1, divX, divY2, 1.0, 0.78, 0.80, 0.84, 0.9);
    end;
  end;

  // Inactive segment hover / pressed highlight
  if (FHoverIndex >= 0) and (FHoverIndex < count) and (FHoverIndex <> FSelectedIndex) and
     FSegments[FHoverIndex].Enabled and FEnabled then
  begin
    segX := X + FHoverIndex * segW + 2.0;
    segY := Y + 2.0;
    segWidth := segW - 4.0;
    segHeight := Height - 4.0;
    if FIsMouseDown and (FPressedIndex = FHoverIndex) then
    begin
      if isDark then
        Canvas.DrawRoundedRect(segX, segY, segWidth, segHeight, pillRad, 1.0, 1.0, 1.0, 0.14)
      else
        Canvas.DrawRoundedRect(segX, segY, segWidth, segHeight, pillRad, 0.0, 0.0, 0.0, 0.08);
    end
    else
    begin
      if isDark then
        Canvas.DrawRoundedRect(segX, segY, segWidth, segHeight, pillRad, 1.0, 1.0, 1.0, 0.08)
      else
        Canvas.DrawRoundedRect(segX, segY, segWidth, segHeight, pillRad, 1.0, 1.0, 1.0, 0.50);
    end;
  end;

  // Active Segment Pill
  if (FSelectedIndex >= 0) and (FSelectedIndex < count) then
  begin
    segX := X + FSelectedIndex * segW + 2.0;
    segY := Y + 2.0;
    segWidth := segW - 4.0;
    segHeight := Height - 4.0;

    if isDark then
    begin
      Canvas.DrawShadow(segX, segY, segWidth, segHeight, pillRad, 0.0, 1.0, 3.0, 0.0, 0.0, 0.0, 0.30);
      Canvas.DrawRoundedRect(segX, segY, segWidth, segHeight, pillRad, 0.22, 0.22, 0.27, 1.0);
      Canvas.DrawRoundedRectOutline(segX, segY, segWidth, segHeight, pillRad, 1.0, 0.35, 0.35, 0.42, 1.0);
    end
    else
    begin
      Canvas.DrawShadow(segX, segY, segWidth, segHeight, pillRad, 0.0, 1.0, 3.0, 0.0, 0.0, 0.0, 0.10);
      Canvas.DrawRoundedRect(segX, segY, segWidth, segHeight, pillRad, 1.0, 1.0, 1.0, 1.0);
      Canvas.DrawRoundedRectOutline(segX, segY, segWidth, segHeight, pillRad, 1.0, 0.82, 0.84, 0.88, 1.0);
    end;
  end;

  // Draw Segment Content (Icon + Text)
  fnt := GetFont();
  if fnt = nil then fnt := FtGetSystemFont();

  for i := 0 to count - 1 do
  begin
    dispText := FSegments[i].Text;
    hasIcon := FSegments[i].Icon <> '';
    iconImg := nil;
    if hasIcon then
      iconImg := FtGetIconBitmap(FSegments[i].Icon, 16, 16, isDark);
    hasIcon := (iconImg <> nil);
    if hasIcon then
    begin
      iconW := 16.0; iconH := 16.0;
    end
    else
    begin
      iconW := 0.0; iconH := 0.0;
    end;

    if not FSegments[i].Enabled or not FEnabled then
    begin
      if isDark then
      begin txR := 0.42; txG := 0.44; txB := 0.48; end
      else
      begin txR := 0.62; txG := 0.64; txB := 0.68; end;
    end
    else if i = FSelectedIndex then
    begin
      if isDark then
      begin txR := 0.98; txG := 0.98; txB := 1.00; end
      else
      begin txR := 0.08; txG := 0.10; txB := 0.14; end;
    end
    else
    begin
      if isDark then
      begin txR := 0.65; txG := 0.68; txB := 0.74; end
      else
      begin txR := 0.35; txG := 0.38; txB := 0.44; end;
    end;

    if Assigned(fnt) and (dispText <> '') then
      textW := fnt.GetTextWidth(dispText)
    else
      textW := 0.0;

    if hasIcon and (dispText <> '') then
    begin
      totalContentW := iconW + 6.0 + textW;
      iconX := X + i * segW + (segW - totalContentW) / 2.0;
      iconY := Y + (Height - iconH) / 2.0;
      textX := iconX + iconW + 6.0;
      if Assigned(fnt) then
        textY := Y + (Height / 2.0) + (fnt.Ascent - fnt.Descent) / 2.0
      else
        textY := Y + Height / 2.0;
      Canvas.DrawImageScaled(iconX, iconY, iconW, iconH, iconImg, 1.0);
      if Assigned(fnt) then
        Canvas.DrawText(textX, textY, dispText, fnt, txR, txG, txB);
    end
    else if hasIcon then
    begin
      iconX := X + i * segW + (segW - iconW) / 2.0;
      iconY := Y + (Height - iconH) / 2.0;
      Canvas.DrawImageScaled(iconX, iconY, iconW, iconH, iconImg, 1.0);
    end
    else if (dispText <> '') and Assigned(fnt) then
    begin
      textX := X + i * segW + (segW - textW) / 2.0;
      textY := Y + (Height / 2.0) + (fnt.Ascent - fnt.Descent) / 2.0;
      Canvas.DrawText(textX, textY, dispText, fnt, txR, txG, txB);
    end;
  end;

  // Focus Ring
  if FFocused then
  begin
    accent := FtGetTheme().GetAccentColor();
    Canvas.DrawRoundedRectOutline(X - 1.5, Y - 1.5, Width + 3.0, Height + 3.0, rad + 1.5, 1.8, accent.R, accent.G, accent.B, 0.7);
  end;
end;

end.
