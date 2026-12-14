// floria_bench.pas — Benchmark CLI runner for florialib
// Copyright (c) 2026 Dio Affriza — SPDX-License-Identifier: MPL-2.0

program floria_bench;

uses
  SysUtils, Generics.Collections,
  Bench.Suites;

procedure PrintHelp();
begin
  WriteLn('floria_bench — Subsystem benchmark runner for florialib');
  WriteLn('Usage: floria_bench [options]');
  WriteLn('');
  WriteLn('Options:');
  WriteLn('  --suite <name>       Run suite: all, css, layout, ftml, canvas, text, gpu, path');
  WriteLn('  --passes <N>         Timed passes per benchmark (default: 5)');
  WriteLn('  --save <path>        Save results to JSON baseline file');
  WriteLn('  --baseline <path>    Compare results against saved JSON baseline file');
  WriteLn('  -h, --help           Display this help message');
end;

var
  suiteFilter, savePath, baselinePath, arg: string;
  passes, i: Int32;
  samples: TBenchSampleArray;
  baselineMap: TDictionary<string, Float64>;
begin
  suiteFilter := 'all';
  savePath := '';
  baselinePath := '';
  passes := 5;

  i := 1;
  while i <= ParamCount() do
  begin
    arg := ParamStr(i);
    if (arg = '-h') or (arg = '--help') then
    begin
      PrintHelp();
      Exit;
    end
    else if (arg = '--suite') and (i < ParamCount()) then
    begin
      Inc(i);
      suiteFilter := ParamStr(i);
    end
    else if (arg = '--passes') and (i < ParamCount()) then
    begin
      Inc(i);
      TryStrToInt(ParamStr(i), passes);
    end
    else if (arg = '--save') and (i < ParamCount()) then
    begin
      Inc(i);
      savePath := ParamStr(i);
    end
    else if (arg = '--baseline') and (i < ParamCount()) then
    begin
      Inc(i);
      baselinePath := ParamStr(i);
    end;
    Inc(i);
  end;

  WriteLn('florialib benchmark runner (suite=' + suiteFilter + ', passes=' + IntToStr(passes) + ')');
  RunBenchSuites(suiteFilter, passes, samples);

  baselineMap := nil;
  if baselinePath <> '' then
    baselineMap := LoadBaselineMap(baselinePath);
  try
    PrintBenchReport(samples, baselineMap);
  finally
    baselineMap := nil;
  end;

  if savePath <> '' then
  begin
    SaveBenchSamplesJson(savePath, samples);
    WriteLn('Saved benchmark results to: ', savePath);
  end;
end.
