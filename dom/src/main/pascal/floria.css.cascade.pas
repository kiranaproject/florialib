unit Floria.CSS.Cascade;

// Floria.CSS.Cascade
// ==================
// CSS selector matching and cascading style resolution engine for Floria.
//
// Features:
//   - ICSSElement interface: toolkit-agnostic element contract
//   - TCSSMockElement: concrete element node tree for testing and headless UI
//   - Selector matching: right-to-left evaluation of complex selectors
//     (tag, class, id, attribute operators, pseudo-classes, and all combinators:
//      child '>', descendant ' ', adjacent '+', general sibling '~')
//   - Cascading resolution (TCSSStyleResolver):
//     - Specificity ordering (A, B, C)
//     - Source order resolution
//     - !important flag precedence
//     - Inheritance of CSS properties from parent style blocks


interface

uses
  Classes, Contnrs, SysUtils, Generics.Collections,
  Floria.CSS.Types, Floria.CSS.AST, Floria.CSS.Parser,
  Floria.CSS.Values, Floria.CSS.Properties, Floria.CSS.Selectors;

type
  // ── Element Interface ─────────────────────────────────────────────────────

  ICSSElement = interface
    function GetTagName(): string;
    function GetId(): string;
    function HasClass(const AClass: string): Boolean;
    function HasAttribute(const AName: string): Boolean;
    function GetAttribute(const AName: string): string;
    function GetParent(): ICSSElement;
    function GetPreviousSibling(): ICSSElement;
    function GetChildIndex(): Int32;   // 1-based index among siblings
    function GetSiblingCount(): Int32;
    function IsHovered(): Boolean;
    function IsFocused(): Boolean;
    function IsActive(): Boolean;
    function IsDisabled(): Boolean;
    function IsChecked(): Boolean;
  end;

  // ── Concrete Mock Element ─────────────────────────────────────────────────
  // Implements ICSSElement for headless styling and unit testing.

  TCSSMockElement = class(TObject, ICSSElement)
  private
    FTagName    : string;
    FId         : string;
    FClasses    : TStringList;
    FAttributes : TDictionary<string, string>;
    FParent     : TCSSMockElement;
    FChildren   : TObjectList; // owns children
    FHovered    : Boolean;
    FFocused    : Boolean;
    FActive     : Boolean;
    FDisabled   : Boolean;
    FChecked    : Boolean;

    // ICSSElement implementation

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
  public
    constructor Create(const ATagName: string; const AId: string = '');
    destructor Destroy(); override;

    procedure AddClass(const AClass: string);
    procedure SetAttribute(const AName, AValue: string);
    procedure AppendChild(const AChild: TCSSMockElement);

    procedure SetHovered(const AVal: Boolean);
    procedure SetFocused(const AVal: Boolean);
    procedure SetActive(const AVal: Boolean);
    procedure SetDisabled(const AVal: Boolean);
    procedure SetChecked(const AVal: Boolean);

    property TagName : string read FTagName write FTagName;
    property Id      : string read FId      write FId;
  end;

  // ── Cascading Style Resolver ──────────────────────────────────────────────

  TCSSStyleResolver = class(TObject)
  private
    FStylesheets     : TObjectList; // owns TCSSStylesheet
    FCompiledRules   : TObjectList; // owns TCSSCompiledRule
    FCompiledDirty   : Boolean;
    FCompiledRuleCnt : Int32;

    procedure InvalidateCompiled();
    procedure EnsureCompiled();
  public
    constructor Create();
    destructor Destroy(); override;

    procedure AddStylesheet(const ASheet: TCSSStylesheet);
    procedure AddCSS(const ACSS: string);
    procedure Clear();

    function ResolveStyle(const AElement: ICSSElement; const AParentStyle: TCSSStyleBlock = nil): TCSSStyleBlock;
  end;

// ── Selector Matching Helpers ───────────────────────────────────────────────

function MatchesCompoundSelector(const ACompound: TCSSCompoundSelector; const AElement: ICSSElement): Boolean;
function MatchesComplexSelector(const AComplex: TCSSComplexSelector; const AElement: ICSSElement): Boolean;
function MatchesSelectorList(const AList: TCSSSelectorList; const AElement: ICSSElement; out ABestSpecificity: TCSSSpecificity): Boolean;

