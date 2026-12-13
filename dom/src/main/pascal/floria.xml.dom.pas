unit Floria.XML.DOM;

// Floria.XML.DOM
// ==============
// W3C DOM Core Level 1/2 compatible XML Document Object Model for the Floria
// subsystem.
//
// Key Classes:
//   - TXMLNode: Abstract node base class with hierarchical tree navigation
//   - TXMLDocument: Top-level document container with root element and factory
//   - TXMLElement: Element node with typed attributes, implementing ICSSElement
//   - TXMLTextNode: Character data representation
//   - TXMLCDataSection: Raw unparsed character blocks
//   - TXMLComment: Comment nodes
//   - TXMLProcessingInstruction: Target + data processing directives


interface

uses
  SysUtils, Streams, Contnrs,
  Floria.XML.Types, Floria.CSS.Cascade;

type
  // ── Abstract Base Node ─────────────────────────────────────────────────────

  TXMLNode = class(TObject)
  private
    FNodeType   : TXMLNodeType;
    FParent     : TXMLNode;
    FChildNodes : TObjectList; // owns children

    function GetChildCount(): Int32;
    function GetChild(const AIndex: Int32): TXMLNode;
    function GetFirstChild(): TXMLNode;
    function GetLastChild(): TXMLNode;
    function GetPreviousSiblingNode(): TXMLNode;
    function GetNextSibling(): TXMLNode;
  protected
    procedure SetParent(const AParent: TXMLNode); virtual;
  public
    constructor Create(const AType: TXMLNodeType);
    destructor Destroy(); override;

    function AppendChild(const AChild: TXMLNode): TXMLNode; virtual;
    function InsertBefore(const ANewChild, ARefChild: TXMLNode): TXMLNode; virtual;
    function RemoveChild(const AChild: TXMLNode): TXMLNode; virtual;
    function HasChildNodes(): Boolean;

    function ToXML(const AIndent: string = ''): string; virtual; abstract;

    property NodeType        : TXMLNodeType read FNodeType;
    property Parent          : TXMLNode     read FParent;
    property ChildCount      : Int32      read GetChildCount;
    property Children[AIndex: Int32]: TXMLNode read GetChild; default;
    property FirstChild      : TXMLNode     read GetFirstChild;
    property LastChild       : TXMLNode     read GetLastChild;
    property PreviousSibling : TXMLNode     read GetPreviousSiblingNode;
    property NextSibling     : TXMLNode     read GetNextSibling;
  end;

  // ── Text Node ──────────────────────────────────────────────────────────────

  TXMLTextNode = class(TXMLNode)
  private
    FText: string;
  public
    constructor Create(const AText: string);
    function ToXML(const AIndent: string = ''): string; override;
    property Text: string read FText write FText;
  end;

  // ── CDATA Section Node ─────────────────────────────────────────────────────

  TXMLCDataSection = class(TXMLTextNode)
  public
    constructor Create(const AData: string);
    function ToXML(const AIndent: string = ''): string; override;
  end;

  // ── Comment Node ───────────────────────────────────────────────────────────

  TXMLComment = class(TXMLNode)
  private
    FText: string;
  public
    constructor Create(const AText: string);
    function ToXML(const AIndent: string = ''): string; override;
    property Text: string read FText write FText;
  end;

  // ── Processing Instruction Node ────────────────────────────────────────────

  TXMLProcessingInstruction = class(TXMLNode)
  private
    FTarget : string;
    FData   : string;
  public
    constructor Create(const ATarget, AData: string);
    function ToXML(const AIndent: string = ''): string; override;
    property Target : string read FTarget write FTarget;
    property Data   : string read FData   write FData;
  end;

  // ── DocType Node ───────────────────────────────────────────────────────────

  TXMLDocType = class(TXMLNode)
  private
    FRootElement : string;
    FPublicId    : string;
    FSystemId    : string;
    FSubset      : string;
  public
    constructor Create(const ARoot, APublic, ASystem, ASubset: string);
    function ToXML(const AIndent: string = ''): string; override;
    property RootElement : string read FRootElement write FRootElement;
    property PublicId    : string read FPublicId    write FPublicId;
    property SystemId    : string read FSystemId    write FSystemId;
    property Subset      : string read FSubset      write FSubset;
  end;

  // ── XML Attribute ──────────────────────────────────────────────────────────

  TXMLAttribute = class(TObject)
  private
    FName      : string;
    FValue     : string;
    FPrefix    : string;
    FLocalName : string;
    procedure SplitPrefix();
  public
    constructor Create(const AName, AValue: string);
    property Name      : string read FName      write FName;
    property Value     : string read FValue     write FValue;
    property Prefix    : string read FPrefix;
    property LocalName : string read FLocalName;
  end;

  // ── XML Element Node (with ICSSElement Bridge) ──────────────────────────────

  TXMLElement = class(TXMLNode, ICSSElement)
  private
    FTagName    : string;
    FPrefix     : string;
    FLocalName  : string;
    FAttributes : TObjectList; // owns TXMLAttribute

    procedure SplitTagName();
    function GetAttributeCount(): Int32;
    function GetAttributeItem(const AIndex: Int32): TXMLAttribute;
  public
    constructor Create(const ATagName: string);
    destructor Destroy(); override;

    // ICSSElement implementation
    function GetTagName(): string;
    function GetId(): string;
    function HasClass(const AClass: string): Boolean;
    function GetParent(): ICSSElement;
    function GetPreviousSibling(): ICSSElement;
    function GetChildIndex(): Int32;
    function GetSiblingCount(): Int32;
    function IsHovered(): Boolean;
    function IsFocused(): Boolean;
    function IsActive(): Boolean;
    function IsDisabled(): Boolean;
    function IsChecked(): Boolean;

    // Attribute Operations
    function GetAttribute(const AName: string): string;
    procedure SetAttribute(const AName, AValue: string);
    function HasAttribute(const AName: string): Boolean;
    procedure RemoveAttribute(const AName: string);
    function FindAttribute(const AName: string): TXMLAttribute;

    // Element Tree Helpers
    function GetFirstChildElement(): TXMLElement;
    function GetNextSiblingElement(): TXMLElement;
    function GetPreviousSiblingElement(): TXMLElement;
    function GetSiblingElementIndex(): Int32;
    function GetSiblingElementCount(): Int32;

    // Content Helpers
    function GetTextContent(): string;
    procedure SetTextContent(const AText: string);

    // Queries
    function FindElementById(const AId: string): TXMLElement;
    procedure GetElementsByTagName(const ATagName: string; const AResults: TObjectList);

    function ToXML(const AIndent: string = ''): string; override;

    property TagName        : string    read FTagName write FTagName;
    property Prefix         : string    read FPrefix;
    property LocalName      : string    read FLocalName;
    property AttributeCount : Int32       read GetAttributeCount;
    property Attributes[AIndex: Int32]: TXMLAttribute read GetAttributeItem;
    property TextContent    : string    read GetTextContent write SetTextContent;
  end;

  // ── XML Document Root ──────────────────────────────────────────────────────

  TXMLDocument = class(TXMLNode)
  private
    FVersion    : string;
    FEncoding   : string;
    FStandalone : string;

    procedure SetDocumentElement(const AElem: TXMLElement);
  protected
    function GetDocumentElement(): TXMLElement;
  public
    constructor Create();

    // Node Factories
    function CreateElement(const ATagName: string): TXMLElement;
    function CreateTextNode(const AText: string): TXMLTextNode;
    function CreateCDataSection(const AData: string): TXMLCDataSection;
    function CreateComment(const AComment: string): TXMLComment;
    function CreateProcessingInstruction(const ATarget, AData: string): TXMLProcessingInstruction;
    function CreateDocType(const ARoot, APublic, ASystem, ASubset: string): TXMLDocType;

    // Queries
    function FindElementById(const AId: string): TXMLElement;
    function GetElementsByTagName(const ATagName: string): TObjectList;

    // Serialization
    function ToXML(const AIndent: string = ''): string; override;
    function SaveToString(const AIncludeProlog: Boolean = True): string;
    procedure SaveToFile(const APath: string; const AIncludeProlog: Boolean = True);

    property DocumentElement : TXMLElement read GetDocumentElement write SetDocumentElement;
    property Version         : string  read FVersion         write FVersion;
    property Encoding        : string  read FEncoding        write FEncoding;
    property Standalone      : string  read FStandalone      write FStandalone;
  end;

