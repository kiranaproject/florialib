unit Floria.Toolkit.CSS;


interface

uses
  SysUtils, Classes, Math, Generics.Collections, StrUtils,
  Floria.Toolkit.Types,
  Floria.CSS.Types, Floria.CSS.AST, Floria.CSS.Parser,
  Floria.CSS.Values, Floria.CSS.Properties, Floria.CSS.Cascade;

type
  { RGBA Color representation (0.0 .. 1.0) }
  TFtRgbaColor = record
    R, G, B, A: Float64;
  end;

  { Resolved style properties for a widget }
  TFtWidgetStyle = record
    HasBgColor: Boolean;
    BgColor: TFtRgbaColor;

    HasTextColor: Boolean;
    TextColor: TFtRgbaColor;

    HasBorderColor: Boolean;
    BorderColor: TFtRgbaColor;

    HasBorderWidth: Boolean;
    BorderWidth: Float64;

    HasBorderRadius: Boolean;
    BorderRadius: Float64;

    HasShadow: Boolean;
    EnableShadow: Boolean;

    HasFontSize: Boolean;
    FontSize: Float64;

    HasFontWeight: Boolean;
    FontBold: Boolean;

    HasOpacity: Boolean;
    Opacity: Float64;

    HasBackdropBlur: Boolean;
    BackdropBlur: Float64;

    HasTransition: Boolean;
    TransitionProp: string;
    TransitionDurationMs: Int32;
    TransitionTiming: string;

    HasTextAlign: Boolean;
    TextAlign: string;

    HasDisplay: Boolean;
    Display: string;

    HasFlexDirection: Boolean;
    FlexDirection: string;

    HasFlexWrap: Boolean;
    FlexWrap: string;

    HasJustifyContent: Boolean;
    JustifyContent: string;

    HasAlignItems: Boolean;
    AlignItems: string;

    HasAlignSelf: Boolean;
    AlignSelf: string;

    HasFlexGrow: Boolean;
    FlexGrow: Float64;

    HasFlexShrink: Boolean;
    FlexShrink: Float64;

    HasFlexBasis: Boolean;
    FlexBasis: Float64;

    HasGap: Boolean;
    Gap: Float64;

    HasMarginLeft: Boolean;
    MarginLeft: Float64;
    HasMarginTop: Boolean;
    MarginTop: Float64;
    HasMarginRight: Boolean;
    MarginRight: Float64;
    HasMarginBottom: Boolean;
    MarginBottom: Float64;

    HasColumnGap: Boolean;
    ColumnGap: Float64;
    HasRowGap: Boolean;
    RowGap: Float64;
    HasGridTemplateColumns: Boolean;
    GridTemplateColumns: string;
    HasGridTemplateRows: Boolean;
    GridTemplateRows: string;
    HasGridColumn: Boolean;
    GridColumn: Int32;
    HasGridRow: Boolean;
    GridRow: Int32;
    HasGridColSpan: Boolean;
    GridColSpan: Int32;
    HasGridRowSpan: Boolean;
    GridRowSpan: Int32;

    procedure Init();
    procedure Merge(const Other: TFtWidgetStyle);
  end;

type
  TFtStyleSheetChangeNotify = procedure() of object;

  TFtStyleCacheEntry = record
    Hash        : UInt32;
    Epoch       : UInt32;
    DarkMode    : Boolean;
    ElementType : string;
    Id          : string;
    Classes     : string;
    Pseudo      : string;
    InlineCss   : string;
    Style       : TFtWidgetStyle;
  end;

  { Stylesheet manager backed by Floria.CSS }
  TFtStyleSheet = class
  private
    FResolver: TCSSStyleResolver;
    FOnChange: TFtStyleSheetChangeNotify;
    FRootNormalBlock: TCSSStyleBlock;
    FRootDarkBlock: TCSSStyleBlock;
    FRootHoverBlock: TCSSStyleBlock;
    FRootDisabledBlock: TCSSStyleBlock;
    FRootDarkHoverBlock: TCSSStyleBlock;
    FRootDarkDisabledBlock: TCSSStyleBlock;
    FCache: array of TFtStyleCacheEntry;
    FCacheCount: Int32;
    FStyleEpoch: UInt32;

    procedure ClearRootBlocks();
    procedure InvalidateStyleCache();
    procedure GrowStyleCache();
    function LookupCachedStyle(AHash: UInt32; ADark: Boolean;
      const AElementType, AId, AClasses, APseudo, AInlineCss: string;
      out AStyle: TFtWidgetStyle): Boolean;
    procedure StoreCachedStyle(AHash: UInt32; ADark: Boolean;
      const AElementType, AId, AClasses, APseudo, AInlineCss: string;
      const AStyle: TFtWidgetStyle);
    function GetRootBlock(const AClasses, APseudo: string): TCSSStyleBlock;
    function GetCustomVarValue(const AVarName: string; ALocalBlock: TCSSStyleBlock; const AClasses, APseudo: string): string;
    function ResolveVarsInString(const S: string; ALocalBlock: TCSSStyleBlock; const AClasses, APseudo: string; ADepth: Int32 = 0): string;
    procedure ApplyStyleBlock(ABlock: TCSSStyleBlock; var AStyle: TFtWidgetStyle; const AClasses: string = ''; const APseudo: string = '');
    procedure ApplyBaselineDefaults(var AStyle: TFtWidgetStyle; const AElementType, AClasses, APseudo: string);
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Clear();
    function LoadFromFile(const APath: string): Boolean;
    function LoadFromString(const ACss: string): Boolean;

    function ResolveStyle(const AElementType, AId, AClasses, APseudo: string; const AInlineCss: string = ''): TFtWidgetStyle;
    function ParseInlineStyle(const AInlineCss: string; const AClasses: string = ''; const APseudo: string = ''): TFtWidgetStyle;

    function GetVariable(const AVarName: string; const AClasses: string = ''; const APseudo: string = ''): string;
    function ResolveString(const S: string; const AClasses: string = ''; const APseudo: string = ''): string;

    property OnChange: TFtStyleSheetChangeNotify read FOnChange write FOnChange;
  end;

{ Helper functions }
function FtRgba(R, G, B: Float64; A: Float64 = 1.0): TFtRgbaColor;
function FtParseColor(const S: string; out Col: TFtRgbaColor): Boolean;
function FtParseLength(const S: string; out Val: Float64): Boolean;
function FtParseOpacity(const S: string; out Val: Float64): Boolean;
function FtParseTimeMs(const S: string; out Ms: Int32): Boolean;
function FtParseTransition(const S: string; out Prop: string; out DurationMs: Int32; out Timing: string): Boolean;

{ Global default stylesheet }
function FtGetStyleSheet(): TFtStyleSheet;
function FtLoadStyleSheet(const APath: string): Boolean;
function FtLoadStyleSheetString(const ACss: string): Boolean;
// Append rules to the sheet already loaded, instead of replacing it. A consumer that
// wants to restyle a few widgets should not have to reproduce the whole theme.
function FtAppendStyleSheet(const ACss: string): Boolean;
procedure FtSetCssDarkMode(AValue: Boolean);
function FtGetCssDarkMode(): Boolean;

implementation

var
  GStyleSheet: TFtStyleSheet = nil;
  GCssDarkMode: Boolean = False;

procedure FtSetCssDarkMode(AValue: Boolean);
begin
  GCssDarkMode := AValue;
end;

function FtGetCssDarkMode(): Boolean;
begin
  Result := GCssDarkMode;
end;

function FtRgba(R, G, B: Float64; A: Float64 = 1.0): TFtRgbaColor;
begin
  Result.R := R;
  Result.G := G;
  Result.B := B;
  Result.A := A;
end;

procedure TFtWidgetStyle.Init();
begin
  HasBgColor := False;
  BgColor := FtRgba(0.0, 0.0, 0.0, 1.0);

  HasTextColor := False;
  TextColor := FtRgba(0.0, 0.0, 0.0, 1.0);

  HasBorderColor := False;
  BorderColor := FtRgba(0.0, 0.0, 0.0, 1.0);

  HasBorderWidth := False;
  BorderWidth := 0.0;

  HasBorderRadius := False;
  BorderRadius := 0.0;

  HasShadow := False;
  EnableShadow := False;

  HasFontSize := False;
  FontSize := 13.0;

  HasFontWeight := False;
  FontBold := False;

  HasOpacity := False;
  Opacity := 1.0;

  HasBackdropBlur := False;
  BackdropBlur := 0.0;

  HasTransition := False;
  TransitionProp := '';
  TransitionDurationMs := 0;
  TransitionTiming := 'ease';

  HasTextAlign := False;
  TextAlign := '';

  HasDisplay := False;
  Display := '';
  HasFlexDirection := False;
  FlexDirection := '';
  HasFlexWrap := False;
  FlexWrap := '';
  HasJustifyContent := False;
  JustifyContent := '';
  HasAlignItems := False;
  AlignItems := '';
  HasAlignSelf := False;
  AlignSelf := '';
  HasFlexGrow := False;
  FlexGrow := 0.0;
  HasFlexShrink := False;
  FlexShrink := 1.0;
  HasFlexBasis := False;
  FlexBasis := -1.0;
  HasGap := False;
  Gap := 0.0;
  HasMarginLeft := False;
  MarginLeft := 0.0;
  HasMarginTop := False;
  MarginTop := 0.0;
  HasMarginRight := False;
  MarginRight := 0.0;
  HasMarginBottom := False;
  MarginBottom := 0.0;
  HasColumnGap := False;
  ColumnGap := 0.0;
  HasRowGap := False;
  RowGap := 0.0;
  HasGridTemplateColumns := False;
  GridTemplateColumns := '';
  HasGridTemplateRows := False;
  GridTemplateRows := '';
  HasGridColumn := False;
  GridColumn := 0;
  HasGridRow := False;
  GridRow := 0;
  HasGridColSpan := False;
  GridColSpan := 1;
  HasGridRowSpan := False;
  GridRowSpan := 1;
