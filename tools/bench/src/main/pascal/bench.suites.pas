// bench.suites.pas — Subsystem microbenchmarks for florialib
// Copyright (c) 2026 Dio Affriza — SPDX-License-Identifier: MPL-2.0

unit Bench.Suites;

interface

uses
  SysUtils, Math, StrUtils, Generics.Collections,
  Json.Types, Json.Reader,
  Floria.Geometry,
  Floria.Blend,
  Floria.Path.Engine,
  Floria.Path.Engine.Native,
  Floria.Image.Core,
  Floria.CSS.Types,
  Floria.CSS.Properties,
  Floria.CSS.Cascade,
  Floria.Unicode.BiDi,
  Floria.Font,
  Floria.Text.Paragraph,
  Floria.DisplayList,
  Floria.DisplayList.Clip,
  Floria.DisplayList.Cache,
  Floria.Canvas,
  Floria.Canvas.CPU,
  Floria.GPU.Atlas,
  Floria.GPU.Batch,
  Floria.Toolkit.Types,
  Floria.Toolkit.CSS,
  Floria.Toolkit.Theme,
  Floria.Toolkit.Widget,
  Floria.Toolkit.Widget.Texts,
  Floria.Toolkit.Widget.Buttons,
  Floria.Toolkit.Widget.Containers,
  Floria.Toolkit.Widget.Layouts,
  Floria.Toolkit.FTML;

type
  TBenchSample = record
    Suite    : string;
    Name     : string;
    Passes   : Int32;
    MeanMs   : Float64;
    MinMs    : Float64;
    OpsPerSec: Float64;
    Checksum : Float64;
  end;

  TBenchSampleArray = array of TBenchSample;

  TBenchProc = procedure();

procedure RunBenchSuites(const ASuiteFilter: string; APasses: Int32;
  out ASamples: TBenchSampleArray);
function LoadBaselineMap(const APath: string): TDictionary<string, Float64>;
procedure SaveBenchSamplesJson(const APath: string; const ASamples: TBenchSampleArray);
procedure PrintBenchReport(const ASamples: TBenchSampleArray; ABaseline: TDictionary<string, Float64>);

implementation

{$IFDEF WINDOWS}
function win_QueryPerformanceCounter(ACount: Pointer): Int32; cdecl; external 'kernel32' name 'QueryPerformanceCounter';
function win_QueryPerformanceFrequency(AFreq: Pointer): Int32; cdecl; external 'kernel32' name 'QueryPerformanceFrequency';

var
  GPerfFreq: Int64 = 0;
{$ELSE}
type
  TTimeSpec = record
    tv_sec : Int64;
    tv_nsec: Int64;
  end;

function libc_clock_gettime(AClkId: Int32; ATs: Pointer): Int32; external 'c' name 'clock_gettime';

const
  CLOCK_MONOTONIC_ID = 1;
{$ENDIF}

var
  GChecksum: Float64 = 0.0;
  GCssSample: string = '';

function NowNs(): UInt64;
{$IFDEF WINDOWS}
var
  cnt: Int64;
begin
  if GPerfFreq = 0 then
    win_QueryPerformanceFrequency(@GPerfFreq);
  cnt := 0;
  if (GPerfFreq > 0) and (win_QueryPerformanceCounter(@cnt) <> 0) then
    Result := UInt64(Round(Float64(cnt) * 1000000000.0 / Float64(GPerfFreq)))
  else
    Result := GetTickCount64() * UInt64(1000000);
end;
{$ELSE}
var
  ts: TTimeSpec;
begin
  ts.tv_sec := 0;
  ts.tv_nsec := 0;
  if libc_clock_gettime(CLOCK_MONOTONIC_ID, @ts) = 0 then
    Result := UInt64(ts.tv_sec) * UInt64(1000000000) + UInt64(ts.tv_nsec)
  else
    Result := GetTickCount64() * UInt64(1000000);
end;
{$ENDIF}

function ShouldRunSuite(const AFilter, ASuite: string): Boolean;
begin
  Result := (AFilter = '') or SameText(AFilter, 'all') or SameText(AFilter, ASuite);
end;

function MeasureCase(const ASuite, AName: string; APasses: Int32;
  AUnitsPerPass: Int32; AProc: TBenchProc): TBenchSample;
