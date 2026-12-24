program TestRunner;

uses
  Classes, SysUtils, Math, Generics.Collections,
  blaise.testing, blaise.testing.runner.text,
  floriajs,
  Floria.Toolkit,
  Floria.Toolkit.FTML.Res,
  Floria.Toolkit.FTML,
  Floria.FTML.Test;

type
  { Test 9: Declarative FTML Host, Bindings & Signals }
  TFTMLIntegrationTest = class(TTestCase)
  published
    procedure TestFTMLHostCreation();
    procedure TestFTMLLoadStringAndHierarchy();
    procedure TestFTMLReactivePropertyPropagation();
    procedure TestFTMLButtonClickSignalExecution();
    procedure TestFTMLHostFunctionInterop();
    procedure TestFTMLWindowLifecycle();
    procedure TestFTMLAnchorsAndGeometry();
    procedure TestFTMLFlexBoxAndGridContainers();
    procedure TestFTMLContainerAndPanel();
    procedure TestFTMLReadComponentRes();
    procedure TestFTMLDeclarativeVisibility();
    procedure TestFTMLNotebookProperties();
    procedure TestFTMLExtendedClientAreaDeclarative();
    procedure TestFTMLUrlEntryDeclarative();
    procedure TestFTMLRemainingWidgetsDeclarative();
    procedure TestFTMLEntryCursorPositionPreservedOnEdit();
    procedure TestFTMLStrictCanonicalAndNewWidgets();
    procedure TestFTMLMenuItemDisabledAndReactiveSync();
    procedure TestFTMLUnsizedLabelNestedAndTabGeometry();
    procedure TestFTMLMainMenuResizesWithWindow();
    procedure TestFTMLEmbeddedMultiFileAndJSImports();
    procedure TestFTMLAliasDefaultSlotAndCustomSignal();
    procedure TestFTMLDynamicLoaderRepeaterAndCreateObject();
    procedure TestFTMLTimersAnimationsStatesAndTwoWaySync();
    procedure TestFTMLPublishedEventBindingAndFormHooks();
  end;

  { Helper TFtFTMLForm subclass exercising BindFTMLWidgets + MethodAddress event binding }
  TTestBoundForm = class(TFtFTMLForm)
  public
    FBindWidgetsCalls: Int32;
    FSaveClicks: Int32;
    FCheckChanges: Int32;
    FLastChecked: Boolean;
    FSelectIndex: Int32;
    FSelectText: string;
    FLastInputText: string;
    FSubmitText: string;
    BtnSave: TFtButton;
    ChkOpt: TFtCheckBox;
    SegMode: TFtSegmentedControl;
    TxtQuery: TFtTextInput;
  protected
    procedure BindFTMLWidgets(); override;
  published
    procedure btnSaveClick(Sender: TObject);
    procedure HandleSharedCheck(Sender: TObject; AChecked: Boolean);
    procedure segModeSelect(Sender: TObject; ASelectedIndex: Int32; const AText: string);
    procedure txtQueryChange(Sender: TObject; const AText: string);
    procedure txtQuerySubmit(Sender: TObject; const AText: string);
  end;

{ TFTMLIntegrationTest }

function HostNativeAdd(const AArgs: array of TFloriaJSValue; AThis: TFloriaJSValue): TFloriaJSValue;
begin
  if Length(AArgs) >= 2 then
    Result := JSMakeNumber(AArgs[0].ToNumber() + AArgs[1].ToNumber())
  else
    Result := JSMakeNumber(0.0);
end;

procedure TFTMLIntegrationTest.TestFTMLHostCreation();
var
  win: TFtWindow;
  host: TFtFTMLHost;
begin
  win := TFtWindow.Create(400, 300, 'Test Win');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 400, 300);
    AssertNotNull('Host engine should be initialized', host.Engine);
    AssertNull('Initial RootItem is nil', host.RootItem);
    AssertNull('Initial RootWidget is nil', host.RootWidget);
    AssertFalse('Should have no errors', host.HasErrors);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLLoadStringAndHierarchy();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  root: TFloriaFTMLItem;
  cardW, titleW, btnW: TFtWidget;
const
  SRC =
    'Rectangle {' + LineEnding +
    '  id: mainCard;' + LineEnding +
    '  width: 300; height: 200;' + LineEnding +
    '  cornerRadius: 8;' + LineEnding +
    '  color: "#222233";' + LineEnding +
    '  Label {' + LineEnding +
    '    id: titleLabel;' + LineEnding +
    '    text: "Welcome to FTML";' + LineEnding +
    '  }' + LineEnding +
    '  Button {' + LineEnding +
    '    id: actionBtn;' + LineEnding +
    '    text: "Click Here";' + LineEnding +
    '  }' + LineEnding +
    '}';
begin
  win := TFtWindow.Create(400, 300, 'Test Win');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 400, 300);
    root := host.LoadString(SRC);
    AssertNotNull('Root item returned', root);
    AssertEquals('Root item type', 'Rectangle', root.TypeName);
    AssertEquals('Root item ID', 'mainCard', root.Id);

    cardW := host.FindWidget('mainCard');
    AssertNotNull('Found mainCard widget', cardW);
    AssertTrue('mainCard is TFtContainer', cardW is TFtContainer);
    AssertEquals('Container radius', 8.0, TFtContainer(cardW).CornerRadius, 0.001);

    titleW := host.FindWidget('titleLabel');
    AssertNotNull('Found titleLabel widget', titleW);
    AssertTrue('titleLabel is TFtLabel', titleW is TFtLabel);
    AssertEquals('titleLabel text', 'Welcome to FTML', TFtLabel(titleW).Text);

    btnW := host.FindWidget('actionBtn');
    AssertNotNull('Found actionBtn widget', btnW);
    AssertTrue('actionBtn is TFtButton', btnW is TFtButton);
    AssertEquals('actionBtn caption', 'Click Here', TFtButton(btnW).Text);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLReactivePropertyPropagation();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  root: TFloriaFTMLItem;
  labelW: TFtWidget;
const
  SRC =
    'Rectangle {' + LineEnding +
    '  id: root;' + LineEnding +
    '  property string statusMsg: "Initializing";' + LineEnding +
    '  Label {' + LineEnding +
    '    id: statusLbl;' + LineEnding +
    '    text: "Status: " + root.statusMsg;' + LineEnding +
    '  }' + LineEnding +
    '}';
begin
  win := TFtWindow.Create(400, 300, 'Test Win');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 400, 300);
    root := host.LoadString(SRC);
    AssertNotNull('Root item', root);

    labelW := host.FindWidget('statusLbl');
    AssertNotNull('Found statusLbl', labelW);
    AssertEquals('Initial label text', 'Status: Initializing', TFtLabel(labelW).Text);

    // Update statusMsg on root
    root.SetProperty('statusMsg', JSMakeString('Ready'));
    host.SyncProperties();
    AssertEquals('Updated label text', 'Status: Ready', TFtLabel(labelW).Text);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLButtonClickSignalExecution();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  root: TFloriaFTMLItem;
  btnW, countW: TFtWidget;
const
  SRC =
    'Rectangle {' + LineEnding +
    '  id: counterRoot;' + LineEnding +
    '  property int count: 0;' + LineEnding +
    '  Button {' + LineEnding +
    '    id: incBtn;' + LineEnding +
    '    text: "Add";' + LineEnding +
    '    onClicked: {' + LineEnding +
    '      counterRoot.count = counterRoot.count + 1;' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '  Label {' + LineEnding +
    '    id: countLbl;' + LineEnding +
    '    text: "Count: " + counterRoot.count;' + LineEnding +
    '  }' + LineEnding +
    '}';
begin
  win := TFtWindow.Create(400, 300, 'Test Win');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 400, 300);
    root := host.LoadString(SRC);
    AssertNotNull('Loaded root', root);

    btnW := host.FindWidget('incBtn');
    countW := host.FindWidget('countLbl');
    AssertNotNull('btn found', btnW);
    AssertNotNull('countLbl found', countW);
    AssertEquals('Initial count text', 'Count: 0', TFtLabel(countW).Text);

    // Simulate clicking button through FTML emit signal
    host.EmitItemSignal(host.FindItem('incBtn'), 'clicked');
    AssertEquals('Count text after 1st click', 'Count: 1', TFtLabel(countW).Text);
    AssertEquals('Property value', 1.0, root.GetPropertyAsNumber('count'), 0.001);

    host.EmitItemSignal(host.FindItem('incBtn'), 'clicked');
    AssertEquals('Count text after 2nd click', 'Count: 2', TFtLabel(countW).Text);
    AssertEquals('Property value', 2.0, root.GetPropertyAsNumber('count'), 0.001);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLHostFunctionInterop();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  val: TFloriaJSValue;
begin
  win := TFtWindow.Create(400, 300, 'Test Win');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 400, 300);
    host.RegisterFunction('addNumbers', @HostNativeAdd);
    val := host.Evaluate('addNumbers(17, 25);');
    AssertTrue('Result is number', val.IsNumber());
    AssertEquals('17 + 25 = 42', 42.0, val.NumVal, 0.001);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLWindowLifecycle();
var
  ftmlWin: TFtFTMLWindow;
  root: TFloriaFTMLItem;
  bgW: TFtWidget;
