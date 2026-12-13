unit Floria.XML.Parser;

// Floria.XML.Parser
// =================
// High-level XML document parser building DOM tree representations from text,
// streams, or files.
//
// Features:
//   - Well-formedness validation and hierarchy construction
//   - Auto-closing empty elements (<tag ... />)
//   - Prolog extraction (<?xml version="..." encoding="..."?>)
//   - Entity resolution in character data and attributes
//   - DOCTYPE and CDATA block attachment
//   - Static convenience methods: ParseString, ParseFile, ParseStream


interface

uses
  SysUtils, Streams, Contnrs,
  Floria.XML.Types, Floria.XML.DOM, Floria.XML.Tokenizer;

type
  TXMLParser = class(TObject)
  private
    FTokenizer     : TXMLTokenizer;
    FOwnsTokenizer : Boolean;

    procedure ParseXmlDeclaration(const AData: string; const ADoc: TXMLDocument);
  public
    constructor Create(const ATokenizer: TXMLTokenizer; const AOwnsTokenizer: Boolean = True); overload;
    constructor Create(const ASource: string); overload;
    constructor Create(const AStream: TInputStream); overload;
    destructor Destroy(); override;

    function Parse(): TXMLDocument;

    static function ParseString(const AXML: string): TXMLDocument;
    static function ParseFile(const APath: string): TXMLDocument;
    static function ParseStream(const AStream: TInputStream): TXMLDocument;
  end;

implementation

constructor TXMLParser.Create(const ATokenizer: TXMLTokenizer; const AOwnsTokenizer: Boolean);
begin
  inherited Create();
  FTokenizer     := ATokenizer;
  FOwnsTokenizer := AOwnsTokenizer;
end;

constructor TXMLParser.Create(const ASource: string);
begin
  Create(TXMLTokenizer.Create(ASource), True);
end;

constructor TXMLParser.Create(const AStream: TInputStream);
begin
  Create(TXMLTokenizer.Create(AStream), True);
end;

destructor TXMLParser.Destroy();
begin
  if FOwnsTokenizer then
    FTokenizer := nil;
  inherited Destroy();
end;

procedure TXMLParser.ParseXmlDeclaration(const AData: string; const ADoc: TXMLDocument);
var
  I, Len, StartIdx, EqPos: Int32;
  InQuote: Byte;
  B: Byte;
  Part, K, V: string;
