{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Core Types, Enums, Geometry & Color Helpers           }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.Types;


interface

uses
  Classes, SysUtils, DateUtils, Streams;

const
  { Cursor Type Constants }
  FT_CURSOR_DEFAULT   = 0;
  FT_CURSOR_IBEAM     = 1;
  FT_CURSOR_SIZE_H    = 2;
  FT_CURSOR_SIZE_V    = 3;
  FT_CURSOR_HAND      = 4;
  FT_CURSOR_CROSSHAIR = 5;
  FT_CURSOR_MOVE      = 6;

  { Keyboard Modifier Masks }
  FT_KEY_MOD_SHIFT   = 1;
  FT_KEY_MOD_LOCK    = 2;
  FT_KEY_MOD_CONTROL = 4;
  FT_KEY_MOD_ALT     = 8;

  { Window Types }
  FT_WINDOW_TYPE_NORMAL        = 0;
  FT_WINDOW_TYPE_DIALOG        = 1;
  FT_WINDOW_TYPE_POPUP_MENU    = 2;
  FT_WINDOW_TYPE_DROPDOWN_MENU = 3;
  FT_WINDOW_TYPE_TOOLTIP       = 4;
  FT_WINDOW_TYPE_UTILITY       = 5;
  FT_WINDOW_TYPE_DOCK          = 6;
  FT_WINDOW_TYPE_DESKTOP       = 7;

  { Drag-and-Drop Action Constants & Masks }
  FT_DROP_ACTION_NONE    = 0;
  FT_DROP_ACTION_COPY    = 1;
  FT_DROP_ACTION_MOVE    = 2;
  FT_DROP_ACTION_LINK    = 3;
  FT_DROP_ACTION_ASK     = 4;
  FT_DROP_ACTION_PRIVATE = 5;

  FT_DND_ALLOW_COPY = 1;
  FT_DND_ALLOW_MOVE = 2;
  FT_DND_ALLOW_LINK = 4;
  FT_DND_ALLOW_ALL  = 7;

  { Modal Results }
  mrNone   = 0;
  mrOk     = 1;
  mrCancel = 2;
  mrYes    = 3;
  mrNo     = 4;
  mrAbort  = 5;
  mrRetry  = 6;
  mrIgnore = 7;
  mrClose  = 8;

  FT_MODAL_NONE   = mrNone;
  FT_MODAL_OK     = mrOk;
  FT_MODAL_CANCEL = mrCancel;
  FT_MODAL_YES    = mrYes;
  FT_MODAL_NO     = mrNo;
  FT_MODAL_ABORT  = mrAbort;
  FT_MODAL_RETRY  = mrRetry;
  FT_MODAL_IGNORE = mrIgnore;
  FT_MODAL_CLOSE  = mrClose;

