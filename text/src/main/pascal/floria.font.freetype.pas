unit Floria.Font.FreeType;

// Floria.Font.FreeType
// ====================
// Compatibility facade for code that imported the former FreeType unit.
// The implementation is now the first-party pure Object Pascal engine in
// Floria.Font.Engine; no C library is loaded or referenced.


interface

uses
  Floria.Font.Outline,
  Floria.Font.Engine;

type
  TFloriaGlyphOutlineCmd = Floria.Font.Outline.TFloriaGlyphOutlineCmd;
  TFloriaGlyphOutlineVertex = Floria.Font.Outline.TFloriaGlyphOutlineVertex;
  TFloriaGlyphOutline = Floria.Font.Outline.TFloriaGlyphOutline;
  PFloriaCachedGlyph = Floria.Font.Engine.PFloriaCachedGlyph;
  TFloriaCachedGlyph = Floria.Font.Engine.TFloriaCachedGlyph;
  TFloriaFreeTypeFont = Floria.Font.Engine.TFloriaFontEngine;

const
  fgocMoveTo = Floria.Font.Outline.fgocMoveTo;
  fgocLineTo = Floria.Font.Outline.fgocLineTo;
  fgocCurve3 = Floria.Font.Outline.fgocCurve3;
  fgocCurve4 = Floria.Font.Outline.fgocCurve4;

function EnsureFreeTypeLoaded(): Boolean;
function IsFreeTypeAvailable(): Boolean;

implementation

function EnsureFreeTypeLoaded(): Boolean;
begin
  Result := True;
end;

function IsFreeTypeAvailable(): Boolean;
begin
  Result := True;
end;

end.
