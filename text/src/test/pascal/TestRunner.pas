program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.Text.HarfBuzz.Test,
  Floria.Text.Emoji.Test,
  Floria.Text.Paragraph.Test,
  Floria.Font.Engine.Test;

begin
  Halt(RunAll());
end.
