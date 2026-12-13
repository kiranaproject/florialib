unit Floria.CSS.Properties;

// Floria.CSS.Properties
// =====================
// Typed property model and declaration parser for the Floria CSS subsystem.
//
// Bridges the generic AST (TCSSDeclaration with component value nodes) to
// typed, queryable styles needed by UI components and layout engines:
//   - TCSSPropertyId         (canonical enum for all standard CSS properties)
//   - Property metadata      (name mapping, inheritance flag, shorthand flag)
//   - TCSSPropertyValue      (typed value record with type discriminator)
//   - TCSSStyleDeclaration   (typed declaration with property ID and importance)
//   - TCSSStyleBlock         (collection of declarations with shorthand expansion)
//
// Supports convenient construction from AST declaration lists and CSS text.


interface

uses
  Contnrs, SysUtils, Floria.CSS.Types, Floria.CSS.AST, Floria.CSS.Values;

type
  // ── Canonical CSS Property Identifier ─────────────────────────────────────

  TCSSPropertyId = (
    cpiUnknown,
    cpiCustom,

    // Layout & Box Sizing
    cpiDisplay,
    cpiPosition,
    cpiTop,
    cpiRight,
    cpiBottom,
    cpiLeft,
    cpiZIndex,
    cpiOverflow,
    cpiOverflowX,
    cpiOverflowY,
    cpiBoxSizing,

    // Dimensions
    cpiWidth,
    cpiHeight,
    cpiMinWidth,
    cpiMaxWidth,
    cpiMinHeight,
    cpiMaxHeight,

    // Margin
    cpiMargin,
    cpiMarginTop,
    cpiMarginRight,
    cpiMarginBottom,
    cpiMarginLeft,

    // Padding
    cpiPadding,
    cpiPaddingTop,
    cpiPaddingRight,
    cpiPaddingBottom,
    cpiPaddingLeft,

    // Border Shorthands
    cpiBorder,
    cpiBorderTop,
    cpiBorderRight,
    cpiBorderBottom,
    cpiBorderLeft,

    // Border Widths
    cpiBorderWidth,
    cpiBorderTopWidth,
    cpiBorderRightWidth,
    cpiBorderBottomWidth,
    cpiBorderLeftWidth,

    // Border Styles
    cpiBorderStyle,
    cpiBorderTopStyle,
    cpiBorderRightStyle,
    cpiBorderBottomStyle,
    cpiBorderLeftStyle,

    // Border Colors
    cpiBorderColor,
    cpiBorderTopColor,
    cpiBorderRightColor,
    cpiBorderBottomColor,
    cpiBorderLeftColor,

    // Border Radii
    cpiBorderRadius,
    cpiBorderTopLeftRadius,
    cpiBorderTopRightRadius,
    cpiBorderBottomRightRadius,
    cpiBorderBottomLeftRadius,

    // Colors & Appearance
    cpiColor,
    cpiBackgroundColor,
    cpiOpacity,
    cpiVisibility,

    // Flexbox
    cpiFlexDirection,
    cpiFlexWrap,
    cpiJustifyContent,
    cpiAlignItems,
    cpiFlexGrow,
    cpiFlexShrink,
    cpiFlexBasis,

    // Typography
    cpiFontFamily,
    cpiFontSize,
    cpiFontStyle,
    cpiFontWeight,
    cpiLineHeight,
    cpiTextAlign,
    cpiTextDecoration,

    // Window Manager & UI
    cpiCursor
  );

  // ── Value Kind Discriminator ──────────────────────────────────────────────

  TCSSValueKind = (
    cvkUnset,
    cvkInitial,
    cvkInherit,
    cvkColor,
    cvkLength,
    cvkBox,
    cvkKeyword,
    cvkNumber,
    cvkString,
    cvkCustom
  );

  // ── Typed CSS Property Value ──────────────────────────────────────────────

  TCSSPropertyValue = record
    Kind    : TCSSValueKind;
    Color   : TCSSColor;
    Length  : TCSSLength;
    Box     : TCSSBox;
    Number  : Float64;
    Keyword : string;
    Str     : string;

    static function FromColor(const AColor: TCSSColor): TCSSPropertyValue;
    static function FromLength(const ALength: TCSSLength): TCSSPropertyValue;
    static function FromBox(const ABox: TCSSBox): TCSSPropertyValue;
    static function FromNumber(const ANum: Float64): TCSSPropertyValue;
    static function FromKeyword(const AKeyword: string): TCSSPropertyValue;
    static function FromString(const AStr: string): TCSSPropertyValue;
    static function Initial(): TCSSPropertyValue;
    static function Inherit(): TCSSPropertyValue;
    static function Unset(): TCSSPropertyValue;

    function AsDisplay(const ADefault: TCSSDisplay = cdBlock): TCSSDisplay;
    function AsPosition(const ADefault: TCSSPosition = cpStatic): TCSSPosition;
    function AsVisibility(const ADefault: TCSSVisibility = cvVisible): TCSSVisibility;
    function AsOverflow(const ADefault: TCSSOverflow = coVisible): TCSSOverflow;
    function AsBorderStyle(const ADefault: TCSSBorderStyle = cbsNone): TCSSBorderStyle;
    function AsBoxSizing(const ADefault: TCSSBoxSizing = cbsContentBox): TCSSBoxSizing;
    function AsFlexDirection(const ADefault: TCSSFlexDirection = cfdRow): TCSSFlexDirection;
    function AsFlexWrap(const ADefault: TCSSFlexWrap = cfwNowrap): TCSSFlexWrap;
    function AsJustifyContent(const ADefault: TCSSJustifyContent = cjcFlexStart): TCSSJustifyContent;
    function AsAlignItems(const ADefault: TCSSAlignItems = caiStretch): TCSSAlignItems;
    function AsFontStyle(const ADefault: TCSSFontStyle = cfsNormal): TCSSFontStyle;
    function AsTextAlign(const ADefault: TCSSTextAlign = ctaLeft): TCSSTextAlign;
    function AsTextDecoration(const ADefault: TCSSTextDecoration = ctdNone): TCSSTextDecoration;
    function ToString(): string;
    function Equals(const AOther: TCSSPropertyValue): Boolean;
  end;

  // ── Single Resolved CSS Style Declaration ─────────────────────────────────

  TCSSStyleDeclaration = class(TObject)
  private
    FPropertyId : TCSSPropertyId;
    FCustomName : string;
    FValue      : TCSSPropertyValue;
    FImportant  : Boolean;
  public
    constructor Create(const APropId: TCSSPropertyId; const AValue: TCSSPropertyValue; const AImportant: Boolean = False);
    constructor CreateCustom(const AName: string; const AValue: TCSSPropertyValue; const AImportant: Boolean = False);

    function Clone(): TCSSStyleDeclaration;

    property PropertyId : TCSSPropertyId   read FPropertyId write FPropertyId;
    property CustomName : string       read FCustomName write FCustomName;
    property Value      : TCSSPropertyValue read FValue      write FValue;
    property Important  : Boolean          read FImportant  write FImportant;
  end;

  // ── Collection of Style Declarations ──────────────────────────────────────

  TCSSStyleBlock = class(TObject)
  private
    FDeclarations: TObjectList; // owns TCSSStyleDeclaration
    function GetItem(const AIndex: Int32): TCSSStyleDeclaration;
    function GetCount(): Int32;
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Add(const ADecl: TCSSStyleDeclaration);
    procedure SetProperty(const APropId: TCSSPropertyId; const AValue: TCSSPropertyValue; const AImportant: Boolean = False);
    procedure SetCustom(const AName: string; const AValue: TCSSPropertyValue; const AImportant: Boolean = False);

    function GetDeclaration(const APropId: TCSSPropertyId): TCSSStyleDeclaration;
    function FindDeclaration(const APropId: TCSSPropertyId; out ADecl: TCSSStyleDeclaration): Boolean;
    function GetCustom(const AName: string): TCSSStyleDeclaration;
    function HasProperty(const APropId: TCSSPropertyId): Boolean;
    procedure RemoveProperty(const APropId: TCSSPropertyId);
    procedure Clear();

    procedure PopulateFromAST(const ADeclarations: TObjectList; const AExpandShorthands: Boolean = True);

    static function FromDeclarationList(const ADeclarations: TObjectList; const AExpandShorthands: Boolean = True): TCSSStyleBlock;
    static function FromCSS(const ACSS: string; const AExpandShorthands: Boolean = True): TCSSStyleBlock;

    property Count: Int32 read GetCount;
    property Items[AIndex: Int32]: TCSSStyleDeclaration read GetItem; default;
  end;