implementation

// ── TXMLNode ────────────────────────────────────────────────────────────────

constructor TXMLNode.Create(const AType: TXMLNodeType);
begin
  inherited Create();
  FNodeType   := AType;
  FParent     := nil;
  FChildNodes := TObjectList.Create(True); // owns children
end;

destructor TXMLNode.Destroy();
begin
  FChildNodes := nil;
  inherited Destroy();
end;

procedure TXMLNode.SetParent(const AParent: TXMLNode);
begin
  FParent := AParent;
end;

function TXMLNode.GetChildCount(): Int32;
begin
  Result := FChildNodes.Count;
end;

function TXMLNode.GetChild(const AIndex: Int32): TXMLNode;
begin
  Result := TXMLNode(FChildNodes[AIndex]);
end;

function TXMLNode.GetFirstChild(): TXMLNode;
begin
  if FChildNodes.Count > 0 then
    Result := TXMLNode(FChildNodes[0])
  else
    Result := nil;
end;

function TXMLNode.GetLastChild(): TXMLNode;
begin
  if FChildNodes.Count > 0 then
    Result := TXMLNode(FChildNodes[FChildNodes.Count - 1])
  else
    Result := nil;
end;

function TXMLNode.GetPreviousSiblingNode(): TXMLNode;
var
  Idx: Int32;
