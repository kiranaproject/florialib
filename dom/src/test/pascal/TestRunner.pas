program TestRunner;


uses
  Classes, SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.XML.Test,
  Floria.CSS.Tokenizer.Test,
  Floria.CSS.Parser.Test,
  Floria.CSS.Values.Test,
  Floria.CSS.Properties.Test,
  Floria.CSS.Selectors.Test,
  Floria.CSS.Cascade.Test,
  Floria.HTML.Test;

var
  Code: Int32;

begin
  Code := RunAll();
  Halt(Code);
end.
