unit Floria.HTML.Types;

// Floria.HTML.Types
// =================
// Foundational types, constants, token definitions, entity encoders/decoders,
// and exception classes for the Floria HTML subsystem.


interface

uses
  SysUtils, Math;

type
  // ── Source Position Tracking ───────────────────────────────────────────────

  THTMLPosition = record
    Line   : Int32;
    Column : Int32;

    static function Create(const ALine, ACol: Int32): THTMLPosition;
    function ToString(): string;
  end;

  // ── Token Kinds ────────────────────────────────────────────────────────────

  THTMLTokenKind = (
    htEOF,
    htDocType,          // <!DOCTYPE ...>
    htStartTag,         // <tag ...>
    htEndTag,           // </tag>
    htSelfClosingTag,   // <tag ... />
    htText,             // Character data between tags
    htComment,          // <!-- ... -->
    htRawText           // Unparsed text inside <script>, <style>, <textarea>, <title>
  );

  // ── Token Attribute Entry ──────────────────────────────────────────────────

  THTMLAttributeEntry = record
    Name  : string; // Lowercase attribute name
    Value : string;
  end;

  // ── HTML Token Record ──────────────────────────────────────────────────────

  THTMLToken = record
    Kind       : THTMLTokenKind;
    Name       : string; // Lowercase element tag name or doctype name
    Value      : string; // Text, comment, or raw text data
    Position   : THTMLPosition;
    Attributes : array of THTMLAttributeEntry;

    static function Create(const AKind: THTMLTokenKind; const AName, AVal: string; const APos: THTMLPosition): THTMLToken;
    function AttributeCount(): Int32;
    function GetAttribute(const AName: string): string;
    function HasAttribute(const AName: string): Boolean;
    procedure AddAttribute(const AName, AVal: string);
  end;

  // ── Exception Type ─────────────────────────────────────────────────────────

  EHTMLException = class(Exception)
  private
    FPosition: THTMLPosition;
  public
    constructor Create(const AMsg: string; const APos: THTMLPosition);
    property Position: THTMLPosition read FPosition;
  end;

// ── Element Classification Helpers ──────────────────────────────────────────

function IsHTMLVoidElement(const ATag: string): Boolean;
function IsHTMLRawTextElement(const ATag: string): Boolean;
function IsHTMLBlockElement(const ATag: string): Boolean;
function CanPElementContain(const ATag: string): Boolean;

// ── Entity Encoding & Decoding ──────────────────────────────────────────────

function HTMLEncode(const S: string): string;
function HTMLDecode(const S: string): string;
function CodePointToUTF8(const ACode: UInt32): string;

implementation

// ── THTMLPosition ────────────────────────────────────────────────────────────

function THTMLPosition.Create(const ALine, ACol: Int32): THTMLPosition;
begin
  Result.Line   := ALine;
  Result.Column := ACol;
end;

function THTMLPosition.ToString(): string;
begin
  Result := Format('(%d:%d)', [Line, Column]);
end;

// ── THTMLToken ───────────────────────────────────────────────────────────────

function THTMLToken.Create(const AKind: THTMLTokenKind; const AName, AVal: string; const APos: THTMLPosition): THTMLToken;
begin
  Result.Kind     := AKind;
  Result.Name     := LowerCase(AName);
  Result.Value    := AVal;
  Result.Position := APos;
  SetLength(Result.Attributes, 0);
end;

function THTMLToken.AttributeCount(): Int32;
begin
  Result := Length(Attributes);
end;

function THTMLToken.GetAttribute(const AName: string): string;
var
  I: Int32;
  lowName: string;
begin
  Result := '';
  lowName := LowerCase(AName);
  for I := 0 to High(Attributes) do
  begin
    if Attributes[I].Name = lowName then
    begin
      Result := Attributes[I].Value;
      Exit;
    end;
  end;
end;

function THTMLToken.HasAttribute(const AName: string): Boolean;
var
  I: Int32;
  lowName: string;
begin
  Result := False;
  lowName := LowerCase(AName);
  for I := 0 to High(Attributes) do
  begin
    if Attributes[I].Name = lowName then
      Exit(True);
  end;
end;

procedure THTMLToken.AddAttribute(const AName, AVal: string);
var
  N: Int32;
begin
  N := Length(Attributes);
  SetLength(Attributes, N + 1);
  Attributes[N].Name  := LowerCase(AName);
  Attributes[N].Value := AVal;
