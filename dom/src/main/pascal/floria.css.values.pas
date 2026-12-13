unit Floria.CSS.Values;

// Floria.CSS.Values
// =================
// Typed value representations and value parsers for the Floria CSS subsystem.
//
// Provides rich types for:
//   - TCSSColor       (32-bit RGBA, hex #RGB/#RGBA/#RRGGBB/#RRGGBBAA, rgb()/rgba(), named colors)
//   - TCSSUnit        (px, em, rem, %, pt, vw, vh, auto, etc.)
//   - TCSSLength      (value + unit, conversion to absolute pixels)
//   - TCSSBox         (4-sided box model for margin, padding, border-widths)
//   - TCSSBorderStyle (none, solid, dashed, dotted, double, etc.)
//   - TCSSBorderSide  (composite width, style, color)
//   - Layout enums    (TCSSDisplay, TCSSPosition, TCSSVisibility, TCSSOverflow,
//                      TCSSBoxSizing, TCSSFlexDirection, TCSSFlexWrap,
//                      TCSSJustifyContent, TCSSAlignItems, TCSSFontStyle,
//                      TCSSTextAlign, TCSSTextDecoration)
//
// All parser helpers support both raw strings and AST component value nodes
// (TObjectList of TCSSNode from Floria.CSS.AST).


interface

uses
  Contnrs, SysUtils, Floria.CSS.Types, Floria.CSS.AST;

type
  // ── CSS Color ─────────────────────────────────────────────────────────────

  TCSSColor = record
    R : Byte;
    G : Byte;
    B : Byte;
    A : Byte;

    static function FromRGBA(const AR, AG, AB: Byte; const AA: Byte = 255): TCSSColor;
    static function FromHex(const AHex: string; out AColor: TCSSColor): Boolean;
    static function FromName(const AName: string; out AColor: TCSSColor): Boolean;
    static function TryParse(const AStr: string; out AColor: TCSSColor): Boolean;
    static function Transparent(): TCSSColor;
    static function Black(): TCSSColor;
    static function White(): TCSSColor;

    function ToHex(const AIncludeAlpha: Boolean = False): string;
    function ToRGBAString(): string;
    function Equals(const AOther: TCSSColor): Boolean;
  end;

  // ── CSS Units & Lengths ───────────────────────────────────────────────────

  TCSSUnit = (
    cuNone,      // unitless number (0, line-height: 1.5, opacity: 0.8)
    cuPx,        // pixels
    cuEm,        // relative to font-size of element
    cuRem,       // relative to font-size of root element
    cuPercent,   // percentage %
    cuPt,        // points (1pt = 1.333333px)
    cuVw,        // 1% of viewport width
    cuVh,        // 1% of viewport height
    cuAuto,      // 'auto' keyword
    cuInherit,   // 'inherit' keyword
    cuInitial,   // 'initial' keyword
    cuUnset      // 'unset' keyword
  );

  TCSSLength = record
    Value : Float64;
    Unit_ : TCSSUnit;

    static function Px(const AVal: Float64): TCSSLength;
    static function Em(const AVal: Float64): TCSSLength;
    static function Rem(const AVal: Float64): TCSSLength;
    static function Percent(const AVal: Float64): TCSSLength;
    static function Pt(const AVal: Float64): TCSSLength;
    static function None(const AVal: Float64): TCSSLength;
    static function Auto(): TCSSLength;
    static function Zero(): TCSSLength;
    static function TryParse(const AStr: string; out ALength: TCSSLength): Boolean;

    function ToPixels(const ABaseFontSize: Float64 = 16.0; const AParentSize: Float64 = 0.0): Float64;
    function IsAuto(): Boolean;
    function IsZero(): Boolean;
    function ToString(): string;
    function Equals(const AOther: TCSSLength): Boolean;
  end;

  // ── CSS Box Model (4 sides) ───────────────────────────────────────────────

  TCSSBox = record
    Top    : TCSSLength;
    Right  : TCSSLength;
    Bottom : TCSSLength;
    Left   : TCSSLength;

    static function All(const AVal: TCSSLength): TCSSBox;
    static function Symmetric(const AVert, AHoriz: TCSSLength): TCSSBox;
    static function TRBL(const ATop, ARight, ABottom, ALeft: TCSSLength): TCSSBox;
    static function Zero(): TCSSBox;
    function Equals(const AOther: TCSSBox): Boolean;
  end;

  // ── CSS Enumerated Types ──────────────────────────────────────────────────

  TCSSDisplay = (
    cdInline,
    cdBlock,
    cdInlineBlock,
    cdFlex,
    cdInlineFlex,
    cdGrid,
    cdNone
  );

  TCSSPosition = (
    cpStatic,
    cpRelative,
    cpAbsolute,
    cpFixed,
    cpSticky
  );

  TCSSVisibility = (
    cvVisible,
    cvHidden,
    cvCollapse
  );

  TCSSOverflow = (
    coVisible,
    coHidden,
    coScroll,
    coAuto
  );

  TCSSBorderStyle = (
    cbsNone,
    cbsHidden,
    cbsDotted,
    cbsDashed,
    cbsSolid,
    cbsDouble,
    cbsGroove,
    cbsRidge,
    cbsInset,
    cbsOutset
  );

  TCSSBoxSizing = (
    cbsContentBox,
    cbsBorderBox
  );

  TCSSFlexDirection = (
    cfdRow,
    cfdRowReverse,
    cfdColumn,
    cfdColumnReverse
  );

  TCSSFlexWrap = (
    cfwNowrap,
    cfwWrap,
    cfwWrapReverse
  );

  TCSSJustifyContent = (
    cjcFlexStart,
    cjcFlexEnd,
    cjcCenter,
    cjcSpaceBetween,
    cjcSpaceAround,
    cjcSpaceEvenly
  );

  TCSSAlignItems = (
    caiStretch,
    caiFlexStart,
    caiFlexEnd,
    caiCenter,
    caiBaseline
  );

  TCSSFontStyle = (
    cfsNormal,
    cfsItalic,
    cfsOblique
  );

  TCSSTextAlign = (
    ctaLeft,
    ctaRight,
    ctaCenter,
    ctaJustify
  );

  TCSSTextDecoration = (
    ctdNone,
    ctdUnderline,
    ctdOverline,
    ctdLineThrough
  );

  // ── Composite Border Side ─────────────────────────────────────────────────

  TCSSBorderSide = record
    Width : TCSSLength;
    Style : TCSSBorderStyle;
    Color : TCSSColor;
    function Equals(const AOther: TCSSBorderSide): Boolean;
  end;

