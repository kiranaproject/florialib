{ ************************************************************************** }
{                                                                          }
{   Floria FTML — Core AST, Parser, Binding, Engine & Layout Unit Tests    }
{   (Floria Toolkit Markup Language)                                       }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.FTML.Test;

interface

uses
  Classes, SysUtils, StrUtils, Math, DateUtils, Generics.Collections, IO.Files,
  blaise.testing,
  floria.js.types, floria.js.lexer, floria.js.ast, floria.js.parser,
  floria.js.value, floria.js.env, floria.js.stdlib, floria.js.timers,
  floria.js.core, floria.js.bytecode, floria.js.vm, floria.js.compiler,
  floriajs,
  Floria.FTML.AST, Floria.FTML.Parser, Floria.FTML.Types,
  Floria.FTML.Binding, Floria.FTML.Engine;

type
  { FTML AST & Declarative Parser Tests }
  TFloriaFTMLParserTest = class(TTestCase)
  published
    procedure TestFTMLComponentASTNode();
    procedure TestDeclarativeFTMLComponent();
  end;

  { Test 8: Declarative FTML Types & Built-in Elements }
  TFloriaFTMLTypesTest = class(TTestCase)
  published
    procedure TestItemCreationAndProperties();
    procedure TestHierarchyAndFindById();
    procedure TestBuiltinElements();
    procedure TestSignalDispatch();
  end;

  { Test 9: Reactive Property Bindings & Dependency Tracking }
  TFloriaFTMLBindingTest = class(TTestCase)
  published
    procedure TestDirectBinding();
    procedure TestCascadedBinding();
    procedure TestAssignmentBreaksBinding();
    procedure TestCycleGuard();
    procedure TestFastAndFallbackBindings();
  end;

  { Test 10: FTML Engine & Full Document Runtime }
  TFloriaFTMLEngineTest = class(TTestCase)
  published
    procedure TestLoadSimpleFTML();
    procedure TestLoadNestedFTMLWithBindings();
    procedure TestIdResolutionInJS();
    procedure TestFTMLComponentFunctions();
    procedure TestFTMLSignalHandling();
    procedure TestComponentOnCompleted();
    procedure TestFTMLHeaderJSModuleImports();
    procedure TestFTMLImportedComponentsAndScopedIds();
    procedure TestFTMLDirectoryImportAndDiskLoadFile();
    procedure TestFTMLCircularImportDetection();
    procedure TestFTMLPropertyAliasAndDefaultSlot();
    procedure TestFTMLCustomSignalsAndNamedParams();
    procedure TestFTMLTypedReadOnlyAndRequiredProperties();
    procedure TestFTMLComponentCreateObjectAndDestroy();
    procedure TestFTMLLoaderSourceComponentAndActive();
    procedure TestFTMLRepeaterModelsAndListModel();
    procedure TestFTMLTimersAndPromiseTick();
    procedure TestFTMLBehaviorAndSequentialAnimations();
    procedure TestFTMLStatesTransitionsAndConnections();
    procedure TestFTMLConditionalBinding();
  end;

  { Test 11: Semantic Anchors, Dynamic Constraints & Layouts }
  TFloriaFTMLAnchorsAndLayoutsTest = class(TTestCase)
  published
    procedure TestSemanticAnchorLines();
    procedure TestAnchorsFillAndMargins();
    procedure TestOpposingAnchorsOverrideExplicitSize();
    procedure TestSiblingAnchoringAndReactivity();
    procedure TestFlexBoxLayoutAndProperties();
    procedure TestGridLayoutAndProperties();
    procedure TestQmlLayoutAliases();
    procedure TestTemplateCallerParentAnchors();
  end;

  { Test 12: Document Lifetime & Resource Release }
  TFloriaFTMLLifecycleTest = class(TTestCase)
  published
    procedure TestReloadDoesNotGrowHeap();
    procedure TestReloadWithdrawsDocumentIds();
    procedure TestExternalContextIsRestoredOnFree();
    procedure TestFailedLoadKeepsEngineConsistent();
    procedure TestRuntimeClosureSurvivesDocumentReload();
  end;

implementation

{ TFloriaFTMLParserTest }

procedure TFloriaFTMLParserTest.TestFTMLComponentASTNode();
var
  comp, child: TFloriaFTMLComponent;
  propExpr: TFloriaJSLiteralExpr;
  sigHandler: TFloriaJSBlockStmt;
begin
  comp := TFloriaFTMLComponent.Create('Rectangle', 1, 1);
  try
    comp.Id := 'rootRect';
    propExpr := TFloriaJSLiteralExpr.CreateNumber(200, 2, 10);
    comp.AddProperty('width', propExpr);

    sigHandler := TFloriaJSBlockStmt.Create(3, 14);
    comp.AddSignal('onClicked', sigHandler);

    child := TFloriaFTMLComponent.Create('Text', 4, 3);
    child.Id := 'label';
    comp.AddChild(child);

    AssertEquals('Component type', 'Rectangle', comp.ComponentType);
    AssertEquals('Component ID', 'rootRect', comp.Id);
    AssertEquals('Prop count', 1, comp.GetPropertyCount());
    AssertEquals('Prop 0 name', 'width', comp.GetPropertyName(0));
    AssertSame('Prop 0 expr', propExpr, comp.GetPropertyExpr(0));
    AssertEquals('Signal count', 1, comp.GetSignalCount());
    AssertEquals('Signal 0 name', 'onClicked', comp.GetSignalName(0));
    AssertSame('Signal 0 handler', sigHandler, comp.GetSignalHandler(0));
    AssertEquals('Child count', 1, comp.GetChildCount());
    AssertSame('Child 0', child, comp.GetChild(0));
    AssertEquals('Child ID', 'label', comp.GetChild(0).Id);
  finally
    comp := nil;
  end;
end;

procedure TFloriaFTMLParserTest.TestDeclarativeFTMLComponent();
var
  parser: TFloriaFTMLParser;
  comp, child: TFloriaFTMLComponent;
  source: string;
begin
  source :=
    'Rectangle {' + LineEnding +
    '  id: root' + LineEnding +
    '  width: 320;' + LineEnding +
    '  height: 240;' + LineEnding +
    '  color: "navy";' + LineEnding +
    '  onClicked: {' + LineEnding +
    '    counter += 1;' + LineEnding +
    '  }' + LineEnding +
    '  Text {' + LineEnding +
    '    id: label' + LineEnding +
    '    text: "Welcome Floria";' + LineEnding +
    '  }' + LineEnding +
    '}';
  parser := TFloriaFTMLParser.Create(source);
  try
    comp := parser.ParseFTMLComponent();
    try
      AssertFalse('Parser should have no errors', parser.HasErrors());
      AssertNotNull('Component should not be nil', comp);
      AssertEquals('Component type is Rectangle', 'Rectangle', comp.ComponentType);
      AssertEquals('Component ID is root', 'root', comp.Id);
      AssertEquals('Property count is 3', 3, comp.GetPropertyCount());
      AssertEquals('Prop 0 name is width', 'width', comp.GetPropertyName(0));
      AssertEquals('Prop 1 name is height', 'height', comp.GetPropertyName(1));
      AssertEquals('Prop 2 name is color', 'color', comp.GetPropertyName(2));
      AssertEquals('Signal count is 1', 1, comp.GetSignalCount());
      AssertEquals('Signal 0 name is onClicked', 'onClicked', comp.GetSignalName(0));
      AssertEquals('Child count is 1', 1, comp.GetChildCount());

      child := comp.GetChild(0);
      AssertNotNull('Child should not be nil', child);
      AssertEquals('Child type is Text', 'Text', child.ComponentType);
      AssertEquals('Child ID is label', 'label', child.Id);
      AssertEquals('Child prop count is 1', 1, child.GetPropertyCount());
      AssertEquals('Child prop 0 is text', 'text', child.GetPropertyName(0));
    finally
      comp := nil;
    end;
  finally
    parser := nil;
  end;
end;

{ TFloriaFTMLTypesTest }

procedure TFloriaFTMLTypesTest.TestItemCreationAndProperties();
var
  item: TFloriaFTMLItem;
begin
  item := TFloriaFTMLItem.CreateItem('Item');
  try
    AssertEquals('TypeName is Item', 'Item', item.TypeName);
    AssertEquals('Default X is 0', 0.0, item.X, 0.001);
    AssertEquals('Default Y is 0', 0.0, item.Y, 0.001);
    AssertEquals('Default Width is 0', 0.0, item.Width, 0.001);
    AssertEquals('Default Height is 0', 0.0, item.Height, 0.001);
    AssertTrue('Default Visible is True', item.Visible);
    AssertEquals('Default Opacity is 1.0', 1.0, item.Opacity, 0.001);

    item.Width := 320.0;
    item.Height := 240.0;
    AssertEquals('Updated Width', 320.0, item.Width, 0.001);
    AssertEquals('Updated Height', 240.0, item.Height, 0.001);
  finally
    item := nil;
  end;
end;

procedure TFloriaFTMLTypesTest.TestHierarchyAndFindById();
var
  root, child1, child2, grandChild: TFloriaFTMLItem;
begin
  root := TFloriaFTMLItem.CreateItem('Item');
  child1 := TFloriaFTMLItem.CreateItem('Rectangle');
  child1.Id := 'rect1';
  child2 := TFloriaFTMLItem.CreateItem('Button');
  child2.Id := 'btnSubmit';
  grandChild := TFloriaFTMLItem.CreateItem('Text');
  grandChild.Id := 'txtLabel';
  try
    root.AddChild(child1);
    root.AddChild(child2);
    child1.AddChild(grandChild);

    AssertEquals('Root ChildCount', 2, root.ChildCount());
    AssertTrue('Child1 Parent is root', child1.Parent = root);
    AssertTrue('GrandChild Parent is child1', grandChild.Parent = child1);

    AssertTrue('FindById rect1', root.FindById('rect1') = child1);
    AssertTrue('FindById btnSubmit', root.FindById('btnSubmit') = child2);
    AssertTrue('FindById txtLabel', root.FindById('txtLabel') = grandChild);
    AssertNull('FindById nonExistent is nil', root.FindById('unknown'));
  finally
    grandChild := nil;
    child2 := nil;
    child1 := nil;
    root := nil;
  end;
end;

