{ ************************************************************************** }
{                                                                          }
{   ftml_embed — compile .ftml documents into .res resources or units      }
{                                                                          }
{   Command-line tool belonging to Floria Toolkit (ftpas) that bundles     }
{   declarative FTML documents into standard Free Pascal binary resource   }
{   files (.res) or standalone Pascal units.                               }
{                                                                          }
{   Usage:                                                                 }
{     ftml_embed --res <file.res> <file.ftml> [...]                        }
{     ftml_embed --out <file.pas> [--unit <UnitName>] <file.ftml> [...]    }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

program ftml_embed;

uses
  Classes, SysUtils, Floria.Toolkit.FTML.Embed;

procedure ShowUsage(AExitCode: Int32 = 0);
begin
  WriteLn('ftml_embed — Floria Toolkit FTML resource compiler');
  WriteLn('Usage:');
  WriteLn('  ftml_embed --res <output.res> [--form Name=file.ftml] file.ftml [...]');
  WriteLn('  ftml_embed --out <output.pas> [--unit <UnitName>] [--bindings <ui.pas> [--bindings-unit <UIUnit>]] file.ftml [...]');
  WriteLn();
  WriteLn('Options:');
  WriteLn('  -r, --res <file.res>         Emit Free Pascal binary resource file (.res)');
  WriteLn('  -o, --out <file>             Output resource unit (.pas)');
  WriteLn('  -u, --unit <name>            Pascal resource unit name (when outputting .pas)');
  WriteLn('  --bindings <file.pas>        Emit typed TFtFTMLForm base class bindings unit (.pas)');
  WriteLn('  --bindings-unit <name>       Pascal unit name for --bindings output');
  WriteLn('  -b, --base-dir <dir>         Root directory for preserving relative import paths');
  WriteLn('  --form Name=path             Explicitly name the form class for the document');
  WriteLn('  -h, --help                   Show this help screen');
  Halt(AExitCode);
end;

var
  embedder: TFtFTMLEmbedder;
  i, eqAt: Int32;
  arg, outArg, unitArg, bindingsArg, bindingsUnitArg, formArg, fileArg: string;
  isRes: Boolean;
begin
  if ParamCount() = 0 then
    ShowUsage();

  embedder := TFtFTMLEmbedder.Create();
  try
    outArg := '';
    unitArg := '';
    bindingsArg := '';
    bindingsUnitArg := '';
    isRes := False;

    i := 1;
    while i <= ParamCount() do
    begin
      arg := ParamStr(i);
      if (arg = '--res') or (arg = '-r') then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        outArg := ParamStr(i);
        isRes := True;
      end
      else if (arg = '--out') or (arg = '-o') then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        outArg := ParamStr(i);
      end
      else if (arg = '--unit') or (arg = '-u') then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        unitArg := ParamStr(i);
      end
      else if (arg = '--bindings') or (arg = '--ui') then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        bindingsArg := ParamStr(i);
      end
      else if (arg = '--bindings-unit') or (arg = '--ui-unit') then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        bindingsUnitArg := ParamStr(i);
      end
      else if (arg = '--base-dir') or (arg = '-b') then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        embedder.BaseDir := ParamStr(i);
      end
      else if arg = '--form' then
      begin
        Inc(i);
        if i > ParamCount() then ShowUsage();
        formArg := ParamStr(i);
        eqAt := Pos('=', formArg);
        if eqAt >= 0 then
          embedder.AddFile(Copy(formArg, eqAt + 1, Length(formArg) - eqAt - 1), Copy(formArg, 0, eqAt))
        else
          embedder.AddFile(formArg, '');
      end
      else if (arg = '--help') or (arg = '-h') then
      begin
        ShowUsage();
      end
      else if (Length(arg) > 0) and (arg[0] = Ord('-')) then
      begin
        WriteLn(StdErr, 'ftml_embed: unknown option ', arg);
        Halt(2);
      end
      else
      begin
        fileArg := arg;
        eqAt := Pos('=', fileArg);
        if (eqAt >= 0) and (not FileExists(fileArg)) then
          embedder.AddFile(Copy(fileArg, eqAt + 1, Length(fileArg) - eqAt - 1), Copy(fileArg, 0, eqAt))
        else
          embedder.AddFile(fileArg, '');
      end;
      Inc(i);
    end;

    if embedder.ItemCount = 0 then
    begin
      WriteLn(StdErr, 'ftml_embed: no input FTML documents specified.');
      Halt(2);
    end;

    if (outArg <> '') and (LowerCase(ExtractFileExt(outArg)) = '.res') then
      isRes := True;

    if isRes then
    begin
      WriteLn(StdErr, 'ftml_embed: binary .res output is no longer supported;');
      WriteLn(StdErr, 'emit a Pascal resource unit with --out <file.pas> instead.');
      Halt(2);
    end
    else
    begin
      if (outArg <> '') or (bindingsArg = '') then
      begin
        if outArg = '' then
          outArg := 'ftml_resources.pas';
        if unitArg = '' then
          unitArg := ChangeFileExt(ExtractFileName(outArg), '');
        embedder.EmitUnit(outArg, unitArg);
        WriteLn('ftml_embed: wrote Pascal unit ', outArg, ' (', embedder.ItemCount, ' document(s))');
      end;
      if bindingsArg <> '' then
      begin
        if bindingsUnitArg = '' then
          bindingsUnitArg := ChangeFileExt(ExtractFileName(bindingsArg), '');
        embedder.EmitBindingsUnit(bindingsArg, bindingsUnitArg);
        WriteLn('ftml_embed: wrote typed bindings unit ', bindingsArg);
      end;
    end;
  finally
    embedder := nil;
  end;
end.
