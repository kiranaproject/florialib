{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Umbrella Unit                                         }
{                                                                          }
{   Re-exports all major Floria.Toolkit classes, records, enums, events,   }
{   and helper functions for single-unit inclusion (`uses Floria.Toolkit;`).}
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit;


interface

uses
  Classes, SysUtils,
  Floria.Toolkit.Types,
  Floria.Toolkit.Font,
  Floria.Toolkit.Canvas,
  Floria.Toolkit.CSS,
  Floria.Toolkit.Animation,
  Floria.Toolkit.Theme,
  Floria.Toolkit.Icons,
  Floria.Toolkit.Widget,
  Floria.Toolkit.Window,
  Floria.Toolkit.Backend,
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32,
  {$ELSE}
  Floria.Toolkit.Backend.X11,
  Floria.Toolkit.Backend.XCB,
  Floria.Toolkit.Backend.EGL,
  {$ENDIF}
  Floria.Toolkit.Xdnd,
  Floria.Toolkit.GPU,
  Floria.Toolkit.Camera,
  Floria.Toolkit.Widget.Containers,
  Floria.Toolkit.Widget.ScrollBars,
  Floria.Toolkit.Widget.Texts,
  Floria.Toolkit.Widget.TextInputs,
  Floria.Toolkit.Widget.TextAreas,
  Floria.Toolkit.Widget.Buttons,
  Floria.Toolkit.Widget.Switches,
  Floria.Toolkit.Widget.Selectors,
  Floria.Toolkit.Widget.Meters,
  Floria.Toolkit.Widget.Images,
  Floria.Toolkit.Widget.Tabs,
  Floria.Toolkit.Widget.Splitters,
  Floria.Toolkit.Widget.Layouts,
  Floria.Toolkit.Widget.Menus,
  Floria.Toolkit.Widget.PathBars,
  Floria.Toolkit.Widget.UrlBars,
  Floria.Toolkit.Widget.TreeViews,
  Floria.Toolkit.Widget.Tables,
  Floria.Toolkit.Widget.IconViews,
  Floria.Toolkit.Widget.DrawingAreas,
  Floria.Toolkit.Widget.Rulers,
  Floria.Toolkit.Widget.Scrubbers,
  Floria.Toolkit.Dialogs,
  Floria.Toolkit.App;