end;

procedure TFtWidgetStyle.Merge(const Other: TFtWidgetStyle);
begin
  if Other.HasBgColor then
  begin
    HasBgColor := True;
    BgColor := Other.BgColor;
  end;
  if Other.HasTextColor then
  begin
    HasTextColor := True;
    TextColor := Other.TextColor;
  end;
  if Other.HasBorderColor then
  begin
    HasBorderColor := True;
    BorderColor := Other.BorderColor;
  end;
  if Other.HasBorderWidth then
  begin
    HasBorderWidth := True;
    BorderWidth := Other.BorderWidth;
    if Other.BorderWidth <= 0.0 then
      HasBorderColor := False;
  end;
  if Other.HasBorderRadius then
  begin
    HasBorderRadius := True;
    BorderRadius := Other.BorderRadius;
  end;
  if Other.HasShadow then
  begin
    HasShadow := True;
    EnableShadow := Other.EnableShadow;
  end;
  if Other.HasFontSize then
  begin
    HasFontSize := True;
    FontSize := Other.FontSize;
  end;
  if Other.HasFontWeight then
  begin
    HasFontWeight := True;
    FontBold := Other.FontBold;
  end;
  if Other.HasOpacity then
  begin
    HasOpacity := True;
    Opacity := Other.Opacity;
  end;
  if Other.HasBackdropBlur then
  begin
    HasBackdropBlur := True;
    BackdropBlur := Other.BackdropBlur;
  end;
  if Other.HasTransition then
  begin
    HasTransition := True;
    TransitionProp := Other.TransitionProp;
    TransitionDurationMs := Other.TransitionDurationMs;
    TransitionTiming := Other.TransitionTiming;
  end;
  if Other.HasTextAlign then
  begin
    HasTextAlign := True;
    TextAlign := Other.TextAlign;
  end;
  if Other.HasDisplay then
  begin
    HasDisplay := True;
    Display := Other.Display;
  end;
  if Other.HasFlexDirection then
  begin
    HasFlexDirection := True;
    FlexDirection := Other.FlexDirection;
  end;
  if Other.HasFlexWrap then
  begin
    HasFlexWrap := True;
    FlexWrap := Other.FlexWrap;
  end;
  if Other.HasJustifyContent then
  begin
    HasJustifyContent := True;
    JustifyContent := Other.JustifyContent;
  end;
  if Other.HasAlignItems then
  begin
    HasAlignItems := True;
    AlignItems := Other.AlignItems;
  end;
  if Other.HasAlignSelf then
  begin
    HasAlignSelf := True;
    AlignSelf := Other.AlignSelf;
  end;
  if Other.HasFlexGrow then
  begin
    HasFlexGrow := True;
    FlexGrow := Other.FlexGrow;
  end;
  if Other.HasFlexShrink then
  begin
    HasFlexShrink := True;
    FlexShrink := Other.FlexShrink;
  end;
  if Other.HasFlexBasis then
  begin
    HasFlexBasis := True;
    FlexBasis := Other.FlexBasis;
  end;
  if Other.HasGap then
  begin
    HasGap := True;
    Gap := Other.Gap;
  end;
  if Other.HasMarginLeft then
  begin
    HasMarginLeft := True;
    MarginLeft := Other.MarginLeft;
  end;
  if Other.HasMarginTop then
  begin
    HasMarginTop := True;
    MarginTop := Other.MarginTop;
  end;
  if Other.HasMarginRight then
  begin
    HasMarginRight := True;
    MarginRight := Other.MarginRight;
  end;
  if Other.HasMarginBottom then
  begin
    HasMarginBottom := True;
    MarginBottom := Other.MarginBottom;
  end;
  if Other.HasColumnGap then
  begin
    HasColumnGap := True;
    ColumnGap := Other.ColumnGap;
  end;
  if Other.HasRowGap then
  begin
    HasRowGap := True;
    RowGap := Other.RowGap;
  end;
  if Other.HasGridTemplateColumns then
  begin
    HasGridTemplateColumns := True;
    GridTemplateColumns := Other.GridTemplateColumns;
  end;
  if Other.HasGridTemplateRows then
  begin
    HasGridTemplateRows := True;
    GridTemplateRows := Other.GridTemplateRows;
  end;
  if Other.HasGridColumn then
  begin
    HasGridColumn := True;
    GridColumn := Other.GridColumn;
  end;
  if Other.HasGridRow then
  begin
    HasGridRow := True;
    GridRow := Other.GridRow;
  end;
  if Other.HasGridColSpan then
  begin
    HasGridColSpan := True;
    GridColSpan := Other.GridColSpan;
  end;
  if Other.HasGridRowSpan then
  begin
    HasGridRowSpan := True;
    GridRowSpan := Other.GridRowSpan;
  end;
end;

function ParseHexNibble(C: Byte): Int32;
begin
  case C of
    Ord('0')..Ord('9'): Result := C - Ord('0');
    Ord('a')..Ord('f'): Result := C - Ord('a') + 10;
    Ord('A')..Ord('F'): Result := C - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

function FtParseColor(const S: string; out Col: TFtRgbaColor): Boolean;
var
  cssCol: TCSSColor;
  clean: string;
  n1, n2, n3, n4, n5, n6, n7, n8: Int32;
  p1, p2: Int32;
  inside: string;
  parts: TList<string>;
  v1, v2, v3, v4: Float64;
begin
  Result := False;
  clean := Trim(S);
  if Length(clean) = 0 then Exit;

  // 1. Try Floria.CSS color parser
  if TCSSColor.TryParse(clean, cssCol) then
  begin
    Col := FtRgba(cssCol.R / 255.0, cssCol.G / 255.0, cssCol.B / 255.0, cssCol.A / 255.0);
    Exit(True);
  end;

  // 2. Fallback parsers for robustness
  clean := LowerCase(clean);
  if clean[0] = Ord('#') then
  begin
    Delete(clean, 0, 1);
    case Length(clean) of
      3: // #rgb
      begin
        n1 := ParseHexNibble(clean[0]);
        n2 := ParseHexNibble(clean[1]);
        n3 := ParseHexNibble(clean[2]);
        if (n1 >= 0) and (n2 >= 0) and (n3 >= 0) then
        begin
          Col := FtRgba(n1 / 15.0, n2 / 15.0, n3 / 15.0, 1.0);
          Exit(True);
        end;
      end;
      4: // #rgba
      begin
        n1 := ParseHexNibble(clean[0]);
        n2 := ParseHexNibble(clean[1]);
        n3 := ParseHexNibble(clean[2]);
        n4 := ParseHexNibble(clean[3]);
        if (n1 >= 0) and (n2 >= 0) and (n3 >= 0) and (n4 >= 0) then
        begin
          Col := FtRgba(n1 / 15.0, n2 / 15.0, n3 / 15.0, n4 / 15.0);
          Exit(True);
        end;
      end;
      6: // #rrggbb
      begin
        n1 := ParseHexNibble(clean[0]); n2 := ParseHexNibble(clean[1]);
        n3 := ParseHexNibble(clean[2]); n4 := ParseHexNibble(clean[3]);
        n5 := ParseHexNibble(clean[4]); n6 := ParseHexNibble(clean[5]);
        if (n1 >= 0) and (n2 >= 0) and (n3 >= 0) and (n4 >= 0) and (n5 >= 0) and (n6 >= 0) then
        begin
          Col := FtRgba((n1 * 16 + n2) / 255.0,
                        (n3 * 16 + n4) / 255.0,
                        (n5 * 16 + n6) / 255.0, 1.0);
          Exit(True);
        end;
      end;
      8: // #rrggbbaa
      begin
        n1 := ParseHexNibble(clean[0]); n2 := ParseHexNibble(clean[1]);
        n3 := ParseHexNibble(clean[2]); n4 := ParseHexNibble(clean[3]);
        n5 := ParseHexNibble(clean[4]); n6 := ParseHexNibble(clean[5]);
        n7 := ParseHexNibble(clean[6]); n8 := ParseHexNibble(clean[7]);
        if (n1 >= 0) and (n2 >= 0) and (n3 >= 0) and (n4 >= 0) and
           (n5 >= 0) and (n6 >= 0) and (n7 >= 0) and (n8 >= 0) then
        begin
          Col := FtRgba((n1 * 16 + n2) / 255.0,
                        (n3 * 16 + n4) / 255.0,
                        (n5 * 16 + n6) / 255.0,
                        (n7 * 16 + n8) / 255.0);
          Exit(True);
        end;
      end;
    end;
  end;

  if (Copy(clean, 0, 4) = 'rgb(') or (Copy(clean, 0, 5) = 'rgba(') then
  begin
    p1 := Pos('(', clean);
    p2 := Pos(')', clean);
    if (p1 >= 0) and (p2 > p1) then
    begin
      inside := Copy(clean, p1 + 1, p2 - p1 - 1);
      parts := SplitChar(inside, Ord(','));
      if parts.Count >= 3 then
      begin
        v1 := FtStrToFloatDef(Trim(parts[0]), 0.0) / 255.0;
        v2 := FtStrToFloatDef(Trim(parts[1]), 0.0) / 255.0;
        v3 := FtStrToFloatDef(Trim(parts[2]), 0.0) / 255.0;
        v4 := 1.0;
        if parts.Count >= 4 then
          v4 := FtStrToFloatDef(Trim(parts[3]), 1.0);
        Col := FtRgba(Max(0.0, Min(1.0, v1)),
                      Max(0.0, Min(1.0, v2)),
                      Max(0.0, Min(1.0, v3)),
                      Max(0.0, Min(1.0, v4)));
        Exit(True);
      end;
    end;
  end;