end;

// ── EHTMLException ──────────────────────────────────────────────────────────

constructor EHTMLException.Create(const AMsg: string; const APos: THTMLPosition);
begin
  inherited Create(Format('%s at %s', [AMsg, APos.ToString()]));
  FPosition := APos;
end;

// ── Element Classification Helpers ──────────────────────────────────────────

function IsHTMLVoidElement(const ATag: string): Boolean;
var
  T: string;
begin
  T := LowerCase(ATag);
  Result := (T = 'area') or (T = 'base') or (T = 'br') or (T = 'col') or
            (T = 'embed') or (T = 'hr') or (T = 'img') or (T = 'input') or
            (T = 'link') or (T = 'meta') or (T = 'param') or (T = 'source') or
            (T = 'track') or (T = 'wbr');
end;

function IsHTMLRawTextElement(const ATag: string): Boolean;
var
  T: string;
begin
  T := LowerCase(ATag);
  Result := (T = 'script') or (T = 'style') or (T = 'textarea') or (T = 'title');
end;

function IsHTMLBlockElement(const ATag: string): Boolean;
var
  T: string;
begin
  T := LowerCase(ATag);
  Result := (T = 'address') or (T = 'article') or (T = 'aside') or (T = 'blockquote') or
            (T = 'details') or (T = 'dialog') or (T = 'div') or (T = 'dl') or
            (T = 'fieldset') or (T = 'figcaption') or (T = 'figure') or (T = 'footer') or
            (T = 'form') or (T = 'h1') or (T = 'h2') or (T = 'h3') or (T = 'h4') or
            (T = 'h5') or (T = 'h6') or (T = 'header') or (T = 'hgroup') or (T = 'hr') or
            (T = 'main') or (T = 'menu') or (T = 'nav') or (T = 'ol') or (T = 'p') or
            (T = 'pre') or (T = 'section') or (T = 'table') or (T = 'ul');
end;

function CanPElementContain(const ATag: string): Boolean;
begin
  // A <p> element is auto-closed if any block-level element is encountered
  Result := not IsHTMLBlockElement(ATag);
end;

// ── Unicode to UTF-8 Helper ─────────────────────────────────────────────────

function CodePointToUTF8(const ACode: UInt32): string;
begin
  if ACode <= $7F then
    Result := Chr(ACode)
  else if ACode <= $7FF then
    Result := Chr($C0 or (ACode shr 6)) + Chr($80 or (ACode and $3F))
  else if ACode <= $FFFF then
    Result := Chr($E0 or (ACode shr 12)) + Chr($80 or ((ACode shr 6) and $3F)) + Chr($80 or (ACode and $3F))
  else if ACode <= $10FFFF then
    Result := Chr($F0 or (ACode shr 18)) + Chr($80 or ((ACode shr 12) and $3F)) + Chr($80 or ((ACode shr 6) and $3F)) + Chr($80 or (ACode and $3F))
  else
    Result := '';
end;

// ── Entity Encoding & Decoding ──────────────────────────────────────────────

function HTMLEncode(const S: string): string;
var
  I: Int32;
