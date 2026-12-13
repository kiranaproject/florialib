unit Floria.HTML.DOM;

// Floria.HTML.DOM
// ===============
// HTML5 DOM node hierarchy, elements, and document container for the Floria
// HTML subsystem.
//
// Key Features:
//   - Fully compatible with Floria.XML.DOM and Floria.CSS.Cascade (ICSSElement)
//   - THTMLElement: HTML element base with Id, ClassName, InnerHTML, OuterHTML,
//     InnerText, QuerySelector, and QuerySelectorAll
//   - Specialized element classes: THTMLAnchorElement, THTMLImageElement,
//     THTMLInputElement, THTMLButtonElement, THTMLTableElement, etc.
//   - THTMLDocument: Document root with Head, Body, Title, DocumentElement,
//     GetElementById, GetElementsByTagName, GetElementsByClassName, QuerySelector


interface

uses
  SysUtils, Contnrs,
  Floria.XML.Types, Floria.XML.DOM, Floria.CSS.Cascade, Floria.CSS.Selectors,
  Floria.HTML.Types;

type
  // ── HTML Document Type Node ────────────────────────────────────────────────

  THTMLDocumentType = class(TXMLDocType)
  public
    function ToHTML(): string; virtual;
  end;

  // ── HTML Text Node ─────────────────────────────────────────────────────────

  THTMLTextNode = class(TXMLTextNode)
  public
    function ToHTML(): string; virtual;
  end;

  // ── HTML Comment Node ──────────────────────────────────────────────────────

  THTMLComment = class(TXMLComment)
  public
    function ToHTML(): string; virtual;
  end;

  // ── HTML Element Node ──────────────────────────────────────────────────────

  THTMLElement = class(TXMLElement)
  private
    function GetId(): string;
    procedure SetId(const AValue: string);
    function GetClassName(): string;
    procedure SetClassName(const AValue: string);
    function GetTitle(): string;
    procedure SetTitle(const AValue: string);
    function GetHidden(): Boolean;
    procedure SetHidden(const AValue: Boolean);
    function GetStyle(): string;
    procedure SetStyle(const AValue: string);
    function GetInnerHTML(): string;
    procedure SetInnerHTML(const AValue: string);
    function GetOuterHTML(): string;
    function GetInnerText(): string;
    procedure SetInnerText(const AValue: string);
  public
    constructor Create(const ATagName: string);
    function ToHTML(): string; virtual;

    function HasClass(const AClassName: string): Boolean;
    function GetElementsByClassName(const AClassName: string; const AResults: TObjectList = nil): TObjectList;
    function QuerySelector(const ASelector: string): THTMLElement;
    function QuerySelectorAll(const ASelector: string; const AResults: TObjectList = nil): TObjectList;

    property Id         : string read GetId        write SetId;
    property CssClass   : string read GetClassName write SetClassName;
    property Title      : string read GetTitle     write SetTitle;
    property Hidden     : Boolean    read GetHidden    write SetHidden;
    property Style      : string read GetStyle     write SetStyle;
    property InnerHTML  : string read GetInnerHTML write SetInnerHTML;
    property OuterHTML  : string read GetOuterHTML;
    property InnerText  : string read GetInnerText write SetInnerText;
  end;

  // ── Specialized HTML Elements ──────────────────────────────────────────────

  THTMLAnchorElement = class(THTMLElement)
  private
    function GetHref(): string;
    procedure SetHref(const AValue: string);
    function GetTarget(): string;
    procedure SetTarget(const AValue: string);
  public
    property Href   : string read GetHref   write SetHref;
    property Target : string read GetTarget write SetTarget;
  end;

  THTMLImageElement = class(THTMLElement)
  private
    function GetSrc(): string;
    procedure SetSrc(const AValue: string);
    function GetAlt(): string;
    procedure SetAlt(const AValue: string);
    function GetWidth(): Int32;
    procedure SetWidth(const AValue: Int32);
    function GetHeight(): Int32;
    procedure SetHeight(const AValue: Int32);
  public
    property Src    : string read GetSrc    write SetSrc;
    property Alt    : string read GetAlt    write SetAlt;
    property Width  : Int32    read GetWidth  write SetWidth;
    property Height : Int32    read GetHeight write SetHeight;
  end;

  THTMLInputElement = class(THTMLElement)
  private
    function GetInputType(): string;
    procedure SetInputType(const AValue: string);
    function GetValue(): string;
    procedure SetValue(const AValue: string);
    function GetName(): string;
    procedure SetName(const AValue: string);
    function GetChecked(): Boolean;
    procedure SetChecked(const AValue: Boolean);
    function GetDisabled(): Boolean;
    procedure SetDisabled(const AValue: Boolean);
    function GetPlaceholder(): string;
    procedure SetPlaceholder(const AValue: string);
  public
    property InputType   : string read GetInputType   write SetInputType;
    property Value       : string read GetValue       write SetValue;
    property Name        : string read GetName        write SetName;
    property Checked     : Boolean    read GetChecked     write SetChecked;
    property Disabled    : Boolean    read GetDisabled    write SetDisabled;
    property Placeholder : string read GetPlaceholder write SetPlaceholder;
  end;

  THTMLButtonElement = class(THTMLElement)
  private
    function GetButtonType(): string;
    procedure SetButtonType(const AValue: string);
    function GetDisabled(): Boolean;
    procedure SetDisabled(const AValue: Boolean);
  public
    property ButtonType : string read GetButtonType write SetButtonType;
    property Disabled   : Boolean    read GetDisabled   write SetDisabled;
  end;

  THTMLHeadingElement = class(THTMLElement)
  private
    FLevel: Int32;
  public
    constructor Create(const ATagName: string; const ALevel: Int32 = 1);
    property Level: Int32 read FLevel;
  end;

  THTMLParagraphElement = class(THTMLElement);

  THTMLTableElement = class(THTMLElement)
  public
    function GetRows(): TObjectList;
  end;

  THTMLTableRowElement = class(THTMLElement)
  public
    function GetCells(): TObjectList;
    function GetRowIndex(): Int32;
    property RowIndex: Int32 read GetRowIndex;
  end;

  THTMLTableCellElement = class(THTMLElement)
  private
    function GetColSpan(): Int32;
    procedure SetColSpan(const AValue: Int32);
    function GetRowSpan(): Int32;
    procedure SetRowSpan(const AValue: Int32);
  public
    function GetCellIndex(): Int32;
    property ColSpan   : Int32 read GetColSpan   write SetColSpan;
    property RowSpan   : Int32 read GetRowSpan   write SetRowSpan;
    property CellIndex : Int32 read GetCellIndex;
  end;

  THTMLScriptElement = class(THTMLElement)
  private
    function GetSrc(): string;
    procedure SetSrc(const AValue: string);
    function GetScriptType(): string;
    procedure SetScriptType(const AValue: string);
  public
    property Src        : string read GetSrc        write SetSrc;
    property ScriptType : string read GetScriptType write SetScriptType;
  end;

  THTMLStyleElement = class(THTMLElement)
  private
    function GetStyleType(): string;
    procedure SetStyleType(const AValue: string);
    function GetMedia(): string;
    procedure SetMedia(const AValue: string);
  public
    property StyleType : string read GetStyleType write SetStyleType;
    property Media     : string read GetMedia     write SetMedia;
  end;

  // ── HTML Document Container ────────────────────────────────────────────────

  THTMLDocument = class(TXMLDocument)
  private
    FDocTypeStr: string;
    function GetHead(): THTMLElement;
    function GetBody(): THTMLElement;
    function GetTitle(): string;
    procedure SetTitle(const ATitle: string);
    function GetDocumentElementHTML(): THTMLElement;
    procedure SetDocumentElementHTML(const AElem: THTMLElement);
  public
    constructor Create();

    function CreateElement(const ATagName: string): THTMLElement; reintroduce;
    function CreateTextNode(const AText: string): THTMLTextNode; reintroduce;
    function CreateComment(const AComment: string): THTMLComment; reintroduce;

    function GetElementById(const AId: string): THTMLElement;
    function GetElementsByTagName(const ATagName: string; const AResults: TObjectList = nil): TObjectList; reintroduce;
    function GetElementsByClassName(const AClassName: string; const AResults: TObjectList = nil): TObjectList;
    function QuerySelector(const ASelector: string): THTMLElement;
    function QuerySelectorAll(const ASelector: string; const AResults: TObjectList = nil): TObjectList;

    function ToHTML(): string; virtual;

    property DocumentElement : THTMLElement     read GetDocumentElementHTML write SetDocumentElementHTML;
    property Head            : THTMLElement     read GetHead;
    property Body            : THTMLElement     read GetBody;
    property Title           : string       read GetTitle write SetTitle;
    property DocTypeStr      : string       read FDocTypeStr write FDocTypeStr;
  end;