// ── Enum Parser & Formatter Functions ───────────────────────────────────────

function TryParseDisplay(const AStr: string; out AVal: TCSSDisplay): Boolean;
function DisplayToString(const AVal: TCSSDisplay): string;

function TryParsePosition(const AStr: string; out AVal: TCSSPosition): Boolean;
function PositionToString(const AVal: TCSSPosition): string;

function TryParseVisibility(const AStr: string; out AVal: TCSSVisibility): Boolean;
function VisibilityToString(const AVal: TCSSVisibility): string;

function TryParseOverflow(const AStr: string; out AVal: TCSSOverflow): Boolean;
function OverflowToString(const AVal: TCSSOverflow): string;

function TryParseBorderStyle(const AStr: string; out AVal: TCSSBorderStyle): Boolean;
function BorderStyleToString(const AVal: TCSSBorderStyle): string;

function TryParseBoxSizing(const AStr: string; out AVal: TCSSBoxSizing): Boolean;
function BoxSizingToString(const AVal: TCSSBoxSizing): string;

function TryParseFlexDirection(const AStr: string; out AVal: TCSSFlexDirection): Boolean;
function FlexDirectionToString(const AVal: TCSSFlexDirection): string;

function TryParseFlexWrap(const AStr: string; out AVal: TCSSFlexWrap): Boolean;
function FlexWrapToString(const AVal: TCSSFlexWrap): string;

function TryParseJustifyContent(const AStr: string; out AVal: TCSSJustifyContent): Boolean;
function JustifyContentToString(const AVal: TCSSJustifyContent): string;

function TryParseAlignItems(const AStr: string; out AVal: TCSSAlignItems): Boolean;
function AlignItemsToString(const AVal: TCSSAlignItems): string;

function TryParseFontStyle(const AStr: string; out AVal: TCSSFontStyle): Boolean;
function FontStyleToString(const AVal: TCSSFontStyle): string;

function TryParseTextAlign(const AStr: string; out AVal: TCSSTextAlign): Boolean;
function TextAlignToString(const AVal: TCSSTextAlign): string;

function TryParseTextDecoration(const AStr: string; out AVal: TCSSTextDecoration): Boolean;
function TextDecorationToString(const AVal: TCSSTextDecoration): string;

// ── AST Node Parsers ────────────────────────────────────────────────────────

function ParseColorFromNode(const ANode: TCSSNode; out AColor: TCSSColor): Boolean;
function ParseColorFromNodes(const ANodes: TObjectList; out AColor: TCSSColor): Boolean;

function ParseLengthFromNode(const ANode: TCSSNode; out ALength: TCSSLength): Boolean;
function ParseLengthFromNodes(const ANodes: TObjectList; out ALength: TCSSLength): Boolean;

function ParseBoxFromNodes(const ANodes: TObjectList; out ABox: TCSSBox): Boolean;

function ParseBorderSideFromNodes(const ANodes: TObjectList; out ABorder: TCSSBorderSide): Boolean;

implementation

// ── Helper Utilities ────────────────────────────────────────────────────────

function HexVal(const C: Byte): Int32;
begin
  if (C >= Ord('0')) and (C <= Ord('9')) then
    Result := C - Ord('0')
  else if (C >= Ord('a')) and (C <= Ord('f')) then
    Result := C - Ord('a') + 10
  else if (C >= Ord('A')) and (C <= Ord('F')) then
    Result := C - Ord('A') + 10
  else
    Result := -1;
end;

function TrimString(const S: string): string;
begin
  Result := Trim(S);
end;

function FilterWhitespaceNodes(const ANodes: TObjectList): TObjectList;
var
  I   : Int32;
  Node: TCSSNode;
begin
  Result := TObjectList.Create(False); // does not own nodes
  if ANodes = nil then
    Exit;
  for I := 0 to ANodes.Count - 1 do
  begin
    Node := TCSSNode(ANodes[I]);
    if (Node.NodeType = cntPreservedToken) and
       (TCSSPreservedToken(Node).Token.TokenType = cttWhitespace) then
      Continue;
    Result.Add(Node);
  end;
end;

// ── TCSSColor ───────────────────────────────────────────────────────────────

function TCSSColor.FromRGBA(const AR, AG, AB: Byte; const AA: Byte): TCSSColor;
begin
  Result.R := AR;
  Result.G := AG;
  Result.B := AB;
  Result.A := AA;
end;

function TCSSColor.Transparent(): TCSSColor;
begin
  Result := FromRGBA(0, 0, 0, 0);
end;

function TCSSColor.Black(): TCSSColor;
begin
  Result := FromRGBA(0, 0, 0, 255);
end;

function TCSSColor.White(): TCSSColor;
begin
  Result := FromRGBA(255, 255, 255, 255);
end;

function TCSSColor.FromHex(const AHex: string; out AColor: TCSSColor): Boolean;
var
  S      : string;
  Len    : Int32;
  V      : array[0..7] of Int32;
  I      : Int32;