implementation

// ── TCSSMockElement ─────────────────────────────────────────────────────────

constructor TCSSMockElement.Create(const ATagName: string; const AId: string);
begin
  inherited Create();
  FTagName    := ATagName;
  FId         := AId;
  FClasses    := TStringList.Create();
  FAttributes := TDictionary<string, string>.Create();
  FChildren   := TObjectList.Create(True); // owns children
  FParent     := nil;
  FHovered    := False;
  FFocused    := False;
  FActive     := False;
  FDisabled   := False;
  FChecked    := False;
end;

destructor TCSSMockElement.Destroy();
begin
  FChildren := nil;
  FClasses := nil;
  FAttributes := nil;
  inherited Destroy();
end;

function TCSSMockElement.GetTagName(): string;
begin
  Result := FTagName;
end;

function TCSSMockElement.GetId(): string;
begin
  Result := FId;
end;

function TCSSMockElement.HasClass(const AClass: string): Boolean;
begin
  Result := FClasses.IndexOf(AClass) >= 0;
end;

function TCSSMockElement.HasAttribute(const AName: string): Boolean;
begin
  Result := FAttributes.ContainsKey(AName);
end;

function TCSSMockElement.GetAttribute(const AName: string): string;
begin
  if not FAttributes.TryGetValue(AName, Result) then
    Result := '';
end;

function TCSSMockElement.GetParent(): ICSSElement;
begin
  Result := FParent;
end;

function TCSSMockElement.GetPreviousSibling(): ICSSElement;
var
  Idx: Int32;
begin
  Result := nil;
  if FParent = nil then
    Exit;
  Idx := FParent.FChildren.IndexOf(Self);
  if Idx > 0 then
    Result := TCSSMockElement(FParent.FChildren[Idx - 1]);
end;

function TCSSMockElement.GetChildIndex(): Int32;
begin
  Result := 1;
  if FParent <> nil then
    Result := FParent.FChildren.IndexOf(Self) + 1;
end;

function TCSSMockElement.GetSiblingCount(): Int32;
begin
  Result := 1;
  if FParent <> nil then
    Result := FParent.FChildren.Count;
end;

function TCSSMockElement.IsHovered(): Boolean;
begin
  Result := FHovered;
end;

function TCSSMockElement.IsFocused(): Boolean;
begin
  Result := FFocused;
end;

function TCSSMockElement.IsActive(): Boolean;
begin
  Result := FActive;
end;

function TCSSMockElement.IsDisabled(): Boolean;
begin
  Result := FDisabled;
end;

function TCSSMockElement.IsChecked(): Boolean;
begin
  Result := FChecked;
end;

procedure TCSSMockElement.AddClass(const AClass: string);
begin
  if FClasses.IndexOf(AClass) < 0 then
    FClasses.Add(AClass);
end;

procedure TCSSMockElement.SetAttribute(const AName, AValue: string);
begin
  FAttributes[AName] := AValue;
end;

procedure TCSSMockElement.AppendChild(const AChild: TCSSMockElement);
begin
  if AChild <> nil then
  begin
    AChild.FParent := Self;
    FChildren.Add(AChild);
  end;
end;

procedure TCSSMockElement.SetHovered(const AVal: Boolean);
begin
  FHovered := AVal;
end;

procedure TCSSMockElement.SetFocused(const AVal: Boolean);
begin
  FFocused := AVal;
end;

procedure TCSSMockElement.SetActive(const AVal: Boolean);
begin
  FActive := AVal;
end;

procedure TCSSMockElement.SetDisabled(const AVal: Boolean);
begin
  FDisabled := AVal;
end;

procedure TCSSMockElement.SetChecked(const AVal: Boolean);
begin
  FChecked := AVal;
end;

// ── Matching Engine ─────────────────────────────────────────────────────────

function MatchAttribute(const AAttr: TCSSAttributeSelector; const AElement: ICSSElement): Boolean;
var
  AttrVal: string;
  TargetVal: string;
  I, Len, TokenStart: Int32;
  B: Byte;