const
  { Cursor Type Constants }
  FT_CURSOR_DEFAULT   = Floria.Toolkit.Types.FT_CURSOR_DEFAULT;
  FT_CURSOR_IBEAM     = Floria.Toolkit.Types.FT_CURSOR_IBEAM;
  FT_CURSOR_SIZE_H    = Floria.Toolkit.Types.FT_CURSOR_SIZE_H;
  FT_CURSOR_SIZE_V    = Floria.Toolkit.Types.FT_CURSOR_SIZE_V;
  FT_CURSOR_HAND      = Floria.Toolkit.Types.FT_CURSOR_HAND;
  FT_CURSOR_CROSSHAIR = Floria.Toolkit.Types.FT_CURSOR_CROSSHAIR;
  FT_CURSOR_MOVE      = Floria.Toolkit.Types.FT_CURSOR_MOVE;

  { Keyboard Modifier Masks }
  FT_KEY_MOD_SHIFT   = Floria.Toolkit.Types.FT_KEY_MOD_SHIFT;
  FT_KEY_MOD_LOCK    = Floria.Toolkit.Types.FT_KEY_MOD_LOCK;
  FT_KEY_MOD_CONTROL = Floria.Toolkit.Types.FT_KEY_MOD_CONTROL;
  FT_KEY_MOD_ALT     = Floria.Toolkit.Types.FT_KEY_MOD_ALT;

  { Window Types }
  FT_WINDOW_TYPE_NORMAL        = Floria.Toolkit.Types.FT_WINDOW_TYPE_NORMAL;
  FT_WINDOW_TYPE_DIALOG        = Floria.Toolkit.Types.FT_WINDOW_TYPE_DIALOG;
  FT_WINDOW_TYPE_POPUP_MENU    = Floria.Toolkit.Types.FT_WINDOW_TYPE_POPUP_MENU;
  FT_WINDOW_TYPE_DROPDOWN_MENU = Floria.Toolkit.Types.FT_WINDOW_TYPE_DROPDOWN_MENU;
  FT_WINDOW_TYPE_TOOLTIP       = Floria.Toolkit.Types.FT_WINDOW_TYPE_TOOLTIP;
  FT_WINDOW_TYPE_UTILITY       = Floria.Toolkit.Types.FT_WINDOW_TYPE_UTILITY;
  FT_WINDOW_TYPE_DOCK          = Floria.Toolkit.Types.FT_WINDOW_TYPE_DOCK;
  FT_WINDOW_TYPE_DESKTOP       = Floria.Toolkit.Types.FT_WINDOW_TYPE_DESKTOP;

  { Drag-and-Drop Actions & Masks }
  FT_DROP_ACTION_NONE    = Floria.Toolkit.Types.FT_DROP_ACTION_NONE;
  FT_DROP_ACTION_COPY    = Floria.Toolkit.Types.FT_DROP_ACTION_COPY;
  FT_DROP_ACTION_MOVE    = Floria.Toolkit.Types.FT_DROP_ACTION_MOVE;
  FT_DROP_ACTION_LINK    = Floria.Toolkit.Types.FT_DROP_ACTION_LINK;
  FT_DROP_ACTION_ASK     = Floria.Toolkit.Types.FT_DROP_ACTION_ASK;
  FT_DROP_ACTION_PRIVATE = Floria.Toolkit.Types.FT_DROP_ACTION_PRIVATE;

  FT_DND_ALLOW_COPY = Floria.Toolkit.Types.FT_DND_ALLOW_COPY;
  FT_DND_ALLOW_MOVE = Floria.Toolkit.Types.FT_DND_ALLOW_MOVE;
  FT_DND_ALLOW_LINK = Floria.Toolkit.Types.FT_DND_ALLOW_LINK;
  FT_DND_ALLOW_ALL  = Floria.Toolkit.Types.FT_DND_ALLOW_ALL;

  { Modal Results }
  mrNone   = Floria.Toolkit.Types.mrNone;
  mrOk     = Floria.Toolkit.Types.mrOk;
  mrCancel = Floria.Toolkit.Types.mrCancel;
  mrYes    = Floria.Toolkit.Types.mrYes;
  mrNo     = Floria.Toolkit.Types.mrNo;
  mrAbort  = Floria.Toolkit.Types.mrAbort;
  mrRetry  = Floria.Toolkit.Types.mrRetry;
  mrIgnore = Floria.Toolkit.Types.mrIgnore;
  mrClose  = Floria.Toolkit.Types.mrClose;

  FT_MODAL_NONE   = Floria.Toolkit.Types.FT_MODAL_NONE;
  FT_MODAL_OK     = Floria.Toolkit.Types.FT_MODAL_OK;
  FT_MODAL_CANCEL = Floria.Toolkit.Types.FT_MODAL_CANCEL;
  FT_MODAL_YES    = Floria.Toolkit.Types.FT_MODAL_YES;
  FT_MODAL_NO     = Floria.Toolkit.Types.FT_MODAL_NO;
  FT_MODAL_ABORT  = Floria.Toolkit.Types.FT_MODAL_ABORT;
  FT_MODAL_RETRY  = Floria.Toolkit.Types.FT_MODAL_RETRY;
  FT_MODAL_IGNORE = Floria.Toolkit.Types.FT_MODAL_IGNORE;
  FT_MODAL_CLOSE  = Floria.Toolkit.Types.FT_MODAL_CLOSE;

  { Shared Enum Constants }
  ftbsNormal  = Floria.Toolkit.Types.ftbsNormal;
  ftbsHovered = Floria.Toolkit.Types.ftbsHovered;
  ftbsPressed = Floria.Toolkit.Types.ftbsPressed;

  ftcDefault   = Floria.Toolkit.Types.ftcDefault;
  ftcIBeam     = Floria.Toolkit.Types.ftcIBeam;
  ftcSizeH     = Floria.Toolkit.Types.ftcSizeH;
  ftcSizeV     = Floria.Toolkit.Types.ftcSizeV;
  ftcHand      = Floria.Toolkit.Types.ftcHand;
  ftcCrosshair = Floria.Toolkit.Types.ftcCrosshair;
  ftcMove      = Floria.Toolkit.Types.ftcMove;

  ftwtNormal       = Floria.Toolkit.Types.ftwtNormal;
  ftwtDialog       = Floria.Toolkit.Types.ftwtDialog;
  ftwtPopupMenu    = Floria.Toolkit.Types.ftwtPopupMenu;
  ftwtDropdownMenu = Floria.Toolkit.Types.ftwtDropdownMenu;
  ftwtTooltip      = Floria.Toolkit.Types.ftwtTooltip;
  ftwtUtility      = Floria.Toolkit.Types.ftwtUtility;
  ftwtDock         = Floria.Toolkit.Types.ftwtDock;
  ftwtDesktop      = Floria.Toolkit.Types.ftwtDesktop;

  ftasAuto    = Floria.Toolkit.Types.ftasAuto;
  ftasStretch = Floria.Toolkit.Types.ftasStretch;
  ftasStart   = Floria.Toolkit.Types.ftasStart;
  ftasCenter  = Floria.Toolkit.Types.ftasCenter;
  ftasEnd     = Floria.Toolkit.Types.ftasEnd;

  ftbipLeft  = Floria.Toolkit.Types.ftbipLeft;
  ftbipRight = Floria.Toolkit.Types.ftbipRight;
  ftbipTop   = Floria.Toolkit.Types.ftbipTop;
  ftbipOnly  = Floria.Toolkit.Types.ftbipOnly;

  ftwbClose    = Floria.Toolkit.Types.ftwbClose;
  ftwbMinimize = Floria.Toolkit.Types.ftwbMinimize;
  ftwbMaximize = Floria.Toolkit.Types.ftwbMaximize;
  ftwbRestore  = Floria.Toolkit.Types.ftwbRestore;
  ftwbShade    = Floria.Toolkit.Types.ftwbShade;
  ftwbPin      = Floria.Toolkit.Types.ftwbPin;
  ftwbMenu     = Floria.Toolkit.Types.ftwbMenu;
  ftwbAdd      = Floria.Toolkit.Types.ftwbAdd;

  ftwsCircle   = Floria.Toolkit.Types.ftwsCircle;
  ftwsSquircle = Floria.Toolkit.Types.ftwsSquircle;
  ftwsSquare   = Floria.Toolkit.Types.ftwsSquare;

  fttaLeft   = Floria.Toolkit.Types.fttaLeft;
  fttaCenter = Floria.Toolkit.Types.fttaCenter;
  fttaRight  = Floria.Toolkit.Types.fttaRight;

  ftsoNone       = Floria.Toolkit.Types.ftsoNone;
  ftsoAscending  = Floria.Toolkit.Types.ftsoAscending;
  ftsoDescending = Floria.Toolkit.Types.ftsoDescending;

  ftpbmBreadcrumbs = Floria.Toolkit.Types.ftpbmBreadcrumbs;
  ftpbmEdit        = Floria.Toolkit.Types.ftpbmEdit;

  ftizSmall  = Floria.Toolkit.Types.ftizSmall;
  ftizNormal = Floria.Toolkit.Types.ftizNormal;
  ftizLarge  = Floria.Toolkit.Types.ftizLarge;
  ftizHuge   = Floria.Toolkit.Types.ftizHuge;

  ftussSecure   = Floria.Toolkit.Types.ftussSecure;
  ftussInsecure = Floria.Toolkit.Types.ftussInsecure;
  ftussInternal = Floria.Toolkit.Types.ftussInternal;
  ftussFile     = Floria.Toolkit.Types.ftussFile;
  ftussCustom   = Floria.Toolkit.Types.ftussCustom;

  ftoHorizontal = Floria.Toolkit.Types.ftoHorizontal;
  ftoVertical   = Floria.Toolkit.Types.ftoVertical;

  ftsbmNone           = Floria.Toolkit.Types.ftsbmNone;
  ftsbmHorizontalOnly = Floria.Toolkit.Types.ftsbmHorizontalOnly;
  ftsbmVerticalOnly   = Floria.Toolkit.Types.ftsbmVerticalOnly;
  ftsbmAutoBoth       = Floria.Toolkit.Types.ftsbmAutoBoth;

  ftdaNone    = Floria.Toolkit.Types.ftdaNone;
  ftdaCopy    = Floria.Toolkit.Types.ftdaCopy;
  ftdaMove    = Floria.Toolkit.Types.ftdaMove;
  ftdaLink    = Floria.Toolkit.Types.ftdaLink;
  ftdaAsk     = Floria.Toolkit.Types.ftdaAsk;
  ftdaPrivate = Floria.Toolkit.Types.ftdaPrivate;

  ftfdRow    = Floria.Toolkit.Types.ftfdRow;
  ftfdColumn = Floria.Toolkit.Types.ftfdColumn;

  ftjcStart        = Floria.Toolkit.Types.ftjcStart;
  ftjcCenter       = Floria.Toolkit.Types.ftjcCenter;
  ftjcEnd          = Floria.Toolkit.Types.ftjcEnd;
  ftjcSpaceBetween = Floria.Toolkit.Types.ftjcSpaceBetween;
  ftjcSpaceAround  = Floria.Toolkit.Types.ftjcSpaceAround;
  ftjcSpaceEvenly  = Floria.Toolkit.Types.ftjcSpaceEvenly;

  ftaiStretch = Floria.Toolkit.Types.ftaiStretch;
  ftaiStart   = Floria.Toolkit.Types.ftaiStart;
  ftaiCenter  = Floria.Toolkit.Types.ftaiCenter;
  ftaiEnd     = Floria.Toolkit.Types.ftaiEnd;

  ftfwNoWrap      = Floria.Toolkit.Types.ftfwNoWrap;
  ftfwWrap        = Floria.Toolkit.Types.ftfwWrap;
  ftfwWrapReverse = Floria.Toolkit.Types.ftfwWrapReverse;

  ftamTopCenter    = Floria.Toolkit.Types.ftamTopCenter;
  ftamBottomCenter = Floria.Toolkit.Types.ftamBottomCenter;
  ftamTopLeft      = Floria.Toolkit.Types.ftamTopLeft;
  ftamTopRight     = Floria.Toolkit.Types.ftamTopRight;
  ftamBottomLeft   = Floria.Toolkit.Types.ftamBottomLeft;
  ftamBottomRight  = Floria.Toolkit.Types.ftamBottomRight;
  ftamCenter       = Floria.Toolkit.Types.ftamCenter;

  ftismFit     = Floria.Toolkit.Types.ftismFit;
  ftismStretch = Floria.Toolkit.Types.ftismStretch;
  ftismCenter  = Floria.Toolkit.Types.ftismCenter;
  ftismNone    = Floria.Toolkit.Types.ftismNone;

  ftsgHorizontal = Floria.Toolkit.Types.ftsgHorizontal;
  ftsgVertical   = Floria.Toolkit.Types.ftsgVertical;
  ftsgBoth       = Floria.Toolkit.Types.ftsgBoth;

  ftfdtOpen         = Floria.Toolkit.Types.ftfdtOpen;
  ftfdtSave         = Floria.Toolkit.Types.ftfdtSave;
  ftfdtSelectFolder = Floria.Toolkit.Types.ftfdtSelectFolder;

  ftmdCustom   = Floria.Toolkit.Types.ftmdCustom;
  ftmdInfo     = Floria.Toolkit.Types.ftmdInfo;
  ftmdWarning  = Floria.Toolkit.Types.ftmdWarning;
  ftmdError    = Floria.Toolkit.Types.ftmdError;
  ftmdQuestion = Floria.Toolkit.Types.ftmdQuestion;
  ftmdSuccess  = Floria.Toolkit.Types.ftmdSuccess;

  ftmbOk          = Floria.Toolkit.Types.ftmbOk;
  ftmbOkCancel    = Floria.Toolkit.Types.ftmbOkCancel;
  ftmbYesNo       = Floria.Toolkit.Types.ftmbYesNo;
  ftmbYesNoCancel = Floria.Toolkit.Types.ftmbYesNoCancel;
  ftmbRetryCancel = Floria.Toolkit.Types.ftmbRetryCancel;
  ftmbCustom      = Floria.Toolkit.Types.ftmbCustom;

  ftmrNone   = Floria.Toolkit.Types.ftmrNone;
  ftmrOk     = Floria.Toolkit.Types.ftmrOk;
  ftmrCancel = Floria.Toolkit.Types.ftmrCancel;
  ftmrYes    = Floria.Toolkit.Types.ftmrYes;
  ftmrNo     = Floria.Toolkit.Types.ftmrNo;
  ftmrAbort  = Floria.Toolkit.Types.ftmrAbort;
  ftmrRetry  = Floria.Toolkit.Types.ftmrRetry;
  ftmrIgnore = Floria.Toolkit.Types.ftmrIgnore;
  ftmrClose  = Floria.Toolkit.Types.ftmrClose;

  ftruPixels      = Floria.Toolkit.Types.ftruPixels;
  ftruPoints      = Floria.Toolkit.Types.ftruPoints;
  ftruMillimeters = Floria.Toolkit.Types.ftruMillimeters;
  ftruCentimeters = Floria.Toolkit.Types.ftruCentimeters;
  ftruInches      = Floria.Toolkit.Types.ftruInches;

  ftbmSrcOver  = Floria.Toolkit.Types.ftbmSrcOver;
  ftbmAdditive = Floria.Toolkit.Types.ftbmAdditive;
  ftbmMultiply = Floria.Toolkit.Types.ftbmMultiply;
  ftbmScreen   = Floria.Toolkit.Types.ftbmScreen;
  ftbmSrc      = Floria.Toolkit.Types.ftbmSrc;

