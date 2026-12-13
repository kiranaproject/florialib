unit Floria.Toolkit.Widget.TextAreas;


interface

uses
  SysUtils, Classes, Math, Floria.Toolkit.Canvas, Floria.Toolkit.Types, Floria.Unicode.BiDi, Floria.Text.HarfBuzz, Floria.Font, Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.Window,
  Floria.Toolkit.Widget.ScrollBars, Floria.Toolkit.Widget.Containers, Floria.Toolkit.Widget.Menus, Floria.Toolkit.CSS, StrUtils;

type
  TFtTextAreaChangeEvent = procedure(Sender: TObject; const Text: string) of object;

  TFtTextArea = class(TFtContainer)
  private
    FLines: TList<string>;
    FPlaceholder: string;
    FCursorLine: Int32;
    FCursorCol: Int32;
    FCaretUpstream: Boolean;
    FSelAnchorLine: Int32;
    FSelAnchorCol: Int32;
    FSelCursorLine: Int32;
    FSelCursorCol: Int32;
    FReadOnly: Boolean;
    FIsDragging: Boolean;
    FLastClickTime: UInt64;
    FClickCount: Int32;

    FDefaultMenu: TFtContextMenu;
    FItemSelectAll: TFtMenuItem;
    FItemCut: TFtMenuItem;
    FItemCopy: TFtMenuItem;
    FItemPaste: TFtMenuItem;
    FItemDelete: TFtMenuItem;

    FOnChange: TFtTextAreaChangeEvent;

    function GetText(): string;
    procedure SetText(const AValue: string);
    procedure SetPlaceholder(const AValue: string);

    function GetResolvedFont(): TFtFont;
    function GetLineLayout(ALineIdx: Int32): TFloriaTextLayout;
    function GetLineOriginX(const ALayout: TFloriaTextLayout): Float64;
    function LineCharCount(ALineIdx: Int32): Int32;
    function LineCharByteOffset(ALineIdx, ACharIdx: Int32): Int32;
    function LineSubStrChars(ALineIdx, ACharStart, ACharLen: Int32): string;
    function HitTestColWithAffinity(ALineIdx: Int32; AX: Float64; out AUpstream: Boolean): Int32;
    function HitTestCol(ALineIdx: Int32; AX: Float64): Int32;
    procedure HitTestPositionWithAffinity(AX, AY: Int32; out ALine, ACol: Int32; out AUpstream: Boolean);
    procedure HitTestPosition(AX, AY: Int32; out ALine, ACol: Int32);
    procedure EnsureCursorVisible();
    function GetLineHeight(): Float64;
    procedure NotifyChange();
    procedure CreateDefaultMenu();
    procedure UpdateDefaultMenu();
    procedure HandleMenuSelectAll(Sender: TObject);
    procedure HandleMenuCut(Sender: TObject);
    procedure HandleMenuCopy(Sender: TObject);
    procedure HandleMenuPaste(Sender: TObject);
    procedure HandleMenuDelete(Sender: TObject);
  protected
    procedure DrawContent(Canvas: TFtCanvas); override;
    function GetContextMenu(): TFtWidget; override;
  public
    constructor Create(AParent: TFtWidget); reintroduce;
    constructor CreateWithText(AParent: TFtWidget; const AText: string = '');
    constructor CreateBoundsWithText(AParent: TFtWidget; AX, AY, AW, AH: Int32; const AText: string = '');
    destructor Destroy(); override;

    procedure UpdateScrollBars(); override;
    function GetCursor(): Int32; override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseMove(AX, AY: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;
    procedure LostFocus(); override;

    function GetElementType(): string; override;
    function GetStatePseudoClass(): string; override;

    function HasSelection(): Boolean;
    function GetSelectedText(): string;
    procedure SelectAll();
    procedure ClearSelection();
    procedure SelectWordAt(ALineIdx, ACharIdx: Int32);
    function DeleteSelection(): Boolean;
    procedure DeleteSelectedOrChar();
    procedure InsertText(const AInsert: string);
    procedure CopyToClipboard();
    procedure CutToClipboard();
    procedure PasteFromClipboard();

    property Text: string read GetText write SetText;
    property Placeholder: string read FPlaceholder write SetPlaceholder;
    property CursorLine: Int32 read FCursorLine;
    property CursorCol: Int32 read FCursorCol;
    property ReadOnly: Boolean read FReadOnly write FReadOnly;
    property OnChange: TFtTextAreaChangeEvent read FOnChange write FOnChange;
  end;

implementation

function LinesToText(ALines: TList<string>): string;
var
  i: Int32;
begin
  Result := '';
  if ALines = nil then Exit;
  for i := 0 to ALines.Count - 1 do
  begin
    if i > 0 then Result := Result + #10;
    Result := Result + ALines[i];
  end;
end;


function GetMilliSeconds(): UInt64;
begin
  Result := GetTickCount64();
end;

function NormalizeText(const S: string): string;
var
  res: string;
begin
  res := ReplaceAll(S, #13#10, #10);
  res := ReplaceAll(res, #13, #10);
  Result := res;
end;

{ TFtTextArea }

constructor TFtTextArea.Create(AParent: TFtWidget);
begin
  CreateWithText(AParent, '');
end;

constructor TFtTextArea.CreateWithText(AParent: TFtWidget; const AText: string = '');
begin
  inherited Create(AParent);
  FFocusable := True;
  FAutoContentSize := False;
  FScrollBarMode := ftsbmAutoBoth;
  FPaddingX := 8.0;
  FPaddingY := 6.0;
  FDrawFrame := True;
  FDrawFocusRing := True;
  FBackdropBlur := 0.0;
  FCornerRadius := -1.0;

  FLines := SplitLines(NormalizeText(AText));
  if FLines.Count = 0 then
    FLines.Add('');

  FPlaceholder := '';
  FCursorLine := 0;
  FCursorCol := 0;
  FSelAnchorLine := 0;
  FSelAnchorCol := 0;
  FSelCursorLine := 0;
  FSelCursorCol := 0;
  FReadOnly := False;
  FIsDragging := False;
  FLastClickTime := 0;
  FClickCount := 0;

  FDefaultMenu := nil;
  FItemSelectAll := nil;
  FItemCut := nil;
  FItemCopy := nil;
  FItemPaste := nil;
  FItemDelete := nil;

  FOnChange := nil;

  Width := 240;
  Height := 140;

  UpdateScrollBars();
end;

constructor TFtTextArea.CreateBoundsWithText(AParent: TFtWidget; AX, AY, AW, AH: Int32; const AText: string);
begin
  CreateWithText(AParent, AText);
  SetBounds(AX, AY, AW, AH);
end;

procedure TFtTextArea.HandleMenuSelectAll(Sender: TObject);
begin
  SelectAll();
end;

procedure TFtTextArea.HandleMenuCut(Sender: TObject);
begin
  CutToClipboard();
end;

procedure TFtTextArea.HandleMenuCopy(Sender: TObject);
begin
  CopyToClipboard();
end;

procedure TFtTextArea.HandleMenuPaste(Sender: TObject);
begin
  PasteFromClipboard();
end;

procedure TFtTextArea.HandleMenuDelete(Sender: TObject);
begin
  DeleteSelectedOrChar();
end;

destructor TFtTextArea.Destroy();
begin
  if Assigned(FDefaultMenu) then
  begin
    FDefaultMenu := nil;
    FDefaultMenu := nil;
  end;
  FLines := nil;
  FLines := nil;
  inherited Destroy();
end;

procedure TFtTextArea.UpdateScrollBars();
var
  i: Int32;
  AFont: TFtFont;
  maxLineW, totalH, lineH: Float64;
begin
  if (not Assigned(FVScrollBar)) or (not Assigned(FHScrollBar)) then Exit;

  AFont := GetFont();
  if not Assigned(AFont) then AFont := FtGetSystemFont();
  lineH := GetLineHeight();
  totalH := FLines.Count * lineH;
  maxLineW := 0.0;
  for i := 0 to FLines.Count - 1 do
    maxLineW := Math.Max(maxLineW, AFont.GetTextWidth(FLines[i]));

  FContentWidth := maxLineW + 16.0;
  FContentHeight := totalH;

  inherited UpdateScrollBars();

  if Assigned(FVScrollBar) and FVScrollBar.Visible then
    FVScrollBar.Step := lineH * 2.0;
  if Assigned(FHScrollBar) and FHScrollBar.Visible then
    FHScrollBar.Step := 25.0;
end;

function TFtTextArea.GetText(): string;
begin
  Result := LinesToText(FLines);
end;

procedure TFtTextArea.SetText(const AValue: string);
var
  norm: string;
begin
  norm := NormalizeText(AValue);
  if (FLines <> nil) and (LinesToText(FLines) = norm) then Exit;
  FLines := SplitLines(norm);
  if FLines.Count = 0 then
    FLines.Add('');
  FCursorLine := FLines.Count - 1;
  FCursorCol := LineCharCount(FCursorLine);
  FSelAnchorLine := FCursorLine;
  FSelAnchorCol := FCursorCol;
  FSelCursorLine := FCursorLine;
  FSelCursorCol := FCursorCol;
  EnsureCursorVisible();
  Invalidate();
  NotifyChange();
end;

procedure TFtTextArea.SetPlaceholder(const AValue: string);
begin
  if FPlaceholder <> AValue then
  begin
    FPlaceholder := AValue;
    Invalidate();
  end;
end;

function TFtTextArea.GetLineHeight(): Float64;
var
  AFont: TFtFont;
begin
  AFont := GetFont();
  if not Assigned(AFont) then AFont := FtGetSystemFont();
  Result := AFont.Ascent + AFont.Descent + 5.0;
end;

function TFtTextArea.LineCharCount(ALineIdx: Int32): Int32;
var
  charLen, i, n: Int32;
  strLine: string;
begin
  Result := 0;
  if (ALineIdx < 0) or (ALineIdx >= FLines.Count) then Exit(0);
  strLine := FLines[ALineIdx];
  i := 0;
  n := Length(strLine);
  while i < n do
  begin
    UTF8CharToUnicode(PChar(PByte(PChar(strLine)) + i), charLen);
    if charLen <= 0 then Break;
    Inc(i, charLen);
    Inc(Result);
  end;
end;

function TFtTextArea.LineCharByteOffset(ALineIdx, ACharIdx: Int32): Int32;
var
  charLen, idx, i, n: Int32;
  strLine: string;
begin
  if (ALineIdx < 0) or (ALineIdx >= FLines.Count) or (ACharIdx <= 0) then Exit(0);
  strLine := FLines[ALineIdx];
  idx := 0;
  i := 0;
  n := Length(strLine);
  while (i < n) and (idx < ACharIdx) do
  begin
    UTF8CharToUnicode(PChar(PByte(PChar(strLine)) + i), charLen);
    if charLen <= 0 then Break;
    Inc(i, charLen);
    Inc(idx);
  end;
  Result := i;
end;

function TFtTextArea.LineSubStrChars(ALineIdx, ACharStart, ACharLen: Int32): string;
var
  bStart, bEnd: Int32;
  strLine: string;
begin
  Result := '';
  if (ALineIdx < 0) or (ALineIdx >= FLines.Count) or (ACharLen <= 0) then Exit;
  strLine := FLines[ALineIdx];
  bStart := LineCharByteOffset(ALineIdx, ACharStart);
  bEnd := LineCharByteOffset(ALineIdx, ACharStart + ACharLen);
  Result := Copy(strLine, bStart, bEnd - bStart);
end;

function TFtTextArea.HasSelection(): Boolean;
begin
  Result := (FSelAnchorLine <> FSelCursorLine) or (FSelAnchorCol <> FSelCursorCol);
end;

function TFtTextArea.GetSelectedText(): string;
var
  sLine1, sCol1, sLine2, sCol2: Int32;
  i: Int32;
  sb: string;
begin
  Result := '';
  if not HasSelection() then Exit;

  if (FSelAnchorLine < FSelCursorLine) or ((FSelAnchorLine = FSelCursorLine) and (FSelAnchorCol <= FSelCursorCol)) then
  begin
    sLine1 := FSelAnchorLine;
    sCol1 := FSelAnchorCol;
    sLine2 := FSelCursorLine;
    sCol2 := FSelCursorCol;
  end
  else
  begin
    sLine1 := FSelCursorLine;
    sCol1 := FSelCursorCol;
    sLine2 := FSelAnchorLine;
    sCol2 := FSelAnchorCol;
  end;

  if sLine1 = sLine2 then
  begin
    Result := LineSubStrChars(sLine1, sCol1, sCol2 - sCol1);
    Exit;
  end;

  sb := LineSubStrChars(sLine1, sCol1, LineCharCount(sLine1) - sCol1) + #10;
  for i := sLine1 + 1 to sLine2 - 1 do
    sb := sb + FLines[i] + #10;
  sb := sb + LineSubStrChars(sLine2, 0, sCol2);
  Result := sb;
end;

procedure TFtTextArea.SelectAll();
begin
  FSelAnchorLine := 0;
  FSelAnchorCol := 0;
  FSelCursorLine := FLines.Count - 1;
  FSelCursorCol := LineCharCount(FSelCursorLine);
  FCursorLine := FSelCursorLine;
  FCursorCol := FSelCursorCol;
  EnsureCursorVisible();
  Invalidate();
end;

procedure TFtTextArea.ClearSelection();
begin
  if HasSelection() then
  begin
    FSelAnchorLine := FCursorLine;
    FSelAnchorCol := FCursorCol;
    FSelCursorLine := FCursorLine;
    FSelCursorCol := FCursorCol;
    Invalidate();
  end;
end;

procedure TFtTextArea.SelectWordAt(ALineIdx, ACharIdx: Int32);
var
  cnt, wStart, wEnd: Int32;
  strLine: string;
  isSep: Boolean;
  CPs: array of UInt32;
  P: PChar;
  CP: UInt32;
begin
  if (ALineIdx < 0) or (ALineIdx >= FLines.Count) then Exit;
  cnt := LineCharCount(ALineIdx);
  if cnt = 0 then
  begin
    FCursorLine := ALineIdx;
    FCursorCol := 0;
    FCaretUpstream := False;
    FSelAnchorLine := ALineIdx;
    FSelAnchorCol := 0;
    FSelCursorLine := ALineIdx;
    FSelCursorCol := 0;
    Exit;
  end;

  strLine := FLines[ALineIdx];
  SetLength(CPs, cnt);
  P := PChar(strLine);
  wStart := 0;
  while (wStart < cnt) and FloriaUTF8NextChar(P, CP) do
  begin
    CPs[wStart] := CP;
    Inc(wStart);
  end;
  cnt := wStart;
  if cnt = 0 then Exit;

  if ACharIdx >= cnt then ACharIdx := cnt - 1;
  if ACharIdx < 0 then ACharIdx := 0;

  isSep := TFloriaBiDi.IsWordSeparator(CPs[ACharIdx]);

  wStart := ACharIdx;
  while (wStart > 0) and (isSep = TFloriaBiDi.IsWordSeparator(CPs[wStart - 1])) do
    Dec(wStart);

  wEnd := ACharIdx + 1;
  while (wEnd < cnt) and (isSep = TFloriaBiDi.IsWordSeparator(CPs[wEnd])) do
    Inc(wEnd);

  FSelAnchorLine := ALineIdx;
  FSelAnchorCol := wStart;
  FSelCursorLine := ALineIdx;
  FSelCursorCol := wEnd;
  FCursorLine := ALineIdx;
  FCursorCol := wEnd;
  FCaretUpstream := True;
end;

function TFtTextArea.DeleteSelection(): Boolean;
var
  sLine1, sCol1, sLine2, sCol2: Int32;
  headPart, tailPart: string;
  i: Int32;
begin
  Result := False;
  if FReadOnly or (not HasSelection()) then Exit;

  if (FSelAnchorLine < FSelCursorLine) or ((FSelAnchorLine = FSelCursorLine) and (FSelAnchorCol <= FSelCursorCol)) then
  begin
    sLine1 := FSelAnchorLine;
    sCol1 := FSelAnchorCol;
    sLine2 := FSelCursorLine;
    sCol2 := FSelCursorCol;
  end
  else
  begin
    sLine1 := FSelCursorLine;
    sCol1 := FSelCursorCol;
    sLine2 := FSelAnchorLine;
    sCol2 := FSelAnchorCol;
  end;

  headPart := LineSubStrChars(sLine1, 0, sCol1);
  tailPart := LineSubStrChars(sLine2, sCol2, LineCharCount(sLine2) - sCol2);

  if sLine1 = sLine2 then
  begin
    FLines[sLine1] := headPart + tailPart;
  end
  else
  begin
    FLines[sLine1] := headPart + tailPart;
    for i := sLine2 downto sLine1 + 1 do
      FLines.Delete(i);
  end;

  FCursorLine := sLine1;
  FCursorCol := sCol1;
  FSelAnchorLine := FCursorLine;
  FSelAnchorCol := FCursorCol;
  FSelCursorLine := FCursorLine;
  FSelCursorCol := FCursorCol;

  EnsureCursorVisible();
  Invalidate();
  NotifyChange();
  Result := True;
end;

procedure TFtTextArea.InsertText(const AInsert: string);
var
  norm: string;
  insertLines: TList<string>;
  headPart, tailPart: string;
  i, startLine, startCol: Int32;
begin
  if FReadOnly or (AInsert = '') then Exit;
  DeleteSelection();

  norm := NormalizeText(AInsert);
  insertLines := SplitLines(norm);
  if (norm <> '') and (norm[Length(norm) - 1] = Ord(#10)) then
    insertLines.Add('');

    startLine := FCursorLine;
    startCol := FCursorCol;
    headPart := LineSubStrChars(startLine, 0, startCol);
    tailPart := LineSubStrChars(startLine, startCol, LineCharCount(startLine) - startCol);

    if insertLines.Count <= 1 then
    begin
      FLines[startLine] := headPart + norm + tailPart;
      FCursorCol := 0;
      while (FCursorCol < LineCharCount(startLine)) and 
            (LineCharByteOffset(startLine, FCursorCol) <= Length(headPart + norm)) do
        Inc(FCursorCol);
    end
    else
    begin
      FLines[startLine] := headPart + insertLines[0];
      for i := 1 to insertLines.Count - 2 do
        FLines.Insert(startLine + i, insertLines[i]);

      FLines.Insert(startLine + insertLines.Count - 1, insertLines[insertLines.Count - 1] + tailPart);

      FCursorLine := startLine + insertLines.Count - 1;
      FCursorCol := 0;
      while (FCursorCol < LineCharCount(FCursorLine)) and 
            (LineCharByteOffset(FCursorLine, FCursorCol) <= Length(insertLines[insertLines.Count - 1])) do
        Inc(FCursorCol);
    end;
  insertLines := nil;

  FSelAnchorLine := FCursorLine;
  FSelAnchorCol := FCursorCol;
  FSelCursorLine := FCursorLine;
  FSelCursorCol := FCursorCol;
  EnsureCursorVisible();
  Invalidate();
  NotifyChange();
end;

procedure TFtTextArea.CopyToClipboard();
var
  sel: string;
begin
  sel := GetSelectedText();
  if sel <> '' then
    FtSetClipboardText(sel);
end;

procedure TFtTextArea.CutToClipboard();
begin
  if FReadOnly then Exit;
  CopyToClipboard();
  DeleteSelection();
end;

procedure TFtTextArea.PasteFromClipboard();
var
  clip: string;
begin
  if FReadOnly then Exit;
  clip := FtGetClipboardText();
  if clip <> '' then
    InsertText(clip);
end;

function TFtTextArea.GetResolvedFont(): TFtFont;
begin
  Result := GetFont();
  if not Assigned(Result) then
    Result := FtGetSystemFont();
end;

function TFtTextArea.GetLineLayout(ALineIdx: Int32): TFloriaTextLayout;
var
  AFont: TFtFont;
begin
  AFont := GetResolvedFont();
  if (ALineIdx < 0) or (ALineIdx >= FLines.Count) then
    Result := AFont.GetTextLayout('', fbbAuto)
  else
    Result := AFont.GetTextLayout(FLines[ALineIdx], fbbAuto);
end;

function TFtTextArea.GetLineOriginX(const ALayout: TFloriaTextLayout): Float64;
var
  cx, cy, visW, visH: Float64;
begin
  GetClientRect(cx, cy, visW, visH);
  if (ALayout.DetectedDir = fbdRTL) and (ALayout.TotalWidth <= visW) and (FScrollX <= 0.1) then
    Result := cx + visW - ALayout.TotalWidth
  else
    Result := cx - FScrollX;
end;

function TFtTextArea.HitTestColWithAffinity(ALineIdx: Int32; AX: Float64; out AUpstream: Boolean): Int32;
var
  layout: TFloriaTextLayout;
  originX: Float64;
begin
  AUpstream := False;
  if LineCharCount(ALineIdx) = 0 then Exit(0);
  layout := GetLineLayout(ALineIdx);
  originX := GetLineOriginX(layout);
  Result := FloriaLayoutHitTest(layout, AX - originX, AUpstream);
end;

function TFtTextArea.HitTestCol(ALineIdx: Int32; AX: Float64): Int32;
var
  dummyUp: Boolean;
begin
  Result := HitTestColWithAffinity(ALineIdx, AX, dummyUp);
end;

procedure TFtTextArea.HitTestPositionWithAffinity(AX, AY: Int32; out ALine, ACol: Int32; out AUpstream: Boolean);
var
  lineH: Float64;
  lineIdx: Int32;
begin
  lineH := GetLineHeight();
  lineIdx := Floor((AY - (Y + FPaddingY) + FScrollY) / lineH);
  if lineIdx < 0 then lineIdx := 0;
  if lineIdx >= FLines.Count then lineIdx := FLines.Count - 1;
  ALine := lineIdx;
  ACol := HitTestColWithAffinity(ALine, AX, AUpstream);
end;

procedure TFtTextArea.HitTestPosition(AX, AY: Int32; out ALine, ACol: Int32);
var
  dummyUp: Boolean;
begin
  HitTestPositionWithAffinity(AX, AY, ALine, ACol, dummyUp);
end;

procedure TFtTextArea.EnsureCursorVisible();
var
  layout: TFloriaTextLayout;
  lineH, visH, visW, curY, curX, cx, cy: Float64;
begin
  lineH := GetLineHeight();
  GetClientRect(cx, cy, visW, visH);
  if (visH <= 10.0) or (visW <= 10.0) then Exit;

  // Vertical scroll
  curY := FCursorLine * lineH;
  if curY - FScrollY < 0.0 then
    SetScrollY(curY)
  else if curY + lineH - FScrollY > visH then
    SetScrollY(curY + lineH - visH);

  // Horizontal scroll
  layout := GetLineLayout(FCursorLine);
  if (layout.DetectedDir = fbdRTL) and (layout.TotalWidth <= visW) and (FScrollX <= 0.1) then
  begin
    UpdateScrollBars();
    Exit;
  end;

  curX := FloriaLayoutGetCaretX(layout, FCursorCol, FCaretUpstream);
  if curX - FScrollX < 0.0 then
    SetScrollX(curX)
  else if curX + 4.0 - FScrollX > visW then
    SetScrollX(curX + 4.0 - visW);

  UpdateScrollBars();
end;

procedure TFtTextArea.NotifyChange();
begin
  if Assigned(FOnChange) then
    FOnChange(Self, GetText());
end;

function TFtTextArea.GetCursor(): Int32;
begin
  Result := 1; { I-Beam }
end;

procedure TFtTextArea.CreateDefaultMenu();
begin
  if Assigned(FDefaultMenu) then Exit;
  FDefaultMenu := TFtContextMenu.Create(Self);
  FItemSelectAll := FDefaultMenu.AddItem('Select All', @HandleMenuSelectAll);
  FItemSelectAll.Shortcut := 'Ctrl+A';
  FDefaultMenu.AddSeparator();
  FItemCut := FDefaultMenu.AddItem('Cut', @HandleMenuCut);
  FItemCut.Shortcut := 'Ctrl+X';
  FItemCopy := FDefaultMenu.AddItem('Copy', @HandleMenuCopy);
  FItemCopy.Shortcut := 'Ctrl+C';
  FItemPaste := FDefaultMenu.AddItem('Paste', @HandleMenuPaste);
  FItemPaste.Shortcut := 'Ctrl+V';
  FItemDelete := FDefaultMenu.AddItem('Delete', @HandleMenuDelete);
  FItemDelete.Shortcut := 'Del';
end;

procedure TFtTextArea.UpdateDefaultMenu();
var
  hasSel: Boolean;
  hasChars: Boolean;
  canDel: Boolean;
begin
  if not Assigned(FDefaultMenu) then Exit;
  hasSel := HasSelection();
  hasChars := (FLines.Count > 1) or ((FLines.Count = 1) and (FLines[0] <> ''));
  FItemSelectAll.Enabled := hasChars;
  if FReadOnly then
  begin
    FItemCut.Enabled := False;
    FItemCopy.Enabled := hasSel;
    FItemPaste.Enabled := False;
    FItemDelete.Enabled := False;
  end
  else
  begin
    FItemCut.Enabled := hasSel;
    FItemCopy.Enabled := hasSel;
    FItemPaste.Enabled := (FtGetClipboardText() <> '');
    canDel := hasSel or (FCursorLine < FLines.Count - 1) or (FCursorCol < LineCharCount(FCursorLine));
    FItemDelete.Enabled := canDel;
  end;
end;

function TFtTextArea.GetContextMenu(): TFtWidget;
begin
  if Assigned(FContextMenu) then
    Exit(FContextMenu);
  if not Assigned(FDefaultMenu) then
    CreateDefaultMenu();
  UpdateDefaultMenu();
  Result := FDefaultMenu;
end;

procedure TFtTextArea.DeleteSelectedOrChar();
var
  lineLen, nextCol: Int32;
  layout: TFloriaTextLayout;
begin
  if FReadOnly then Exit;
  if not DeleteSelection() then
  begin
    lineLen := LineCharCount(FCursorLine);
    if FCursorCol < lineLen then
    begin
      layout := GetLineLayout(FCursorLine);
      nextCol := FloriaLayoutStepClusterPos(layout, FCursorCol, True);
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := nextCol;
      DeleteSelection();
    end
    else if FCursorLine < FLines.Count - 1 then
    begin
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := lineLen;
      FSelCursorLine := FCursorLine + 1;
      FSelCursorCol := 0;
      DeleteSelection();
    end;
    FCaretUpstream := False;
  end;
end;

procedure TFtTextArea.MouseDown(AX, AY: Int32; AButton: Int32);
var
  nowTime: UInt64;
  lineH: Float64;
  clickLine, clickCol: Int32;
  upAff: Boolean;
  sLine1, sCol1, sLine2, sCol2: Int32;
  insideSel: Boolean;
begin
  lineH := GetLineHeight();

  // Mouse wheel up
  if AButton = 4 then
  begin
    SetScrollY(FScrollY - lineH * 3.0);
    Exit;
  end;
  // Mouse wheel down
  if AButton = 5 then
  begin
    SetScrollY(FScrollY + lineH * 3.0);
    Exit;
  end;
  // Mouse wheel left
  if AButton = 6 then
  begin
    SetScrollX(FScrollX - 30.0);
    Exit;
  end;
  // Mouse wheel right
  if AButton = 7 then
  begin
    SetScrollX(FScrollX + 30.0);
    Exit;
  end;

  // Ignore clicks inside the scrollbar strip, outer border gutter, or corner box
  if (AButton in [1, 3]) and
     ((Assigned(FVScrollBar) and FVScrollBar.Visible and (AX >= FVScrollBar.X)) or
      (Assigned(FHScrollBar) and FHScrollBar.Visible and (AY >= FHScrollBar.Y))) then
  begin
    if AButton = 1 then
      SetFocus();
    Exit;
  end;

  if AButton = 3 then
  begin
    SetFocus();
    HitTestPositionWithAffinity(AX, AY, clickLine, clickCol, upAff);
    insideSel := False;
    if HasSelection() then
    begin
      if (FSelAnchorLine < FSelCursorLine) or ((FSelAnchorLine = FSelCursorLine) and (FSelAnchorCol <= FSelCursorCol)) then
      begin
        sLine1 := FSelAnchorLine;
        sCol1 := FSelAnchorCol;
        sLine2 := FSelCursorLine;
        sCol2 := FSelCursorCol;
      end
      else
      begin
        sLine1 := FSelCursorLine;
        sCol1 := FSelCursorCol;
        sLine2 := FSelAnchorLine;
        sCol2 := FSelAnchorCol;
      end;

      if (clickLine > sLine1) and (clickLine < sLine2) then
        insideSel := True
      else if (sLine1 = sLine2) and (clickLine = sLine1) and (clickCol >= sCol1) and (clickCol <= sCol2) then
        insideSel := True
      else if (sLine1 <> sLine2) then
      begin
        if (clickLine = sLine1) and (clickCol >= sCol1) then
          insideSel := True
        else if (clickLine = sLine2) and (clickCol <= sCol2) then
          insideSel := True;
      end;
    end;

    if not insideSel then
    begin
      FCursorLine := clickLine;
      FCursorCol := clickCol;
      FCaretUpstream := upAff;
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
      EnsureCursorVisible();
      Invalidate();
    end;
    Exit;
  end;

  if AButton <> 1 then Exit;
  SetFocus();

  nowTime := GetMilliSeconds();
  if (nowTime - FLastClickTime) < 350 then
    Inc(FClickCount)
  else
    FClickCount := 1;
  FLastClickTime := nowTime;

  if FClickCount = 1 then
  begin
    HitTestPositionWithAffinity(AX, AY, FCursorLine, FCursorCol, FCaretUpstream);
    FSelAnchorLine := FCursorLine;
    FSelAnchorCol := FCursorCol;
    FSelCursorLine := FCursorLine;
    FSelCursorCol := FCursorCol;
    FIsDragging := True;
  end
  else if FClickCount = 2 then
  begin
    HitTestPositionWithAffinity(AX, AY, FCursorLine, FCursorCol, FCaretUpstream);
    SelectWordAt(FCursorLine, FCursorCol);
    FIsDragging := False;
  end
  else if FClickCount >= 3 then
  begin
    HitTestPositionWithAffinity(AX, AY, FCursorLine, FCursorCol, FCaretUpstream);
    FSelAnchorLine := FCursorLine;
    FSelAnchorCol := 0;
    FSelCursorLine := FCursorLine;
    FSelCursorCol := LineCharCount(FCursorLine);
    FCursorCol := FSelCursorCol;
    FCaretUpstream := True;
    FIsDragging := False;
  end;

  EnsureCursorVisible();
  Invalidate();
end;

procedure TFtTextArea.MouseMove(AX, AY: Int32);
begin
  inherited MouseMove(AX, AY);
  if FIsDragging then
  begin
    HitTestPositionWithAffinity(AX, AY, FSelCursorLine, FSelCursorCol, FCaretUpstream);
    FCursorLine := FSelCursorLine;
    FCursorCol := FSelCursorCol;
    EnsureCursorVisible();
    Invalidate();
  end;
end;

procedure TFtTextArea.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  if AButton = 1 then
  begin
    FIsDragging := False;
    if HasSelection() then
      FtClaimPrimarySelection(GetSelectedText());
  end;
end;

procedure TFtTextArea.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
const
  ShiftMask = 1;
  ControlMask = 4;
var
  hasShift, hasCtrl, newUp: Boolean;
  lineLen, prevCol, newCol: Int32;
  sLine1, sCol1, sLine2, sCol2: Int32;
  layout: TFloriaTextLayout;
  spans: TFloriaTextSpanArray;
  curScreenX: Float64;
begin
  inherited KeyDown(AKeySym, AState, AChar);

  hasShift := (AState and ShiftMask) <> 0;
  hasCtrl := (AState and ControlMask) <> 0;
  lineLen := LineCharCount(FCursorLine);

  // Ctrl+A: Select All
  if hasCtrl and ((AKeySym = $61) or (AKeySym = $41)) then
  begin
    SelectAll();
  end
  // Ctrl+C: Copy
  else if hasCtrl and ((AKeySym = $63) or (AKeySym = $43)) then
  begin
    CopyToClipboard();
  end
  // Ctrl+X: Cut
  else if hasCtrl and ((AKeySym = $78) or (AKeySym = $58)) then
  begin
    CutToClipboard();
  end
  // Ctrl+V: Paste
  else if hasCtrl and ((AKeySym = $76) or (AKeySym = $56)) then
  begin
    PasteFromClipboard();
  end
  // Return / Enter: Insert newline ($FF0D / $FF8D)
  else if (AKeySym = $FF0D) or (AKeySym = $FF8D) then
  begin
    if not FReadOnly then
      InsertText(#10);
  end
  // BackSpace ($FF08)
  else if (AKeySym = $FF08) then
  begin
    if not FReadOnly then
    begin
      if not DeleteSelection() then
      begin
        if FCursorCol > 0 then
        begin
          layout := GetLineLayout(FCursorLine);
          prevCol := FloriaLayoutStepClusterPos(layout, FCursorCol, False);
          FSelAnchorLine := FCursorLine;
          FSelAnchorCol := prevCol;
          FSelCursorLine := FCursorLine;
          FSelCursorCol := FCursorCol;
          DeleteSelection();
        end
        else if FCursorLine > 0 then
        begin
          FSelAnchorLine := FCursorLine - 1;
          FSelAnchorCol := LineCharCount(FCursorLine - 1);
          FSelCursorLine := FCursorLine;
          FSelCursorCol := 0;
          DeleteSelection();
        end;
      end;
      FCaretUpstream := False;
    end;
  end
  // Delete ($FFFF)
  else if (AKeySym = $FFFF) then
  begin
    if not FReadOnly then
      DeleteSelectedOrChar();
  end
  // Left Arrow ($FF51) - visual left
  else if (AKeySym = $FF51) then
  begin
    layout := GetLineLayout(FCursorLine);
    if hasShift then
    begin
      FloriaLayoutVisualStep(layout, FCursorCol, FCaretUpstream, -1, newCol, newUp);
      if (newCol <> FCursorCol) or (newUp <> FCaretUpstream) then
      begin
        FCursorCol := newCol;
        FCaretUpstream := newUp;
      end
      else if FCursorLine > 0 then
      begin
        Dec(FCursorLine);
        FCursorCol := LineCharCount(FCursorLine);
        FCaretUpstream := True;
      end;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end
    else
    begin
      if HasSelection() then
      begin
        if (FSelAnchorLine < FSelCursorLine) or ((FSelAnchorLine = FSelCursorLine) and (FSelAnchorCol <= FSelCursorCol)) then
        begin sLine1 := FSelAnchorLine; sCol1 := FSelAnchorCol; sLine2 := FSelCursorLine; sCol2 := FSelCursorCol; end
        else
        begin sLine1 := FSelCursorLine; sCol1 := FSelCursorCol; sLine2 := FSelAnchorLine; sCol2 := FSelAnchorCol; end;

        if sLine1 = sLine2 then
        begin
          FCursorLine := sLine1;
          spans := FloriaLayoutGetSelectionSpans(GetLineLayout(sLine1), sCol1, sCol2);
          if Length(spans) > 0 then
            FCursorCol := FloriaLayoutHitTest(GetLineLayout(sLine1), spans[0].Left + 0.01, FCaretUpstream)
          else
            FCursorCol := sCol1;
        end
        else
        begin
          FCursorLine := sLine1;
          FCursorCol := sCol1;
          FCaretUpstream := False;
        end;
      end
      else
      begin
        FloriaLayoutVisualStep(layout, FCursorCol, FCaretUpstream, -1, newCol, newUp);
        if (newCol <> FCursorCol) or (newUp <> FCaretUpstream) then
        begin
          FCursorCol := newCol;
          FCaretUpstream := newUp;
        end
        else if FCursorLine > 0 then
        begin
          Dec(FCursorLine);
          FCursorCol := LineCharCount(FCursorLine);
          FCaretUpstream := True;
        end;
      end;
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end;
    EnsureCursorVisible();
    Invalidate();
  end
  // Right Arrow ($FF53) - visual right
  else if (AKeySym = $FF53) then
  begin
    layout := GetLineLayout(FCursorLine);
    if hasShift then
    begin
      FloriaLayoutVisualStep(layout, FCursorCol, FCaretUpstream, 1, newCol, newUp);
      if (newCol <> FCursorCol) or (newUp <> FCaretUpstream) then
      begin
        FCursorCol := newCol;
        FCaretUpstream := newUp;
      end
      else if FCursorLine < FLines.Count - 1 then
      begin
        Inc(FCursorLine);
        FCursorCol := 0;
        FCaretUpstream := False;
      end;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end
    else
    begin
      if HasSelection() then
      begin
        if (FSelAnchorLine < FSelCursorLine) or ((FSelAnchorLine = FSelCursorLine) and (FSelAnchorCol <= FSelCursorCol)) then
        begin sLine1 := FSelAnchorLine; sCol1 := FSelAnchorCol; sLine2 := FSelCursorLine; sCol2 := FSelCursorCol; end
        else
        begin sLine1 := FSelCursorLine; sCol1 := FSelCursorCol; sLine2 := FSelAnchorLine; sCol2 := FSelAnchorCol; end;

        if sLine1 = sLine2 then
        begin
          FCursorLine := sLine2;
          spans := FloriaLayoutGetSelectionSpans(GetLineLayout(sLine2), sCol1, sCol2);
          if Length(spans) > 0 then
            FCursorCol := FloriaLayoutHitTest(GetLineLayout(sLine2), spans[High(spans)].Right - 0.01, FCaretUpstream)
          else
            FCursorCol := sCol2;
        end
        else
        begin
          FCursorLine := sLine2;
          FCursorCol := sCol2;
          FCaretUpstream := True;
        end;
      end
      else
      begin
        FloriaLayoutVisualStep(layout, FCursorCol, FCaretUpstream, 1, newCol, newUp);
        if (newCol <> FCursorCol) or (newUp <> FCaretUpstream) then
        begin
          FCursorCol := newCol;
          FCaretUpstream := newUp;
        end
        else if FCursorLine < FLines.Count - 1 then
        begin
          Inc(FCursorLine);
          FCursorCol := 0;
          FCaretUpstream := False;
        end;
      end;
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end;
    EnsureCursorVisible();
    Invalidate();
  end
  // Up Arrow ($FF52)
  else if (AKeySym = $FF52) then
  begin
    layout := GetLineLayout(FCursorLine);
    curScreenX := GetLineOriginX(layout) + FloriaLayoutGetCaretX(layout, FCursorCol, FCaretUpstream);
    if hasShift then
    begin
      if FCursorLine > 0 then
      begin
        Dec(FCursorLine);
        FCursorCol := HitTestColWithAffinity(FCursorLine, curScreenX, FCaretUpstream);
      end
      else
      begin
        FCursorCol := 0;
        FCaretUpstream := False;
      end;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end
    else
    begin
      if HasSelection() then
        ClearSelection();
      if FCursorLine > 0 then
      begin
        Dec(FCursorLine);
        FCursorCol := HitTestColWithAffinity(FCursorLine, curScreenX, FCaretUpstream);
      end
      else
      begin
        FCursorCol := 0;
        FCaretUpstream := False;
      end;
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end;
    EnsureCursorVisible();
    Invalidate();
  end
  // Down Arrow ($FF54)
  else if (AKeySym = $FF54) then
  begin
    layout := GetLineLayout(FCursorLine);
    curScreenX := GetLineOriginX(layout) + FloriaLayoutGetCaretX(layout, FCursorCol, FCaretUpstream);
    if hasShift then
    begin
      if FCursorLine < FLines.Count - 1 then
      begin
        Inc(FCursorLine);
        FCursorCol := HitTestColWithAffinity(FCursorLine, curScreenX, FCaretUpstream);
      end
      else
      begin
        FCursorCol := LineCharCount(FCursorLine);
        FCaretUpstream := True;
      end;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end
    else
    begin
      if HasSelection() then
        ClearSelection();
      if FCursorLine < FLines.Count - 1 then
      begin
        Inc(FCursorLine);
        FCursorCol := HitTestColWithAffinity(FCursorLine, curScreenX, FCaretUpstream);
      end
      else
      begin
        FCursorCol := LineCharCount(FCursorLine);
        FCaretUpstream := True;
      end;
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end;
    EnsureCursorVisible();
    Invalidate();
  end
  // Home ($FF50)
  else if (AKeySym = $FF50) then
  begin
    FCursorCol := 0;
    FCaretUpstream := False;
    if hasShift then
    begin
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end
    else
    begin
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end;
    EnsureCursorVisible();
    Invalidate();
  end
  // End ($FF57)
  else if (AKeySym = $FF57) then
  begin
    FCursorCol := lineLen;
    FCaretUpstream := True;
    if hasShift then
    begin
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end
    else
    begin
      FSelAnchorLine := FCursorLine;
      FSelAnchorCol := FCursorCol;
      FSelCursorLine := FCursorLine;
      FSelCursorCol := FCursorCol;
    end;
    EnsureCursorVisible();
    Invalidate();
  end
  // Escape ($FF1B)
  else if (AKeySym = $FF1B) then
  begin
    if HasSelection() then
      ClearSelection()
    else
      KillFocus();
  end
  // Printable text character input
  else if (AChar <> '') and (AChar[1] >= #32) and not hasCtrl then
  begin
    if not FReadOnly then
      InsertText(AChar);
  end;
end;

procedure TFtTextArea.LostFocus();
begin
  ClearSelection();
  inherited LostFocus();
end;

function TFtTextArea.GetElementType(): string;
begin
  Result := 'textarea';
end;

function TFtTextArea.GetStatePseudoClass(): string;
begin
  if not FEnabled then
    Result := ':disabled'
  else if FReadOnly then
    Result := ':read-only'
  else if FFocused then
    Result := ':focus'
  else
    Result := '';
end;

procedure TFtTextArea.DrawContent(Canvas: TFtCanvas);
var
  AFont: TFtFont;
  lineH, curY, textX, textY, caretX, caretY, caretH: Float64;
  cx, cy, visW, visH, selBoxY, plX, nlX: Float64;
  curTheme: TFtTheme;
  textCol, accentCol, placeCol: TFtRgbColor;
  i, cnt, lineChars: Int32;
  sLine1, sCol1, sLine2, sCol2: Int32;
  lineSelStart, lineSelEnd: Int32;
  st: TFtWidgetStyle;
  layout, plLayout: TFloriaTextLayout;
begin
  curTheme := FtGetTheme();
  st := GetResolvedStyle();
  AFont := GetResolvedFont();

  lineH := GetLineHeight();
  GetClientRect(cx, cy, visW, visH);

  if st.HasTextColor then
    textCol := MakeRgbColor(st.TextColor.R, st.TextColor.G, st.TextColor.B)
  else
    textCol := curTheme.GetTextColor();

  if st.HasBorderColor and FFocused then
    accentCol := MakeRgbColor(st.BorderColor.R, st.BorderColor.G, st.BorderColor.B)
  else
    accentCol := curTheme.GetAccentColor();

  placeCol := curTheme.GetInputPlaceholderColor();

  cnt := FLines.Count;

  Canvas.PushClipRect(Round(cx - 2.0), Round(cy), Round(visW + 4.0), Round(visH));
  try
    // Draw placeholder if text is completely empty
    if (cnt = 1) and (FLines[0] = '') and (FPlaceholder <> '') then
    begin
      plLayout := AFont.GetTextLayout(FPlaceholder, fbbAuto);
      if (plLayout.DetectedDir = fbdRTL) and (plLayout.TotalWidth <= visW) then
        plX := cx + visW - plLayout.TotalWidth
      else
        plX := cx;
      textY := cy + AFont.Ascent;
      Canvas.DrawText(plX, textY, FPlaceholder, AFont, placeCol.R, placeCol.G, placeCol.B);
    end;

    // Selection order
    if (FSelAnchorLine < FSelCursorLine) or ((FSelAnchorLine = FSelCursorLine) and (FSelAnchorCol <= FSelCursorCol)) then
    begin
      sLine1 := FSelAnchorLine;
      sCol1 := FSelAnchorCol;
      sLine2 := FSelCursorLine;
      sCol2 := FSelCursorCol;
    end
    else
    begin
      sLine1 := FSelCursorLine;
      sCol1 := FSelCursorCol;
      sLine2 := FSelAnchorLine;
      sCol2 := FSelAnchorCol;
    end;

    // Render visible lines
    for i := 0 to cnt - 1 do
    begin
      curY := cy + (i * lineH) - FScrollY;
      if (curY + lineH < cy) or (curY > cy + visH) then
        Continue;

      layout := GetLineLayout(i);
      textX := GetLineOriginX(layout);
      textY := curY + AFont.Ascent;
      lineChars := layout.CharCount;

      // Full intact line + per-run clip-masked selection highlight
      if HasSelection() and (i >= sLine1) and (i <= sLine2) then
      begin
        if i = sLine1 then
          lineSelStart := sCol1
        else
          lineSelStart := 0;

        if i = sLine2 then
          lineSelEnd := sCol2
        else
          lineSelEnd := lineChars;

        selBoxY := textY - AFont.Ascent - 1.0;
        if FLines[i] <> '' then
          FtDrawSelectedTextLine(Canvas, textX, textY, FLines[i], AFont, layout,
                                 lineSelStart, lineSelEnd, selBoxY, lineH, 1.5,
                                 textCol.R, textCol.G, textCol.B,
                                 accentCol.R, accentCol.G, accentCol.B);

        // Indicate newline selection at visual end of line
        if (i < sLine2) and (lineSelEnd = lineChars) then
        begin
          if layout.DetectedDir = fbdRTL then
            nlX := textX - 6.0
          else
            nlX := textX + layout.TotalWidth;
          Canvas.DrawRoundedRect(nlX, selBoxY, 6.0, lineH, 1.5,
                                 accentCol.R, accentCol.G, accentCol.B, 0.85);
        end;
      end
      else if FLines[i] <> '' then
      begin
        Canvas.DrawText(textX, textY, FLines[i], AFont, textCol.R, textCol.G, textCol.B);
      end;

      // Draw caret on cursor line
      if FFocused and (i = FCursorLine) then
      begin
        caretH := lineH - 2.0;
        caretY := curY + 1.0;
        caretX := textX + FloriaLayoutGetCaretX(layout, FCursorCol, FCaretUpstream);
        Canvas.DrawRoundedRect(caretX, caretY, 1.8, caretH, 0.5, accentCol.R, accentCol.G, accentCol.B, 1.0);
      end;
    end;
  finally
    Canvas.PopClipRect();
  end;
end;

end.