begin
  Result := False;
  if not AElement.HasAttribute(AAttr.Name) then
    Exit;

  if AAttr.Op = caoExists then
  begin
    Result := True;
    Exit;
  end;

  AttrVal := AElement.GetAttribute(AAttr.Name);
  TargetVal := AAttr.Value;

  case AAttr.Op of
    caoEquals:
      Result := AttrVal = TargetVal;

    caoIncludes:
    begin
      // Space-separated list containing word
      Len := Length(AttrVal);
      I := 0;
      while I < Len do
      begin
        while (I < Len) and ((AttrVal[I] = Ord(' ')) or (AttrVal[I] = 9) or (AttrVal[I] = 10) or (AttrVal[I] = 13)) do
          Inc(I);
        TokenStart := I;
        while I < Len do
        begin
          B := AttrVal[I];
          if (B = Ord(' ')) or (B = 9) or (B = 10) or (B = 13) then Break;
          Inc(I);
        end;
        if (I > TokenStart) and (Copy(AttrVal, TokenStart, I - TokenStart) = TargetVal) then
        begin
          Result := True;
          Break;
        end;
      end;
    end;

    caoDashMatch:
    begin
      // Exactly targetVal or starts with targetVal + '-'
      Result := (AttrVal = TargetVal) or
                ((Length(AttrVal) > Length(TargetVal)) and
                 (Copy(AttrVal, 0, Length(TargetVal) + 1) = TargetVal + '-'));
    end;

    caoPrefix:
    begin
      Result := (Length(AttrVal) >= Length(TargetVal)) and
                (Copy(AttrVal, 0, Length(TargetVal)) = TargetVal);
    end;

    caoSuffix:
    begin
      Result := (Length(AttrVal) >= Length(TargetVal)) and
                (Copy(AttrVal, Length(AttrVal) - Length(TargetVal), Length(TargetVal)) = TargetVal);
    end;

    caoSubstring:
      Result := (TargetVal <> '') and (Pos(TargetVal, AttrVal) >= 0);
  end;
end;

function MatchPseudoClass(const APseudo: string; const AElement: ICSSElement): Boolean;
var
  Low: string;
begin
  Low := LowerCase(Trim(APseudo));
  if Low = 'hover' then Result := AElement.IsHovered()
  else if Low = 'focus' then Result := AElement.IsFocused()
  else if Low = 'active' then Result := AElement.IsActive()
  else if Low = 'disabled' then Result := AElement.IsDisabled()
  else if Low = 'checked' then Result := AElement.IsChecked()
  else if Low = 'first-child' then Result := AElement.GetChildIndex() = 1
  else if Low = 'last-child' then Result := AElement.GetChildIndex() = AElement.GetSiblingCount()
  else if Low = 'only-child' then Result := AElement.GetSiblingCount() = 1
  else if Low = 'root' then Result := (AElement.GetParent() = nil) or SameText(AElement.GetTagName(), 'window') or SameText(AElement.GetTagName(), 'root') or SameText(AElement.GetTagName(), 'html')
  else Result := False;
end;

function MatchesCompoundSelector(const ACompound: TCSSCompoundSelector; const AElement: ICSSElement): Boolean;
var
  I: Int32;
begin
  Result := False;
  if (ACompound = nil) or (AElement = nil) then
    Exit;

  // Tag name / universal
  if not ACompound.Universal then
  begin
    if (ACompound.TagName <> '') and
       (LowerCase(ACompound.TagName) <> LowerCase(AElement.GetTagName())) then
      Exit;
  end;

  // ID selector
  if (ACompound.Id <> '') and (ACompound.Id <> AElement.GetId()) then
    Exit;

  // Class selectors
  for I := 0 to ACompound.Classes.Count - 1 do
  begin
    if not AElement.HasClass(ACompound.Classes[I]) then
      Exit;
  end;

  // Attribute selectors
  for I := 0 to ACompound.AttributeCount - 1 do
  begin
    if not MatchAttribute(ACompound.Attributes[I], AElement) then
      Exit;
  end;

  // Pseudo-classes
  for I := 0 to ACompound.PseudoClasses.Count - 1 do
  begin
    if not MatchPseudoClass(ACompound.PseudoClasses[I], AElement) then
      Exit;
  end;

  Result := True;