type
  { Core Records & Enums }
  TFtRect                            = Floria.Toolkit.Types.TFtRect;
  TFtWindowControlsInset             = Floria.Toolkit.Types.TFtWindowControlsInset;
  TFtWindowControlsInsetChangedEvent = Floria.Toolkit.Types.TFtWindowControlsInsetChangedEvent;
  TFtColor                           = Floria.Toolkit.Types.TFtColor;
  TFtButtonState                     = Floria.Toolkit.Types.TFtButtonState;
  TFtCursorType                      = Floria.Toolkit.Types.TFtCursorType;
  TFtWindowType                      = Floria.Toolkit.Types.TFtWindowType;
  TFtAlignSelf                       = Floria.Toolkit.Types.TFtAlignSelf;
  TFtButtonIconPosition              = Floria.Toolkit.Types.TFtButtonIconPosition;
  TFtWindowButtonKind                = Floria.Toolkit.Types.TFtWindowButtonKind;
  TFtWindowButtonStyle               = Floria.Toolkit.Types.TFtWindowButtonStyle;
  TFtTextAlignment                   = Floria.Toolkit.Types.TFtTextAlignment;
  TFtSortOrder                       = Floria.Toolkit.Types.TFtSortOrder;
  TFtIconZoomLevel                   = Floria.Toolkit.Types.TFtIconZoomLevel;
  TFtPathBarMode                     = Floria.Toolkit.Types.TFtPathBarMode;
  TFtUrlSecurityState                = Floria.Toolkit.Types.TFtUrlSecurityState;
  TFtOrientation                     = Floria.Toolkit.Types.TFtOrientation;
  TFtScrollBarMode                   = Floria.Toolkit.Types.TFtScrollBarMode;
  TFtDropAction                      = Floria.Toolkit.Types.TFtDropAction;
  TFtFlexDirection                   = Floria.Toolkit.Types.TFtFlexDirection;
  TFtJustifyContent                  = Floria.Toolkit.Types.TFtJustifyContent;
  TFtAlignItems                      = Floria.Toolkit.Types.TFtAlignItems;
  TFtFlexWrap                        = Floria.Toolkit.Types.TFtFlexWrap;
  TFtAnchorMode                      = Floria.Toolkit.Types.TFtAnchorMode;
  TFtImageScaleMode                  = Floria.Toolkit.Types.TFtImageScaleMode;
  TFtSizeGroupMode                   = Floria.Toolkit.Types.TFtSizeGroupMode;
  TFtRulerUnit                       = Floria.Toolkit.Types.TFtRulerUnit;
  TFtFileDialogType                  = Floria.Toolkit.Types.TFtFileDialogType;
  TFtModalResult                     = Floria.Toolkit.Types.TFtModalResult;
  TFtMessageDialogSeverity           = Floria.Toolkit.Types.TFtMessageDialogSeverity;
  TFtMessageDialogButtons            = Floria.Toolkit.Types.TFtMessageDialogButtons;
  TFtBlendMode                       = Floria.Toolkit.Types.TFtBlendMode;

  { Application, Font & Canvas }
  TFtApp     = Floria.Toolkit.App.TFtApp;
  TFtFont    = Floria.Toolkit.Font.TFtFont;
  TFtFontRef = Floria.Toolkit.Font.TFtFontRef;
  TFtBitmap  = Floria.Toolkit.Canvas.TFtBitmap;
  TFtCanvas  = Floria.Toolkit.Canvas.TFtCanvas;

  { Widgets & Window }
  TFtWidget       = Floria.Toolkit.Widget.TFtWidget;
  TFtCustomWindow = Floria.Toolkit.Window.TFtCustomWindow;
  {$IFDEF WINDOWS}
  TFtWin32Window  = Floria.Toolkit.Backend.Win32.TFtWin32Window;
  {$ELSE}
  TFtX11Window    = Floria.Toolkit.Backend.X11.TFtX11Window;
  TFtEGLWindow    = Floria.Toolkit.Backend.EGL.TFtEGLWindow;
  {$ENDIF}
  TFtWindow       = Floria.Toolkit.Backend.TFtWindow;

  { Window Events & Backend Hooks }
  TFtEventFilterFunc         = Floria.Toolkit.Backend.TFtEventFilterFunc;
  TFtEventFilterEvent        = Floria.Toolkit.Backend.TFtEventFilterEvent;
  TFtTickProc                = Floria.Toolkit.Backend.TFtTickProc;
  TFtTickEvent               = Floria.Toolkit.Backend.TFtTickEvent;
  TFtRuntimeTickEvent        = Floria.Toolkit.Backend.TFtRuntimeTickEvent;
  TFtWindowResizeEvent       = Floria.Toolkit.Window.TFtWindowResizeEvent;
  TFtWindowMouseEvent        = Floria.Toolkit.Window.TFtWindowMouseEvent;
  TFtWindowMouseMoveEvent    = Floria.Toolkit.Window.TFtWindowMouseMoveEvent;
  TFtWindowKeyEvent          = Floria.Toolkit.Window.TFtWindowKeyEvent;
  TFtWindowCloseEvent        = Floria.Toolkit.Window.TFtWindowCloseEvent;
  TFtWindowPopupDismissEvent = Floria.Toolkit.Window.TFtWindowPopupDismissEvent;
  TFtWindowDropEnterEvent    = Floria.Toolkit.Window.TFtWindowDropEnterEvent;
  TFtWindowDropOverEvent     = Floria.Toolkit.Window.TFtWindowDropOverEvent;
  TFtWindowDropLeaveEvent    = Floria.Toolkit.Window.TFtWindowDropLeaveEvent;
  TFtWindowDropDataEvent     = Floria.Toolkit.Window.TFtWindowDropDataEvent;

  { Standard Controls }
  TFtButton           = Floria.Toolkit.Widget.Buttons.TFtButton;
  TFtToggleButton     = Floria.Toolkit.Widget.Buttons.TFtToggleButton;
  TFtWindowButton     = Floria.Toolkit.Widget.Buttons.TFtWindowButton;
  TFtSwitch           = Floria.Toolkit.Widget.Switches.TFtSwitch;
  TFtCheckBox         = Floria.Toolkit.Widget.Selectors.TFtCheckBox;
  TFtRadioButton      = Floria.Toolkit.Widget.Selectors.TFtRadioButton;
  TFtComboBox         = Floria.Toolkit.Widget.Selectors.TFtComboBox;
  TFtSegmentedControl = Floria.Toolkit.Widget.Selectors.TFtSegmentedControl;
  TFtLabel            = Floria.Toolkit.Widget.Texts.TFtLabel;
  TFtTextInput        = Floria.Toolkit.Widget.TextInputs.TFtTextInput;
  TFtTextArea         = Floria.Toolkit.Widget.TextAreas.TFtTextArea;
  TFtSlider           = Floria.Toolkit.Widget.Meters.TFtSlider;
  TFtProgressBar      = Floria.Toolkit.Widget.Meters.TFtProgressBar;
  TFtImage            = Floria.Toolkit.Widget.Images.TFtImage;
  TFtScrollBar        = Floria.Toolkit.Widget.ScrollBars.TFtScrollBar;
  TFtPathBar          = Floria.Toolkit.Widget.PathBars.TFtPathBar;
  TFtUrlBar           = Floria.Toolkit.Widget.UrlBars.TFtUrlBar;

  { Layout Containers }
  TFtContainer    = Floria.Toolkit.Widget.Containers.TFtContainer;
  TFtPanel        = Floria.Toolkit.Widget.Containers.TFtPanel;
  TFtFlexBox      = Floria.Toolkit.Widget.Layouts.TFtFlexBox;
  TFtHBox         = Floria.Toolkit.Widget.Layouts.TFtHBox;
  TFtVBox         = Floria.Toolkit.Widget.Layouts.TFtVBox;
  TFtSpacer       = Floria.Toolkit.Widget.Layouts.TFtSpacer;
  TFtFloatingBar  = Floria.Toolkit.Widget.Layouts.TFtFloatingBar;
  TFtGrid         = Floria.Toolkit.Widget.Layouts.TFtGrid;
  TFtFormGrid     = Floria.Toolkit.Widget.Layouts.TFtFormGrid;
  TFtSplitter     = Floria.Toolkit.Widget.Splitters.TFtSplitter;
  TFtNotebook     = Floria.Toolkit.Widget.Tabs.TFtNotebook;
  TFtTabPage      = Floria.Toolkit.Widget.Tabs.TFtTabPage;
  TFtSizeGroup    = Floria.Toolkit.Widget.Layouts.TFtSizeGroup;

  { Complex Views }
  TFtTreeNode               = Floria.Toolkit.Widget.TreeViews.TFtTreeNode;
  TFtTreeView               = Floria.Toolkit.Widget.TreeViews.TFtTreeView;
  TFtTableColumn            = Floria.Toolkit.Widget.Tables.TFtTableColumn;
  TFtTableRow               = Floria.Toolkit.Widget.Tables.TFtTableRow;
  TFtTable                  = Floria.Toolkit.Widget.Tables.TFtTable;
  TFtIconViewItem           = Floria.Toolkit.Widget.IconViews.TFtIconViewItem;
  TFtIconView               = Floria.Toolkit.Widget.IconViews.TFtIconView;
  TFtTreeNodeSelectEvent    = Floria.Toolkit.Widget.TreeViews.TFtTreeNodeSelectEvent;
  TFtTableSelectEvent       = Floria.Toolkit.Widget.Tables.TFtTableSelectEvent;
  TFtTableActivateEvent     = Floria.Toolkit.Widget.Tables.TFtTableActivateEvent;
  TFtTableColumnClickEvent  = Floria.Toolkit.Widget.Tables.TFtTableColumnClickEvent;
  TFtTableColumnResizeEvent = Floria.Toolkit.Widget.Tables.TFtTableColumnResizeEvent;
  TFtIconSelectEvent        = Floria.Toolkit.Widget.IconViews.TFtIconSelectEvent;
  TFtIconActivateEvent      = Floria.Toolkit.Widget.IconViews.TFtIconActivateEvent;
  TFtIconContextMenuEvent   = Floria.Toolkit.Widget.IconViews.TFtIconContextMenuEvent;

  { Creative Suite }
  TFtDrawingArea = Floria.Toolkit.Widget.DrawingAreas.TFtDrawingArea;
  TFtRuler       = Floria.Toolkit.Widget.Rulers.TFtRuler;
  TFtScrubber    = Floria.Toolkit.Widget.Scrubbers.TFtScrubber;
  TFtCamera2D    = Floria.Toolkit.Camera.TFtCamera2D;

  { Dialogs & Menus }
  TFtDialogType         = Floria.Toolkit.Dialogs.TFtDialogType;
  TFtDialogViewMode     = Floria.Toolkit.Dialogs.TFtDialogViewMode;
  TFtFileDialog         = Floria.Toolkit.Dialogs.TFtFileDialog;
  TFtOpenFileDialog     = Floria.Toolkit.Dialogs.TFtOpenFileDialog;
  TFtSaveFileDialog     = Floria.Toolkit.Dialogs.TFtSaveFileDialog;
  TFtSelectFolderDialog = Floria.Toolkit.Dialogs.TFtSelectFolderDialog;
  TFtMessageDialog      = Floria.Toolkit.Dialogs.TFtMessageDialog;
  TFtMenuItem           = Floria.Toolkit.Widget.Menus.TFtMenuItem;
  TFtContextMenu        = Floria.Toolkit.Widget.Menus.TFtContextMenu;
  TFtMainMenu           = Floria.Toolkit.Widget.Menus.TFtMainMenu;

  { GPU Acceleration }
  TFtPoint2D        = Floria.Toolkit.GPU.TFtPoint2D;
  PFtPoint2D        = Floria.Toolkit.GPU.PFtPoint2D;
  TFtTessMesh       = Floria.Toolkit.GPU.TFtTessMesh;
  TFtRenderBatch    = Floria.Toolkit.GPU.TFtRenderBatch;
  TFtGPUTessellator = Floria.Toolkit.GPU.TFtGPUTessellator;
  TFtGPURenderer    = Floria.Toolkit.GPU.TFtGPURenderer;