var
  i: Int32;
  t0, t1, dtNs, totalNs, minNs: UInt64;
begin
  if APasses < 1 then APasses := 1;
  AProc(); // Warm-up pass (discarded)

  totalNs := 0;
  minNs := High(UInt64);
  for i := 1 to APasses do
  begin
    t0 := NowNs();
    AProc();
    t1 := NowNs();
    if t1 >= t0 then
      dtNs := t1 - t0
    else
      dtNs := 0;
    totalNs := totalNs + dtNs;
    if dtNs < minNs then
      minNs := dtNs;
  end;

  Result.Suite := ASuite;
  Result.Name := AName;
  Result.Passes := APasses;
  Result.MeanMs := Float64(totalNs) / Float64(APasses) / 1000000.0;
  Result.MinMs := Float64(minNs) / 1000000.0;
  if Result.MeanMs > 1e-6 then
    Result.OpsPerSec := Float64(AUnitsPerPass) / (Result.MeanMs / 1000.0)
  else
    Result.OpsPerSec := 0.0;
  Result.Checksum := GChecksum;
end;

procedure AddSample(var ASamples: TBenchSampleArray; const ASample: TBenchSample);
var
  n: Int32;
begin
  n := Length(ASamples);
  SetLength(ASamples, n + 1);
  ASamples[n] := ASample;
end;

function BuildSyntheticStylesheetCss(): string;
var
  sb: TStringBuilder;
  i: Int32;
begin
  if GCssSample <> '' then Exit(GCssSample);
  sb := TStringBuilder.Create();
  sb.Append(':root { --bg: #f4f5f8; --fg: #1e293b; --accent: #2563eb; --border: #cbd5e1; }' + LineEnding);
  sb.Append('.dark { --bg: #18181b; --fg: #f1f5f9; --border: #334155; }' + LineEnding);
  sb.Append('window { background-color: var(--bg); color: var(--fg); }' + LineEnding);
  sb.Append('button { background-color: #ffffff; color: var(--fg); border: 1px solid var(--border); border-radius: 6px; padding: 6px 12px; }' + LineEnding);
  sb.Append('button:hover { background-color: #e2e8f0; }' + LineEnding);
  sb.Append('button.primary { background-color: var(--accent); color: #ffffff; }' + LineEnding);
  sb.Append('button.primary:hover { background-color: #1d4ed8; }' + LineEnding);
  sb.Append('label { color: var(--fg); }' + LineEnding);
  sb.Append('label.dim { color: #64748b; }' + LineEnding);
  sb.Append('container.card { background-color: #ffffff; border: 1px solid var(--border); border-radius: 10px; }' + LineEnding);
  for i := 1 to 60 do
  begin
    sb.Append('widget.custom-' + IntToStr(i) + ' { padding: 4px; margin: 2px; border-radius: 4px; color: #334155; }' + LineEnding);
    sb.Append('#item-' + IntToStr(i) + ':hover { background-color: #f1f5f9; border: 1px solid #94a3b8; }' + LineEnding);
  end;
  GCssSample := sb.ToString();
  Result := GCssSample;
end;

// ---------------------------------------------------------------------------
// 1. CSS Cascade & TFtStyleSheet Benchmarks
// ---------------------------------------------------------------------------

procedure RunBenchCssCascade();
var
  resolver: TCSSStyleResolver;
  elems: array[0..7] of TCSSMockElement;
  blk: TCSSStyleBlock;
  i, idx: Int32;
begin
  resolver := TCSSStyleResolver.Create();
  try
    resolver.AddCSS(BuildSyntheticStylesheetCss());
    elems[0] := TCSSMockElement.Create('button', 'btnOk');
    elems[1] := TCSSMockElement.Create('button', 'btnPrimary');
    elems[1].AddClass('primary');
    elems[1].SetHovered(True);
    elems[2] := TCSSMockElement.Create('label', 'lblTitle');
    elems[2].AddClass('dim');
    elems[3] := TCSSMockElement.Create('container', 'cardMain');
    elems[3].AddClass('card');
    elems[4] := TCSSMockElement.Create('button', 'btnDark');
    elems[4].AddClass('dark');
    elems[5] := TCSSMockElement.Create('widget', 'item-42');
    elems[5].AddClass('custom-42');
    elems[5].SetHovered(True);
    elems[6] := TCSSMockElement.Create('textinput', 'txtSearch');
    elems[7] := TCSSMockElement.Create('panel', 'sideBar');

    for i := 0 to 499 do
    begin
      idx := i and 7;
      blk := resolver.ResolveStyle(elems[idx]);
      if blk <> nil then
        GChecksum := GChecksum + blk.Count;
      blk := nil;
    end;

    for idx := 0 to 7 do
      elems[idx] := nil;
  finally
    resolver := nil;
  end;
