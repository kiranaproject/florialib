unit Floria.XML.Types;

// Floria.XML.Types
// ================
// Foundational types, constants, entities, and exception definitions for the
// Floria XML subsystem.


interface

uses
  SysUtils, Math;

type
  // ── Source Position Tracking ───────────────────────────────────────────────

  TXMLPosition = record
    Line   : Int32;
    Column : Int32;

    static function Create(const ALine, ACol: Int32): TXMLPosition;
    function ToString(): string;
  end;

  // ── Token Kinds ────────────────────────────────────────────────────────────

  TXMLTokenKind = (
    xtEOF,
    xtStartTag,                // <tag
    xtEndTag,                  // </tag>
    xtEmptyElementTag,         // <tag ... />
    xtText,                    // Character data between tags
    xtCData,                   // <![CDATA[ ... ]]>
    xtComment,                 // <!-- ... -->
    xtProcessingInstruction,   // <?target ... ?>
    xtDocType                  // <!DOCTYPE ... >
  );

  // ── DOM Node Kinds ─────────────────────────────────────────────────────────

  TXMLNodeType = (
    xntDocument,
    xntElement,
    xntText,
    xntCData,
    xntComment,
    xntProcessingInstruction,
    xntDocType
  );

  // ── Token Attribute Entry ──────────────────────────────────────────────────

  TXMLAttributeEntry = record
    Name  : string;
    Value : string;
  end;

  // ── XML Token Record ───────────────────────────────────────────────────────

  TXMLToken = record
    Kind       : TXMLTokenKind;
    Name       : string;      // Element tag name, PI target, or DocType name
    Value      : string;      // Text data, comment, CDATA, or PI data
    Position   : TXMLPosition;
    Attributes : array of TXMLAttributeEntry;

    static function Create(const AKind: TXMLTokenKind; const AName, AVal: string; const APos: TXMLPosition): TXMLToken;
    function AttributeCount(): Int32;
    function GetAttribute(const AName: string): string;
    function HasAttribute(const AName: string): Boolean;
    procedure AddAttribute(const AName, AVal: string);
  end;

  // ── Exception Type ─────────────────────────────────────────────────────────

  EXMLException = class(Exception)
  private
    FPosition: TXMLPosition;
  public
    constructor Create(const AMsg: string; const APos: TXMLPosition);
    property Position: TXMLPosition read FPosition;
  end;

// ── Entity Encoding & Decoding ──────────────────────────────────────────────

function XMLEncode(const S: string): string;
function XMLDecode(const S: string): string;

implementation

// ── TXMLPosition ────────────────────────────────────────────────────────────

function TXMLPosition.Create(const ALine, ACol: Int32): TXMLPosition;
begin
  Result.Line   := ALine;
  Result.Column := ACol;
end;

function TXMLPosition.ToString(): string;
begin
  Result := Format('(%d:%d)', [Line, Column]);
end;

// ── TXMLToken ───────────────────────────────────────────────────────────────

function TXMLToken.Create(const AKind: TXMLTokenKind; const AName, AVal: string; const APos: TXMLPosition): TXMLToken;
begin
  Result.Kind     := AKind;
  Result.Name     := AName;
  Result.Value    := AVal;
  Result.Position := APos;
  SetLength(Result.Attributes, 0);
end;

function TXMLToken.AttributeCount(): Int32;
begin
  Result := Length(Attributes);
end;

function TXMLToken.GetAttribute(const AName: string): string;
var
  I: Int32;
begin
  Result := '';
  for I := 0 to High(Attributes) do
  begin
    if SameText(Attributes[I].Name, AName) then
    begin
      Result := Attributes[I].Value;
      Exit;
    end;
  end;
end;

function TXMLToken.HasAttribute(const AName: string): Boolean;
var
  I: Int32;
begin
  Result := False;
  for I := 0 to High(Attributes) do
  begin
    if SameText(Attributes[I].Name, AName) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

procedure TXMLToken.AddAttribute(const AName, AVal: string);
var
  Len: Int32;
begin
  Len := Length(Attributes);
  SetLength(Attributes, Len + 1);
  Attributes[Len].Name  := AName;
  Attributes[Len].Value := AVal;