{ Global Helper Functions }
function FtApp(): TFtApp; inline;
function FtCreateWindow(W, H: Int32; const Title: string = ''; AType: TFtWindowType = ftwtNormal): TFtCustomWindow; inline;
function FtColor(R, G, B: Float64; A: Float64 = 1.0): TFtColor; inline;
function FtColorHex(const AHex: string): TFtColor; inline;
function FtRect(AX, AY, AW, AH: Int32): TFtRect; inline;
function FtControlsInset(ALeft, ARight, ATop, ABottom: Int32): TFtWindowControlsInset; inline;
function FtPoint2D(AX, AY: Float32): TFtPoint2D; inline;

function FtShowMessage(const AMessage: string; const ATitle: string = ''): Int32; inline;
function FtShowInfo(const ATitle, AInstruction, AMessage: string): Int32; inline;
function FtShowWarning(const ATitle, AInstruction, AMessage: string): Int32; inline;
function FtShowError(const ATitle, AInstruction, AMessage: string; const ADetails: string = ''): Int32; inline;
function FtConfirm(const ATitle, AInstruction, AMessage: string): Boolean; inline;
function FtConfirmWithVerification(const ATitle, AInstruction, AMessage, AVerificationText: string;
  var AVerificationChecked: Boolean): Boolean; inline;