end;

function MatchesComplexSelector(const AComplex: TCSSComplexSelector; const AElement: ICSSElement): Boolean;
var
  CompIdx   : Int32;
  CurElem   : ICSSElement;
  TargetComp: TCSSCompoundSelector;
  Comb      : TCSSCombinator;
  Matched   : Boolean;
begin
  Result := False;
  if (AComplex = nil) or (AComplex.Count = 0) or (AElement = nil) then
    Exit;

  // Right-most compound selector must match the current element
  CompIdx := AComplex.Count - 1;
  TargetComp := AComplex[CompIdx];
  if not MatchesCompoundSelector(TargetComp, AElement) then
    Exit;

  // If it's a single compound selector, we're done
  if CompIdx = 0 then
  begin
    Result := True;
    Exit;
  end;

  CurElem := AElement;

  // Walk backwards from right to left
  while CompIdx > 0 do
  begin
    Dec(CompIdx);
    TargetComp := AComplex[CompIdx];
    Comb := TargetComp.Combinator;

    case Comb of
      ccChild: // '>' direct parent
      begin
        CurElem := CurElem.GetParent();
        if (CurElem = nil) or (not MatchesCompoundSelector(TargetComp, CurElem)) then
          Exit;
      end;

      ccDescendant: // ' ' any ancestor
      begin
        Matched := False;
        CurElem := CurElem.GetParent();
        while CurElem <> nil do
        begin
          if MatchesCompoundSelector(TargetComp, CurElem) then
          begin
            Matched := True;
            Break;
          end;
          CurElem := CurElem.GetParent();
        end;
        if not Matched then
          Exit;
      end;

      ccAdjacentSibling: // '+' immediately preceding sibling
      begin
        CurElem := CurElem.GetPreviousSibling();
        if (CurElem = nil) or (not MatchesCompoundSelector(TargetComp, CurElem)) then
          Exit;
      end;

      ccGeneralSibling: // '~' any preceding sibling
      begin
        Matched := False;
        CurElem := CurElem.GetPreviousSibling();
        while CurElem <> nil do
        begin
          if MatchesCompoundSelector(TargetComp, CurElem) then
          begin
            Matched := True;
            Break;
          end;
          CurElem := CurElem.GetPreviousSibling();
        end;
        if not Matched then
          Exit;
      end;
    else
      Exit;
    end;
  end;

  Result := True;
end;

function MatchesSelectorList(const AList: TCSSSelectorList; const AElement: ICSSElement; out ABestSpecificity: TCSSSpecificity): Boolean;
var
  I   : Int32;
  Spec: TCSSSpecificity;
begin
  Result := False;
  ABestSpecificity := TCSSSpecificity.Zero();

  if (AList = nil) or (AElement = nil) then
    Exit;

  for I := 0 to AList.Count - 1 do
  begin
    if MatchesComplexSelector(AList[I], AElement) then
    begin
      Spec := AList[I].CalculateSpecificity();
      if (not Result) or (Spec.CompareTo(ABestSpecificity) > 0) then
        ABestSpecificity := Spec;
      Result := True;
    end;
  end;
end;

// ── TCSSStyleResolver ───────────────────────────────────────────────────────

type
  TCSSCompiledSelectorInfo = record
    Complex         : TCSSComplexSelector;
    Spec            : TCSSSpecificity;
    RightTagLower   : string;
    RightId         : string;
    RightFirstClass : string;
    IsPureSimple    : Boolean;
  end;

  TCSSCompiledRule = class(TObject)
  public
    SelList         : TCSSSelectorList;
    Block           : TCSSStyleBlock;
    Selectors       : array of TCSSCompiledSelectorInfo;
    SourceOrder     : Int32;
    HasSingleSel    : Boolean;
    FastTagLower    : string;
    FastId          : string;
    FastFirstClass  : string;
    FastIsPureSimple: Boolean;

    constructor Create(const ARule: TCSSQualifiedRule; const ASourceOrder: Int32);
    destructor Destroy(); override;
    function Matches(const AElement: ICSSElement; const AElemTagLower, AElemId: string; out ABestSpec: TCSSSpecificity): Boolean;
  end;

  TCSSWinDecl = record
    HasWin      : Boolean;
    Value       : TCSSPropertyValue;
    Important   : Boolean;
    Specificity : TCSSSpecificity;
    SourceOrder : Int32;
  end;

  TCSSCustomWinDecl = record
    CustomName  : string;
    Value       : TCSSPropertyValue;
    Important   : Boolean;
    Specificity : TCSSSpecificity;
    SourceOrder : Int32;
  end;

