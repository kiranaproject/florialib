{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Core Types, Enums, Geometry & Color Helpers           }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.Types;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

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
    ftcDefault   = FT_CURSOR_DEFAULT,
    ftcIBeam     = FT_CURSOR_IBEAM,
    ftcSizeH     = FT_CURSOR_SIZE_H,
    ftcSizeV     = FT_CURSOR_SIZE_V,
    ftcHand      = FT_CURSOR_HAND,
    ftcCrosshair = FT_CURSOR_CROSSHAIR,
    ftcMove      = FT_CURSOR_MOVE
  );

  TFtWindowType = (
    ftwtNormal       = FT_WINDOW_TYPE_NORMAL,
    ftwtDialog       = FT_WINDOW_TYPE_DIALOG,
    ftwtPopupMenu    = FT_WINDOW_TYPE_POPUP_MENU,
    ftwtDropdownMenu = FT_WINDOW_TYPE_DROPDOWN_MENU,
    ftwtTooltip      = FT_WINDOW_TYPE_TOOLTIP,
    ftwtUtility      = FT_WINDOW_TYPE_UTILITY,
    ftwtDock         = FT_WINDOW_TYPE_DOCK,
    ftwtDesktop      = FT_WINDOW_TYPE_DESKTOP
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
    ftdaNone    = FT_DROP_ACTION_NONE,
    ftdaCopy    = FT_DROP_ACTION_COPY,
    ftdaMove    = FT_DROP_ACTION_MOVE,
    ftdaLink    = FT_DROP_ACTION_LINK,
    ftdaAsk     = FT_DROP_ACTION_ASK,
    ftdaPrivate = FT_DROP_ACTION_PRIVATE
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
    ftmrNone   = FT_MODAL_NONE,
    ftmrOk     = FT_MODAL_OK,
    ftmrCancel = FT_MODAL_CANCEL,
    ftmrYes    = FT_MODAL_YES,
    ftmrNo     = FT_MODAL_NO,
    ftmrAbort  = FT_MODAL_ABORT,
    ftmrRetry  = FT_MODAL_RETRY,
    ftmrIgnore = FT_MODAL_IGNORE,
    ftmrClose  = FT_MODAL_CLOSE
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
    Left, Top, Width, Height: Integer;
  end;

  TFtWindowControlsInset = record
    Left   : Integer;
    Right  : Integer;
    Top    : Integer;
    Bottom : Integer;
  end;

  TFtWindowControlsInsetChangedEvent = procedure(Sender: TObject; const AInset: TFtWindowControlsInset) of object;

  TFtColor = record
    R, G, B, A: Double;
  end;

function FtColor(R, G, B: Double; A: Double = 1.0): TFtColor;
function FtColorHex(const AHex: string): TFtColor;
function FtRect(ALeft, ATop, AWidth, AHeight: Integer): TFtRect;
function FtControlsInset(ALeft, ARight, ATop, ABottom: Integer): TFtWindowControlsInset;

implementation

function FtColor(R, G, B: Double; A: Double = 1.0): TFtColor;
begin
  Result.R := R;
  Result.G := G;
  Result.B := B;
  Result.A := A;
end;

function FtColorHex(const AHex: string): TFtColor;
var
  clean: string;
  val: Cardinal;
begin
  clean := Trim(AHex);
  if (Length(clean) > 0) and (clean[1] = '#') then
    clean := Copy(clean, 2, Length(clean) - 1);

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

function FtRect(ALeft, ATop, AWidth, AHeight: Integer): TFtRect;
begin
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Width := AWidth;
  Result.Height := AHeight;
end;

function FtControlsInset(ALeft, ARight, ATop, ABottom: Integer): TFtWindowControlsInset;
begin
  Result.Left := ALeft;
  Result.Right := ARight;
  Result.Top := ATop;
  Result.Bottom := ABottom;
end;

end.
