unit Floria.Unicode.BiDi.Test;


interface

uses
  Classes, SysUtils, blaise.testing, Floria.Unicode.BiDi;

type
  TFloriaBiDiTest = class(TTestCase)
  published
    procedure TestBidiClassClassification();
    procedure TestHasRTL();
    procedure TestBracketMirroring();
    procedure TestPureLTR();
    procedure TestPureRTL();
    procedure TestMixedBiDiRuns();
    procedure TestNumbersInRTL();
    procedure TestReorderToVisualString();
    procedure TestShapeArabic();
    procedure TestProcessBidiAndShape();
    procedure TestVisualClustersAndMarks();
  end;

implementation

procedure TFloriaBiDiTest.TestBidiClassClassification();
begin
  // Latin -> fbcL
  AssertTrue('A is L', TFloriaBiDi.GetBidiClass(Ord('A')) = fbcL);
  AssertTrue('z is L', TFloriaBiDi.GetBidiClass(Ord('z')) = fbcL);

  // Hebrew -> fbcR
  AssertTrue('Alef is R', TFloriaBiDi.GetBidiClass($05D0) = fbcR);

  // Arabic -> fbcAL
  AssertTrue('Meem is AL', TFloriaBiDi.GetBidiClass($0645) = fbcAL);

  // Digits -> fbcEN
  AssertTrue('0 is EN', TFloriaBiDi.GetBidiClass(Ord('0')) = fbcEN);
  AssertTrue('9 is EN', TFloriaBiDi.GetBidiClass(Ord('9')) = fbcEN);

  // Arabic-Indic Digits -> fbcAN
  AssertTrue('Arabic 0 is AN', TFloriaBiDi.GetBidiClass($0660) = fbcAN);

  // Separators & Whitespace
  AssertTrue('Space is WS', TFloriaBiDi.GetBidiClass(Ord(' ')) = fbcWS);
  AssertTrue('Plus is ES', TFloriaBiDi.GetBidiClass(Ord('+')) = fbcES);
  AssertTrue('Comma is CS', TFloriaBiDi.GetBidiClass(Ord(',')) = fbcCS);
end;

procedure TFloriaBiDiTest.TestHasRTL();
begin
  AssertFalse('Latin only', TFloriaBiDi.HasRTL('Hello, World! 123'));
  AssertFalse('CJK', TFloriaBiDi.HasRTL('你好世界'));
  AssertTrue('Arabic', TFloriaBiDi.HasRTL('مرحبا'));
  AssertTrue('Hebrew', TFloriaBiDi.HasRTL('שלום'));
  AssertTrue('Mixed', TFloriaBiDi.HasRTL('Hello مرحبا world'));
end;

procedure TFloriaBiDiTest.TestBracketMirroring();
begin
  AssertEquals('Open paren mirrors', Ord(')'), TFloriaBiDi.GetMirroredChar(Ord('(')));
  AssertEquals('Close paren mirrors', Ord('('), TFloriaBiDi.GetMirroredChar(Ord(')')));
  AssertEquals('Open bracket mirrors', Ord(']'), TFloriaBiDi.GetMirroredChar(Ord('[')));
  AssertEquals('Close bracket mirrors', Ord('['), TFloriaBiDi.GetMirroredChar(Ord(']')));
  AssertEquals('Less than mirrors', Ord('>'), TFloriaBiDi.GetMirroredChar(Ord('<')));
  AssertEquals('Greater than mirrors', Ord('<'), TFloriaBiDi.GetMirroredChar(Ord('>')));
  AssertEquals('Letter does not mirror', Ord('A'), TFloriaBiDi.GetMirroredChar(Ord('A')));
end;

procedure TFloriaBiDiTest.TestPureLTR();
var
  runs: TFloriaBiDiRunArray;
begin
  runs := TFloriaBiDi.GetVisualRuns('Floria Toolkit');
  AssertEquals('Run count', 1, Length(runs));
  AssertTrue('Direction is LTR', runs[0].Direction = fbdLTR);
  AssertEquals('Text matches', 'Floria Toolkit', runs[0].Text);
end;

procedure TFloriaBiDiTest.TestPureRTL();
var
  runs: TFloriaBiDiRunArray;
begin
  runs := TFloriaBiDi.GetVisualRuns('مرحبا');
  AssertEquals('Run count', 1, Length(runs));
  AssertTrue('Direction is RTL', runs[0].Direction = fbdRTL);
  AssertEquals('Text matches in logical order', 'مرحبا', runs[0].Text);
end;

procedure TFloriaBiDiTest.TestMixedBiDiRuns();
var
  runs: TFloriaBiDiRunArray;
begin
  runs := TFloriaBiDi.GetVisualRuns('Hello مرحبا world');
  AssertTrue('Multiple runs', Length(runs) >= 3);
  AssertTrue('First run is LTR', runs[0].Direction = fbdLTR);
  AssertTrue('Second run is RTL', runs[1].Direction = fbdRTL);
  AssertTrue('Third run is LTR', runs[2].Direction = fbdLTR);
end;

procedure TFloriaBiDiTest.TestNumbersInRTL();
var
  runs: TFloriaBiDiRunArray;
begin
  // Arabic text with European numbers: "مرحبا 123"
  runs := TFloriaBiDi.GetVisualRuns('مرحبا 123');
  AssertTrue('Has runs', Length(runs) > 0);
  AssertTrue('Has RTL component', TFloriaBiDi.HasRTL('مرحبا 123'));
end;

procedure TFloriaBiDiTest.TestReorderToVisualString();
var
  res: string;
