{ ************************************************************************** }
{                                                                          }
{   Floria FTML — Declarative Component Parser                             }
{   (Floria Toolkit Markup Language)                                       }
{                                                                          }
{   Extends TFloriaJSParser to parse declarative FTML component trees,     }
{   property bindings, signal declarations/handlers, and header imports.   }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.FTML.Parser;

interface

uses
  Classes, SysUtils, Generics.Collections,
  floria.js.lexer, floria.js.ast, floria.js.parser,
  Floria.FTML.AST;

type
  TFloriaFTMLParser = class(TFloriaJSParser)
  private
    procedure ParseFTMLBody(AComp: TFloriaFTMLComponent);
  public
    function ParseFTMLComponent(): TFloriaFTMLComponent;
  end;

implementation

function IsJSModuleSpecifier(const ASpec: string): Boolean;
var
  ext: string;
begin
  ext := LowerCase(ExtractFileExt(ASpec));
  Result := (ext = '.js') or (ext = '.mjs') or (ext = '.cjs');
end;

{ TFloriaFTMLParser }

procedure TFloriaFTMLParser.ParseFTMLBody(AComp: TFloriaFTMLComponent);
var
  propName, propType, sigName, aliasTargetItem, aliasTargetProp: string;
  behaviorProp, listItemType: string;
  pFirst, pSecond: string;
  sigParams: array of string;
  paramCount: Int32;
  propFlags: TFloriaFTMLPropFlags;
  propExpr: TFloriaJSExprNode;
  sigHandler: TFloriaJSStmtNode;
  childComp: TFloriaFTMLComponent;
  fnDecl: TFloriaJSFunctionDecl;
  hasModifierProperty: Boolean;