procedure TFloriaFTMLTypesTest.TestBuiltinElements();
var
  rect: TFloriaFTMLRectangle;
  cont: TFloriaFTMLContainer;
  pan: TFloriaFTMLPanel;
  txt: TFloriaFTMLText;
  btn: TFloriaFTMLButton;
  col: TFloriaFTMLColumn;
  r1, r2: TFloriaFTMLItem;
begin
  rect := TFloriaFTMLRectangle.CreateItem();
  cont := TFloriaFTMLContainer.CreateItem();
  pan := TFloriaFTMLPanel.CreateItem();
  txt := TFloriaFTMLText.CreateItem();
  btn := TFloriaFTMLButton.CreateItem();
  col := TFloriaFTMLColumn.CreateItem();
  r1 := TFloriaFTMLItem.CreateItem('Item');
  r2 := TFloriaFTMLItem.CreateItem('Item');
  try
    // Container properties (transparent grouping)
    AssertEquals('Container type', 'Container', cont.TypeName);

    // Panel properties (styled card surface)
    AssertEquals('Panel type', 'Panel', pan.TypeName);
    AssertTrue('Panel is Rectangle descendant', pan is TFloriaFTMLRectangle);
    AssertEquals('Panel default padding', 8.0, pan.GetPropertyAsNumber('padding', 0.0), 0.001);

    // Rectangle properties
    AssertEquals('Default rect color', '#ffffff', rect.Color);
    rect.Color := '#336699';
    rect.Radius := 8.0;
    AssertEquals('Updated rect color', '#336699', rect.Color);
    AssertEquals('Updated rect radius', 8.0, rect.Radius, 0.001);

    // Text properties
    txt.Text := 'Floria Toolkit';
    txt.FontSize := 18.0;
    AssertEquals('Text content', 'Floria Toolkit', txt.Text);
    AssertEquals('Text size', 18.0, txt.FontSize, 0.001);

    // Button properties
    btn.Text := 'Click';
    AssertFalse('Default not pressed', btn.Pressed);
    btn.Pressed := True;
    AssertTrue('Pressed is true', btn.Pressed);

    // Column layout
    r1.Height := 30.0;
    r2.Height := 50.0;
    col.Spacing := 10.0;
    col.AddChild(r1);
    col.AddChild(r2);
    col.Relayout();
    AssertEquals('r1 Y is 0', 0.0, r1.Y, 0.001);
    AssertEquals('r2 Y is 30 + 10 = 40', 40.0, r2.Y, 0.001);
  finally
    r2 := nil;
    r1 := nil;
    col := nil;
    btn := nil;
    txt := nil;
    pan := nil;
    cont := nil;
    rect := nil;
  end;
end;

procedure TFloriaFTMLTypesTest.TestSignalDispatch();
var
  engine: TFloriaFTMLEngine;
  item: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    item := engine.LoadString('Item { id: testItem; property int count: 0; onClicked: { count = count + 5; } }');
    AssertNotNull('Loaded item', item);
    AssertEquals('Initial count is 0', 0.0, item.GetPropertyAsNumber('count'), 0.001);

    item.EmitSignal('clicked');
    AssertEquals('Count after signal emission is 5', 5.0, item.GetPropertyAsNumber('count'), 0.001);

    item.EmitSignal('onClicked');
    AssertEquals('Count after second signal emission is 10', 10.0, item.GetPropertyAsNumber('count'), 0.001);
  finally
    engine := nil;
  end;
end;

{ TFloriaFTMLBindingTest }

procedure TFloriaFTMLBindingTest.TestDirectBinding();
var
  engine: TFloriaFTMLEngine;
  root, box: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString('Rectangle { id: root; width: 400; height: 300; Rectangle { id: box; width: root.width / 2; height: root.height / 2; } }');
    AssertNotNull('Loaded root', root);
    box := engine.FindItemById('box');
    AssertNotNull('Found box', box);

    AssertEquals('Initial box width (400 / 2)', 200.0, box.Width, 0.001);
    AssertEquals('Initial box height (300 / 2)', 150.0, box.Height, 0.001);

    // Modify root width -> box.width must reactively update!
    root.Width := 800.0;
    AssertEquals('Updated box width (800 / 2)', 400.0, box.Width, 0.001);

    // Modify root height -> box.height must reactively update!
    root.Height := 600.0;
    AssertEquals('Updated box height (600 / 2)', 300.0, box.Height, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLBindingTest.TestCascadedBinding();
var
  engine: TFloriaFTMLEngine;
  root, box, labelItem: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: root; width: 200;' +
      '  Rectangle {' +
      '    id: box; width: root.width * 2;' +
      '    Text {' +
      '      id: label; text: "W:" + box.width;' +
      '    }' +
      '  }' +
      '}');
    AssertNotNull('Loaded root', root);
    box := engine.FindItemById('box');
    labelItem := engine.FindItemById('label');
    AssertNotNull('Found box', box);
    AssertNotNull('Found label', labelItem);

    AssertEquals('Initial box width is 400', 400.0, box.Width, 0.001);
    AssertEquals('Initial label text is "W:400"', 'W:400', labelItem.GetPropertyAsString('text'));

    // Changing root cascades to box, and box cascades to label!
    root.Width := 500.0;
    AssertEquals('Updated box width is 1000', 1000.0, box.Width, 0.001);
    AssertEquals('Updated label text is "W:1000"', 'W:1000', labelItem.GetPropertyAsString('text'));
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLBindingTest.TestAssignmentBreaksBinding();
var
  engine: TFloriaFTMLEngine;
  root, box: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString('Rectangle { id: root; width: 400; Rectangle { id: box; width: root.width / 2; } }');
    box := engine.FindItemById('box');
    AssertEquals('Initial box width is 200', 200.0, box.Width, 0.001);

    // Explicit assignment directly to box.width breaks the binding
    box.Width := 999.0;
    AssertEquals('Direct assignment to box.width', 999.0, box.Width, 0.001);

    // Changing root.width should NO LONGER affect box.width
    root.Width := 600.0;
    AssertEquals('box.width remains 999 after root change', 999.0, box.Width, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLBindingTest.TestCycleGuard();
var
  engine: TFloriaFTMLEngine;
  itemA, itemB: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    // Item A depends on B, and Item B depends on A
    itemA := engine.LoadString(
      'Item {' +
      '  id: itemA; width: itemB.width + 10;' +
      '  Item { id: itemB; width: 50; }' +
      '}');
    AssertNotNull('Parsed cycle without hanging', itemA);
    itemB := engine.FindItemById('itemB');
    AssertNotNull('itemB exists', itemB);
  finally
    engine := nil;
  end;
end;

{ TFloriaFTMLEngineTest }

procedure TFloriaFTMLEngineTest.TestLoadSimpleFTML();
var
  engine: TFloriaFTMLEngine;
  root: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString('Rectangle { id: myWindow; width: 640; height: 480; color: "#222222"; }');
    AssertNotNull('Root item created', root);
    AssertTrue('Root is TFloriaFTMLRectangle', root is TFloriaFTMLRectangle);
    AssertEquals('ID is myWindow', 'myWindow', root.Id);
    AssertEquals('Width is 640', 640.0, root.Width, 0.001);
    AssertEquals('Height is 480', 480.0, root.Height, 0.001);
    AssertEquals('Color is #222222', '#222222', TFloriaFTMLRectangle(root).Color);

    root := engine.LoadString('Container { id: myCont; width: 300; height: 200; }');
    AssertNotNull('Container item created', root);
    AssertTrue('Root is TFloriaFTMLContainer', root is TFloriaFTMLContainer);
    AssertEquals('Container ID', 'myCont', root.Id);

    root := engine.LoadString('Panel { id: myPan; width: 400; height: 250; color: "#112233"; radius: 6; }');
    AssertNotNull('Panel item created', root);
    AssertTrue('Root is TFloriaFTMLPanel', root is TFloriaFTMLPanel);
    AssertEquals('Panel ID', 'myPan', root.Id);
    AssertEquals('Panel color', '#112233', TFloriaFTMLPanel(root).Color);
    AssertEquals('Panel radius', 6.0, TFloriaFTMLPanel(root).Radius, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestLoadNestedFTMLWithBindings();
var
  engine: TFloriaFTMLEngine;
  root, btn: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: mainView;' +
      '  width: 500;' +
      '  height: 400;' +
      '  Button {' +
      '    id: myBtn;' +
      '    width: parent.width - 100;' +
      '    height: 50;' +
      '    text: "Click Me";' +
      '  }' +
      '}');
    AssertNotNull('Root instantiated', root);
    btn := engine.FindItemById('myBtn');
    AssertNotNull('Child button found', btn);
    AssertEquals('Button text', 'Click Me', btn.GetPropertyAsString('text'));
    AssertEquals('Button width is parent.width - 100 = 400', 400.0, btn.Width, 0.001);

    // Update parent width
    root.Width := 800.0;
    AssertEquals('Button width dynamically updated to 700', 700.0, btn.Width, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestIdResolutionInJS();
var
  engine: TFloriaFTMLEngine;
  root, txt: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: header;' +
      '  property string appTitle: "Floria App";' +
      '  Rectangle {' +
      '    id: body;' +
      '    Text {' +
      '      id: titleLabel;' +
      '      text: "App: " + header.appTitle;' +
      '    }' +
      '  }' +
      '}');
    txt := engine.FindItemById('titleLabel');
    AssertNotNull('Found titleLabel', txt);
    AssertEquals('Text bound to header.appTitle', 'App: Floria App', txt.GetPropertyAsString('text'));

    // Update header.appTitle from Pascal/JS
    root.SetProperty('appTitle', JSMakeString('Super App'));
    AssertEquals('Text updated to "App: Super App"', 'App: Super App', txt.GetPropertyAsString('text'));
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLComponentFunctions();
var
  engine: TFloriaFTMLEngine;
  root: TFloriaFTMLItem;
  res: TFloriaJSValue;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: calculator;' +
      '  width: 100;' +
      '  height: 50;' +
      '  function computeArea(scale) {' +
      '    return width * height * scale;' +
      '  }' +
      '}');
    AssertNotNull('Root item created', root);

    // Call computeArea through engine JavaScript evaluation
    res := engine.Evaluate('calculator.computeArea(2);');
    AssertTrue('Result is number', res.IsNumber());
    AssertEquals('Computed area is 100 * 50 * 2 = 10000', 10000.0, res.NumVal, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLSignalHandling();
var
  engine: TFloriaFTMLEngine;
  root, btn: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: rootRect;' +
      '  property int counter: 0;' +
      '  Button {' +
      '    id: incBtn;' +
      '    onClicked: {' +
      '      rootRect.counter = rootRect.counter + 1;' +
      '    }' +
      '  }' +
      '}');
    btn := engine.FindItemById('incBtn');
    AssertNotNull('Found incBtn', btn);
    AssertEquals('Initial counter is 0', 0.0, root.GetPropertyAsNumber('counter'), 0.001);

    // Trigger button click
    TFloriaFTMLButton(btn).Click();
    AssertEquals('Counter incremented to 1', 1.0, root.GetPropertyAsNumber('counter'), 0.001);

    TFloriaFTMLButton(btn).Click();
    AssertEquals('Counter incremented to 2', 2.0, root.GetPropertyAsNumber('counter'), 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestComponentOnCompleted();
var
  engine: TFloriaFTMLEngine;
  root: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: appWindow;' +
      '  property string status: "initializing";' +
      '  Component.onCompleted: {' +
      '    status = "ready";' +
      '  }' +
      '}');
    AssertNotNull('Root loaded', root);
    AssertEquals('Status set to ready on completed', 'ready', root.GetPropertyAsString('status'));
  finally
    engine := nil;
  end;
