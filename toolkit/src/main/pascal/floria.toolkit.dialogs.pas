unit Floria.Toolkit.Dialogs;


interface

uses
  Floria.DynLib, SysUtils, Classes, Math, StrUtils, DateUtils, IO.Files, Generics.Collections, Floria.Geometry,
  Floria.Image.Core, Floria.Canvas.CPU, Floria.Font, Floria.Toolkit.Types,
  Floria.SVG.DOM, Floria.SVG.Parser, Floria.SVG.Rasterizer,
  Floria.Toolkit.Widget, Floria.Toolkit.Widget.Buttons, Floria.Toolkit.Widget.TextInputs, Floria.Toolkit.Widget.Texts,
  Floria.Toolkit.Widget.Containers, Floria.Toolkit.Widget.Splitters, Floria.Toolkit.Widget.TreeViews,
  Floria.Toolkit.Widget.Tables, Floria.Toolkit.Widget.IconViews, Floria.Toolkit.Widget.Selectors, Floria.Toolkit.Widget.PathBars,
  Floria.Toolkit.Widget.Layouts, Floria.Toolkit.Widget.Images, Floria.Toolkit.Widget.TextAreas,
  Floria.Toolkit.Window, Floria.Toolkit.Theme, Floria.Toolkit.Icons
  {$IFDEF WINDOWS}
  , Floria.Win32.Shell
  {$ENDIF}
  ;

type
  TFtMessageDialogSeverity = Floria.Toolkit.Types.TFtMessageDialogSeverity;
  TFtMessageDialogButtons = Floria.Toolkit.Types.TFtMessageDialogButtons;

const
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

type

  TFtCustomDialogButton = record
    Text: string;
    ModalResult: Int32;
    IsDefault: Boolean;
    IsDestructive: Boolean;
  end;

  { TFtMessageDialog — customizable alert, confirmation, and prompt dialog }
  TFtMessageDialog = class
  private
    FWindow:               TFtCustomWindow;
    FDialogType:           TFtMessageDialogSeverity;
    FButtonsType:          TFtMessageDialogButtons;
    FTitle:                string;
    FInstruction:          string;
    FMessage:              string;
    FDetails:              string;
    FVerificationText:     string;
    FVerificationChecked:  Boolean;
    FCustomIconSvg:        string;
    FButtons:              array of TFtCustomDialogButton;
    FDefaultResult:        Int32;
    FCancelResult:         Int32;

    { UI Components }
    FRootVBox:             TFtVBox;
    FContentHBox:          TFtHBox;
    FIconWidget:           TFtImage;
    FTextVBox:             TFtVBox;
    FInstructionLabel:     TFtLabel;
    FMessageLabel:         TFtLabel;
    FBtnToggleDetails:     TFtButton;
    FDetailsTextArea:      TFtTextArea;
    FDetailsExpanded:      Boolean;
    FFooterSpacer:         TFtSpacer;
    FFooterHBox:           TFtHBox;
    FVerificationCheckBox: TFtCheckBox;

    procedure SetupDefaultButtons();
    function GetEffectiveTitle(): string;
    function GetDialogIconSvg(): string;
    function MeasureWrappedHeight(const AText: string; AFont: TFtFont; AAvailWidth: Float64): Int32;
    procedure UpdateTextLayoutMetrics();

    procedure HandleButtonClick(Sender: TObject);
    procedure HandleToggleDetails(Sender: TObject);
    procedure HandleVerificationToggle(Sender: TObject; AChecked: Boolean);
    procedure HandleWindowKey(Sender: TObject; AKeySym: UInt32; AIsDown: Boolean);
    procedure HandleWindowResize(Sender: TObject; ANewWidth, ANewHeight: Int32);
  public
    constructor Create(const ATitle, AInstruction, AMessage: string;
      ADialogType: TFtMessageDialogSeverity = ftmdInfo;
      AButtons: TFtMessageDialogButtons = ftmbOk);
    destructor Destroy(); override;

    procedure AddButton(const ACaption: string; AModalResult: Int32;
      AIsDefault: Boolean = False; AIsDestructive: Boolean = False);
    procedure ClearButtons();
    procedure BuildUI();

    function ShowModal(): Int32;

    property Title: string read FTitle write FTitle;
    property Instruction: string read FInstruction write FInstruction;
    property Message: string read FMessage write FMessage;
    property Details: string read FDetails write FDetails;
    property VerificationText: string read FVerificationText write FVerificationText;
    property VerificationChecked: Boolean read FVerificationChecked write FVerificationChecked;
    property CustomIconSvg: string read FCustomIconSvg write FCustomIconSvg;
    property DialogType: TFtMessageDialogSeverity read FDialogType write FDialogType;
    property ButtonsType: TFtMessageDialogButtons read FButtonsType write FButtonsType;
    property DefaultResult: Int32 read FDefaultResult write FDefaultResult;
    property CancelResult: Int32 read FCancelResult write FCancelResult;
    property Window: TFtCustomWindow read FWindow;
    property InstructionLabel: TFtLabel read FInstructionLabel;
    property MessageLabel: TFtLabel read FMessageLabel;
    property DetailsTextArea: TFtTextArea read FDetailsTextArea;
    property BtnToggleDetails: TFtButton read FBtnToggleDetails;
    property FooterHBox: TFtHBox read FFooterHBox;
  end;

  TFtDialogType = (
    fdtOpenFile = 0,
    fdtSaveFile = 1,
    fdtSelectFolder = 2
  );

  TFtDialogViewMode = (
    ftdvmList = 0,
    ftdvmGrid = 1
  );

  TFtPlaceIconKind = (
    pikHome,
    pikDesktop,
    pikDocuments,
    pikDownloads,
    pikPictures,
    pikMusic,
    pikDrive,
    pikVideos,
    pikTrash,
    pikBookmark
  );

  { TFtFileDialog — main file picker window }
  TFtFileDialog = class
  private
    FWindow:          TFtCustomWindow;
    FDialogType:      TFtDialogType;
    FCurrentDir:      string;
    FSelectedPath:    string;
    FFilter:          string;
    FDefaultName:     string;
    FShowHiddenFiles: Boolean;
    FViewMode:        TFtDialogViewMode;

    { Layout containers }
    FRightVBox:    TFtVBox;
    FNavHBox:      TFtHBox;
    FNameHBox:     TFtHBox;
    FBottomHBox:   TFtHBox;

    { Navigation header }
    FBtnBack:      TFtButton;
    FBtnForward:   TFtButton;
    FBtnUp:        TFtButton;
    FBtnHome:      TFtButton;
    FPathBar:      TFtPathBar;
    FBtnNewFolder: TFtButton;
    FBtnHidden:    TFtButton;
    FBtnViewMode:  TFtButton;
    FSearchEntry:  TFtTextInput;
    FSearchFilter: string;

    { Content area }
    FSplitter:    TFtSplitter;
    FPlacesTree:  TFtTreeView;
    FFileTable:   TFtTable;
    FIconView:    TFtIconView;
    FSortCol:     Int32;
    FSortDesc:    Boolean;

    { Bottom bar }
    FLabelName:      TFtLabel;
    FEntryName:      TFtTextInput;
    FLabelType:      TFtLabel;
    FCmbFilter:      TFtComboBox;
    FFilterPatterns: TList<string>;
    FActiveFilterIdx: Int32;
    FStatusLabel:    TFtLabel;
    FBtnAction:      TFtButton;
    FBtnCancel:      TFtButton;

    { History }
    FHistory:   TList<string>;
    FHistoryPos: Int32;

    { Deferred navigation — set inside table callbacks, processed in Execute loop }
    FPendingNavigate: string;

    { Cached icon bitmaps }
    FIconCache:          TDictionary<string, TFloriaImage>;
    FPlaceIcons:         array[TFtPlaceIconKind] of TFloriaImage;
    FPlaceIconsDark:     array[TFtPlaceIconKind] of TFloriaImage;
    FPlaceIconsSelected: array[TFtPlaceIconKind] of TFloriaImage;

    procedure InitIcons();
    procedure FreeIcons();
    function GetCachedIcon(const AIconName: string; ASize: Int32): TFloriaImage;
    procedure ParseFilters();
    function MatchesActiveFilter(const AFileName: string): Boolean;
    procedure UpdateSortIndicators();

    procedure PopulatePlaces();
    procedure RefreshList();
    procedure GoForward();
    procedure GoUp();
    procedure CreateNewFolder();
    procedure CommitSelection();
    procedure SetViewMode(AMode: TFtDialogViewMode);
    procedure UpdateViewModeButton();
    procedure ToggleSearch();
    procedure UpdateNavButtons();
    procedure UpdateToolbarIcons();
    procedure UpdateLayout();
    procedure OnWindowResize(Sender: TObject; NewWidth, NewHeight: Int32);
    procedure HandleSplitterChange(Sender: TObject; Position: Float64);

    { Event handlers }
    procedure HandleBtnBack(Sender: TObject);
    procedure HandleBtnForward(Sender: TObject);
    procedure HandleBtnUp(Sender: TObject);
    procedure HandleBtnHome(Sender: TObject);
    procedure HandleSearchChange(Sender: TObject; const AText: string);
    procedure HandleBtnNewFolder(Sender: TObject);
    procedure HandleBtnHidden(Sender: TObject; AToggled: Boolean);
    procedure HandleBtnViewMode(Sender: TObject);
    procedure HandleFilterChange(Sender: TObject; ASelectedIndex: Int32; const AText: string);
    procedure HandlePathBarNavigate(Sender: TObject; const APath: string);
    procedure HandlePlaceSelect(Sender: TObject; Node: TFtTreeNode);
    procedure HandleFileSelect(Sender: TObject; RowIndex: Int32);
    procedure HandleIconSelect(Sender: TObject; ItemIndex: Int32);
    procedure HandleIconActivate(Sender: TObject; ItemIndex: Int32);
    procedure HandleBtnAction(Sender: TObject);
    procedure HandleBtnCancel(Sender: TObject);
    procedure HandleEntrySubmit(Sender: TObject; const AText: string);
    procedure HandleWindowKey(Sender: TObject; KeySym: UInt32; IsDown: Boolean);
    procedure HandleColumnClick(Sender: TObject; ColumnIndex: Int32);
    procedure HandleFileDoubleClick(Sender: TObject; RowIndex: Int32);
  public
    constructor Create(ADialogType: TFtDialogType);
    destructor Destroy(); override;

    procedure BuildUI();
    procedure NavigateTo(const APath: string);
    procedure GoBack();
    procedure GoHome();
    function Execute(): Boolean;

    property DialogType:      TFtDialogType read FDialogType write FDialogType;
    property Directory:       string read FCurrentDir write FCurrentDir;
    property DefaultName:     string read FDefaultName write FDefaultName;
    property Filter:          string read FFilter write FFilter;
    property ShowHiddenFiles: Boolean read FShowHiddenFiles write FShowHiddenFiles;
    property ViewMode:        TFtDialogViewMode read FViewMode write SetViewMode;
    property SelectedPath:    string read FSelectedPath;
    property Window:          TFtCustomWindow read FWindow;
    property PlacesTree:      TFtTreeView read FPlacesTree;
    property FileTable:       TFtTable read FFileTable;
    property IconView:        TFtIconView read FIconView;
    property PathBar:         TFtPathBar read FPathBar;
    property EntryName:       TFtTextInput read FEntryName;
    property SearchEntry:     TFtTextInput read FSearchEntry;
    property FilterCombo:     TFtComboBox read FCmbFilter;
    property BtnCancel:       TFtButton read FBtnCancel;
    property BtnAction:       TFtButton read FBtnAction;
  end;

  { Convenience subclasses }
  TFtOpenFileDialog = class(TFtFileDialog)
  public
    constructor Create();
  end;

  TFtSaveFileDialog = class(TFtFileDialog)
  public
    constructor Create();
  end;

  TFtSelectFolderDialog = class(TFtFileDialog)
  public
    constructor Create();
  end;

{ Convenience one-shot functions }
function FtDialogOpenFile(const ATitle: string; const ADir: string = '';
  const AFilter: string = ''): string;
function FtDialogSaveFile(const ATitle: string; const ADir: string = '';
  const ADefaultName: string = ''; const AFilter: string = ''): string;
function FtDialogSelectFolder(const ATitle: string; const ADir: string = ''): string;

{ Cross-platform path helpers (exported for unit tests) }
function FtDialogDefaultRootPath(): string;
function FtDialogGetHomeDir(): string;
function FtDialogIsRootPath(const APath: string): Boolean;
function FtDialogNormalizeDir(const APath: string): string;

{ Message Dialog one-shot functions }
function FtShowMessage(const AMessage: string; const ATitle: string = ''): Int32;
function FtShowInfo(const ATitle, AInstruction, AMessage: string): Int32;
function FtShowWarning(const ATitle, AInstruction, AMessage: string): Int32;
function FtShowError(const ATitle, AInstruction, AMessage: string; const ADetails: string = ''): Int32;
function FtConfirm(const ATitle, AInstruction, AMessage: string): Boolean;
function FtConfirmWithVerification(const ATitle, AInstruction, AMessage, AVerificationText: string;
  var AVerificationChecked: Boolean): Boolean;

