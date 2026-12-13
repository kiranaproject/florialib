{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Object Pascal Font Wrapper                            }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.Font;


interface

uses
  SysUtils, Floria.Font;

type
  TFtFont = Floria.Font.TFtFont;
  TFtFontManager = Floria.Font.TFloriaFontManager;

  TFtFontRef = class
  private
    FFont: TFtFont;
    function GetValid(): Boolean;
    function GetHandle(): Pointer;
  public
    { Empty description selects the current system font. }
    constructor Create(const ADesc: string = '');
    constructor Wrap(AFont: TFtFont);

    function  AsciiAdvance(const AChar: string): Float64;
    function  TextWidth(const AText: string): Float64;
    procedure GetMetrics(out AAscent, ADescent, AHeight, AMaxAdvance: Float64);

    property Font: TFtFont read FFont;
    property Handle: Pointer read GetHandle;
    property Valid: Boolean read GetValid;
  end;

implementation

constructor TFtFontRef.Create(const ADesc: string);
begin
  inherited Create();
  if Trim(ADesc) = '' then
    FFont := FtGetSystemFont()
  else
    FFont := FloriaFontManager().GetFont(ADesc);
end;

constructor TFtFontRef.Wrap(AFont: TFtFont);
begin
  inherited Create();
  FFont := AFont;
end;

function TFtFontRef.GetHandle(): Pointer;
begin
  Result := Pointer(FFont);
end;

function TFtFontRef.GetValid(): Boolean;
begin
  Result := Assigned(FFont);
end;

function TFtFontRef.AsciiAdvance(const AChar: string): Float64;
begin
  if Assigned(FFont) then
    Result := FFont.GetTextWidth(AChar)
  else
    Result := 0.0;
end;

function TFtFontRef.TextWidth(const AText: string): Float64;
begin
  if Assigned(FFont) then
    Result := FFont.GetTextWidth(AText)
  else
    Result := 0.0;
end;

procedure TFtFontRef.GetMetrics(out AAscent, ADescent, AHeight, AMaxAdvance: Float64);
begin
  if Assigned(FFont) then
  begin
    AAscent := FFont.Ascent;
    ADescent := FFont.Descent;
    AHeight := FFont.Height;
    AMaxAdvance := FFont.GetTextWidth('M');
  end
  else
  begin
    AAscent := 0.0;
    ADescent := 0.0;
    AHeight := 0.0;
    AMaxAdvance := 0.0;
  end;
end;

end.
