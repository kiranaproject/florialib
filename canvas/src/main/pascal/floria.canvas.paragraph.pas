unit Floria.Canvas.Paragraph;

// Floria.Canvas.Paragraph
// =======================
// Canvas rendering bridge for TFloriaParagraph. Keeps Floria.Text.Paragraph
// independent of Floria.Canvas so text layout compiles and tests headless.


interface

uses
  Math,
  Floria.Font,
  Floria.Canvas,
  Floria.Text.Paragraph;

procedure FloriaPaintParagraph(AParagraph: TFloriaParagraph; Canvas: TFloriaCanvas; const X, Y: Float64);

implementation

procedure FloriaPaintParagraph(AParagraph: TFloriaParagraph; Canvas: TFloriaCanvas; const X, Y: Float64);
var
  LineIdx, FragIdx: Int32;
  Line: TFloriaLayoutLine;
  Frag: TFloriaLineFragment;
  Style: TFloriaTextStyle;
  Font: TFloriaFont;
  R, G, B: Float64;
  DrawX, DrawY: Float64;
  DecY, DecThick: Float64;
  SpanCount: Int32;
begin
  if (not Assigned(AParagraph)) or (not Assigned(Canvas)) or (AParagraph.LineCount = 0) then Exit;
  SpanCount := AParagraph.GetSpanCount();

  // Pass 1: Background Highlights
  for LineIdx := 0 to AParagraph.LineCount - 1 do
  begin
    Line := AParagraph.GetLine(LineIdx);
    for FragIdx := 0 to High(Line.Fragments) do
    begin
      Frag := Line.Fragments[FragIdx];
      if (Frag.StyleIndex >= 0) and (Frag.StyleIndex < SpanCount) then
      begin
        Style := AParagraph.GetSpan(Frag.StyleIndex).Style;
        if Style.HasBackground and (Style.BackgroundColor.A > 0) then
        begin
          Canvas.DrawRect(Round(X + Frag.Left),
                          Round(Y + Line.Metrics.Top),
                          Round(Frag.Width),
                          Round(Line.Metrics.Height),
                          Style.BackgroundColor.R / 255.0,
                          Style.BackgroundColor.G / 255.0,
                          Style.BackgroundColor.B / 255.0,
                          Style.BackgroundColor.A / 255.0);
        end;
      end;
    end;
  end;

  // Pass 2: Text Glyphs
  for LineIdx := 0 to AParagraph.LineCount - 1 do
  begin
    Line := AParagraph.GetLine(LineIdx);
    for FragIdx := 0 to High(Line.Fragments) do
    begin
      Frag := Line.Fragments[FragIdx];
      if Frag.IsPlaceholder or (Frag.Text = '') then Continue;

      if (Frag.StyleIndex >= 0) and (Frag.StyleIndex < SpanCount) then
        Style := AParagraph.GetSpan(Frag.StyleIndex).Style
      else
        Style := AParagraph.ParagraphStyle.DefaultStyle;

      Font := Frag.ResolvedFont;
      if not Assigned(Font) then Font := FloriaGetSystemFont();

      R := Style.Color.R / 255.0;
      G := Style.Color.G / 255.0;
      B := Style.Color.B / 255.0;

      DrawX := X + Frag.Left;
      DrawY := Y + Line.Metrics.Baseline - Font.Ascent + Style.BaselineOffset;

      Canvas.DrawText(DrawX, DrawY, Frag.Text, Font, R, G, B);
    end;
  end;

  // Pass 3: Text Decorations (Underline, Overline, LineThrough)
  for LineIdx := 0 to AParagraph.LineCount - 1 do
  begin
    Line := AParagraph.GetLine(LineIdx);
    for FragIdx := 0 to High(Line.Fragments) do
    begin
      Frag := Line.Fragments[FragIdx];
      if Frag.IsPlaceholder or (Frag.Text = '') then Continue;

      if (Frag.StyleIndex >= 0) and (Frag.StyleIndex < SpanCount) then
        Style := AParagraph.GetSpan(Frag.StyleIndex).Style
      else
        Style := AParagraph.ParagraphStyle.DefaultStyle;

      if Style.Decorations = [] then Continue;

      Font := Frag.ResolvedFont;
      if not Assigned(Font) then Font := FloriaGetSystemFont();

      DecThick := Style.DecorationThickness;
      if DecThick <= 0 then DecThick := Max(1.0, Font.Size * 0.08);

      R := Style.DecorationColor.R / 255.0;
      G := Style.DecorationColor.G / 255.0;
      B := Style.DecorationColor.B / 255.0;

      // Underline
      if ftdUnderline in Style.Decorations then
      begin
        DecY := Y + Line.Metrics.Baseline + Max(1.0, Font.Descent * 0.25);
        Canvas.DrawLine(X + Frag.Left, DecY, X + Frag.Left + Frag.Width, DecY, DecThick, R, G, B);
      end;

      // LineThrough (strikethrough)
      if ftdLineThrough in Style.Decorations then
      begin
        DecY := Y + Line.Metrics.Baseline - (Font.Ascent * 0.35);
        Canvas.DrawLine(X + Frag.Left, DecY, X + Frag.Left + Frag.Width, DecY, DecThick, R, G, B);
      end;

      // Overline
      if ftdOverline in Style.Decorations then
      begin
        DecY := Y + Line.Metrics.Baseline - Font.Ascent;
        Canvas.DrawLine(X + Frag.Left, DecY, X + Frag.Left + Frag.Width, DecY, DecThick, R, G, B);
      end;
    end;
  end;
end;

end.