end;

function FtParseLength(const S: string; out Val: Float64): Boolean;
var
  len: TCSSLength;
  clean: string;
begin
  Result := False;
  clean := Trim(S);
  if Length(clean) = 0 then Exit;

  // 1. Try Floria.CSS length parser
  if TCSSLength.TryParse(clean, len) then
  begin
    Val := len.ToPixels();
    Exit(True);
  end;

  // 2. Direct numeric fallback
  clean := LowerCase(clean);
  if (Length(clean) > 2) and (Copy(clean, Length(clean) - 2, 2) = 'px') then
    clean := Trim(Copy(clean, 0, Length(clean) - 2))
  else if (Length(clean) > 2) and (Copy(clean, Length(clean) - 2, 2) = 'pt') then
    clean := Trim(Copy(clean, 0, Length(clean) - 2));

  Val := FtStrToFloatDef(clean, -99999.0);
  if Val <> -99999.0 then
    Result := True;
end;

function FtParseOpacity(const S: string; out Val: Float64): Boolean;
var
  clean: string;
  num: Float64;
  isPercent: Boolean;
begin
  Result := False;
  Val := 1.0;
  clean := Trim(S);
  if Length(clean) = 0 then Exit;

  isPercent := False;
  if clean[Length(clean) - 1] = Ord('%') then
  begin
    isPercent := True;
    clean := Trim(Copy(clean, 0, Length(clean) - 1));
  end;

  if TryStrToFloat(clean, num) then
  begin
    if isPercent then
      num := num / 100.0;
    if num < 0.0 then num := 0.0;
    if num > 1.0 then num := 1.0;
    Val := num;
    Result := True;
  end;
end;

function FtParseTimeMs(const S: string; out Ms: Int32): Boolean;
var
  clean: string;
  val: Float64;
begin
  Result := False;
  clean := LowerCase(Trim(S));
  if Length(clean) = 0 then Exit;

  if (Length(clean) > 2) and (Copy(clean, Length(clean) - 2, 2) = 'ms') then
  begin
    val := FtStrToFloatDef(Trim(Copy(clean, 0, Length(clean) - 2)), -1.0);
    if val >= 0.0 then
    begin
      Ms := Round(val);
      Exit(True);
    end;
  end
  else if (Length(clean) > 1) and (clean[Length(clean) - 1] = Ord('s')) then
  begin
    val := FtStrToFloatDef(Trim(Copy(clean, 0, Length(clean) - 1)), -1.0);
    if val >= 0.0 then
    begin
      Ms := Round(val * 1000.0);
      Exit(True);
    end;
  end
  else
  begin
    val := FtStrToFloatDef(clean, -1.0);
    if val >= 0.0 then
    begin
      Ms := Round(val);
      Exit(True);
    end;
  end;
end;

function NormalizeCssWhitespace(const S: string): string;
var
  i: Int32;
  inParen: Boolean;
begin
  Result := '';
  inParen := False;
  for i := 0 to Length(S) - 1 do
  begin
    if S[i] = Ord('(') then inParen := True
    else if S[i] = Ord(')') then inParen := False;

    if inParen and (S[i] = Ord(' ')) then
      Continue;
    Result := Result + Chr(S[i]);
  end;
end;

function SplitCssClauses(const S: string): TList<string>;
var
  i, startIdx: Int32;
  inParen: Boolean;
  clause: string;
begin
  Result := TList<string>.Create();
  inParen := False;
  startIdx := 0;
  for i := 0 to Length(S) - 1 do
  begin
    if S[i] = Ord('(') then inParen := True
    else if S[i] = Ord(')') then inParen := False
    else if (S[i] = Ord(',')) and not inParen then
    begin
      clause := Trim(Copy(S, startIdx, i - startIdx));
      if clause <> '' then
        Result.Add(clause);
      startIdx := i + 1;
    end;
  end;
  if startIdx <= Length(S) then
  begin
    clause := Trim(Copy(S, startIdx, Length(S) - startIdx));
    if clause <> '' then
      Result.Add(clause);
  end;
end;

function ParseSingleTransitionClause(const S: string; out Prop: string; out DurationMs: Int32; out Timing: string): Boolean;
var
  parts: TList<string>;
  i, parsedMs: Int32;
  tok, cleanTok: string;
  lastWasNumber: Boolean;
begin
  Result := False;
  Prop := '';
  DurationMs := 0;
  Timing := 'ease';
  lastWasNumber := False;

  parts := SplitChar(NormalizeCssWhitespace(S), Ord(' '));
  for i := 0 to parts.Count - 1 do
  begin
    tok := Trim(parts[i]);
    if tok = '' then Continue;
    cleanTok := LowerCase(tok);

    if cleanTok = 'ms' then
    begin
      lastWasNumber := False;
      Continue;
    end
    else if cleanTok = 's' then
    begin
      if lastWasNumber and (DurationMs > 0) then
        DurationMs := DurationMs * 1000;
      lastWasNumber := False;
      Continue;
    end
    else if FtParseTimeMs(cleanTok, parsedMs) then
    begin
      DurationMs := parsedMs;
      lastWasNumber := True;
      Result := True;
    end
    else if (cleanTok = 'ease') or (cleanTok = 'linear') or (cleanTok = 'ease-in') or
            (cleanTok = 'ease-out') or (cleanTok = 'ease-in-out') or
            (Pos('cubic-bezier', cleanTok) = 0) then
    begin
      Timing := cleanTok;
      lastWasNumber := False;
    end
    else
    begin
      Prop := cleanTok;
      lastWasNumber := False;
    end;
  end;

  if Prop = '' then Prop := 'all';
end;

function FtParseTransition(const S: string; out Prop: string; out DurationMs: Int32; out Timing: string): Boolean;
var
  clauses: TList<string>;
  i, curDur: Int32;
  curProp, curTiming, collectedProps: string;
begin
  Result := False;
  collectedProps := '';
  DurationMs := 0;
  Timing := 'ease';

  clauses := SplitCssClauses(S);
  for i := 0 to clauses.Count - 1 do
  begin
    if ParseSingleTransitionClause(clauses[i], curProp, curDur, curTiming) then
    begin
      Result := True;
      if curDur > DurationMs then DurationMs := curDur;
      if curTiming <> 'ease' then Timing := curTiming;
      if curProp = 'all' then
        collectedProps := 'all'
      else if collectedProps <> 'all' then
      begin
        if (collectedProps <> '') and (Pos(curProp, collectedProps) < 0) then
          collectedProps := collectedProps + ',' + curProp
        else if collectedProps = '' then
          collectedProps := curProp;
      end;
    end;
  end;

  if collectedProps = '' then collectedProps := 'all';
  Prop := collectedProps;
end;

type
  { Adapter implementing ICSSElement for Floria.CSS cascade matching }
  TFtCSSElementAdapter = class(TObject, ICSSElement)
  private
    FTagName: string;
    FId: string;
    FClasses: TList<string>;
    FHovered: Boolean;
    FFocused: Boolean;
    FActive: Boolean;
    FDisabled: Boolean;
    FChecked: Boolean;
    FParent: ICSSElement;
  public
    constructor Create(const AElementType, AId, AClasses, APseudo: string; const AParent: ICSSElement = nil);
    destructor Destroy(); override;

    function GetTagName(): string;
    function GetId(): string;
    function HasClass(const AClass: string): Boolean;
    function HasAttribute(const AName: string): Boolean;
    function GetAttribute(const AName: string): string;
    function GetParent(): ICSSElement;
    function GetPreviousSibling(): ICSSElement;
    function GetChildIndex(): Int32;
    function GetSiblingCount(): Int32;
    function IsHovered(): Boolean;
    function IsFocused(): Boolean;
    function IsActive(): Boolean;
    function IsDisabled(): Boolean;
    function IsChecked(): Boolean;
  end;

function FtHasPseudoFlag(const APseudo, AFlag: string): Boolean;
var
  i, len, tokStart, tokLen, flagLen: Int32;
  tok: string;
begin
  Result := False;
  len := Length(APseudo);
  flagLen := Length(AFlag);
  if (len = 0) or (flagLen = 0) then Exit;

  i := 0;
  while i < len do
  begin
    while (i < len) and ((APseudo[i] = Ord(':')) or (APseudo[i] <= 32)) do
      Inc(i);
    tokStart := i;
    while (i < len) and (APseudo[i] <> Ord(':')) and (APseudo[i] > 32) do
      Inc(i);
    tokLen := i - tokStart;
    if tokLen = flagLen then
    begin
      tok := Copy(APseudo, tokStart, tokLen);
      if SameText(tok, AFlag) then
        Exit(True);
    end;
  end;
end;

constructor TFtCSSElementAdapter.Create(const AElementType, AId, AClasses, APseudo: string; const AParent: ICSSElement);
var
  cleanPseudo: string;
  sl: TList<string>;
  i, pIdx, pLen, tokStart: Int32;
