unit Floria.XML.Tokenizer;

// Floria.XML.Tokenizer
// ====================
// Fast, streaming XML 1.0 tokenizer for the Floria XML subsystem.
//
// Tokenizes raw XML text or streams into TXMLToken records:
//   - Elements: opening, closing, and self-closing tags with parsed attributes
//   - Text: character data with decoded entity references
//   - CDATA: unescaped raw character blocks
//   - Comments: <!-- ... --> blocks
//   - Processing Instructions: <?target data?> directives
//   - DOCTYPE: <!DOCTYPE ...> declarations


interface

uses
  SysUtils, Streams,
  Floria.XML.Types;

type
  TXMLTokenizer = class(TObject)
  private
    FSource : string;
    FPos    : Int32;
    FLen    : Int32;
    FLine   : Int32;
    FCol    : Int32;

    function PeekChar(): Byte;
    function NextChar(): Byte;
    function MatchString(const S: string): Boolean;
    function ReadUntil(const APattern: string): string;
    function ReadName(): string;
    procedure SkipWhitespace();
    procedure ParseAttributes(var AToken: TXMLToken);
    procedure ParseDocType(var AToken: TXMLToken);
  public
    constructor Create(const ASource: string); overload;
    constructor Create(const AStream: TInputStream); overload;

    function IsEOF(): Boolean;
    function CurrentPosition(): TXMLPosition;
    function NextToken(): TXMLToken;
  end;

implementation

constructor TXMLTokenizer.Create(const ASource: string);
begin
  inherited Create();
  FSource := ASource;
  FLen    := Length(FSource);
  FPos    := 0;
  FLine   := 1;
  FCol    := 1;
end;

constructor TXMLTokenizer.Create(const AStream: TInputStream);
var
  MO: TMemoryOutputStream;
  Buf: array[0..4095] of Byte;
  N: Int;
begin
  inherited Create();
  FSource := '';
  if AStream <> nil then
  begin
    MO := TMemoryOutputStream.Create();
    try
      while True do
      begin
        N := AStream.Read(@Buf[0], SizeOf(Buf));
        if N <= 0 then Break;
        MO.Write(@Buf[0], N);
      end;
      FSource := MO.ToString();
    finally
      MO := nil;
    end;
  end;
  FLen  := Length(FSource);
  FPos  := 0;
  FLine := 1;
  FCol  := 1;
end;

function TXMLTokenizer.IsEOF(): Boolean;
begin
  Result := FPos >= FLen;
end;

function TXMLTokenizer.CurrentPosition(): TXMLPosition;
begin
  Result := TXMLPosition.Create(FLine, FCol);
end;

function TXMLTokenizer.PeekChar(): Byte;
begin
  if FPos < FLen then
    Result := FSource[FPos]
  else
    Result := 0;
end;

function TXMLTokenizer.NextChar(): Byte;
begin
  if FPos < FLen then
  begin
    Result := FSource[FPos];
    Inc(FPos);
    if Result = 10 then
    begin
      Inc(FLine);
      FCol := 1;
    end
    else
      Inc(FCol);
  end
  else
    Result := 0;
end;

function TXMLTokenizer.MatchString(const S: string): Boolean;
var
  SLen: Int32;
begin
  SLen := Length(S);
  if (SLen = 0) or (FPos + SLen > FLen) then
  begin
    Result := False;
    Exit;
  end;
  Result := SameText(Copy(FSource, FPos, SLen), S);
end;

procedure TXMLTokenizer.SkipWhitespace();
var
  C: Byte;
begin
  while not IsEOF() do
  begin
    C := PeekChar();
    if (C = Ord(' ')) or (C = 9) or (C = 10) or (C = 13) then
      NextChar()
    else
      Break;
  end;
end;

function TXMLTokenizer.ReadUntil(const APattern: string): string;
var
  PatLen: Int32;
  StartPos: Int32;
begin
  Result := '';
  PatLen := Length(APattern);
  if PatLen = 0 then Exit;

  StartPos := FPos;
  while not IsEOF() do
  begin
    if (FPos + PatLen <= FLen) and (Copy(FSource, FPos, PatLen) = APattern) then
    begin
      Result := Copy(FSource, StartPos, FPos - StartPos);
      // Advance past pattern
      while PatLen > 0 do
      begin
        NextChar();
        Dec(PatLen);
      end;
      Exit;
    end;
    NextChar();
  end;

  Result := Copy(FSource, StartPos, FLen - StartPos);
end;

function TXMLTokenizer.ReadName(): string;
var
  C: Byte;
begin
  Result := '';
  if IsEOF() then Exit;
  C := PeekChar();
  if not (((C >= Ord('a')) and (C <= Ord('z'))) or
          ((C >= Ord('A')) and (C <= Ord('Z'))) or
          (C = Ord('_')) or (C = Ord(':')) or (C >= $80)) then
    Exit;

  Result := Result + Chr(NextChar());
  while not IsEOF() do
  begin
    C := PeekChar();
    if ((C >= Ord('a')) and (C <= Ord('z'))) or
       ((C >= Ord('A')) and (C <= Ord('Z'))) or
       ((C >= Ord('0')) and (C <= Ord('9'))) or
       (C = Ord('_')) or (C = Ord('-')) or (C = Ord(':')) or (C = Ord('.')) or (C >= $80) then
      Result := Result + Chr(NextChar())
    else
      Break;
  end;
end;

procedure TXMLTokenizer.ParseAttributes(var AToken: TXMLToken);
var
  C, Quote: Byte;
  AttrName, AttrVal, RawVal: string;