// ── Property Metadata Functions ─────────────────────────────────────────────

function CSSPropertyNameToId(const AName: string): TCSSPropertyId;
function CSSPropertyIdToName(const AId: TCSSPropertyId): string;
function CSSIsInheritedProperty(const AId: TCSSPropertyId): Boolean;
function CSSIsShorthandProperty(const AId: TCSSPropertyId): Boolean;

// ── Value Parsing Helper from AST ───────────────────────────────────────────

function ParsePropertyValue(const APropId: TCSSPropertyId; const ANodes: TObjectList; out AValue: TCSSPropertyValue): Boolean;

implementation

uses
  Floria.CSS.Parser;

// ── Property Name Mapping Table ─────────────────────────────────────────────

type
  TPropEntry = record
    Name : string;
    Id   : TCSSPropertyId;
  end;

var
  PROP_TABLE: array[0..70] of TPropEntry;
  GPropTableReady: Boolean = False;

procedure InitPropTable();
begin
  if GPropTableReady then Exit;
  GPropTableReady := True;
  PROP_TABLE[0].Name := 'display'; PROP_TABLE[0].Id := cpiDisplay;
  PROP_TABLE[1].Name := 'position'; PROP_TABLE[1].Id := cpiPosition;
  PROP_TABLE[2].Name := 'top'; PROP_TABLE[2].Id := cpiTop;
  PROP_TABLE[3].Name := 'right'; PROP_TABLE[3].Id := cpiRight;
  PROP_TABLE[4].Name := 'bottom'; PROP_TABLE[4].Id := cpiBottom;
  PROP_TABLE[5].Name := 'left'; PROP_TABLE[5].Id := cpiLeft;
  PROP_TABLE[6].Name := 'z-index'; PROP_TABLE[6].Id := cpiZIndex;
  PROP_TABLE[7].Name := 'overflow'; PROP_TABLE[7].Id := cpiOverflow;
  PROP_TABLE[8].Name := 'overflow-x'; PROP_TABLE[8].Id := cpiOverflowX;
  PROP_TABLE[9].Name := 'overflow-y'; PROP_TABLE[9].Id := cpiOverflowY;
  PROP_TABLE[10].Name := 'box-sizing'; PROP_TABLE[10].Id := cpiBoxSizing;
  PROP_TABLE[11].Name := 'width'; PROP_TABLE[11].Id := cpiWidth;
  PROP_TABLE[12].Name := 'height'; PROP_TABLE[12].Id := cpiHeight;
  PROP_TABLE[13].Name := 'min-width'; PROP_TABLE[13].Id := cpiMinWidth;
  PROP_TABLE[14].Name := 'max-width'; PROP_TABLE[14].Id := cpiMaxWidth;
  PROP_TABLE[15].Name := 'min-height'; PROP_TABLE[15].Id := cpiMinHeight;
  PROP_TABLE[16].Name := 'max-height'; PROP_TABLE[16].Id := cpiMaxHeight;
  PROP_TABLE[17].Name := 'margin'; PROP_TABLE[17].Id := cpiMargin;
  PROP_TABLE[18].Name := 'margin-top'; PROP_TABLE[18].Id := cpiMarginTop;
  PROP_TABLE[19].Name := 'margin-right'; PROP_TABLE[19].Id := cpiMarginRight;
  PROP_TABLE[20].Name := 'margin-bottom'; PROP_TABLE[20].Id := cpiMarginBottom;
  PROP_TABLE[21].Name := 'margin-left'; PROP_TABLE[21].Id := cpiMarginLeft;
  PROP_TABLE[22].Name := 'padding'; PROP_TABLE[22].Id := cpiPadding;
  PROP_TABLE[23].Name := 'padding-top'; PROP_TABLE[23].Id := cpiPaddingTop;
  PROP_TABLE[24].Name := 'padding-right'; PROP_TABLE[24].Id := cpiPaddingRight;
  PROP_TABLE[25].Name := 'padding-bottom'; PROP_TABLE[25].Id := cpiPaddingBottom;
  PROP_TABLE[26].Name := 'padding-left'; PROP_TABLE[26].Id := cpiPaddingLeft;
  PROP_TABLE[27].Name := 'border'; PROP_TABLE[27].Id := cpiBorder;
  PROP_TABLE[28].Name := 'border-top'; PROP_TABLE[28].Id := cpiBorderTop;
  PROP_TABLE[29].Name := 'border-right'; PROP_TABLE[29].Id := cpiBorderRight;
  PROP_TABLE[30].Name := 'border-bottom'; PROP_TABLE[30].Id := cpiBorderBottom;
  PROP_TABLE[31].Name := 'border-left'; PROP_TABLE[31].Id := cpiBorderLeft;
  PROP_TABLE[32].Name := 'border-width'; PROP_TABLE[32].Id := cpiBorderWidth;
  PROP_TABLE[33].Name := 'border-top-width'; PROP_TABLE[33].Id := cpiBorderTopWidth;
  PROP_TABLE[34].Name := 'border-right-width'; PROP_TABLE[34].Id := cpiBorderRightWidth;
  PROP_TABLE[35].Name := 'border-bottom-width'; PROP_TABLE[35].Id := cpiBorderBottomWidth;
  PROP_TABLE[36].Name := 'border-left-width'; PROP_TABLE[36].Id := cpiBorderLeftWidth;
  PROP_TABLE[37].Name := 'border-style'; PROP_TABLE[37].Id := cpiBorderStyle;
  PROP_TABLE[38].Name := 'border-top-style'; PROP_TABLE[38].Id := cpiBorderTopStyle;
  PROP_TABLE[39].Name := 'border-right-style'; PROP_TABLE[39].Id := cpiBorderRightStyle;
  PROP_TABLE[40].Name := 'border-bottom-style'; PROP_TABLE[40].Id := cpiBorderBottomStyle;
  PROP_TABLE[41].Name := 'border-left-style'; PROP_TABLE[41].Id := cpiBorderLeftStyle;
  PROP_TABLE[42].Name := 'border-color'; PROP_TABLE[42].Id := cpiBorderColor;
  PROP_TABLE[43].Name := 'border-top-color'; PROP_TABLE[43].Id := cpiBorderTopColor;
  PROP_TABLE[44].Name := 'border-right-color'; PROP_TABLE[44].Id := cpiBorderRightColor;
  PROP_TABLE[45].Name := 'border-bottom-color'; PROP_TABLE[45].Id := cpiBorderBottomColor;
  PROP_TABLE[46].Name := 'border-left-color'; PROP_TABLE[46].Id := cpiBorderLeftColor;
  PROP_TABLE[47].Name := 'border-radius'; PROP_TABLE[47].Id := cpiBorderRadius;
  PROP_TABLE[48].Name := 'border-top-left-radius'; PROP_TABLE[48].Id := cpiBorderTopLeftRadius;
  PROP_TABLE[49].Name := 'border-top-right-radius'; PROP_TABLE[49].Id := cpiBorderTopRightRadius;
  PROP_TABLE[50].Name := 'border-bottom-right-radius'; PROP_TABLE[50].Id := cpiBorderBottomRightRadius;
  PROP_TABLE[51].Name := 'border-bottom-left-radius'; PROP_TABLE[51].Id := cpiBorderBottomLeftRadius;
  PROP_TABLE[52].Name := 'color'; PROP_TABLE[52].Id := cpiColor;
  PROP_TABLE[53].Name := 'background-color'; PROP_TABLE[53].Id := cpiBackgroundColor;
  PROP_TABLE[54].Name := 'opacity'; PROP_TABLE[54].Id := cpiOpacity;
  PROP_TABLE[55].Name := 'visibility'; PROP_TABLE[55].Id := cpiVisibility;
  PROP_TABLE[56].Name := 'flex-direction'; PROP_TABLE[56].Id := cpiFlexDirection;
  PROP_TABLE[57].Name := 'flex-wrap'; PROP_TABLE[57].Id := cpiFlexWrap;
  PROP_TABLE[58].Name := 'justify-content'; PROP_TABLE[58].Id := cpiJustifyContent;
  PROP_TABLE[59].Name := 'align-items'; PROP_TABLE[59].Id := cpiAlignItems;
  PROP_TABLE[60].Name := 'flex-grow'; PROP_TABLE[60].Id := cpiFlexGrow;
  PROP_TABLE[61].Name := 'flex-shrink'; PROP_TABLE[61].Id := cpiFlexShrink;
  PROP_TABLE[62].Name := 'flex-basis'; PROP_TABLE[62].Id := cpiFlexBasis;
  PROP_TABLE[63].Name := 'font-family'; PROP_TABLE[63].Id := cpiFontFamily;
  PROP_TABLE[64].Name := 'font-size'; PROP_TABLE[64].Id := cpiFontSize;
  PROP_TABLE[65].Name := 'font-style'; PROP_TABLE[65].Id := cpiFontStyle;
  PROP_TABLE[66].Name := 'font-weight'; PROP_TABLE[66].Id := cpiFontWeight;
  PROP_TABLE[67].Name := 'line-height'; PROP_TABLE[67].Id := cpiLineHeight;
  PROP_TABLE[68].Name := 'text-align'; PROP_TABLE[68].Id := cpiTextAlign;
  PROP_TABLE[69].Name := 'text-decoration'; PROP_TABLE[69].Id := cpiTextDecoration;
  PROP_TABLE[70].Name := 'cursor'; PROP_TABLE[70].Id := cpiCursor;