// Forward reference for fragment parsing used in InnerHTML setter
type
  THTMLFragmentParserFunc = function(const AHTML: string; AContextElement: THTMLElement): TObjectList;

var
  HTMLFragmentParser: THTMLFragmentParserFunc = nil;

function CreateHTMLElement(const ATagName: string): THTMLElement;

implementation

// ── THTMLDocumentType ────────────────────────────────────────────────────────

function THTMLDocumentType.ToHTML(): string;
begin
  Result := '<!DOCTYPE html>';
end;

// ── THTMLTextNode ────────────────────────────────────────────────────────────

function THTMLTextNode.ToHTML(): string;
begin
  Result := HTMLEncode(Text);
end;

// ── THTMLComment ─────────────────────────────────────────────────────────────

function THTMLComment.ToHTML(): string;
begin
  Result := '<!--' + Text + '-->';
end;

// ── THTMLElement ─────────────────────────────────────────────────────────────

constructor THTMLElement.Create(const ATagName: string);
begin
  inherited Create(LowerCase(ATagName));
end;

function THTMLElement.GetId(): string;
begin
  Result := GetAttribute('id');
end;

procedure THTMLElement.SetId(const AValue: string);
begin
  SetAttribute('id', AValue);
end;

function THTMLElement.GetClassName(): string;
begin
  Result := GetAttribute('class');