type
  { Shared UI Enumerations }
  TFtButtonState = (
    ftbsNormal  = 0,
    ftbsHovered = 1,
    ftbsPressed = 2
  );

  TFtCursorType = (
    ftcDefault   = 0,
    ftcIBeam     = 1,
    ftcSizeH     = 2,
    ftcSizeV     = 3,
    ftcHand      = 4,
    ftcCrosshair = 5,
    ftcMove      = 6
  );

  TFtWindowType = (
    ftwtNormal       = 0,
    ftwtDialog       = 1,
    ftwtPopupMenu    = 2,
    ftwtDropdownMenu = 3,
    ftwtTooltip      = 4,
    ftwtUtility      = 5,
    ftwtDock         = 6,
    ftwtDesktop      = 7
  );

  TFtAlignSelf = (
    ftasAuto    = 0,
    ftasStretch = 1,
    ftasStart   = 2,
    ftasCenter  = 3,
    ftasEnd     = 4
  );

  TFtButtonIconPosition = (
    ftbipLeft  = 0,
    ftbipRight = 1,
    ftbipTop   = 2,
    ftbipOnly  = 3
  );

  TFtWindowButtonKind = (
    ftwbClose    = 0,
    ftwbMinimize = 1,
    ftwbMaximize = 2,
    ftwbRestore  = 3,
    ftwbShade    = 4,
    ftwbPin      = 5,
    ftwbMenu     = 6,
    ftwbAdd      = 7
  );

  TFtWindowButtonStyle = (
    ftwsCircle   = 0,
    ftwsSquircle = 1,
    ftwsSquare   = 2
  );

  TFtTextAlignment = (
    fttaLeft   = 0,
    fttaCenter = 1,
    fttaRight  = 2
  );

  TFtSortOrder = (
    ftsoNone       = 0,
    ftsoAscending  = 1,
    ftsoDescending = 2
  );

  TFtPathBarMode = (
    ftpbmBreadcrumbs = 0,
    ftpbmEdit        = 1
  );

  TFtIconZoomLevel = (
    ftizSmall  = 0,
    ftizNormal = 1,
    ftizLarge  = 2,
    ftizHuge   = 3
  );

  TFtUrlSecurityState = (
    ftussSecure   = 0,
    ftussInsecure = 1,
    ftussInternal = 2,
    ftussFile     = 3,
    ftussCustom   = 4
  );

  TFtOrientation = (
    ftoHorizontal = 0,
    ftoVertical   = 1
  );

  TFtScrollBarMode = (
    ftsbmNone           = 0,
    ftsbmHorizontalOnly = 1,
    ftsbmVerticalOnly   = 2,
    ftsbmAutoBoth       = 3
  );

  TFtDropAction = (
    ftdaNone    = 0,
    ftdaCopy    = 1,
    ftdaMove    = 2,
    ftdaLink    = 3,
    ftdaAsk     = 4,
    ftdaPrivate = 5
  );

  TFtFlexDirection = (
    ftfdRow    = 0,
    ftfdColumn = 1
  );

  TFtJustifyContent = (
    ftjcStart        = 0,
    ftjcCenter       = 1,
    ftjcEnd          = 2,
    ftjcSpaceBetween = 3,
    ftjcSpaceAround  = 4,
    ftjcSpaceEvenly  = 5
  );

  TFtAlignItems = (
    ftaiStretch = 0,
    ftaiStart   = 1,
    ftaiCenter  = 2,
    ftaiEnd     = 3
  );

  TFtFlexWrap = (
    ftfwNoWrap      = 0,
    ftfwWrap        = 1,
    ftfwWrapReverse = 2
  );

  TFtAnchorMode = (
    ftamTopCenter    = 0,
    ftamBottomCenter = 1,
    ftamTopLeft      = 2,
    ftamTopRight     = 3,
    ftamBottomLeft   = 4,
    ftamBottomRight  = 5,
    ftamCenter       = 6
  );

  TFtImageScaleMode = (
    ftismFit     = 0,
    ftismStretch = 1,
    ftismCenter  = 2,
    ftismNone    = 3
  );

  TFtSizeGroupMode = (
    ftsgHorizontal = 0,
    ftsgVertical   = 1,
    ftsgBoth       = 2
  );

  TFtFileDialogType = (
    ftfdtOpen         = 0,
    ftfdtSave         = 1,
    ftfdtSelectFolder = 2
  );

  TFtModalResult = (
    ftmrNone   = 0,
    ftmrOk     = 1,
    ftmrCancel = 2,
    ftmrYes    = 3,
    ftmrNo     = 4,
    ftmrAbort  = 5,
    ftmrRetry  = 6,
    ftmrIgnore = 7,
    ftmrClose  = 8
  );

  TFtMessageDialogSeverity = (
    ftmdCustom   = 0,
    ftmdInfo     = 1,
    ftmdWarning  = 2,
    ftmdError    = 3,
    ftmdQuestion = 4,
    ftmdSuccess  = 5
  );

  TFtMessageDialogButtons = (
    ftmbOk          = 0,
    ftmbOkCancel    = 1,
    ftmbYesNo       = 2,
    ftmbYesNoCancel = 3,
    ftmbRetryCancel = 4,
    ftmbCustom      = 5
  );

  TFtRulerUnit = (
    ftruPixels      = 0,
    ftruPoints      = 1,
    ftruMillimeters = 2,
    ftruCentimeters = 3,
    ftruInches      = 4
  );

  TFtBlendMode = (
    ftbmSrcOver  = 0,
    ftbmAdditive = 1,
    ftbmMultiply = 2,
    ftbmScreen   = 3,
    ftbmSrc      = 4
  );

  { Geometry and Color Records }
  TFtRect = record
    Left, Top, Width, Height: Int32;
  end;

  TFtWindowControlsInset = record
    Left   : Int32;
    Right  : Int32;
    Top    : Int32;
    Bottom : Int32;
  end;

  TFtWindowControlsInsetChangedEvent = procedure(Sender: TObject; const AInset: TFtWindowControlsInset) of object;

  { Standard one-argument notification callback (Blaise has no TNotifyEvent). }
  TNotifyEvent = procedure(Sender: TObject) of object;

  TFtColor = record
    R, G, B, A: Float64;
  end;

function FtColor(R, G, B: Float64; A: Float64 = 1.0): TFtColor;
function FtColorHex(const AHex: string): TFtColor;
function FtRect(ALeft, ATop, AWidth, AHeight: Int32): TFtRect;
function FtControlsInset(ALeft, ARight, ATop, ABottom: Int32): TFtWindowControlsInset;
function GetTickCount64(): UInt64;
function FtReadTextFile(const APath: string): string;
procedure FtWriteTextFile(const APath, AContent: string);
function FtStrToFloatDef(const S: string; ADefault: Float64): Float64;
function FtFormatFixed(AValue: Float64; ADecimals: Int32): string;
function FtRoundTo(AValue: Float64; ADecimals: Int32): Float64;
function FtLastDelimiter(const ADelims, S: string): Int32;
function FtReplaceAllText(const S, AOld, ANew: string): string;
procedure FtSleep(AMilliseconds: Int32);

implementation

procedure _PlatformSleep(Ms: Int32); external name '_Sleep';

procedure FtSleep(AMilliseconds: Int32);
begin
  if AMilliseconds > 0 then
    _PlatformSleep(AMilliseconds);