begin
  Result := '';
  for I := 0 to Length(S) - 1 do
  begin
    case S[I] of
      Ord('&'):  Result := Result + '&amp;';
      Ord('<'):  Result := Result + '&lt;';
      Ord('>'):  Result := Result + '&gt;';
      Ord('"'):  Result := Result + '&quot;';
      Ord(''''): Result := Result + '&#39;';
    else
      Result := Result + Chr(S[I]);
    end;
  end;
end;

function HTMLDecode(const S: string): string;
var
  I, J, Len, Semi: Int32;
  Entity: string;
  Code: UInt32;
  Ok: Boolean;
  B: Byte;
begin
  Result := '';
  Len := Length(S);
  I := 0;
  while I < Len do
  begin
    if S[I] = Ord('&') then
    begin
      Semi := I + 1;
      while (Semi < Len) and (Semi <= I + 12) and (S[Semi] <> Ord(';')) and (S[Semi] <> Ord('&')) and (S[Semi] <> Ord('<')) and (S[Semi] > Ord(' ')) do
        Inc(Semi);

      if (Semi < Len) and (S[Semi] = Ord(';')) then
      begin
        Entity := Copy(S, I + 1, Semi - I - 1);

        if (Length(Entity) > 1) and (Entity[0] = Ord('#')) then
        begin
          // Numeric character reference
          Code := 0;
          Ok := True;
          if (Length(Entity) > 2) and ((Entity[1] = Ord('x')) or (Entity[1] = Ord('X'))) then
          begin
            // Hexadecimal &#x...;
            for J := 2 to Length(Entity) - 1 do
            begin
              B := Entity[J];
              if (B >= Ord('0')) and (B <= Ord('9')) then
                Code := (Code shl 4) or UInt32(B - Ord('0'))
              else if (B >= Ord('a')) and (B <= Ord('f')) then
                Code := (Code shl 4) or UInt32(B - Ord('a') + 10)
              else if (B >= Ord('A')) and (B <= Ord('F')) then
                Code := (Code shl 4) or UInt32(B - Ord('A') + 10)
              else
              begin
                Ok := False;
                Break;
              end;
            end;
          end
          else
          begin
            // Decimal &#...;
            for J := 1 to Length(Entity) - 1 do
            begin
              B := Entity[J];
              if (B >= Ord('0')) and (B <= Ord('9')) then
                Code := Code * 10 + UInt32(B - Ord('0'))
              else
              begin
                Ok := False;
                Break;
              end;
            end;
          end;

          if Ok and (Code > 0) then
            Result := Result + CodePointToUTF8(Code)
          else
            Result := Result + '&' + Entity + ';';
        end
        else
        begin
          // Named HTML entities
          if Entity = 'amp' then Result := Result + '&'
          else if Entity = 'lt' then Result := Result + '<'
          else if Entity = 'gt' then Result := Result + '>'
          else if Entity = 'quot' then Result := Result + '"'
          else if Entity = 'apos' then Result := Result + ''''
          else if Entity = 'nbsp' then Result := Result + Chr(194) + Chr(160)   // UTF-8 non-breaking space
          else if Entity = 'copy' then Result := Result + Chr(194) + Chr(169)   // ©
          else if Entity = 'reg' then Result := Result + Chr(194) + Chr(174)    // ®
          else if Entity = 'trade' then Result := Result + Chr(226) + Chr(132) + Chr(162) // ™
          else if Entity = 'mdash' then Result := Result + Chr(226) + Chr(128) + Chr(148) // —
          else if Entity = 'ndash' then Result := Result + Chr(226) + Chr(128) + Chr(147) // –
          else if Entity = 'bull' then Result := Result + Chr(226) + Chr(128) + Chr(162)  // •
          else if Entity = 'hellip' then Result := Result + Chr(226) + Chr(128) + Chr(166) // …
          else if Entity = 'euro' then Result := Result + Chr(226) + Chr(130) + Chr(172)  // €
          else if Entity = 'pound' then Result := Result + Chr(194) + Chr(163)  // £
          else if Entity = 'yen' then Result := Result + Chr(194) + Chr(165)    // ¥
          else if Entity = 'cent' then Result := Result + Chr(194) + Chr(162)   // ¢
          else if Entity = 'deg' then Result := Result + Chr(194) + Chr(176)    // °
          else if Entity = 'plusmn' then Result := Result + Chr(194) + Chr(177) // ±
          else if Entity = 'times' then Result := Result + Chr(194) + Chr(215)  // ×
          else if Entity = 'divide' then Result := Result + Chr(194) + Chr(247) // ÷
          else if Entity = 'laquo' then Result := Result + Chr(194) + Chr(171)  // «
          else if Entity = 'raquo' then Result := Result + Chr(194) + Chr(187)  // »
          else if Entity = 'check' then Result := Result + Chr(226) + Chr(156) + Chr(147) // ✓
          else if Entity = 'hearts' then Result := Result + Chr(226) + Chr(153) + Chr(165) // ♥
          else if Entity = 'diams' then Result := Result + Chr(226) + Chr(153) + Chr(166)  // ♦
          else if Entity = 'clubs' then Result := Result + Chr(226) + Chr(153) + Chr(163)  // ♣
          else if Entity = 'spades' then Result := Result + Chr(226) + Chr(153) + Chr(160) // ♠
          else
            Result := Result + '&' + Entity + ';';
        end;

        I := Semi + 1;
        Continue;
      end;
    end;

    Result := Result + Chr(S[I]);
    Inc(I);
  end;
end;

end.