end;

procedure THTMLElement.SetClassName(const AValue: string);
begin
  SetAttribute('class', AValue);
end;

function THTMLElement.GetTitle(): string;
begin
  Result := GetAttribute('title');
end;

procedure THTMLElement.SetTitle(const AValue: string);
begin
  SetAttribute('title', AValue);
end;

function THTMLElement.GetHidden(): Boolean;
begin
  Result := HasAttribute('hidden');
end;

procedure THTMLElement.SetHidden(const AValue: Boolean);
begin
  if AValue then
    SetAttribute('hidden', '')
  else
    RemoveAttribute('hidden');
end;

function THTMLElement.GetStyle(): string;
begin
  Result := GetAttribute('style');
end;

procedure THTMLElement.SetStyle(const AValue: string);
begin
  SetAttribute('style', AValue);
end;

function THTMLElement.GetInnerHTML(): string;
var
  I: Int32;
  child: TXMLNode;
begin
  Result := '';
  for I := 0 to ChildCount - 1 do
  begin
    child := Children[I];
    if child is THTMLElement then
      Result := Result + THTMLElement(child).ToHTML()
    else if child is THTMLTextNode then
      Result := Result + THTMLTextNode(child).ToHTML()
    else if child is TXMLTextNode then
      Result := Result + HTMLEncode(TXMLTextNode(child).Text)
    else if child is THTMLComment then
      Result := Result + THTMLComment(child).ToHTML()
    else if child is TXMLComment then
      Result := Result + '<!--' + TXMLComment(child).Text + '-->'
    else
      Result := Result + child.ToXML();
  end;