begin
  Result := False;
  S := TrimString(AHex);
  if (Length(S) > 0) and (S[0] = Ord('#')) then
    Delete(S, 0, 1);
  Len := Length(S);
  if not (Len in [3, 4, 6, 8]) then
    Exit;

  for I := 0 to Len - 1 do
  begin
    V[I] := HexVal(S[I]);
    if V[I] < 0 then
      Exit;
  end;

  case Len of
    3: // #RGB -> RRGGBB FF
      AColor := FromRGBA((V[0] shl 4) or V[0], (V[1] shl 4) or V[1], (V[2] shl 4) or V[2], 255);
    4: // #RGBA -> RRGGBBAA
      AColor := FromRGBA((V[0] shl 4) or V[0], (V[1] shl 4) or V[1], (V[2] shl 4) or V[2], (V[3] shl 4) or V[3]);
    6: // #RRGGBB
      AColor := FromRGBA((V[0] shl 4) or V[1], (V[2] shl 4) or V[3], (V[4] shl 4) or V[5], 255);
    8: // #RRGGBBAA
      AColor := FromRGBA((V[0] shl 4) or V[1], (V[2] shl 4) or V[3], (V[4] shl 4) or V[5], (V[6] shl 4) or V[7]);
  end;
  Result := True;
end;

function TCSSColor.FromName(const AName: string; out AColor: TCSSColor): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AName));
  if S = 'transparent' then AColor := Transparent()
  else if S = 'black' then AColor := FromRGBA(0, 0, 0, 255)
  else if S = 'white' then AColor := FromRGBA(255, 255, 255, 255)
  else if S = 'red' then AColor := FromRGBA(255, 0, 0, 255)
  else if S = 'green' then AColor := FromRGBA(0, 128, 0, 255)
  else if S = 'blue' then AColor := FromRGBA(0, 0, 255, 255)
  else if S = 'yellow' then AColor := FromRGBA(255, 255, 0, 255)
  else if S = 'cyan' then AColor := FromRGBA(0, 255, 255, 255)
  else if S = 'magenta' then AColor := FromRGBA(255, 0, 255, 255)
  else if (S = 'gray') or (S = 'grey') then AColor := FromRGBA(128, 128, 128, 255)
  else if (S = 'lightgray') or (S = 'lightgrey') then AColor := FromRGBA(211, 211, 211, 255)
  else if (S = 'darkgray') or (S = 'darkgrey') then AColor := FromRGBA(169, 169, 169, 255)
  else if S = 'silver' then AColor := FromRGBA(192, 192, 192, 255)
  else if S = 'maroon' then AColor := FromRGBA(128, 0, 0, 255)
  else if S = 'olive' then AColor := FromRGBA(128, 128, 0, 255)
  else if S = 'lime' then AColor := FromRGBA(0, 255, 0, 255)
  else if S = 'aqua' then AColor := FromRGBA(0, 255, 255, 255)
  else if S = 'teal' then AColor := FromRGBA(0, 128, 128, 255)
  else if S = 'navy' then AColor := FromRGBA(0, 0, 128, 255)
  else if S = 'fuchsia' then AColor := FromRGBA(255, 0, 255, 255)
  else if S = 'purple' then AColor := FromRGBA(128, 0, 128, 255)
  else if S = 'orange' then AColor := FromRGBA(255, 165, 0, 255)
  else if S = 'pink' then AColor := FromRGBA(255, 192, 203, 255)
  else if S = 'brown' then AColor := FromRGBA(165, 42, 42, 255)
  else if S = 'gold' then AColor := FromRGBA(255, 215, 0, 255)
  else if S = 'indigo' then AColor := FromRGBA(75, 0, 130, 255)
  else if S = 'violet' then AColor := FromRGBA(238, 130, 238, 255)
  else
    Result := False;
end;

function ParseChannelVal(const S: string; out Val: Byte): Boolean;
var
  Trimmed: string;
  D      : Float64;
  IntVal : Int32;
begin
  Result := False;
  Trimmed := TrimString(S);
  if Length(Trimmed) = 0 then
    Exit;
  if Trimmed[Length(Trimmed) - 1] = Ord('%') then
  begin
    if TryStrToFloat(Copy(Trimmed, 0, Length(Trimmed) - 1), D) then
    begin
      if D < 0 then D := 0 else if D > 100 then D := 100;
      Val := Round(D * 255.0 / 100.0);
      Result := True;
    end;
  end
  else
  begin
    if TryStrToInt(Trimmed, IntVal) then
    begin
      if IntVal < 0 then IntVal := 0 else if IntVal > 255 then IntVal := 255;
      Val := Byte(IntVal);
      Result := True;
    end
    else if TryStrToFloat(Trimmed, D) then
    begin
      if D < 0 then D := 0 else if D > 255 then D := 255;
      Val := Round(D);
      Result := True;
    end;
  end;
end;

function ParseAlphaVal(const S: string; out Val: Byte): Boolean;
var
  Trimmed: string;
  D      : Float64;
begin
  Result := False;
  Trimmed := TrimString(S);
  if Length(Trimmed) = 0 then
    Exit;
  if Trimmed[Length(Trimmed) - 1] = Ord('%') then
  begin
    if TryStrToFloat(Copy(Trimmed, 0, Length(Trimmed) - 1), D) then
    begin
      if D < 0 then D := 0 else if D > 100 then D := 100;
      Val := Round(D * 255.0 / 100.0);
      Result := True;
    end;
  end
  else
  begin
    if TryStrToFloat(Trimmed, D) then
    begin
      if D < 0.0 then D := 0.0 else if D > 1.0 then D := 1.0;
      Val := Round(D * 255.0);
      Result := True;
    end;
  end;
end;

function ParseRgbFunctionString(const S: string; out AColor: TCSSColor): Boolean;
var
  ParenOpen, ParenClose: Int32;
  ArgsStr              : string;
  Parts                : array of string;
  PartCount            : Int32;
  I, StartIdx, Len     : Int32;
  Tok                  : string;
  R, G, B, A           : Byte;
  SlashPos             : Int32;
  AlphaPart            : string;
  Ch                   : Byte;