begin
  Result := nil;
  if FParent = nil then Exit;
  Idx := FParent.FChildNodes.IndexOf(Self);
  if Idx > 0 then
    Result := TXMLNode(FParent.FChildNodes[Idx - 1]);
end;

function TXMLNode.GetNextSibling(): TXMLNode;
var
  Idx: Int32;
begin
  Result := nil;
  if FParent = nil then Exit;
  Idx := FParent.FChildNodes.IndexOf(Self);
  if (Idx >= 0) and (Idx < FParent.FChildNodes.Count - 1) then
    Result := TXMLNode(FParent.FChildNodes[Idx + 1]);
end;

function TXMLNode.AppendChild(const AChild: TXMLNode): TXMLNode;
begin
  if AChild <> nil then
  begin
    if AChild.FParent <> nil then
      AChild.FParent.RemoveChild(AChild);
    AChild.SetParent(Self);
    FChildNodes.Add(AChild);
  end;
  Result := AChild;
end;

function TXMLNode.InsertBefore(const ANewChild, ARefChild: TXMLNode): TXMLNode;
var
  Idx: Int32;
begin
  if ANewChild = nil then
  begin
    Result := nil;
    Exit;
  end;

  if ARefChild = nil then
  begin
    Result := AppendChild(ANewChild);
    Exit;
  end;

  Idx := FChildNodes.IndexOf(ARefChild);
  if Idx < 0 then
  begin
    Result := AppendChild(ANewChild);
    Exit;
  end;

  if ANewChild.FParent <> nil then
    ANewChild.FParent.RemoveChild(ANewChild);
  ANewChild.SetParent(Self);
  FChildNodes.Insert(Idx, ANewChild);
  Result := ANewChild;
end;

function TXMLNode.RemoveChild(const AChild: TXMLNode): TXMLNode;
var
  Idx: Int32;
begin
  Result := nil;
  if AChild = nil then Exit;
  Idx := FChildNodes.IndexOf(AChild);
  if Idx >= 0 then
  begin
    AChild.SetParent(nil);
    FChildNodes.Extract(AChild); // detach without freeing
    Result := AChild;
  end;
end;

function TXMLNode.HasChildNodes(): Boolean;
begin
  Result := FChildNodes.Count > 0;
end;

// ── TXMLTextNode ────────────────────────────────────────────────────────────

constructor TXMLTextNode.Create(const AText: string);
begin
  inherited Create(xntText);
  FText := AText;
end;

function TXMLTextNode.ToXML(const AIndent: string): string;
begin
  Result := XMLEncode(FText);
end;

// ── TXMLCDataSection ────────────────────────────────────────────────────────

constructor TXMLCDataSection.Create(const AData: string);
begin
  inherited Create(AData);
  FNodeType := xntCData;
end;

function TXMLCDataSection.ToXML(const AIndent: string): string;
begin
  Result := '<![CDATA[' + FText + ']]>';
