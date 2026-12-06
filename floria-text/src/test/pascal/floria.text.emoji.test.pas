unit Floria.Text.Emoji.Test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  Floria.Image.Core,
  Floria.Font,
  Floria.Text.Emoji;

type
  TFloriaEmojiTest = class(TTestCase)
  published
    procedure TestEmojiEngineAvailability;
    procedure TestEmojiDetection;
    procedure TestEmojiImageGeneration;
    procedure TestTextMeasurementWithEmoji;
  end;

implementation

procedure TFloriaEmojiTest.TestEmojiEngineAvailability;
var
  engine: TFloriaEmojiEngine;
begin
  engine := FloriaEmojiEngine();
  AssertNotNull('Emoji engine singleton should not be nil', engine);
  if engine.IsAvailable then
    AssertTrue('Emoji font path should not be empty', engine.FontPath <> '');
end;

procedure TFloriaEmojiTest.TestEmojiDetection;
var
  engine: TFloriaEmojiEngine;
begin
  engine := FloriaEmojiEngine();
  // Standard ASCII and navigation arrows should not be emojis
  AssertFalse('ASCII A should not be emoji', engine.HasEmoji(Ord('A')));
  AssertFalse('ASCII space should not be emoji', engine.HasEmoji(Ord(' ')));
  AssertFalse('Triangle arrow ◀ ($25C0) should not be emoji', engine.HasEmoji($25C0));
  AssertFalse('Triangle arrow ▶ ($25B6) should not be emoji', engine.HasEmoji($25B6));

  if engine.IsAvailable then
  begin
    // Supplementary Multilingual Plane emojis
    AssertTrue('Folder emoji 📁 ($1F4C1) should be detected', engine.HasEmoji($1F4C1));
    AssertTrue('Palette emoji 🎨 ($1F3A8) should be detected', engine.HasEmoji($1F3A8));
    AssertTrue('Grinning emoji 😀 ($1F600) should be detected', engine.HasEmoji($1F600));
  end;
end;

procedure TFloriaEmojiTest.TestEmojiImageGeneration;
var
  engine: TFloriaEmojiEngine;
  img1, img2: TFloriaImage;
begin
  engine := FloriaEmojiEngine();
  if not engine.IsAvailable then Exit;

  img1 := engine.GetEmojiImage($1F4C1, 24);
  AssertNotNull('Emoji image for 📁 should be generated', img1);
  AssertEquals('Height should match requested target height', 24, img1.Height);
  AssertTrue('Width should be greater than zero', img1.Width > 0);
  AssertTrue('Pixel buffer should not be nil', img1.PixelBuffer <> nil);
  AssertTrue('Image should be marked as premultiplied', img1.IsPremultiplied);

  // Check caching
  img2 := engine.GetEmojiImage($1F4C1, 24);
  AssertTrue('Subsequent call for same emoji and height should return cached instance', img1 = img2);
end;

procedure TFloriaEmojiTest.TestTextMeasurementWithEmoji;
var
  font: TFloriaFont;
  wTextOnly, wTextWithEmoji: Double;
begin
  font := FloriaGetSystemFont();
  if not Assigned(font) or not font.Loaded then Exit;

  wTextOnly := font.GetTextWidth('Files');
  wTextWithEmoji := font.GetTextWidth('📁 Files');

  if FloriaEmojiEngine().IsAvailable then
    AssertTrue('Text with emoji should be strictly wider than text without emoji', wTextWithEmoji > wTextOnly + 10.0);
end;

initialization
  RegisterTest(TFloriaEmojiTest);

end.