end;

procedure THTMLElement.SetInnerHTML(const AValue: string);
var
  I: Int32;
  parsedList: TObjectList;
begin
  // Remove existing children
  while ChildCount > 0 do
    RemoveChild(Children[ChildCount - 1]);

  // Parse new content
  if Assigned(HTMLFragmentParser) then
  begin
    parsedList := HTMLFragmentParser(AValue, Self);
    if Assigned(parsedList) then
    begin
      try
        for I := 0 to parsedList.Count - 1 do
          AppendChild(TXMLNode(parsedList[I]));
      finally
        parsedList := nil;
      end;
    end;
  end
  else
  begin
    // Fallback: simple text node
    AppendChild(THTMLTextNode.Create(AValue));
  end;
end;

function THTMLElement.GetOuterHTML(): string;
begin
  Result := ToHTML();
end;

function THTMLElement.GetInnerText(): string;
begin
  Result := GetTextContent();
end;

procedure THTMLElement.SetInnerText(const AValue: string);
begin
  SetTextContent(AValue);
end;

function THTMLElement.ToHTML(): string;
var
  I: Int32;
  attr: TXMLAttribute;
begin
  Result := '<' + TagName;

  for I := 0 to AttributeCount - 1 do
  begin
    attr := Attributes[I];
    if attr.Value = '' then
      Result := Result + ' ' + attr.Name
    else
      Result := Result + ' ' + attr.Name + '="' + HTMLEncode(attr.Value) + '"';
  end;

  if IsHTMLVoidElement(TagName) then
  begin
    Result := Result + '>';
    Exit;
  end;

  Result := Result + '>' + GetInnerHTML() + '</' + TagName + '>';
end;

function THTMLElement.HasClass(const AClassName: string): Boolean;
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
    if (I > TokenStart) and SameText(Copy(ClsStr, TokenStart, I - TokenStart), AClassName) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

function THTMLElement.GetElementsByClassName(const AClassName: string; const AResults: TObjectList): TObjectList;
var
  I: Int32;
  child: TXMLNode;
  elem: THTMLElement;
begin
  if Assigned(AResults) then
    Result := AResults
  else
    Result := TObjectList.Create(False);

  for I := 0 to ChildCount - 1 do
  begin
    child := Children[I];
    if child is THTMLElement then
    begin
      elem := THTMLElement(child);
      if elem.HasClass(AClassName) then
        Result.Add(elem);
      elem.GetElementsByClassName(AClassName, Result);
    end;
  end;
end;

function THTMLElement.QuerySelector(const ASelector: string): THTMLElement;
var
  list: TObjectList;
begin
  Result := nil;
  list := QuerySelectorAll(ASelector);
  try
    if (list <> nil) and (list.Count > 0) then
      Result := THTMLElement(list[0]);
  finally
    list := nil;
  end;
end;

function THTMLElement.QuerySelectorAll(const ASelector: string; const AResults: TObjectList): TObjectList;
var
  selList: TCSSSelectorList;

  procedure WalkAndMatch(AElem: THTMLElement);
  var
    I: Int32;
    ch: TXMLNode;
    childElem: THTMLElement;
    spec: TCSSSpecificity;
  begin
    for I := 0 to AElem.ChildCount - 1 do
    begin
      ch := AElem.Children[I];
      if ch is THTMLElement then
      begin
        childElem := THTMLElement(ch);
        if MatchesSelectorList(selList, childElem as ICSSElement, spec) then
          Result.Add(childElem);
        WalkAndMatch(childElem);
      end;
    end;
  end;

begin
  if Assigned(AResults) then
    Result := AResults
  else
    Result := TObjectList.Create(False);

  selList := ParseSelectorListFromCSS(ASelector);
  if not Assigned(selList) then Exit;
  try
    WalkAndMatch(Self);
  finally
    selList := nil;
  end;