end;

// ── TXMLComment ─────────────────────────────────────────────────────────────

constructor TXMLComment.Create(const AText: string);
begin
  inherited Create(xntComment);
  FText := AText;
end;

function TXMLComment.ToXML(const AIndent: string): string;
begin
  Result := AIndent + '<!--' + FText + '-->';
end;

// ── TXMLProcessingInstruction ───────────────────────────────────────────────

constructor TXMLProcessingInstruction.Create(const ATarget, AData: string);
begin
  inherited Create(xntProcessingInstruction);
  FTarget := ATarget;
  FData   := AData;
end;

function TXMLProcessingInstruction.ToXML(const AIndent: string): string;
begin
  if FData <> '' then
    Result := AIndent + '<?' + FTarget + ' ' + FData + '?>'
  else
    Result := AIndent + '<?' + FTarget + '?>';
end;

// ── TXMLDocType ─────────────────────────────────────────────────────────────

constructor TXMLDocType.Create(const ARoot, APublic, ASystem, ASubset: string);
begin
  inherited Create(xntDocType);
  FRootElement := ARoot;
  FPublicId    := APublic;
  FSystemId    := ASystem;
  FSubset      := ASubset;
end;

function TXMLDocType.ToXML(const AIndent: string): string;
begin
  Result := AIndent + '<!DOCTYPE ' + FRootElement;
  if FPublicId <> '' then
    Result := Result + ' PUBLIC "' + FPublicId + '" "' + FSystemId + '"'
  else if FSystemId <> '' then
    Result := Result + ' SYSTEM "' + FSystemId + '"';

  if FSubset <> '' then
    Result := Result + ' [' + FSubset + ']';
  Result := Result + '>';
end;

// ── TXMLAttribute ───────────────────────────────────────────────────────────

constructor TXMLAttribute.Create(const AName, AValue: string);
begin
  inherited Create();
  FName  := AName;
  FValue := AValue;
  SplitPrefix();
end;

procedure TXMLAttribute.SplitPrefix();
var
  ColonPos: Int32;
begin
  ColonPos := Pos(':', FName);
  if ColonPos >= 0 then
  begin
    FPrefix    := Copy(FName, 0, ColonPos);
    FLocalName := Copy(FName, ColonPos + 1, Length(FName) - ColonPos - 1);
  end
  else
  begin
    FPrefix    := '';
    FLocalName := FName;
  end;
end;

// ── TXMLElement ─────────────────────────────────────────────────────────────

constructor TXMLElement.Create(const ATagName: string);
begin
  inherited Create(xntElement);
  FTagName    := ATagName;
  FAttributes := TObjectList.Create(True); // owns attributes
  SplitTagName();
end;

destructor TXMLElement.Destroy();
begin
  FAttributes := nil;
  inherited Destroy();
end;

procedure TXMLElement.SplitTagName();
var
  ColonPos: Int32;
begin
  ColonPos := Pos(':', FTagName);
  if ColonPos >= 0 then
  begin
    FPrefix    := Copy(FTagName, 0, ColonPos);
    FLocalName := Copy(FTagName, ColonPos + 1, Length(FTagName) - ColonPos - 1);
  end
  else
  begin
    FPrefix    := '';
    FLocalName := FTagName;
  end;
end;

function TXMLElement.GetAttributeCount(): Int32;
begin
  Result := FAttributes.Count;
end;

function TXMLElement.GetAttributeItem(const AIndex: Int32): TXMLAttribute;
begin
  Result := TXMLAttribute(FAttributes[AIndex]);
end;

function TXMLElement.FindAttribute(const AName: string): TXMLAttribute;
var
  I: Int32;
  Attr: TXMLAttribute;
begin
  Result := nil;
  for I := 0 to FAttributes.Count - 1 do
  begin
    Attr := TXMLAttribute(FAttributes[I]);
    if SameText(Attr.Name, AName) then
    begin
      Result := Attr;
      Exit;
    end;
  end;
end;

function TXMLElement.GetAttribute(const AName: string): string;
var
  Attr: TXMLAttribute;
begin
  Attr := FindAttribute(AName);
  if Attr <> nil then
    Result := Attr.Value
  else
    Result := '';
end;