begin
  inherited Create();
  FTagName := AElementType;
  if SameText(FTagName, ':root') or SameText(FTagName, 'root') then
    FTagName := 'window';
  FId := AId;
  FClasses := TList<string>.Create();
  FParent := AParent;

  if AClasses <> '' then
  begin
    sl := SplitChar(AClasses, Ord(' '));
    for i := 0 to sl.Count - 1 do
      if Trim(sl[i]) <> '' then
        FClasses.Add(Trim(sl[i]));
  end;

  FHovered  := False;
  FFocused  := False;
  FActive   := False;
  FDisabled := False;
  FChecked  := False;

  pIdx := 0;
  pLen := Length(APseudo);
  while pIdx < pLen do
  begin
    while (pIdx < pLen) and ((APseudo[pIdx] = Ord(':')) or (APseudo[pIdx] <= 32)) do
      Inc(pIdx);
    tokStart := pIdx;
    while (pIdx < pLen) and (APseudo[pIdx] <> Ord(':')) and (APseudo[pIdx] > 32) do
      Inc(pIdx);
    if pIdx > tokStart then
    begin
      cleanPseudo := LowerCase(Copy(APseudo, tokStart, pIdx - tokStart));
      if cleanPseudo = 'hover' then FHovered := True
      else if cleanPseudo = 'focus' then FFocused := True
      else if cleanPseudo = 'active' then FActive := True
      else if cleanPseudo = 'disabled' then FDisabled := True
      else if cleanPseudo = 'checked' then FChecked := True;
    end;
  end;

  // If element is not root, provide a virtual window parent
  // so descendant rules like "window button" or ".dark button" match as well as compound selectors
  if (FParent = nil) and (not SameText(FTagName, 'window')) then
  begin
    if HasClass('dark') or GCssDarkMode then
      FParent := TFtCSSElementAdapter.Create('window', '', 'dark', '', nil)
    else
      FParent := TFtCSSElementAdapter.Create('window', '', '', '', nil);
  end;
end;

destructor TFtCSSElementAdapter.Destroy();
begin
  FClasses := nil;
  inherited Destroy();
end;

function TFtCSSElementAdapter.GetTagName(): string;
begin
  Result := FTagName;
end;

function TFtCSSElementAdapter.GetId(): string;
begin
  Result := FId;
end;

function TFtCSSElementAdapter.HasClass(const AClass: string): Boolean;
var
  i: Int32;
begin
  for i := 0 to FClasses.Count - 1 do
    if SameText(FClasses[i], AClass) then
      Exit(True);
  Result := False;
end;

function TFtCSSElementAdapter.HasAttribute(const AName: string): Boolean;
begin
  Result := False;
end;

function TFtCSSElementAdapter.GetAttribute(const AName: string): string;
begin
  Result := '';
end;

function TFtCSSElementAdapter.GetParent(): ICSSElement;
begin
  Result := FParent;
end;

function TFtCSSElementAdapter.GetPreviousSibling(): ICSSElement;
begin
  Result := nil;
end;

function TFtCSSElementAdapter.GetChildIndex(): Int32;
begin
  Result := 1;
end;

function TFtCSSElementAdapter.GetSiblingCount(): Int32;
begin
  Result := 1;
end;

function TFtCSSElementAdapter.IsHovered(): Boolean;
begin
  Result := FHovered;
end;

function TFtCSSElementAdapter.IsFocused(): Boolean;
begin
  Result := FFocused;
end;

function TFtCSSElementAdapter.IsActive(): Boolean;
begin
  Result := FActive;
end;

function TFtCSSElementAdapter.IsDisabled(): Boolean;
begin
  Result := FDisabled;
end;

function TFtCSSElementAdapter.IsChecked(): Boolean;
begin
  Result := FChecked;
end;

{ TFtStyleSheet }

function HashStyleKey(const AElementType, AId, AClasses, APseudo, AInlineCss: string; ADark: Boolean): UInt32;
var
  h: UInt32;

  procedure MixStr(const S: string);
  var
    i: Int32;
  begin
    for i := 0 to Length(S) - 1 do
    begin
      h := h xor UInt32(S[i]);
      h := h * UInt32(16777619);
    end;
    h := h xor $FF;
    h := h * UInt32(16777619);
  end;

begin
  h := UInt32(2166136261);
  if ADark then h := (h xor 1) * UInt32(16777619) else h := (h xor 0) * UInt32(16777619);
  MixStr(AElementType);
  MixStr(AId);
  MixStr(AClasses);
  MixStr(APseudo);
  MixStr(AInlineCss);
  Result := h;
end;

constructor TFtStyleSheet.Create();
begin
  inherited Create();
  FResolver := TCSSStyleResolver.Create();
  FRootNormalBlock := nil;
  FRootDarkBlock := nil;
  FRootHoverBlock := nil;
  FRootDisabledBlock := nil;
  FRootDarkHoverBlock := nil;
  FRootDarkDisabledBlock := nil;
  SetLength(FCache, 0);
  FCacheCount := 0;
  FStyleEpoch := 1;
end;

procedure TFtStyleSheet.ClearRootBlocks();
begin
  FRootNormalBlock := nil;
  FRootDarkBlock := nil;
  FRootHoverBlock := nil;
  FRootDisabledBlock := nil;
  FRootDarkHoverBlock := nil;
  FRootDarkDisabledBlock := nil;
end;

procedure TFtStyleSheet.InvalidateStyleCache();
begin
  Inc(FStyleEpoch);
  FCacheCount := 0;
  if FStyleEpoch = 0 then
  begin
    SetLength(FCache, 0);
    FStyleEpoch := 1;
  end;
end;

procedure TFtStyleSheet.GrowStyleCache();
var
  oldCap, newCap, i, idx, mask: Int32;
  newArr: array of TFtStyleCacheEntry;
begin
  oldCap := Length(FCache);
  if oldCap >= 8192 then
  begin
    InvalidateStyleCache();
    Exit;
  end;

  if oldCap = 0 then
    newCap := 256
  else
    newCap := oldCap * 2;

  SetLength(newArr, newCap);
  for i := 0 to newCap - 1 do
    newArr[i].Epoch := 0;

  mask := newCap - 1;
  for i := 0 to oldCap - 1 do
  begin
    if FCache[i].Epoch = FStyleEpoch then
    begin
      idx := Int32(FCache[i].Hash) and mask;
      while newArr[idx].Epoch = FStyleEpoch do
        idx := (idx + 1) and mask;
      newArr[idx] := FCache[i];
    end;
  end;

  FCache := newArr;
end;

function TFtStyleSheet.LookupCachedStyle(AHash: UInt32; ADark: Boolean;
  const AElementType, AId, AClasses, APseudo, AInlineCss: string;
  out AStyle: TFtWidgetStyle): Boolean;
var
  cap, mask, idx: Int32;
begin
  Result := False;
  cap := Length(FCache);
  if cap = 0 then Exit;

  mask := cap - 1;
  idx := Int32(AHash) and mask;
  while FCache[idx].Epoch = FStyleEpoch do
  begin
    if (FCache[idx].Hash = AHash) and
       (FCache[idx].DarkMode = ADark) and
       (FCache[idx].ElementType = AElementType) and
       (FCache[idx].Id = AId) and
       (FCache[idx].Classes = AClasses) and
       (FCache[idx].Pseudo = APseudo) and
       (FCache[idx].InlineCss = AInlineCss) then
    begin
      AStyle := FCache[idx].Style;
      Result := True;
      Exit;
    end;
    idx := (idx + 1) and mask;
  end;
end;

procedure TFtStyleSheet.StoreCachedStyle(AHash: UInt32; ADark: Boolean;
  const AElementType, AId, AClasses, APseudo, AInlineCss: string;
  const AStyle: TFtWidgetStyle);
var
  cap, mask, idx: Int32;
begin
  cap := Length(FCache);
  if (cap = 0) or ((FCacheCount + 1) * 2 >= cap) then
  begin
    GrowStyleCache();
    cap := Length(FCache);
  end;

  mask := cap - 1;
  idx := Int32(AHash) and mask;
  while FCache[idx].Epoch = FStyleEpoch do
  begin
    if (FCache[idx].Hash = AHash) and
       (FCache[idx].DarkMode = ADark) and
       (FCache[idx].ElementType = AElementType) and
       (FCache[idx].Id = AId) and
       (FCache[idx].Classes = AClasses) and
       (FCache[idx].Pseudo = APseudo) and
       (FCache[idx].InlineCss = AInlineCss) then
    begin
      FCache[idx].Style := AStyle;
      Exit;
    end;
    idx := (idx + 1) and mask;
  end;

  FCache[idx].Hash := AHash;
  FCache[idx].Epoch := FStyleEpoch;
  FCache[idx].DarkMode := ADark;
  FCache[idx].ElementType := AElementType;
  FCache[idx].Id := AId;
  FCache[idx].Classes := AClasses;
  FCache[idx].Pseudo := APseudo;
  FCache[idx].InlineCss := AInlineCss;
  FCache[idx].Style := AStyle;
  Inc(FCacheCount);
end;

destructor TFtStyleSheet.Destroy();
begin
  Clear();
  SetLength(FCache, 0);
  FResolver := nil;
  inherited Destroy();
end;

procedure TFtStyleSheet.Clear();
begin
  ClearRootBlocks();
  InvalidateStyleCache();
  if Assigned(FResolver) then
    FResolver.Clear();
end;

function TFtStyleSheet.LoadFromFile(const APath: string): Boolean;
begin
  Result := False;
  if not FileExists(APath) then Exit;

  try
    Result := LoadFromString(FtReadTextFile(APath));
  except
    Result := False;
  end;
end;

function TFtStyleSheet.LoadFromString(const ACss: string): Boolean;
begin
  Result := False;
  Clear();
  try
    FResolver.AddCSS(ACss);
    Result := True;
    if Assigned(FOnChange) then
      FOnChange();
  except
    Clear();
    Result := False;
  end;
end;

function TFtStyleSheet.GetRootBlock(const AClasses, APseudo: string): TCSSStyleBlock;
var
  isDark, isHover, isDisabled: Boolean;
  adapter: ICSSElement;