end;

procedure RunBenchToolkitStyleSheet();
var
  sheet: TFtStyleSheet;
  st: TFtWidgetStyle;
  i, m: Int32;
begin
  sheet := TFtStyleSheet.Create();
  try
    sheet.LoadFromString(BuildSyntheticStylesheetCss());
    for i := 0 to 999 do
    begin
      m := i and 7;
      case m of
        0: st := sheet.ResolveStyle('button', 'btnSave', '', '');
        1: st := sheet.ResolveStyle('button', 'btnSave', 'primary', ':hover');
        2: st := sheet.ResolveStyle('label', '', 'dim', '');
        3: st := sheet.ResolveStyle('container', 'card1', 'card', '');
        4: st := sheet.ResolveStyle('button', 'btnDark', 'dark', ':hover');
        5: st := sheet.ResolveStyle('label', '', 'dark dim', '');
        6: st := sheet.ResolveStyle('widget', 'item-42', 'custom-42', ':hover');
      else
        st := sheet.ResolveStyle('button', '', 'flat', '', 'border-radius: 8px; padding: 4px;');
      end;
      if st.HasBgColor then
        GChecksum := GChecksum + st.BgColor.R + st.BorderRadius;
    end;
  finally
    sheet := nil;
  end;
end;

// ---------------------------------------------------------------------------
// 2. Toolkit Layout Benchmarks
// ---------------------------------------------------------------------------

procedure RunBenchLayoutBuildAndResize();
var
  root: TFtVBox;
  row: TFtHBox;
  grid: TFtGrid;
  lbl: TFtLabel;
  btn: TFtButton;
  i, r: Int32;
begin
  root := TFtVBox.CreateBounds(nil, 0, 0, 960, 720);
  try
    root.Gap := 6.0;
    for r := 0 to 19 do
    begin
      row := TFtHBox.Create(root);
      row.PreferredHeight := 32;
      row.Gap := 8.0;
      for i := 0 to 4 do
      begin
        lbl := TFtLabel.Create(row);
        lbl.Text := 'Item ' + IntToStr(r) + ':' + IntToStr(i);
        lbl.FlexGrow := 1.0;

        btn := TFtButton.CreateBoundsWithCaption(row, 0, 0, 88, 28, 'Action');
        btn.AlignSelf := ftasCenter;
      end;
    end;

    grid := TFtGrid.CreateBounds(root, 0, 0, 960, 240);
    grid.SetColumnTemplate('120px 1fr 120px 1fr');
    grid.SetGaps(8.0, 6.0);
    for i := 0 to 31 do
    begin
      lbl := TFtLabel.Create(grid);
      lbl.Text := 'Cell ' + IntToStr(i);
      grid.AddWidget(lbl, i mod 4, i div 4);
    end;

    for i := 0 to 9 do
    begin
      if (i and 1) = 0 then
        root.SetBounds(0, 0, 1100, 840)
      else
        root.SetBounds(0, 0, 820, 620);
      GChecksum := GChecksum + grid.Height + row.Width;
    end;
  finally
    root := nil;
  end;
end;

// ---------------------------------------------------------------------------
// 3. FTML Load + SyncProperties Benchmarks
// ---------------------------------------------------------------------------