end;

type
  TTestVirtualFS = class
  public
    Files: TDictionary<string, string>;
    constructor Create();
    procedure AddFile(const APath, AContent: string);
    function  LoadResource(const ASpecifier, AReferrer: string;
      out ASource, AResolvedName: string): Boolean;
  end;

constructor TTestVirtualFS.Create();
begin
  inherited Create();
  Files := TDictionary<string, string>.Create();
end;

procedure TTestVirtualFS.AddFile(const APath, AContent: string);
begin
  Files[APath] := AContent;
end;

function TTestVirtualFS.LoadResource(const ASpecifier, AReferrer: string;
  out ASource, AResolvedName: string): Boolean;
var
  norm, baseDir, val: string;
  lastSep: Int32;
begin
  Result := False;
  ASource := '';
  AResolvedName := '';
  norm := ASpecifier;
  if Copy(norm, 0, 2) = './' then
    Delete(norm, 0, 2);
  if (AReferrer <> '') and (Pos('/', AReferrer) >= 0) then
  begin
    lastSep := Length(AReferrer) - 1;
    while (lastSep >= 0) and (AReferrer[lastSep] <> Ord('/')) do
      Dec(lastSep);
    if lastSep >= 0 then
      baseDir := Copy(AReferrer, 0, lastSep + 1)
    else
      baseDir := '';
    if (Pos('/', ASpecifier) < 0) or (Copy(ASpecifier, 0, 2) = './') then
      norm := baseDir + norm;
  end;
  if Files.TryGetValue(norm, val) then
  begin
    AResolvedName := norm;
    ASource := val;
    Exit(True);
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLHeaderJSModuleImports();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root, lbl, btn: TFloriaFTMLItem;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('app/core.mjs',
      'export let multiplier = 2;' + LineEnding +
      'export function setMult(m) { multiplier = m; }');
    vfs.AddFile('app/math.mjs',
      'import { multiplier, setMult } from "./core.mjs";' + LineEnding +
      'export function scaled(v) { return v * multiplier; }' + LineEnding +
      'export function bump() { setMult(multiplier + 1); return multiplier; }');
    vfs.AddFile('app/fmt.mjs',
      'export function formatTag(prefix, n) { return prefix + ":" + n; }');
    vfs.AddFile('app/legacy.js',
      'export const suffix = "!";');

    engine.SetModuleLoader(@vfs.LoadResource);
    root := engine.LoadString(
      'import * as MathMod from "./math.mjs";' + LineEnding +
      'import { formatTag } from "./fmt.mjs";' + LineEnding +
      'import "./legacy.js" as Legacy;' + LineEnding +
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property int count: 5;' + LineEnding +
      '  Text {' + LineEnding +
      '    id: lbl;' + LineEnding +
      '    text: formatTag("Val", MathMod.scaled(root.count)) + Legacy.suffix;' + LineEnding +
      '  }' + LineEnding +
      '  Button {' + LineEnding +
      '    id: btn;' + LineEnding +
      '    onClicked: {' + LineEnding +
      '      MathMod.bump();' + LineEnding +
      '      root.count = root.count + 1;' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '}',
      'app/main.ftml');

    AssertNotNull('Document with JS module imports loaded: ' + engine.LastError, root);
    lbl := engine.FindItemById('lbl');
    btn := engine.FindItemById('btn');
    AssertNotNull('Found lbl', lbl);
    AssertNotNull('Found btn', btn);
    AssertEquals('Initial formatted module output', 'Val:10!', lbl.GetPropertyAsString('text'));

    btn.EmitSignal('clicked');
    AssertEquals('Updated module + reactive binding output', 'Val:18!', lbl.GetPropertyAsString('text'));
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLImportedComponentsAndScopedIds();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root, c1, c2, lbl1, lbl2: TFloriaFTMLItem;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('upper.mjs',
      'export function up(s) { return String(s).toUpperCase(); }');
    vfs.AddFile('Card.ftml',
      'import * as U from "./upper.mjs";' + LineEnding +
      'Rectangle {' + LineEnding +
      '  id: cardRoot;' + LineEnding +
      '  property string title: "Default";' + LineEnding +
      '  width: 240;' + LineEnding +
      '  height: 60;' + LineEnding +
      '  Text {' + LineEnding +
      '    id: innerLbl;' + LineEnding +
      '    text: U.up(cardRoot.title);' + LineEnding +
      '  }' + LineEnding +
      '}');
    vfs.AddFile('Badge.ftml',
      'Text {' + LineEnding +
      '  property string kind: "info";' + LineEnding +
      '  text: "[" + kind + "]";' + LineEnding +
      '}');

    engine.SetModuleLoader(@vfs.LoadResource);
    root := engine.LoadString(
      'import "./Card.ftml"' + LineEnding +
      'import "./Badge.ftml" as StatusBadge' + LineEnding +
      'Column {' + LineEnding +
      '  id: mainCol;' + LineEnding +
      '  property string clickedName: "";' + LineEnding +
      '  Card {' + LineEnding +
      '    id: firstCard;' + LineEnding +
      '    title: "Network";' + LineEnding +
      '    onClicked: { mainCol.clickedName = "first"; }' + LineEnding +
      '  }' + LineEnding +
      '  Card {' + LineEnding +
      '    id: secondCard;' + LineEnding +
      '    title: "Display";' + LineEnding +
      '    width: 320;' + LineEnding +
      '  }' + LineEnding +
      '  StatusBadge {' + LineEnding +
      '    id: badge;' + LineEnding +
      '    kind: "ok";' + LineEnding +
      '  }' + LineEnding +
      '}',
      'main.ftml');

    AssertNotNull('Document with imported components loaded: ' + engine.LastError, root);
    c1 := engine.FindItemById('firstCard');
    c2 := engine.FindItemById('secondCard');
    AssertNotNull('Found firstCard', c1);
    AssertNotNull('Found secondCard', c2);
    AssertEquals('firstCard resolves to Rectangle base type', 'Rectangle', c1.TypeName);
    AssertEquals('firstCard keeps template width', 240.0, c1.Width, 0.001);
    AssertEquals('secondCard overrides width', 320.0, c2.Width, 0.001);

    lbl1 := c1.GetChild(0);
    lbl2 := c2.GetChild(0);
    AssertNotNull('firstCard child text', lbl1);
    AssertNotNull('secondCard child text', lbl2);
    AssertEquals('firstCard internal label uses isolated title + template module', 'NETWORK', lbl1.GetPropertyAsString('text'));
    AssertEquals('secondCard internal label uses isolated title + template module', 'DISPLAY', lbl2.GetPropertyAsString('text'));
    AssertNull('Subcomponent internal id must not leak into global ID registry', engine.FindItemById('innerLbl'));

    AssertEquals('Aliased StatusBadge rendered', '[ok]', engine.FindItemById('badge').GetPropertyAsString('text'));

    c1.SetProperty('title', JSMakeString('Audio'));
    AssertEquals('Updating firstCard updates only firstCard label', 'AUDIO', lbl1.GetPropertyAsString('text'));
    AssertEquals('secondCard label remains unchanged', 'DISPLAY', lbl2.GetPropertyAsString('text'));

    c1.EmitSignal('clicked');
    AssertEquals('Caller signal handler runs in caller scope', 'first', root.GetPropertyAsString('clickedName'));
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure WriteTempTextFile(const APath, AContent: string);
var
  sl: TStringList;
begin
  ForceDirectories(ExtractFileDir(APath));
  sl := TStringList.Create();
  try
    sl.Text := AContent;
    sl.SaveToFile(APath);
  finally
    sl := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLDirectoryImportAndDiskLoadFile();
var
  tmpDir, widgetsDir, mainPath: string;
  engine: TFloriaFTMLEngine;
  root, pillItem: TFloriaFTMLItem;