constructor TCSSCompiledRule.Create(const ARule: TCSSQualifiedRule; const ASourceOrder: Int32);
var
  I        : Int32;
  Complex  : TCSSComplexSelector;
  RightComp: TCSSCompoundSelector;
begin
  inherited Create();
  SourceOrder := ASourceOrder;
  SelList := ParseSelectorList(ARule.Prelude);
  Block := TCSSStyleBlock.FromDeclarationList(ARule.Declarations, True);

  SetLength(Selectors, SelList.Count);
  for I := 0 to SelList.Count - 1 do
  begin
    Complex := SelList[I];
    Selectors[I].Complex := Complex;
    Selectors[I].Spec := Complex.CalculateSpecificity();
    Selectors[I].RightTagLower := '';
    Selectors[I].RightId := '';
    Selectors[I].RightFirstClass := '';
    Selectors[I].IsPureSimple := False;

    if Complex.Count > 0 then
    begin
      RightComp := Complex[Complex.Count - 1];
      if (not RightComp.Universal) and (RightComp.TagName <> '') then
        Selectors[I].RightTagLower := LowerCase(RightComp.TagName);
      Selectors[I].RightId := RightComp.Id;
      if RightComp.Classes.Count > 0 then
        Selectors[I].RightFirstClass := RightComp.Classes[0];
      Selectors[I].IsPureSimple :=
        (Complex.Count = 1) and
        (RightComp.Classes.Count <= 1) and
        (RightComp.AttributeCount = 0) and
        (RightComp.PseudoClasses.Count = 0);
    end;
  end;

  HasSingleSel := SelList.Count = 1;
  if HasSingleSel then
  begin
    FastTagLower := Selectors[0].RightTagLower;
    FastId := Selectors[0].RightId;
    FastFirstClass := Selectors[0].RightFirstClass;
    FastIsPureSimple := Selectors[0].IsPureSimple;
  end
  else
  begin
    FastTagLower := '';
    FastId := '';
    FastFirstClass := '';
    FastIsPureSimple := False;
  end;
end;

destructor TCSSCompiledRule.Destroy();
begin
  SetLength(Selectors, 0);
  Block := nil;
  SelList := nil;
  inherited Destroy();
end;

function TCSSCompiledRule.Matches(const AElement: ICSSElement; const AElemTagLower, AElemId: string; out ABestSpec: TCSSSpecificity): Boolean;
var
  I   : Int32;
  Cnt : Int32;
begin
  Result := False;
  Cnt := Length(Selectors);
  if Cnt = 0 then
  begin
    ABestSpec := TCSSSpecificity.Zero();
    Exit;
  end;

  // Fast path when a rule has only a single complex selector
  if HasSingleSel then
  begin
    if (FastTagLower <> '') and (FastTagLower <> AElemTagLower) then
      Exit;
    if (FastId <> '') and (FastId <> AElemId) then
      Exit;
    if (FastFirstClass <> '') and (not AElement.HasClass(FastFirstClass)) then
      Exit;
    if FastIsPureSimple or MatchesComplexSelector(Selectors[0].Complex, AElement) then
    begin
      ABestSpec := Selectors[0].Spec;
      Result := True;
    end;
    Exit;
  end;

  ABestSpec := TCSSSpecificity.Zero();
  for I := 0 to Cnt - 1 do
  begin
    if (Selectors[I].RightTagLower <> '') and (Selectors[I].RightTagLower <> AElemTagLower) then
      Continue;
    if (Selectors[I].RightId <> '') and (Selectors[I].RightId <> AElemId) then
      Continue;
    if (Selectors[I].RightFirstClass <> '') and (not AElement.HasClass(Selectors[I].RightFirstClass)) then
      Continue;
    if Selectors[I].IsPureSimple or MatchesComplexSelector(Selectors[I].Complex, AElement) then
    begin
      if (not Result) or (Selectors[I].Spec.CompareTo(ABestSpec) > 0) then
        ABestSpec := Selectors[I].Spec;
      Result := True;
    end;
  end;