end;

function FtReplaceAllText(const S, AOld, ANew: string): string;
var
  lowerS, lowerOld: string;
  i, oldLen: Int32;
begin
  if (AOld = '') or (S = '') then
    Exit(S);
  lowerS := LowerCase(S);
  lowerOld := LowerCase(AOld);
  oldLen := Length(AOld);
  Result := '';
  i := 0;
  while i <= Length(S) - oldLen do
  begin
    if Copy(lowerS, i, oldLen) = lowerOld then
    begin
      Result := Result + ANew;
      Inc(i, oldLen);
    end
    else
    begin
      Result := Result + Chr(S[i]);
      Inc(i);
    end;
  end;
  if i < Length(S) then
    Result := Result + Copy(S, i, Length(S) - i);
end;

function FtStrToFloatDef(const S: string; ADefault: Float64): Float64;
begin
  if not TryStrToFloat(S, Result) then
    Result := ADefault;
end;

function FtLastDelimiter(const ADelims, S: string): Int32;
var
  i, j: Int32;
begin
  for i := Length(S) - 1 downto 0 do
    for j := 0 to Length(ADelims) - 1 do
      if S[i] = ADelims[j] then
        Exit(i);
  Result := -1;
end;

function FtRoundTo(AValue: Float64; ADecimals: Int32): Float64;
var
  f: Float64;
  i: Int32;
begin
  f := 1.0;
  for i := 1 to ADecimals do
    f := f * 10.0;
  Result := Round(AValue * f) / f;
end;

function FtFormatFixed(AValue: Float64; ADecimals: Int32): string;
begin
  if ADecimals <= 0 then
    Exit(Format('%.0f', [AValue]));
  Result := Format('%.' + IntToStr(ADecimals) + 'f', [AValue]);
  if Pos('.', Result) >= 0 then
  begin
    while (Length(Result) > 0) and (Result[Length(Result) - 1] = Ord('0')) do
      Result := Copy(Result, 0, Length(Result) - 1);
    if (Length(Result) > 0) and (Result[Length(Result) - 1] = Ord('.')) then
      Result := Copy(Result, 0, Length(Result) - 1);
  end;
end;

function FtReadTextFile(const APath: string): string;
var
  FS: TFileInputStream;
  Len, Got, N: Int32;
  P: ^Byte;
begin
  Result := '';
  FS := TFileInputStream.Create(APath);
  try
    Len := Int32(FS.Size());
    if Len > 0 then
    begin
      SetLength(Result, Len);
      P := Pointer(Result);
      Got := 0;
      while Got < Len do
      begin
        N := FS.Read(P + Got, Len - Got);
        if N <= 0 then
          Break;
        Got := Got + N;
      end;
      if Got < Len then
        SetLength(Result, Got);
    end;
  finally
    FS.Close();
    FS := nil;
  end;
end;

procedure FtWriteTextFile(const APath, AContent: string);
var
  FS: TFileOutputStream;
begin
  FS := TFileOutputStream.Create(APath);
  try
    if Length(AContent) > 0 then
      FS.Write(Pointer(AContent), Length(AContent));
  finally
    FS.Close();
    FS := nil;
  end;
end;

function GetTickCount64(): UInt64;
begin
  Result := UInt64(InstantNow().ToUnixMillis());
end;

function FtColor(R, G, B: Float64; A: Float64 = 1.0): TFtColor;
begin
  Result.R := R;
  Result.G := G;
  Result.B := B;
  Result.A := A;
end;

function FtColorHex(const AHex: string): TFtColor;
var
  clean: string;
  val: UInt32;
begin
  clean := Trim(AHex);
  if (Length(clean) > 0) and (clean[0] = Ord('#')) then
    clean := Copy(clean, 1, Length(clean) - 1);

  if Length(clean) = 6 then
  begin
    val := StrToIntDef('$' + clean, 0);
    Result.R := ((val shr 16) and $FF) / 255.0;
    Result.G := ((val shr 8) and $FF) / 255.0;
    Result.B := (val and $FF) / 255.0;
    Result.A := 1.0;
  end
  else if Length(clean) = 8 then
  begin
    val := StrToIntDef('$' + clean, 0);
    Result.R := ((val shr 24) and $FF) / 255.0;
    Result.G := ((val shr 16) and $FF) / 255.0;
    Result.B := ((val shr 8) and $FF) / 255.0;
    Result.A := (val and $FF) / 255.0;
  end
  else
  begin
    Result.R := 0.0;
    Result.G := 0.0;
    Result.B := 0.0;
    Result.A := 1.0;
  end;
end;

function FtRect(ALeft, ATop, AWidth, AHeight: Int32): TFtRect;
begin
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Width := AWidth;
  Result.Height := AHeight;
end;

function FtControlsInset(ALeft, ARight, ATop, ABottom: Int32): TFtWindowControlsInset;
begin
  Result.Left := ALeft;
  Result.Right := ARight;
  Result.Top := ATop;
  Result.Bottom := ABottom;
end;

end.