procedure RunBenchFTMLSync();
const
  SampleFTML =
    'Container {' + LineEnding +
    '  id: rootBox;' + LineEnding +
    '  width: 800; height: 600;' + LineEnding +
    '  Label { id: titleLbl; anchors.top: parent.top; anchors.left: parent.left; text: "Benchmark"; }' + LineEnding +
    '  Button { id: btn1; anchors.top: titleLbl.bottom; anchors.left: parent.left; width: 120; height: 32; text: "Run"; }' + LineEnding +
    '  Button { id: btn2; anchors.top: titleLbl.bottom; anchors.left: btn1.right; anchors.leftMargin: 8; width: 120; height: 32; text: "Stop"; }' + LineEnding +
    '  CheckBox { id: chk1; anchors.top: btn1.bottom; anchors.left: parent.left; width: 180; height: 26; text: "Option A"; checked: true; }' + LineEnding +
    '  CheckBox { id: chk2; anchors.top: chk1.bottom; anchors.left: parent.left; width: 180; height: 26; text: "Option B"; checked: false; }' + LineEnding +
    '  SegmentedControl { id: seg1; anchors.top: chk2.bottom; anchors.left: parent.left; width: 280; height: 28; items: "One, Two, Three"; }' + LineEnding +
    '  ProgressBar { id: pb1; anchors.top: seg1.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 12; min: 0; max: 1; value: 0.25; }' + LineEnding +
    '  TextInput { id: txt1; anchors.top: pb1.bottom; anchors.left: parent.left; width: 320; height: 28; text: "input"; }' + LineEnding +
    '  TextArea { id: area1; anchors.top: txt1.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; text: "line1\nline2"; }' + LineEnding +
    '}';
var
  parentCont: TFtContainer;
  host: TFtFTMLHost;
  i: Int32;
begin
  parentCont := TFtContainer.CreateBounds(nil, 0, 0, 800, 600);
  host := TFtFTMLHost.Create(parentCont, 0, 0, 800, 600);
  try
    host.LoadString(SampleFTML, 'bench.ftml');
    for i := 0 to 499 do
      host.SyncProperties();
    if host.FindWidget('btn1') <> nil then
      GChecksum := GChecksum + host.FindWidget('btn1').Width;
  finally
    host := nil;
    parentCont := nil;
  end;
end;

// ---------------------------------------------------------------------------
// 4. CPU Canvas & DisplayList Tile Cache Benchmarks
// ---------------------------------------------------------------------------

procedure RunBenchCanvasCPUPrimitives();
var
  img: TFloriaImage;
  canvas: TFloriaCanvasCPU;
  i: Int32;
begin
  img := TFloriaImage.Create(800, 600);
  canvas := TFloriaCanvasCPU.Create(img);
  try
    for i := 0 to 19 do
    begin
      canvas.Clear(0.95, 0.96, 0.98);
      canvas.DrawRect(20, 20, 760, 560, 1.0, 1.0, 1.0, 1.0);
      canvas.DrawRect(40, 40, 200, 520, 0.15, 0.35, 0.85, 0.4);
      canvas.DrawRoundedRect(260, 40, 480, 140, 10.0, 1.0, 1.0, 1.0, 1.0);
      canvas.DrawRoundedRectOutline(260, 40, 480, 140, 10.0, 1.5, 0.7, 0.75, 0.8, 1.0);
      canvas.DrawRoundedRect(260, 200, 480, 140, 8.0, 0.14, 0.39, 0.92, 0.9);
      canvas.DrawShadow(260, 200, 480, 140, 8.0, 0.0, 3.0, 6.0, 0.0, 0.0, 0.0, 0.15);
      canvas.PushClipRect(20, 20, 100, 100);
      canvas.DrawRect(500, 500, 120, 40, 1.0, 0.0, 0.0, 1.0); // Clipped out
      canvas.PopClipRect();
    end;
    GChecksum := GChecksum + img.Width;
  finally
    canvas := nil;
    img := nil;
  end;
end;

procedure RunBenchDisplayListTiles();
var
  rec: TFloriaPictureRecorder;
  pic: TFloriaPicture;
  cache: TFloriaTileCache;
  targetImg: TFloriaImage;
  targetCanvas: TFloriaCanvasCPU;
  i: Int32;
  yOff: Float64;