end;

constructor TCSSStyleResolver.Create();
begin
  inherited Create();
  FStylesheets := TObjectList.Create(True); // owns stylesheets
  FCompiledRules := TObjectList.Create(True); // owns TCSSCompiledRule
  FCompiledDirty := True;
  FCompiledRuleCnt := 0;
end;

destructor TCSSStyleResolver.Destroy();
begin
  FCompiledRules := nil;
  FStylesheets := nil;
  inherited Destroy();
end;

procedure TCSSStyleResolver.InvalidateCompiled();
begin
  FCompiledDirty := True;
  FCompiledRuleCnt := 0;
  FCompiledRules.Clear();
end;

procedure TCSSStyleResolver.EnsureCompiled();
var
  SheetIdx : Int32;
  Sheet    : TCSSStylesheet;
  RuleIdx  : Int32;
  TotalRaw : Int32;
  SourceSeq: Int32;
begin
  TotalRaw := 0;
  for SheetIdx := 0 to FStylesheets.Count - 1 do
    TotalRaw := TotalRaw + TCSSStylesheet(FStylesheets[SheetIdx]).Rules.Count;

  if (not FCompiledDirty) and (TotalRaw = FCompiledRuleCnt) then
    Exit;

  FCompiledRules.Clear();
  SourceSeq := 0;
  for SheetIdx := 0 to FStylesheets.Count - 1 do
  begin
    Sheet := TCSSStylesheet(FStylesheets[SheetIdx]);
    for RuleIdx := 0 to Sheet.Rules.Count - 1 do
    begin
      if not (TObject(Sheet.Rules[RuleIdx]) is TCSSQualifiedRule) then
        Continue;
      Inc(SourceSeq);
      FCompiledRules.Add(TCSSCompiledRule.Create(TCSSQualifiedRule(Sheet.Rules[RuleIdx]), SourceSeq));
    end;
  end;

  FCompiledRuleCnt := TotalRaw;
  FCompiledDirty := False;
end;

procedure TCSSStyleResolver.AddStylesheet(const ASheet: TCSSStylesheet);
begin
  if ASheet <> nil then
  begin
    FStylesheets.Add(ASheet);
    FCompiledDirty := True;
  end;
end;

procedure TCSSStyleResolver.AddCSS(const ACSS: string);
begin
  AddStylesheet(TCSSParser.FromCSS(ACSS));
end;

procedure TCSSStyleResolver.Clear();
begin
  FStylesheets.Clear();
  InvalidateCompiled();
end;

function TCSSStyleResolver.ResolveStyle(const AElement: ICSSElement; const AParentStyle: TCSSStyleBlock): TCSSStyleBlock;
var
  ResultBlock   : TCSSStyleBlock;
  RuleIdx       : Int32;
  CR            : TCSSCompiledRule;
  BestSpec      : TCSSSpecificity;
  ElemTagLower  : string;
  ElemId        : string;
  Winners       : array[TCSSPropertyId] of TCSSWinDecl;
  InheritedSeen : array[TCSSPropertyId] of Boolean;
  CustomWinners : array of TCSSCustomWinDecl;
  CustomCount   : Int32;
  CustomCap     : Int32;
  DIdx          : Int32;
  Decl          : TCSSStyleDeclaration;
  Prop          : TCSSPropertyId;
  Beats         : Boolean;
  Cmp           : Int32;
  I             : Int32;
  FoundCustom   : Boolean;
  ParentDecl    : TCSSStyleDeclaration;