begin
  Result := False;
  ParenOpen := Pos('(', S);
  if ParenOpen < 0 then Exit;
  ParenClose := -1;
  for I := Length(S) - 1 downto ParenOpen + 1 do
  begin
    if S[I] = Ord(')') then
    begin
      ParenClose := I;
      Break;
    end;
  end;
  if ParenClose <= ParenOpen then
    Exit;

  ArgsStr := Copy(S, ParenOpen + 1, ParenClose - ParenOpen - 1);
  // Handle modern slash notation: rgb(255 0 0 / 0.5)
  SlashPos := Pos('/', ArgsStr);
  AlphaPart := '';
  if SlashPos >= 0 then
  begin
    AlphaPart := TrimString(Copy(ArgsStr, SlashPos + 1, Length(ArgsStr) - SlashPos - 1));
    ArgsStr := Copy(ArgsStr, 0, SlashPos);
  end;

  SetLength(Parts, 0);
  PartCount := 0;
  Len := Length(ArgsStr);

  // Split either by comma or whitespace
  if Pos(',', ArgsStr) >= 0 then
  begin
    StartIdx := 0;
    for I := 0 to Len do
    begin
      if (I = Len) or (ArgsStr[I] = Ord(',')) then
      begin
        Tok := TrimString(Copy(ArgsStr, StartIdx, I - StartIdx));
        if Tok <> '' then
        begin
          SetLength(Parts, PartCount + 1);
          Parts[PartCount] := Tok;
          Inc(PartCount);
        end;
        StartIdx := I + 1;
      end;
    end;
  end
  else
  begin
    I := 0;
    while I < Len do
    begin
      while (I < Len) and ((ArgsStr[I] = Ord(' ')) or (ArgsStr[I] = 9) or (ArgsStr[I] = 10) or (ArgsStr[I] = 13)) do
        Inc(I);
      StartIdx := I;
      while I < Len do
      begin
        Ch := ArgsStr[I];
        if (Ch = Ord(' ')) or (Ch = 9) or (Ch = 10) or (Ch = 13) then Break;
        Inc(I);
      end;
      if I > StartIdx then
      begin
        SetLength(Parts, PartCount + 1);
        Parts[PartCount] := Copy(ArgsStr, StartIdx, I - StartIdx);
        Inc(PartCount);
      end;
    end;
  end;

  if PartCount < 3 then
    Exit;

  if not ParseChannelVal(Parts[0], R) then Exit;
  if not ParseChannelVal(Parts[1], G) then Exit;
  if not ParseChannelVal(Parts[2], B) then Exit;

  A := 255;
  if AlphaPart <> '' then
  begin
    if not ParseAlphaVal(AlphaPart, A) then Exit;
  end
  else if PartCount >= 4 then
  begin
    if not ParseAlphaVal(Parts[3], A) then Exit;
  end;

  AColor := TCSSColor.FromRGBA(R, G, B, A);
  Result := True;
end;

function TCSSColor.TryParse(const AStr: string; out AColor: TCSSColor): Boolean;
var
  S: string;
begin
  S := TrimString(AStr);
  if Length(S) = 0 then
  begin
    Result := False;
    Exit;
  end;

  if S[0] = Ord('#') then
    Result := FromHex(S, AColor)
  else if (Pos('rgb(', LowerCase(S)) = 0) or (Pos('rgba(', LowerCase(S)) = 0) then
    Result := ParseRgbFunctionString(S, AColor)
  else
    Result := FromName(S, AColor);
end;

function TCSSColor.ToHex(const AIncludeAlpha: Boolean): string;
begin
  if AIncludeAlpha then
    Result := LowerCase(Format('#%.2x%.2x%.2x%.2x', [R, G, B, A]))
  else
    Result := LowerCase(Format('#%.2x%.2x%.2x', [R, G, B]));
end;

function TCSSColor.ToRGBAString(): string;
begin
  if A = 255 then
    Result := Format('rgb(%d, %d, %d)', [R, G, B])
  else
    Result := Format('rgba(%d, %d, %d, %.3f)', [R, G, B, A / 255.0]);
end;

function TCSSColor.Equals(const AOther: TCSSColor): Boolean;
begin
  Result := (R = AOther.R) and (G = AOther.G) and (B = AOther.B) and (A = AOther.A);
end;

// ── TCSSLength ──────────────────────────────────────────────────────────────

function TCSSLength.Px(const AVal: Float64): TCSSLength;
begin
  Result.Value := AVal;
  Result.Unit_ := cuPx;
end;

function TCSSLength.Em(const AVal: Float64): TCSSLength;
begin
  Result.Value := AVal;
  Result.Unit_ := cuEm;
end;

function TCSSLength.Rem(const AVal: Float64): TCSSLength;
begin
  Result.Value := AVal;
  Result.Unit_ := cuRem;
end;

function TCSSLength.Percent(const AVal: Float64): TCSSLength;
begin
  Result.Value := AVal;
  Result.Unit_ := cuPercent;
end;

function TCSSLength.Pt(const AVal: Float64): TCSSLength;
begin
  Result.Value := AVal;
  Result.Unit_ := cuPt;
end;

function TCSSLength.None(const AVal: Float64): TCSSLength;
begin
  Result.Value := AVal;
  Result.Unit_ := cuNone;
end;

function TCSSLength.Auto(): TCSSLength;
begin
  Result.Value := 0.0;
  Result.Unit_ := cuAuto;
end;

function TCSSLength.Zero(): TCSSLength;
begin
  Result.Value := 0.0;
  Result.Unit_ := cuPx;
end;

function TCSSLength.TryParse(const AStr: string; out ALength: TCSSLength): Boolean;
var
  S      : string;
  UnitStr: string;
  NumStr : string;
  D      : Float64;
  I      : Int32;