function FtDialogOpenFile(const ATitle: string; const ADir: string = '';
  const AFilter: string = ''): string; inline;
function FtDialogSaveFile(const ATitle: string; const ADir: string = '';
  const ADefaultName: string = ''; const AFilter: string = ''): string; inline;
function FtDialogSelectFolder(const ATitle: string; const ADir: string = ''): string; inline;

implementation

function FtApp(): TFtApp;
begin
  Result := Floria.Toolkit.App.FtApp();
end;

function FtCreateWindow(W, H: Int32; const Title: string; AType: TFtWindowType): TFtCustomWindow;
begin
  Result := Floria.Toolkit.Window.FtCreateWindow(W, H, Title, AType);
end;

function FtColor(R, G, B: Float64; A: Float64): TFtColor;
begin
  Result := Floria.Toolkit.Types.FtColor(R, G, B, A);
end;

function FtColorHex(const AHex: string): TFtColor;
begin
  Result := Floria.Toolkit.Types.FtColorHex(AHex);
end;

function FtRect(AX, AY, AW, AH: Int32): TFtRect;
begin
  Result := Floria.Toolkit.Types.FtRect(AX, AY, AW, AH);
end;

function FtControlsInset(ALeft, ARight, ATop, ABottom: Int32): TFtWindowControlsInset;
begin
  Result := Floria.Toolkit.Types.FtControlsInset(ALeft, ARight, ATop, ABottom);