procedure TXMLElement.SetAttribute(const AName, AValue: string);
var
  Attr: TXMLAttribute;
begin
  Attr := FindAttribute(AName);
  if Attr <> nil then
    Attr.Value := AValue
  else
    FAttributes.Add(TXMLAttribute.Create(AName, AValue));
end;

function TXMLElement.HasAttribute(const AName: string): Boolean;
begin
  Result := FindAttribute(AName) <> nil;
end;

procedure TXMLElement.RemoveAttribute(const AName: string);
var
  I: Int32;
  Attr: TXMLAttribute;
begin
  for I := FAttributes.Count - 1 downto 0 do
  begin
    Attr := TXMLAttribute(FAttributes[I]);
    if SameText(Attr.Name, AName) then
    begin
      FAttributes.Delete(I);
      Exit;
    end;
  end;
end;

function TXMLElement.GetFirstChildElement(): TXMLElement;
var
  I: Int32;
begin
  Result := nil;
  for I := 0 to FChildNodes.Count - 1 do
  begin
    if TXMLNode(FChildNodes[I]).NodeType = xntElement then
    begin
      Result := TXMLElement(FChildNodes[I]);
      Exit;
    end;
  end;
end;

function TXMLElement.GetNextSiblingElement(): TXMLElement;
var
  Node: TXMLNode;
begin
  Result := nil;
  Node := GetNextSibling();
  while Node <> nil do
  begin
    if Node.NodeType = xntElement then
    begin
      Result := TXMLElement(Node);
      Exit;
    end;
    Node := Node.GetNextSibling();
  end;
end;

function TXMLElement.GetPreviousSiblingElement(): TXMLElement;
var
  Node: TXMLNode;
begin
  Result := nil;
  Node := GetPreviousSiblingNode();
  while Node <> nil do
  begin
    if Node.NodeType = xntElement then
    begin
      Result := TXMLElement(Node);
      Exit;
    end;
    Node := Node.GetPreviousSiblingNode();
  end;
end;

function TXMLElement.GetSiblingElementIndex(): Int32;
var
  Idx, I: Int32;
  Node: TXMLNode;
begin
  Result := 1;
  if FParent = nil then Exit;

  Idx := 0;
  for I := 0 to FParent.FChildNodes.Count - 1 do
  begin
    Node := TXMLNode(FParent.FChildNodes[I]);
    if Node.NodeType = xntElement then
    begin
      Inc(Idx);
      if Node = Self then
      begin
        Result := Idx;
        Exit;
      end;
    end;
  end;
end;

function TXMLElement.GetSiblingElementCount(): Int32;
var
  Count, I: Int32;
  Node: TXMLNode;
begin
  Result := 1;
  if FParent = nil then Exit;

  Count := 0;
  for I := 0 to FParent.FChildNodes.Count - 1 do
  begin
    Node := TXMLNode(FParent.FChildNodes[I]);
    if Node.NodeType = xntElement then
      Inc(Count);
  end;
  Result := Count;
end;

function TXMLElement.GetTextContent(): string;
var
  I: Int32;
  Node: TXMLNode;
begin
  Result := '';
  for I := 0 to FChildNodes.Count - 1 do
  begin
    Node := TXMLNode(FChildNodes[I]);
    case Node.NodeType of
      xntText, xntCData:
        Result := Result + TXMLTextNode(Node).Text;
      xntElement:
        Result := Result + TXMLElement(Node).GetTextContent();
    end;
  end;
end;

procedure TXMLElement.SetTextContent(const AText: string);
begin
  FChildNodes.Clear();
  if AText <> '' then
    AppendChild(TXMLTextNode.Create(AText));
end;

function TXMLElement.FindElementById(const AId: string): TXMLElement;
var
  I: Int32;
  Child: TXMLNode;
  Found: TXMLElement;
begin
  Result := nil;
  if SameText(GetAttribute('id'), AId) then
  begin
    Result := Self;
    Exit;
  end;

  for I := 0 to FChildNodes.Count - 1 do
  begin
    Child := TXMLNode(FChildNodes[I]);
    if Child.NodeType = xntElement then
    begin
      Found := TXMLElement(Child).FindElementById(AId);
      if Found <> nil then
      begin
        Result := Found;
        Exit;
      end;
    end;
  end;