begin
  tmpDir := '/tmp/floria_ftml_dir_test_' + IntToStr(InstantNow().Nanoseconds);
  widgetsDir := tmpDir + DirectorySeparator + 'widgets';
  ForceDirectories(widgetsDir);
  try
    WriteTempTextFile(tmpDir + DirectorySeparator + 'util.mjs',
      'export function labelFor(s) { return "Dir:" + s; }');
    WriteTempTextFile(widgetsDir + DirectorySeparator + 'Pill.ftml',
      'Rectangle { property string caption: "none"; Text { text: caption; } }');
    mainPath := tmpDir + DirectorySeparator + 'main.ftml';
    WriteTempTextFile(mainPath,
      'import "./widgets" as Widgets' + LineEnding +
      'import * as Util from "./util.mjs"' + LineEnding +
      'Column {' + LineEnding +
      '  Widgets.Pill {' + LineEnding +
      '    id: pillOne;' + LineEnding +
      '    caption: Util.labelFor("OK");' + LineEnding +
      '  }' + LineEnding +
      '}');

    engine := TFloriaFTMLEngine.Create();
    try
      root := engine.LoadFile(mainPath);
      AssertNotNull('LoadFile with directory & relative JS import succeeded: ' + engine.LastError, root);
      pillItem := engine.FindItemById('pillOne');
      AssertNotNull('Found Widgets.Pill instance', pillItem);
      AssertEquals('Widgets.Pill nested Text text', 'Dir:OK',
        pillItem.GetChild(0).GetPropertyAsString('text'));
    finally
      engine := nil;
    end;
  finally
    DeleteFile(widgetsDir + DirectorySeparator + 'Pill.ftml');
    RemoveDir(widgetsDir);
    DeleteFile(tmpDir + DirectorySeparator + 'util.mjs');
    DeleteFile(mainPath);
    RemoveDir(tmpDir);
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLCircularImportDetection();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root: TFloriaFTMLItem;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('A.ftml', 'import "./B.ftml"' + LineEnding + 'Rectangle { B {} }');
    vfs.AddFile('B.ftml', 'import "./A.ftml"' + LineEnding + 'Rectangle { A {} }');
    engine.SetModuleLoader(@vfs.LoadResource);

    root := engine.LoadString('import "./A.ftml"' + LineEnding + 'Rectangle { A {} }', 'root.ftml');
    AssertNull('Circular FTML import must fail load', root);
    AssertTrue('LastError reports circular import', engine.HasErrors());

    root := engine.LoadString('Rectangle { id: clean; width: 42; }');
    AssertNotNull('Engine recovers cleanly after failed circular load', root);
    AssertEquals('Recovered width', 42.0, root.Width, 0.001);
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLPropertyAliasAndDefaultSlot();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root, p1, hdrLbl, bodyCol, userRow, watcher: TFloriaFTMLItem;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('PanelBox.ftml',
      'Rectangle {' + LineEnding +
      '  id: box;' + LineEnding +
      '  property alias heading: hdr.text;' + LineEnding +
      '  default property alias content: innerBody.children;' + LineEnding +
      '  Text { id: hdr; text: "Empty"; }' + LineEnding +
      '  Column { id: innerBody; }' + LineEnding +
      '}');
    engine.SetModuleLoader(@vfs.LoadResource);

    root := engine.LoadString(
      'import "./PanelBox.ftml"' + LineEnding +
      'Column {' + LineEnding +
      '  id: root;' + LineEnding +
      '  PanelBox {' + LineEnding +
      '    id: p1;' + LineEnding +
      '    heading: "Display";' + LineEnding +
      '    Text { id: userRow; text: "Inside slot"; }' + LineEnding +
      '  }' + LineEnding +
      '  Text { id: watcher; text: "Watch:" + p1.heading; }' + LineEnding +
      '}',
      'app.ftml');

    AssertNotNull('PanelBox document loaded: ' + engine.LastError, root);
    p1 := engine.FindItemById('p1');
    watcher := engine.FindItemById('watcher');
    userRow := engine.FindItemById('userRow');
    AssertNotNull('Found p1', p1);
    AssertNotNull('Found watcher', watcher);
    AssertNotNull('Found userRow', userRow);

    hdrLbl := p1.GetChild(0);
    bodyCol := p1.GetChild(1);
    AssertEquals('Alias overrides inner hdr text', 'Display', hdrLbl.GetPropertyAsString('text'));
    AssertEquals('Caller child placed inside default slot Column', 1, bodyCol.ChildCount());
    AssertTrue('bodyCol child is userRow', bodyCol.GetChild(0) = userRow);
    AssertEquals('Watcher binds through alias', 'Watch:Display', watcher.GetPropertyAsString('text'));

    p1.SetProperty('heading', JSMakeString('Audio'));
    AssertEquals('Alias write updates hdrLbl', 'Audio', hdrLbl.GetPropertyAsString('text'));
    AssertEquals('Alias write updates watcher reactively', 'Watch:Audio', watcher.GetPropertyAsString('text'));
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLCustomSignalsAndNamedParams();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root, sel: TFloriaFTMLItem;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('Selector.ftml',
      'Rectangle {' + LineEnding +
      '  signal selected(int idx, string label);' + LineEnding +
      '  function pick(i, name) { selected(i, name); }' + LineEnding +
      '}');
    engine.SetModuleLoader(@vfs.LoadResource);

    root := engine.LoadString(
      'import "./Selector.ftml"' + LineEnding +
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property int lastIdx: -1;' + LineEnding +
      '  property string lastName: "";' + LineEnding +
      '  Selector {' + LineEnding +
      '    id: sel;' + LineEnding +
      '    onSelected: {' + LineEnding +
      '      root.lastIdx = idx;' + LineEnding +
      '      root.lastName = label;' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '}',
      'main.ftml');

    AssertNotNull('Custom signal doc loaded: ' + engine.LastError, root);
    sel := engine.FindItemById('sel');
    AssertNotNull('Found sel', sel);

    engine.Evaluate('sel.pick(4, "WiFi");');
    AssertEquals('Signal named int parameter', 4.0, root.GetPropertyAsNumber('lastIdx'), 0.001);
    AssertEquals('Signal named string parameter', 'WiFi', root.GetPropertyAsString('lastName'));
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLTypedReadOnlyAndRequiredProperties();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root: TFloriaFTMLItem;
  res: TFloriaJSResult;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('ReqCard.ftml',
      'Rectangle {' + LineEnding +
      '  required property string title;' + LineEnding +
      '  Text { text: title; }' + LineEnding +
      '}');
    engine.SetModuleLoader(@vfs.LoadResource);

    root := engine.LoadString(
      'import "./ReqCard.ftml"' + LineEnding +
      'Rectangle {' + LineEnding +
      '  id: box;' + LineEnding +
      '  property int count: "7";' + LineEnding +
      '  property bool active: 1;' + LineEnding +
      '  readonly property int doubled: count * 2;' + LineEnding +
      '  ReqCard { id: reqOk; title: "Network"; }' + LineEnding +
      '}',
      'app.ftml');

    AssertNotNull('Typed + readonly + supplied required loaded: ' + engine.LastError, root);
    AssertEquals('int coerced from string', 7.0, root.GetPropertyAsNumber('count'), 0.001);
    AssertTrue('bool coerced from 1', root.GetPropertyAsBoolean('active'));
    AssertEquals('readonly binding initial', 14.0, root.GetPropertyAsNumber('doubled'), 0.001);

    root.SetProperty('count', JSMakeNumber(10.6));
    AssertEquals('int truncates fractional assignment', 10.0, root.GetPropertyAsNumber('count'), 0.001);
    AssertEquals('readonly binding still updates reactively', 20.0, root.GetPropertyAsNumber('doubled'), 0.001);

    res := engine.JSContext.Evaluate('var caught = ""; try { box.doubled = 99; } catch (e) { caught = String(e); } caught;');
    AssertTrue('Assigning readonly property throws catchable JS error', Pos('readonly', res.StringValue) >= 0);
    AssertEquals('readonly value remains unchanged', 20.0, root.GetPropertyAsNumber('doubled'), 0.001);

    root := engine.LoadString(
      'import "./ReqCard.ftml"' + LineEnding +
      'Rectangle { ReqCard {} }',
      'missing.ftml');
    AssertNull('Omitting required property fails document load', root);
    AssertTrue('LastError explains missing required property', Pos('required', engine.LastError) >= 0);
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLComponentCreateObjectAndDestroy();
var
  engine: TFloriaFTMLEngine;
  root, host: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property string prefix: "Item";' + LineEnding +
      '  Component {' + LineEnding +
      '    id: cardTpl;' + LineEnding +
      '    Rectangle {' + LineEnding +
      '      property string title: "Default";' + LineEnding +
      '      property string combined: root.prefix + ":" + title;' + LineEnding +
      '      Text { id: innerLbl; text: combined; }' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '  Column { id: host; }' + LineEnding +
      '}');
    AssertNotNull('Component createObject doc loaded: ' + engine.LastError, root);
    host := engine.FindItemById('host');
    AssertNotNull('Found host container', host);
    AssertEquals('Component inline template not instantiated upfront', 0, host.ChildCount());

    engine.Evaluate(
      'var a = cardTpl.createObject(host, { title: "Alpha" });' + LineEnding +
      'var b = cardTpl.createObject(host, { title: "Beta" });');
    AssertEquals('Host now has 2 dynamically created children', 2, host.ChildCount());
    AssertEquals('First dynamic instance initialProps override', 'Alpha', host.GetChild(0).GetPropertyAsString('title'));
    AssertEquals('Second dynamic instance initialProps override', 'Beta', host.GetChild(1).GetPropertyAsString('title'));
    AssertEquals('Combined property on instance 0', 'Item:Alpha', host.GetChild(0).GetPropertyAsString('combined'));
    AssertEquals('Scoped inner id isolated on instance 0', 'Item:Alpha', host.GetChild(0).GetChild(0).GetPropertyAsString('text'));
    AssertEquals('Scoped inner id isolated on instance 1', 'Item:Beta', host.GetChild(1).GetChild(0).GetPropertyAsString('text'));

    root.SetProperty('prefix', JSMakeString('New'));
    AssertEquals('Reactive binding updates instance 0', 'New:Alpha', host.GetChild(0).GetChild(0).GetPropertyAsString('text'));
    AssertEquals('Reactive binding updates instance 1', 'New:Beta', host.GetChild(1).GetChild(0).GetPropertyAsString('text'));

    engine.Evaluate('host.children[0].destroy();');
    AssertEquals('destroy() removed first instance cleanly', 1, host.ChildCount());
    AssertEquals('Remaining instance still alive', 'Beta', host.GetChild(0).GetPropertyAsString('title'));

    { Verify outer property update after destroy does not crash stale bindings }
    root.SetProperty('prefix', JSMakeString('After'));
    AssertEquals('Remaining instance binding works cleanly', 'After:Beta', host.GetChild(0).GetChild(0).GetPropertyAsString('text'));
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLLoaderSourceComponentAndActive();
var
  engine: TFloriaFTMLEngine;
  vfs: TTestVirtualFS;
  root, loaderItem: TFloriaFTMLItem;