implementation

{ ───────────────────────────── Helpers ───────────────────────────────────── }

function FtDialogDefaultRootPath(): string;
begin
  {$IFDEF WINDOWS}
  Result := 'C:\';
  {$ELSE}
  Result := '/';
  {$ENDIF}
end;

function FtDialogGetHomeDir(): string;
var
  drv, pth: string;
begin
  Result := GetEnvironmentVariable('HOME');
  if Result = '' then
    Result := GetEnvironmentVariable('USERPROFILE');
  if Result = '' then
  begin
    drv := GetEnvironmentVariable('HOMEDRIVE');
    pth := GetEnvironmentVariable('HOMEPATH');
    if (drv <> '') and (pth <> '') then
      Result := drv + pth;
  end;
  if Result = '' then
    Result := FtDialogDefaultRootPath();
end;

function FtDialogIsRootPath(const APath: string): Boolean;
var
  s: string;
begin
  s := Trim(APath);
  if (s = '') or (s = '/') or (s = '\') then
    Exit(True);
  if (Length(s) = 2) and (s[1] = Ord(':')) then
    Exit(True);
  if (Length(s) = 3) and (s[1] = Ord(':')) and
     ((s[2] = Ord('\')) or (s[2] = Ord('/'))) then
    Exit(True);
  Result := False;
end;

function FtDialogNormalizeDir(const APath: string): string;
var
  s: string;
begin
  s := Trim(APath);
  if FtDialogIsRootPath(s) then
  begin
    if (Length(s) >= 2) and (s[1] = Ord(':')) then
      Result := Copy(s, 0, 2) + '\'
    else
      Result := FtDialogDefaultRootPath();
    Exit;
  end;
  Result := ExcludeTrailingPathDelimiter(s);
  if Result = '' then
    Result := FtDialogDefaultRootPath();
end;

const
  DIALOG_W = 920;
  DIALOG_H = 580;
  MARGIN_X = 12;

type
  TFileEntry = record
    Name:     string;
    IsDir:    Boolean;
    Size:     Int64;
    ModTime:  Int64;
    TypeDesc: string;
    IconName: string;
  end;

function FormatFileSize(ABytes: Int64): string;
const
  KB = 1024;
  MB = 1024 * KB;
  GB = 1024 * MB;
begin
  if ABytes < 0 then
    Result := '--'
  else if ABytes < KB then
    Result := Format('%d B', [ABytes])
  else if ABytes < MB then
    Result := Format('%.1f KB', [ABytes / KB])
  else if ABytes < GB then
    Result := Format('%.1f MB', [ABytes / MB])
  else
    Result := Format('%.2f GB', [ABytes / GB]);
end;

function FormatFileTime(AMillis: Int64): string;
var
  dt: TDateTime;
begin
  dt := MakeInstantUnixMillis(AMillis).ToLocalDateTime(SystemOffset());
  Result := Format('%.4d-%.2d-%.2d %.2d:%.2d',
    [dt.Date.Year, dt.Date.Month, dt.Date.Day, dt.Time.Hour, dt.Time.Minute]);
end;

procedure ResolveFileTypeMeta(const AFileName: string; AIsDir: Boolean;
  out AIconName, ATypeDesc: string);
var
  ext: string;
begin
  if AIsDir then
  begin
    AIconName := 'folder';
    ATypeDesc := 'Folder';
    Exit;
  end;

  ext := LowerCase(ExtractFileExt(AFileName));
  if (ext <> '') and (ext[0] = Ord('.')) then
    Delete(ext, 0, 1);

  if (ext = 'png') or (ext = 'jpg') or (ext = 'jpeg') or (ext = 'bmp') or
     (ext = 'svg') or (ext = 'gif') or (ext = 'webp') or (ext = 'ico') or
     (ext = 'tiff') or (ext = 'tif') or (ext = 'avif') or (ext = 'heic') then
  begin
    AIconName := 'file-image';
    if ext = 'png' then ATypeDesc := 'PNG Image'
    else if (ext = 'jpg') or (ext = 'jpeg') then ATypeDesc := 'JPEG Image'
    else if ext = 'svg' then ATypeDesc := 'SVG Vector Image'
    else if ext = 'webp' then ATypeDesc := 'WebP Image'
    else if ext = 'gif' then ATypeDesc := 'GIF Image'
    else ATypeDesc := 'Image File';
  end
  else if ext = 'pdf' then
  begin
    AIconName := 'file-pdf';
    ATypeDesc := 'PDF Document';
  end
  else if (ext = 'txt') or (ext = 'md') or (ext = 'markdown') or (ext = 'rst') or
          (ext = 'log') or (ext = 'nfo') or (ext = 'tex') then
  begin
    AIconName := 'file-text';
    if (ext = 'md') or (ext = 'markdown') then ATypeDesc := 'Markdown Document'
    else ATypeDesc := 'Plain Text';
  end
  else if (ext = 'doc') or (ext = 'docx') or (ext = 'odt') or (ext = 'rtf') or (ext = 'pages') then
  begin
    AIconName := 'file-document';
    ATypeDesc := 'Word Document';
  end
  else if (ext = 'xls') or (ext = 'xlsx') or (ext = 'ods') or (ext = 'csv') or (ext = 'tsv') then
  begin
    AIconName := 'file-spreadsheet';
    ATypeDesc := 'Spreadsheet';
  end
  else if (ext = 'ppt') or (ext = 'pptx') or (ext = 'odp') or (ext = 'key') then
  begin
    AIconName := 'file-presentation';
    ATypeDesc := 'Presentation';
  end
  else if (ext = 'pas') or (ext = 'pp') or (ext = 'inc') or (ext = 'lpr') or
          (ext = 'c') or (ext = 'h') or (ext = 'cpp') or (ext = 'hpp') or
          (ext = 'rs') or (ext = 'go') or (ext = 'py') or (ext = 'java') or
          (ext = 'js') or (ext = 'ts') or (ext = 'tsx') or (ext = 'jsx') or
          (ext = 'html') or (ext = 'htm') or (ext = 'css') or (ext = 'xml') or
          (ext = 'json') or (ext = 'yaml') or (ext = 'yml') or (ext = 'toml') or
          (ext = 'sql') or (ext = 'ftml') or (ext = 'lua') or (ext = 'rb') then
  begin
    AIconName := 'file-code';
    if (ext = 'pas') or (ext = 'pp') or (ext = 'inc') then ATypeDesc := 'Pascal Source'
    else if (ext = 'c') or (ext = 'h') then ATypeDesc := 'C Source'
    else if (ext = 'cpp') or (ext = 'hpp') then ATypeDesc := 'C++ Source'
    else if ext = 'py' then ATypeDesc := 'Python Script'
    else if ext = 'ftml' then ATypeDesc := 'Floria Markup'
    else if ext = 'json' then ATypeDesc := 'JSON Document'
    else if (ext = 'html') or (ext = 'htm') then ATypeDesc := 'HTML Document'
    else if ext = 'css' then ATypeDesc := 'CSS Stylesheet'
    else if ext = 'xml' then ATypeDesc := 'XML Document'
    else ATypeDesc := 'Source Code';
  end
  else if (ext = 'mp3') or (ext = 'wav') or (ext = 'flac') or (ext = 'ogg') or
          (ext = 'm4a') or (ext = 'aac') or (ext = 'opus') then
  begin
    AIconName := 'file-audio';
    ATypeDesc := 'Audio Track';
  end
  else if (ext = 'mp4') or (ext = 'mkv') or (ext = 'avi') or (ext = 'mov') or
          (ext = 'wmv') or (ext = 'flv') or (ext = 'webm') or (ext = 'm4v') then
  begin
    AIconName := 'file-video';
    ATypeDesc := 'Video Clip';
  end
  else if (ext = 'zip') or (ext = 'tar') or (ext = 'gz') or (ext = 'bz2') or
          (ext = 'xz') or (ext = '7z') or (ext = 'rar') or (ext = 'zst') or (ext = 'tgz') then
  begin
    AIconName := 'file-archive';
    ATypeDesc := 'Archive';
  end
  else if (ext = 'deb') or (ext = 'rpm') or (ext = 'apk') or (ext = 'flatpak') or
          (ext = 'snap') or (ext = 'pkg') or (ext = 'msi') then
  begin
    AIconName := 'file-package';
    ATypeDesc := 'Software Package';
  end
  else if (ext = 'sh') or (ext = 'bash') or (ext = 'zsh') then
  begin
    AIconName := 'file-executable';
    ATypeDesc := 'Shell Script';
  end
  else if (ext = 'exe') or (ext = 'bin') or (ext = 'elf') or (ext = 'appimage') then
  begin
    AIconName := 'file-executable';
    ATypeDesc := 'Executable Program';
  end
  else if (ext = 'ttf') or (ext = 'otf') or (ext = 'woff') or (ext = 'woff2') then
  begin
    AIconName := 'file-font';
    ATypeDesc := 'Font File';
  end
  else if (ext = 'iso') or (ext = 'img') or (ext = 'dmg') or (ext = 'qcow2') or (ext = 'vdi') then
  begin
    AIconName := 'file-disk-image';
    ATypeDesc := 'Disk Image';
  end
  else
  begin
    AIconName := 'file';
    if ext = 'so' then
      ATypeDesc := 'Shared Library'
    else
      ATypeDesc := 'File';
  end;
end;

{ ───────────────────────────── SVG Icons ────────────────────────────────── }

function GetNavBackSvg(ADark: Boolean): string;
begin
  Result := FtGetIconSvg('nav-back', ADark);
end;

function GetNavForwardSvg(ADark: Boolean): string;
begin
  Result := FtGetIconSvg('nav-forward', ADark);
end;

function GetNavUpSvg(ADark: Boolean): string;
begin
  Result := FtGetIconSvg('nav-up', ADark);
end;

function GetNewFolderSvg(ADark: Boolean): string;
begin
  Result := FtGetIconSvg('new-folder', ADark);
end;

function GetHiddenSvg(ADark: Boolean): string;
begin
  Result := FtGetIconSvg('hidden', ADark);
end;

function SvgToImage(const ASvg: string; AW, AH: Int32): TFloriaImage;
var
  doc: TSVGDocument;
begin
  Result := nil;
  if ASvg = '' then Exit;
  try
    doc := TSVGParser.ParseString(ASvg);
    if Assigned(doc) then
    begin
      try
        Result := TFloriaSVGRenderer.RenderToImage(doc, AW, AH, True);
      finally
        doc := nil;
      end;
    end;
  except
    Result := nil;
  end;
end;

{ ─────────────────────── TFtFileDialog ─────────────────────────────────── }

procedure TFtFileDialog.InitIcons();
const
  PLACE_ICON_NAMES: array[TFtPlaceIconKind] of string = (
    'outline-home',
    'outline-desktop',
    'outline-documents',
    'outline-downloads',
    'outline-pictures',
    'outline-music',
    'outline-drive',
    'outline-videos',
    'outline-trash',
    'outline-bookmark'
  );
var
  k: TFtPlaceIconKind;
begin
  if FIconCache = nil then
    FIconCache := TDictionary<string, TFloriaImage>.Create();
  for k := Low(TFtPlaceIconKind) to High(TFtPlaceIconKind) do
  begin
    FPlaceIcons[k] := FtGetIconBitmap(PLACE_ICON_NAMES[k], 16, 16, False);
    FPlaceIconsDark[k] := FtGetIconBitmap(PLACE_ICON_NAMES[k], 16, 16, True);
    FPlaceIconsSelected[k] := FtGetIconBitmap(PLACE_ICON_NAMES[k] + '-white', 16, 16, False);
  end;
end;

procedure TFtFileDialog.FreeIcons();
var
  k: TFtPlaceIconKind;
begin
  FIconCache := nil;
  for k := Low(TFtPlaceIconKind) to High(TFtPlaceIconKind) do
  begin
    if Assigned(FPlaceIcons[k]) then FPlaceIcons[k] := nil;
    if Assigned(FPlaceIconsDark[k]) then FPlaceIconsDark[k] := nil;
    if Assigned(FPlaceIconsSelected[k]) then FPlaceIconsSelected[k] := nil;
  end;
end;

function TFtFileDialog.GetCachedIcon(const AIconName: string; ASize: Int32): TFloriaImage;
var
  key: string;
  bmp: TFloriaImage;
begin
  if FIconCache = nil then
    FIconCache := TDictionary<string, TFloriaImage>.Create();

  key := Format('%s@%d', [AIconName, ASize]);
  if FIconCache.TryGetValue(key, bmp) then
    Exit(bmp);

  bmp := FtGetIconBitmap(AIconName, ASize, ASize, FtGetDarkMode());
  if bmp = nil then
    bmp := FtGetIconBitmap('file', ASize, ASize, FtGetDarkMode());

  FIconCache[key] := bmp;
  Result := bmp;
end;

procedure TFtFileDialog.ParseFilters();
var
  raw, seg, pat, labelPart: string;
  parts: TList<string>;
  i, openP, closeP: Int32;
  hasAllFiles: Boolean;
begin
  if not Assigned(FFilterPatterns) then
    FFilterPatterns := TList<string>.Create()
  else
    FFilterPatterns.Clear();

  if Assigned(FCmbFilter) then
    FCmbFilter.Clear();

  raw := Trim(FFilter);
  if raw = '' then
  begin
    FActiveFilterIdx := 0;
    if Assigned(FCmbFilter) then
    begin
      FCmbFilter.AddItem('All Files (*.*)');
      FFilterPatterns.Add('*.*');
    end;
    Exit;
  end;

  hasAllFiles := False;
  parts := SplitChar(raw, Ord('|'));
  for i := 0 to parts.Count - 1 do
  begin
      seg := Trim(parts[i]);
      if seg = '' then Continue;
      openP := FtLastDelimiter('(', seg);
      closeP := FtLastDelimiter(')', seg);
      if (openP >= 0) and (closeP > openP) then
        pat := Trim(Copy(seg, openP + 1, closeP - openP - 1))
      else if Pos('*', seg) >= 0 then
        pat := seg
      else
        pat := '*.*';

      labelPart := seg;
      if (pat = '*.*') or (pat = '*') then
        hasAllFiles := True;
      if Assigned(FCmbFilter) then
        FCmbFilter.AddItem(labelPart);
      FFilterPatterns.Add(pat);
  end;

  if FFilterPatterns.Count = 0 then
  begin
    if Assigned(FCmbFilter) then
      FCmbFilter.AddItem('All Files (*.*)');
    FFilterPatterns.Add('*.*');
  end
  else if not hasAllFiles then
  begin
    if Assigned(FCmbFilter) then
      FCmbFilter.AddItem('All Files (*.*)');
    FFilterPatterns.Add('*.*');
  end;

  FActiveFilterIdx := 0;
  if Assigned(FCmbFilter) and (FCmbFilter.GetItemCount() > 0) then
    FCmbFilter.SelectedIndex := 0;
end;

function TFtFileDialog.MatchesActiveFilter(const AFileName: string): Boolean;
var
  patStr, tok, lowerName, extPattern: string;
  i, sepPos: Int32;
begin
  Result := True;
  if not Assigned(FFilterPatterns) or (FActiveFilterIdx < 0) or
     (FActiveFilterIdx >= FFilterPatterns.Count) then
    Exit;

  patStr := Trim(FFilterPatterns[FActiveFilterIdx]);
  if (patStr = '') or (patStr = '*.*') or (patStr = '*') then
    Exit;

  lowerName := LowerCase(AFileName);
  Result := False;

  { Patterns can be separated by ';' or spaces, e.g. '*.png;*.jpg' or '*.png *.jpg' }
  patStr := ReplaceAll(patStr, ';', ' ');
  patStr := ReplaceAll(patStr, ',', ' ');
  while patStr <> '' do
  begin
    sepPos := Pos(' ', patStr);
    if sepPos >= 0 then
    begin
      tok := Trim(Copy(patStr, 0, sepPos));
      patStr := Trim(Copy(patStr, sepPos + 1, Length(patStr) - sepPos - 1));
    end
    else
    begin
      tok := Trim(patStr);
      patStr := '';
    end;

    if (tok = '') then Continue;
    if (tok = '*.*') or (tok = '*') then
      Exit(True);

    tok := LowerCase(tok);
    if Pos('*.', tok) = 0 then
    begin
      extPattern := Copy(tok, 1, Length(tok) - 1); { '.ext' }
      if (Length(lowerName) >= Length(extPattern)) and
         (Copy(lowerName, Length(lowerName) - Length(extPattern), Length(extPattern)) = extPattern) then
        Exit(True);
    end
    else if Copy(tok, 0, 1) = '*' then
    begin
      extPattern := Copy(tok, 1, Length(tok) - 1);
      if Pos(extPattern, lowerName) >= 0 then
        Exit(True);
    end
    else if lowerName = tok then
      Exit(True);
  end;

  { Suppress unused warning if needed }
  i := 0;
  if i <> 0 then Result := False;
end;

procedure TFtFileDialog.UpdateSortIndicators();
var
  i: Int32;
begin
  if not Assigned(FFileTable) then Exit;
  for i := 0 to FFileTable.ColumnCount - 1 do
  begin
    if i = FSortCol then
    begin
      if FSortDesc then
        FFileTable.Columns[i].SortOrder := ftsoDescending
      else
        FFileTable.Columns[i].SortOrder := ftsoAscending;
    end
    else
      FFileTable.Columns[i].SortOrder := ftsoNone;
  end;
end;

constructor TFtFileDialog.Create(ADialogType: TFtDialogType);
begin
  inherited Create();
  FDialogType := ADialogType;
  FCurrentDir := FtDialogNormalizeDir(FtDialogGetHomeDir());
  FSelectedPath := '';
  FFilter := '';
  FDefaultName := '';
  FShowHiddenFiles := False;
  FViewMode := ftdvmList;
  FSortCol := 0;
  FSortDesc := False;
  FHistory := TList<string>.Create();
  FHistoryPos := -1;
  FPendingNavigate := '';
  FFilterPatterns := nil;
  FActiveFilterIdx := 0;
  FIconCache := nil;
  InitIcons();
end;

destructor TFtFileDialog.Destroy();
begin
  FreeIcons();
  if Assigned(FFilterPatterns) then
    FFilterPatterns := nil;
  FHistory := nil;
  if Assigned(FWindow) then
    FWindow := nil;
  inherited Destroy();
end;

procedure TFtFileDialog.BuildUI();
var
  title: string;
  actionCaption: string;
  splitterX, btnW: Int32;
  isDark: Boolean;
begin
  if Assigned(FWindow) then Exit;
  case FDialogType of
    fdtOpenFile:     begin title := 'Open File';     actionCaption := 'Open';   end;
    fdtSaveFile:     begin title := 'Save File';     actionCaption := 'Save';   end;
    fdtSelectFolder: begin title := 'Select Folder'; actionCaption := 'Select'; end;
  end;

  isDark := FtGetDarkMode();
  FWindow := FtCreateWindow(DIALOG_W, DIALOG_H, title, ftwtDialog);
  FWindow.SetWindowType(ftwtDialog);
  FWindow.OnResize := @OnWindowResize;
  FWindow.OnWindowKey := @HandleWindowKey;

  { ── Splitter between Sidebar and Right Content (matching filesama proportions) ── }
  splitterX := 190;
  FSplitter := TFtSplitter.Create(FWindow);
  FSplitter.Orientation := ftoHorizontal;
  FSplitter.SplitterPos := splitterX;
  FSplitter.SplitterSize := 4.0;
  FSplitter.MinPane1Size := 140;
  FSplitter.MinPane2Size := 420;
  FSplitter.OnPositionChange := @HandleSplitterChange;

  { ── Places Sidebar (borderless full height with Computer / Devices headers) ── }
  FPlacesTree := TFtTreeView.Create(FWindow);
  FPlacesTree.DrawFrame := False;
  FPlacesTree.PaddingX := 12;
  FPlacesTree.PaddingY := 14;
  FPlacesTree.ItemHeight := 28;
  FPlacesTree.IndentWidth := 16;
  FPlacesTree.OnSelect := @HandlePlaceSelect;

  { ── Right Content VBox ── }
  FRightVBox := TFtVBox.Create(FWindow);
  FRightVBox.Gap := 8.0;

  { ── Row 1: Navigation & Actions toolbar (matching filesama toolbar) ── }
  FNavHBox := TFtHBox.Create(FRightVBox);
  FNavHBox.Height := 34;
  FNavHBox.FlexGrow := 0.0;
  FNavHBox.Gap := 4.0;
  FNavHBox.AlignItems := ftaiCenter;

  FBtnBack := TFtButton.Create(FNavHBox);
  FBtnBack.SetBounds(0, 0, 30, 30);
  FBtnBack.PreferredWidth := 30;
  FBtnBack.PreferredHeight := 30;
  FBtnBack.Text := '';
  FBtnBack.Hint := 'Back (Alt+Left, Backspace)';
  FBtnBack.IconPosition := ftbipOnly;
  FBtnBack.IconWidth := 16;
  FBtnBack.IconHeight := 16;
  FBtnBack.LoadIconFromSVG(GetNavBackSvg(isDark));
  FBtnBack.OnClick := @HandleBtnBack;

  FBtnForward := TFtButton.Create(FNavHBox);
  FBtnForward.SetBounds(0, 0, 30, 30);
  FBtnForward.PreferredWidth := 30;
  FBtnForward.PreferredHeight := 30;
  FBtnForward.Text := '';
  FBtnForward.Hint := 'Forward (Alt+Right)';
  FBtnForward.IconPosition := ftbipOnly;
  FBtnForward.IconWidth := 16;
  FBtnForward.IconHeight := 16;
  FBtnForward.LoadIconFromSVG(GetNavForwardSvg(isDark));
  FBtnForward.OnClick := @HandleBtnForward;

  FBtnUp := TFtButton.Create(FNavHBox);
  FBtnUp.SetBounds(0, 0, 30, 30);
  FBtnUp.PreferredWidth := 30;
  FBtnUp.PreferredHeight := 30;
  FBtnUp.Text := '';
  FBtnUp.Hint := 'Parent Directory (Alt+Up)';
  FBtnUp.IconPosition := ftbipOnly;
  FBtnUp.IconWidth := 16;
  FBtnUp.IconHeight := 16;
  FBtnUp.LoadIconFromSVG(GetNavUpSvg(isDark));
  FBtnUp.OnClick := @HandleBtnUp;

  FBtnHome := TFtButton.Create(FNavHBox);
  FBtnHome.SetBounds(0, 0, 30, 30);
  FBtnHome.PreferredWidth := 30;
  FBtnHome.PreferredHeight := 30;
  FBtnHome.Text := '';
  FBtnHome.Hint := 'Home (Alt+Home)';
  FBtnHome.IconPosition := ftbipOnly;
  FBtnHome.IconWidth := 16;
  FBtnHome.IconHeight := 16;
  FBtnHome.LoadIconFromSVG(FtGetIconSvg('outline-home', isDark));
  FBtnHome.OnClick := @HandleBtnHome;

  FPathBar := TFtPathBar.CreateWithPath(FNavHBox, FCurrentDir);
  FPathBar.Height := 30;
  FPathBar.PreferredHeight := 30;
  FPathBar.FlexGrow := 1.0;
  FPathBar.RootDisplayName := 'Filesystem';
  FPathBar.OnNavigate := @HandlePathBarNavigate;

  FBtnNewFolder := TFtButton.Create(FNavHBox);
  FBtnNewFolder.SetBounds(0, 0, 30, 30);
  FBtnNewFolder.PreferredWidth := 30;
  FBtnNewFolder.PreferredHeight := 30;
  FBtnNewFolder.Text := '';
  FBtnNewFolder.Hint := 'New Folder (Ctrl+Shift+N)';
  FBtnNewFolder.IconPosition := ftbipOnly;
  FBtnNewFolder.IconWidth := 16;
  FBtnNewFolder.IconHeight := 16;
  FBtnNewFolder.LoadIconFromSVG(GetNewFolderSvg(isDark));
  FBtnNewFolder.OnClick := @HandleBtnNewFolder;

  FBtnHidden := TFtButton.Create(FNavHBox);
  FBtnHidden.SetBounds(0, 0, 30, 30);
  FBtnHidden.PreferredWidth := 30;
  FBtnHidden.PreferredHeight := 30;
  FBtnHidden.Text := '';
  FBtnHidden.Hint := 'Show Hidden Files (Ctrl+H)';
  FBtnHidden.CanToggle := True;
  FBtnHidden.Toggled := FShowHiddenFiles;
  FBtnHidden.IconPosition := ftbipOnly;
  FBtnHidden.IconWidth := 16;
  FBtnHidden.IconHeight := 16;
  FBtnHidden.LoadIconFromSVG(GetHiddenSvg(isDark));
  FBtnHidden.OnToggle := @HandleBtnHidden;

  { Single view mode toggle button matching filesama }
  FBtnViewMode := TFtButton.Create(FNavHBox);
  FBtnViewMode.SetBounds(0, 0, 30, 30);
  FBtnViewMode.PreferredWidth := 30;
  FBtnViewMode.PreferredHeight := 30;
  FBtnViewMode.Text := '';
  FBtnViewMode.IconPosition := ftbipOnly;
  FBtnViewMode.IconWidth := 16;
  FBtnViewMode.IconHeight := 16;
  FBtnViewMode.OnClick := @HandleBtnViewMode;
  UpdateViewModeButton();

  FSearchEntry := TFtTextInput.Create(FNavHBox);
  FSearchEntry.SetBounds(0, 0, 150, 30);
  FSearchEntry.Height := 30;
  FSearchEntry.PreferredWidth := 150;
  FSearchEntry.PreferredHeight := 30;
  FSearchEntry.FlexGrow := 0.0;
  FSearchEntry.Placeholder := 'Filter...';
  FSearchEntry.Hint := 'Filter files (Ctrl+F)';
  FSearchEntry.OnChange := @HandleSearchChange;

  { ── Row 2: Borderless File Table (List View) ── }
  FFileTable := TFtTable.Create(FRightVBox);
  FFileTable.FlexGrow := 1.0;
  FFileTable.Visible := (FViewMode = ftdvmList);
  FFileTable.DrawFrame := False;
  FFileTable.HeaderHeight := 28;
  FFileTable.RowHeight := 26;
  FFileTable.AllowColumnResize := True;
  FFileTable.ZebraStriping := True;
  FFileTable.ShowGridLines := False;
  FFileTable.OnSelect := @HandleFileSelect;
  FFileTable.OnColumnClick := @HandleColumnClick;
  FFileTable.OnActivate := @HandleFileDoubleClick;

  { Columns matching filesama: Name, Size, Modified, Type }
  FFileTable.AddColumn('Name', 310, fttaLeft);
  FFileTable.AddColumn('Size', 85, fttaRight);
  FFileTable.AddColumn('Modified', 152, fttaLeft);
  FFileTable.AddColumn('Type', 135, fttaLeft);
  FFileTable.Columns[0].MinWidth := 140;
  FFileTable.Columns[1].MinWidth := 70;
  FFileTable.Columns[2].MinWidth := 120;
  FFileTable.Columns[3].MinWidth := 80;
  UpdateSortIndicators();

  { ── Row 2b: Borderless Icon / Grid View ── }
  FIconView := TFtIconView.Create(FRightVBox);
  FIconView.FlexGrow := 1.0;
  FIconView.Visible := (FViewMode = ftdvmGrid);
  FIconView.DrawFrame := False;
  FIconView.ZoomLevel := ftizNormal;
  FIconView.OnSelect := @HandleIconSelect;
  FIconView.OnActivate := @HandleIconActivate;

  { ── Row 3: File Name / Save As input bar beneath file view ── }
  FNameHBox := TFtHBox.Create(FRightVBox);
  FNameHBox.Height := 30;
  FNameHBox.FlexGrow := 0.0;
  FNameHBox.Gap := 8.0;
  FNameHBox.AlignItems := ftaiCenter;

  FLabelName := TFtLabel.Create(FNameHBox);
  case FDialogType of
    fdtSaveFile:     FLabelName.Text := 'Save as:';
    fdtSelectFolder: FLabelName.Text := 'Folder:';
    else             FLabelName.Text := 'File name:';
  end;
  FLabelName.SetBounds(0, 0, 74, 24);
  FLabelName.FlexGrow := 0.0;

  FEntryName := TFtTextInput.CreateWithText(FNameHBox, FDefaultName);
  if (FDialogType = fdtSelectFolder) and (FDefaultName = '') then
    FEntryName.Text := FCurrentDir;
  FEntryName.Height := 30;
  FEntryName.FlexGrow := 1.0;
  FEntryName.OnSubmit := @HandleEntrySubmit;

  { ── Row 4: Bottom bar (Filter / Item Summary + Cancel / Primary Action) ── }
  FBottomHBox := TFtHBox.Create(FRightVBox);
  FBottomHBox.Height := 32;
  FBottomHBox.FlexGrow := 0.0;
  FBottomHBox.Gap := 8.0;
  FBottomHBox.AlignItems := ftaiCenter;

  FLabelType := TFtLabel.Create(FBottomHBox);
  FLabelType.Text := 'Filter:';
  FLabelType.SetBounds(0, 0, 44, 24);
  FLabelType.Visible := (Trim(FFilter) <> '');

  FCmbFilter := TFtComboBox.Create(FBottomHBox);
  FCmbFilter.SetBounds(0, 0, 210, 30);
  FCmbFilter.PreferredWidth := 210;
  FCmbFilter.PreferredHeight := 30;
  FCmbFilter.Visible := (Trim(FFilter) <> '');
  FCmbFilter.OnChange := @HandleFilterChange;
  ParseFilters();

  FStatusLabel := TFtLabel.Create(FBottomHBox);
  FStatusLabel.Text := '';
  FStatusLabel.SetBounds(0, 0, 240, 20);
  FStatusLabel.Visible := (Trim(FFilter) = '');
  if isDark then
    FStatusLabel.InlineStyle := 'color: #94a3b8; font-size: 11px;'
  else
    FStatusLabel.InlineStyle := 'color: #64748b; font-size: 11px;';

  TFtSpacer.Create(FBottomHBox).FlexGrow := 1.0;

  FBtnCancel := TFtButton.Create(FBottomHBox);
  FBtnCancel.Text := 'Cancel';
  FBtnCancel.SetBounds(0, 0, 80, 30);
  FBtnCancel.PreferredWidth := 80;
  FBtnCancel.PreferredHeight := 30;
  FBtnCancel.OnClick := @HandleBtnCancel;

  FBtnAction := TFtButton.Create(FBottomHBox);
  FBtnAction.Text := actionCaption;
  btnW := Max(80, Round(FBtnAction.GetPreferredWidth() + 24));
  FBtnAction.SetBounds(0, 0, btnW, 30);
  FBtnAction.PreferredWidth := btnW;
  FBtnAction.PreferredHeight := 30;
  FBtnAction.OnClick := @HandleBtnAction;

  { Apply initial positions and layout }
  UpdateLayout();

  { Initialize navigation history with the initial directory }
  FHistory.Clear();
  FHistory.Add(FCurrentDir);
  FHistoryPos := 0;

  { Populate places sidebar and initial directory }
  PopulatePlaces();
  RefreshList();
  UpdateNavButtons();

  FWindow.InvalidateStyle();
  FWindow.Invalidate();
end;

procedure TFtFileDialog.PopulatePlaces();
var
  homeDir, bkmkFile, line, uri, bLabel, bPath, sub, dev, mnt, hexStr: string;
  compNode, devNode, node: TFtTreeNode;
  i, spacePos, codeVal, devCount, li: Int32;
  content: string;
  lines: TList<string>;
  seenMounts: TList<string>;

  procedure FreeAllNodeData(ANode: TFtTreeNode);
  var
    j: Int32;
  begin
    if ANode = nil then Exit;
    if Assigned(ANode.Data) then
    begin
      FreeMem(ANode.Data);
      ANode.Data := nil;
    end;
    for j := 0 to ANode.ChildCount - 1 do
      FreeAllNodeData(ANode.Children[j]);
  end;

  procedure AddPlace(AParent: TFtTreeNode; const ALabel, APath: string; AKind: TFtPlaceIconKind);
  var
    pathBuf: PChar;
  begin
    if (APath <> homeDir) and (not FtDialogIsRootPath(APath)) and not DirectoryExists(APath) then
      Exit;
    node := FPlacesTree.AddNode(ALabel, AParent);
    node.Expanded := True;
    node.Icon := FPlaceIcons[AKind];
    node.IconDark := FPlaceIconsDark[AKind];
    node.IconSelected := FPlaceIconsSelected[AKind];
    pathBuf := GetMem(Length(APath) + 1);
    Move(PByte(PChar(APath))^, PByte(pathBuf)^, Length(APath));
    (PByte(pathBuf) + Length(APath))^ := 0;
    node.Data := pathBuf;
  end;

  function DecodeUri(const AUri: string): string;
  var
    s: string;
    p: Int32;
  begin
    s := Trim(AUri);
    if Pos('file://localhost/', s) = 0 then
      s := Copy(s, 16, Length(s) - 16)
    else if Pos('file://localhost', s) = 0 then
      s := Copy(s, 16, Length(s) - 16)
    else if Pos('file:///', s) = 0 then
      s := Copy(s, 7, Length(s) - 7)
    else if Pos('file://', s) = 0 then
      s := Copy(s, 7, Length(s) - 7);

    Result := '';
    p := 0;
    while p < Length(s) do
    begin
      if (s[p] = Ord('%')) and (p + 2 < Length(s)) then
      begin
        hexStr := '$' + Copy(s, p + 1, 2);
        codeVal := StrToIntDef(hexStr, -1);
        if codeVal >= 0 then
        begin
          Result := Result + Chr(codeVal);
          Inc(p, 3);
          Continue;
        end;
      end;
      Result := Result + Chr(s[p]);
      Inc(p);
    end;
  end;

  function DecodeMountEscape(const S: string): string;
  begin
    Result := ReplaceAll(S, '\040', ' ');
    Result := ReplaceAll(Result, '\011', #9);
    Result := ReplaceAll(Result, '\012', #10);
    Result := ReplaceAll(Result, '\134', '\');
  end;

begin
  if Assigned(FPlacesTree.Root) then
  begin
    for i := 0 to FPlacesTree.Root.ChildCount - 1 do
      FreeAllNodeData(FPlacesTree.Root.Children[i]);
  end;
  FPlacesTree.Clear();
  homeDir := FtDialogNormalizeDir(FtDialogGetHomeDir());

  { Section 1: Computer (matching filesama sidebar) }
  compNode := FPlacesTree.AddNode('Computer');
  compNode.IsHeader := True;
  compNode.Expanded := True;

  AddPlace(compNode, 'Home',      homeDir, pikHome);
  AddPlace(compNode, 'Desktop',   IncludeTrailingPathDelimiter(homeDir) + 'Desktop', pikDesktop);
  AddPlace(compNode, 'Documents', IncludeTrailingPathDelimiter(homeDir) + 'Documents', pikDocuments);
  AddPlace(compNode, 'Downloads', IncludeTrailingPathDelimiter(homeDir) + 'Downloads', pikDownloads);
  AddPlace(compNode, 'Pictures',  IncludeTrailingPathDelimiter(homeDir) + 'Pictures', pikPictures);
  AddPlace(compNode, 'Music',     IncludeTrailingPathDelimiter(homeDir) + 'Music', pikMusic);
  AddPlace(compNode, 'Videos',    IncludeTrailingPathDelimiter(homeDir) + 'Videos', pikVideos);
  {$IFNDEF WINDOWS}
  AddPlace(compNode, 'Root',      '/', pikDrive);
  AddPlace(compNode, 'Trash',     homeDir + '/.local/share/Trash/files', pikTrash);

  { Bookmarks from ~/.config/gtk-3.0/bookmarks }
  bkmkFile := homeDir + '/.config/gtk-3.0/bookmarks';
  if FileExists(bkmkFile) then
  begin
    content := FtReadTextFile(bkmkFile);
    lines := SplitLines(content);
    for li := 0 to lines.Count - 1 do
    begin
      line := Trim(lines[li]);
      if (line = '') or (line[0] = Ord('#')) then Continue;
      if Pos('file://', line) = 0 then Continue;
      spacePos := Pos(' ', line);
      if spacePos >= 0 then
      begin
        uri := Copy(line, 0, spacePos);
        bLabel := Trim(Copy(line, spacePos + 1, Length(line) - spacePos - 1));
      end
      else
      begin
        uri := line;
        bLabel := '';
      end;
      bPath := DecodeUri(uri);
      if bLabel = '' then
        bLabel := ExtractFileName(bPath);
      if bLabel = '' then
        bLabel := bPath;
      if (bPath <> homeDir) and
         (bPath <> homeDir + '/Desktop') and
         (bPath <> homeDir + '/Documents') and
         (bPath <> homeDir + '/Downloads') and
         (bPath <> homeDir + '/Pictures') and
         (bPath <> homeDir + '/Music') and
         (bPath <> homeDir + '/Videos') and
         DirectoryExists(bPath) then
        AddPlace(compNode, bLabel, bPath, pikBookmark);
    end;
  end;
  {$ENDIF}

  { Section 2: Devices / Mounts }
  devNode := FPlacesTree.AddNode('Devices');
  devNode.IsHeader := True;
  devNode.Expanded := True;
  devCount := 0;

  {$IFDEF WINDOWS}
  begin
    for li := 0 to High(Win32GetLogicalDriveList()) do
    begin
      mnt := Win32GetLogicalDriveList()[li];
      if DirectoryExists(mnt) then
      begin
        bLabel := 'Drive (' + Copy(mnt, 0, 2) + ')';
        AddPlace(devNode, bLabel, mnt, pikDrive);
        Inc(devCount);
      end;
    end;
    if devCount = 0 then
      AddPlace(devNode, 'Drive (C:)', 'C:\', pikDrive);
  end;
  {$ELSE}
  seenMounts := TList<string>.Create();
  try
    seenMounts.Add('/');
    if FileExists('/proc/mounts') then
    begin
      content := FtReadTextFile('/proc/mounts');
      lines := SplitLines(content);
      for li := 0 to lines.Count - 1 do
      begin
          line := Trim(lines[li]);
          if line = '' then Continue;
          spacePos := Pos(' ', line);
          if spacePos < 0 then Continue;
          dev := Copy(line, 0, spacePos);
          sub := Trim(Copy(line, spacePos + 1, Length(line) - spacePos - 1));
          spacePos := Pos(' ', sub);
          if spacePos < 0 then Continue;
          mnt := DecodeMountEscape(Copy(sub, 0, spacePos));

          if (Pos('/media/', mnt) = 0) or
             (Pos('/run/media/', mnt) = 0) or
             (Pos('/mnt/', mnt) = 0) then
          begin
            if (seenMounts.IndexOf(mnt) < 0) and DirectoryExists(mnt) then
            begin
              seenMounts.Add(mnt);
              bLabel := ExtractFileName(mnt);
              if bLabel = '' then bLabel := mnt;
              AddPlace(devNode, bLabel, mnt, pikDrive);
              Inc(devCount);
            end;
          end;
      end;
    end;
  finally
    seenMounts := nil;
  end;

  if devCount = 0 then
    AddPlace(devNode, 'File System', '/', pikDrive);
  {$ENDIF}

  FPlacesTree.RebuildVisibleNodes();
end;

procedure TFtFileDialog.RefreshList();
var
  Dirs, Files: array of TFileEntry;
  DirCount, FileCount, r, i: Int32;
  entry: TFileEntry;
  rowIdx: Int32;
  entries: TList<TDirEntry>;
  de: TDirEntry;

  function CompareEntries(const A, B: TFileEntry): Int32;
  begin
    case FSortCol of
      1: begin
           if A.Size < B.Size then Result := -1
           else if A.Size > B.Size then Result := 1
           else Result := CompareText(A.Name, B.Name);
         end;
      2: begin
           if A.ModTime < B.ModTime then Result := -1
           else if A.ModTime > B.ModTime then Result := 1
           else Result := CompareText(A.Name, B.Name);
         end;
      3: begin
           Result := CompareText(A.TypeDesc, B.TypeDesc);
           if Result = 0 then
             Result := CompareText(A.Name, B.Name);
         end;
      else
        Result := CompareText(A.Name, B.Name);
    end;
    if FSortDesc then
      Result := -Result;
  end;

  procedure SortEntries(var Arr: array of TFileEntry; Count: Int32);
  var
    ii, jj: Int32;
    tmp: TFileEntry;
  begin
    for ii := 0 to Count - 2 do
      for jj := 0 to Count - 2 - ii do
        if CompareEntries(Arr[jj], Arr[jj + 1]) > 0 then
        begin
          tmp := Arr[jj];
          Arr[jj] := Arr[jj + 1];
          Arr[jj + 1] := tmp;
        end;
  end;

begin
  FFileTable.Clear();
  if Assigned(FIconView) then
    FIconView.Clear();
  DirCount := 0;
  FileCount := 0;
  SetLength(Dirs, 0);
  SetLength(Files, 0);

  if not DirectoryExists(FCurrentDir) then
  begin
    if Assigned(FStatusLabel) then
      FStatusLabel.Text := '0 items';
    Exit;
  end;

  entries := ListDirectory(FCurrentDir);
  for i := 0 to entries.Count - 1 do
  begin
      de := entries[i];
      if (de.Name = '.') or (de.Name = '..') then
        Continue;
      if (not FShowHiddenFiles) and (Length(de.Name) > 0) and (de.Name[0] = Ord('.')) then
        Continue;
      if (FSearchFilter <> '') and (Pos(LowerCase(FSearchFilter), LowerCase(de.Name)) < 0) then
        Continue;

      entry.Name := de.Name;
      entry.IsDir := de.Kind = fkDirectory;
      entry.Size := de.Size;
      entry.ModTime := de.ModifiedMillis;

      if (not entry.IsDir) and (not MatchesActiveFilter(entry.Name)) then
        Continue;

      ResolveFileTypeMeta(entry.Name, entry.IsDir, entry.IconName, entry.TypeDesc);

      if entry.IsDir then
      begin
        Inc(DirCount);
        SetLength(Dirs, DirCount);
        Dirs[DirCount - 1] := entry;
      end
      else
      begin
        Inc(FileCount);
        SetLength(Files, FileCount);
        Files[FileCount - 1] := entry;
      end;
  end;

  SortEntries(Dirs, DirCount);
  SortEntries(Files, FileCount);
  UpdateSortIndicators();

  { Insert directories first }
  for i := 0 to DirCount - 1 do
  begin
    rowIdx := FFileTable.AddRow([Dirs[i].Name, '--', FormatFileTime(Dirs[i].ModTime), Dirs[i].TypeDesc]);
    TFtTableRow(FFileTable.Rows[rowIdx]).Tag := 1;
    FFileTable.SetCellIcon(rowIdx, 0, GetCachedIcon('folder', 16));

    if Assigned(FIconView) then
    begin
      rowIdx := FIconView.AddItem(Dirs[i].Name, GetCachedIcon('folder', 48), 'folder');
      FIconView.Items[rowIdx].Tag := 1;
    end;
  end;

  { Insert files }
  for i := 0 to FileCount - 1 do
  begin
    rowIdx := FFileTable.AddRow([Files[i].Name,
      FormatFileSize(Files[i].Size),
      FormatFileTime(Files[i].ModTime),
      Files[i].TypeDesc]);
    TFtTableRow(FFileTable.Rows[rowIdx]).Tag := 0;
    FFileTable.SetCellIcon(rowIdx, 0, GetCachedIcon(Files[i].IconName, 16));

    if Assigned(FIconView) then
    begin
      rowIdx := FIconView.AddItem(Files[i].Name, GetCachedIcon(Files[i].IconName, 48), Files[i].IconName);
      FIconView.Items[rowIdx].Tag := 0;
      FIconView.Items[rowIdx].SubText := FormatFileSize(Files[i].Size);
    end;
  end;

  if Assigned(FStatusLabel) then
    FStatusLabel.Text := Format('%d items (%d folders, %d files)',
      [DirCount + FileCount, DirCount, FileCount]);

  FFileTable.Invalidate();
  if Assigned(FIconView) then
    FIconView.Invalidate();
end;

procedure TFtFileDialog.NavigateTo(const APath: string);
var
  absPath: string;
begin
  absPath := FtDialogNormalizeDir(APath);

  if not DirectoryExists(absPath) then
    Exit;

  { Do not push duplicate if already at this path }
  if (FHistory.Count > 0) and (FHistoryPos >= 0) and (FHistoryPos < FHistory.Count) and
     (FHistory[FHistoryPos] = absPath) then
    Exit;

  { Prune forward history }
  while FHistory.Count > FHistoryPos + 1 do
    FHistory.Delete(FHistory.Count - 1);

  FHistory.Add(absPath);
  Inc(FHistoryPos);

  FCurrentDir := absPath;
  FPathBar.NavigateTo(absPath);
  RefreshList();
  UpdateNavButtons();

  if FDialogType = fdtSelectFolder then
    FEntryName.Text := absPath
  else
    FEntryName.Text := '';
end;

procedure TFtFileDialog.GoBack();
begin
  if FHistoryPos > 0 then
  begin
    Dec(FHistoryPos);
    FCurrentDir := FHistory[FHistoryPos];
    FPathBar.NavigateTo(FCurrentDir);
    RefreshList();
    UpdateNavButtons();
  end;
end;

procedure TFtFileDialog.GoForward();
begin
  if FHistoryPos < FHistory.Count - 1 then
  begin
    Inc(FHistoryPos);
    FCurrentDir := FHistory[FHistoryPos];
    FPathBar.NavigateTo(FCurrentDir);
    RefreshList();
    UpdateNavButtons();
  end;
end;

procedure TFtFileDialog.GoUp();
var
  parent: string;
begin
  if FtDialogIsRootPath(FCurrentDir) then Exit;
  parent := ExtractFileDir(ExcludeTrailingPathDelimiter(FCurrentDir));
  if parent = '' then
    parent := FtDialogDefaultRootPath()
  else
    parent := FtDialogNormalizeDir(parent);
  if parent <> FCurrentDir then
    NavigateTo(parent);
end;

procedure TFtFileDialog.GoHome();
begin
  NavigateTo(FtDialogGetHomeDir());
end;

procedure TFtFileDialog.CreateNewFolder();
var
  basePath, candidate: string;
  suffix: Int32;
begin
  basePath := IncludeTrailingPathDelimiter(FCurrentDir) + 'New Folder';
  candidate := basePath;
  suffix := 2;
  while DirectoryExists(candidate) or FileExists(candidate) do
  begin
    candidate := basePath + ' (' + IntToStr(suffix) + ')';
    Inc(suffix);
  end;
  try
    ForceDirectories(candidate);
    RefreshList();
  except
    { Ignore folder creation errors in protected directories }
  end;
end;

procedure TFtFileDialog.CommitSelection();
var
  selIdx: Int32;
  selName, typedName: string;
  fullPath: string;
begin
  if FDialogType = fdtSelectFolder then
  begin
    typedName := Trim(FEntryName.Text);
    if (typedName <> '') and DirectoryExists(typedName) then
      FSelectedPath := FtDialogNormalizeDir(typedName)
    else
      FSelectedPath := FCurrentDir;
    if FSelectedPath = '' then
      FSelectedPath := FtDialogDefaultRootPath();
    FWindow.ModalResult := mrOk;
    FWindow.Hide();
    Exit;
  end;

  typedName := Trim(FEntryName.Text);
  if (FDialogType = fdtSaveFile) and (typedName <> '') then
  begin
    fullPath := IncludeTrailingPathDelimiter(FCurrentDir) + typedName;
    FSelectedPath := fullPath;
    FWindow.ModalResult := mrOk;
    FWindow.Hide();
    Exit;
  end;

  if (FViewMode = ftdvmGrid) and Assigned(FIconView) then
  begin
    selIdx := FIconView.SelectedIndex;
    if (selIdx >= 0) and (selIdx < FIconView.ItemCount) and
       (FIconView.Items[selIdx].Tag = 0) then
    begin
      selName := FIconView.Items[selIdx].Text;
      fullPath := IncludeTrailingPathDelimiter(FCurrentDir) + selName;
      FEntryName.Text := selName;
      FSelectedPath := fullPath;
      FWindow.ModalResult := mrOk;
      FWindow.Hide();
      Exit;
    end;
  end
  else
  begin
    selIdx := FFileTable.SelectedRow;
    if (selIdx >= 0) and (selIdx < FFileTable.RowCount) and
       (TFtTableRow(FFileTable.Rows[selIdx]).Tag = 0) then
    begin
      selName := FFileTable.GetCell(selIdx, 0);
      fullPath := IncludeTrailingPathDelimiter(FCurrentDir) + selName;
      FEntryName.Text := selName;
      FSelectedPath := fullPath;
      FWindow.ModalResult := mrOk;
      FWindow.Hide();
      Exit;
    end;
  end;

  if typedName <> '' then
  begin
    fullPath := IncludeTrailingPathDelimiter(FCurrentDir) + typedName;
    FSelectedPath := fullPath;
    FWindow.ModalResult := mrOk;
    FWindow.Hide();
    Exit;
  end;
end;

procedure TFtFileDialog.UpdateNavButtons();
begin
  FBtnBack.Enabled := FHistoryPos > 0;
  FBtnForward.Enabled := FHistoryPos < FHistory.Count - 1;
  FBtnUp.Enabled := not FtDialogIsRootPath(FCurrentDir);
  FBtnBack.Invalidate();
  FBtnForward.Invalidate();
  FBtnUp.Invalidate();
end;

procedure TFtFileDialog.UpdateViewModeButton();
var
  isDark: Boolean;
begin
  if not Assigned(FBtnViewMode) then Exit;
  isDark := FtGetDarkMode();
  if FViewMode = ftdvmList then
  begin
    FBtnViewMode.LoadIconFromSVG(FtGetIconSvg('view-grid', isDark));
    FBtnViewMode.Hint := 'Grid View (Ctrl+2)';
  end
  else
  begin
    FBtnViewMode.LoadIconFromSVG(FtGetIconSvg('view-list', isDark));
    FBtnViewMode.Hint := 'List View (Ctrl+1)';
  end;
end;

procedure TFtFileDialog.UpdateToolbarIcons();
var
  isDark: Boolean;
begin
  isDark := FtGetDarkMode();
  if Assigned(FBtnBack) then FBtnBack.LoadIconFromSVG(GetNavBackSvg(isDark));
  if Assigned(FBtnForward) then FBtnForward.LoadIconFromSVG(GetNavForwardSvg(isDark));
  if Assigned(FBtnUp) then FBtnUp.LoadIconFromSVG(GetNavUpSvg(isDark));
  if Assigned(FBtnHome) then FBtnHome.LoadIconFromSVG(FtGetIconSvg('outline-home', isDark));
  if Assigned(FBtnHidden) then FBtnHidden.LoadIconFromSVG(GetHiddenSvg(isDark));
  if Assigned(FBtnNewFolder) then FBtnNewFolder.LoadIconFromSVG(GetNewFolderSvg(isDark));
  UpdateViewModeButton();

  if Assigned(FStatusLabel) then
  begin
    if isDark then
      FStatusLabel.InlineStyle := 'color: #94a3b8; font-size: 11px;'
    else
      FStatusLabel.InlineStyle := 'color: #64748b; font-size: 11px;';
  end;

  { Refresh cached place and file icons for the active theme }
  FreeIcons();
  InitIcons();
  PopulatePlaces();
  RefreshList();
  UpdateLayout();
  if Assigned(FWindow) then
    FWindow.InvalidateStyle();
end;

procedure TFtFileDialog.HandleSplitterChange(Sender: TObject; Position: Float64);
begin
  UpdateLayout();
end;

procedure TFtFileDialog.UpdateLayout();
var
  W, H: Int32;
  sidebarW: Int32;
  contentX, contentW: Int32;
  isDark: Boolean;
begin
  if not Assigned(FWindow) then Exit;
  W := FWindow.Width;
  H := FWindow.Height;
  isDark := FtGetDarkMode();

  sidebarW := Round(FSplitter.SplitterPos);
  if sidebarW < 140 then sidebarW := 140;
  if sidebarW > W - 420 then sidebarW := W - 420;
  if sidebarW < 140 then sidebarW := 140;

  { 1. Left Sidebar: full-height borderless places tree matching filesama }
  FPlacesTree.X := 0;
  FPlacesTree.Y := 0;
  FPlacesTree.Width := sidebarW;
  FPlacesTree.Height := H;
  if isDark then
    FPlacesTree.InlineStyle := 'background-color: #18181b; border: none; border-radius: 0px;'
  else
    FPlacesTree.InlineStyle := 'background-color: #f6f8fa; border: none; border-radius: 0px;';

  { 2. Splitter divider between sidebar and right content }
  FSplitter.X := 0;
  FSplitter.Y := 0;
  FSplitter.Width := W;
  FSplitter.Height := H;

  { 3. Right Content Flexbox Layout }
  contentX := sidebarW + Round(FSplitter.SplitterSize) + 8;
  contentW := W - contentX - MARGIN_X;
  if contentW < 200 then contentW := 200;

  if Assigned(FRightVBox) then
  begin
    FRightVBox.SetBounds(contentX, 8, contentW, H - 18);
    FRightVBox.UpdateLayout();
  end;

  FWindow.Invalidate();
end;

procedure TFtFileDialog.OnWindowResize(Sender: TObject;
  NewWidth, NewHeight: Int32);
begin
  UpdateLayout();
end;

{ ── Event handlers ── }

procedure TFtFileDialog.HandleBtnBack(Sender: TObject);
begin
  GoBack();
end;

procedure TFtFileDialog.HandleBtnForward(Sender: TObject);
begin
  GoForward();
end;

procedure TFtFileDialog.HandleBtnUp(Sender: TObject);
begin
  GoUp();
end;

procedure TFtFileDialog.HandleBtnHome(Sender: TObject);
begin
  GoHome();
end;

procedure TFtFileDialog.HandleBtnNewFolder(Sender: TObject);
begin
  CreateNewFolder();
end;

procedure TFtFileDialog.HandleBtnHidden(Sender: TObject; AToggled: Boolean);
begin
  FShowHiddenFiles := AToggled;
  RefreshList();
end;

procedure TFtFileDialog.SetViewMode(AMode: TFtDialogViewMode);
var
  selIdx: Int32;
begin
  FViewMode := AMode;
  UpdateViewModeButton();

  if Assigned(FFileTable) and Assigned(FIconView) then
  begin
    if FViewMode = ftdvmList then
    begin
      selIdx := FIconView.SelectedIndex;
      FIconView.Visible := False;
      FFileTable.Visible := True;
      if (selIdx >= 0) and (selIdx < FFileTable.RowCount) then
        FFileTable.SelectedRow := selIdx;
    end
    else
    begin
      selIdx := FFileTable.SelectedRow;
      FFileTable.Visible := False;
      FIconView.Visible := True;
      FIconView.SetFocus();
      if (selIdx >= 0) and (selIdx < FIconView.ItemCount) then
        FIconView.SelectedIndex := selIdx;
    end;
  end;

  if Assigned(FRightVBox) then
    FRightVBox.UpdateLayout();
  if Assigned(FWindow) then
    FWindow.Invalidate();
end;

procedure TFtFileDialog.HandleBtnViewMode(Sender: TObject);
begin
  if FViewMode = ftdvmList then
    SetViewMode(ftdvmGrid)
  else
    SetViewMode(ftdvmList);
end;

procedure TFtFileDialog.HandleFilterChange(Sender: TObject; ASelectedIndex: Int32; const AText: string);
begin
  FActiveFilterIdx := ASelectedIndex;
  RefreshList();
end;

procedure TFtFileDialog.HandleIconSelect(Sender: TObject; ItemIndex: Int32);
var
  item: TFtIconViewItem;
begin
  if not Assigned(FIconView) or (ItemIndex < 0) or (ItemIndex >= FIconView.ItemCount) then
    Exit;

  item := FIconView.Items[ItemIndex];
  if item.Tag = 1 then
  begin
    if FDialogType = fdtSelectFolder then
      FEntryName.Text :=
        IncludeTrailingPathDelimiter(FCurrentDir) + item.Text;
  end
  else
  begin
    if FDialogType <> fdtSelectFolder then
      FEntryName.Text := item.Text;
  end;

  FEntryName.Invalidate();
end;

procedure TFtFileDialog.HandleIconActivate(Sender: TObject; ItemIndex: Int32);
var
  item: TFtIconViewItem;
  fullPath: string;
begin
  if not Assigned(FIconView) or (ItemIndex < 0) or (ItemIndex >= FIconView.ItemCount) then
    Exit;

  item := FIconView.Items[ItemIndex];
  fullPath := IncludeTrailingPathDelimiter(FCurrentDir) + item.Text;

  if item.Tag = 1 then
  begin
    FPendingNavigate := fullPath;
  end
  else
  begin
    if FDialogType <> fdtSelectFolder then
    begin
      FEntryName.Text := item.Text;
      FSelectedPath := fullPath;
      FWindow.ModalResult := mrOk;
      FWindow.Hide();
    end;
  end;
end;

procedure TFtFileDialog.HandlePathBarNavigate(Sender: TObject; const APath: string);
begin
  FPendingNavigate := APath;
end;

procedure TFtFileDialog.HandlePlaceSelect(Sender: TObject; Node: TFtTreeNode);
var
  path: string;
begin
  if Assigned(Node) and (not Node.IsHeader) and Assigned(Node.Data) then
  begin
    path := string(PChar(Node.Data));
    FPendingNavigate := path;
  end;
end;

procedure TFtFileDialog.HandleFileSelect(Sender: TObject; RowIndex: Int32);
var
  selName: string;
begin
  if (RowIndex < 0) or (RowIndex >= FFileTable.RowCount) then
    Exit;

  selName := FFileTable.GetCell(RowIndex, 0);

  if TFtTableRow(FFileTable.Rows[RowIndex]).Tag = 1 then
  begin
    { Directory — update name entry to show path, do not navigate yet }
    if FDialogType = fdtSelectFolder then
      FEntryName.Text :=
        IncludeTrailingPathDelimiter(FCurrentDir) + selName;
  end
  else
  begin
    { File — reflect in name entry }
    if FDialogType <> fdtSelectFolder then
      FEntryName.Text := selName;
  end;

  FEntryName.Invalidate();
end;

procedure TFtFileDialog.HandleFileDoubleClick(Sender: TObject;
  RowIndex: Int32);
var
  selName, fullPath: string;
begin
  if (RowIndex < 0) or (RowIndex >= FFileTable.RowCount) then
    Exit;

  selName := FFileTable.GetCell(RowIndex, 0);
  fullPath := IncludeTrailingPathDelimiter(FCurrentDir) + selName;

  if TFtTableRow(FFileTable.Rows[RowIndex]).Tag = 1 then
  begin
    { Folder double-clicked: navigate into directory }
    FPendingNavigate := fullPath;
  end
  else
  begin
    { File double-clicked: open/select file and commit }
    if FDialogType <> fdtSelectFolder then
    begin
      FEntryName.Text := selName;
      FSelectedPath := fullPath;
      FWindow.ModalResult := mrOk;
      FWindow.Hide();
    end;
  end;
end;

procedure TFtFileDialog.HandleColumnClick(Sender: TObject;
  ColumnIndex: Int32);
begin
  if FSortCol = ColumnIndex then
    FSortDesc := not FSortDesc
  else
  begin
    FSortCol := ColumnIndex;
    FSortDesc := False;
  end;
  RefreshList();
end;

procedure TFtFileDialog.HandleBtnAction(Sender: TObject);
begin
  CommitSelection();
end;

procedure TFtFileDialog.HandleBtnCancel(Sender: TObject);
begin
  FSelectedPath := '';
  FWindow.ModalResult := mrCancel;
  FWindow.Hide();
end;

procedure TFtFileDialog.HandleEntrySubmit(Sender: TObject; const AText: string);
begin
  CommitSelection();
end;

procedure TFtFileDialog.ToggleSearch();
begin
  if not Assigned(FSearchEntry) then Exit;
  if FSearchEntry.Focused and (FSearchEntry.Text <> '') then
  begin
    FSearchEntry.Text := '';
    FSearchFilter := '';
    RefreshList();
  end
  else
  begin
    FSearchEntry.SetFocus();
    FSearchEntry.SelectAll();
  end;
end;

procedure TFtFileDialog.HandleSearchChange(Sender: TObject; const AText: string);
begin
  FSearchFilter := Trim(AText);
  RefreshList();
end;

procedure TFtFileDialog.HandleWindowKey(Sender: TObject; KeySym: UInt32; IsDown: Boolean);
var
  mods: UInt32;
  hasCtrl, hasAlt, hasShift, isEditingText: Boolean;
begin
  if not IsDown then Exit;

  mods := FtGetKeyboardModifiers();
  hasShift := (mods and FT_KEY_MOD_SHIFT) <> 0;
  hasCtrl := (mods and FT_KEY_MOD_CONTROL) <> 0;
  hasAlt := (mods and FT_KEY_MOD_ALT) <> 0;
  isEditingText := (Assigned(FWindow) and (FWindow.FocusedWidget is TFtTextInput)) or
                   (Assigned(FPathBar) and (FPathBar.Mode = ftpbmEdit));

  // Escape ($FF1B):
  // 1. If pathbar is in edit mode, revert to breadcrumbs
  // 2. If search filter is active, clear search filter
  // 3. Otherwise cancel dialog
  if KeySym = $FF1B then
  begin
    if Assigned(FPathBar) and (FPathBar.Mode = ftpbmEdit) then
    begin
      FPathBar.CancelEdit();
      Exit;
    end;
    if Assigned(FSearchEntry) and (FSearchEntry.Text <> '') then
    begin
      FSearchEntry.Text := '';
      FSearchFilter := '';
      RefreshList();
      Exit;
    end;
    FSelectedPath := '';
    FWindow.ModalResult := mrCancel;
    FWindow.Hide();
    Exit;
  end;

  // Backspace ($FF08): Return to previous directory when not editing text
  if (KeySym = $FF08) and (not hasCtrl) and (not hasAlt) and (not isEditingText) then
  begin
    GoBack();
    Exit;
  end;

  // Ctrl+Shift+N ($6E / $4E): Create New Folder
  if hasCtrl and hasShift and ((KeySym = $6E) or (KeySym = $4E)) then
  begin
    CreateNewFolder();
    Exit;
  end;

  // Ctrl+L ($6C / $4C): Toggle path bar location entry mode
  if hasCtrl and ((KeySym = $6C) or (KeySym = $4C)) then
  begin
    if Assigned(FPathBar) then
    begin
      if FPathBar.Mode = ftpbmBreadcrumbs then
        FPathBar.Mode := ftpbmEdit
      else
        FPathBar.Mode := ftpbmBreadcrumbs;
    end;
    Exit;
  end;

  // Ctrl+F ($66 / $46): Focus filter entry
  if hasCtrl and ((KeySym = $66) or (KeySym = $46)) then
  begin
    ToggleSearch();
    Exit;
  end;

  // Ctrl+H ($68 / $48): Toggle hidden files
  if hasCtrl and ((KeySym = $68) or (KeySym = $48)) then
  begin
    FShowHiddenFiles := not FShowHiddenFiles;
    if Assigned(FBtnHidden) then
      FBtnHidden.Toggled := FShowHiddenFiles;
    RefreshList();
    Exit;
  end;

  // Ctrl+1 ($31): Switch to List View
  if hasCtrl and (KeySym = $31) then
  begin
    SetViewMode(ftdvmList);
    Exit;
  end;

  // Ctrl+2 ($32): Switch to Grid View
  if hasCtrl and (KeySym = $32) then
  begin
    SetViewMode(ftdvmGrid);
    Exit;
  end;

  // Ctrl + Plus / Equal / KP_Add: Zoom In Grid View
  if hasCtrl and ((KeySym = $002B) or (KeySym = $003D) or (KeySym = $FFAB)) then
  begin
    if (FViewMode = ftdvmGrid) and Assigned(FIconView) then
    begin
      FIconView.ZoomIn();
      Exit;
    end;
  end;

  // Ctrl + Minus / KP_Subtract: Zoom Out Grid View
  if hasCtrl and ((KeySym = $002D) or (KeySym = $FFAD)) then
  begin
    if (FViewMode = ftdvmGrid) and Assigned(FIconView) then
    begin
      FIconView.ZoomOut();
      Exit;
    end;
  end;

  // Ctrl + 0: Reset Grid View Zoom
  if hasCtrl and ((KeySym = $0030) or (KeySym = $FFB0)) then
  begin
    if (FViewMode = ftdvmGrid) and Assigned(FIconView) then
    begin
      FIconView.ZoomLevel := ftizNormal;
      Exit;
    end;
  end;

  // Alt+Home ($FF50): Go Home
  if hasAlt and (KeySym = $FF50) then
  begin
    GoHome();
    Exit;
  end;

  // Alt+Up ($FF52): Go up
  if hasAlt and (KeySym = $FF52) then
  begin
    GoUp();
    Exit;
  end;

  // Alt+Left ($FF51): Go back
  if hasAlt and (KeySym = $FF51) then
  begin
    GoBack();
    Exit;
  end;

  // Alt+Right ($FF53): Go forward
  if hasAlt and (KeySym = $FF53) then
  begin
    GoForward();
    Exit;
  end;

  // F5 ($FFC2): Refresh
  if KeySym = $FFC2 then
  begin
    RefreshList();
    Exit;
  end;
end;

{ ── Execute ── }

function TFtFileDialog.Execute(): Boolean;
var
  prevModal: TFtCustomWindow;
  lastDarkMode: Boolean;
begin
  BuildUI();
  lastDarkMode := FtGetDarkMode();
  FPendingNavigate := '';
  FWindow.SetPosition(
    (FWindow.ScreenWidth  - DIALOG_W) div 2,
    (FWindow.ScreenHeight - DIALOG_H) div 2);

  { Custom modal loop — we can't use ShowModal() because we need to
    process deferred navigations between event dispatches. }
  prevModal := GModalWindow;
  FWindow.ModalResult := mrNone;
  FWindow.IsModal := True;
  GModalWindow := FWindow;
  FWindow.Show();
  FWindow.BringToFront();
  while (FWindow.ModalResult = mrNone) and FWindow.Visible do
  begin
    if Assigned(GProcessEventsProc) then
      GProcessEventsProc();

    if FtGetDarkMode() <> lastDarkMode then
    begin
      lastDarkMode := FtGetDarkMode();
      UpdateToolbarIcons();
    end;

    { Process deferred directory navigation }
    if FPendingNavigate <> '' then
    begin
      NavigateTo(FPendingNavigate);
      FPendingNavigate := '';
    end;

    FtSleep(5);
  end;
  FWindow.IsModal := False;
  GModalWindow := prevModal;
  if Assigned(prevModal) then
    prevModal.BringToFront()
  else if Assigned(GActiveWindow) and (GActiveWindow <> FWindow) then
    GActiveWindow.BringToFront();

  Result := (FWindow.ModalResult = mrOk) and (FSelectedPath <> '');
end;

{ ── Subclasses ── }

constructor TFtOpenFileDialog.Create();
begin
  inherited Create(fdtOpenFile);
end;

constructor TFtSaveFileDialog.Create();
begin
  inherited Create(fdtSaveFile);
end;

constructor TFtSelectFolderDialog.Create();
begin
  inherited Create(fdtSelectFolder);
end;

{ ── Convenience functions ── }

function FtDialogOpenFile(const ATitle: string; const ADir: string;
  const AFilter: string): string;
var
  dlg: TFtOpenFileDialog;
begin
  Result := '';
  dlg := TFtOpenFileDialog.Create();
  try
    if ADir <> '' then
      dlg.Directory := ADir;
    dlg.Filter := AFilter;
    if dlg.Execute() then
      Result := dlg.SelectedPath;
  finally
    dlg := nil;
  end;
end;

function FtDialogSaveFile(const ATitle: string; const ADir: string;
  const ADefaultName: string; const AFilter: string): string;
var
  dlg: TFtSaveFileDialog;
begin
  Result := '';
  dlg := TFtSaveFileDialog.Create();
  try
    if ADir <> '' then
      dlg.Directory := ADir;
    dlg.DefaultName := ADefaultName;
    dlg.Filter := AFilter;
    if dlg.Execute() then
      Result := dlg.SelectedPath;
  finally
    dlg := nil;
  end;
end;

function FtDialogSelectFolder(const ATitle: string;
  const ADir: string): string;
var
  dlg: TFtSelectFolderDialog;
begin
  Result := '';
  dlg := TFtSelectFolderDialog.Create();
  try
    if ADir <> '' then
      dlg.Directory := ADir;
    if dlg.Execute() then
      Result := dlg.SelectedPath;
  finally
    dlg := nil;
  end;
end;

{ ─────────────────────── TFtMessageDialog ────────────────────────────────── }

constructor TFtMessageDialog.Create(const ATitle, AInstruction, AMessage: string;
  ADialogType: TFtMessageDialogSeverity = ftmdInfo;
  AButtons: TFtMessageDialogButtons = ftmbOk);
begin
  inherited Create();
  FTitle := ATitle;
  FInstruction := AInstruction;
  FMessage := AMessage;
  FDialogType := ADialogType;
  FButtonsType := AButtons;
  FDetails := '';
  FVerificationText := '';
  FVerificationChecked := False;
  FCustomIconSvg := '';
  FWindow := nil;
  FDefaultResult := mrOk;
  FCancelResult := mrCancel;
  FDetailsExpanded := False;
  SetLength(FButtons, 0);
  SetupDefaultButtons();
end;

destructor TFtMessageDialog.Destroy();
begin
  if Assigned(FWindow) then
  begin
    FWindow.OnResize := nil;
    FWindow.OnWindowKey := nil;
    FWindow.Hide();
    FWindow := nil;
  end;
  SetLength(FButtons, 0);
  inherited Destroy();
end;

procedure TFtMessageDialog.ClearButtons();
begin
  SetLength(FButtons, 0);
  FButtonsType := ftmbCustom;
end;

procedure TFtMessageDialog.AddButton(const ACaption: string; AModalResult: Int32;
  AIsDefault: Boolean = False; AIsDestructive: Boolean = False);
var
  idx: Int32;
begin
  idx := Length(FButtons);
  SetLength(FButtons, idx + 1);
  FButtons[idx].Text := ACaption;
  FButtons[idx].ModalResult := AModalResult;
  FButtons[idx].IsDefault := AIsDefault;
  FButtons[idx].IsDestructive := AIsDestructive;
  if AIsDefault then
    FDefaultResult := AModalResult;
end;

procedure TFtMessageDialog.SetupDefaultButtons();
begin
  if Length(FButtons) > 0 then Exit;

  case FButtonsType of
    ftmbOk:
      begin
        AddButton('OK', mrOk, True, False);
        FDefaultResult := mrOk;
        FCancelResult := mrOk;
      end;
    ftmbOkCancel:
      begin
        AddButton('Cancel', mrCancel, False, False);
        AddButton('OK', mrOk, True, False);
        FDefaultResult := mrOk;
        FCancelResult := mrCancel;
      end;
    ftmbYesNo:
      begin
        AddButton('No', mrNo, False, False);
        AddButton('Yes', mrYes, True, False);
        FDefaultResult := mrYes;
        FCancelResult := mrNo;
      end;
    ftmbYesNoCancel:
      begin
        AddButton('Cancel', mrCancel, False, False);
        AddButton('No', mrNo, False, False);
        AddButton('Yes', mrYes, True, False);
        FDefaultResult := mrYes;
        FCancelResult := mrCancel;
      end;
    ftmbRetryCancel:
      begin
        AddButton('Cancel', mrCancel, False, False);
        AddButton('Retry', mrRetry, True, False);
        FDefaultResult := mrRetry;
        FCancelResult := mrCancel;
      end;
  end;
end;

function TFtMessageDialog.GetEffectiveTitle(): string;
begin
  if FTitle <> '' then
    Exit(FTitle);
  case FDialogType of
    ftmdInfo: Result := 'Information';
    ftmdWarning:     Result := 'Warning';
    ftmdError:       Result := 'Error';
    ftmdQuestion:    Result := 'Question';
    ftmdSuccess:     Result := 'Success';
    else            Result := 'Notice';
  end;
end;

function TFtMessageDialog.GetDialogIconSvg(): string;
begin
  if FCustomIconSvg <> '' then
    Exit(FCustomIconSvg);
  case FDialogType of
    ftmdInfo: Result := FtGetIconSvg('dialog-info');
    ftmdWarning:     Result := FtGetIconSvg('dialog-warning');
    ftmdError:       Result := FtGetIconSvg('dialog-error');
    ftmdQuestion:    Result := FtGetIconSvg('dialog-question');
    ftmdSuccess:     Result := FtGetIconSvg('dialog-success');
    else            Result := '';
  end;
end;

procedure TFtMessageDialog.HandleButtonClick(Sender: TObject);
var
  btn: TFtButton;
begin
  btn := TFtButton(Sender);
  if Assigned(btn) and Assigned(FWindow) then
  begin
    FWindow.ModalResult := btn.Tag;
    FWindow.Hide();
  end;
end;

procedure TFtMessageDialog.HandleToggleDetails(Sender: TObject);
var
  newH: Int32;
begin
  if not Assigned(FWindow) then Exit;
  FDetailsExpanded := not FDetailsExpanded;
  if Assigned(FFooterSpacer) then
    FFooterSpacer.Visible := not FDetailsExpanded;
  if Assigned(FDetailsTextArea) then
  begin
    FDetailsTextArea.Visible := FDetailsExpanded;
    if FDetailsExpanded then
      FDetailsTextArea.FlexGrow := 1.0
    else
      FDetailsTextArea.FlexGrow := 0.0;
  end;
  if FDetailsExpanded then
  begin
    if Assigned(FBtnToggleDetails) then
      FBtnToggleDetails.Text := 'Details ▲';
    newH := FWindow.Height + 160;
  end
  else
  begin
    if Assigned(FBtnToggleDetails) then
      FBtnToggleDetails.Text := 'Details ▼';
    newH := Max(170, FWindow.Height - 160);
  end;
  FWindow.Resize(FWindow.Width, newH);
  FWindow.UpdateLayout();
  FWindow.Invalidate();
end;

function TFtMessageDialog.MeasureWrappedHeight(const AText: string; AFont: TFtFont; AAvailWidth: Float64): Int32;
var
  measurer: TFtLabel;
  lines: TFtTextLineArray;
  lh: Float64;
begin
  if (AText = '') or not Assigned(AFont) then
    Exit(0);
  lh := AFont.Height;
  if lh < (AFont.Ascent + AFont.Descent) then
    lh := AFont.Ascent + AFont.Descent + 2.0;
  measurer := TFtLabel.Create(nil);
  try
    measurer.WordWrap := True;
    measurer.Text := AText;
    lines := measurer.BuildLines(AFont, Max(40.0, AAvailWidth - 4.0));
    Result := Round(Max(1, Length(lines)) * lh + 4.0);
  finally
    measurer := nil;
  end;
end;

procedure TFtMessageDialog.UpdateTextLayoutMetrics();
var
  contentW, textColW, instH, msgH, textH, contentH: Int32;
  sysFont, fntInst: TFtFont;
begin
  if not Assigned(FWindow) then Exit;
  contentW := Max(120, FWindow.Width - 40);
  textColW := contentW;
  if Assigned(FIconWidget) then
    textColW := Max(80, contentW - 48 - 16);

  sysFont := FtGetSystemFont();
  if not Assigned(sysFont) then
    sysFont := FtFontManager().GetFont('sans-serif,10');

  instH := 0;
  msgH := 0;
  if Assigned(FInstructionLabel) and (FInstruction <> '') then
  begin
    fntInst := FtFontManager().GetFont(sysFont.FamilyName + ',' + IntToStr(Round(sysFont.Size * 1.15)) + ',bold');
    if not Assigned(fntInst) then fntInst := sysFont;
    instH := MeasureWrappedHeight(FInstruction, fntInst, textColW);
    FInstructionLabel.PreferredHeight := instH;
    FInstructionLabel.Height := instH;
    FInstructionLabel.FlexShrink := 0.0;
  end;

  if Assigned(FMessageLabel) and (FMessage <> '') then
  begin
    msgH := MeasureWrappedHeight(FMessage, sysFont, textColW);
    FMessageLabel.PreferredHeight := msgH;
    FMessageLabel.Height := msgH;
    FMessageLabel.FlexShrink := 0.0;
  end;

  textH := instH + msgH;
  if Assigned(FInstructionLabel) and Assigned(FMessageLabel) then
    textH := textH + 6;
  if Assigned(FTextVBox) then
  begin
    FTextVBox.PreferredHeight := textH;
    FTextVBox.Height := textH;
  end;

  contentH := Max(48, textH);
  if Assigned(FContentHBox) then
  begin
    FContentHBox.PreferredHeight := contentH;
    FContentHBox.Height := contentH;
    FContentHBox.FlexShrink := 0.0;
  end;

  if Assigned(FDetailsTextArea) then
    FDetailsTextArea.PreferredWidth := contentW;
end;

procedure TFtMessageDialog.HandleWindowResize(Sender: TObject; ANewWidth, ANewHeight: Int32);
begin
  UpdateTextLayoutMetrics();
  if Assigned(FRootVBox) then
  begin
    FRootVBox.SetBounds(0, 0, ANewWidth, ANewHeight);
    FRootVBox.UpdateLayout();
  end;
  if Assigned(FWindow) then
    FWindow.Invalidate();
end;

procedure TFtMessageDialog.HandleVerificationToggle(Sender: TObject; AChecked: Boolean);
begin
  FVerificationChecked := AChecked;
end;

procedure TFtMessageDialog.HandleWindowKey(Sender: TObject; AKeySym: UInt32; AIsDown: Boolean);
begin
  if (not AIsDown) or (not Assigned(FWindow)) then Exit;

  // Return / Enter (XK_Return: $FF0D=65293, XK_KP_Enter: $FF8D=65421)
  if (AKeySym = 65293) or (AKeySym = 65421) then
  begin
    FWindow.ModalResult := FDefaultResult;
    FWindow.Hide();
  end
  // Escape (XK_Escape: $FF1B=65307)
  else if (AKeySym = 65307) then
  begin
    FWindow.ModalResult := FCancelResult;
    FWindow.Hide();
  end;
end;

procedure TFtMessageDialog.BuildUI();
var
  dlgW, dlgH: Int32;
  contentW, textColW: Int32;
  sysFont, fntInst: TFtFont;
  instH, msgH, textH, contentH: Int32;
  detailsH, buttonsH: Int32;
  svgIcon: string;
  btn: TFtButton;
  i: Int32;
  posX, posY: Int32;
  btnW: Int32;
  detailsHBox: TFtHBox;
begin
  if Assigned(FWindow) then Exit;

  SetupDefaultButtons();

  if FVerificationText <> '' then
    dlgW := 520
  else
    dlgW := 480;
  contentW := dlgW - 40;
  textColW := contentW - 48 - 16; { 48px icon + 16px gap }

  sysFont := FtGetSystemFont();
  if not Assigned(sysFont) then
    sysFont := FtFontManager().GetFont('sans-serif,10');

  instH := 0;
  msgH := 0;
  if FInstruction <> '' then
  begin
    fntInst := FtFontManager().GetFont(sysFont.FamilyName + ',' + IntToStr(Round(sysFont.Size * 1.15)) + ',bold');
    if not Assigned(fntInst) then fntInst := sysFont;
    instH := MeasureWrappedHeight(FInstruction, fntInst, textColW);
  end;

  if FMessage <> '' then
    msgH := MeasureWrappedHeight(FMessage, sysFont, textColW);

  textH := instH + msgH;
  if (FInstruction <> '') and (FMessage <> '') then
    textH := textH + 6;
  contentH := Max(48, textH);

  detailsH := 0;
  if FDetails <> '' then
    detailsH := 28 + 14;

  buttonsH := 30 + 14;
  dlgH := 40 + contentH + detailsH + buttonsH;
  if dlgH < 170 then dlgH := 170;

  FWindow := FtCreateWindow(dlgW, dlgH, GetEffectiveTitle(), ftwtDialog);
  FWindow.OnWindowKey := @HandleWindowKey;
  FWindow.OnResize := @HandleWindowResize;

  FRootVBox := TFtVBox.Create(FWindow);
  FRootVBox.SetBounds(0, 0, dlgW, dlgH);
  FRootVBox.SetPadding(20.0, 20.0);
  FRootVBox.Gap := 14.0;
  FWindow.RootLayout := FRootVBox;

  FContentHBox := TFtHBox.Create(FRootVBox);
  FContentHBox.AlignItems := ftaiStart;
  FContentHBox.Gap := 16.0;

  svgIcon := GetDialogIconSvg();
  if svgIcon <> '' then
  begin
    FIconWidget := TFtImage.CreateBoundsWithFile(FContentHBox, 0, 0, 48, 48);
    FIconWidget.LoadSVGFromString(svgIcon);
    FIconWidget.PreferredWidth := 48;
    FIconWidget.PreferredHeight := 48;
    FIconWidget.FlexShrink := 0.0;
  end;

  FTextVBox := TFtVBox.Create(FContentHBox);
  FTextVBox.FlexGrow := 1.0;
  FTextVBox.Gap := 6.0;

  if FInstruction <> '' then
  begin
    FInstructionLabel := TFtLabel.Create(FTextVBox);
    FInstructionLabel.WordWrap := True;
    FInstructionLabel.Text := FInstruction;
    FInstructionLabel.FontDesc := sysFont.FamilyName + ',' + IntToStr(Round(sysFont.Size * 1.15)) + ',bold';
    FInstructionLabel.PreferredHeight := instH;
  end;

  if FMessage <> '' then
  begin
    FMessageLabel := TFtLabel.Create(FTextVBox);
    FMessageLabel.WordWrap := True;
    FMessageLabel.Text := FMessage;
    if FInstruction <> '' then
      FMessageLabel.InlineStyle := 'color: #64748b;'
    else
      FMessageLabel.InlineStyle := '';
    FMessageLabel.PreferredHeight := msgH;
  end;

  if FDetails <> '' then
  begin
    detailsHBox := TFtHBox.Create(FRootVBox);
    detailsHBox.PreferredHeight := 28;
    detailsHBox.FlexShrink := 0.0;
    detailsHBox.AlignItems := ftaiCenter;

    FBtnToggleDetails := TFtButton.Create(detailsHBox);
    FBtnToggleDetails.Text := 'Details ▼';
    FBtnToggleDetails.SetBounds(0, 0, 96, 26);
    FBtnToggleDetails.PreferredWidth := 96;
    FBtnToggleDetails.PreferredHeight := 26;
    FBtnToggleDetails.InlineStyle := 'font-size: 11px;';
    FBtnToggleDetails.OnClick := @HandleToggleDetails;

    FDetailsTextArea := TFtTextArea.Create(FRootVBox);
    FDetailsTextArea.Text := FDetails;
    FDetailsTextArea.ReadOnly := True;
    FDetailsTextArea.Visible := False;
    FDetailsTextArea.SetBounds(0, 0, contentW, 140);
    FDetailsTextArea.PreferredHeight := 140;
    FDetailsTextArea.FlexBasis := 0.0;
    FDetailsTextArea.InlineStyle := 'font-family: monospace; font-size: 11px;';
  end;

  FFooterSpacer := TFtSpacer.Create(FRootVBox);
  FFooterSpacer.FlexGrow := 1.0;
  FFooterSpacer.FlexBasis := 0.0;
  FFooterSpacer.PreferredHeight := 0;

  FFooterHBox := TFtHBox.Create(FRootVBox);
  FFooterHBox.AlignItems := ftaiCenter;
  FFooterHBox.Gap := 8.0;
  FFooterHBox.PreferredHeight := 30;
  FFooterHBox.Height := 30;
  FFooterHBox.FlexShrink := 0.0;

  if FVerificationText <> '' then
  begin
    FVerificationCheckBox := TFtCheckBox.Create(FFooterHBox);
    FVerificationCheckBox.Text := FVerificationText;
    FVerificationCheckBox.Checked := FVerificationChecked;
    FVerificationCheckBox.PreferredWidth := FVerificationCheckBox.GetPreferredWidth();
    FVerificationCheckBox.PreferredHeight := FVerificationCheckBox.GetPreferredHeight();
    FVerificationCheckBox.SetBounds(0, 0, FVerificationCheckBox.PreferredWidth, FVerificationCheckBox.PreferredHeight);
    FVerificationCheckBox.FlexShrink := 1.0;
    FVerificationCheckBox.OnChange := @HandleVerificationToggle;
  end;

  TFtSpacer.Create(FFooterHBox).FlexGrow := 1.0;

  for i := 0 to High(FButtons) do
  begin
    btn := TFtButton.Create(FFooterHBox);
    btn.Text := FButtons[i].Text;
    btn.Tag := FButtons[i].ModalResult;
    btn.OnClick := @HandleButtonClick;
    btn.PreferredHeight := 30;
    btnW := Max(80, Round(btn.GetPreferredWidth() + 24));
    btn.SetBounds(0, 0, btnW, 30);
    btn.PreferredWidth := btnW;
    btn.FlexShrink := 0.0;
  end;

  UpdateTextLayoutMetrics();

  if Assigned(GActiveWindow) and (GActiveWindow <> FWindow) and (GActiveWindow.Width > 0) then
  begin
    posX := GActiveWindow.X + (GActiveWindow.Width - dlgW) div 2;
    posY := GActiveWindow.Y + (GActiveWindow.Height - dlgH) div 2;
  end
  else
  begin
    posX := (FWindow.ScreenWidth - dlgW) div 2;
    posY := (FWindow.ScreenHeight - dlgH) div 2;
  end;
  if posX < 10 then posX := 10;
  if posY < 30 then posY := 30;
  FWindow.SetPosition(posX, posY);
  FWindow.UpdateLayout();
end;

function TFtMessageDialog.ShowModal(): Int32;
begin
  BuildUI();
  FWindow.ShowModal();
  if Assigned(FVerificationCheckBox) then
    FVerificationChecked := FVerificationCheckBox.Checked;
  Result := FWindow.ModalResult;
  if (Result = mrCancel) and (FCancelResult <> mrNone) then
    Result := FCancelResult;
end;

function FtShowMessage(const AMessage: string; const ATitle: string = ''): Int32;
var
  dlg: TFtMessageDialog;
begin
  dlg := TFtMessageDialog.Create(ATitle, '', AMessage, ftmdInfo, ftmbOk);
  try
    Result := dlg.ShowModal();
  finally
    dlg := nil;
  end;
end;

function FtShowInfo(const ATitle, AInstruction, AMessage: string): Int32;
var
  dlg: TFtMessageDialog;
begin
  dlg := TFtMessageDialog.Create(ATitle, AInstruction, AMessage, ftmdInfo, ftmbOk);
  try
    Result := dlg.ShowModal();
  finally
    dlg := nil;
  end;
end;

function FtShowWarning(const ATitle, AInstruction, AMessage: string): Int32;
var
  dlg: TFtMessageDialog;
begin
  dlg := TFtMessageDialog.Create(ATitle, AInstruction, AMessage, ftmdWarning, ftmbOk);
  try
    Result := dlg.ShowModal();
  finally
    dlg := nil;
  end;
end;

function FtShowError(const ATitle, AInstruction, AMessage: string; const ADetails: string = ''): Int32;
var
  dlg: TFtMessageDialog;
begin
  dlg := TFtMessageDialog.Create(ATitle, AInstruction, AMessage, ftmdError, ftmbOk);
  try
    dlg.Details := ADetails;
    Result := dlg.ShowModal();
  finally
    dlg := nil;
  end;
end;

function FtConfirm(const ATitle, AInstruction, AMessage: string): Boolean;
var
  dlg: TFtMessageDialog;
begin
  dlg := TFtMessageDialog.Create(ATitle, AInstruction, AMessage, ftmdQuestion, ftmbYesNo);
  try
    Result := (dlg.ShowModal() = mrYes);
  finally
    dlg := nil;
  end;
end;

function FtConfirmWithVerification(const ATitle, AInstruction, AMessage, AVerificationText: string;
  var AVerificationChecked: Boolean): Boolean;
var
  dlg: TFtMessageDialog;
  res: Int32;
begin
  dlg := TFtMessageDialog.Create(ATitle, AInstruction, AMessage, ftmdQuestion, ftmbYesNo);
  try
    dlg.VerificationText := AVerificationText;
    dlg.VerificationChecked := AVerificationChecked;
    res := dlg.ShowModal();
    AVerificationChecked := dlg.VerificationChecked;
    Result := (res = mrYes);
  finally
    dlg := nil;
  end;
end;

end.