end;

// ── EXMLException ───────────────────────────────────────────────────────────

constructor EXMLException.Create(const AMsg: string; const APos: TXMLPosition);
begin
  inherited Create(Format('%s at line %d, col %d', [AMsg, APos.Line, APos.Column]));
  FPosition := APos;
end;

// ── Entity Encoding & Decoding ──────────────────────────────────────────────

function XMLEncode(const S: string): string;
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
      Ord(''''): Result := Result + '&apos;';
    else
      Result := Result + Chr(S[I]);
    end;
  end;
end;

function ParseHexChar(const C: Byte): Int32;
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

function XMLDecode(const S: string): string;
var
  I, J, Len, SemiPos: Int32;
  Entity: string;
  CodePoint, Nib: Int32;
begin
  Result := '';
  Len := Length(S);
  I := 0;
  while I < Len do
  begin
    if S[I] = Ord('&') then
    begin
      SemiPos := -1;
      for J := I + 1 to Min(I + 10, Len - 1) do
      begin
        if S[J] = Ord(';') then
        begin
          SemiPos := J;
          Break;
        end;
        if (S[J] = Ord(' ')) or (S[J] = 9) or (S[J] = 10) or (S[J] = 13) or (S[J] = Ord('<')) or (S[J] = Ord('&')) then
          Break;
      end;

      if SemiPos >= 0 then
      begin
        Entity := Copy(S, I + 1, SemiPos - I - 1);
        if Entity = 'amp' then
          Result := Result + '&'
        else if Entity = 'lt' then
          Result := Result + '<'
        else if Entity = 'gt' then
          Result := Result + '>'
        else if Entity = 'quot' then
          Result := Result + '"'
        else if Entity = 'apos' then
          Result := Result + ''''
        else if (Length(Entity) >= 2) and (Entity[0] = Ord('#')) then
        begin
          CodePoint := 0;
          if (Length(Entity) >= 3) and ((Entity[1] = Ord('x')) or (Entity[1] = Ord('X'))) then
          begin
            // Hex character reference: &#xHH;
            for J := 2 to Length(Entity) - 1 do
            begin
              Nib := ParseHexChar(Entity[J]);
              if Nib < 0 then
              begin
                CodePoint := -1;
                Break;
              end;
              CodePoint := (CodePoint shl 4) or Nib;
            end;
          end
          else
          begin
            // Decimal character reference: &#NNN;
            for J := 1 to Length(Entity) - 1 do
            begin
              if (Entity[J] >= Ord('0')) and (Entity[J] <= Ord('9')) then
                CodePoint := CodePoint * 10 + (Entity[J] - Ord('0'))
              else
              begin
                CodePoint := -1;
                Break;
              end;
            end;
          end;

          if (CodePoint > 0) and (CodePoint <= 127) then
            Result := Result + Chr(CodePoint)
          else if (CodePoint > 127) and (CodePoint <= $7FF) then
          begin
            Result := Result + Chr($C0 or (CodePoint shr 6));
            Result := Result + Chr($80 or (CodePoint and $3F));
          end
          else if (CodePoint > $7FF) and (CodePoint <= $FFFF) then
          begin
            Result := Result + Chr($E0 or (CodePoint shr 12));
            Result := Result + Chr($80 or ((CodePoint shr 6) and $3F));
            Result := Result + Chr($80 or (CodePoint and $3F));
          end
          else if (CodePoint > $FFFF) and (CodePoint <= $10FFFF) then
          begin
            Result := Result + Chr($F0 or (CodePoint shr 18));
            Result := Result + Chr($80 or ((CodePoint shr 12) and $3F));
            Result := Result + Chr($80 or ((CodePoint shr 6) and $3F));
            Result := Result + Chr($80 or (CodePoint and $3F));
          end
          else
            Result := Result + Copy(S, I, SemiPos - I + 1);
        end
        else
          Result := Result + Copy(S, I, SemiPos - I + 1);

        I := SemiPos + 1;
        Continue;
      end;
    end;

    Result := Result + Chr(S[I]);
    Inc(I);
  end;
end;

end.