begin
  isDark := (Pos('dark', LowerCase(AClasses)) >= 0);
  isHover := FtHasPseudoFlag(APseudo, 'hover');
  isDisabled := FtHasPseudoFlag(APseudo, 'disabled');

  if isDark then
  begin
    if isHover then
    begin
      if FRootDarkHoverBlock = nil then
      begin
        adapter := TFtCSSElementAdapter.Create('window', '', 'dark', 'hover', nil);
        FRootDarkHoverBlock := FResolver.ResolveStyle(adapter);
      end;
      Result := FRootDarkHoverBlock;
    end
    else if isDisabled then
    begin
      if FRootDarkDisabledBlock = nil then
      begin
        adapter := TFtCSSElementAdapter.Create('window', '', 'dark', 'disabled', nil);
        FRootDarkDisabledBlock := FResolver.ResolveStyle(adapter);
      end;
      Result := FRootDarkDisabledBlock;
    end
    else
    begin
      if FRootDarkBlock = nil then
      begin
        adapter := TFtCSSElementAdapter.Create('window', '', 'dark', '', nil);
        FRootDarkBlock := FResolver.ResolveStyle(adapter);
      end;
      Result := FRootDarkBlock;
    end;
  end
  else
  begin
    if isHover then
    begin
      if FRootHoverBlock = nil then
      begin
        adapter := TFtCSSElementAdapter.Create('window', '', '', 'hover', nil);
        FRootHoverBlock := FResolver.ResolveStyle(adapter);
      end;
      Result := FRootHoverBlock;
    end
    else if isDisabled then
    begin
      if FRootDisabledBlock = nil then
      begin
        adapter := TFtCSSElementAdapter.Create('window', '', '', 'disabled', nil);
        FRootDisabledBlock := FResolver.ResolveStyle(adapter);
      end;
      Result := FRootDisabledBlock;
    end
    else
    begin
      if FRootNormalBlock = nil then
      begin
        adapter := TFtCSSElementAdapter.Create('window', '', '', '', nil);
        FRootNormalBlock := FResolver.ResolveStyle(adapter);
      end;
      Result := FRootNormalBlock;
    end;
  end;
end;

function TFtStyleSheet.GetCustomVarValue(const AVarName: string; ALocalBlock: TCSSStyleBlock; const AClasses, APseudo: string): string;
var
  dashName, noDashName: string;
  blk: TCSSStyleBlock;
  isDark: Boolean;

  function LookupInBlock(ABlk: TCSSStyleBlock): string;
  var
    d: TCSSStyleDeclaration;
  begin
    Result := '';
    if ABlk = nil then Exit;
    d := ABlk.GetCustom(dashName);
    if d = nil then d := ABlk.GetCustom(noDashName);
    if d <> nil then
      Result := Trim(d.Value.ToString());
  end;

begin
  Result := '';
  if AVarName = '' then Exit;

  if (Length(AVarName) >= 2) and (AVarName[0] = Ord('-')) and (AVarName[1] = Ord('-')) then
  begin
    dashName := AVarName;
    noDashName := Copy(AVarName, 2, Length(AVarName) - 2);
  end
  else
  begin
    dashName := '--' + AVarName;
    noDashName := AVarName;
  end;

  // 1. Check local declaration block first (highest specificity)
  if ALocalBlock <> nil then
  begin
    Result := LookupInBlock(ALocalBlock);
    if Result <> '' then Exit;
  end;

  isDark := (Pos('dark', LowerCase(AClasses)) >= 0) or GCssDarkMode;

  // 2. If dark mode, check state root or dark base root
  if isDark then
  begin
    if (APseudo <> '') and not SameText(APseudo, 'normal') then
    begin
      blk := GetRootBlock('dark', APseudo);
      Result := LookupInBlock(blk);
      if Result <> '' then Exit;
    end;

    blk := GetRootBlock('dark', '');
    Result := LookupInBlock(blk);
    if Result <> '' then Exit;
  end;

  // 3. Check light state root (if pseudo state specified)
  if (APseudo <> '') and not SameText(APseudo, 'normal') then
  begin
    blk := GetRootBlock('', APseudo);
    Result := LookupInBlock(blk);
    if Result <> '' then Exit;
  end;

  // 4. Check base normal root
  blk := GetRootBlock('', '');
  Result := LookupInBlock(blk);
end;

function TFtStyleSheet.ResolveVarsInString(const S: string; ALocalBlock: TCSSStyleBlock; const AClasses, APseudo: string; ADepth: Int32): string;
var
  i, pVar, openParen, closeParen, depth, commaPos: Int32;
  res, prefix, varName, fallbackVal, resolvedVal: string;
  foundComma: Boolean;
begin
  if ADepth > 10 then Exit(S);
  res := S;
  while True do
  begin
    pVar := Pos('var(', LowerCase(res));
    if pVar < 0 then Break;

    openParen := pVar + 3; // points to '('
    depth := 1;
    commaPos := 0;
    foundComma := False;
    closeParen := 0;

    for i := openParen + 1 to Length(res) - 1 do
    begin
      if res[i] = Ord('(') then
        Inc(depth)
      else if res[i] = Ord(')') then
      begin
        Dec(depth);
        if depth = 0 then
        begin
          closeParen := i;
          Break;
        end;
      end
      else if (res[i] = Ord(',')) and (depth = 1) and not foundComma then
      begin
        commaPos := i;
        foundComma := True;
      end;
    end;

    if closeParen = 0 then Break;

    prefix := Copy(res, 0, pVar);

    if foundComma then
    begin
      varName := Trim(Copy(res, openParen + 1, commaPos - openParen - 1));
      fallbackVal := Trim(Copy(res, commaPos + 1, closeParen - commaPos - 1));
    end
    else
    begin
      varName := Trim(Copy(res, openParen + 1, closeParen - openParen - 1));
      fallbackVal := '';
    end;

    resolvedVal := GetCustomVarValue(varName, ALocalBlock, AClasses, APseudo);
    if resolvedVal <> '' then
    begin
      if Pos('var(', LowerCase(resolvedVal)) >= 0 then
        resolvedVal := ResolveVarsInString(resolvedVal, ALocalBlock, AClasses, APseudo, ADepth + 1);
    end
    else if fallbackVal <> '' then
    begin
      if Pos('var(', LowerCase(fallbackVal)) >= 0 then
        resolvedVal := ResolveVarsInString(fallbackVal, ALocalBlock, AClasses, APseudo, ADepth + 1)
      else
        resolvedVal := fallbackVal;
    end
    else
      resolvedVal := '';

    res := prefix + resolvedVal + Copy(res, closeParen + 1, Length(res) - closeParen - 1);
  end;

  Result := res;
end;

function TFtStyleSheet.GetVariable(const AVarName: string; const AClasses: string; const APseudo: string): string;
begin
  Result := GetCustomVarValue(AVarName, nil, AClasses, APseudo);
end;

function TFtStyleSheet.ResolveString(const S: string; const AClasses: string; const APseudo: string): string;
begin
  Result := ResolveVarsInString(S, nil, AClasses, APseudo, 0);
end;

procedure ParseBorderShorthand(const S: string; var AStyle: TFtWidgetStyle);
var
  parts: TList<string>;
  i: Int32;
  tok: string;
  lenVal: Float64;
  col: TFtRgbaColor;
begin
  parts := SplitChar(S, Ord(' '));
  for i := 0 to parts.Count - 1 do
  begin
    tok := Trim(parts[i]);
    if tok = '' then Continue;
    if SameText(tok, 'none') or SameText(tok, 'hidden') then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := 0.0;
      AStyle.HasBorderColor := False;
    end
    else if FtParseLength(tok, lenVal) then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := lenVal;
    end
    else if FtParseColor(tok, col) then
    begin
      AStyle.HasBorderColor := True;
      AStyle.BorderColor := col;
    end;
  end;
end;

procedure ParseMarginShorthand(const S: string; var AStyle: TFtWidgetStyle);
var
  parts: TList<string>;
  vals: array of Float64;
  i: Int32;
  lenVal: Float64;
  tok: string;
begin
  parts := SplitChar(S, Ord(' '));
  SetLength(vals, 0);
  for i := 0 to parts.Count - 1 do
  begin
    tok := Trim(parts[i]);
    if tok = '' then Continue;
    if FtParseLength(tok, lenVal) then
    begin
      SetLength(vals, Length(vals) + 1);
      vals[High(vals)] := lenVal;
    end;
  end;

  case Length(vals) of
    1:
    begin
      AStyle.HasMarginTop := True; AStyle.MarginTop := vals[0];
      AStyle.HasMarginRight := True; AStyle.MarginRight := vals[0];
      AStyle.HasMarginBottom := True; AStyle.MarginBottom := vals[0];
      AStyle.HasMarginLeft := True; AStyle.MarginLeft := vals[0];
    end;
    2:
    begin
      AStyle.HasMarginTop := True; AStyle.MarginTop := vals[0];
      AStyle.HasMarginBottom := True; AStyle.MarginBottom := vals[0];
      AStyle.HasMarginRight := True; AStyle.MarginRight := vals[1];
      AStyle.HasMarginLeft := True; AStyle.MarginLeft := vals[1];
    end;
    3:
    begin
      AStyle.HasMarginTop := True; AStyle.MarginTop := vals[0];
      AStyle.HasMarginRight := True; AStyle.MarginRight := vals[1];
      AStyle.HasMarginLeft := True; AStyle.MarginLeft := vals[1];
      AStyle.HasMarginBottom := True; AStyle.MarginBottom := vals[2];
    end;
    4:
    begin
      AStyle.HasMarginTop := True; AStyle.MarginTop := vals[0];
      AStyle.HasMarginRight := True; AStyle.MarginRight := vals[1];
      AStyle.HasMarginBottom := True; AStyle.MarginBottom := vals[2];
      AStyle.HasMarginLeft := True; AStyle.MarginLeft := vals[3];
    end;
  end;
end;