end;

// ── Specialized Elements ─────────────────────────────────────────────────────

function THTMLAnchorElement.GetHref(): string;
begin
  Result := GetAttribute('href');
end;

procedure THTMLAnchorElement.SetHref(const AValue: string);
begin
  SetAttribute('href', AValue);
end;

function THTMLAnchorElement.GetTarget(): string;
begin
  Result := GetAttribute('target');
end;

procedure THTMLAnchorElement.SetTarget(const AValue: string);
begin
  SetAttribute('target', AValue);
end;

function THTMLImageElement.GetSrc(): string;
begin
  Result := GetAttribute('src');
end;

procedure THTMLImageElement.SetSrc(const AValue: string);
begin
  SetAttribute('src', AValue);
end;

function THTMLImageElement.GetAlt(): string;
begin
  Result := GetAttribute('alt');
end;

procedure THTMLImageElement.SetAlt(const AValue: string);
begin
  SetAttribute('alt', AValue);
end;

function THTMLImageElement.GetWidth(): Int32;
begin
  Result := StrToIntDef(GetAttribute('width'), 0);
end;

procedure THTMLImageElement.SetWidth(const AValue: Int32);
begin
  SetAttribute('width', IntToStr(AValue));
end;

function THTMLImageElement.GetHeight(): Int32;
begin
  Result := StrToIntDef(GetAttribute('height'), 0);
end;

procedure THTMLImageElement.SetHeight(const AValue: Int32);
begin
  SetAttribute('height', IntToStr(AValue));
end;

function THTMLInputElement.GetInputType(): string;
begin
  Result := GetAttribute('type');
  if Result = '' then Result := 'text';
end;

procedure THTMLInputElement.SetInputType(const AValue: string);
begin
  SetAttribute('type', AValue);
end;

function THTMLInputElement.GetValue(): string;
begin
  Result := GetAttribute('value');
end;

procedure THTMLInputElement.SetValue(const AValue: string);
begin
  SetAttribute('value', AValue);
end;

function THTMLInputElement.GetName(): string;
begin
  Result := GetAttribute('name');
end;

procedure THTMLInputElement.SetName(const AValue: string);
begin
  SetAttribute('name', AValue);
end;

function THTMLInputElement.GetChecked(): Boolean;
begin
  Result := HasAttribute('checked');
end;

procedure THTMLInputElement.SetChecked(const AValue: Boolean);
begin
  if AValue then
    SetAttribute('checked', '')
  else
    RemoveAttribute('checked');
end;

function THTMLInputElement.GetDisabled(): Boolean;
begin
  Result := HasAttribute('disabled');
end;

procedure THTMLInputElement.SetDisabled(const AValue: Boolean);
begin
  if AValue then
    SetAttribute('disabled', '')
  else
    RemoveAttribute('disabled');
end;

function THTMLInputElement.GetPlaceholder(): string;
begin
  Result := GetAttribute('placeholder');
end;

procedure THTMLInputElement.SetPlaceholder(const AValue: string);
begin
  SetAttribute('placeholder', AValue);
end;

function THTMLButtonElement.GetButtonType(): string;
begin
  Result := GetAttribute('type');
  if Result = '' then Result := 'submit';
end;

procedure THTMLButtonElement.SetButtonType(const AValue: string);
begin
  SetAttribute('type', AValue);
end;

function THTMLButtonElement.GetDisabled(): Boolean;
begin
  Result := HasAttribute('disabled');
end;

procedure THTMLButtonElement.SetDisabled(const AValue: Boolean);
begin
  if AValue then
    SetAttribute('disabled', '')
  else
    RemoveAttribute('disabled');
end;

constructor THTMLHeadingElement.Create(const ATagName: string; const ALevel: Int32);
begin
  inherited Create(ATagName);
  FLevel := ALevel;
end;