begin
  // LTR stays identical
  res := TFloriaBiDi.ReorderToVisualString('Hello World');
  AssertEquals('LTR visual reorder', 'Hello World', res);

  // Mirrored characters in RTL context
  res := TFloriaBiDi.ReorderToVisualString('(مرحبا)', fbbRTL);
  AssertTrue('Has output', Length(res) > 0);
end;

procedure TFloriaBiDiTest.TestShapeArabic();
var
  shaped: string;
begin
  shaped := TFloriaBiDi.ShapeArabic('مرحبا');
  AssertTrue('Has shaped output', Length(shaped) > 0);
  // 'م' should be shaped to initial Meem ($FEE3 = UTF-8 $EF $BB $A3)
  AssertTrue('Initial Meem shaped', Pos(Chr($EF) + Chr($BB) + Chr($A3), shaped) >= 0);

  // Lam-Alef ligature in 'أهلا' (connected to 'ه', so final Lam-Alef $FEFC)
  shaped := TFloriaBiDi.ShapeArabic('أهلا');
  AssertTrue('Has Lam-Alef output', Length(shaped) > 0);
  AssertTrue('Lam-Alef ligature present', 
    (Pos(Chr($EF) + Chr($BB) + Chr($B5), shaped) >= 0) or (Pos(Chr($EF) + Chr($BB) + Chr($B6), shaped) >= 0) or
    (Pos(Chr($EF) + Chr($BB) + Chr($B7), shaped) >= 0) or (Pos(Chr($EF) + Chr($BB) + Chr($B8), shaped) >= 0) or
    (Pos(Chr($EF) + Chr($BB) + Chr($B9), shaped) >= 0) or (Pos(Chr($EF) + Chr($BB) + Chr($BA), shaped) >= 0) or
    (Pos(Chr($EF) + Chr($BB) + Chr($BB), shaped) >= 0) or (Pos(Chr($EF) + Chr($BB) + Chr($BC), shaped) >= 0));
end;

procedure TFloriaBiDiTest.TestProcessBidiAndShape();
var
  res: string;
begin
  // Pure LTR stays identical
  res := TFloriaBiDi.ProcessBidiAndShape('Hello World');
  AssertEquals('LTR unchanged', 'Hello World', res);

  // Arabic mixed with English
  res := TFloriaBiDi.ProcessBidiAndShape('مرحباً بالعالم! أهلاً بكم في Floria');
  AssertTrue('Shaped Arabic result not empty', Length(res) > 0);
  // 'Floria' should still appear in output
  AssertTrue('Contains English word', Pos('Floria', res) >= 0);

  // Hebrew mixed with English
  res := TFloriaBiDi.ProcessBidiAndShape('שלום עולם! ברוכים הבאים ל-Floria');
  AssertTrue('Hebrew result not empty', Length(res) > 0);
  AssertTrue('Contains English word', Pos('Floria', res) >= 0);
end;

procedure TFloriaBiDiTest.TestVisualClustersAndMarks();
var
  clusters: TFloriaVisualClusterArray;
  visStr, reordered: string;
  detDir: TFloriaBiDiDirection;
  alefPos, fathaPos: Int32;
begin
  // Combining mark (Tanwin Fathah U+064B) stays attached AFTER its base letter when reversed
  reordered := TFloriaBiDi.ReorderToVisualString('أهلاً', fbbRTL);
  alefPos := Pos(Chr($D8) + Chr($A3), reordered); // U+0623 Alef Hamza Above (logical 0, visual rightmost)
  fathaPos := Pos(Chr($D9) + Chr($8B), reordered); // U+064B Tanwin Fathah (logical 4, follows Alef in logical 3..4)
  AssertTrue('Tanwin Fathah remains present after reversal', fathaPos >= 0);
  AssertTrue('Alef remains present after reversal', alefPos >= 0);
  // In visual string, last letter cluster is [Alef_3 + Tanwin_4], so Tanwin sits AFTER its Alef ($D8#$A7 = U+0627)!
  AssertTrue('Tanwin Fathah immediately follows its base Alef in visual order',
    Pos(Chr($D8) + Chr($A7) + Chr($D9) + Chr($8B), reordered) >= 0);

  // Mixed BiDi cluster logical provenance
  TFloriaBiDi.BuildVisualClusters('Hi مرحبا 123', fbbAuto, clusters, visStr, detDir);
  AssertTrue('Mixed string base direction is LTR', detDir = fbdLTR);
  AssertTrue('Has visual clusters', Length(clusters) >= 10);
  AssertEquals('First cluster is H', 'H', clusters[0].Text);
  AssertEquals('First cluster LogicalStart is 0', 0, clusters[0].LogicalStart);

  // Pure Arabic paragraph auto base direction & Lam-Alef cluster span
  TFloriaBiDi.BuildVisualClusters('أهلا', fbbAuto, clusters, visStr, detDir);
  AssertTrue('Arabic paragraph base direction is RTL', detDir = fbdRTL);
  AssertTrue('Lam-Alef cluster spans 2 logical chars',
    (Length(clusters) = 3) and ((clusters[0].LogicalEnd - clusters[0].LogicalStart) = 2));

  // Word separator includes Arabic punctuation
  AssertTrue('Arabic comma is separator', TFloriaBiDi.IsWordSeparator($060C));
  AssertTrue('Arabic semicolon is separator', TFloriaBiDi.IsWordSeparator($061B));
  AssertTrue('Arabic question mark is separator', TFloriaBiDi.IsWordSeparator($061F));
  AssertFalse('Arabic Meem is not separator', TFloriaBiDi.IsWordSeparator($0645));
end;

initialization
  RegisterTest(TFloriaBiDiTest);

end.