end;

function CSSPropertyNameToId(const AName: string): TCSSPropertyId;
var
  LowName: string;
  I      : Int32;
begin
  LowName := LowerCase(Trim(AName));
  if (Length(LowName) >= 2) and (LowName[0] = Ord('-')) and (LowName[1] = Ord('-')) then
  begin
    Result := cpiCustom;
    Exit;
  end;

  InitPropTable();
  for I := Low(PROP_TABLE) to High(PROP_TABLE) do
  begin
    if PROP_TABLE[I].Name = LowName then
    begin
      Result := PROP_TABLE[I].Id;
      Exit;
    end;
  end;
  Result := cpiUnknown;
end;

function CSSPropertyIdToName(const AId: TCSSPropertyId): string;
var
  I: Int32;
begin
  InitPropTable();
  for I := Low(PROP_TABLE) to High(PROP_TABLE) do
  begin
    if PROP_TABLE[I].Id = AId then
    begin
      Result := PROP_TABLE[I].Name;
      Exit;
    end;
  end;

  case AId of
    cpiCustom:  Result := '--custom';
    cpiUnknown: Result := 'unknown';
  else
    Result := '';
  end;
end;

function CSSIsInheritedProperty(const AId: TCSSPropertyId): Boolean;
begin
  case AId of
    cpiColor,
    cpiFontFamily,
    cpiFontSize,
    cpiFontStyle,
    cpiFontWeight,
    cpiLineHeight,
    cpiTextAlign,
    cpiVisibility,
    cpiCursor:
      Result := True;
  else
    Result := False;
  end;