begin
  while (not Check(tkRBrace)) and (not IsAtEnd()) do
  begin
    while Match(tkSemicolon) do ;
    if Check(tkRBrace) or IsAtEnd() then Break;

    // Component Function: function myFunc(...) { ... }
    if Match(tkFunction) then
    begin
      fnDecl := ParseFunctionDeclaration();
      AComp.AddFunction(fnDecl);
      Continue;
    end;

    { Signal declaration: signal activated(int index, string label) }
    if (FCurrent.Kind = tkIdentifier) and (FCurrent.Text = 'signal') and
       (FLexer.PeekToken().Kind = tkIdentifier) then
    begin
      Advance(); { consume 'signal' }
      Match(tkIdentifier);
      sigName := FPrevious.Text;
      SetLength(sigParams, 0);
      paramCount := 0;
      if Match(tkLParen) then
      begin
        if not Check(tkRParen) then
        begin
          repeat
            pFirst := '';
            pSecond := '';
            if Match(tkIdentifier) or Match(tkVar) then
              pFirst := FPrevious.Text
            else
            begin
              ErrorAtCurrent('Expected signal parameter name or type');
              Break;
            end;
            if Match(tkIdentifier) then
              pSecond := FPrevious.Text;
            Inc(paramCount);
            SetLength(sigParams, paramCount);
            if pSecond <> '' then
              sigParams[paramCount - 1] := pSecond
            else
              sigParams[paramCount - 1] := pFirst;
          until (not Match(tkComma)) or Check(tkRParen);
        end;
        Consume(tkRParen, 'Expected '')'' after signal parameters');
      end;
      Match(tkSemicolon);
      AComp.AddSignalDecl(sigName, sigParams);
      Continue;
    end;

    { Check optional property modifier prefix (`default property ...`, `readonly property ...`, `required property ...`) }
    propFlags := [];
    hasModifierProperty := False;
    while True do
    begin
      if Check(tkDefault) and (FLexer.PeekToken().Kind = tkIdentifier) and
         (FLexer.PeekToken().Text = 'property') then
      begin
        Include(propFlags, fpfDefault);
        Advance();
        hasModifierProperty := True;
        Break;
      end
      else if (FCurrent.Kind = tkIdentifier) and
              ((FCurrent.Text = 'readonly') or (FCurrent.Text = 'required')) and
              (FLexer.PeekToken().Kind = tkIdentifier) and
              ((FLexer.PeekToken().Text = 'property') or (FLexer.PeekToken().Text = 'readonly') or
               (FLexer.PeekToken().Text = 'required')) then
      begin
        if FCurrent.Text = 'readonly' then
          Include(propFlags, fpfReadOnly)
        else
          Include(propFlags, fpfRequired);
        Advance();
        if (FCurrent.Kind = tkIdentifier) and (FCurrent.Text = 'property') then
        begin
          hasModifierProperty := True;
          Break;
        end;
      end
      else
        Break;
    end;

    if Match(tkIdentifier) then
    begin
      propName := FPrevious.Text;
      propType := '';
      aliasTargetItem := '';
      aliasTargetProp := '';

      { Typed / alias property declaration: [modifiers] property <type|alias> <name>[: <expr>] }
      if (hasModifierProperty or (propName = 'property')) and
         (Check(tkIdentifier) or Check(tkVar)) then
      begin
        Advance(); { consume type or 'alias' }
        propType := FPrevious.Text;
        if propType = 'alias' then
          Include(propFlags, fpfAlias);

        if Match(tkIdentifier) then
          propName := FPrevious.Text
        else
          ErrorAtCurrent('Expected property name after type ''' + propType + '''');

        { Allow `required property string title` without initializer expression }
        if (fpfRequired in propFlags) and (not Check(tkColon)) then
        begin
          Match(tkSemicolon);
          AComp.AddPropertySpec(propName, propType, propFlags, '', '', nil);
          Continue;
        end;

        { Alias declaration: property alias title: label.text }
        if fpfAlias in propFlags then
        begin
          Consume(tkColon, 'Expected '':'' after alias property name');
          propExpr := ParseExpression();
          Match(tkSemicolon);
          if (propExpr is TFloriaJSMemberExpr) and
             (TFloriaJSMemberExpr(propExpr).Target is TFloriaJSIdentifierExpr) then
          begin
            aliasTargetItem := TFloriaJSIdentifierExpr(TFloriaJSMemberExpr(propExpr).Target).Name;
            aliasTargetProp := TFloriaJSMemberExpr(propExpr).PropertyName;
          end
          else if propExpr is TFloriaJSIdentifierExpr then
          begin
            aliasTargetItem := '';
            aliasTargetProp := TFloriaJSIdentifierExpr(propExpr).Name;
          end
          else
            ErrorAtCurrent('Alias target must be <id>.<property> or <property>');
          propExpr.Free();
          AComp.AddPropertySpec(propName, 'alias', propFlags, aliasTargetItem, aliasTargetProp, nil);
          Continue;
        end;

        Consume(tkColon, 'Expected '':'' after property name');
        propExpr := ParseExpression();
        Match(tkSemicolon);
        AComp.AddPropertySpec(propName, propType, propFlags, '', '', propExpr);
        Continue;
      end;

      { Allow dotted property / signal names: Component.onCompleted, FTML.onCompleted, anchors.fill }
      while Match(tkDot) do
      begin
        if Match(tkIdentifier) then
          propName := propName + '.' + FPrevious.Text;
      end;

      // Behavior on <property> { <Animation> }
      if (propName = 'Behavior') and (FCurrent.Kind = tkIdentifier) and (FCurrent.Text = 'on') then
      begin
        Advance(); { Consume 'on' }
        behaviorProp := '';
        if Match(tkIdentifier) then
        begin
          behaviorProp := FPrevious.Text;
          while Match(tkDot) do
          begin
            if Match(tkIdentifier) then
              behaviorProp := behaviorProp + '.' + FPrevious.Text;
          end;
        end
        else
          ErrorAtCurrent('Expected target property name after ''Behavior on''');
        Consume(tkLBrace, 'Expected ''{'' for Behavior body');
        childComp := TFloriaFTMLComponent.Create('Behavior', FPrevious.Line, FPrevious.Column);
        childComp.AddProperty('targetProperty',
          TFloriaJSLiteralExpr.CreateString(behaviorProp, FPrevious.Line, FPrevious.Column));
        ParseFTMLBody(childComp);
        Consume(tkRBrace, 'Expected closing brace for Behavior');
        AComp.AddChild(childComp);
        Continue;
      end;

      // Check if it is a child component definition: ChildType { ... }
      if Check(tkLBrace) then
      begin
        childComp := TFloriaFTMLComponent.Create(propName, FPrevious.Line, FPrevious.Column);
        Advance(); // Consume '{'
        ParseFTMLBody(childComp);
        Consume(tkRBrace, 'Expected closing brace for child component');
        AComp.AddChild(childComp);
        Continue;
      end;

      // Signal handler: onClicked: { count += 1; } or Component.onCompleted: { ... }
      // If the value after ':' is a string literal (e.g. onChange: "HandleCheck" or
      // onChangeHandler: "HandleCheck"), fall through so it parses as a string property.
      if (Length(propName) > 2) and ((Copy(propName, 0, 2) = 'on') or (Pos('.on', propName) >= 0)) and
         Check(tkColon) and (FLexer.PeekToken().Kind <> tkString) then
      begin
        Advance(); { Consume ':' }
        sigName := propName;
        if Check(tkLBrace) then
          sigHandler := ParseBlockStatement()
        else
          sigHandler := ParseStatement();
        AComp.AddSignal(sigName, sigHandler);
        Match(tkSemicolon);
        Continue;
      end;

      // Regular property binding: prop: expr; (and states: [ State {...} ] / transitions: [ Transition {...} ])
      Consume(tkColon, 'Expected '':'' after property name');
      if ((propName = 'states') or (propName = 'transitions')) and Match(tkLBracket) then
      begin
        while (not Check(tkRBracket)) and (not IsAtEnd()) do
        begin
          while Match(tkComma) or Match(tkSemicolon) do ;
          if Check(tkRBracket) or IsAtEnd() then Break;
          if Match(tkIdentifier) then
          begin
            listItemType := FPrevious.Text;
            Consume(tkLBrace, 'Expected ''{'' for ' + listItemType + ' body');
            childComp := TFloriaFTMLComponent.Create(listItemType, FPrevious.Line, FPrevious.Column);
            ParseFTMLBody(childComp);
            Consume(tkRBrace, 'Expected closing brace for ' + listItemType);
            AComp.AddChild(childComp);
          end
          else
          begin
            ErrorAtCurrent('Expected component declaration inside ' + propName + ' list');
            Advance();
          end;
        end;
        Consume(tkRBracket, 'Expected '']'' at end of ' + propName + ' list');
        Match(tkSemicolon);
        Continue;
      end;

      propExpr := ParseExpression();
      Match(tkSemicolon);

      if propName = 'id' then
      begin
        if propExpr is TFloriaJSIdentifierExpr then
          AComp.Id := TFloriaJSIdentifierExpr(propExpr).Name
        else if propExpr is TFloriaJSLiteralExpr then
          AComp.Id := TFloriaJSLiteralExpr(propExpr).StringVal;
        propExpr.Free();
      end
      else
        AComp.AddProperty(propName, propExpr);
    end
    else
    begin
      ErrorAtCurrent('Expected property, signal, or child component inside ' + AComp.ComponentType);
      Advance();
    end;
  end;