end;

procedure TXMLElement.GetElementsByTagName(const ATagName: string; const AResults: TObjectList);
var
  I: Int32;
  Child: TXMLNode;
  MatchAll: Boolean;
begin
  if AResults = nil then Exit;
  MatchAll := ATagName = '*';

  for I := 0 to FChildNodes.Count - 1 do
  begin
    Child := TXMLNode(FChildNodes[I]);
    if Child.NodeType = xntElement then
    begin
      if MatchAll or SameText(TXMLElement(Child).TagName, ATagName) or SameText(TXMLElement(Child).LocalName, ATagName) then
        AResults.Add(Child);
      TXMLElement(Child).GetElementsByTagName(ATagName, AResults);
    end;
  end;
end;

function TXMLElement.ToXML(const AIndent: string): string;
var
  I: Int32;
  Attr: TXMLAttribute;
  HasNonTextChildren: Boolean;
  NextIndent: string;
begin
  Result := AIndent + '<' + FTagName;

  for I := 0 to FAttributes.Count - 1 do
  begin
    Attr := TXMLAttribute(FAttributes[I]);
    Result := Result + ' ' + Attr.Name + '="' + XMLEncode(Attr.Value) + '"';
  end;

  if FChildNodes.Count = 0 then
  begin
    Result := Result + ' />';
    Exit;
  end;

  Result := Result + '>';

  // Check if children contain any non-text elements
  HasNonTextChildren := False;
  for I := 0 to FChildNodes.Count - 1 do
  begin
    if TXMLNode(FChildNodes[I]).NodeType <> xntText then
    begin
      HasNonTextChildren := True;
      Break;
    end;
  end;

  if HasNonTextChildren then
  begin
    Result := Result + LineEnding;
    NextIndent := AIndent + '  ';
    for I := 0 to FChildNodes.Count - 1 do
    begin
      Result := Result + TXMLNode(FChildNodes[I]).ToXML(NextIndent) + LineEnding;
    end;
    Result := Result + AIndent + '</' + FTagName + '>';
  end
  else
  begin
    for I := 0 to FChildNodes.Count - 1 do
      Result := Result + TXMLNode(FChildNodes[I]).ToXML('');
    Result := Result + '</' + FTagName + '>';
  end;
end;

// ── ICSSElement Implementation ──────────────────────────────────────────────

function TXMLElement.GetTagName(): string;
begin
  Result := FLocalName;
  if Result = '' then
    Result := FTagName;
end;

function TXMLElement.GetId(): string;
begin
  Result := GetAttribute('id');
end;

function TXMLElement.HasClass(const AClass: string): Boolean;
var
  ClsStr: string;
  I, Len, TokenStart: Int32;
  B: Byte;
begin
  Result := False;
  ClsStr := GetAttribute('class');
  if ClsStr = '' then Exit;

  Len := Length(ClsStr);
  I := 0;
  while I < Len do
  begin
    while (I < Len) and ((ClsStr[I] = Ord(' ')) or (ClsStr[I] = 9) or (ClsStr[I] = 10) or (ClsStr[I] = 13)) do
      Inc(I);
    TokenStart := I;
    while I < Len do
    begin
      B := ClsStr[I];
      if (B = Ord(' ')) or (B = 9) or (B = 10) or (B = 13) then Break;
      Inc(I);
    end;
    if (I > TokenStart) and SameText(Copy(ClsStr, TokenStart, I - TokenStart), AClass) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

function TXMLElement.GetParent(): ICSSElement;
begin
  Result := nil;
  if (FParent <> nil) and (FParent.NodeType = xntElement) then
    Result := TXMLElement(FParent) as ICSSElement;
end;

function TXMLElement.GetPreviousSibling(): ICSSElement;
var
  Elem: TXMLElement;
begin
  Result := nil;
  Elem := GetPreviousSiblingElement();
  if Elem <> nil then
    Result := Elem as ICSSElement;
end;

function TXMLElement.GetChildIndex(): Int32;
begin
  Result := GetSiblingElementIndex();
end;

function TXMLElement.GetSiblingCount(): Int32;
begin
  Result := GetSiblingElementCount();
end;

function TXMLElement.IsHovered(): Boolean;
begin
  Result := False;
end;

