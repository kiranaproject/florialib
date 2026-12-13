unit Floria.HTML.Tokenizer;

// Floria.HTML.Tokenizer
// =====================
// High-performance streaming HTML5 tokenizer for the Floria HTML subsystem.
//
// Tokenizes raw HTML text or streams into THTMLToken records:
//   - DOCTYPE declarations: <!DOCTYPE html ...>
//   - Start, end, and self-closing tags: <tag ...>, </tag>, <tag ... />
//   - HTML attributes: quoted (double/single), unquoted, and boolean valueless
//   - Character data: text between tags with entity reference resolution (&amp;, etc.)
//   - Raw text: verbatim data inside <script>, <style>, <textarea>, <title>
//   - Comments: <!-- ... --> blocks
//   - Position tracking: 1-indexed Line and Column


interface

uses
  SysUtils, Streams,
  Floria.HTML.Types;

type
  THTMLTokenizer = class(TObject)
  private
    FSource     : string;
    FPos        : Int32;
    FLen        : Int32;
    FLine       : Int32;
    FCol        : Int32;
    FRawTextTag : string;

    function PeekChar(): Byte;
    function PeekAheadChar(const AOffset: Int32): Byte;
    function NextChar(): Byte;
    function MatchString(const S: string): Boolean;
    function MatchCaseInsensitive(const S: string): Boolean;
    function ReadUntil(const APattern: string): string;
    function ReadName(): string;
    procedure SkipWhitespace();
    procedure ParseAttributes(var AToken: THTMLToken);
    procedure ParseDocType(var AToken: THTMLToken);
    function ReadRawTextContent(const ATagName: string): string;
  public
    constructor Create(const ASource: string); overload;
    constructor Create(const AStream: TInputStream); overload;

    function IsEOF(): Boolean;
    function CurrentPosition(): THTMLPosition;
    function NextToken(): THTMLToken;
    procedure SwitchToRawText(const ATagName: string);
  end;

implementation

constructor THTMLTokenizer.Create(const ASource: string);
begin
  inherited Create();
  FSource     := ASource;
  FLen        := Length(FSource);
  FPos        := 0;
  FLine       := 1;
  FCol        := 1;
  FRawTextTag := '';
end;

constructor THTMLTokenizer.Create(const AStream: TInputStream);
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
  FLen        := Length(FSource);
  FPos        := 0;
  FLine       := 1;
  FCol        := 1;
  FRawTextTag := '';
end;

function THTMLTokenizer.IsEOF(): Boolean;
begin
  Result := FPos >= FLen;
end;

function THTMLTokenizer.CurrentPosition(): THTMLPosition;
begin
  Result := THTMLPosition.Create(FLine, FCol);
end;

function THTMLTokenizer.PeekChar(): Byte;
begin
  if FPos < FLen then
    Result := FSource[FPos]
  else
    Result := 0;
end;

function THTMLTokenizer.PeekAheadChar(const AOffset: Int32): Byte;
var
  target: Int32;
begin
  target := FPos + AOffset;
  if (target >= 0) and (target < FLen) then
    Result := FSource[target]
  else
    Result := 0;
end;

function THTMLTokenizer.NextChar(): Byte;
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

function THTMLTokenizer.MatchString(const S: string): Boolean;
var
  SLen: Int32;
begin
  SLen := Length(S);
  if (SLen = 0) or (FPos + SLen > FLen) then
  begin
    Result := False;
    Exit;
  end;
  Result := Copy(FSource, FPos, SLen) = S;
end;

function THTMLTokenizer.MatchCaseInsensitive(const S: string): Boolean;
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

procedure THTMLTokenizer.SkipWhitespace();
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

function THTMLTokenizer.ReadUntil(const APattern: string): string;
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

function THTMLTokenizer.ReadName(): string;
var
  C: Byte;
begin
  Result := '';
  if IsEOF() then Exit;
  C := PeekChar();
  if not (((C >= Ord('a')) and (C <= Ord('z'))) or
          ((C >= Ord('A')) and (C <= Ord('Z'))) or
          (C = Ord('_')) or (C = Ord(':')) or (C = Ord('-')) or (C >= $80)) then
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

procedure THTMLTokenizer.ParseAttributes(var AToken: THTMLToken);
var
  C, Quote: Byte;
  AttrName, AttrVal, RawVal: string;
begin
  while not IsEOF() do
  begin
    SkipWhitespace();
    C := PeekChar();
    if (C = Ord('>')) or (C = Ord('/')) or (C = 0) then
      Break;

    AttrName := ReadName();
    if AttrName = '' then
    begin
      // Skip unexpected character if any
      NextChar();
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
        AttrVal := HTMLDecode(RawVal);
      end
      else
      begin
        // Unquoted attribute value
        RawVal := '';
        while not IsEOF() do
        begin
          C := PeekChar();
          if (C = Ord(' ')) or (C = 9) or (C = 10) or (C = 13) or (C = Ord('>')) or (C = Ord('/')) or (C = 0) then
            Break;
          RawVal := RawVal + Chr(NextChar());
        end;
        AttrVal := HTMLDecode(RawVal);
      end;
    end
    else
    begin
      // Valueless boolean attribute (e.g. <input disabled>)
      AttrVal := '';
    end;

    AToken.AddAttribute(AttrName, AttrVal);
  end;
end;

procedure THTMLTokenizer.ParseDocType(var AToken: THTMLToken);
var
  C, Quote: Byte;
  Body: string;