end;

function TFloriaFTMLParser.ParseFTMLComponent(): TFloriaFTMLComponent;
var
  compName, spec, aliasName: string;
  comp: TFloriaFTMLComponent;
  startLine, startCol, i: Int32;
  jsImports: TList<TFloriaJSImportDecl>;
  ftmlImports: array of TFloriaFTMLImportEntry;
  ftmlImportCount: Int32;
  stmt: TFloriaJSStmtNode;
  decl: TFloriaJSImportDecl;
  savedIsModule, savedAtTopLevel: Boolean;
begin
  jsImports := TList<TFloriaJSImportDecl>.Create();
  SetLength(ftmlImports, 0);
  ftmlImportCount := 0;
  comp := nil;
  try
    while True do
    begin
      while Match(tkSemicolon) do ;
      if not Check(tkImport) then
        Break;

      startLine := FCurrent.Line;
      startCol := FCurrent.Column;
      if FLexer.PeekToken().Kind = tkString then
      begin
        { String form: import "./Card.ftml" [as Alias] or import "./util.js" as Util }
        Advance(); { consume `import` }
        Advance(); { consume string }
        spec := FPrevious.Text;
        aliasName := '';
        if CheckIdentifierText('as') then
        begin
          Advance();
          if Match(tkIdentifier) then
            aliasName := FPrevious.Text
          else
            ErrorAtCurrent('Expected identifier after ''as'' in FTML import');
        end;
        EndStatement('FTML import declaration');

        if IsJSModuleSpecifier(spec) then
        begin
          decl := TFloriaJSImportDecl.Create(spec, startLine, startCol);
          if aliasName <> '' then
            decl.AddEntry('*', aliasName, fjikNamespace)
          else
            decl.IsBare := True;
          jsImports.Add(decl);
        end
        else
        begin
          Inc(ftmlImportCount);
          SetLength(ftmlImports, ftmlImportCount);
          ftmlImports[ftmlImportCount - 1].Specifier := spec;
          ftmlImports[ftmlImportCount - 1].Alias := aliasName;
          ftmlImports[ftmlImportCount - 1].Line := startLine;
          ftmlImports[ftmlImportCount - 1].Column := startCol;
        end;
      end
      else
      begin
        // Standard ES module import syntax: import * as ns / { a } / def from "./mod.js"
        savedIsModule := FIsModule;
        savedAtTopLevel := FAtTopLevel;
        FIsModule := True;
        FAtTopLevel := True;
        try
          stmt := ParseImportDeclaration();
        finally
          FIsModule := savedIsModule;
          FAtTopLevel := savedAtTopLevel;
        end;
        if stmt is TFloriaJSImportDecl then
          jsImports.Add(TFloriaJSImportDecl(stmt));
      end;
    end;

    while Match(tkSemicolon) do ;

    startLine := FCurrent.Line;
    startCol := FCurrent.Column;
    if not Match(tkIdentifier) then
    begin
      ErrorAtCurrent('Expected FTML component type name (e.g. Rectangle, Item, Button)');
      Exit(nil);
    end;

    compName := FPrevious.Text;
    comp := TFloriaFTMLComponent.Create(compName, startLine, startCol);
    for i := 0 to jsImports.Count - 1 do
      comp.AddJSImport(jsImports[i]);
    jsImports.Clear();
    for i := 0 to ftmlImportCount - 1 do
      comp.AddFTMLImport(ftmlImports[i].Specifier, ftmlImports[i].Alias,
        ftmlImports[i].Line, ftmlImports[i].Column);

    Consume(tkLBrace, 'Expected ''{'' after component name');
    ParseFTMLBody(comp);
    Consume(tkRBrace, 'Expected ''}'' closing component');

    Result := comp;
  finally
    jsImports := nil;
  end;
end;

end.