begin
  ftmlWin := TFtFTMLWindow.Create(600, 400, 'Declarative FTML Window');
  try
    root := ftmlWin.LoadString('Rectangle { id: bgView; width: parent.width; height: parent.height; }');
    AssertNotNull('Root loaded into window', root);
    bgW := ftmlWin.FindWidget('bgView');
    AssertNotNull('Found bgView widget in window', bgW);

    // Test resize delegation
    ftmlWin.SetBounds(0, 0, 800, 500);
    AssertEquals('Host width updated', 800, ftmlWin.Host.Width);
    AssertEquals('Host height updated', 500, ftmlWin.Host.Height);
  finally
    ftmlWin := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLAnchorsAndGeometry();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  root: TFloriaFTMLItem;
  headerW, bodyW: TFtWidget;
const
  SRC =
    'Rectangle {' + LineEnding +
    '  id: rootCard;' + LineEnding +
    '  width: 600; height: 400;' + LineEnding +
    '  Rectangle {' + LineEnding +
    '    id: header;' + LineEnding +
    '    anchors.top: parent.top;' + LineEnding +
    '    anchors.left: parent.left;' + LineEnding +
    '    anchors.right: parent.right;' + LineEnding +
    '    anchors.margins: 20;' + LineEnding +
    '    height: 80;' + LineEnding +
    '  }' + LineEnding +
    '  Rectangle {' + LineEnding +
    '    id: body;' + LineEnding +
    '    anchors.top: header.bottom;' + LineEnding +
    '    anchors.left: parent.left;' + LineEnding +
    '    anchors.right: parent.right;' + LineEnding +
    '    anchors.bottom: parent.bottom;' + LineEnding +
    '    anchors.margins: 20;' + LineEnding +
    '    anchors.topMargin: 10;' + LineEnding +
    '  }' + LineEnding +
    '}';
begin
  win := TFtWindow.Create(600, 400, 'Test Anchors');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 600, 400);
    root := host.LoadString(SRC);
    AssertNotNull('Loaded root', root);

    headerW := host.FindWidget('header');
    AssertNotNull('Header widget found', headerW);
    // Header bounds: x = 20, y = 20, width = 600 - 20 - 20 = 560, height = 80
    AssertEquals('Header X', 20, headerW.X);
    AssertEquals('Header Y', 20, headerW.Y);
    AssertEquals('Header Width', 560, headerW.Width);
    AssertEquals('Header Height', 80, headerW.Height);

    bodyW := host.FindWidget('body');
    AssertNotNull('Body widget found', bodyW);
    // Body bounds: x = 20, y = 20 + 80 + 10 = 110, width = 560, height = 400 - 20 - 110 = 270
    AssertEquals('Body X', 20, bodyW.X);
    AssertEquals('Body Y', 110, bodyW.Y);
    AssertEquals('Body Width', 560, bodyW.Width);
    AssertEquals('Body Height', 270, bodyW.Height);

    // Test resize reflow
    host.SetBounds(0, 0, 800, 500);
    root.Width := 800;
    root.Height := 500;
    host.SyncProperties();

    AssertEquals('Header Width after resize', 760, headerW.Width);
    AssertEquals('Body Width after resize', 760, bodyW.Width);
    AssertEquals('Body Height after resize', 370, bodyW.Height);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLFlexBoxAndGridContainers();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  root: TFloriaFTMLItem;
  flexW, gridW, btn1W, cellW: TFtWidget;
const
  SRC =
    'Rectangle {' + LineEnding +
    '  id: container;' + LineEnding +
    '  width: 500; height: 500;' + LineEnding +
    '  FlexBox {' + LineEnding +
    '    id: myFlex;' + LineEnding +
    '    direction: "row";' + LineEnding +
    '    wrap: "wrap";' + LineEnding +
    '    justifyContent: "space-between";' + LineEnding +
    '    gap: 12;' + LineEnding +
    '    Button {' + LineEnding +
    '      id: flexBtn1;' + LineEnding +
    '      text: "F1";' + LineEnding +
    '      flexGrow: 2.0;' + LineEnding +
    '      alignSelf: "center";' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '  Grid {' + LineEnding +
    '    id: myGrid;' + LineEnding +
    '    columns: 3; rows: 2;' + LineEnding +
    '    columnGap: 8; rowGap: 16;' + LineEnding +
    '    Rectangle {' + LineEnding +
    '      id: gridCell1;' + LineEnding +
    '      gridColumn: 1; gridRow: 0; colSpan: 2;' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '}';
begin
  win := TFtWindow.Create(500, 500, 'Test Layouts');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 500, 500);
    root := host.LoadString(SRC);
    AssertNotNull('Loaded root', root);

    flexW := host.FindWidget('myFlex');
    AssertNotNull('FlexBox found', flexW);
    AssertTrue('flexW is TFtFlexBox', flexW is TFtFlexBox);
    AssertTrue('Direction is ftfdRow', TFtFlexBox(flexW).Direction = ftfdRow);
    AssertTrue('Wrap is ftfwWrap', TFtFlexBox(flexW).Wrap = ftfwWrap);
    AssertTrue('JustifyContent is ftjcSpaceBetween', TFtFlexBox(flexW).JustifyContent = ftjcSpaceBetween);
    AssertEquals('Gap is 12', 12.0, TFtFlexBox(flexW).Gap, 0.001);

    btn1W := host.FindWidget('flexBtn1');
    AssertNotNull('flexBtn1 found', btn1W);
    AssertEquals('Button flexGrow', 2.0, btn1W.FlexGrow, 0.001);
    AssertTrue('Button alignSelf', btn1W.AlignSelf = ftasCenter);

    gridW := host.FindWidget('myGrid');
    AssertNotNull('Grid found', gridW);
    AssertTrue('gridW is TFtGrid', gridW is TFtGrid);
    AssertEquals('Grid columns', 3, TFtGrid(gridW).ColumnCount);
    AssertEquals('Grid rows', 2, TFtGrid(gridW).RowCount);

    cellW := host.FindWidget('gridCell1');
    AssertNotNull('gridCell1 found', cellW);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLContainerAndPanel();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  root: TFloriaFTMLItem;
  contW, panW, rectW: TFtWidget;
const
  SRC =
    'Container {' + LineEnding +
    '  id: rootContainer;' + LineEnding +
    '  width: 500; height: 400;' + LineEnding +
    '  Container {' + LineEnding +
    '    id: childBox;' + LineEnding +
    '    width: 200; height: 100;' + LineEnding +
    '  }' + LineEnding +
    '  Panel {' + LineEnding +
    '    id: childPanel;' + LineEnding +
    '    width: 200; height: 100;' + LineEnding +
    '    cornerRadius: 8;' + LineEnding +
    '  }' + LineEnding +
    '  Rectangle {' + LineEnding +
    '    id: childRect;' + LineEnding +
    '    width: 100; height: 50;' + LineEnding +
    '  }' + LineEnding +
    '}';
begin
  win := TFtWindow.Create(500, 400, 'Test Container Panel');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 500, 400);
    // Root container must be transparent (DrawFrame = False)
    AssertFalse('Host DrawFrame is False', host.DrawFrame);

    root := host.LoadString(SRC);
    AssertNotNull('Root item parsed', root);
    AssertEquals('Root item type', 'Container', root.TypeName);

    // Child Container: transparent (DrawFrame = False)
    contW := host.FindWidget('childBox');
    AssertNotNull('childBox widget found', contW);
    AssertTrue('childBox is TFtContainer', contW is TFtContainer);
    AssertFalse('childBox is not TFtPanel', contW is TFtPanel);
    AssertFalse('childBox DrawFrame is False', TFtContainer(contW).DrawFrame);

    // Child Panel: styled (DrawFrame = True, is TFtPanel)
    panW := host.FindWidget('childPanel');
    AssertNotNull('childPanel widget found', panW);
    AssertTrue('childPanel is TFtPanel', panW is TFtPanel);
    AssertTrue('childPanel DrawFrame is True', TFtPanel(panW).DrawFrame);
    AssertEquals('childPanel radius is 8.0', 8.0, TFtPanel(panW).CornerRadius, 0.001);

    // Child Rectangle: flat shape (DrawFrame = False)
    rectW := host.FindWidget('childRect');
    AssertNotNull('childRect widget found', rectW);
    AssertTrue('childRect is TFtContainer', rectW is TFtContainer);
    AssertFalse('childRect is not TFtPanel', rectW is TFtPanel);
    AssertFalse('childRect DrawFrame is False', TFtContainer(rectW).DrawFrame);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLReadComponentRes();
const
  RES_MARKUP =
    'Container {' + LineEnding +
    '  id: testResRoot;' + LineEnding +
    '  width: 450; height: 350;' + LineEnding +
    '  Button {' + LineEnding +
    '    id: testResBtn;' + LineEnding +
    '    text: "Resource Button";' + LineEnding +
    '  }' + LineEnding +
    '}';
var
  src, markup: string;
  readOk: Boolean;
  form: TFtFTMLForm;
  btn: TFtWidget;