end;

function CSSIsShorthandProperty(const AId: TCSSPropertyId): Boolean;
begin
  case AId of
    cpiMargin,
    cpiPadding,
    cpiBorder,
    cpiBorderTop,
    cpiBorderRight,
    cpiBorderBottom,
    cpiBorderLeft,
    cpiBorderWidth,
    cpiBorderStyle,
    cpiBorderColor,
    cpiBorderRadius,
    cpiOverflow:
      Result := True;
  else
    Result := False;
  end;
end;

// ── TCSSPropertyValue ───────────────────────────────────────────────────────

procedure InitEmptyPropertyValue(var AVal: TCSSPropertyValue);
begin
  AVal.Kind := cvkUnset;
  FillByte(AVal.Color, SizeOf(AVal.Color), 0);
  FillByte(AVal.Length, SizeOf(AVal.Length), 0);
  FillByte(AVal.Box, SizeOf(AVal.Box), 0);
  AVal.Number := 0.0;
  AVal.Keyword := '';
  AVal.Str := '';
end;

function TCSSPropertyValue.FromColor(const AColor: TCSSColor): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkColor;
  Result.Color := AColor;
end;

function TCSSPropertyValue.FromLength(const ALength: TCSSLength): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkLength;
  Result.Length := ALength;
end;

function TCSSPropertyValue.FromBox(const ABox: TCSSBox): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkBox;
  Result.Box := ABox;
end;

function TCSSPropertyValue.FromNumber(const ANum: Float64): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkNumber;
  Result.Number := ANum;
end;

function TCSSPropertyValue.FromKeyword(const AKeyword: string): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkKeyword;
  Result.Keyword := AKeyword;
end;

function TCSSPropertyValue.FromString(const AStr: string): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkString;
  Result.Str := AStr;
end;

function TCSSPropertyValue.Initial(): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkInitial;
end;

function TCSSPropertyValue.Inherit(): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkInherit;
end;

function TCSSPropertyValue.Unset(): TCSSPropertyValue;
begin
  InitEmptyPropertyValue(Result);
  Result.Kind := cvkUnset;
end;