begin
  Result := False;
  S := LowerCase(TrimString(AStr));
  if Length(S) = 0 then
    Exit;

  if S = 'auto' then
  begin
    ALength := Auto();
    Result := True;
    Exit;
  end;
  if S = 'inherit' then
  begin
    ALength.Value := 0;
    ALength.Unit_ := cuInherit;
    Result := True;
    Exit;
  end;
  if S = 'initial' then
  begin
    ALength.Value := 0;
    ALength.Unit_ := cuInitial;
    Result := True;
    Exit;
  end;
  if S = 'unset' then
  begin
    ALength.Value := 0;
    ALength.Unit_ := cuUnset;
    Result := True;
    Exit;
  end;

  // Split numeric prefix and unit suffix
  I := 0;
  if (I < Length(S)) and ((S[I] = Ord('+')) or (S[I] = Ord('-'))) then
    Inc(I);
  while I < Length(S) do
  begin
    if ((S[I] >= Ord('0')) and (S[I] <= Ord('9'))) or (S[I] = Ord('.')) then
      Inc(I)
    else if ((S[I] = Ord('e')) or (S[I] = Ord('E'))) and (I + 1 < Length(S)) and
            (((S[I+1] >= Ord('0')) and (S[I+1] <= Ord('9'))) or
             (((S[I+1] = Ord('+')) or (S[I+1] = Ord('-'))) and (I + 2 < Length(S)) and
              (S[I+2] >= Ord('0')) and (S[I+2] <= Ord('9')))) then
    begin
      Inc(I); // consume 'e'
      if (I < Length(S)) and ((S[I] = Ord('+')) or (S[I] = Ord('-'))) then
        Inc(I);
    end
    else
      Break;
  end;

  NumStr := Copy(S, 0, I);
  UnitStr := Copy(S, I, Length(S) - I);

  if not TryStrToFloat(NumStr, D) then
    Exit;

  if UnitStr = 'px' then
    ALength := Px(D)
  else if UnitStr = 'em' then
    ALength := Em(D)
  else if UnitStr = 'rem' then
    ALength := Rem(D)
  else if UnitStr = '%' then
    ALength := Percent(D)
  else if UnitStr = 'pt' then
    ALength := Pt(D)
  else if UnitStr = 'vw' then
  begin
    ALength.Value := D;
    ALength.Unit_ := cuVw;
  end
  else if UnitStr = 'vh' then
  begin
    ALength.Value := D;
    ALength.Unit_ := cuVh;
  end
  else if UnitStr = '' then
  begin
    // In CSS, 0 can omit unit, or unitless numbers for line-height, opacity, etc.
    ALength := None(D);
  end
  else
    Exit;

  Result := True;
end;

function TCSSLength.ToPixels(const ABaseFontSize: Float64; const AParentSize: Float64): Float64;
begin
  case Unit_ of
    cuPx:      Result := Value;
    cuEm,
    cuRem:     Result := Value * ABaseFontSize;
    cuPt:      Result := Value * (96.0 / 72.0); // 1pt = 1/72 inch, 96 DPI
    cuPercent: Result := (Value / 100.0) * AParentSize;
    cuNone:    Result := Value;
  else
    Result := 0.0;
  end;
end;

function TCSSLength.IsAuto(): Boolean;
begin
  Result := Unit_ = cuAuto;
end;

function TCSSLength.IsZero(): Boolean;
begin
  Result := (Value = 0.0) and (Unit_ in [cuNone, cuPx, cuEm, cuRem, cuPt]);
end;

function TCSSLength.ToString(): string;
begin
  case Unit_ of
    cuNone:    Result := FloatToStr(Value);
    cuPx:      Result := FloatToStr(Value) + 'px';
    cuEm:      Result := FloatToStr(Value) + 'em';
    cuRem:     Result := FloatToStr(Value) + 'rem';
    cuPercent: Result := FloatToStr(Value) + '%';
    cuPt:      Result := FloatToStr(Value) + 'pt';
    cuVw:      Result := FloatToStr(Value) + 'vw';
    cuVh:      Result := FloatToStr(Value) + 'vh';
    cuAuto:    Result := 'auto';
    cuInherit: Result := 'inherit';
    cuInitial: Result := 'initial';
    cuUnset:   Result := 'unset';
  else
    Result := FloatToStr(Value);
  end;
end;

function TCSSLength.Equals(const AOther: TCSSLength): Boolean;
begin
  Result := (Unit_ = AOther.Unit_) and (Abs(Value - AOther.Value) < 0.00001);
end;

// ── TCSSBox ─────────────────────────────────────────────────────────────────

function TCSSBox.All(const AVal: TCSSLength): TCSSBox;
begin
  Result.Top    := AVal;
  Result.Right  := AVal;
  Result.Bottom := AVal;
  Result.Left   := AVal;
end;

function TCSSBox.Symmetric(const AVert, AHoriz: TCSSLength): TCSSBox;
begin
  Result.Top    := AVert;
  Result.Right  := AHoriz;
  Result.Bottom := AVert;
  Result.Left   := AHoriz;
end;

function TCSSBox.TRBL(const ATop, ARight, ABottom, ALeft: TCSSLength): TCSSBox;
begin
  Result.Top    := ATop;
  Result.Right  := ARight;
  Result.Bottom := ABottom;
  Result.Left   := ALeft;
end;

function TCSSBox.Zero(): TCSSBox;
begin
  Result := All(TCSSLength.Zero());
end;

function TCSSBox.Equals(const AOther: TCSSBox): Boolean;
begin
  Result := Top.Equals(AOther.Top) and
            Right.Equals(AOther.Right) and
            Bottom.Equals(AOther.Bottom) and
            Left.Equals(AOther.Left);
end;

// ── TCSSBorderSide ──────────────────────────────────────────────────────────

function TCSSBorderSide.Equals(const AOther: TCSSBorderSide): Boolean;
begin
  Result := Width.Equals(AOther.Width) and
            (Style = AOther.Style) and
            Color.Equals(AOther.Color);