end;

function FtPoint2D(AX, AY: Float32): TFtPoint2D;
begin
  Result := Floria.Toolkit.GPU.FtPoint2D(AX, AY);
end;

function FtShowMessage(const AMessage: string; const ATitle: string): Int32;
begin
  Result := Floria.Toolkit.Dialogs.FtShowMessage(AMessage, ATitle);
end;

function FtShowInfo(const ATitle, AInstruction, AMessage: string): Int32;
begin
  Result := Floria.Toolkit.Dialogs.FtShowInfo(ATitle, AInstruction, AMessage);
end;

function FtShowWarning(const ATitle, AInstruction, AMessage: string): Int32;
begin
  Result := Floria.Toolkit.Dialogs.FtShowWarning(ATitle, AInstruction, AMessage);
end;

function FtShowError(const ATitle, AInstruction, AMessage: string; const ADetails: string): Int32;
begin
  Result := Floria.Toolkit.Dialogs.FtShowError(ATitle, AInstruction, AMessage, ADetails);
end;

function FtConfirm(const ATitle, AInstruction, AMessage: string): Boolean;
begin
  Result := Floria.Toolkit.Dialogs.FtConfirm(ATitle, AInstruction, AMessage);
end;

function FtConfirmWithVerification(const ATitle, AInstruction, AMessage, AVerificationText: string;
  var AVerificationChecked: Boolean): Boolean;
begin
  Result := Floria.Toolkit.Dialogs.FtConfirmWithVerification(
    ATitle, AInstruction, AMessage, AVerificationText, AVerificationChecked);
end;

function FtDialogOpenFile(const ATitle: string; const ADir: string;
  const AFilter: string): string;
begin
  Result := Floria.Toolkit.Dialogs.FtDialogOpenFile(ATitle, ADir, AFilter);
end;

function FtDialogSaveFile(const ATitle: string; const ADir: string;
  const ADefaultName: string; const AFilter: string): string;
begin
  Result := Floria.Toolkit.Dialogs.FtDialogSaveFile(ATitle, ADir, ADefaultName, AFilter);
end;

function FtDialogSelectFolder(const ATitle: string; const ADir: string): string;
begin
  Result := Floria.Toolkit.Dialogs.FtDialogSelectFolder(ATitle, ADir);
end;

end.