function THTMLTableElement.GetRows(): TObjectList;
var
  I, J: Int32;
  child, subChild: TXMLNode;
begin
  Result := TObjectList.Create(False);
  for I := 0 to ChildCount - 1 do
  begin
    child := Children[I];
    if (child is THTMLElement) and (THTMLElement(child).TagName = 'tr') then
      Result.Add(child)
    else if (child is THTMLElement) and ((THTMLElement(child).TagName = 'tbody') or
                                         (THTMLElement(child).TagName = 'thead') or
                                         (THTMLElement(child).TagName = 'tfoot')) then
    begin
      for J := 0 to child.ChildCount - 1 do
      begin
        subChild := child.Children[J];
        if (subChild is THTMLElement) and (THTMLElement(subChild).TagName = 'tr') then
          Result.Add(subChild);
      end;
    end;
  end;
end;

function THTMLTableRowElement.GetCells(): TObjectList;
var
  I: Int32;
  child: TXMLNode;
  elem: THTMLElement;
begin
  Result := TObjectList.Create(False);
  for I := 0 to ChildCount - 1 do
  begin
    child := Children[I];
    if child is THTMLElement then
    begin
      elem := THTMLElement(child);
      if (elem.TagName = 'td') or (elem.TagName = 'th') then
        Result.Add(elem);
    end;
  end;
end;

function THTMLTableRowElement.GetRowIndex(): Int32;
var
  p: TXMLNode;
  I, idx: Int32;
begin
  Result := -1;
  p := Parent;
  if not Assigned(p) then Exit;

  idx := 0;
  for I := 0 to p.ChildCount - 1 do
  begin
    if p.Children[I] = Self then
      Exit(idx);
    if (p.Children[I] is THTMLElement) and (THTMLElement(p.Children[I]).TagName = 'tr') then
      Inc(idx);
  end;
end;

function THTMLTableCellElement.GetColSpan(): Int32;
begin
  Result := StrToIntDef(GetAttribute('colspan'), 1);
  if Result < 1 then Result := 1;
end;

procedure THTMLTableCellElement.SetColSpan(const AValue: Int32);
begin
  SetAttribute('colspan', IntToStr(AValue));
end;

function THTMLTableCellElement.GetRowSpan(): Int32;
begin
  Result := StrToIntDef(GetAttribute('rowspan'), 1);
  if Result < 1 then Result := 1;
end;

procedure THTMLTableCellElement.SetRowSpan(const AValue: Int32);
begin
  SetAttribute('rowspan', IntToStr(AValue));
end;

function THTMLTableCellElement.GetCellIndex(): Int32;
var
  p: TXMLNode;
  I, idx: Int32;
  elem: THTMLElement;
begin
  Result := -1;
  p := Parent;
  if not Assigned(p) then Exit;

  idx := 0;
  for I := 0 to p.ChildCount - 1 do
  begin
    if p.Children[I] = Self then
      Exit(idx);
    if p.Children[I] is THTMLElement then
    begin
      elem := THTMLElement(p.Children[I]);
      if (elem.TagName = 'td') or (elem.TagName = 'th') then
        Inc(idx);
    end;
  end;
end;

function THTMLScriptElement.GetSrc(): string;
begin
  Result := GetAttribute('src');
end;

procedure THTMLScriptElement.SetSrc(const AValue: string);
begin
  SetAttribute('src', AValue);
end;

function THTMLScriptElement.GetScriptType(): string;
begin
  Result := GetAttribute('type');
end;

procedure THTMLScriptElement.SetScriptType(const AValue: string);
begin
  SetAttribute('type', AValue);
end;

function THTMLStyleElement.GetStyleType(): string;
begin
  Result := GetAttribute('type');
end;

procedure THTMLStyleElement.SetStyleType(const AValue: string);
begin
  SetAttribute('type', AValue);
end;

function THTMLStyleElement.GetMedia(): string;
begin
  Result := GetAttribute('media');
end;