begin
  Len := Length(AData);
  I := 0;
  while I < Len do
  begin
    while (I < Len) and ((AData[I] = Ord(' ')) or (AData[I] = 9) or (AData[I] = 10) or (AData[I] = 13)) do
      Inc(I);
    StartIdx := I;
    InQuote := 0;
    while I < Len do
    begin
      B := AData[I];
      if InQuote <> 0 then
      begin
        if B = InQuote then
          InQuote := 0;
      end
      else
      begin
        if (B = Ord('"')) or (B = Ord('''')) then
          InQuote := B
        else if (B = Ord(' ')) or (B = 9) or (B = 10) or (B = 13) then
          Break;
      end;
      Inc(I);
    end;
    if I > StartIdx then
    begin
      Part := Trim(Copy(AData, StartIdx, I - StartIdx));
      EqPos := Pos('=', Part);
      if EqPos >= 0 then
      begin
        K := LowerCase(Trim(Copy(Part, 0, EqPos)));
        V := Trim(Copy(Part, EqPos + 1, Length(Part) - EqPos - 1));
        if (Length(V) >= 2) and (((V[0] = Ord('"')) and (V[Length(V) - 1] = Ord('"'))) or
                                 ((V[0] = Ord('''')) and (V[Length(V) - 1] = Ord('''')))) then
          V := Copy(V, 1, Length(V) - 2);

        if K = 'version' then
          ADoc.Version := V
        else if K = 'encoding' then
          ADoc.Encoding := V
        else if K = 'standalone' then
          ADoc.Standalone := V;
      end;
    end;
  end;
end;

function TXMLParser.Parse(): TXMLDocument;
var
  Doc           : TXMLDocument;
  Stack         : TObjectList;
  CurrentParent : TXMLNode;
  Tok           : TXMLToken;
  Elem, TopElem : TXMLElement;
  I             : Int32;
begin
  Doc   := TXMLDocument.Create();
  Stack := TObjectList.Create(False); // doesn't own nodes, tracks open elements
  try
    CurrentParent := Doc;

    while not FTokenizer.IsEOF() do
    begin
      Tok := FTokenizer.NextToken();

      case Tok.Kind of
        xtEOF:
          Break;

        xtProcessingInstruction:
        begin
          if LowerCase(Tok.Name) = 'xml' then
            ParseXmlDeclaration(Tok.Value, Doc)
          else
            CurrentParent.AppendChild(Doc.CreateProcessingInstruction(Tok.Name, Tok.Value));
        end;

        xtComment:
        begin
          CurrentParent.AppendChild(Doc.CreateComment(Tok.Value));
        end;

        xtDocType:
        begin
          CurrentParent.AppendChild(Doc.CreateDocType(Tok.Name, '', '', Tok.Value));
        end;

        xtCData:
        begin
          CurrentParent.AppendChild(Doc.CreateCDataSection(Tok.Value));
        end;

        xtText:
        begin
          // Ignore whitespace-only text outside root element
          if (CurrentParent = Doc) and (Trim(Tok.Value) = '') then
            Continue;

          CurrentParent.AppendChild(Doc.CreateTextNode(Tok.Value));
        end;

        xtStartTag:
        begin
          Elem := Doc.CreateElement(Tok.Name);
          for I := 0 to Tok.AttributeCount() - 1 do
            Elem.SetAttribute(Tok.Attributes[I].Name, Tok.Attributes[I].Value);

          CurrentParent.AppendChild(Elem);
          Stack.Add(Elem);
          CurrentParent := Elem;
        end;

        xtEmptyElementTag:
        begin
          Elem := Doc.CreateElement(Tok.Name);
          for I := 0 to Tok.AttributeCount() - 1 do
            Elem.SetAttribute(Tok.Attributes[I].Name, Tok.Attributes[I].Value);

          CurrentParent.AppendChild(Elem);
        end;

        xtEndTag:
        begin
          if Stack.Count > 0 then
          begin
            TopElem := TXMLElement(Stack[Stack.Count - 1]);
            // If tag matches top of stack, pop it
            if SameText(TopElem.TagName, Tok.Name) then
            begin
              Stack.Delete(Stack.Count - 1);
              if Stack.Count > 0 then
                CurrentParent := TXMLNode(Stack[Stack.Count - 1])
              else
                CurrentParent := Doc;
            end
            else
            begin
              // Graceful recovery for unclosed tags: search down the stack
              for I := Stack.Count - 1 downto 0 do
              begin
                if SameText(TXMLElement(Stack[I]).TagName, Tok.Name) then
                begin
                  while Stack.Count > I do
                    Stack.Delete(Stack.Count - 1);
                  Break;
                end;
              end;

              if Stack.Count > 0 then
                CurrentParent := TXMLNode(Stack[Stack.Count - 1])
              else
                CurrentParent := Doc;
            end;
          end;
        end;
      end;
    end;

    Result := Doc;
  finally
    Stack := nil;
  end;
end;

function TXMLParser.ParseString(const AXML: string): TXMLDocument;
var
  Parser: TXMLParser;
begin
  Parser := TXMLParser.Create(AXML);
  try
    Result := Parser.Parse();
  finally
    Parser := nil;
  end;
end;

function TXMLParser.ParseFile(const APath: string): TXMLDocument;
var
  FS: TFileInputStream;
begin
  if not FileExists(APath) then
    raise Exception.Create(Format('XML file not found: %s', [APath]));

  FS := TFileInputStream.Create(APath);
  try
    Result := ParseStream(FS);
  finally
    FS.Close();
    FS := nil;
  end;
end;

function TXMLParser.ParseStream(const AStream: TInputStream): TXMLDocument;
var
  Parser: TXMLParser;
begin
  Parser := TXMLParser.Create(AStream);
  try
    Result := Parser.Parse();
  finally
    Parser := nil;
  end;
end;

end.