begin
  rec := TFloriaPictureRecorder.Create();
  try
    rec.BeginRecording(RectD(0.0, 0.0, 1024.0, 2048.0));
    rec.Clear(BgraPixel(245, 246, 248, 255));
    for i := 0 to 149 do
    begin
      yOff := Float64(i) * 13.0;
      rec.DrawRoundedRect(RectD(24.0, yOff, 980.0, yOff + 10.0), 4.0, 4.0,
        BgraPixel(255, 255, 255, 255));
      rec.DrawRect(RectD(32.0, yOff + 2.0, 220.0, yOff + 8.0),
        BgraPixel(37, 99, 235, 255));
    end;
    pic := rec.EndRecording();
  finally
    rec := nil;
  end;

  cache := TFloriaTileCache.Create(pic, True, 256, 1.0);
  targetImg := TFloriaImage.Create(800, 600);
  targetCanvas := TFloriaCanvasCPU.Create(targetImg);
  try
    cache.InvalidateAll();
    cache.PrepareViewport(RectD(0.0, 0.0, 800.0, 600.0));
    for i := 0 to 19 do
      cache.RenderViewport(targetCanvas, RectD(0.0, Float64(i * 24), 800.0, 600.0 + Float64(i * 24)));
    GChecksum := GChecksum + cache.Stats.RasterizedCount + cache.Stats.CacheHits;
  finally
    targetCanvas := nil;
    targetImg := nil;
    cache := nil;
  end;
end;

// ---------------------------------------------------------------------------
// 5. Text Layout & Paragraph Benchmarks
// ---------------------------------------------------------------------------

procedure RunBenchTextLayoutAndParagraph();
var
  font: TFloriaFont;
  lay: TFloriaTextLayout;
  builder: TFloriaParagraphBuilder;
  para: TFloriaParagraph;
  i: Int32;
  s: string;
  posRes: TFloriaTextPosition;
begin
  font := FloriaGetSystemFont();
  if font <> nil then
  begin
    for i := 0 to 999 do
    begin
      case (i and 3) of
        0: s := 'Bootstrap and track Blaise Compiler, BlaiseUI, and Hexagram';
        1: s := '/home/afumi/Documents/projects/kirana/florialib/toolkit/src/main/pascal';
        2: s := 'Update & Build  (124 items, 42.8 MB selected)';
      else
        s := 'Status: up to date @ a25a5fce';
      end;
      lay := font.GetTextLayout(s, fbbAuto);
      GChecksum := GChecksum + lay.TotalWidth;
    end;

    // Cache-miss batch (unique strings)
    for i := 0 to 99 do
    begin
      lay := font.GetTextLayout('Unique layout entry #' + IntToStr(i) + ' — metrics test', fbbAuto);
      GChecksum := GChecksum + lay.TotalWidth;
    end;
  end;

  for i := 0 to 29 do
  begin
    builder := TFloriaParagraphBuilder.Create(TFloriaParagraphStyle.Default());
    try
      builder.AddText(
        'Floria Toolkit provides Object Pascal desktop UI components, CSS theming, ' +
        'and dual GPU/CPU 2D vector rendering across multiple modules and text paragraphs.');
      para := builder.Build();
      try
        para.Layout(280.0);
        posRes := para.GetPositionForOffset(120.0, 18.0);
        GChecksum := GChecksum + para.Height + posRes.TextOffset;
      finally
        para := nil;
      end;
    finally
      builder := nil;
    end;
  end;
end;

// ---------------------------------------------------------------------------
// 6. GPU Atlas & Vertex Batch Benchmarks (Headless)
// ---------------------------------------------------------------------------

procedure RunBenchGPUAtlasAndBatch();
var
  atlas: TFloriaGPUAtlas;
  batch: TFloriaRenderBatch;
  font: TFloriaFont;
  alloc: TFloriaAtlasAlloc;
  r: TRectD;
  radii: TFloriaClipCornerRadii;
  cFill, cBorder: TBgraPixel;
  i: Int32;