procedure THTMLStyleElement.SetMedia(const AValue: string);
begin
  SetAttribute('media', AValue);
end;

// ── THTMLDocument ────────────────────────────────────────────────────────────

constructor THTMLDocument.Create();
begin
  inherited Create();
  FDocTypeStr := '<!DOCTYPE html>';
end;

function THTMLDocument.GetDocumentElementHTML(): THTMLElement;
var
  elem: TXMLElement;
begin
  elem := inherited GetDocumentElement();
  if Assigned(elem) and (elem is THTMLElement) then
    Result := THTMLElement(elem)
  else
    Result := nil;
end;

procedure THTMLDocument.SetDocumentElementHTML(const AElem: THTMLElement);
var
  CurRoot: TXMLElement;
begin
  CurRoot := inherited GetDocumentElement();
  if CurRoot <> nil then
    RemoveChild(CurRoot);
  if AElem <> nil then
    AppendChild(AElem);
end;

function THTMLDocument.GetHead(): THTMLElement;
var
  docElem: THTMLElement;
  I: Int32;
  child: TXMLNode;
begin
  Result := nil;
  docElem := DocumentElement;
  if not Assigned(docElem) then Exit;

  for I := 0 to docElem.ChildCount - 1 do
  begin
    child := docElem.Children[I];
    if (child is THTMLElement) and (THTMLElement(child).TagName = 'head') then
      Exit(THTMLElement(child));
  end;
end;

function THTMLDocument.GetBody(): THTMLElement;
var
  docElem: THTMLElement;
  I: Int32;
  child: TXMLNode;
begin
  Result := nil;
  docElem := DocumentElement;
  if not Assigned(docElem) then Exit;

  for I := 0 to docElem.ChildCount - 1 do
  begin
    child := docElem.Children[I];
    if (child is THTMLElement) and (THTMLElement(child).TagName = 'body') then
      Exit(THTMLElement(child));
  end;
end;

function THTMLDocument.GetTitle(): string;
var
  h: THTMLElement;
  I: Int32;
  child: TXMLNode;
begin
  Result := '';
  h := Head;
  if not Assigned(h) then Exit;

  for I := 0 to h.ChildCount - 1 do
  begin
    child := h.Children[I];
    if (child is THTMLElement) and (THTMLElement(child).TagName = 'title') then
      Exit(THTMLElement(child).GetTextContent());
  end;
end;

procedure THTMLDocument.SetTitle(const ATitle: string);
var
  h, titleElem, docElem: THTMLElement;
  I: Int32;
  child: TXMLNode;
begin
  h := Head;
  if not Assigned(h) then
  begin
    docElem := GetDocumentElementHTML();
    if not Assigned(docElem) then
    begin
      docElem := CreateElement('html');
      SetDocumentElementHTML(docElem);
    end;
    h := CreateElement('head');
    docElem.InsertBefore(h, docElem.FirstChild);
  end;

  titleElem := nil;
  for I := 0 to h.ChildCount - 1 do
  begin
    child := h.Children[I];
    if (child is THTMLElement) and (THTMLElement(child).TagName = 'title') then
    begin
      titleElem := THTMLElement(child);
      Break;
    end;
  end;

  if not Assigned(titleElem) then
  begin
    titleElem := CreateElement('title');
    h.AppendChild(titleElem);
  end;

  titleElem.SetTextContent(ATitle);
end;

function CreateHTMLElement(const ATagName: string): THTMLElement;
var
  T: string;