end;

// ── Enum Parser & Formatter Implementations ─────────────────────────────────

function TryParseDisplay(const AStr: string; out AVal: TCSSDisplay): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'inline' then AVal := cdInline
  else if S = 'block' then AVal := cdBlock
  else if S = 'inline-block' then AVal := cdInlineBlock
  else if S = 'flex' then AVal := cdFlex
  else if S = 'inline-flex' then AVal := cdInlineFlex
  else if S = 'grid' then AVal := cdGrid
  else if S = 'none' then AVal := cdNone
  else Result := False;
end;

function DisplayToString(const AVal: TCSSDisplay): string;
begin
  case AVal of
    cdInline:      Result := 'inline';
    cdBlock:       Result := 'block';
    cdInlineBlock: Result := 'inline-block';
    cdFlex:        Result := 'flex';
    cdInlineFlex:  Result := 'inline-flex';
    cdGrid:        Result := 'grid';
    cdNone:        Result := 'none';
  end;
end;

function TryParsePosition(const AStr: string; out AVal: TCSSPosition): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'static' then AVal := cpStatic
  else if S = 'relative' then AVal := cpRelative
  else if S = 'absolute' then AVal := cpAbsolute
  else if S = 'fixed' then AVal := cpFixed
  else if S = 'sticky' then AVal := cpSticky
  else Result := False;
end;

function PositionToString(const AVal: TCSSPosition): string;
begin
  case AVal of
    cpStatic:   Result := 'static';
    cpRelative: Result := 'relative';
    cpAbsolute: Result := 'absolute';
    cpFixed:    Result := 'fixed';
    cpSticky:   Result := 'sticky';
  end;
end;

function TryParseVisibility(const AStr: string; out AVal: TCSSVisibility): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'visible' then AVal := cvVisible
  else if S = 'hidden' then AVal := cvHidden
  else if S = 'collapse' then AVal := cvCollapse
  else Result := False;
end;

function VisibilityToString(const AVal: TCSSVisibility): string;
begin
  case AVal of
    cvVisible:  Result := 'visible';
    cvHidden:   Result := 'hidden';
    cvCollapse: Result := 'collapse';
  end;
end;

function TryParseOverflow(const AStr: string; out AVal: TCSSOverflow): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'visible' then AVal := coVisible
  else if S = 'hidden' then AVal := coHidden
  else if S = 'scroll' then AVal := coScroll
  else if S = 'auto' then AVal := coAuto
  else Result := False;
end;

function OverflowToString(const AVal: TCSSOverflow): string;
begin
  case AVal of
    coVisible: Result := 'visible';
    coHidden:  Result := 'hidden';
    coScroll:  Result := 'scroll';
    coAuto:    Result := 'auto';
  end;
end;

function TryParseBorderStyle(const AStr: string; out AVal: TCSSBorderStyle): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'none' then AVal := cbsNone
  else if S = 'hidden' then AVal := cbsHidden
  else if S = 'dotted' then AVal := cbsDotted
  else if S = 'dashed' then AVal := cbsDashed
  else if S = 'solid' then AVal := cbsSolid
  else if S = 'double' then AVal := cbsDouble
  else if S = 'groove' then AVal := cbsGroove
  else if S = 'ridge' then AVal := cbsRidge
  else if S = 'inset' then AVal := cbsInset
  else if S = 'outset' then AVal := cbsOutset
  else Result := False;
end;

function BorderStyleToString(const AVal: TCSSBorderStyle): string;
begin
  case AVal of
    cbsNone:   Result := 'none';
    cbsHidden: Result := 'hidden';
    cbsDotted: Result := 'dotted';
    cbsDashed: Result := 'dashed';
    cbsSolid:  Result := 'solid';
    cbsDouble: Result := 'double';
    cbsGroove: Result := 'groove';
    cbsRidge:  Result := 'ridge';
    cbsInset:  Result := 'inset';
    cbsOutset: Result := 'outset';
  end;
end;

function TryParseBoxSizing(const AStr: string; out AVal: TCSSBoxSizing): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'content-box' then AVal := cbsContentBox
  else if S = 'border-box' then AVal := cbsBorderBox
  else Result := False;
end;

function BoxSizingToString(const AVal: TCSSBoxSizing): string;
begin
  case AVal of
    cbsContentBox: Result := 'content-box';
    cbsBorderBox:  Result := 'border-box';
  end;
end;

function TryParseFlexDirection(const AStr: string; out AVal: TCSSFlexDirection): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'row' then AVal := cfdRow
  else if S = 'row-reverse' then AVal := cfdRowReverse
  else if S = 'column' then AVal := cfdColumn
  else if S = 'column-reverse' then AVal := cfdColumnReverse
  else Result := False;
end;

function FlexDirectionToString(const AVal: TCSSFlexDirection): string;
begin
  case AVal of
    cfdRow:           Result := 'row';
    cfdRowReverse:    Result := 'row-reverse';
    cfdColumn:        Result := 'column';
    cfdColumnReverse: Result := 'column-reverse';
  end;
end;

function TryParseFlexWrap(const AStr: string; out AVal: TCSSFlexWrap): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'nowrap' then AVal := cfwNowrap
  else if S = 'wrap' then AVal := cfwWrap
  else if S = 'wrap-reverse' then AVal := cfwWrapReverse
  else Result := False;
end;

function FlexWrapToString(const AVal: TCSSFlexWrap): string;
begin
  case AVal of
    cfwNowrap:      Result := 'nowrap';
    cfwWrap:        Result := 'wrap';
    cfwWrapReverse: Result := 'wrap-reverse';
  end;
end;

function TryParseJustifyContent(const AStr: string; out AVal: TCSSJustifyContent): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'flex-start' then AVal := cjcFlexStart
  else if S = 'flex-end' then AVal := cjcFlexEnd
  else if S = 'center' then AVal := cjcCenter
  else if S = 'space-between' then AVal := cjcSpaceBetween
  else if S = 'space-around' then AVal := cjcSpaceAround
  else if S = 'space-evenly' then AVal := cjcSpaceEvenly
  else Result := False;