function TCSSPropertyValue.AsDisplay(const ADefault: TCSSDisplay): TCSSDisplay;
begin
  if (Kind = cvkKeyword) and TryParseDisplay(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsPosition(const ADefault: TCSSPosition): TCSSPosition;
begin
  if (Kind = cvkKeyword) and TryParsePosition(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsVisibility(const ADefault: TCSSVisibility): TCSSVisibility;
begin
  if (Kind = cvkKeyword) and TryParseVisibility(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsOverflow(const ADefault: TCSSOverflow): TCSSOverflow;
begin
  if (Kind = cvkKeyword) and TryParseOverflow(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsBorderStyle(const ADefault: TCSSBorderStyle): TCSSBorderStyle;
begin
  if (Kind = cvkKeyword) and TryParseBorderStyle(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsBoxSizing(const ADefault: TCSSBoxSizing): TCSSBoxSizing;
begin
  if (Kind = cvkKeyword) and TryParseBoxSizing(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsFlexDirection(const ADefault: TCSSFlexDirection): TCSSFlexDirection;
begin
  if (Kind = cvkKeyword) and TryParseFlexDirection(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsFlexWrap(const ADefault: TCSSFlexWrap): TCSSFlexWrap;
begin
  if (Kind = cvkKeyword) and TryParseFlexWrap(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsJustifyContent(const ADefault: TCSSJustifyContent): TCSSJustifyContent;
begin
  if (Kind = cvkKeyword) and TryParseJustifyContent(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsAlignItems(const ADefault: TCSSAlignItems): TCSSAlignItems;
begin
  if (Kind = cvkKeyword) and TryParseAlignItems(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsFontStyle(const ADefault: TCSSFontStyle): TCSSFontStyle;
begin
  if (Kind = cvkKeyword) and TryParseFontStyle(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsTextAlign(const ADefault: TCSSTextAlign): TCSSTextAlign;
begin
  if (Kind = cvkKeyword) and TryParseTextAlign(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.AsTextDecoration(const ADefault: TCSSTextDecoration): TCSSTextDecoration;
begin
  if (Kind = cvkKeyword) and TryParseTextDecoration(Keyword, Result) then
    Exit;
  Result := ADefault;
end;

function TCSSPropertyValue.ToString(): string;
begin
  case Kind of
    cvkColor:   Result := Color.ToHex(Color.A <> 255);
    cvkLength:  Result := Length.ToString();
    cvkBox:     Result := Format('%s %s %s %s', [Box.Top.ToString(), Box.Right.ToString(), Box.Bottom.ToString(), Box.Left.ToString()]);
    cvkNumber:  Result := FloatToStr(Number);
    cvkKeyword: Result := Keyword;
    cvkString:  Result := Str;
    cvkInitial: Result := 'initial';
    cvkInherit: Result := 'inherit';
    cvkUnset:   Result := 'unset';
    cvkCustom:  Result := Str;
  else
    Result := '';
  end;
end;

function TCSSPropertyValue.Equals(const AOther: TCSSPropertyValue): Boolean;
begin
  if Kind <> AOther.Kind then
    Exit(False);
  case Kind of
    cvkColor:   Result := Color.Equals(AOther.Color);
    cvkLength:  Result := Length.Equals(AOther.Length);
    cvkBox:     Result := Box.Equals(AOther.Box);
    cvkNumber:  Result := Abs(Number - AOther.Number) < 0.00001;
    cvkKeyword: Result := Keyword = AOther.Keyword;
    cvkString,
    cvkCustom:  Result := Str = AOther.Str;
    cvkInitial,
    cvkInherit,
    cvkUnset:   Result := True;
  else
    Result := False;
  end;
end;

// ── TCSSStyleDeclaration ────────────────────────────────────────────────────

constructor TCSSStyleDeclaration.Create(const APropId: TCSSPropertyId; const AValue: TCSSPropertyValue; const AImportant: Boolean);
begin
  inherited Create();
  FPropertyId := APropId;
  FCustomName := '';
  FValue      := AValue;
  FImportant  := AImportant;
end;

constructor TCSSStyleDeclaration.CreateCustom(const AName: string; const AValue: TCSSPropertyValue; const AImportant: Boolean);
begin
  inherited Create();
  FPropertyId := cpiCustom;
  FCustomName := AName;
  FValue      := AValue;
  FImportant  := AImportant;
end;

function TCSSStyleDeclaration.Clone(): TCSSStyleDeclaration;
begin
  if FPropertyId = cpiCustom then
    Result := TCSSStyleDeclaration.CreateCustom(FCustomName, FValue, FImportant)
  else
    Result := TCSSStyleDeclaration.Create(FPropertyId, FValue, FImportant);
end;

// ── TCSSStyleBlock ──────────────────────────────────────────────────────────

constructor TCSSStyleBlock.Create();
begin
  inherited Create();
  FDeclarations := TObjectList.Create(True); // owns declarations
end;

destructor TCSSStyleBlock.Destroy();
begin
  FDeclarations := nil;
  inherited Destroy();
end;

function TCSSStyleBlock.GetItem(const AIndex: Int32): TCSSStyleDeclaration;
begin
  Result := TCSSStyleDeclaration(FDeclarations[AIndex]);
end;

function TCSSStyleBlock.GetCount(): Int32;
begin
  Result := FDeclarations.Count;
end;

procedure TCSSStyleBlock.Add(const ADecl: TCSSStyleDeclaration);
begin
  FDeclarations.Add(ADecl);
end;

procedure TCSSStyleBlock.SetProperty(const APropId: TCSSPropertyId; const AValue: TCSSPropertyValue; const AImportant: Boolean);
var
  Decl: TCSSStyleDeclaration;
begin
  if FindDeclaration(APropId, Decl) then
  begin
    // Update existing if not overridden by higher importance
    if (not Decl.Important) or AImportant then
    begin
      Decl.Value     := AValue;
      Decl.Important := AImportant;
    end;
  end
  else
    Add(TCSSStyleDeclaration.Create(APropId, AValue, AImportant));
end;

procedure TCSSStyleBlock.SetCustom(const AName: string; const AValue: TCSSPropertyValue; const AImportant: Boolean);
var
  Decl: TCSSStyleDeclaration;
begin
  Decl := GetCustom(AName);
  if Decl <> nil then
  begin
    if (not Decl.Important) or AImportant then
    begin
      Decl.Value     := AValue;
      Decl.Important := AImportant;
    end;
  end
  else
    Add(TCSSStyleDeclaration.CreateCustom(AName, AValue, AImportant));
end;

function TCSSStyleBlock.FindDeclaration(const APropId: TCSSPropertyId; out ADecl: TCSSStyleDeclaration): Boolean;
var
  I: Int32;
  D: TCSSStyleDeclaration;
begin
  Result := False;
  // Search in reverse order so latest declaration wins
  for I := FDeclarations.Count - 1 downto 0 do
  begin
    D := TCSSStyleDeclaration(FDeclarations[I]);
    if D.PropertyId = APropId then
    begin
      ADecl := D;
      Result := True;
      Exit;
    end;
  end;
end;

function TCSSStyleBlock.GetDeclaration(const APropId: TCSSPropertyId): TCSSStyleDeclaration;
begin
  if not FindDeclaration(APropId, Result) then
    Result := nil;
end;

function TCSSStyleBlock.GetCustom(const AName: string): TCSSStyleDeclaration;
var
  I: Int32;
  D: TCSSStyleDeclaration;
begin
  Result := nil;
  for I := FDeclarations.Count - 1 downto 0 do
  begin
    D := TCSSStyleDeclaration(FDeclarations[I]);
    if (D.PropertyId = cpiCustom) and SameText(D.CustomName, AName) then
    begin
      Result := D;
      Exit;
    end;
  end;
end;

function TCSSStyleBlock.HasProperty(const APropId: TCSSPropertyId): Boolean;
var
  Dummy: TCSSStyleDeclaration;
begin
  Result := FindDeclaration(APropId, Dummy);
end;

procedure TCSSStyleBlock.RemoveProperty(const APropId: TCSSPropertyId);
var
  I: Int32;
begin
  for I := FDeclarations.Count - 1 downto 0 do
  begin
    if TCSSStyleDeclaration(FDeclarations[I]).PropertyId = APropId then
      FDeclarations.Delete(I);
  end;
end;

procedure TCSSStyleBlock.Clear();
begin
  FDeclarations.Clear();
end;

// ── Value Parsing Logic ─────────────────────────────────────────────────────

function ParseNodesToString(const ANodes: TObjectList): string;
var
  I      : Int32;
  Node   : TCSSNode;
  Tok    : TCSSToken;
  Func   : TCSSFunctionBlock;
  Blk    : TCSSSimpleBlock;
  CloseCh: string;
begin
  Result := '';
  if ANodes = nil then
    Exit;
  for I := 0 to ANodes.Count - 1 do
  begin
    Node := TCSSNode(ANodes[I]);
    if Node.NodeType = cntPreservedToken then
    begin
      Tok := TCSSPreservedToken(Node).Token;
      case Tok.TokenType of
        cttWhitespace: Result := Result + ' ';
        cttComma:      Result := Result + ', ';
        cttHash:       Result := Result + '#' + Tok.Value;
        cttPercentage: Result := Result + Tok.Value + '%';
        cttDimension:  Result := Result + Tok.Value + Tok.Unit_;
      else
        Result := Result + Tok.Value;
      end;
    end
    else if Node.NodeType = cntFunction then
    begin
      Func := TCSSFunctionBlock(Node);
      Result := Result + Func.Name + '(' + ParseNodesToString(Func.Children) + ')';
    end
    else if Node.NodeType = cntSimpleBlock then
    begin
      Blk := TCSSSimpleBlock(Node);
      case Blk.AssocToken.TokenType of
        cttOpenParen:  CloseCh := ')';
        cttOpenSquare: CloseCh := ']';
        cttOpenCurly:  CloseCh := '}';
      else
        CloseCh := '';
      end;
      Result := Result + Blk.AssocToken.Value + ParseNodesToString(Blk.Children) + CloseCh;
    end;
  end;
  Result := Trim(Result);
end;

function ParsePropertyValue(const APropId: TCSSPropertyId; const ANodes: TObjectList; out AValue: TCSSPropertyValue): Boolean;
var
  Col      : TCSSColor;
  Len      : TCSSLength;
  Box      : TCSSBox;
  BorderSide: TCSSBorderSide;
  Node     : TCSSNode;
  Tok      : TCSSToken;
  S        : string;
  Filtered : TObjectList;
  I        : Int32;
begin
  Result := False;
  if (ANodes = nil) or (ANodes.Count = 0) then
    Exit;

  // Filter out whitespace
  Filtered := TObjectList.Create(False);
  try
    for I := 0 to ANodes.Count - 1 do
    begin
      Node := TCSSNode(ANodes[I]);
      if (Node.NodeType = cntPreservedToken) and
         (TCSSPreservedToken(Node).Token.TokenType = cttWhitespace) then
        Continue;
      Filtered.Add(Node);
    end;

    if Filtered.Count = 0 then
      Exit;

    // Check generic CSS-wide keywords: initial, inherit, unset
    if Filtered.Count = 1 then
    begin
      Node := TCSSNode(Filtered[0]);
      if Node.NodeType = cntPreservedToken then
      begin
        Tok := TCSSPreservedToken(Node).Token;
        if Tok.TokenType = cttIdent then
        begin
          S := LowerCase(Tok.Value);
          if S = 'initial' then
          begin
            AValue := TCSSPropertyValue.Initial();
            Result := True;
            Exit;
          end
          else if S = 'inherit' then
          begin
            AValue := TCSSPropertyValue.Inherit();
            Result := True;
            Exit;
          end
          else if S = 'unset' then
          begin
            AValue := TCSSPropertyValue.Unset();
            Result := True;
            Exit;
          end;
        end;
      end;
    end;

    // Custom properties: capture raw token text
    if APropId = cpiCustom then
    begin
      AValue := TCSSPropertyValue.FromString(ParseNodesToString(ANodes));
      AValue.Kind := cvkCustom;
      Result := True;
      Exit;
    end;

    // Color properties
    case APropId of
      cpiColor,
      cpiBackgroundColor,
      cpiBorderColor,
      cpiBorderTopColor,
      cpiBorderRightColor,
      cpiBorderBottomColor,
      cpiBorderLeftColor:
      begin
        if ParseColorFromNodes(ANodes, Col) then
        begin
          AValue := TCSSPropertyValue.FromColor(Col);
          Result := True;
          Exit;
        end;
      end;
    end;

    // Dimension / Length properties
    case APropId of
      cpiWidth, cpiHeight,
      cpiMinWidth, cpiMaxWidth,
      cpiMinHeight, cpiMaxHeight,
      cpiTop, cpiRight, cpiBottom, cpiLeft,
      cpiFontSize, cpiLineHeight,
      cpiMarginTop, cpiMarginRight, cpiMarginBottom, cpiMarginLeft,
      cpiPaddingTop, cpiPaddingRight, cpiPaddingBottom, cpiPaddingLeft,
      cpiBorderTopWidth, cpiBorderRightWidth, cpiBorderBottomWidth, cpiBorderLeftWidth,
      cpiBorderTopLeftRadius, cpiBorderTopRightRadius,
      cpiBorderBottomRightRadius, cpiBorderBottomLeftRadius,
      cpiFlexBasis:
      begin
        if ParseLengthFromNodes(ANodes, Len) then
        begin
          AValue := TCSSPropertyValue.FromLength(Len);
          Result := True;
          Exit;
        end;
      end;
    end;

    // Box Model shorthands: margin, padding, border-width, border-radius
    case APropId of
      cpiMargin, cpiPadding, cpiBorderWidth, cpiBorderRadius:
      begin
        if ParseBoxFromNodes(ANodes, Box) then
        begin
          AValue := TCSSPropertyValue.FromBox(Box);
          Result := True;
          Exit;
        end;
      end;
    end;

    // Border shorthands: border, border-top, border-right, border-bottom, border-left
    case APropId of
      cpiBorder, cpiBorderTop, cpiBorderRight, cpiBorderBottom, cpiBorderLeft:
      begin
        if ParseBorderSideFromNodes(ANodes, BorderSide) then
        begin
          // For composite border side, we store a string representation or custom keyword
          AValue := TCSSPropertyValue.FromKeyword(Format('%s %s %s', [
            BorderSide.Width.ToString(),
            BorderStyleToString(BorderSide.Style),
            BorderSide.Color.ToHex(BorderSide.Color.A <> 255)
          ]));
          Result := True;
          Exit;
        end;
      end;
    end;

    // Keyword properties
    if Filtered.Count = 1 then
    begin
      Node := TCSSNode(Filtered[0]);
      if Node.NodeType = cntPreservedToken then
      begin
        Tok := TCSSPreservedToken(Node).Token;
        if Tok.TokenType = cttIdent then
        begin
          AValue := TCSSPropertyValue.FromKeyword(Tok.Value);
          Result := True;
          Exit;
        end
        else if Tok.TokenType = cttNumber then
        begin
          // Numeric value (e.g. z-index: 100, opacity: 0.5, flex-grow: 1)
          AValue := TCSSPropertyValue.FromNumber(Tok.NumericVal);
          Result := True;
          Exit;
        end
        else if Tok.TokenType = cttString then
        begin
          AValue := TCSSPropertyValue.FromString(Tok.Value);
          Result := True;
          Exit;
        end;
      end;
    end;

    // Generic fallback: string representation
    AValue := TCSSPropertyValue.FromString(ParseNodesToString(ANodes));
    Result := True;
  finally
    Filtered := nil;
  end;
end;

procedure TCSSStyleBlock.PopulateFromAST(const ADeclarations: TObjectList; const AExpandShorthands: Boolean);
var
  I           : Int32;
  ASTDecl     : TCSSDeclaration;
  PropId      : TCSSPropertyId;
  Val         : TCSSPropertyValue;
  Side        : TCSSBorderSide;
  Box         : TCSSBox;
begin
  if ADeclarations = nil then
    Exit;

  for I := 0 to ADeclarations.Count - 1 do
  begin
    if not (TObject(ADeclarations[I]) is TCSSDeclaration) then
      Continue;
    ASTDecl := TCSSDeclaration(ADeclarations[I]);
    PropId  := CSSPropertyNameToId(ASTDecl.Name);

    if PropId = cpiCustom then
    begin
      if ParsePropertyValue(cpiCustom, ASTDecl.Value, Val) then
        SetCustom(ASTDecl.Name, Val, ASTDecl.Important);
      Continue;
    end;

    if PropId = cpiUnknown then
    begin
      // Store unknown declaration as raw string
      Val := TCSSPropertyValue.FromString(ParseNodesToString(ASTDecl.Value));
      Add(TCSSStyleDeclaration.CreateCustom(ASTDecl.Name, Val, ASTDecl.Important));
      Continue;
    end;

    // Parse value
    if not ParsePropertyValue(PropId, ASTDecl.Value, Val) then
      Continue;

    // Shorthand expansions
    if AExpandShorthands then
    begin
      case PropId of
        cpiMargin:
        begin
          if Val.Kind = cvkBox then
          begin
            SetProperty(cpiMarginTop, TCSSPropertyValue.FromLength(Val.Box.Top), ASTDecl.Important);
            SetProperty(cpiMarginRight, TCSSPropertyValue.FromLength(Val.Box.Right), ASTDecl.Important);
            SetProperty(cpiMarginBottom, TCSSPropertyValue.FromLength(Val.Box.Bottom), ASTDecl.Important);
            SetProperty(cpiMarginLeft, TCSSPropertyValue.FromLength(Val.Box.Left), ASTDecl.Important);
          end
          else
            SetProperty(cpiMargin, Val, ASTDecl.Important);
        end;
        cpiPadding:
        begin
          if Val.Kind = cvkBox then
          begin
            SetProperty(cpiPaddingTop, TCSSPropertyValue.FromLength(Val.Box.Top), ASTDecl.Important);
            SetProperty(cpiPaddingRight, TCSSPropertyValue.FromLength(Val.Box.Right), ASTDecl.Important);
            SetProperty(cpiPaddingBottom, TCSSPropertyValue.FromLength(Val.Box.Bottom), ASTDecl.Important);
            SetProperty(cpiPaddingLeft, TCSSPropertyValue.FromLength(Val.Box.Left), ASTDecl.Important);
          end
          else
            SetProperty(cpiPadding, Val, ASTDecl.Important);
        end;
        cpiBorderWidth:
        begin
          if Val.Kind = cvkBox then
          begin
            SetProperty(cpiBorderTopWidth, TCSSPropertyValue.FromLength(Val.Box.Top), ASTDecl.Important);
            SetProperty(cpiBorderRightWidth, TCSSPropertyValue.FromLength(Val.Box.Right), ASTDecl.Important);
            SetProperty(cpiBorderBottomWidth, TCSSPropertyValue.FromLength(Val.Box.Bottom), ASTDecl.Important);
            SetProperty(cpiBorderLeftWidth, TCSSPropertyValue.FromLength(Val.Box.Left), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorderWidth, Val, ASTDecl.Important);
        end;
        cpiBorderRadius:
        begin
          if Val.Kind = cvkBox then
          begin
            SetProperty(cpiBorderTopLeftRadius, TCSSPropertyValue.FromLength(Val.Box.Top), ASTDecl.Important);
            SetProperty(cpiBorderTopRightRadius, TCSSPropertyValue.FromLength(Val.Box.Right), ASTDecl.Important);
            SetProperty(cpiBorderBottomRightRadius, TCSSPropertyValue.FromLength(Val.Box.Bottom), ASTDecl.Important);
            SetProperty(cpiBorderBottomLeftRadius, TCSSPropertyValue.FromLength(Val.Box.Left), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorderRadius, Val, ASTDecl.Important);
        end;
        cpiBorder:
        begin
          if ParseBorderSideFromNodes(ASTDecl.Value, Side) then
          begin
            Box := TCSSBox.All(Side.Width);
            SetProperty(cpiBorderTopWidth, TCSSPropertyValue.FromLength(Box.Top), ASTDecl.Important);
            SetProperty(cpiBorderRightWidth, TCSSPropertyValue.FromLength(Box.Right), ASTDecl.Important);
            SetProperty(cpiBorderBottomWidth, TCSSPropertyValue.FromLength(Box.Bottom), ASTDecl.Important);
            SetProperty(cpiBorderLeftWidth, TCSSPropertyValue.FromLength(Box.Left), ASTDecl.Important);

            SetProperty(cpiBorderTopStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderRightStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderBottomStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderLeftStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);

            SetProperty(cpiBorderTopColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
            SetProperty(cpiBorderRightColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
            SetProperty(cpiBorderBottomColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
            SetProperty(cpiBorderLeftColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorder, Val, ASTDecl.Important);
        end;
        cpiBorderTop:
        begin
          if ParseBorderSideFromNodes(ASTDecl.Value, Side) then
          begin
            SetProperty(cpiBorderTopWidth, TCSSPropertyValue.FromLength(Side.Width), ASTDecl.Important);
            SetProperty(cpiBorderTopStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderTopColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorderTop, Val, ASTDecl.Important);
        end;
        cpiBorderRight:
        begin
          if ParseBorderSideFromNodes(ASTDecl.Value, Side) then
          begin
            SetProperty(cpiBorderRightWidth, TCSSPropertyValue.FromLength(Side.Width), ASTDecl.Important);
            SetProperty(cpiBorderRightStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderRightColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorderRight, Val, ASTDecl.Important);
        end;
        cpiBorderBottom:
        begin
          if ParseBorderSideFromNodes(ASTDecl.Value, Side) then
          begin
            SetProperty(cpiBorderBottomWidth, TCSSPropertyValue.FromLength(Side.Width), ASTDecl.Important);
            SetProperty(cpiBorderBottomStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderBottomColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorderBottom, Val, ASTDecl.Important);
        end;
        cpiBorderLeft:
        begin
          if ParseBorderSideFromNodes(ASTDecl.Value, Side) then
          begin
            SetProperty(cpiBorderLeftWidth, TCSSPropertyValue.FromLength(Side.Width), ASTDecl.Important);
            SetProperty(cpiBorderLeftStyle, TCSSPropertyValue.FromKeyword(BorderStyleToString(Side.Style)), ASTDecl.Important);
            SetProperty(cpiBorderLeftColor, TCSSPropertyValue.FromColor(Side.Color), ASTDecl.Important);
          end
          else
            SetProperty(cpiBorderLeft, Val, ASTDecl.Important);
        end;
      else
        SetProperty(PropId, Val, ASTDecl.Important);
      end;
    end
    else
      SetProperty(PropId, Val, ASTDecl.Important);
  end;
end;

function TCSSStyleBlock.FromDeclarationList(const ADeclarations: TObjectList; const AExpandShorthands: Boolean): TCSSStyleBlock;
begin
  Result := TCSSStyleBlock.Create();
  Result.PopulateFromAST(ADeclarations, AExpandShorthands);
end;

function TCSSStyleBlock.FromCSS(const ACSS: string; const AExpandShorthands: Boolean): TCSSStyleBlock;
var
  Tokens: TCSSTokenArray;
  Parser: TCSSParser;
  Decls : TObjectList;
begin
  Result := TCSSStyleBlock.Create();
  Tokens := TokenizeCSS(ACSS);
  Parser := TCSSParser.Create(Tokens);
  try
    Decls := Parser.ParseDeclarationList();
    try
      Result.PopulateFromAST(Decls, AExpandShorthands);
    finally
      Decls := nil;
    end;
  finally
    Parser := nil;
  end;
end;

end.