begin
  T := LowerCase(ATagName);
  if T = 'a' then
    Result := THTMLAnchorElement.Create(T)
  else if T = 'img' then
    Result := THTMLImageElement.Create(T)
  else if T = 'input' then
    Result := THTMLInputElement.Create(T)
  else if T = 'button' then
    Result := THTMLButtonElement.Create(T)
  else if T = 'p' then
    Result := THTMLParagraphElement.Create(T)
  else if T = 'table' then
    Result := THTMLTableElement.Create(T)
  else if T = 'tr' then
    Result := THTMLTableRowElement.Create(T)
  else if (T = 'td') or (T = 'th') then
    Result := THTMLTableCellElement.Create(T)
  else if T = 'script' then
    Result := THTMLScriptElement.Create(T)
  else if T = 'style' then
    Result := THTMLStyleElement.Create(T)
  else if (Length(T) = 2) and (T[0] = Ord('h')) and (T[1] >= Ord('1')) and (T[1] <= Ord('6')) then
    Result := THTMLHeadingElement.Create(T, T[1] - Ord('0'))
  else
    Result := THTMLElement.Create(T);
end;

function THTMLDocument.CreateElement(const ATagName: string): THTMLElement;
begin
  Result := CreateHTMLElement(ATagName);
end;

function THTMLDocument.CreateTextNode(const AText: string): THTMLTextNode;
begin
  Result := THTMLTextNode.Create(AText);
end;

function THTMLDocument.CreateComment(const AComment: string): THTMLComment;
begin
  Result := THTMLComment.Create(AComment);
end;

function THTMLDocument.GetElementById(const AId: string): THTMLElement;
var
  docElem: THTMLElement;
  elem: TXMLElement;
begin
  Result := nil;
  docElem := DocumentElement;
  if not Assigned(docElem) then Exit;

  elem := docElem.FindElementById(AId);
  if Assigned(elem) and (elem is THTMLElement) then
    Result := THTMLElement(elem);
end;

function THTMLDocument.GetElementsByTagName(const ATagName: string; const AResults: TObjectList): TObjectList;
var
  docElem: THTMLElement;
begin
  if Assigned(AResults) then
    Result := AResults
  else
    Result := TObjectList.Create(False);

  docElem := DocumentElement;
  if not Assigned(docElem) then Exit;

  if (ATagName = '*') or (docElem.TagName = LowerCase(ATagName)) then
    Result.Add(docElem);

  docElem.GetElementsByTagName(LowerCase(ATagName), Result);
end;

function THTMLDocument.GetElementsByClassName(const AClassName: string; const AResults: TObjectList): TObjectList;
var
  docElem: THTMLElement;
begin
  if Assigned(AResults) then
    Result := AResults
  else
    Result := TObjectList.Create(False);

  docElem := DocumentElement;
  if not Assigned(docElem) then Exit;

  if docElem.HasClass(AClassName) then
    Result.Add(docElem);

  docElem.GetElementsByClassName(AClassName, Result);
end;

function THTMLDocument.QuerySelector(const ASelector: string): THTMLElement;
var
  list: TObjectList;
begin
  Result := nil;
  list := QuerySelectorAll(ASelector);
  try
    if (list <> nil) and (list.Count > 0) then
      Result := THTMLElement(list[0]);
  finally
    list := nil;
  end;
end;

function THTMLDocument.QuerySelectorAll(const ASelector: string; const AResults: TObjectList): TObjectList;
var
  docElem: THTMLElement;
  selList: TCSSSelectorList;
  spec: TCSSSpecificity;
begin
  if Assigned(AResults) then
    Result := AResults
  else
    Result := TObjectList.Create(False);

  docElem := DocumentElement;
  if not Assigned(docElem) then Exit;

  selList := ParseSelectorListFromCSS(ASelector);
  if not Assigned(selList) then Exit;
  try
    if MatchesSelectorList(selList, docElem as ICSSElement, spec) then
      Result.Add(docElem);
    docElem.QuerySelectorAll(ASelector, Result);
  finally
    selList := nil;
  end;
end;

function THTMLDocument.ToHTML(): string;
var
  docElem: THTMLElement;
begin
  Result := FDocTypeStr;
  if Result <> '' then Result := Result + LineEnding;

  docElem := DocumentElement;
  if Assigned(docElem) then
    Result := Result + docElem.ToHTML();
end;

end.