procedure ParseFlexShorthand(const S: string; var AStyle: TFtWidgetStyle);
var
  parts: TList<string>;
  tokens: array of string;
  i: Int32;
  tok: string;
  numVal, lenVal: Float64;
begin
  if SameText(Trim(S), 'none') then
  begin
    AStyle.HasFlexGrow := True; AStyle.FlexGrow := 0.0;
    AStyle.HasFlexShrink := True; AStyle.FlexShrink := 0.0;
    AStyle.HasFlexBasis := True; AStyle.FlexBasis := -1.0;
    Exit;
  end;
  if SameText(Trim(S), 'auto') then
  begin
    AStyle.HasFlexGrow := True; AStyle.FlexGrow := 1.0;
    AStyle.HasFlexShrink := True; AStyle.FlexShrink := 1.0;
    AStyle.HasFlexBasis := True; AStyle.FlexBasis := -1.0;
    Exit;
  end;

  parts := SplitChar(S, Ord(' '));
  SetLength(tokens, 0);
  for i := 0 to parts.Count - 1 do
  begin
    tok := Trim(parts[i]);
    if tok <> '' then
    begin
      SetLength(tokens, Length(tokens) + 1);
      tokens[High(tokens)] := tok;
    end;
  end;

  case Length(tokens) of
    1:
    begin
      if TryStrToFloat(tokens[0], numVal) then
      begin
        AStyle.HasFlexGrow := True; AStyle.FlexGrow := numVal;
        AStyle.HasFlexShrink := True; AStyle.FlexShrink := 1.0;
        AStyle.HasFlexBasis := True; AStyle.FlexBasis := 0.0;
      end
      else if FtParseLength(tokens[0], lenVal) then
      begin
        AStyle.HasFlexGrow := True; AStyle.FlexGrow := 1.0;
        AStyle.HasFlexShrink := True; AStyle.FlexShrink := 1.0;
        AStyle.HasFlexBasis := True; AStyle.FlexBasis := lenVal;
      end;
    end;
    2:
    begin
      if TryStrToFloat(tokens[0], numVal) then
      begin
        AStyle.HasFlexGrow := True; AStyle.FlexGrow := numVal;
      end;
      if TryStrToFloat(tokens[1], numVal) then
      begin
        AStyle.HasFlexShrink := True; AStyle.FlexShrink := numVal;
      end
      else if FtParseLength(tokens[1], lenVal) then
      begin
        AStyle.HasFlexBasis := True; AStyle.FlexBasis := lenVal;
      end;
    end;
    3:
    begin
      if TryStrToFloat(tokens[0], numVal) then
      begin
        AStyle.HasFlexGrow := True; AStyle.FlexGrow := numVal;
      end;
      if TryStrToFloat(tokens[1], numVal) then
      begin
        AStyle.HasFlexShrink := True; AStyle.FlexShrink := numVal;
      end;
      if SameText(tokens[2], 'auto') then
      begin
        AStyle.HasFlexBasis := True; AStyle.FlexBasis := -1.0;
      end
      else if FtParseLength(tokens[2], lenVal) then
      begin
        AStyle.HasFlexBasis := True; AStyle.FlexBasis := lenVal;
      end;
    end;
  end;
end;

procedure TFtStyleSheet.ApplyStyleBlock(ABlock: TCSSStyleBlock; var AStyle: TFtWidgetStyle; const AClasses: string; const APseudo: string);
var
  decl: TCSSStyleDeclaration;
  col: TFtRgbaColor;
  s, subStr, resolvedStr: string;
  pIdx: Int32;
  lenVal, opacVal: Float64;