begin
  // Non-existent design returns false
  readOk := ReadComponentRes('TNonExistentDesign', src);
  AssertFalse('Non-existent design returns False', readOk);

  // Register in-memory FTML resource
  markup := RES_MARKUP;
  RegisterFTMLResource('TTestFormRes', 'test_form.ftml', PChar(markup), Length(markup));

  // ReadComponentRes loads raw string
  readOk := ReadComponentRes('TTestFormRes', src);
  AssertTrue('ReadComponentRes loads registered design', readOk);
  AssertEquals('Loaded string matches markup', RES_MARKUP, src);

  // TFtFTMLForm creates window and resolves via ReadComponentRes
  form := TFtFTMLForm.Create(450, 350, 'Resource Bound Form', 'TTestFormRes');
  try
    AssertEquals('Form design name', 'TTestFormRes', form.DesignName);
    AssertNotNull('Form root item exists', form.RootItem);
    btn := form.FindWidget('testResBtn');
    AssertNotNull('Widget from resource found', btn);
    AssertTrue('Widget is TFtButton', btn is TFtButton);
    AssertEquals('Button text matches', 'Resource Button', TFtButton(btn).Text);

    // Explicit ReadComponentRes call on form instance
    AssertTrue('Explicit ReadComponentRes call succeeds', form.LoadComponentRes('TTestFormRes'));
  finally
    form := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLDeclarativeVisibility();
const
  MARKUP =
    'Container {' + LineEnding +
    '  id: rootBox;' + LineEnding +
    '  width: 400; height: 300;' + LineEnding +
    '  Button {' + LineEnding +
    '    id: visBtn;' + LineEnding +
    '    text: "Visible Button";' + LineEnding +
    '    visible: true;' + LineEnding +
    '  }' + LineEnding +
    '  Panel {' + LineEnding +
    '    id: hiddenPanel;' + LineEnding +
    '    visible: false;' + LineEnding +
    '    height: 50;' + LineEnding +
    '    Button {' + LineEnding +
    '      id: childBtn;' + LineEnding +
    '      text: "Child in Hidden";' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '}';
var
  win: TFtFTMLWindow;
  btn, pan, cbtn: TFtWidget;
begin
  win := TFtFTMLWindow.Create(400, 300, 'VisTest');
  try
    win.LoadString(MARKUP);
    btn := win.FindWidget('visBtn');
    pan := win.FindWidget('hiddenPanel');
    cbtn := win.FindWidget('childBtn');
    AssertNotNull('visBtn should exist', btn);
    AssertNotNull('hiddenPanel should exist', pan);
    AssertNotNull('childBtn should exist', cbtn);

    AssertTrue('visBtn is visible', btn.Visible);
    AssertFalse('hiddenPanel is not visible', pan.Visible);
    AssertFalse('hiddenPanel is not showing', pan.Showing);
    AssertFalse('childBtn is not showing because parent panel is hidden', cbtn.Showing);

    // Dynamic visibility change
    pan.Visible := True;
    AssertTrue('hiddenPanel is visible after pan.Visible := True', pan.Visible);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLNotebookProperties();
var
  win: TFtWindow;
  host: TFtFTMLHost;
  nbW: TFtWidget;
  nb: TFtNotebook;
const
  SRC =
    'Notebook {' + LineEnding +
    '  id: myNotebook;' + LineEnding +
    '  width: 500; height: 300;' + LineEnding +
    '  maxTabWidth: 160;' + LineEnding +
    '  minTabWidth: 80;' + LineEnding +
    '  tabHeight: 36;' + LineEnding +
    '  TabPage { id: tab1; title: "First Tab"; }' + LineEnding +
    '  TabPage { id: tab2; title: "Second Tab With Long Title"; }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtWindow.Create(500, 400, 'Test Notebook FTML');
  try
    host := TFtFTMLHost.Create(win, 0, 0, 500, 400);
    AssertNotNull('LoadString should succeed', host.LoadString(SRC));
    nbW := host.FindWidget('myNotebook');
    AssertNotNull('Notebook widget resolved', nbW);
    AssertTrue('Widget is TFtNotebook', nbW is TFtNotebook);
    nb := TFtNotebook(nbW);
    AssertEquals('MaxTabWidth parsed from FTML', 160.0, nb.MaxTabWidth, 0.0);
    AssertEquals('MinTabWidth parsed from FTML', 80.0, nb.MinTabWidth, 0.0);
    AssertEquals('TabHeight parsed from FTML', 36.0, nb.TabHeight, 0.0);
    AssertEquals('PageCount is 2', 2, nb.PageCount);
  finally
    win := nil;
  end;
end;

type
  TTestECAWindow = class(TFtFTMLWindow)
  public
    procedure TriggerControlsInset(const AInset: TFtWindowControlsInset);
  end;

procedure TTestECAWindow.TriggerControlsInset(const AInset: TFtWindowControlsInset);
begin
  DoControlsInsetChanged(AInset);
end;

procedure TFTMLIntegrationTest.TestFTMLExtendedClientAreaDeclarative();
var
  win: TTestECAWindow;
  w: TFtWidget;
const
  SRC =
    'Window {' + LineEnding +
    '  id: mainWindow;' + LineEnding +
    '  title: "Declarative ECA Browser";' + LineEnding +
    '  extendedClientArea: true;' + LineEnding +
    '  Rectangle {' + LineEnding +
    '    id: headerBar;' + LineEnding +
    '    x: mainWindow.controlsInsetLeft;' + LineEnding +
    '    y: 0; width: 400; height: 34;' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TTestECAWindow.Create(600, 400, 'Original Title');
  try
    AssertFalse('Default ECA is false', win.ExtendedClientArea);
    AssertNotNull('FTML root item should load', win.LoadString(SRC));
    AssertTrue('Window ECA must be activated by FTML declaration', win.ExtendedClientArea);
    AssertEquals('Window title must be updated from FTML declaration', 'Declarative ECA Browser', win.Title);

    // Simulate inset update from window manager
    win.TriggerControlsInset(FtControlsInset(85, 0, 34, 0));
    AssertEquals('WindowControlsInset.Left should be 85', 85, win.WindowControlsInset.Left);
    AssertEquals('WindowControlsInset.Top should be 34', 34, win.WindowControlsInset.Top);

    // Verify reactive property update on root item
    AssertEquals('FTML rootItem.controlsInsetLeft should reactively be 85', 85.0, win.RootItem.GetPropertyAsNumber('controlsInsetLeft', 0.0), 0.001);
    w := win.FindWidget('headerBar');
    AssertNotNull('headerBar widget should exist', w);
    AssertEquals('Header bar X should update reactively from controlsInsetLeft', 85, w.X);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLUrlEntryDeclarative();
var
  win: TFtFTMLWindow;
  w: TFtWidget;
  urlEntry: TFtUrlBar;
const
  SRC =
    'Window {' + LineEnding +
    '  id: mainWindow;' + LineEnding +
    '  property string currentUrl: "https://floria.dev/overview";' + LineEnding +
    '  property int secState: 0;' + LineEnding +
    '  UrlBar {' + LineEnding +
    '    id: omniBox;' + LineEnding +
    '    width: 500; height: 36;' + LineEnding +
    '    url: mainWindow.currentUrl;' + LineEnding +
    '    cornerRadius: 18;' + LineEnding +
    '    showSecurityChip: true;' + LineEnding +
    '    showBookmarkButton: true;' + LineEnding +
    '    securityState: mainWindow.secState;' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(600, 400, 'UrlEntry Test');
  try
    AssertNotNull('FTML root item should load', win.LoadString(SRC));
    w := win.FindWidget('omniBox');
    AssertNotNull('omniBox widget should exist', w);
    AssertTrue('omniBox must be an instance of TFtUrlBar', w is TFtUrlBar);

    urlEntry := TFtUrlBar(w);
    AssertEquals('Initial URL must match FTML binding', 'https://floria.dev/overview', urlEntry.Url);
    AssertEquals('CornerRadius must be 18.0', 18.0, urlEntry.CornerRadius, 0.001);
    AssertTrue('ShowSecurityChip must be true', urlEntry.ShowSecurityChip);
    AssertTrue('ShowBookmarkButton must be true', urlEntry.ShowBookmarkButton);
    AssertEquals('SecurityState must be ftussSecure (0)', Int32(ftussSecure), Int32(urlEntry.SecurityState));

    // Reactive update from JavaScript / FTML property
    win.Evaluate('mainWindow.currentUrl = "https://floria.dev/updated-url";');
    win.Evaluate('mainWindow.secState = 1;');
    win.SyncProperties();

    AssertEquals('Reactive URL must update in TFtUrlBar', 'https://floria.dev/updated-url', urlEntry.Url);
    AssertEquals('Reactive SecurityState must update to ftussInsecure (1)', Int32(ftussInsecure), Int32(urlEntry.SecurityState));
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLRemainingWidgetsDeclarative();
var
  win: TFtFTMLWindow;
  cbW, pbW, wbW, scW, ruW, fbW, fgW, tvW, tbW, pmW, ueW, segW: TFtWidget;
  cb: TFtComboBox;
  seg: TFtSegmentedControl;
  pb: TFtPathBar;
  wb: TFtWindowButton;
  sc: TFtScrubber;
  ru: TFtRuler;
  fb: TFtFloatingBar;
  fg: TFtFormGrid;
  tv: TFtTreeView;
  tb: TFtTable;
  pm: TFtContextMenu;