function TXMLElement.IsFocused(): Boolean;
begin
  Result := False;
end;

function TXMLElement.IsActive(): Boolean;
begin
  Result := False;
end;

function TXMLElement.IsDisabled(): Boolean;
begin
  Result := HasAttribute('disabled');
end;

function TXMLElement.IsChecked(): Boolean;
begin
  Result := HasAttribute('checked');
end;

// ── TXMLDocument ────────────────────────────────────────────────────────────

constructor TXMLDocument.Create();
begin
  inherited Create(xntDocument);
  FVersion    := '1.0';
  FEncoding   := 'UTF-8';
  FStandalone := '';
end;

function TXMLDocument.GetDocumentElement(): TXMLElement;
var
  I: Int32;
begin
  Result := nil;
  for I := 0 to FChildNodes.Count - 1 do
  begin
    if TXMLNode(FChildNodes[I]).NodeType = xntElement then
    begin
      Result := TXMLElement(FChildNodes[I]);
      Exit;
    end;
  end;
end;

procedure TXMLDocument.SetDocumentElement(const AElem: TXMLElement);
var
  CurRoot: TXMLElement;
begin
  CurRoot := GetDocumentElement();
  if CurRoot <> nil then
    RemoveChild(CurRoot);
  if AElem <> nil then
    AppendChild(AElem);
end;

function TXMLDocument.CreateElement(const ATagName: string): TXMLElement;
begin
  Result := TXMLElement.Create(ATagName);
end;

function TXMLDocument.CreateTextNode(const AText: string): TXMLTextNode;
begin
  Result := TXMLTextNode.Create(AText);
end;

function TXMLDocument.CreateCDataSection(const AData: string): TXMLCDataSection;
begin
  Result := TXMLCDataSection.Create(AData);
end;

function TXMLDocument.CreateComment(const AComment: string): TXMLComment;
begin
  Result := TXMLComment.Create(AComment);
end;

function TXMLDocument.CreateProcessingInstruction(const ATarget, AData: string): TXMLProcessingInstruction;
begin
  Result := TXMLProcessingInstruction.Create(ATarget, AData);
end;

function TXMLDocument.CreateDocType(const ARoot, APublic, ASystem, ASubset: string): TXMLDocType;
begin
  Result := TXMLDocType.Create(ARoot, APublic, ASystem, ASubset);
end;

function TXMLDocument.FindElementById(const AId: string): TXMLElement;
var
  Root: TXMLElement;
begin
  Result := nil;
  Root := GetDocumentElement();
  if Root <> nil then
    Result := Root.FindElementById(AId);
end;

function TXMLDocument.GetElementsByTagName(const ATagName: string): TObjectList;
var
  Root: TXMLElement;
begin
  Result := TObjectList.Create(False); // does NOT own elements
  Root := GetDocumentElement();
  if Root <> nil then
  begin
    if (ATagName = '*') or SameText(Root.TagName, ATagName) or SameText(Root.LocalName, ATagName) then
      Result.Add(Root);
    Root.GetElementsByTagName(ATagName, Result);
  end;
end;

function TXMLDocument.ToXML(const AIndent: string): string;
begin
  Result := SaveToString(True);
end;

function TXMLDocument.SaveToString(const AIncludeProlog: Boolean): string;
var
  I: Int32;
  Node: TXMLNode;
begin
  Result := '';
  if AIncludeProlog then
  begin
    Result := '<?xml version="' + FVersion + '" encoding="' + FEncoding + '"';
    if FStandalone <> '' then
      Result := Result + ' standalone="' + FStandalone + '"';
    Result := Result + '?>' + LineEnding;
  end;

  for I := 0 to FChildNodes.Count - 1 do
  begin
    Node := TXMLNode(FChildNodes[I]);
    Result := Result + Node.ToXML('') + LineEnding;
  end;
end;

procedure TXMLDocument.SaveToFile(const APath: string; const AIncludeProlog: Boolean);
var
  S: string;
  FS: TFileOutputStream;
begin
  S := SaveToString(AIncludeProlog);
  FS := TFileOutputStream.Create(APath);
  try
    if Length(S) > 0 then
      FS.Write(@S[0], Length(S));
  finally
    FS.Close();
    FS := nil;
  end;
end;

end.