begin
  if ABlock = nil then Exit;

  // Background Color
  decl := ABlock.GetDeclaration(cpiBackgroundColor);
  if (decl <> nil) and (decl.Value.Kind = cvkColor) then
  begin
    AStyle.HasBgColor := True;
    AStyle.BgColor := FtRgba(decl.Value.Color.R / 255.0,
                             decl.Value.Color.G / 255.0,
                             decl.Value.Color.B / 255.0,
                             decl.Value.Color.A / 255.0);
  end
  else if (decl <> nil) and FtParseColor(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), col) then
  begin
    AStyle.HasBgColor := True;
    AStyle.BgColor := col;
  end
  else
  begin
    decl := ABlock.GetCustom('background');
    if (decl <> nil) and FtParseColor(ResolveVarsInString(decl.Value.Str, ABlock, AClasses, APseudo), col) then
    begin
      AStyle.HasBgColor := True;
      AStyle.BgColor := col;
    end;
  end;

  // Text Color
  decl := ABlock.GetDeclaration(cpiColor);
  if (decl <> nil) and (decl.Value.Kind = cvkColor) then
  begin
    AStyle.HasTextColor := True;
    AStyle.TextColor := FtRgba(decl.Value.Color.R / 255.0,
                              decl.Value.Color.G / 255.0,
                              decl.Value.Color.B / 255.0,
                              decl.Value.Color.A / 255.0);
  end
  else if (decl <> nil) and FtParseColor(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), col) then
  begin
    AStyle.HasTextColor := True;
    AStyle.TextColor := col;
  end;

  // Border Color
  decl := ABlock.GetDeclaration(cpiBorderColor);
  if decl = nil then decl := ABlock.GetDeclaration(cpiBorderTopColor);
  if (decl <> nil) and (decl.Value.Kind = cvkColor) then
  begin
    AStyle.HasBorderColor := True;
    AStyle.BorderColor := FtRgba(decl.Value.Color.R / 255.0,
                                decl.Value.Color.G / 255.0,
                                decl.Value.Color.B / 255.0,
                                decl.Value.Color.A / 255.0);
  end
  else if (decl <> nil) and FtParseColor(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), col) then
  begin
    AStyle.HasBorderColor := True;
    AStyle.BorderColor := col;
  end;

  // Border Width
  decl := ABlock.GetDeclaration(cpiBorderWidth);
  if decl = nil then decl := ABlock.GetDeclaration(cpiBorderTopWidth);
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := decl.Value.Length.ToPixels();
    end
    else if decl.Value.Kind = cvkBox then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := decl.Value.Box.Top.ToPixels();
    end
    else if decl.Value.Kind = cvkNumber then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := decl.Value.Number;
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := lenVal;
    end;
  end;

  // Border Shorthand: border: 1px solid var(--border-color)
  decl := ABlock.GetDeclaration(cpiBorder);
  if decl = nil then decl := ABlock.GetCustom('border');
  if decl <> nil then
  begin
    resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    ParseBorderShorthand(resolvedStr, AStyle);
  end;

  // Border Style: border-style: none
  decl := ABlock.GetDeclaration(cpiBorderStyle);
  if decl = nil then decl := ABlock.GetDeclaration(cpiBorderTopStyle);
  if decl = nil then decl := ABlock.GetCustom('border-style');
  if decl <> nil then
  begin
    subStr := LowerCase(Trim(decl.Value.ToString()));
    if (subStr = 'none') or (subStr = 'hidden') then
    begin
      AStyle.HasBorderWidth := True;
      AStyle.BorderWidth := 0.0;
      AStyle.HasBorderColor := False;
    end;
  end;

  // Border Radius
  decl := ABlock.GetDeclaration(cpiBorderRadius);
  if decl = nil then decl := ABlock.GetDeclaration(cpiBorderTopLeftRadius);
  if decl = nil then decl := ABlock.GetCustom('border-radius');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasBorderRadius := True;
      AStyle.BorderRadius := decl.Value.Length.ToPixels();
    end
    else if decl.Value.Kind = cvkBox then
    begin
      AStyle.HasBorderRadius := True;
      AStyle.BorderRadius := decl.Value.Box.Top.ToPixels();
    end
    else if decl.Value.Kind = cvkNumber then
    begin
      AStyle.HasBorderRadius := True;
      AStyle.BorderRadius := decl.Value.Number;
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasBorderRadius := True;
      AStyle.BorderRadius := lenVal;
    end;
  end;

  // Shadow
  decl := ABlock.GetCustom('box-shadow');
  if decl = nil then decl := ABlock.GetCustom('shadow');
  if decl <> nil then
  begin
    s := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    if (s = 'none') or (s = '0') or (s = 'false') then
    begin
      AStyle.HasShadow := True;
      AStyle.EnableShadow := False;
    end
    else if s <> '' then
    begin
      AStyle.HasShadow := True;
      AStyle.EnableShadow := True;
    end;
  end;

  // Font Size
  decl := ABlock.GetDeclaration(cpiFontSize);
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasFontSize := True;
      AStyle.FontSize := decl.Value.Length.ToPixels();
    end
    else if decl.Value.Kind = cvkNumber then
    begin
      AStyle.HasFontSize := True;
      AStyle.FontSize := decl.Value.Number;
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasFontSize := True;
      AStyle.FontSize := lenVal;
    end;
  end;

  // Font Weight
  decl := ABlock.GetDeclaration(cpiFontWeight);
  if decl <> nil then
  begin
    AStyle.HasFontWeight := True;
    if decl.Value.Kind = cvkKeyword then
      AStyle.FontBold := (decl.Value.Keyword = 'bold') or (decl.Value.Keyword = 'bolder')
    else if decl.Value.Kind = cvkNumber then
      AStyle.FontBold := decl.Value.Number >= 700.0
    else
    begin
      s := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
      AStyle.FontBold := (s = 'bold') or (s = '700') or (s = '800') or (s = '900');
    end;
  end;

  // Opacity
  decl := ABlock.GetDeclaration(cpiOpacity);
  if decl = nil then decl := ABlock.GetCustom('opacity');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkNumber then
    begin
      AStyle.HasOpacity := True;
      AStyle.Opacity := Max(0.0, Min(1.0, decl.Value.Number));
    end
    else if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasOpacity := True;
      if decl.Value.Length.Unit_ = cuPercent then
        AStyle.Opacity := Max(0.0, Min(1.0, decl.Value.Length.Value / 100.0))
      else
        AStyle.Opacity := Max(0.0, Min(1.0, decl.Value.Length.Value));
    end
    else if FtParseOpacity(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), opacVal) then
    begin
      AStyle.HasOpacity := True;
      AStyle.Opacity := opacVal;
    end;
  end;

  // Backdrop Filter (Blur)
  decl := ABlock.GetCustom('backdrop-filter');
  if decl = nil then decl := ABlock.GetCustom('-webkit-backdrop-filter');
  if decl <> nil then
  begin
    s := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    pIdx := Pos('blur(', LowerCase(s));
    if pIdx >= 0 then
    begin
      subStr := Copy(s, pIdx + 5, Length(s) - pIdx - 5);
      pIdx := Pos(')', subStr);
      if pIdx >= 0 then
        subStr := Trim(Copy(subStr, 0, pIdx));
      if FtParseLength(subStr, lenVal) then
      begin
        AStyle.HasBackdropBlur := True;
        AStyle.BackdropBlur := lenVal;
      end;
    end;
  end;

  // Transitions
  decl := ABlock.GetCustom('transition');
  if decl <> nil then
  begin
    resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    if FtParseTransition(resolvedStr, AStyle.TransitionProp, AStyle.TransitionDurationMs, AStyle.TransitionTiming) then
      AStyle.HasTransition := True;
  end;

  decl := ABlock.GetCustom('transition-duration');
  if decl <> nil then
  begin
    resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    if FtParseTimeMs(resolvedStr, AStyle.TransitionDurationMs) then
      AStyle.HasTransition := True;
  end;

  decl := ABlock.GetCustom('transition-property');
  if decl <> nil then
  begin
    AStyle.HasTransition := True;
    AStyle.TransitionProp := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
  end;

  decl := ABlock.GetCustom('transition-timing-function');
  if decl <> nil then
  begin
    AStyle.HasTransition := True;
    AStyle.TransitionTiming := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
  end;

  // Text alignment: text-align
  decl := ABlock.GetDeclaration(cpiTextAlign);
  if decl = nil then decl := ABlock.GetCustom('text-align');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    AStyle.HasTextAlign := True;
    AStyle.TextAlign := resolvedStr;
  end;

  // Flexbox: display
  decl := ABlock.GetDeclaration(cpiDisplay);
  if decl = nil then decl := ABlock.GetCustom('display');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    if (resolvedStr = 'flex') or (resolvedStr = 'block') or (resolvedStr = 'none') then
    begin
      AStyle.HasDisplay := True;
      AStyle.Display := resolvedStr;
    end;
  end;

  // Flexbox: flex-direction
  decl := ABlock.GetDeclaration(cpiFlexDirection);
  if decl = nil then decl := ABlock.GetCustom('flex-direction');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    AStyle.HasFlexDirection := True;
    AStyle.FlexDirection := resolvedStr;
  end;

  // Flexbox: flex-wrap
  decl := ABlock.GetDeclaration(cpiFlexWrap);
  if decl = nil then decl := ABlock.GetCustom('flex-wrap');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    AStyle.HasFlexWrap := True;
    AStyle.FlexWrap := resolvedStr;
  end;

  // Flexbox: justify-content
  decl := ABlock.GetDeclaration(cpiJustifyContent);
  if decl = nil then decl := ABlock.GetCustom('justify-content');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    AStyle.HasJustifyContent := True;
    AStyle.JustifyContent := resolvedStr;
  end;

  // Flexbox: align-items
  decl := ABlock.GetDeclaration(cpiAlignItems);
  if decl = nil then decl := ABlock.GetCustom('align-items');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    AStyle.HasAlignItems := True;
    AStyle.AlignItems := resolvedStr;
  end;

  // Flexbox: align-self
  decl := ABlock.GetCustom('align-self');
  if decl <> nil then
  begin
    resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
    AStyle.HasAlignSelf := True;
    AStyle.AlignSelf := resolvedStr;
  end;

  // Flexbox: gap
  decl := ABlock.GetCustom('gap');
  if decl <> nil then
  begin
    resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    if FtParseLength(resolvedStr, lenVal) then
    begin
      AStyle.HasGap := True;
      AStyle.Gap := lenVal;
    end;
  end;

  // Flexbox: flex-grow
  decl := ABlock.GetDeclaration(cpiFlexGrow);
  if decl = nil then decl := ABlock.GetCustom('flex-grow');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkNumber then
    begin
      AStyle.HasFlexGrow := True;
      AStyle.FlexGrow := decl.Value.Number;
    end
    else
    begin
      resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
      if TryStrToFloat(resolvedStr, lenVal) then
      begin
        AStyle.HasFlexGrow := True;
        AStyle.FlexGrow := lenVal;
      end;
    end;
  end;

  // Flexbox: flex-shrink
  decl := ABlock.GetDeclaration(cpiFlexShrink);
  if decl = nil then decl := ABlock.GetCustom('flex-shrink');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkNumber then
    begin
      AStyle.HasFlexShrink := True;
      AStyle.FlexShrink := decl.Value.Number;
    end
    else
    begin
      resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
      if TryStrToFloat(resolvedStr, lenVal) then
      begin
        AStyle.HasFlexShrink := True;
        AStyle.FlexShrink := lenVal;
      end;
    end;
  end;

  // Flexbox: flex-basis
  decl := ABlock.GetDeclaration(cpiFlexBasis);
  if decl = nil then decl := ABlock.GetCustom('flex-basis');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasFlexBasis := True;
      AStyle.FlexBasis := decl.Value.Length.ToPixels();
    end
    else
    begin
      resolvedStr := LowerCase(Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo)));
      if resolvedStr = 'auto' then
      begin
        AStyle.HasFlexBasis := True;
        AStyle.FlexBasis := -1.0;
      end
      else if FtParseLength(resolvedStr, lenVal) then
      begin
        AStyle.HasFlexBasis := True;
        AStyle.FlexBasis := lenVal;
      end;
    end;
  end;

  // Flexbox: flex shorthand
  decl := ABlock.GetCustom('flex');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    ParseFlexShorthand(resolvedStr, AStyle);
  end;

  // Margins
  decl := ABlock.GetDeclaration(cpiMargin);
  if decl = nil then decl := ABlock.GetCustom('margin');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    ParseMarginShorthand(resolvedStr, AStyle);
  end;

  decl := ABlock.GetDeclaration(cpiMarginLeft);
  if decl = nil then decl := ABlock.GetCustom('margin-left');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasMarginLeft := True;
      AStyle.MarginLeft := decl.Value.Length.ToPixels();
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasMarginLeft := True;
      AStyle.MarginLeft := lenVal;
    end;
  end;

  decl := ABlock.GetDeclaration(cpiMarginRight);
  if decl = nil then decl := ABlock.GetCustom('margin-right');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasMarginRight := True;
      AStyle.MarginRight := decl.Value.Length.ToPixels();
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasMarginRight := True;
      AStyle.MarginRight := lenVal;
    end;
  end;

  decl := ABlock.GetDeclaration(cpiMarginTop);
  if decl = nil then decl := ABlock.GetCustom('margin-top');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasMarginTop := True;
      AStyle.MarginTop := decl.Value.Length.ToPixels();
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasMarginTop := True;
      AStyle.MarginTop := lenVal;
    end;
  end;

  decl := ABlock.GetDeclaration(cpiMarginBottom);
  if decl = nil then decl := ABlock.GetCustom('margin-bottom');
  if decl <> nil then
  begin
    if decl.Value.Kind = cvkLength then
    begin
      AStyle.HasMarginBottom := True;
      AStyle.MarginBottom := decl.Value.Length.ToPixels();
    end
    else if FtParseLength(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo), lenVal) then
    begin
      AStyle.HasMarginBottom := True;
      AStyle.MarginBottom := lenVal;
    end;
  end;

  // Grid: column-gap
  decl := ABlock.GetCustom('column-gap');
  if decl <> nil then
  begin
    resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    if FtParseLength(resolvedStr, lenVal) then
    begin
      AStyle.HasColumnGap := True;
      AStyle.ColumnGap := lenVal;
    end;
  end;

  // Grid: row-gap
  decl := ABlock.GetCustom('row-gap');
  if decl <> nil then
  begin
    resolvedStr := ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo);
    if FtParseLength(resolvedStr, lenVal) then
    begin
      AStyle.HasRowGap := True;
      AStyle.RowGap := lenVal;
    end;
  end;

  // Grid: grid-template-columns
  decl := ABlock.GetCustom('grid-template-columns');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    if resolvedStr <> '' then
    begin
      AStyle.HasGridTemplateColumns := True;
      AStyle.GridTemplateColumns := resolvedStr;
    end;
  end;

  // Grid: grid-template-rows
  decl := ABlock.GetCustom('grid-template-rows');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    if resolvedStr <> '' then
    begin
      AStyle.HasGridTemplateRows := True;
      AStyle.GridTemplateRows := resolvedStr;
    end;
  end;

  // Grid item: grid-column
  decl := ABlock.GetCustom('grid-column');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    AStyle.HasGridColumn := True;
    AStyle.GridColumn := Max(0, StrToIntDef(resolvedStr, 1) - 1);
  end;

  // Grid item: grid-row
  decl := ABlock.GetCustom('grid-row');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    AStyle.HasGridRow := True;
    AStyle.GridRow := Max(0, StrToIntDef(resolvedStr, 1) - 1);
  end;

  // Grid item: grid-column-span or grid-col-span
  decl := ABlock.GetCustom('grid-column-span');
  if decl = nil then decl := ABlock.GetCustom('grid-col-span');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    AStyle.HasGridColSpan := True;
    AStyle.GridColSpan := Max(1, StrToIntDef(resolvedStr, 1));
  end;

  // Grid item: grid-row-span
  decl := ABlock.GetCustom('grid-row-span');
  if decl <> nil then
  begin
    resolvedStr := Trim(ResolveVarsInString(decl.Value.ToString(), ABlock, AClasses, APseudo));
    AStyle.HasGridRowSpan := True;
    AStyle.GridRowSpan := Max(1, StrToIntDef(resolvedStr, 1));
  end;