end;

function JustifyContentToString(const AVal: TCSSJustifyContent): string;
begin
  case AVal of
    cjcFlexStart:    Result := 'flex-start';
    cjcFlexEnd:      Result := 'flex-end';
    cjcCenter:       Result := 'center';
    cjcSpaceBetween: Result := 'space-between';
    cjcSpaceAround:  Result := 'space-around';
    cjcSpaceEvenly:  Result := 'space-evenly';
  end;
end;

function TryParseAlignItems(const AStr: string; out AVal: TCSSAlignItems): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'stretch' then AVal := caiStretch
  else if S = 'flex-start' then AVal := caiFlexStart
  else if S = 'flex-end' then AVal := caiFlexEnd
  else if S = 'center' then AVal := caiCenter
  else if S = 'baseline' then AVal := caiBaseline
  else Result := False;
end;

function AlignItemsToString(const AVal: TCSSAlignItems): string;
begin
  case AVal of
    caiStretch:   Result := 'stretch';
    caiFlexStart: Result := 'flex-start';
    caiFlexEnd:   Result := 'flex-end';
    caiCenter:    Result := 'center';
    caiBaseline:  Result := 'baseline';
  end;
end;

function TryParseFontStyle(const AStr: string; out AVal: TCSSFontStyle): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'normal' then AVal := cfsNormal
  else if S = 'italic' then AVal := cfsItalic
  else if S = 'oblique' then AVal := cfsOblique
  else Result := False;
end;

function FontStyleToString(const AVal: TCSSFontStyle): string;
begin
  case AVal of
    cfsNormal:  Result := 'normal';
    cfsItalic:  Result := 'italic';
    cfsOblique: Result := 'oblique';
  end;
end;

function TryParseTextAlign(const AStr: string; out AVal: TCSSTextAlign): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'left' then AVal := ctaLeft
  else if S = 'right' then AVal := ctaRight
  else if S = 'center' then AVal := ctaCenter
  else if S = 'justify' then AVal := ctaJustify
  else Result := False;
end;

function TextAlignToString(const AVal: TCSSTextAlign): string;
begin
  case AVal of
    ctaLeft:    Result := 'left';
    ctaRight:   Result := 'right';
    ctaCenter:  Result := 'center';
    ctaJustify: Result := 'justify';
  end;
end;

function TryParseTextDecoration(const AStr: string; out AVal: TCSSTextDecoration): Boolean;
var
  S: string;
begin
  Result := True;
  S := LowerCase(TrimString(AStr));
  if S = 'none' then AVal := ctdNone
  else if S = 'underline' then AVal := ctdUnderline
  else if S = 'overline' then AVal := ctdOverline
  else if S = 'line-through' then AVal := ctdLineThrough
  else Result := False;
end;

function TextDecorationToString(const AVal: TCSSTextDecoration): string;
begin
  case AVal of
    ctdNone:        Result := 'none';
    ctdUnderline:   Result := 'underline';
    ctdOverline:    Result := 'overline';
    ctdLineThrough: Result := 'line-through';
  end;
end;

// ── AST Node Parsers ────────────────────────────────────────────────────────

function ParseColorFromNode(const ANode: TCSSNode; out AColor: TCSSColor): Boolean;
var
  Tok: TCSSToken;
  Fn : TCSSFunctionBlock;
  FnStr: string;
  I  : Int32;
  ChildTok: TCSSToken;
begin
  Result := False;
  if ANode = nil then
    Exit;

  if ANode.NodeType = cntPreservedToken then
  begin
    Tok := TCSSPreservedToken(ANode).Token;
    case Tok.TokenType of
      cttHash:
        Result := TCSSColor.FromHex(Tok.Value, AColor);
      cttIdent:
        Result := TCSSColor.FromName(Tok.Value, AColor);
    end;
  end
  else if ANode.NodeType = cntFunction then
  begin
    Fn := TCSSFunctionBlock(ANode);
    if (LowerCase(Fn.Name) = 'rgb') or (LowerCase(Fn.Name) = 'rgba') then
    begin
      // Reconstruct string representation from child tokens and parse
      FnStr := Fn.Name + '(';
      for I := 0 to Fn.Children.Count - 1 do
      begin
        if TCSSNode(Fn.Children[I]).NodeType = cntPreservedToken then
        begin
          ChildTok := TCSSPreservedToken(Fn.Children[I]).Token;
          case ChildTok.TokenType of
            cttNumber, cttPercentage, cttDimension:
              FnStr := FnStr + ChildTok.Value;
            cttComma:
              FnStr := FnStr + ',';
            cttDelim:
              FnStr := FnStr + ChildTok.Value;
            cttWhitespace:
              FnStr := FnStr + ' ';
          else
            FnStr := FnStr + ChildTok.Value;
          end;
        end;
      end;
      FnStr := FnStr + ')';
      Result := ParseRgbFunctionString(FnStr, AColor);
    end;
  end;
end;

function ParseColorFromNodes(const ANodes: TObjectList; out AColor: TCSSColor): Boolean;
var
  Filtered: TObjectList;
begin
  Result := False;
  if (ANodes = nil) or (ANodes.Count = 0) then
    Exit;
  Filtered := FilterWhitespaceNodes(ANodes);
  try
    if Filtered.Count = 1 then
      Result := ParseColorFromNode(TCSSNode(Filtered[0]), AColor);
  finally
    Filtered := nil;
  end;
end;

function ParseLengthFromNode(const ANode: TCSSNode; out ALength: TCSSLength): Boolean;
var
  Tok: TCSSToken;
  UnitLow: string;