const
  SRC =
    'Window {' + LineEnding +
    '  id: mainWindow;' + LineEnding +
    '  property int comboIdx: 1;' + LineEnding +
    '  property string currentPath: "/home/user/documents";' + LineEnding +
    '  property double scrubVal: 42.5;' + LineEnding +
    '  property int selectedTableRow: 0;' + LineEnding +
    '' + LineEnding +
    '  ComboBox {' + LineEnding +
    '    id: myCombo;' + LineEnding +
    '    width: 180; height: 32;' + LineEnding +
    '    placeholder: "Select item...";' + LineEnding +
    '    selectedIndex: mainWindow.comboIdx;' + LineEnding +
    '    Item { text: "Alpha"; }' + LineEnding +
    '    Item { text: "Beta"; }' + LineEnding +
    '    Item { text: "Gamma"; }' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  SegmentedControl {' + LineEnding +
    '    id: mySegCtrl;' + LineEnding +
    '    items: "100%, 125%, 150%, 175%, 200%";' + LineEnding +
    '    selectedIndex: 2;' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  PathBar {' + LineEnding +
    '    id: myPathBar;' + LineEnding +
    '    width: 320; height: 32;' + LineEnding +
    '    path: mainWindow.currentPath;' + LineEnding +
    '    mode: "breadcrumbs";' + LineEnding +
    '    rootDisplayName: "Home";' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  WindowButton {' + LineEnding +
    '    id: myWinBtn;' + LineEnding +
    '    kind: "close";' + LineEnding +
    '    buttonStyle: "squircle";' + LineEnding +
    '    glyphArm: 7.0;' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  Scrubber {' + LineEnding +
    '    id: myScrubber;' + LineEnding +
    '    label: "Zoom:";' + LineEnding +
    '    min: 10.0; max: 200.0; step: 0.5; decimals: 1;' + LineEnding +
    '    value: mainWindow.scrubVal;' + LineEnding +
    '    suffix: "%";' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  Ruler {' + LineEnding +
    '    id: myRuler;' + LineEnding +
    '    orientation: "horizontal";' + LineEnding +
    '    unit: "pixels";' + LineEnding +
    '    thickness: 24;' + LineEnding +
    '    showPointer: true;' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  FloatingBar {' + LineEnding +
    '    id: myFloatingBar;' + LineEnding +
    '    width: 250; height: 40;' + LineEnding +
    '    anchor: "bottomCenter";' + LineEnding +
    '    marginX: 12; marginY: 16;' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  FormGrid {' + LineEnding +
    '    id: myFormGrid;' + LineEnding +
    '    width: 350; height: 200;' + LineEnding +
    '    FormRow {' + LineEnding +
    '      label: "Username";' + LineEnding +
    '      TextInput { id: userEntry; text: "admin"; }' + LineEnding +
    '    }' + LineEnding +
    '    FormSection {' + LineEnding +
    '      title: "Settings";' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  TreeView {' + LineEnding +
    '    id: myTree;' + LineEnding +
    '    width: 200; height: 200;' + LineEnding +
    '    TreeNode {' + LineEnding +
    '      text: "RootNode";' + LineEnding +
    '      TreeNode { text: "Child1"; }' + LineEnding +
    '      TreeNode { text: "Child2"; }' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  Table {' + LineEnding +
    '    id: myTable;' + LineEnding +
    '    width: 350; height: 180;' + LineEnding +
    '    selectedRow: mainWindow.selectedTableRow;' + LineEnding +
    '    TableColumn { title: "ID"; width: 60; }' + LineEnding +
    '    TableColumn { title: "Name"; width: 140; }' + LineEnding +
    '    TableRow {' + LineEnding +
    '      Item { text: "1"; }' + LineEnding +
    '      Item { text: "First Item"; }' + LineEnding +
    '    }' + LineEnding +
    '    TableRow {' + LineEnding +
    '      Item { text: "2"; }' + LineEnding +
    '      Item { text: "Second Item"; }' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '' + LineEnding +
    '  ContextMenu {' + LineEnding +
    '    id: myPopup;' + LineEnding +
    '    MenuItem { id: menuCopy; text: "Copy"; shortcut: "Ctrl+C"; }' + LineEnding +
    '    Separator {}' + LineEnding +
    '    MenuItem { id: menuCheck; text: "Toggle"; checkable: true; checked: true; }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(800, 600, 'Remaining Widgets Test');
  try
    AssertNotNull('FTML root item should load', win.LoadString(SRC));

    // 1. ComboBox
    cbW := win.FindWidget('myCombo');
    AssertNotNull('ComboBox found', cbW);
    AssertTrue('is TFtComboBox', cbW is TFtComboBox);
    cb := TFtComboBox(cbW);
    AssertEquals('ItemCount is 3', 3, cb.GetItemCount());
    AssertEquals('SelectedIndex is 1', 1, cb.SelectedIndex);
    AssertEquals('Item 0 is Alpha', 'Alpha', cb.Items[0]);
    AssertEquals('Item 1 is Beta', 'Beta', cb.Items[1]);

    // SegmentedControl
    segW := win.FindWidget('mySegCtrl');
    AssertNotNull('SegmentedControl found', segW);
    AssertTrue('is TFtSegmentedControl', segW is TFtSegmentedControl);
    seg := TFtSegmentedControl(segW);
    AssertEquals('SegmentCount is 5', 5, seg.SegmentCount);
    AssertEquals('SelectedIndex is 2', 2, seg.SelectedIndex);
    AssertEquals('SelectedText is 150%', '150%', seg.SelectedText);

    // 2. PathBar
    pbW := win.FindWidget('myPathBar');
    AssertNotNull('PathBar found', pbW);
    AssertTrue('is TFtPathBar', pbW is TFtPathBar);
    pb := TFtPathBar(pbW);
    AssertEquals('Path matches', '/home/user/documents', pb.Path);
    AssertEquals('Mode is Breadcrumbs', Int32(ftpbmBreadcrumbs), Int32(pb.Mode));
    AssertEquals('RootDisplayName', 'Home', pb.RootDisplayName);

    // 3. WindowButton
    wbW := win.FindWidget('myWinBtn');
    AssertNotNull('WindowButton found', wbW);
    AssertTrue('is TFtWindowButton', wbW is TFtWindowButton);
    wb := TFtWindowButton(wbW);
    AssertEquals('Kind is Close', Int32(ftwbClose), Int32(wb.Kind));
    AssertEquals('Style is Squircle', Int32(ftwsSquircle), Int32(wb.Style));
    AssertEquals('GlyphArm is 7.0', 7.0, wb.GlyphArm, 0.001);

    // 4. NumberScrubber
    scW := win.FindWidget('myScrubber');
    AssertNotNull('Scrubber found', scW);
    AssertTrue('is TFtScrubber', scW is TFtScrubber);
    sc := TFtScrubber(scW);
    AssertEquals('Value is 42.5', 42.5, sc.Value, 0.001);

    // 5. Ruler
    ruW := win.FindWidget('myRuler');
    AssertNotNull('Ruler found', ruW);
    AssertTrue('is TFtRuler', ruW is TFtRuler);
    ru := TFtRuler(ruW);
    AssertEquals('UnitKind is Pixels', Int32(ftruPixels), Int32(ru.UnitKind));

    // 6. FloatingBar
    fbW := win.FindWidget('myFloatingBar');
    AssertNotNull('FloatingBar found', fbW);
    AssertTrue('is TFtFloatingBar', fbW is TFtFloatingBar);
    fb := TFtFloatingBar(fbW);
    AssertEquals('Anchor is BottomCenter', Int32(ftamBottomCenter), Int32(fb.Anchor));

    // 7. FormGrid
    fgW := win.FindWidget('myFormGrid');
    AssertNotNull('FormGrid found', fgW);
    AssertTrue('is TFtFormGrid', fgW is TFtFormGrid);
    ueW := win.FindWidget('userEntry');
    AssertNotNull('userEntry inside FormRow found', ueW);
    AssertTrue('userEntry is TFtTextInput', ueW is TFtTextInput);
    AssertEquals('userEntry text is admin', 'admin', TFtTextInput(ueW).Text);

    // 8. TreeView
    tvW := win.FindWidget('myTree');
    AssertNotNull('TreeView found', tvW);
    AssertTrue('is TFtTreeView', tvW is TFtTreeView);
    tv := TFtTreeView(tvW);
    AssertNotNull('tv.Root should not be nil', tv.Root);

    // 9. Table
    tbW := win.FindWidget('myTable');
    AssertNotNull('Table found', tbW);
    AssertTrue('is TFtTable', tbW is TFtTable);
    tb := TFtTable(tbW);
    AssertEquals('ColumnCount is 2', 2, tb.ColumnCount);
    AssertEquals('RowCount is 2', 2, tb.RowCount);
    AssertEquals('Cell 0,0 is 1', '1', tb.GetCell(0, 0));
    AssertEquals('Cell 0,1 is First Item', 'First Item', tb.GetCell(0, 1));
    AssertEquals('SelectedRow is 0', 0, tb.SelectedRow);

    // 10. PopupMenu
    pmW := win.FindWidget('myPopup');
    AssertNotNull('ContextMenu found', pmW);
    AssertTrue('is TFtContextMenu', pmW is TFtContextMenu);
    pm := TFtContextMenu(pmW);
    AssertEquals('ItemCount is 3', 3, pm.ItemCount());
    AssertEquals('Item 0 caption is Copy', 'Copy', pm.GetItem(0).Text);
    AssertEquals('Item 0 shortcut is Ctrl+C', 'Ctrl+C', pm.GetItem(0).Shortcut);
    AssertTrue('Item 2 is checked', pm.GetItem(2).Checked);

    // Reactive Updates via JavaScript
    win.Evaluate('mainWindow.comboIdx = 2;');
    win.Evaluate('mainWindow.currentPath = "/var/log";');
    win.Evaluate('mainWindow.scrubVal = 85.0;');
    win.Evaluate('mainWindow.selectedTableRow = 1;');
    win.SyncProperties();

    AssertEquals('Reactive ComboBox SelectedIndex', 2, cb.SelectedIndex);
    AssertEquals('Reactive PathBar Path', '/var/log', pb.Path);
    AssertEquals('Reactive Scrubber Value', 85.0, sc.Value, 0.001);
    AssertEquals('Reactive Table SelectedRow', 1, tb.SelectedRow);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLEntryCursorPositionPreservedOnEdit();
var
  win: TFtFTMLWindow;
  w: TFtWidget;
  entry: TFtTextInput;
const
  SRC =
    'Window {' + LineEnding +
    '  id: mainWindow;' + LineEnding +
    '  TextInput {' + LineEnding +
    '    id: testInput;' + LineEnding +
    '    width: 250; height: 32;' + LineEnding +
    '    text: "abcdefgh";' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(400, 300, 'Entry Cursor Test');
  try
    AssertNotNull('FTML root item should load', win.LoadString(SRC));
    w := win.FindWidget('testInput');
    AssertNotNull('testInput widget should exist', w);
    AssertTrue('testInput must be TFtTextInput', w is TFtTextInput);

    entry := TFtTextInput(w);
    AssertEquals('Initial entry text matches FTML', 'abcdefgh', entry.Text);

    // Set cursor to position 3 (between 'c' and 'd')
    entry.CursorPos := 3;
    AssertEquals('Cursor positioned at 3', 3, entry.CursorPos);

    // SyncProperties must not reset cursor position on entry
    win.SyncProperties();
    AssertEquals('Cursor position must be preserved at 3 after sync pass', 3, entry.CursorPos);

    // Setting identical text on widget must not reset cursor position
    entry.Text := 'abcdefgh';
    AssertEquals('Cursor position must be preserved at 3 after identical text assignment', 3, entry.CursorPos);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLStrictCanonicalAndNewWidgets();
var
  win: TFtFTMLWindow;
  w: TFtWidget;
const
  SRC =
    'Window {' + LineEnding +
    '  id: canonWin;' + LineEnding +
    '  width: 600; height: 420;' + LineEnding +
    '  MainMenu {' + LineEnding +
    '    id: canonMenu;' + LineEnding +
    '    Menu { title: "File"; MenuItem { text: "Quit"; } }' + LineEnding +
    '  }' + LineEnding +
    '  Row {' + LineEnding +
    '    id: canonRow;' + LineEnding +
    '    gap: 14;' + LineEnding +
    '    Label { id: canonLabel; text: "Canonical"; alignment: "center"; }' + LineEnding +
    '    ToggleButton { id: canonToggle; text: "Pin"; toggled: true; hint: "Pin window"; }' + LineEnding +
    '    ProgressBar { id: canonProg; value: 0.45; }' + LineEnding +
    '    Image { id: canonImg; autoPlay: false; }' + LineEnding +
    '  }' + LineEnding +
    '  Table {' + LineEnding +
    '    id: canonTable;' + LineEnding +
    '    allowColumnResize: true;' + LineEnding +
    '    TableColumn { title: "Col"; width: 100; alignment: "right"; }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(600, 420, 'Canonical FTML');
  try
    AssertNotNull('Canonical FTML loads', win.LoadString(SRC));
    w := win.FindWidget('canonMenu');
    AssertTrue('MainMenu is TFtMainMenu', w is TFtMainMenu);
    w := win.FindWidget('canonRow');
    AssertEquals('Row gap is 14', 14.0, TFtHBox(w).Gap, 0.001);
    w := win.FindWidget('canonLabel');
    AssertTrue('Label is TFtLabel', w is TFtLabel);
    AssertEquals('Label alignment is center', Ord(fttaCenter), Ord(TFtLabel(w).Alignment));
    w := win.FindWidget('canonToggle');
    AssertTrue('ToggleButton is TFtToggleButton', w is TFtToggleButton);
    AssertTrue('ToggleButton is toggled', TFtToggleButton(w).Toggled);
    AssertEquals('Hint matches', 'Pin window', w.Hint);
    w := win.FindWidget('canonProg');
    AssertEquals('ProgressBar value is 0.45', 0.45, TFtProgressBar(w).Value, 0.001);
    w := win.FindWidget('canonImg');
    AssertFalse('Image autoPlay is false', TFtImage(w).AutoPlay);
    w := win.FindWidget('canonTable');
    AssertTrue('Table allowColumnResize is true', TFtTable(w).AllowColumnResize);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLMenuItemDisabledAndReactiveSync();
var
  win: TFtFTMLWindow;
  miDis, miSubDis, miToggle: TFtMenuItem;
const
  SRC =
    'Window {' + LineEnding +
    '  MainMenu {' + LineEnding +
    '    Menu {' + LineEnding +
    '      title: "Edit";' + LineEnding +
    '      MenuItem { id: miCut; text: "Cut"; shortcut: "Ctrl+X"; enabled: false; }' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '  ContextMenu {' + LineEnding +
    '    id: ctx;' + LineEnding +
    '    MenuItem { id: miOpen; text: "Open"; enabled: true; }' + LineEnding +
    '    MenuItem { id: miCheck; text: "Lock"; checkable: true; checked: true; enabled: false; }' + LineEnding +
    '    SubMenu {' + LineEnding +
    '      title: "More";' + LineEnding +
    '      MenuItem { id: miSubDis; text: "Restore"; enabled: false; }' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(400, 300, 'Menu Enabled FTML');
  try
    AssertNotNull('Menu FTML loads', win.LoadString(SRC));
    miDis := win.Host.FindMenuItem('miCut');
    AssertNotNull('miCut found', miDis);
    AssertFalse('miCut initialized disabled', miDis.Enabled);

    miToggle := win.Host.FindMenuItem('miCheck');
    AssertNotNull('miCheck found', miToggle);
    AssertTrue('miCheck checked', miToggle.Checked);
    AssertFalse('miCheck initialized disabled', miToggle.Enabled);

    miSubDis := win.Host.FindMenuItem('miSubDis');
    AssertNotNull('miSubDis found', miSubDis);
    AssertFalse('miSubDis initialized disabled', miSubDis.Enabled);

    win.Host.Evaluate('miCut.enabled = true; miCut.text = "Cut Item"; miCut.shortcut = "Ctrl+K"; miOpen.enabled = false; miCheck.checked = false;');
    AssertTrue('miCut enabled after JS update', miDis.Enabled);
    AssertEquals('miCut text updated after JS update', 'Cut Item', miDis.Text);
    AssertEquals('miCut shortcut updated after JS update', 'Ctrl+K', miDis.Shortcut);
    AssertFalse('miOpen disabled after JS update', win.Host.FindMenuItem('miOpen').Enabled);
    AssertFalse('miCheck unchecked after JS update', miToggle.Checked);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLUnsizedLabelNestedAndTabGeometry();
var
  win: TFtFTMLWindow;
  wRight, wCard, wTitle, wCenter, wRightLbl, wTab, wTabLbl: TFtWidget;
const
  SRC =
    'Window {' + LineEnding +
    '  width: 800; height: 600;' + LineEnding +
    '  Container {' + LineEnding +
    '    id: sidebar;' + LineEnding +
    '    x: 0; y: 0; width: 240; height: 600;' + LineEnding +
    '  }' + LineEnding +
    '  Container {' + LineEnding +
    '    id: rightPane;' + LineEnding +
    '    anchors.left: sidebar.right; anchors.top: parent.top; anchors.right: parent.right;' + LineEnding +
    '    y: 58; height: 542;' + LineEnding +
    '    Container {' + LineEnding +
    '      id: card2;' + LineEnding +
    '      x: 36; y: 80; width: 488; height: 64;' + LineEnding +
    '      Label { id: lblTitle; x: 48; y: 12; height: 18; text: "Connected"; }' + LineEnding +
    '      Label { id: lblCentered; anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter; text: "Off"; }' + LineEnding +
    '      Label { id: lblFlushRight; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: "Status"; }' + LineEnding +
    '    }' + LineEnding +
    '    Notebook {' + LineEnding +
    '      id: nb;' + LineEnding +
    '      x: 36; y: 180; width: 488; height: 300; tabHeight: 32;' + LineEnding +
    '      TabPage {' + LineEnding +
    '        id: pgGeneral;' + LineEnding +
    '        title: "General";' + LineEnding +
    '        Label { id: lblTimeHeading; x: 10; y: 136; height: 20; text: "Timestamps"; }' + LineEnding +
    '      }' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(800, 600, 'Unsized Label Geometry');
  try
    AssertNotNull('FTML loads', win.LoadString(SRC));
    wRight := win.FindWidget('rightPane');
    wCard := win.FindWidget('card2');
    wTitle := win.FindWidget('lblTitle');
    wCenter := win.FindWidget('lblCentered');
    wRightLbl := win.FindWidget('lblFlushRight');
    wTab := win.FindWidget('pgGeneral');
    wTabLbl := win.FindWidget('lblTimeHeading');

    AssertNotNull('rightPane found', wRight);
    AssertNotNull('card2 found', wCard);
    AssertNotNull('lblTitle found', wTitle);
    AssertNotNull('lblCentered found', wCenter);
    AssertNotNull('lblFlushRight found', wRightLbl);
    AssertNotNull('pgGeneral found', wTab);
    AssertNotNull('lblTimeHeading found', wTabLbl);

    AssertEquals('card2 X is 240 + 36', 276, wCard.X);
    AssertEquals('lblTitle X translated inside card2', wCard.X + 48, wTitle.X);
    AssertEquals('lblTitle Y translated inside card2', wCard.Y + 12, wTitle.Y);

    AssertEquals('lblCentered spans card2 horizontally', wCard.X, wCenter.X);
    AssertEquals('lblCentered spans card2 width', wCard.Width, wCenter.Width);
    AssertTrue('lblCentered Y is centered inside card2',
      Abs((wCenter.Y + wCenter.Height div 2) - (wCard.Y + wCard.Height div 2)) <= 1);
    AssertEquals('lblFlushRight right edge stays inside card2', wCard.X + wCard.Width - 18, wRightLbl.X + wRightLbl.Width);

    AssertEquals('TabPage retains Notebook tabHeight offset', win.FindWidget('nb').Y + 32, wTab.Y);
    AssertEquals('lblTimeHeading X inside TabPage', wTab.X + 10, wTabLbl.X);
    AssertEquals('lblTimeHeading Y inside TabPage', wTab.Y + 136, wTabLbl.Y);
  finally
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLMainMenuResizesWithWindow();
var
  win, winMargin: TFtFTMLWindow;
  wMenu, wMenuMargin: TFtWidget;
const
  SRC_FULL =
    'Container {' + LineEnding +
    '  id: root;' + LineEnding +
    '  width: 800; height: 500;' + LineEnding +
    '  MainMenu {' + LineEnding +
    '    id: menuBar;' + LineEnding +
    '    anchors.top: parent.top;' + LineEnding +
    '    anchors.left: parent.left;' + LineEnding +
    '    anchors.right: parent.right;' + LineEnding +
    '    height: 28;' + LineEnding +
    '    Menu { title: "File"; }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
  SRC_MARGIN =
    'Container {' + LineEnding +
    '  id: root;' + LineEnding +
    '  width: 800; height: 500;' + LineEnding +
    '  MainMenu {' + LineEnding +
    '    id: menuBarMargin;' + LineEnding +
    '    anchors.top: parent.top;' + LineEnding +
    '    anchors.left: parent.left;' + LineEnding +
    '    anchors.right: parent.right;' + LineEnding +
    '    anchors.rightMargin: 40;' + LineEnding +
    '    height: 30;' + LineEnding +
    '    Menu { title: "View"; }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
begin
  win := TFtFTMLWindow.Create(800, 500, 'FTML MainMenu Resize');
  try
    AssertNotNull('FTML loads', win.LoadString(SRC_FULL));
    wMenu := win.FindWidget('menuBar');
    AssertNotNull('menuBar found', wMenu);
    AssertTrue('Window MainMenu set from FTML', win.MainMenu = wMenu);
    AssertEquals('Initial FTML MainMenu width', 800, wMenu.Width);

    win.Resize(1240, 620, False);
    AssertEquals('FTML MainMenu width expands with window', 1240, wMenu.Width);

    win.Resize(700, 500, False);
    AssertEquals('FTML MainMenu width shrinks with window', 700, wMenu.Width);
  finally
    win := nil;
  end;

  winMargin := TFtFTMLWindow.Create(800, 500, 'FTML MainMenu Anchors');
  try
    AssertNotNull('Margin FTML loads', winMargin.LoadString(SRC_MARGIN));
    wMenuMargin := winMargin.FindWidget('menuBarMargin');
    AssertNotNull('menuBarMargin found', wMenuMargin);
    AssertEquals('Initial anchored MainMenu width', 760, wMenuMargin.Width);
    winMargin.Resize(1100, 600, False);
    AssertEquals('Anchored MainMenu keeps rightMargin on resize', 1060, wMenuMargin.Width);
    AssertEquals('Anchored MainMenu preserves height', 30, wMenuMargin.Height);
  finally
    winMargin := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLEmbeddedMultiFileAndJSImports();
const
  FMT_JS: string =
    'export function titleText(name, n) { return name + " (#" + n + ")"; }';
  CARD_FTML: string =
    'import * as Fmt from "../utils/fmt.mjs";' + LineEnding +
    'Container {' + LineEnding +
    '  id: cardBox;' + LineEnding +
    '  property string cardName: "Card";' + LineEnding +
    '  property int count: 1;' + LineEnding +
    '  width: 300; height: 80;' + LineEnding +
    '  Label {' + LineEnding +
    '    id: cardTitle;' + LineEnding +
    '    text: Fmt.titleText(cardBox.cardName, cardBox.count);' + LineEnding +
    '  }' + LineEnding +
    '}';
  MAIN_FTML =
    'import "./components/SettingCard.ftml"' + LineEnding +
    'import { titleText } from "./utils/fmt.mjs"' + LineEnding +
    'VBox {' + LineEnding +
    '  id: rootBox;' + LineEnding +
    '  alignItems: "flex-start";' + LineEnding +
    '  width: 500; height: 400;' + LineEnding +
    '  SettingCard {' + LineEnding +
    '    id: netCard;' + LineEnding +
    '    cardName: "Network";' + LineEnding +
    '    count: 3;' + LineEnding +
    '  }' + LineEnding +
    '  Label {' + LineEnding +
    '    id: directLbl;' + LineEnding +
    '    text: titleText("Summary", netCard.count);' + LineEnding +
    '  }' + LineEnding +
    '}';
var
  win: TFtFTMLWindow;
  cardWidget, lblWidget, innerLbl: TFtWidget;
  netCardItem: TFloriaFTMLItem;
  idx: Int32;
begin
  ClearFTMLResources();
  RegisterFTMLResource('fmt_js', 'utils/fmt.mjs', PChar(FMT_JS), Length(FMT_JS));
  RegisterFTMLResource('SettingCard', 'components/SettingCard.ftml', PChar(CARD_FTML), Length(CARD_FTML));
  try
    win := TFtFTMLWindow.Create(500, 400, 'Embedded Imports Test');
    try
      AssertNotNull('Multi-file embedded FTML loads: ' + win.Host.LastError,
        win.LoadString(MAIN_FTML, 'main.ftml'));
      cardWidget := win.FindWidget('netCard');
      AssertNotNull('netCard widget built', cardWidget);
      AssertTrue('netCard builds underlying TFtContainer', cardWidget is TFtContainer);
      AssertEquals('netCard keeps template width', 300, cardWidget.Width);
      innerLbl := nil;
      for idx := 0 to cardWidget.Children.Count - 1 do
        if TObject(cardWidget.Children[idx]) is TFtLabel then
        begin
          innerLbl := TFtWidget(cardWidget.Children[idx]);
          Break;
        end;
      AssertNotNull('netCard child Label built', innerLbl);
      AssertEquals('netCard inner Label displays JS module text', 'Network (#3)',
        TFtLabel(innerLbl).Text);

      lblWidget := win.FindWidget('directLbl');
      AssertNotNull('directLbl found', lblWidget);
      AssertEquals('directLbl displays imported named JS export', 'Summary (#3)',
        TFtLabel(lblWidget).Text);

      netCardItem := win.FindItem('netCard');
      netCardItem.SetProperty('count', JSMakeNumber(7));
      win.SyncProperties();
      AssertEquals('Reactive update syncs imported card inner widget', 'Network (#7)',
        TFtLabel(innerLbl).Text);
      AssertEquals('Reactive update syncs caller widget', 'Summary (#7)',
        TFtLabel(lblWidget).Text);
    finally
      win := nil;
    end;
  finally
    ClearFTMLResources();
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLAliasDefaultSlotAndCustomSignal();
const
  PANEL_FTML: string =
    'Container {' + LineEnding +
    '  id: panelRoot;' + LineEnding +
    '  property alias title: titleLbl.text;' + LineEnding +
    '  default property alias content: bodyVBox.children;' + LineEnding +
    '  signal toggled(string tag);' + LineEnding +
    '  width: 340; height: 220;' + LineEnding +
    '  Label { id: titleLbl; text: "None"; }' + LineEnding +
    '  VBox { id: bodyVBox; width: 320; height: 150; }' + LineEnding +
    '  Button { id: innerBtn; text: "Emit"; onClicked: { panelRoot.toggled(panelRoot.title); } }' + LineEnding +
    '}';
  APP_FTML =
    'import "./PanelBox.ftml"' + LineEnding +
    'VBox {' + LineEnding +
    '  id: root;' + LineEnding +
    '  property string lastTag: "";' + LineEnding +
    '  PanelBox {' + LineEnding +
    '    id: netPanel;' + LineEnding +
    '    title: "Appearance";' + LineEnding +
    '    onToggled: { root.lastTag = tag; }' + LineEnding +
    '    Button { id: slotBtn; text: "Inside Default Slot"; }' + LineEnding +
    '  }' + LineEnding +
    '  Label { id: statusLbl; text: "Last:" + root.lastTag; }' + LineEnding +
    '}';
var
  win: TFtFTMLWindow;
  netW, slotW, statusW, hdrLbl, innerVBox: TFtWidget;
  idx: Int32;
  innerBtnItem: TFloriaFTMLItem;
begin
  ClearFTMLResources();
  RegisterFTMLResource('PanelBox', 'PanelBox.ftml', PChar(PANEL_FTML), Length(PANEL_FTML));
  try
    win := TFtFTMLWindow.Create(500, 400, 'Alias Slot Signal');
    try
      AssertNotNull('App FTML loads: ' + win.Host.LastError, win.LoadString(APP_FTML, 'app.ftml'));
      netW := win.FindWidget('netPanel');
      slotW := win.FindWidget('slotBtn');
      statusW := win.FindWidget('statusLbl');
      AssertNotNull('netW found', netW);
      AssertNotNull('slotW found', slotW);
      AssertNotNull('statusW found', statusW);

      hdrLbl := nil;
      innerVBox := nil;
      for idx := 0 to netW.Children.Count - 1 do
      begin
        if TObject(netW.Children[idx]) is TFtLabel then
          hdrLbl := TFtWidget(netW.Children[idx])
        else if TObject(netW.Children[idx]) is TFtVBox then
          innerVBox := TFtWidget(netW.Children[idx]);
      end;
      AssertNotNull('Inner Label found', hdrLbl);
      AssertNotNull('Inner VBox found', innerVBox);
      AssertEquals('Alias sets inner Label widget text', 'Appearance', TFtLabel(hdrLbl).Text);
      AssertTrue('Caller child widget parented inside default slot TFtVBox', slotW.Parent = innerVBox);

      innerBtnItem := win.FindItem('netPanel').FindById('innerBtn');
      AssertNotNull('innerBtn item found inside netPanel', innerBtnItem);
      win.Host.EmitItemSignal(innerBtnItem, 'clicked');
      AssertEquals('Custom signal parameter updates status Label widget', 'Last:Appearance', TFtLabel(statusW).Text);
    finally
      win := nil;
    end;
  finally
    ClearFTMLResources();
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLDynamicLoaderRepeaterAndCreateObject();
var
  win: TFtFTMLWindow;
  colW, ldrW, btnW: TFtWidget;
  colLabels: TList<Pointer>;
  i: Int32;

  procedure CollectLabels(AParent: TFtWidget; AOut: TList<Pointer>);
  var
    k: Int32;
    ch: TFtWidget;
  begin
    AOut.Clear();
    if (AParent = nil) or (AParent.Children = nil) then Exit;
    for k := 0 to AParent.Children.Count - 1 do
    begin
      ch := TFtWidget(AParent.Children[k]);
      if ch is TFtLabel then
        AOut.Add(ch);
    end;
  end;

begin
  win := TFtFTMLWindow.Create(480, 360, 'Dynamic Widgets');
  colLabels := TList<Pointer>.Create();
  try
    win.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property int clicks: 0;' + LineEnding +
      '  ListModel {' + LineEnding +
      '    id: fruits;' + LineEnding +
      '    ListElement { name: "Apple" }' + LineEnding +
      '    ListElement { name: "Banana" }' + LineEnding +
      '  }' + LineEnding +
      '  Column {' + LineEnding +
      '    id: listCol;' + LineEnding +
      '    width: 300; height: 220;' + LineEnding +
      '    Label { text: "HDR"; }' + LineEnding +
      '    Repeater {' + LineEnding +
      '      id: rep;' + LineEnding +
      '      model: fruits;' + LineEnding +
      '      Label { text: name; }' + LineEnding +
      '    }' + LineEnding +
      '    Label { text: "FTR"; }' + LineEnding +
      '  }' + LineEnding +
      '  Component {' + LineEnding +
      '    id: pageTpl;' + LineEnding +
      '    Label { text: "LoadedText"; }' + LineEnding +
      '  }' + LineEnding +
      '  Component {' + LineEnding +
      '    id: dynBtnTpl;' + LineEnding +
      '    Button {' + LineEnding +
      '      text: "DynClick";' + LineEnding +
      '      onClicked: { root.clicks = root.clicks + 1; }' + LineEnding +
      '    }' + LineEnding +
      '  }' + LineEnding +
      '  Loader {' + LineEnding +
      '    id: ldr;' + LineEnding +
      '    x: 0; y: 240; width: 200; height: 40;' + LineEnding +
      '    sourceComponent: pageTpl;' + LineEnding +
      '  }' + LineEnding +
      '}',
      'dyn.ftml');

    AssertFalse('Dynamic FTML should load cleanly: ' + win.Host.LastError, win.Host.HasErrors);
    colW := win.FindWidget('listCol');
    ldrW := win.FindWidget('ldr');
    AssertNotNull('Column widget created', colW);
    AssertNotNull('Loader container widget created', ldrW);
    AssertNull('Non-visual Repeater has no widget', win.FindWidget('rep'));
    AssertNull('Non-visual ListModel has no widget', win.FindWidget('fruits'));

    CollectLabels(colW, colLabels);
    AssertEquals('Initial VBox has 4 TFtLabel children (HDR + 2 + FTR)', 4, colLabels.Count);
    AssertEquals('HDR first', 'HDR', TFtLabel(colLabels[0]).Text);
    AssertEquals('Apple second', 'Apple', TFtLabel(colLabels[1]).Text);
    AssertEquals('Banana third', 'Banana', TFtLabel(colLabels[2]).Text);
    AssertEquals('FTR fourth', 'FTR', TFtLabel(colLabels[3]).Text);

    { Incremental append inserts widget right before FTR }
    win.Host.Evaluate('fruits.append({ name: "Cherry" });');
    CollectLabels(colW, colLabels);
    AssertEquals('VBox now has 5 TFtLabel children', 5, colLabels.Count);
    AssertEquals('Cherry inserted before FTR', 'Cherry', TFtLabel(colLabels[3]).Text);
    AssertEquals('FTR stays last', 'FTR', TFtLabel(colLabels[4]).Text);

    { Remove row 0 removes Apple TFtLabel cleanly }
    win.Host.Evaluate('fruits.remove(0);');
    CollectLabels(colW, colLabels);
    AssertEquals('VBox now has 4 TFtLabel children', 4, colLabels.Count);
    AssertEquals('Banana now index 1', 'Banana', TFtLabel(colLabels[1]).Text);
    AssertEquals('Cherry now index 2', 'Cherry', TFtLabel(colLabels[2]).Text);

    { Loader active toggle mounts/unmounts TFtLabel child widget }
    CollectLabels(ldrW, colLabels);
    AssertEquals('Loader initially mounted 1 TFtLabel', 1, colLabels.Count);
    AssertEquals('Loaded widget text matches', 'LoadedText', TFtLabel(colLabels[0]).Text);
    win.Host.Evaluate('ldr.active = false;');
    CollectLabels(ldrW, colLabels);
    AssertEquals('Inactive Loader unmounted child widget', 0, colLabels.Count);
    win.Host.Evaluate('ldr.active = true;');
    CollectLabels(ldrW, colLabels);
    AssertEquals('Reactivated Loader re-mounted child widget', 1, colLabels.Count);

    { createObject mounts live TFtButton with signal bridge and destroy unmounts it }
    win.Host.Evaluate('var b = dynBtnTpl.createObject(listCol, {});');
    btnW := nil;
    for i := 0 to colW.Children.Count - 1 do
      if TObject(colW.Children[i]) is TFtButton then
        btnW := TFtWidget(colW.Children[i]);
    AssertNotNull('Dynamically created TFtButton mounted in listCol', btnW);
    TFtButton(btnW).OnClick(btnW);
    AssertEquals('Dynamic button click signal invoked handler', 1.0, win.Host.RootItem.GetPropertyAsNumber('clicks'), 0.001);

    win.Host.Evaluate('listCol.children[listCol.children.length - 1].destroy();');
    btnW := nil;
    for i := 0 to colW.Children.Count - 1 do
      if TObject(colW.Children[i]) is TFtButton then
        btnW := TFtWidget(colW.Children[i]);
    AssertNull('Destroyed dynamic TFtButton unmounted cleanly', btnW);
  finally
    colLabels := nil;
    win := nil;
  end;
end;

procedure TFTMLIntegrationTest.TestFTMLTimersAnimationsStatesAndTwoWaySync();
var
  win: TFtFTMLWindow;
  cardW, lblW, nbW, swW: TFtWidget;
begin
  win := TFtFTMLWindow.Create(480, 360, 'Timers Animations & Two-Way');
  try
    win.LoadString(
      'Rectangle {' + LineEnding +
      '  id: root;' + LineEnding +
      '  property bool toggledFlag: false;' + LineEnding +
      '  property int tickCount: 0;' + LineEnding +
      '  property int connCount: 0;' + LineEnding +
      '  property bool ovr: false;' + LineEnding +
      '  Rectangle {' + LineEnding +
      '    id: card;' + LineEnding +
      '    x: 10; y: 10; width: 100; height: 40; color: "#000000";' + LineEnding +
      '    Behavior on width { NumberAnimation { duration: 100; easing.type: "Linear"; } }' + LineEnding +
      '    Behavior on color { ColorAnimation { duration: 100; } }' + LineEnding +
      '  }' + LineEnding +
      '  Label { id: statusLbl; x: 10; y: 60; text: "T:" + root.tickCount; }' + LineEnding +
      '  Binding { target: statusLbl; property: "text"; value: "PAUSED"; when: root.ovr; }' + LineEnding +
      '  Timer {' + LineEnding +
      '    interval: 50; repeat: true; running: true;' + LineEnding +
      '    onTriggered: { root.tickCount = root.tickCount + 1; }' + LineEnding +
      '  }' + LineEnding +
      '  Button { id: triggerBtn; x: 10; y: 90; text: "Go"; }' + LineEnding +
      '  Connections { target: triggerBtn; onClicked: { root.connCount = root.connCount + 1; } }' + LineEnding +
      '  Switch { id: sw; x: 10; y: 140; checked: root.toggledFlag; }' + LineEnding +
      '  Notebook {' + LineEnding +
      '    id: nb; x: 10; y: 180; width: 200; height: 100; activeTab: 0;' + LineEnding +
      '    TabPage { title: "One"; }' + LineEnding +
      '    TabPage { title: "Two"; }' + LineEnding +
      '  }' + LineEnding +
      '}',
      'anim.ftml');

    AssertFalse('Phase 4/5 FTML loaded cleanly: ' + win.Host.LastError, win.Host.HasErrors);
    cardW := win.FindWidget('card');
    lblW := win.FindWidget('statusLbl');
    nbW := win.FindWidget('nb');
    swW := win.FindWidget('sw');
    AssertNotNull('Card widget', cardW);
    AssertNotNull('Label widget', lblW);
    AssertNotNull('Notebook widget', nbW);
    AssertNotNull('Switch widget', swW);
    AssertEquals('Initial card width 100', 100, cardW.Width);

    { Behavior animates native TFtWidget width + ColorAnimation updates TFtContainer.Style }
    win.Host.Evaluate('card.width = 200; card.color = "#ffffff";');
    win.Host.Tick(50.0);
    AssertEquals('Midpoint animated widget width 150', 150, cardW.Width);
    AssertTrue('Midpoint ColorAnimation style #808080', Pos('#808080', cardW.Style) >= 0);
    AssertEquals('Timer triggered at 50ms', 'T:1', TFtLabel(lblW).Text);

    win.Host.Tick(50.0);
    AssertEquals('Completed animated widget width 200', 200, cardW.Width);
    AssertEquals('Timer triggered twice at 100ms', 'T:2', TFtLabel(lblW).Text);

    { Conditional Binding overrides label then restores live Timer counter }
    win.Host.Evaluate('root.ovr = true;');
    AssertEquals('Conditional Binding applied PAUSED', 'PAUSED', TFtLabel(lblW).Text);
    win.Host.Tick(50.0);
    AssertEquals('Timer still running while Label overridden', 'PAUSED', TFtLabel(lblW).Text);
    win.Host.Evaluate('root.ovr = false;');
    AssertEquals('Binding released & Label shows T:3', 'T:3', TFtLabel(lblW).Text);

    { Connections reacts to Button click }
    win.Host.EmitItemSignal(win.FindItem('triggerBtn'), 'clicked');
    AssertEquals('Connections incremented connCount', 1.0, win.RootItem.GetPropertyAsNumber('connCount'), 0.001);

    { Switch user toggle preserves outgoing checked binding }
    TFtSwitch(swW).OnChange(swW, True);
    AssertTrue('Switch checked synced back to FTML item', win.FindItem('sw').GetPropertyAsBoolean('checked'));
    win.Host.Evaluate('root.toggledFlag = true; root.toggledFlag = false;');
    AssertFalse('Outgoing checked binding still live after user toggle', TFtSwitch(swW).Checked);

    { Notebook activeTab bidirectional sync }
    TFtNotebook(nbW).ActiveIndex := 1;
    AssertEquals('Notebook user tab change synced activeTab to 1', 1.0, win.FindItem('nb').GetPropertyAsNumber('activeTab'), 0.001);
    win.Host.Evaluate('nb.activeTab = 0;');
    AssertEquals('JS activeTab=0 synced back to TFtNotebook.ActiveIndex', 0, TFtNotebook(nbW).ActiveIndex);
  finally
    win := nil;
  end;
end;

{ TTestBoundForm }

procedure TTestBoundForm.BindFTMLWidgets();
var
  w: TFtWidget;
begin
  inherited BindFTMLWidgets();
  Inc(FBindWidgetsCalls);
  w := FindWidget('btnSave');
  if w is TFtButton then BtnSave := TFtButton(w);
  w := FindWidget('chkOpt');
  if w is TFtCheckBox then ChkOpt := TFtCheckBox(w);
  w := FindWidget('segMode');
  if w is TFtSegmentedControl then SegMode := TFtSegmentedControl(w);
  w := FindWidget('txtQuery');
  if w is TFtTextInput then TxtQuery := TFtTextInput(w);
end;

procedure TTestBoundForm.btnSaveClick(Sender: TObject);
begin
  Inc(FSaveClicks);
end;

procedure TTestBoundForm.HandleSharedCheck(Sender: TObject; AChecked: Boolean);
begin
  Inc(FCheckChanges);
  FLastChecked := AChecked;
end;

procedure TTestBoundForm.segModeSelect(Sender: TObject; ASelectedIndex: Int32; const AText: string);
begin
  FSelectIndex := ASelectedIndex;
  FSelectText := AText;
end;

procedure TTestBoundForm.txtQueryChange(Sender: TObject; const AText: string);
begin
  FLastInputText := AText;
end;

procedure TTestBoundForm.txtQuerySubmit(Sender: TObject; const AText: string);
begin
  FSubmitText := AText;
end;

procedure TFTMLIntegrationTest.TestFTMLPublishedEventBindingAndFormHooks();
var
  src: string;
  frm: TTestBoundForm;
begin
  src :=
    'Window {' + LineEnding +
    '  id: root;' + LineEnding +
    '  width: 400; height: 260;' + LineEnding +
    '  Button { id: btnSave; text: "Save"; x: 10; y: 10; width: 100; height: 32; }' + LineEnding +
    '  CheckBox { id: chkOpt; text: "Option"; onChangeHandler: "HandleSharedCheck"; x: 10; y: 50; width: 120; height: 24; }' + LineEnding +
    '  SegmentedControl { id: segMode; items: ["Alpha", "Beta"]; x: 10; y: 90; width: 200; height: 32; }' + LineEnding +
    '  TextInput { id: txtQuery; text: ""; x: 10; y: 140; width: 200; height: 32; }' + LineEnding +
    '}';
  RegisterFTMLResource('TestBoundFormDesign', 'test_bound_form.ftml', @src[0], Length(src));

  frm := TTestBoundForm.Create(400, 260, 'Bound Form Test', 'TestBoundFormDesign');
  try
    AssertEquals('BindFTMLWidgets invoked once on form load', 1, frm.FBindWidgetsCalls);
    AssertNotNull('BtnSave resolved', frm.BtnSave);
    AssertNotNull('ChkOpt resolved', frm.ChkOpt);
    AssertNotNull('SegMode resolved', frm.SegMode);
    AssertNotNull('TxtQuery resolved', frm.TxtQuery);

    AssertTrue('btnSave.OnClick auto-wired', Assigned(frm.BtnSave.OnClick));
    frm.BtnSave.OnClick(frm.BtnSave);
    AssertEquals('btnSaveClick published handler ran', 1, frm.FSaveClicks);

    AssertTrue('chkOpt.OnChange auto-wired via explicit onChangeHandler', Assigned(frm.ChkOpt.OnChange));
    frm.ChkOpt.OnChange(frm.ChkOpt, True);
    AssertEquals('HandleSharedCheck called once', 1, frm.FCheckChanges);
    AssertTrue('HandleSharedCheck received True', frm.FLastChecked);

    AssertTrue('segMode.OnSelect auto-wired', Assigned(frm.SegMode.OnSelect));
    frm.SegMode.OnSelect(frm.SegMode, 1, 'Beta');
    AssertEquals('segModeSelect received index 1', 1, frm.FSelectIndex);
    AssertEquals('segModeSelect received text Beta', 'Beta', frm.FSelectText);

    AssertTrue('txtQuery.OnChange auto-wired', Assigned(frm.TxtQuery.OnChange));
    frm.TxtQuery.OnChange(frm.TxtQuery, 'hello');
    AssertEquals('txtQueryChange received hello', 'hello', frm.FLastInputText);

    AssertTrue('txtQuery.OnSubmit auto-wired', Assigned(frm.TxtQuery.OnSubmit));
    frm.TxtQuery.OnSubmit(frm.TxtQuery, 'submitted');
    AssertEquals('txtQuerySubmit received submitted', 'submitted', frm.FSubmitText);
  finally
    frm.BtnSave := nil;
    frm.ChkOpt := nil;
    frm.SegMode := nil;
    frm.TxtQuery := nil;
    frm := nil;
  end;
end;

begin
  RegisterTest(TFloriaFTMLParserTest);
  RegisterTest(TFloriaFTMLTypesTest);
  RegisterTest(TFloriaFTMLBindingTest);
  RegisterTest(TFloriaFTMLEngineTest);
  RegisterTest(TFloriaFTMLAnchorsAndLayoutsTest);
  RegisterTest(TFloriaFTMLLifecycleTest);
  RegisterTest(TFTMLIntegrationTest);
  Halt(RunAll());
end.