end;

procedure TFtStyleSheet.ApplyBaselineDefaults(var AStyle: TFtWidgetStyle; const AElementType, AClasses, APseudo: string);
var
  isRootElem, isDark, isHover, isDisabled: Boolean;
  rootBlk, rootHoverBlk, rootDisabledBlk: TCSSStyleBlock;
  rootNormalStyle, rootStateStyle: TFtWidgetStyle;
  varVal: string;
  col: TFtRgbaColor;
begin
  isRootElem := SameText(AElementType, 'window') or SameText(AElementType, 'root') or SameText(AElementType, ':root');
  if isRootElem then Exit;

  isDark := (Pos('dark', LowerCase(AClasses)) >= 0) or GCssDarkMode;
  isHover := FtHasPseudoFlag(APseudo, 'hover');
  isDisabled := FtHasPseudoFlag(APseudo, 'disabled');

  rootNormalStyle.Init();
  if isDark then
    rootBlk := GetRootBlock('dark', '')
  else
    rootBlk := GetRootBlock('', '');
  ApplyStyleBlock(rootBlk, rootNormalStyle, AClasses, '');

  rootStateStyle.Init();
  if isHover then
  begin
    if isDark then
      rootHoverBlk := GetRootBlock('dark', 'hover')
    else
      rootHoverBlk := GetRootBlock('', 'hover');
    ApplyStyleBlock(rootHoverBlk, rootStateStyle, AClasses, 'hover');
  end
  else if isDisabled then
  begin
    if isDark then
      rootDisabledBlk := GetRootBlock('dark', 'disabled')
    else
      rootDisabledBlk := GetRootBlock('', 'disabled');
    ApplyStyleBlock(rootDisabledBlk, rootStateStyle, AClasses, 'disabled');
  end;

  // 1. Text Color baseline inheritance
  if not AStyle.HasTextColor then
  begin
    if isHover then
    begin
      if rootStateStyle.HasTextColor then
      begin
        AStyle.HasTextColor := True;
        AStyle.TextColor := rootStateStyle.TextColor;
      end
      else
      begin
        varVal := GetCustomVarValue('--hover-text-color', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--color-hover-text', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--hover-color', nil, AClasses, APseudo);
        if (varVal <> '') and FtParseColor(varVal, col) then
        begin
          AStyle.HasTextColor := True;
          AStyle.TextColor := col;
        end
        else if rootNormalStyle.HasTextColor then
        begin
          AStyle.HasTextColor := True;
          AStyle.TextColor := rootNormalStyle.TextColor;
        end;
      end;
    end
    else if isDisabled then
    begin
      if rootStateStyle.HasTextColor then
      begin
        AStyle.HasTextColor := True;
        AStyle.TextColor := rootStateStyle.TextColor;
      end
      else
      begin
        varVal := GetCustomVarValue('--disabled-text-color', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--text-disabled', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--color-disabled-text', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--disabled-color', nil, AClasses, APseudo);
        if (varVal <> '') and FtParseColor(varVal, col) then
        begin
          AStyle.HasTextColor := True;
          AStyle.TextColor := col;
        end
        else if rootNormalStyle.HasTextColor then
        begin
          AStyle.HasTextColor := True;
          AStyle.TextColor := rootNormalStyle.TextColor;
        end;
      end;
    end
    else
    begin
      if rootNormalStyle.HasTextColor then
      begin
        AStyle.HasTextColor := True;
        AStyle.TextColor := rootNormalStyle.TextColor;
      end
      else
      begin
        varVal := GetCustomVarValue('--text-color', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--color-text', nil, AClasses, APseudo);
        if (varVal <> '') and FtParseColor(varVal, col) then
        begin
          AStyle.HasTextColor := True;
          AStyle.TextColor := col;
        end;
      end;
    end;
  end;

  // 2. Border Color baseline (only for elements that specify a border width > 0)
  if (AStyle.HasBorderWidth and (AStyle.BorderWidth > 0.0)) and (not AStyle.HasBorderColor) then
  begin
    if isHover and rootStateStyle.HasBorderColor then
    begin
      AStyle.HasBorderColor := True;
      AStyle.BorderColor := rootStateStyle.BorderColor;
    end
    else if isDisabled and rootStateStyle.HasBorderColor then
    begin
      AStyle.HasBorderColor := True;
      AStyle.BorderColor := rootStateStyle.BorderColor;
    end
    else if rootNormalStyle.HasBorderColor then
    begin
      AStyle.HasBorderColor := True;
      AStyle.BorderColor := rootNormalStyle.BorderColor;
    end
    else
    begin
      varVal := GetCustomVarValue('--border-color', nil, AClasses, APseudo);
      if varVal = '' then varVal := GetCustomVarValue('--color-border', nil, AClasses, APseudo);
      if (varVal <> '') and FtParseColor(varVal, col) then
      begin
        AStyle.HasBorderColor := True;
        AStyle.BorderColor := col;
      end;
    end;
  end;

  // 3. Hover / Disabled Background Color baseline
  if not AStyle.HasBgColor then
  begin
    if isHover then
    begin
      if rootStateStyle.HasBgColor then
      begin
        AStyle.HasBgColor := True;
        AStyle.BgColor := rootStateStyle.BgColor;
      end
      else
      begin
        varVal := GetCustomVarValue('--hover-bg-color', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--color-hover-bg', nil, AClasses, APseudo);
        if (varVal <> '') and FtParseColor(varVal, col) then
        begin
          AStyle.HasBgColor := True;
          AStyle.BgColor := col;
        end;
      end;
    end
    else if isDisabled then
    begin
      if rootStateStyle.HasBgColor then
      begin
        AStyle.HasBgColor := True;
        AStyle.BgColor := rootStateStyle.BgColor;
      end
      else
      begin
        varVal := GetCustomVarValue('--disabled-bg-color', nil, AClasses, APseudo);
        if varVal = '' then varVal := GetCustomVarValue('--color-disabled-bg', nil, AClasses, APseudo);
        if (varVal <> '') and FtParseColor(varVal, col) then
        begin
          AStyle.HasBgColor := True;
          AStyle.BgColor := col;
        end;
      end;
    end;
  end;
end;

function TFtStyleSheet.ResolveStyle(const AElementType, AId, AClasses, APseudo: string; const AInlineCss: string): TFtWidgetStyle;
var
  keyHash: UInt32;
  darkFlag: Boolean;
  adapter: ICSSElement;
  resolvedBlock: TCSSStyleBlock;
  inlineStyle: TFtWidgetStyle;
begin
  darkFlag := GCssDarkMode;
  keyHash := HashStyleKey(AElementType, AId, AClasses, APseudo, AInlineCss, darkFlag);
  if LookupCachedStyle(keyHash, darkFlag, AElementType, AId, AClasses, APseudo, AInlineCss, Result) then
    Exit;

  Result.Init();
  adapter := TFtCSSElementAdapter.Create(AElementType, AId, AClasses, APseudo);
  resolvedBlock := FResolver.ResolveStyle(adapter);
  try
    ApplyStyleBlock(resolvedBlock, Result, AClasses, APseudo);
  finally
    resolvedBlock := nil;
  end;

  if Trim(AInlineCss) <> '' then
  begin
    inlineStyle := ParseInlineStyle(AInlineCss, AClasses, APseudo);
    Result.Merge(inlineStyle);
  end;

  ApplyBaselineDefaults(Result, AElementType, AClasses, APseudo);
  StoreCachedStyle(keyHash, darkFlag, AElementType, AId, AClasses, APseudo, AInlineCss, Result);
end;

function TFtStyleSheet.ParseInlineStyle(const AInlineCss: string; const AClasses: string; const APseudo: string): TFtWidgetStyle;
var
  block: TCSSStyleBlock;
begin
  Result.Init();
  if Trim(AInlineCss) = '' then Exit;

  try
    block := TCSSStyleBlock.FromCSS(AInlineCss, True);
    try
      ApplyStyleBlock(block, Result, AClasses, APseudo);
    finally
      block := nil;
    end;
  except
    // ignore parse errors in inline CSS
  end;
end;

function FtGetStyleSheet(): TFtStyleSheet;
begin
  if not Assigned(GStyleSheet) then
    GStyleSheet := TFtStyleSheet.Create();
  Result := GStyleSheet;
end;

function FtLoadStyleSheet(const APath: string): Boolean;
begin
  Result := FtGetStyleSheet().LoadFromFile(APath);
end;

function FtLoadStyleSheetString(const ACss: string): Boolean;
begin
  Result := FtGetStyleSheet().LoadFromString(ACss);
end;

function FtAppendStyleSheet(const ACss: string): Boolean;
var
  sheet: TFtStyleSheet;
begin
  Result := False;
  if Trim(ACss) = '' then Exit;
  try
    sheet := FtGetStyleSheet();
    sheet.FResolver.AddCSS(ACss);
    sheet.ClearRootBlocks();
    sheet.InvalidateStyleCache();
    Result := True;
  except
    Result := False;
  end;
end;

finalization
  if Assigned(GStyleSheet) then
  begin
    GStyleSheet := nil;
    GStyleSheet := nil;
  end;

end.