begin
  vfs := TTestVirtualFS.Create();
  engine := TFloriaFTMLEngine.Create();
  try
    vfs.AddFile('pages/Helper.js', 'export function tag() { return "ExtPage"; }');
    vfs.AddFile('pages/PageA.ftml',
      'import "./Helper.js" as H' + LineEnding +
      'Rectangle {' + LineEnding +
      '  property string heading: H.tag();' + LineEnding +
      '  Text { text: heading; }' + LineEnding +
      '}');
    engine.SetModuleLoader(@vfs.LoadResource);

    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property string prefix: "Dyn";' + LineEnding +
      '  property int loadCount: 0;' + LineEnding +
      '  Component {' + LineEnding +
      '    id: compA;' + LineEnding +
      '    Rectangle { property string heading: root.prefix + "-Comp"; }' + LineEnding +
      '  }' + LineEnding +
      '  Loader {' + LineEnding +
      '    id: ldr;' + LineEnding +
      '    sourceComponent: compA;' + LineEnding +
      '    onLoaded: { root.loadCount = root.loadCount + 1; }' + LineEnding +
      '  }' + LineEnding +
      '  Text { id: statusLbl; text: ldr.item ? ldr.item.heading : "none"; }' + LineEnding +
      '}',
      'app.ftml');
    AssertNotNull('Loader doc failed: ' + engine.LastError, root);
    loaderItem := engine.FindItemById('ldr');
    AssertNotNull('Found Loader item', loaderItem);
    AssertEquals('Initial status Ready (1)', 1.0, loaderItem.GetPropertyAsNumber('status'), 0.001);
    AssertEquals('onLoaded fired once', 1.0, root.GetPropertyAsNumber('loadCount'), 0.001);
    AssertEquals('Bound label reflects sourceComponent item', 'Dyn-Comp', engine.FindItemById('statusLbl').GetPropertyAsString('text'));

    root.SetProperty('prefix', JSMakeString('Live'));
    AssertEquals('Binding inside loaded Component updates', 'Live-Comp', engine.FindItemById('statusLbl').GetPropertyAsString('text'));

    { Deactivate Loader and mutate root.prefix to test teardown binding safety }
    engine.Evaluate('ldr.active = false;');
    AssertEquals('Inactive status Null (0)', 0.0, loaderItem.GetPropertyAsNumber('status'), 0.001);
    AssertTrue('ldr.item cleared to null', loaderItem.GetProperty('item').IsNull());
    AssertEquals('Loader children emptied', 0, loaderItem.ChildCount());
    AssertEquals('Bound label switches to none', 'none', engine.FindItemById('statusLbl').GetPropertyAsString('text'));
    root.SetProperty('prefix', JSMakeString('Idle'));

    { Reactivate with external source file containing relative ES import }
    engine.Evaluate('ldr.sourceComponent = null; ldr.source = "./pages/PageA.ftml"; ldr.active = true;');
    AssertEquals('Reloaded source status Ready (1)', 1.0, loaderItem.GetPropertyAsNumber('status'), 0.001);
    AssertEquals('onLoaded fired twice', 2.0, root.GetPropertyAsNumber('loadCount'), 0.001);
    AssertEquals('Loaded external file heading resolved', 'ExtPage', engine.FindItemById('statusLbl').GetPropertyAsString('text'));
  finally
    engine := nil;
    vfs := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLRepeaterModelsAndListModel();
var
  engine: TFloriaFTMLEngine;
  root, col, rep, mdl, lv: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  ListModel {' + LineEnding +
      '    id: fruits;' + LineEnding +
      '    ListElement { name: "Apple"; price: 2 }' + LineEnding +
      '    ListElement { name: "Banana"; price: 1 }' + LineEnding +
      '  }' + LineEnding +
      '  Column {' + LineEnding +
      '    id: col;' + LineEnding +
      '    Text { text: "HEADER"; }' + LineEnding +
      '    Repeater {' + LineEnding +
      '      id: rep;' + LineEnding +
      '      model: fruits;' + LineEnding +
      '      Text { text: index + ":" + name + "=" + price; }' + LineEnding +
      '    }' + LineEnding +
      '    Text { text: "FOOTER"; }' + LineEnding +
      '  }' + LineEnding +
      '  ListView {' + LineEnding +
      '    id: lv;' + LineEnding +
      '    model: ["x", "y", "z"];' + LineEnding +
      '    Text { text: modelData + "-" + index; }' + LineEnding +
      '  }' + LineEnding +
      '  Text { id: countLbl; text: "Count:" + rep.count; }' + LineEnding +
      '}');
    AssertNotNull('Repeater + ListModel doc loaded: ' + engine.LastError, root);

    mdl := engine.FindItemById('fruits');
    col := engine.FindItemById('col');
    rep := engine.FindItemById('rep');
    lv := engine.FindItemById('lv');
    AssertNotNull('Found ListModel', mdl);
    AssertEquals('ListModel harvested 2 elements', 2.0, mdl.GetPropertyAsNumber('count'), 0.001);
    AssertEquals('ListElement children removed from ListModel item tree', 0, mdl.ChildCount());
    AssertEquals('Repeater count is 2', 2.0, rep.GetPropertyAsNumber('count'), 0.001);

    { Column children order: HEADER (0), Apple (1), Banana (2), Repeater (3), FOOTER (4) }
    AssertEquals('Column child count includes HEADER, 2 items, Repeater, FOOTER', 5, col.ChildCount());
    AssertEquals('Header first', 'HEADER', col.GetChild(0).GetPropertyAsString('text'));
    AssertEquals('Item 0 text', '0:Apple=2', col.GetChild(1).GetPropertyAsString('text'));
    AssertEquals('Item 1 text', '1:Banana=1', col.GetChild(2).GetPropertyAsString('text'));
    AssertTrue('Repeater stays after generated items', col.GetChild(3) = rep);
    AssertEquals('Footer stays last', 'FOOTER', col.GetChild(4).GetPropertyAsString('text'));
    AssertEquals('Bound countLbl reads 2', 'Count:2', engine.FindItemById('countLbl').GetPropertyAsString('text'));

    { ListView array model check }
    AssertEquals('ListView count is 3', 3.0, lv.GetPropertyAsNumber('count'), 0.001);
    AssertEquals('ListView child 0', 'x-0', lv.GetChild(0).GetPropertyAsString('text'));
    AssertEquals('ListView child 2', 'z-2', lv.GetChild(2).GetPropertyAsString('text'));

    { Append row to ListModel incrementally }
    engine.Evaluate('fruits.append({ name: "Cherry", price: 5 });');
    AssertEquals('Repeater count updated to 3', 3.0, rep.GetPropertyAsNumber('count'), 0.001);
    AssertEquals('Bound countLbl reads 3', 'Count:3', engine.FindItemById('countLbl').GetPropertyAsString('text'));
    AssertEquals('Column child count updated to 6', 6, col.ChildCount());
    AssertEquals('Appended item inserted before Repeater and FOOTER', '2:Cherry=5', col.GetChild(3).GetPropertyAsString('text'));
    AssertEquals('Footer still last', 'FOOTER', col.GetChild(5).GetPropertyAsString('text'));

    { setProperty updates item 1 }
    engine.Evaluate('fruits.setProperty(1, "price", 9);');
    AssertEquals('Updated row reflected in Repeater item 1', '1:Banana=9', col.GetChild(2).GetPropertyAsString('text'));

    { remove row 0 shifts indices properly }
    engine.Evaluate('fruits.remove(0);');
    AssertEquals('Repeater count reduced to 2', 2.0, rep.GetPropertyAsNumber('count'), 0.001);
    AssertEquals('Shifted item 0 now Banana', '0:Banana=9', col.GetChild(1).GetPropertyAsString('text'));
    AssertEquals('Shifted item 1 now Cherry', '1:Cherry=5', col.GetChild(2).GetPropertyAsString('text'));
    AssertEquals('Footer still last', 'FOOTER', col.GetChild(4).GetPropertyAsString('text'));

    { clear removes all generated instances cleanly }
    engine.Evaluate('fruits.clear();');
    AssertEquals('Repeater count 0 after clear', 0.0, rep.GetPropertyAsNumber('count'), 0.001);
    AssertEquals('Column retains HEADER, Repeater, FOOTER', 3, col.ChildCount());
    AssertEquals('Header still 0', 'HEADER', col.GetChild(0).GetPropertyAsString('text'));
    AssertEquals('Footer still 2', 'FOOTER', col.GetChild(2).GetPropertyAsString('text'));
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLTimersAndPromiseTick();
var
  engine: TFloriaFTMLEngine;
  root, oneShot, repTmr: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property int oneCount: 0;' + LineEnding +
      '  property int repCount: 0;' + LineEnding +
      '  property int jsVal: 0;' + LineEnding +
      '  Timer {' + LineEnding +
      '    id: oneShot;' + LineEnding +
      '    interval: 100;' + LineEnding +
      '    running: true;' + LineEnding +
      '    triggeredOnStart: true;' + LineEnding +
      '    onTriggered: { root.oneCount = root.oneCount + 1; }' + LineEnding +
      '  }' + LineEnding +
      '  Timer {' + LineEnding +
      '    id: repTmr;' + LineEnding +
      '    interval: 50;' + LineEnding +
      '    repeat: true;' + LineEnding +
      '    running: false;' + LineEnding +
      '    onTriggered: { root.repCount = root.repCount + 1; }' + LineEnding +
      '  }' + LineEnding +
      '  Component.onCompleted: {' + LineEnding +
      '    Promise.resolve(42).then(function(v) { root.jsVal = v; });' + LineEnding +
      '  }' + LineEnding +
      '}');
    AssertNotNull('Timer + Promise doc loaded: ' + engine.LastError, root);
    oneShot := engine.FindItemById('oneShot');
    repTmr := engine.FindItemById('repTmr');

    AssertEquals('triggeredOnStart fired immediately', 1.0, root.GetPropertyAsNumber('oneCount'), 0.001);
    AssertTrue('oneShot still running for interval', oneShot.GetPropertyAsBoolean('running'));
    AssertEquals('NextTickDelayMS reports 100ms', 100, engine.NextTickDelayMS());

    engine.Tick(50.0);
    AssertEquals('50ms tick drained promise microtasks', 42.0, root.GetPropertyAsNumber('jsVal'), 0.001);
    AssertEquals('50ms not yet 100ms', 1.0, root.GetPropertyAsNumber('oneCount'), 0.001);
    AssertEquals('NextTickDelayMS now 50ms', 50, engine.NextTickDelayMS());

    engine.Tick(50.0);
    AssertEquals('100ms fired oneShot', 2.0, root.GetPropertyAsNumber('oneCount'), 0.001);
    AssertFalse('Non-repeating timer stopped automatically', oneShot.GetPropertyAsBoolean('running'));
    AssertEquals('No active timers left (-1)', -1, engine.NextTickDelayMS());

    engine.Evaluate('repTmr.start();');
    AssertTrue('repTmr running after start()', repTmr.GetPropertyAsBoolean('running'));
    engine.Tick(120.0);
    AssertEquals('Repeating timer fired twice over 120ms', 2.0, root.GetPropertyAsNumber('repCount'), 0.001);
    engine.Evaluate('repTmr.stop();');
    AssertFalse('repTmr stopped cleanly', repTmr.GetPropertyAsBoolean('running'));
    AssertEquals('Idle again (-1)', -1, engine.NextTickDelayMS());
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLBehaviorAndSequentialAnimations();
var
  engine: TFloriaFTMLEngine;
  root, box, follower, colRect, seqBox, seq: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property bool expand: false;' + LineEnding +
      '  property int seqDone: 0;' + LineEnding +
      '  Rectangle {' + LineEnding +
      '    id: box;' + LineEnding +
      '    width: root.expand ? 200 : 100;' + LineEnding +
      '    Behavior on width {' + LineEnding +
      '      NumberAnimation { duration: 200; easing.type: "Linear"; }' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '  Rectangle {' + LineEnding +
      '    id: follower;' + LineEnding +
      '    width: box.width + 20;' + LineEnding +
      '  }' + LineEnding +
      '  Rectangle {' + LineEnding +
      '    id: colRect;' + LineEnding +
      '    color: "#000000";' + LineEnding +
      '    Behavior on color {' + LineEnding +
      '      ColorAnimation { duration: 100; }' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '  Rectangle { id: seqBox; x: 10; }' + LineEnding +
      '  SequentialAnimation {' + LineEnding +
      '    id: seq;' + LineEnding +
      '    PauseAnimation { duration: 50; }' + LineEnding +
      '    NumberAnimation { target: seqBox; property: "x"; from: 10; to: 110; duration: 100; }' + LineEnding +
      '    onFinished: { root.seqDone = 1; }' + LineEnding +
      '  }' + LineEnding +
      '}');
    AssertNotNull('Behavior + Animation doc loaded: ' + engine.LastError, root);
    box := engine.FindItemById('box');
    follower := engine.FindItemById('follower');
    colRect := engine.FindItemById('colRect');
    seqBox := engine.FindItemById('seqBox');
    seq := engine.FindItemById('seq');

    AssertEquals('Initial box width snapped to 100', 100.0, box.Width, 0.001);
    AssertEquals('Initial follower width is 120', 120.0, follower.Width, 0.001);

    root.SetProperty('expand', JSMakeBoolean(True));
    AssertEquals('Behavior holds box width at start of frame', 100.0, box.Width, 0.001);
    AssertTrue('Animation reports active', engine.HasActiveAnimations());

    engine.Tick(100.0);
    AssertEquals('Midpoint box width interpolated to 150', 150.0, box.Width, 0.001);
    AssertEquals('Dependent follower binding tracks animated width (170)', 170.0, follower.Width, 0.001);

    engine.Tick(100.0);
    AssertEquals('Completed box width reached 200', 200.0, box.Width, 0.001);
    AssertEquals('Follower reached 220', 220.0, follower.Width, 0.001);
    AssertFalse('Animation finished and idle', engine.HasActiveAnimations());

    { Binding remains live: toggling expand=false reverses cleanly }
    root.SetProperty('expand', JSMakeBoolean(False));
    engine.Tick(100.0);
    AssertEquals('Reverse midpoint box width is 150', 150.0, box.Width, 0.001);
    engine.Tick(100.0);
    AssertEquals('Reverse finished back at 100', 100.0, box.Width, 0.001);

    { ColorAnimation midpoint check }
    colRect.SetProperty('color', JSMakeString('#ffffff'));
    engine.Tick(50.0);
    AssertEquals('ColorAnimation midpoint', '#808080', colRect.GetPropertyAsString('color'));
    engine.Tick(50.0);
    AssertEquals('ColorAnimation completed', '#FFFFFF', colRect.GetPropertyAsString('color'));

    { SequentialAnimation check: Pause -> NumberAnimation -> onFinished }
    engine.Evaluate('seq.start();');
    engine.Tick(50.0);
    AssertEquals('PauseAnimation completed after 50ms, seqBox still 10', 10.0, seqBox.X, 0.001);
    AssertEquals('seqDone still 0 before second phase', 0.0, root.GetPropertyAsNumber('seqDone'), 0.001);
    engine.Tick(50.0);
    AssertEquals('Sequential child 2 midpoint at 60', 60.0, seqBox.X, 0.001);
    engine.Tick(50.0);
    AssertEquals('Sequential child 2 finished at 110', 110.0, seqBox.X, 0.001);
    AssertEquals('Sequential onFinished fired', 1.0, root.GetPropertyAsNumber('seqDone'), 0.001);
    AssertTrue('Seq child ptr check', seq <> nil);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLStatesTransitionsAndConnections();
var
  engine: TFloriaFTMLEngine;
  root, card, btn: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property bool activeMode: false;' + LineEnding +
      '  property int connHits: 0;' + LineEnding +
      '  Rectangle {' + LineEnding +
      '    id: card;' + LineEnding +
      '    width: 120;' + LineEnding +
      '    color: "#112233";' + LineEnding +
      '    states: [' + LineEnding +
      '      State {' + LineEnding +
      '        name: "open";' + LineEnding +
      '        when: root.activeMode;' + LineEnding +
      '        PropertyChanges { target: card; width: 220; color: "#ff0000"; }' + LineEnding +
      '      }' + LineEnding +
      '    ]' + LineEnding +
      '    transitions: [' + LineEnding +
      '      Transition {' + LineEnding +
      '        from: ""; to: "open"; reversible: true;' + LineEnding +
      '        NumberAnimation { property: "width"; duration: 100; }' + LineEnding +
      '      }' + LineEnding +
      '    ]' + LineEnding +
      '  }' + LineEnding +
      '  Button { id: btn; }' + LineEnding +
      '  Connections {' + LineEnding +
      '    target: btn;' + LineEnding +
      '    onClicked: { root.connHits = root.connHits + 1; }' + LineEnding +
      '  }' + LineEnding +
      '}');
    AssertNotNull('States + Transitions + Connections doc loaded: ' + engine.LastError, root);
    card := engine.FindItemById('card');
    btn := engine.FindItemById('btn');

    AssertEquals('Initial state is empty', '', card.GetPropertyAsString('state'));
    AssertEquals('Initial card width 120', 120.0, card.Width, 0.001);

    root.SetProperty('activeMode', JSMakeBoolean(True));
    AssertEquals('State switched to open', 'open', card.GetPropertyAsString('state'));
    AssertEquals('PropertyChanges applied non-animated color immediately', '#ff0000', card.GetPropertyAsString('color'));
    engine.Tick(50.0);
    AssertEquals('Transition animated width midpoint to 170', 170.0, card.Width, 0.001);
    engine.Tick(50.0);
    AssertEquals('Transition finished width at 220', 220.0, card.Width, 0.001);

    { Return to default state cleanly }
    root.SetProperty('activeMode', JSMakeBoolean(False));
    AssertEquals('State returned to default empty string', '', card.GetPropertyAsString('state'));
    AssertEquals('Original color restored', '#112233', card.GetPropertyAsString('color'));
    engine.Tick(100.0);
    AssertEquals('Reversible transition animated width back to 120', 120.0, card.Width, 0.001);

    { Connections forwarding test }
    btn.EmitSignal('clicked');
    AssertEquals('Connections handled signal from target', 1.0, root.GetPropertyAsNumber('connHits'), 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLEngineTest.TestFTMLConditionalBinding();
var
  engine: TFloriaFTMLEngine;
  root, lbl: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property int step: 1;' + LineEnding +
      '  property string alt: "A";' + LineEnding +
      '  property bool overrideActive: false;' + LineEnding +
      '  Text { id: statusLbl; text: "Normal:" + root.step; }' + LineEnding +
      '  Binding {' + LineEnding +
      '    target: statusLbl;' + LineEnding +
      '    property: "text";' + LineEnding +
      '    value: "OVR:" + root.alt;' + LineEnding +
      '    when: root.overrideActive;' + LineEnding +
      '  }' + LineEnding +
      '}');
    AssertNotNull('Conditional Binding doc loaded: ' + engine.LastError, root);
    lbl := engine.FindItemById('statusLbl');

    AssertEquals('Initial original binding active', 'Normal:1', lbl.GetPropertyAsString('text'));
    root.SetProperty('step', JSMakeNumber(2));
    AssertEquals('Original binding updates reactively', 'Normal:2', lbl.GetPropertyAsString('text'));

    root.SetProperty('overrideActive', JSMakeBoolean(True));
    AssertEquals('Conditional Binding engaged on when=true', 'OVR:A', lbl.GetPropertyAsString('text'));
    root.SetProperty('alt', JSMakeString('B'));
    AssertEquals('Conditional Binding updates while active', 'OVR:B', lbl.GetPropertyAsString('text'));

    root.SetProperty('step', JSMakeNumber(5));
    AssertEquals('Original binding stayed suspended during override', 'OVR:B', lbl.GetPropertyAsString('text'));

    root.SetProperty('overrideActive', JSMakeBoolean(False));
    AssertEquals('Original binding resumed & evaluated latest dependency on when=false', 'Normal:5', lbl.GetPropertyAsString('text'));
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLBindingTest.TestFastAndFallbackBindings();
var
  engine: TFloriaFTMLEngine;
  root, fast, fallback, chain, textItem, negative: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle { id: root; width: 50;' +
      '  Rectangle { id: fast; width: root.width + 10; }' +
      '  Rectangle { id: fallback; width: root.width > 100 ? 1 : 2; }' +
      '  Rectangle { id: chain; width: fast.width + 5; }' +
      '  Rectangle { id: textItem; text: "F:" + fast.width; }' +
      '  Rectangle { id: negative; width: -root.width; }' +
      '}');
    AssertNotNull('Loaded root for fast bindings', root);
    fast := engine.FindItemById('fast');
    fallback := engine.FindItemById('fallback');
    chain := engine.FindItemById('chain');
    textItem := engine.FindItemById('textItem');
    negative := engine.FindItemById('negative');
    AssertNotNull('Found fast binding item', fast);
    AssertNotNull('Found fallback binding item', fallback);
    AssertNotNull('Found chained binding item', chain);
    AssertNotNull('Found string binding item', textItem);
    AssertNotNull('Found unary binding item', negative);

    AssertEquals('fast binding initial value', 60.0, fast.Width, 0.001);
    AssertEquals('fallback binding initial value', 2.0, fallback.Width, 0.001);
    AssertEquals('chained binding initial value', 65.0, chain.Width, 0.001);
    AssertEquals('string snippet binding', 'F:60', textItem.GetPropertyAsString('text'));
    AssertEquals('unary-minus snippet binding', -50.0, negative.Width, 0.001);

    root.Width := 150.0;
    AssertEquals('fast binding updated without the VM', 160.0, fast.Width, 0.001);
    AssertEquals('fallback binding updated through the VM', 1.0, fallback.Width, 0.001);
    AssertEquals('chained binding follows the fast binding', 165.0, chain.Width, 0.001);
    AssertEquals('string snippet binding updates', 'F:160', textItem.GetPropertyAsString('text'));
    AssertEquals('unary-minus snippet binding updates', -150.0, negative.Width, 0.001);

    root.Width := 250.0;
    AssertEquals('fast binding updated repeatedly', 260.0, fast.Width, 0.001);
    AssertEquals('fallback binding updated repeatedly', 1.0, fallback.Width, 0.001);
    AssertEquals('chained binding updated repeatedly', 265.0, chain.Width, 0.001);
  finally
    engine := nil;
  end;