begin
  atlas := TFloriaGPUAtlas.Create(1024, 2);
  batch := TFloriaRenderBatch.Create();
  font := FloriaGetSystemFont();
  try
    if font <> nil then
    begin
      for i := 0 to 299 do
      begin
        if atlas.RasterizeText('Button ' + IntToStr(i mod 16), font, alloc) then
          GChecksum := GChecksum + alloc.Rect.Left;
      end;
    end;

    radii := TFloriaClipCornerRadii.Uniform(8.0);
    cFill := BgraPixel(255, 255, 255, 255);
    cBorder := BgraPixel(200, 210, 220, 255);
    for i := 0 to 999 do
    begin
      r := RectD(Float64((i mod 20) * 40), Float64((i div 20) * 10),
                 Float64((i mod 20) * 40 + 36), Float64((i div 20) * 10 + 8));
      if (i and 1) = 0 then
        batch.EmitSolidRect(r, cFill, fbmSrcOver, -1)
      else
        batch.EmitRoundedRect(r, radii, cFill, cBorder, 1.0, fbmSrcOver, -1);
    end;
    GChecksum := GChecksum + batch.VertexCount + batch.DrawCallCount;
  finally
    batch := nil;
    atlas := nil;
  end;
end;

// ---------------------------------------------------------------------------
// 7. Path Engine Benchmarks (Ported from tools/pathbench)
// ---------------------------------------------------------------------------

function CirclePathBench(const ACX, ACY, ARadius: Float64; ASides: Int32): TPathsD;
var
  i: Int32;
  angle: Float64;
  p: TPathD;
begin
  SetLength(p, ASides);
  for i := 0 to ASides - 1 do
  begin
    angle := 2.0 * Pi * i / ASides;
    p[i] := PointD(ACX + ARadius * Cos(angle), ACY + ARadius * Sin(angle));
  end;
  SetLength(Result, 1);
  Result[0] := p;
end;

procedure RunBenchPathOps();
var
  subj, clip, res: TPathsD;
begin
  if not FloriaPathEngineAvailable() then Exit;
  subj := CirclePathBench(0.0, 0.0, 100.0, 800);
  clip := CirclePathBench(80.0, 0.0, 100.0, 800);

  res := FloriaPathEngine().BooleanOp(pboUnion, subj, clip, frNonZero, 2);
  GChecksum := GChecksum + Abs(Area(res));

  res := FloriaPathEngine().BooleanOp(pboDifference, subj, clip, frNonZero, 2);
  GChecksum := GChecksum + Abs(Area(res));

  res := FloriaPathEngine().OffsetPaths(subj, 10.0, pjtRound, petPolygon, 2.0, 0.0, 2);
  GChecksum := GChecksum + Abs(Area(res));

  res := FloriaPathEngine().SimplifyPaths(subj, 0.5, True, 2);
  GChecksum := GChecksum + Abs(Area(res));
end;

// ---------------------------------------------------------------------------
// Runner, JSON Save/Load, Comparison Report
// ---------------------------------------------------------------------------

procedure RunBenchSuites(const ASuiteFilter: string; APasses: Int32;
  out ASamples: TBenchSampleArray);
begin
  SetLength(ASamples, 0);
  GChecksum := 0.0;

  if ShouldRunSuite(ASuiteFilter, 'css') then
  begin
    AddSample(ASamples, MeasureCase('css', 'CSSResolve_500', APasses, 500, @RunBenchCssCascade));
    AddSample(ASamples, MeasureCase('css', 'StyleSheet_1000', APasses, 1000, @RunBenchToolkitStyleSheet));
  end;

  if ShouldRunSuite(ASuiteFilter, 'layout') then
    AddSample(ASamples, MeasureCase('layout', 'FlexGridBuildAndResize_10x', APasses, 10, @RunBenchLayoutBuildAndResize));

  if ShouldRunSuite(ASuiteFilter, 'ftml') then
    AddSample(ASamples, MeasureCase('ftml', 'FTMLLoadAndSync_500', APasses, 500, @RunBenchFTMLSync));

  if ShouldRunSuite(ASuiteFilter, 'canvas') then
  begin
    AddSample(ASamples, MeasureCase('canvas', 'CanvasCPU_20Frames', APasses, 20, @RunBenchCanvasCPUPrimitives));
    AddSample(ASamples, MeasureCase('canvas', 'TileCache_20Pans', APasses, 20, @RunBenchDisplayListTiles));
  end;

  if ShouldRunSuite(ASuiteFilter, 'text') then
    AddSample(ASamples, MeasureCase('text', 'FontLayout1100_Para30', APasses, 1130, @RunBenchTextLayoutAndParagraph));

  if ShouldRunSuite(ASuiteFilter, 'gpu') then
    AddSample(ASamples, MeasureCase('gpu', 'GPUAtlas300_Batch1000', APasses, 1300, @RunBenchGPUAtlasAndBatch));

  if ShouldRunSuite(ASuiteFilter, 'path') then
    AddSample(ASamples, MeasureCase('path', 'PathOps_800v', APasses, 4, @RunBenchPathOps));