begin
  Body := AToken.Name;
  Quote := 0;

  while not IsEOF() do
  begin
    C := NextChar();
    if Quote <> 0 then
    begin
      if C = Quote then
        Quote := 0;
    end
    else if (C = Ord('"')) or (C = Ord('''')) then
    begin
      Quote := C;
    end
    else if C = Ord('>') then
      Break;

    Body := Body + Chr(C);
  end;

  AToken.Value := Trim(Body);
end;

function THTMLTokenizer.ReadRawTextContent(const ATagName: string): string;
var
  StartPos: Int32;
  Target: string;
  TargetLen: Int32;
  C: Byte;
begin
  Result := '';
  Target := '</' + LowerCase(ATagName);
  TargetLen := Length(Target);
  StartPos := FPos;

  while not IsEOF() do
  begin
    if (FPos + TargetLen <= FLen) and SameText(Copy(FSource, FPos, TargetLen), Target) then
    begin
      if FPos + TargetLen < FLen then
        C := FSource[FPos + TargetLen]
      else
        C := 0;

      if (C = Ord('>')) or (C = Ord('/')) or (C = Ord(' ')) or (C = 9) or (C = 10) or (C = 13) or (C = 0) then
      begin
        Result := Copy(FSource, StartPos, FPos - StartPos);
        FRawTextTag := '';
        Exit;
      end;
    end;

    NextChar();
  end;

  Result := Copy(FSource, StartPos, FLen - StartPos);
  FRawTextTag := '';
end;

procedure THTMLTokenizer.SwitchToRawText(const ATagName: string);
begin
  FRawTextTag := LowerCase(ATagName);
end;

function THTMLTokenizer.NextToken(): THTMLToken;
var
  StartPos: THTMLPosition;
  C, NextC: Byte;
  RawText, Content, TargetName: string;
begin
  if IsEOF() then
  begin
    Result := THTMLToken.Create(htEOF, '', '', CurrentPosition());
    Exit;
  end;

  StartPos := CurrentPosition();

  // 1. If currently in raw text mode (<script>, <style>, etc.), read raw content
  if FRawTextTag <> '' then
  begin
    TargetName := FRawTextTag;
    RawText := ReadRawTextContent(FRawTextTag);
    Result := THTMLToken.Create(htRawText, TargetName, RawText, StartPos);
    Exit;
  end;

  // 2. Check if next character is '<' and followed by markup indicator
  if PeekChar() = Ord('<') then
  begin
    NextC := PeekAheadChar(1);
    if ((NextC >= Ord('a')) and (NextC <= Ord('z'))) or
       ((NextC >= Ord('A')) and (NextC <= Ord('Z'))) or
       (NextC = Ord('/')) or (NextC = Ord('!')) or (NextC = Ord('?')) then
    begin
      NextChar(); // consume '<'

      // A. Comment, CDATA, DOCTYPE: <! ...
      if PeekChar() = Ord('!') then
      begin
        NextChar(); // consume '!'

        if MatchString('--') then
        begin
          // Comment: <!-- ... -->
          NextChar(); NextChar(); // consume '--'
          Content := ReadUntil('-->');
          Result := THTMLToken.Create(htComment, '', Content, StartPos);
          Exit;
        end
        else if MatchCaseInsensitive('DOCTYPE') then
        begin
          // DOCTYPE: <!DOCTYPE ...>
          ReadName(); // consume DOCTYPE
          SkipWhitespace();
          TargetName := ReadName();
          Result := THTMLToken.Create(htDocType, TargetName, '', StartPos);
          ParseDocType(Result);
          Exit;
        end
        else if MatchString('[CDATA[') then
        begin
          // CDATA: <![CDATA[ ... ]]>
          FPos := FPos + 7; // consume '[CDATA['
          Inc(FCol, 7);
          Content := ReadUntil(']]>');
          Result := THTMLToken.Create(htText, '', Content, StartPos);
          Exit;
        end;
      end;

      // B. Processing Instruction / XML Prolog: <? ... ?>
      if PeekChar() = Ord('?') then
      begin
        NextChar(); // consume '?'
        Content := ReadUntil('?>');
        Result := THTMLToken.Create(htComment, 'xml-pi', Content, StartPos);
        Exit;
      end;

      // C. End Tag: </tag ... >
      if PeekChar() = Ord('/') then
      begin
        NextChar(); // consume '/'
        SkipWhitespace();
        TargetName := ReadName();
        SkipWhitespace();
        if PeekChar() = Ord('>') then
          NextChar(); // consume '>'
        Result := THTMLToken.Create(htEndTag, TargetName, '', StartPos);
        Exit;
      end;

      // D. Start Tag or Self-Closing Tag: <tag ... > or <tag ... />
      TargetName := ReadName();
      Result := THTMLToken.Create(htStartTag, TargetName, '', StartPos);
      ParseAttributes(Result);

      SkipWhitespace();
      if PeekChar() = Ord('/') then
      begin
        NextChar(); // consume '/'
        SkipWhitespace();
        if PeekChar() = Ord('>') then
          NextChar(); // consume '>'
        Result.Kind := htSelfClosingTag;
      end
      else if PeekChar() = Ord('>') then
      begin
        NextChar(); // consume '>'
        Result.Kind := htStartTag;
      end;

      Exit;
    end;
  end;

  // 3. Otherwise, it is character data (text content)
  RawText := '';
  while not IsEOF() do
  begin
    C := PeekChar();
    if C = Ord('<') then
    begin
      NextC := PeekAheadChar(1);
      if ((NextC >= Ord('a')) and (NextC <= Ord('z'))) or
         ((NextC >= Ord('A')) and (NextC <= Ord('Z'))) or
         (NextC = Ord('/')) or (NextC = Ord('!')) or (NextC = Ord('?')) then
        Break;
    end;
    RawText := RawText + Chr(NextChar());
  end;

  Result := THTMLToken.Create(htText, '', HTMLDecode(RawText), StartPos);
end;

end.