begin
  while not IsEOF() do
  begin
    SkipWhitespace();
    C := PeekChar();
    if (C = Ord('>')) or (C = Ord('/')) or (C = Ord('?')) or (C = 0) then
      Break;

    AttrName := ReadName();
    if AttrName = '' then
    begin
      NextChar(); // skip unexpected character
      Continue;
    end;

    SkipWhitespace();
    AttrVal := '';

    if PeekChar() = Ord('=') then
    begin
      NextChar(); // consume '='
      SkipWhitespace();
      Quote := PeekChar();

      if (Quote = Ord('"')) or (Quote = Ord('''')) then
      begin
        NextChar(); // consume quote
        RawVal := '';
        while not IsEOF() do
        begin
          C := NextChar();
          if C = Quote then
            Break;
          RawVal := RawVal + Chr(C);
        end;
        AttrVal := XMLDecode(RawVal);
      end
      else
      begin
        // Unquoted attribute value
        RawVal := '';
        while not IsEOF() do
        begin
          C := PeekChar();
          if (C = Ord(' ')) or (C = 9) or (C = 10) or (C = 13) or (C = Ord('>')) or (C = Ord('/')) then
            Break;
          RawVal := RawVal + Chr(NextChar());
        end;
        AttrVal := XMLDecode(RawVal);
      end;
    end;

    AToken.AddAttribute(AttrName, AttrVal);
  end;
end;

procedure TXMLTokenizer.ParseDocType(var AToken: TXMLToken);
var
  C: Byte;
  BracketDepth: Int32;
  Body: string;
begin
  Body := '';
  BracketDepth := 0;

  while not IsEOF() do
  begin
    C := NextChar();
    if C = Ord('[') then
      Inc(BracketDepth)
    else if C = Ord(']') then
    begin
      if BracketDepth > 0 then
        Dec(BracketDepth);
    end
    else if (C = Ord('>')) and (BracketDepth = 0) then
      Break;
    Body := Body + Chr(C);
  end;

  AToken.Value := Trim(Body);
end;

function TXMLTokenizer.NextToken(): TXMLToken;
var
  StartPos: TXMLPosition;
  C: Byte;
  RawText, Content: string;
  TargetName: string;
begin
  if IsEOF() then
  begin
    Result := TXMLToken.Create(xtEOF, '', '', CurrentPosition());
    Exit;
  end;

  StartPos := CurrentPosition();

  // If next character is '<', it's a markup tag, PI, comment, CDATA, or DOCTYPE
  if PeekChar() = Ord('<') then
  begin
    NextChar(); // consume '<'

    // 1. Processing Instruction: <?target ... ?>
    if PeekChar() = Ord('?') then
    begin
      NextChar(); // consume '?'
      TargetName := ReadName();
      Content := ReadUntil('?>');
      Result := TXMLToken.Create(xtProcessingInstruction, TargetName, Trim(Content), StartPos);
      Exit;
    end;

    // 2. Comments, CDATA, DOCTYPE: <! ...
    if PeekChar() = Ord('!') then
    begin
      NextChar(); // consume '!'

      if MatchString('--') then
      begin
        // Comment: <!-- ... -->
        NextChar(); NextChar(); // consume '--'
        Content := ReadUntil('-->');
        Result := TXMLToken.Create(xtComment, '', Content, StartPos);
        Exit;
      end
      else if MatchString('[CDATA[') then
      begin
        // CDATA: <![CDATA[ ... ]]>
        FPos := FPos + 7; // consume '[CDATA['
        Inc(FCol, 7);
        Content := ReadUntil(']]>');
        Result := TXMLToken.Create(xtCData, '', Content, StartPos);
        Exit;
      end
      else if MatchString('DOCTYPE') or MatchString('doctype') then
      begin
        // DOCTYPE: <!DOCTYPE ...>
        ReadName(); // consume DOCTYPE
        SkipWhitespace();
        TargetName := ReadName();
        Result := TXMLToken.Create(xtDocType, TargetName, '', StartPos);
        ParseDocType(Result);
        Exit;
      end;
    end;

    // 3. End Tag: </tag>
    if PeekChar() = Ord('/') then
    begin
      NextChar(); // consume '/'
      SkipWhitespace();
      TargetName := ReadName();
      SkipWhitespace();
      if PeekChar() = Ord('>') then
        NextChar(); // consume '>'
      Result := TXMLToken.Create(xtEndTag, TargetName, '', StartPos);
      Exit;
    end;

    // 4. Start Tag or Empty Element Tag: <tag ... > or <tag ... />
    TargetName := ReadName();
    Result := TXMLToken.Create(xtStartTag, TargetName, '', StartPos);
    ParseAttributes(Result);

    SkipWhitespace();
    if PeekChar() = Ord('/') then
    begin
      NextChar(); // consume '/'
      if PeekChar() = Ord('>') then
        NextChar(); // consume '>'
      Result.Kind := xtEmptyElementTag;
    end
    else if PeekChar() = Ord('>') then
    begin
      NextChar(); // consume '>'
      Result.Kind := xtStartTag;
    end;

    Exit;
  end;

  // Otherwise, it's character data / text content
  RawText := '';
  while not IsEOF() do
  begin
    C := PeekChar();
    if C = Ord('<') then
      Break;
    RawText := RawText + Chr(NextChar());
  end;

  Result := TXMLToken.Create(xtText, '', XMLDecode(RawText), StartPos);
end;

end.