end;

{ TFloriaFTMLAnchorsAndLayoutsTest }

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestSemanticAnchorLines();
var
  item: TFloriaFTMLItem;
  vLeft, vTop, vRight, vBottom: TFloriaJSValue;
  line: TFloriaFTMLAnchorLine;
begin
  item := TFloriaFTMLItem.CreateItem('Item');
  try
    item.Id := 'testItem';
    vLeft := item.GetProperty('left');
    AssertTrue('left returns object', vLeft.IsObject());
    AssertTrue('left is TFloriaFTMLAnchorLine', vLeft.ObjVal is TFloriaFTMLAnchorLine);
    line := TFloriaFTMLAnchorLine(vLeft.ObjVal);
    AssertTrue('line item is item', line.Item = item);
    AssertEquals('line edge is left', 'left', AnchorEdgeToString(line.Edge));
    AssertTrue('is horizontal edge', IsHorizontalAnchorEdge(line.Edge));

    vTop := item.GetProperty('top');
    line := TFloriaFTMLAnchorLine(vTop.ObjVal);
    AssertEquals('line edge is top', 'top', AnchorEdgeToString(line.Edge));
    AssertTrue('is vertical edge', IsVerticalAnchorEdge(line.Edge));

    vRight := item.GetProperty('right');
    line := TFloriaFTMLAnchorLine(vRight.ObjVal);
    AssertEquals('line edge is right', 'right', AnchorEdgeToString(line.Edge));

    vBottom := item.GetProperty('bottom');
    line := TFloriaFTMLAnchorLine(vBottom.ObjVal);
    AssertEquals('line edge is bottom', 'bottom', AnchorEdgeToString(line.Edge));
  finally
    item := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestAnchorsFillAndMargins();
var
  engine: TFloriaFTMLEngine;
  root, inner: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: root; width: 400; height: 300;' +
      '  Rectangle {' +
      '    id: inner;' +
      '    anchors.fill: parent;' +
      '    anchors.margins: 20;' +
      '  }' +
      '}');
    AssertNotNull('Root loaded', root);
    inner := engine.FindItemById('inner');
    AssertNotNull('inner found', inner);
    AssertEquals('inner X is 20', 20.0, inner.X, 0.001);
    AssertEquals('inner Y is 20', 20.0, inner.Y, 0.001);
    AssertEquals('inner Width is 360', 360.0, inner.Width, 0.001);
    AssertEquals('inner Height is 260', 260.0, inner.Height, 0.001);

    // Dynamic resize of root
    root.Width := 500.0;
    root.Height := 400.0;
    AssertEquals('inner Width updated to 460', 460.0, inner.Width, 0.001);
    AssertEquals('inner Height updated to 360', 360.0, inner.Height, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestOpposingAnchorsOverrideExplicitSize();
var
  engine: TFloriaFTMLEngine;
  root, panel: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: root; width: 600; height: 400;' +
      '  Rectangle {' +
      '    id: panel;' +
      '    width: 100;' +
      '    height: 80;' +
      '    anchors.left: parent.left;' +
      '    anchors.right: parent.right;' +
      '    anchors.top: parent.top;' +
      '    anchors.bottom: parent.bottom;' +
      '    anchors.leftMargin: 10;' +
      '    anchors.rightMargin: 20;' +
      '    anchors.topMargin: 30;' +
      '    anchors.bottomMargin: 40;' +
      '  }' +
      '}');
    AssertNotNull('Root loaded', root);
    panel := engine.FindItemById('panel');
    AssertNotNull('panel found', panel);
    AssertEquals('panel X is 10', 10.0, panel.X, 0.001);
    AssertEquals('panel Y is 30', 30.0, panel.Y, 0.001);
    AssertEquals('panel Width is overridden to 570', 570.0, panel.Width, 0.001);
    AssertEquals('panel Height is overridden to 330', 330.0, panel.Height, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestSiblingAnchoringAndReactivity();
var
  engine: TFloriaFTMLEngine;
  root, header, content: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Rectangle {' +
      '  id: root; width: 500; height: 500;' +
      '  Rectangle {' +
      '    id: header;' +
      '    x: 10; y: 10; width: 480; height: 80;' +
      '  }' +
      '  Rectangle {' +
      '    id: content;' +
      '    anchors.top: header.bottom;' +
      '    anchors.left: parent.left;' +
      '    anchors.right: parent.right;' +
      '    anchors.topMargin: 15;' +
      '    anchors.leftMargin: 10;' +
      '    anchors.rightMargin: 10;' +
      '    height: 200;' +
      '  }' +
      '}');
    AssertNotNull('Root loaded', root);
    header := engine.FindItemById('header');
    content := engine.FindItemById('content');
    AssertNotNull('header found', header);
    AssertNotNull('content found', content);

    // Initial content bounds
    AssertEquals('content X is 10', 10.0, content.X, 0.001);
    AssertEquals('content Y is 105', 105.0, content.Y, 0.001);
    AssertEquals('content Width is 480', 480.0, content.Width, 0.001);
    AssertEquals('content Height is 200', 200.0, content.Height, 0.001);

    // Dynamically increase header height: content.Y must reactively move down
    header.Height := 120.0;
    AssertEquals('content Y reactively updated to 145', 145.0, content.Y, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestFlexBoxLayoutAndProperties();
var
  engine: TFloriaFTMLEngine;
  root, b1, b2: TFloriaFTMLItem;
  flex: TFloriaFTMLFlexBox;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'FlexBox {' +
      '  id: flex;' +
      '  width: 400; height: 200;' +
      '  direction: "column";' +
      '  gap: 12;' +
      '  justifyContent: "space-between";' +
      '  alignItems: "center";' +
      '  Button { id: b1; flexGrow: 1.0; alignSelf: "stretch"; }' +
      '  Button { id: b2; flexGrow: 2.0; }' +
      '}');
    AssertNotNull('Root loaded', root);
    AssertTrue('root is TFloriaFTMLFlexBox', root is TFloriaFTMLFlexBox);
    flex := TFloriaFTMLFlexBox(root);
    AssertEquals('Direction is column', 'column', flex.Direction);
    AssertEquals('Gap is 12', 12.0, flex.Gap, 0.001);
    AssertEquals('JustifyContent is space-between', 'space-between', flex.JustifyContent);
    AssertEquals('AlignItems is center', 'center', flex.AlignItems);

    b1 := engine.FindItemById('b1');
    b2 := engine.FindItemById('b2');
    AssertNotNull('b1 found', b1);
    AssertNotNull('b2 found', b2);
    AssertEquals('b1 flexGrow is 1.0', 1.0, b1.FlexGrow, 0.001);
    AssertEquals('b1 alignSelf is stretch', 'stretch', b1.AlignSelf);
    AssertEquals('b2 flexGrow is 2.0', 2.0, b2.FlexGrow, 0.001);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestGridLayoutAndProperties();
var
  engine: TFloriaFTMLEngine;
  root, c1, c2: TFloriaFTMLItem;
  grid: TFloriaFTMLGrid;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Grid {' +
      '  id: grid;' +
      '  columns: 3;' +
      '  gap: 16;' +
      '  Rectangle { id: c1; gridColumn: 0; gridRow: 0; colSpan: 2; }' +
      '  Rectangle { id: c2; gridColumn: 2; gridRow: 0; }' +
      '}');
    AssertNotNull('Root loaded', root);
    AssertTrue('root is TFloriaFTMLGrid', root is TFloriaFTMLGrid);
    grid := TFloriaFTMLGrid(root);
    AssertEquals('Columns is 3', 3, grid.Columns);
    AssertEquals('Gap is 16', 16.0, grid.Gap, 0.001);

    c1 := engine.FindItemById('c1');
    c2 := engine.FindItemById('c2');
    AssertNotNull('c1 found', c1);
    AssertNotNull('c2 found', c2);
    AssertEquals('c1 gridColumn is 0', 0, c1.GridColumn);
    AssertEquals('c1 colSpan is 2', 2, c1.ColSpan);
    AssertEquals('c2 gridColumn is 2', 2, c2.GridColumn);
    AssertEquals('c2 colSpan is 1', 1, c2.ColSpan);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestQmlLayoutAliases();
var
  engine: TFloriaFTMLEngine;
  root, item1: TFloriaFTMLItem;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    root := engine.LoadString(
      'Item {' +
      '  Item {' +
      '    id: item1;' +
      '    Layout.fillWidth: true;' +
      '    Layout.preferredHeight: 48;' +
      '    Layout.column: 1;' +
      '    Layout.row: 2;' +
      '    Layout.columnSpan: 3;' +
      '    Layout.alignment: "center";' +
      '  }' +
      '}');
    AssertNotNull('Root loaded', root);
    item1 := engine.FindItemById('item1');
    AssertNotNull('item1 found', item1);
    AssertEquals('item1 flexGrow is 1.0 via Layout.fillWidth', 1.0, item1.FlexGrow, 0.001);
    AssertEquals('item1 height is 48 via Layout.preferredHeight', 48.0, item1.Height, 0.001);
    AssertEquals('item1 gridColumn is 1 via Layout.column', 1, item1.GridColumn);
    AssertEquals('item1 gridRow is 2 via Layout.row', 2, item1.GridRow);
    AssertEquals('item1 colSpan is 3 via Layout.columnSpan', 3, item1.ColSpan);
    AssertEquals('item1 alignSelf is center via Layout.alignment', 'center', item1.AlignSelf);
    AssertTrue('Layout.fillWidth property reads True', item1.GetProperty('Layout.fillWidth').ToBoolean());
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLAnchorsAndLayoutsTest.TestTemplateCallerParentAnchors();
var
  tmpDir, pageCompPath, cardCompPath, mainPath: string;
  sl: TStringList;
  engine: TFloriaFTMLEngine;
  root, pageItem, cardItem: TFloriaFTMLItem;
begin
  tmpDir := '/tmp/floriajs_tmpl_anchor_test_' + IntToStr(Random(1000000));
  ForceDirectories(tmpDir);
  pageCompPath := tmpDir + '/PageWrap.ftml';
  cardCompPath := tmpDir + '/CardBox.ftml';
  mainPath := tmpDir + '/main.ftml';

  sl := TStringList.Create();
  try
    sl.Text :=
      'Rectangle {' + LineEnding +
      '  anchors.fill: parent;' + LineEnding +
      '}';
    sl.SaveToFile(pageCompPath);

    sl.Text :=
      'Rectangle {' + LineEnding +
      '  anchors.left: parent.left;' + LineEnding +
      '  anchors.leftMargin: 36;' + LineEnding +
      '  anchors.right: parent.right;' + LineEnding +
      '  anchors.rightMargin: 36;' + LineEnding +
      '}';
    sl.SaveToFile(cardCompPath);

    sl.Text :=
      'import "./PageWrap.ftml"' + LineEnding +
      'import "./CardBox.ftml"' + LineEnding +
      'Rectangle {' + LineEnding +
      '  width: 800;' + LineEnding +
      '  height: 600;' + LineEnding +
      '  Rectangle {' + LineEnding +
      '    id: pageHost;' + LineEnding +
      '    x: 240; y: 58; width: 560; height: 542;' + LineEnding +
      '    PageWrap {' + LineEnding +
      '      id: myPage;' + LineEnding +
      '      CardBox {' + LineEnding +
      '        id: myCard;' + LineEnding +
      '        anchors.top: parent.top;' + LineEnding +
      '        anchors.topMargin: 4;' + LineEnding +
      '        height: 64;' + LineEnding +
      '      }' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '}';
    sl.SaveToFile(mainPath);

    engine := TFloriaFTMLEngine.Create();
    try
      root := engine.LoadFile(mainPath);
      AssertNotNull('Root loaded', root);
      pageItem := engine.FindItemById('myPage');
      cardItem := engine.FindItemById('myCard');
      AssertNotNull('myPage found', pageItem);
      AssertNotNull('myCard found', cardItem);
      AssertEquals('Card Y is relative to PageWrap (topMargin 4, not parent offset 58)', 4.0, cardItem.Y, 0.001);
      AssertEquals('Card X respects template leftMargin', 36.0, cardItem.X, 0.001);
      AssertEquals('Card Width stretches inside PageWrap', 560.0 - 72.0, cardItem.Width, 0.001);
    finally
      engine := nil;
    end;
  finally
    sl := nil;
    if FileExists(pageCompPath) then DeleteFile(pageCompPath);
    if FileExists(cardCompPath) then DeleteFile(cardCompPath);
    if FileExists(mainPath) then DeleteFile(mainPath);
    RemoveDir(tmpDir);
  end;
end;

{ TFloriaFTMLLifecycleTest }

const
  LIFECYCLE_FTML =
    'Rectangle {' +
    '  id: mainWindow;' +
    '  width: 600;' +
    '  height: 400;' +
    '  Rectangle {' +
    '    id: cardView;' +
    '    width: parent.width - 40;' +
    '    Text { id: sizeLabel; text: "Card: " + cardView.width; }' +
    '  }' +
    '}';

procedure TFloriaFTMLLifecycleTest.TestReloadDoesNotGrowHeap();
var
  engine: TFloriaFTMLEngine;
  objCount, envCount, i: Int32;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    engine.LoadString(LIFECYCLE_FTML);
    objCount := engine.JSContext.Heap.GetObjectCount();
    envCount := engine.JSContext.Heap.GetEnvironmentCount();

    for i := 1 to 3 do
      engine.LoadString(LIFECYCLE_FTML);

    AssertTrue('Heap object count must not grow across reloads (' +
      IntToStr(objCount) + ' -> ' + IntToStr(engine.JSContext.Heap.GetObjectCount()) + ')',
      objCount = engine.JSContext.Heap.GetObjectCount());
    AssertTrue('Heap environment count must not grow across reloads (' +
      IntToStr(envCount) + ' -> ' + IntToStr(engine.JSContext.Heap.GetEnvironmentCount()) + ')',
      envCount = engine.JSContext.Heap.GetEnvironmentCount());
    AssertTrue('Bindings must not be duplicated by reloads (' +
      IntToStr(engine.BindingManager.BindingCount) + ')',
      engine.BindingManager.BindingCount = 2);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLLifecycleTest.TestReloadWithdrawsDocumentIds();
var
  engine: TFloriaFTMLEngine;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    engine.LoadString(LIFECYCLE_FTML);
    AssertNotNull('mainWindow resolves before reload', engine.FindItemById('mainWindow'));

    engine.LoadString('Rectangle { id: otherWindow; width: 300; height: 200; }');

    AssertTrue('Stale document id must not resolve after reload',
      engine.FindItemById('mainWindow') = nil);
    AssertNotNull('New document id resolves', engine.FindItemById('otherWindow'));
    AssertTrue('Global scope must not keep the stale document id',
      not engine.JSContext.GlobalEnv.HasLocal('mainWindow'));
    AssertTrue('Global scope must expose the new document id',
      engine.JSContext.GlobalEnv.HasLocal('otherWindow'));
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLLifecycleTest.TestExternalContextIsRestoredOnFree();
var
  ctx: TFloriaJSContext;
  engine: TFloriaFTMLEngine;
  baseObjects, baseEnvs: Int32;
begin
  ctx := TFloriaJSContext.Create(nil);
  try
    { A pristine context only holds the shared standard library. }
    baseObjects := ctx.Heap.GetObjectCount();
    baseEnvs := ctx.Heap.GetEnvironmentCount();

    engine := TFloriaFTMLEngine.Create(ctx);
    try
      engine.LoadString(LIFECYCLE_FTML);
      AssertTrue('Loading a document must grow the shared context',
        ctx.Heap.GetObjectCount() > baseObjects);
    finally
      engine := nil;
    end;

    AssertTrue('Freeing the engine must release the document objects (' +
      IntToStr(ctx.Heap.GetObjectCount()) + ' vs ' + IntToStr(baseObjects) + ')',
      ctx.Heap.GetObjectCount() = baseObjects);
    AssertTrue('Freeing the engine must release the document environments (' +
      IntToStr(ctx.Heap.GetEnvironmentCount()) + ' vs ' + IntToStr(baseEnvs) + ')',
      ctx.Heap.GetEnvironmentCount() = baseEnvs);
  finally
    ctx := nil;
  end;
end;

procedure TFloriaFTMLLifecycleTest.TestFailedLoadKeepsEngineConsistent();
var
  engine: TFloriaFTMLEngine;
  baselineObjects, baselineEnvs: Int32;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    { A pristine engine only holds the shared standard library. }
    baselineObjects := engine.JSContext.Heap.GetObjectCount();
    baselineEnvs := engine.JSContext.Heap.GetEnvironmentCount();

    engine.LoadString(LIFECYCLE_FTML);
    AssertTrue('Loading a document must grow the heap',
      engine.JSContext.Heap.GetObjectCount() > baselineObjects);

    AssertTrue('A malformed document must fail to load',
      engine.LoadString('Rectangle { id: broken; width: ') = nil);
    AssertTrue('A failed load must report an error', engine.HasErrors());

    { The failed document must not leave the previous document behind. }
    AssertTrue('Failed load must release the previous document objects (' +
      IntToStr(engine.JSContext.Heap.GetObjectCount()) + ' vs ' +
      IntToStr(baselineObjects) + ')',
      engine.JSContext.Heap.GetObjectCount() = baselineObjects);
    AssertTrue('Failed load must release the previous document environments (' +
      IntToStr(engine.JSContext.Heap.GetEnvironmentCount()) + ' vs ' +
      IntToStr(baselineEnvs) + ')',
      engine.JSContext.Heap.GetEnvironmentCount() = baselineEnvs);
    AssertTrue('Failed load must withdraw the previous document ids',
      engine.FindItemById('mainWindow') = nil);
  finally
    engine := nil;
  end;
end;

procedure TFloriaFTMLLifecycleTest.TestRuntimeClosureSurvivesDocumentReload();
var
  engine: TFloriaFTMLEngine;
  btn: TFloriaFTMLItem;
  res: TFloriaJSResult;
begin
  engine := TFloriaFTMLEngine.Create();
  try
    { The handler publishes a closure into the global scope at runtime. That
      closure points into the document AST, which a reload discards. }
    AssertTrue('The document must load',
      engine.LoadString(
        'Button { id: btn; onClicked: { helper = function() { return 42; }; } }') <> nil);

    btn := engine.FindItemById('btn');
    AssertTrue('The button must be registered', btn <> nil);
    btn.EmitSignal('clicked');

    res := engine.JSContext.Evaluate('helper();');
    AssertEquals('The runtime closure must work while the document is loaded',
      '42', res.StringValue);

    { Reloading discards the AST the closure was declared in. }
    AssertTrue('The second document must load',
      engine.LoadString('Text { id: label; }') <> nil);

    res := engine.JSContext.Evaluate('helper();');
    AssertEquals('The runtime closure must survive a document reload', '42',
      res.StringValue);
  finally
    engine := nil;
  end;
end;


end.