begin
  Result := False;
  if ANode = nil then
    Exit;

  if ANode.NodeType = cntPreservedToken then
  begin
    Tok := TCSSPreservedToken(ANode).Token;
    case Tok.TokenType of
      cttDimension:
      begin
        UnitLow := LowerCase(Tok.Unit_);
        if UnitLow = 'px' then
          ALength := TCSSLength.Px(Tok.NumericVal)
        else if UnitLow = 'em' then
          ALength := TCSSLength.Em(Tok.NumericVal)
        else if UnitLow = 'rem' then
          ALength := TCSSLength.Rem(Tok.NumericVal)
        else if UnitLow = 'pt' then
          ALength := TCSSLength.Pt(Tok.NumericVal)
        else if UnitLow = 'vw' then
        begin
          ALength.Value := Tok.NumericVal;
          ALength.Unit_ := cuVw;
        end
        else if UnitLow = 'vh' then
        begin
          ALength.Value := Tok.NumericVal;
          ALength.Unit_ := cuVh;
        end
        else
          Exit;
        Result := True;
      end;
      cttPercentage:
      begin
        ALength := TCSSLength.Percent(Tok.NumericVal);
        Result := True;
      end;
      cttNumber:
      begin
        ALength := TCSSLength.None(Tok.NumericVal);
        Result := True;
      end;
      cttIdent:
      begin
        Result := TCSSLength.TryParse(Tok.Value, ALength);
      end;
    end;
  end;
end;

function ParseLengthFromNodes(const ANodes: TObjectList; out ALength: TCSSLength): Boolean;
var
  Filtered: TObjectList;
begin
  Result := False;
  if (ANodes = nil) or (ANodes.Count = 0) then
    Exit;
  Filtered := FilterWhitespaceNodes(ANodes);
  try
    if Filtered.Count = 1 then
      Result := ParseLengthFromNode(TCSSNode(Filtered[0]), ALength);
  finally
    Filtered := nil;
  end;
end;

function ParseBoxFromNodes(const ANodes: TObjectList; out ABox: TCSSBox): Boolean;
var
  Filtered: TObjectList;
  Lens    : array[0..3] of TCSSLength;
  I       : Int32;
begin
  Result := False;
  if (ANodes = nil) or (ANodes.Count = 0) then
    Exit;

  Filtered := FilterWhitespaceNodes(ANodes);
  try
    if not (Filtered.Count in [1, 2, 3, 4]) then
      Exit;

    for I := 0 to Filtered.Count - 1 do
    begin
      if not ParseLengthFromNode(TCSSNode(Filtered[I]), Lens[I]) then
        Exit;
    end;

    case Filtered.Count of
      1: // all 4 sides
        ABox := TCSSBox.All(Lens[0]);
      2: // top/bottom, right/left
        ABox := TCSSBox.Symmetric(Lens[0], Lens[1]);
      3: // top, right/left, bottom
        ABox := TCSSBox.TRBL(Lens[0], Lens[1], Lens[2], Lens[1]);
      4: // top, right, bottom, left
        ABox := TCSSBox.TRBL(Lens[0], Lens[1], Lens[2], Lens[3]);
    end;
    Result := True;
  finally
    Filtered := nil;
  end;
end;

function ParseBorderSideFromNodes(const ANodes: TObjectList; out ABorder: TCSSBorderSide): Boolean;
var
  Filtered: TObjectList;
  I       : Int32;
  Node    : TCSSNode;
  L       : TCSSLength;
  C       : TCSSColor;
  BS      : TCSSBorderStyle;
  HaveW   : Boolean;
  HaveS   : Boolean;
  HaveC   : Boolean;
  Tok     : TCSSToken;
begin
  Result := False;
  if (ANodes = nil) or (ANodes.Count = 0) then
    Exit;

  // Defaults for border
  ABorder.Width := TCSSLength.Px(3); // 'medium' standard default
  ABorder.Style := cbsNone;
  ABorder.Color := TCSSColor.Black();

  HaveW := False;
  HaveS := False;
  HaveC := False;

  Filtered := FilterWhitespaceNodes(ANodes);
  try
    if Filtered.Count > 3 then
      Exit;

    for I := 0 to Filtered.Count - 1 do
    begin
      Node := TCSSNode(Filtered[I]);
      // Try style keyword first if it's an ident
      if (not HaveS) and (Node.NodeType = cntPreservedToken) then
      begin
        Tok := TCSSPreservedToken(Node).Token;
        if (Tok.TokenType = cttIdent) and TryParseBorderStyle(Tok.Value, BS) then
        begin
          ABorder.Style := BS;
          HaveS := True;
          Continue;
        end;
      end;

      // Try width
      if (not HaveW) and ParseLengthFromNode(Node, L) then
      begin
        ABorder.Width := L;
        HaveW := True;
        Continue;
      end;

      // Try color
      if (not HaveC) and ParseColorFromNode(Node, C) then
      begin
        ABorder.Color := C;
        HaveC := True;
        Continue;
      end;

      // Also check standard width keywords: thin (1px), medium (3px), thick (5px)
      if (not HaveW) and (Node.NodeType = cntPreservedToken) then
      begin
        Tok := TCSSPreservedToken(Node).Token;
        if Tok.TokenType = cttIdent then
        begin
          if LowerCase(Tok.Value) = 'thin' then
          begin
            ABorder.Width := TCSSLength.Px(1);
            HaveW := True;
            Continue;
          end
          else if LowerCase(Tok.Value) = 'medium' then
          begin
            ABorder.Width := TCSSLength.Px(3);
            HaveW := True;
            Continue;
          end
          else if LowerCase(Tok.Value) = 'thick' then
          begin
            ABorder.Width := TCSSLength.Px(5);
            HaveW := True;
            Continue;
          end;
        end;
      end;

      // Unrecognized component
      Exit;
    end;

    // At least one component must be valid
    Result := HaveW or HaveS or HaveC;
  finally
    Filtered := nil;
  end;
end;

end.