end;

function LoadBaselineMap(const APath: string): TDictionary<string, Float64>;
var
  raw: string;
  rootData, itemData: TJSONData;
  rootObj, itemObj: TJSONObject;
  arr: TJSONArray;
  i: Int32;
  k: string;
  v: Float64;
begin
  Result := TDictionary<string, Float64>.Create();
  if (APath = '') or (not FileExists(APath)) then Exit;
  try
    raw := FtReadTextFile(APath);
    rootData := GetJSON(raw);
    if rootData is TJSONObject then
    begin
      rootObj := TJSONObject(rootData);
      itemData := rootObj.Find('benchmarks');
      if itemData is TJSONArray then
      begin
        arr := TJSONArray(itemData);
        for i := 0 to arr.Count - 1 do
        begin
          if arr.Items[i] is TJSONObject then
          begin
            itemObj := TJSONObject(arr.Items[i]);
            if (itemObj.Find('name') <> nil) and (itemObj.Find('mean_ms') <> nil) then
            begin
              k := itemObj.Find('name').AsString;
              v := itemObj.Find('mean_ms').AsFloat;
              Result[k] := v;
            end;
          end;
        end;
      end;
    end;
    rootData := nil;
  except
    // Ignore unreadable or malformed baseline JSON
  end;
end;

procedure SaveBenchSamplesJson(const APath: string; const ASamples: TBenchSampleArray);
var
  sb: TStringBuilder;
  i: Int32;
begin
  if Trim(APath) = '' then Exit;
  sb := TStringBuilder.Create();
  sb.Append('{' + LineEnding);
  sb.Append('  "benchmarks": [' + LineEnding);
  for i := 0 to High(ASamples) do
  begin
    sb.Append(Format(
      '    {"suite": "%s", "name": "%s", "passes": %d, "mean_ms": %.6f, "min_ms": %.6f, "ops_per_sec": %.2f}',
      [ASamples[i].Suite, ASamples[i].Name, ASamples[i].Passes,
       ASamples[i].MeanMs, ASamples[i].MinMs, ASamples[i].OpsPerSec]));
    if i < High(ASamples) then
      sb.Append(',');
    sb.Append(LineEnding);
  end;
  sb.Append('  ]' + LineEnding);
  sb.Append('}' + LineEnding);
  FtWriteTextFile(APath, sb.ToString());
end;

procedure PrintBenchReport(const ASamples: TBenchSampleArray; ABaseline: TDictionary<string, Float64>);
var
  i: Int32;
  baseMs, pct: Float64;
  deltaStr: string;
begin
  WriteLn(Format('%-8s %-30s %10s %10s %11s %12s',
    ['Suite', 'Benchmark', 'Mean (ms)', 'Min (ms)', 'Ops/s', 'vs Baseline']));
  WriteLn('--------------------------------------------------------------------------------------');

  for i := 0 to High(ASamples) do
  begin
    deltaStr := '     -';
    if (ABaseline <> nil) and ABaseline.TryGetValue(ASamples[i].Name, baseMs) and (baseMs > 1e-6) then
    begin
      pct := ((ASamples[i].MeanMs - baseMs) / baseMs) * 100.0;
      if pct < 0.0 then
        deltaStr := Format('%.1f%% (%.2fx)', [pct, baseMs / Max(ASamples[i].MeanMs, 1e-6)])
      else
        deltaStr := Format('+%.1f%%', [pct]);
    end;

    WriteLn(Format('%-8s %-30s %10.3f %10.3f %11.1f %12s',
      [ASamples[i].Suite, ASamples[i].Name, ASamples[i].MeanMs,
       ASamples[i].MinMs, ASamples[i].OpsPerSec, deltaStr]));
  end;

  WriteLn();
  WriteLn(Format('checksum: %.2f', [GChecksum]));
end;

end.