begin
  ResultBlock := TCSSStyleBlock.Create();
  if AElement = nil then
  begin
    Result := ResultBlock;
    Exit;
  end;

  EnsureCompiled();

  for Prop := Low(TCSSPropertyId) to High(TCSSPropertyId) do
    Winners[Prop].HasWin := False;

  CustomCount := 0;
  CustomCap := 0;
  SetLength(CustomWinners, 0);

  ElemTagLower := LowerCase(AElement.GetTagName());
  ElemId := AElement.GetId();

  // 1. Collect winning declarations directly in SourceOrder without re-parsing
  for RuleIdx := 0 to FCompiledRules.Count - 1 do
  begin
    CR := TCSSCompiledRule(FCompiledRules[RuleIdx]);
    if not CR.Matches(AElement, ElemTagLower, ElemId, BestSpec) then
      Continue;

    for DIdx := 0 to CR.Block.Count - 1 do
    begin
      Decl := CR.Block[DIdx];
      Prop := Decl.PropertyId;

      if Prop = cpiCustom then
      begin
        FoundCustom := False;
        for I := 0 to CustomCount - 1 do
        begin
          if CustomWinners[I].CustomName = Decl.CustomName then
          begin
            FoundCustom := True;
            Beats := False;
            if Decl.Important <> CustomWinners[I].Important then
              Beats := Decl.Important
            else if BestSpec.CompareTo(CustomWinners[I].Specificity) >= 0 then
              Beats := True;

            if Beats then
            begin
              CustomWinners[I].Value := Decl.Value;
              CustomWinners[I].Important := Decl.Important;
              CustomWinners[I].Specificity := BestSpec;
              CustomWinners[I].SourceOrder := CR.SourceOrder;
            end;
            Break;
          end;
        end;

        if not FoundCustom then
        begin
          if CustomCount >= CustomCap then
          begin
            if CustomCap = 0 then CustomCap := 8 else CustomCap := CustomCap * 2;
            SetLength(CustomWinners, CustomCap);
          end;
          CustomWinners[CustomCount].CustomName := Decl.CustomName;
          CustomWinners[CustomCount].Value := Decl.Value;
          CustomWinners[CustomCount].Important := Decl.Important;
          CustomWinners[CustomCount].Specificity := BestSpec;
          CustomWinners[CustomCount].SourceOrder := CR.SourceOrder;
          Inc(CustomCount);
        end;
        Continue;
      end;

      if not Winners[Prop].HasWin then
        Beats := True
      else if Decl.Important <> Winners[Prop].Important then
        Beats := Decl.Important
      else
      begin
        Cmp := BestSpec.CompareTo(Winners[Prop].Specificity);
        Beats := Cmp >= 0; // CR.SourceOrder strictly increases across rules
      end;

      if Beats then
      begin
        Winners[Prop].HasWin := True;
        Winners[Prop].Value := Decl.Value;
        Winners[Prop].Important := Decl.Important;
        Winners[Prop].Specificity := BestSpec;
        Winners[Prop].SourceOrder := CR.SourceOrder;
      end;
    end;
  end;

  // 2. Emit winning standard declarations
  for Prop := Low(TCSSPropertyId) to High(TCSSPropertyId) do
  begin
    if Winners[Prop].HasWin then
      ResultBlock.Add(TCSSStyleDeclaration.Create(Prop, Winners[Prop].Value, Winners[Prop].Important));
  end;

  // 3. Emit winning custom declarations
  for I := 0 to CustomCount - 1 do
    ResultBlock.Add(TCSSStyleDeclaration.CreateCustom(CustomWinners[I].CustomName, CustomWinners[I].Value, CustomWinners[I].Important));

  // 4. Inherit properties from parent in reverse declaration order (latest wins)
  if AParentStyle <> nil then
  begin
    for Prop := Low(TCSSPropertyId) to High(TCSSPropertyId) do
      InheritedSeen[Prop] := False;

    for I := AParentStyle.Count - 1 downto 0 do
    begin
      ParentDecl := AParentStyle[I];
      Prop := ParentDecl.PropertyId;
      if (Prop <> cpiCustom) and (not Winners[Prop].HasWin) and (not InheritedSeen[Prop]) and CSSIsInheritedProperty(Prop) then
      begin
        InheritedSeen[Prop] := True;
        ResultBlock.Add(TCSSStyleDeclaration.Create(Prop, ParentDecl.Value, False));
      end;
    end;
  end;

  SetLength(CustomWinners, 0);
  Result := ResultBlock;
end;

end.
