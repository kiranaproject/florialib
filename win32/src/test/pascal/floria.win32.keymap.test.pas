unit Floria.Win32.KeyMap.Test;

interface

uses
  SysUtils, blaise.testing,
  Floria.Win32.Types, Floria.Win32.KeyMap, Floria.Win32.Shell, Floria.Win32.Dwm, Floria.Win32.Imm32;

type
  TFloriaWin32Test = class(TTestCase)
  published
    procedure TestUtf8WideRoundTripAsciiAndBmp();
    procedure TestUtf8WideRoundTripSurrogateEmoji();
    procedure TestVirtualKeyToKeySym();
    procedure TestModifierMaskMapping();
    procedure TestConsumeWideCharSurrogatePair();
    procedure TestDecodeLogicalDriveMask();
  end;

implementation

procedure TFloriaWin32Test.TestUtf8WideRoundTripAsciiAndBmp();
var
  w: TWideBuffer;
  s: string;
begin
  s := 'Floria Toolkit 日本語 café';
  w := Utf8ToWideBuffer(s);
  AssertTrue('Wide buffer is NUL terminated', (Length(w) > 1) and (w[Length(w) - 1] = 0));
  AssertEquals('UTF-8 -> UTF-16 -> UTF-8 roundtrip', s, WideBufferToUtf8(w));
  AssertEquals('Empty string encodes to single NUL', 1, Length(Utf8ToWideBuffer('')));
  AssertEquals('Empty wide buffer decodes to empty', '', WideBufferToUtf8(Utf8ToWideBuffer('')));
end;

procedure TFloriaWin32Test.TestUtf8WideRoundTripSurrogateEmoji();
var
  src, back: string;
  w: TWideBuffer;
begin
  // U+1F600 GRINNING FACE = UTF-16 surrogate pair $D83D $DE00
  src := 'Hi ' + CodePointToUtf8($1F600) + '!';
  w := Utf8ToWideBuffer(src);
  AssertEquals('Surrogate high unit', $D83D, Int32(w[3]));
  AssertEquals('Surrogate low unit', $DE00, Int32(w[4]));
  back := WideBufferToUtf8(w);
  AssertEquals('Emoji roundtrip matches', src, back);
end;

procedure TFloriaWin32Test.TestVirtualKeyToKeySym();
begin
  AssertEquals('Lowercase letter', Ord('a'), Int32(Win32VkToKeySym(Ord('A'), False, False)));
  AssertEquals('Shifted uppercase letter', Ord('A'), Int32(Win32VkToKeySym(Ord('A'), True, False)));
  AssertEquals('CapsLock uppercase letter', Ord('A'), Int32(Win32VkToKeySym(Ord('A'), False, True)));
  AssertEquals('CapsLock + Shift lowercase', Ord('a'), Int32(Win32VkToKeySym(Ord('A'), True, True)));
  AssertEquals('Shift + 1 -> !', Ord('!'), Int32(Win32VkToKeySym(Ord('1'), True, False)));
  AssertEquals('Return keysym', FLORIA_KS_RETURN, Int32(Win32VkToKeySym(VK_RETURN, False, False)));
  AssertEquals('BackSpace keysym', FLORIA_KS_BACKSPACE, Int32(Win32VkToKeySym(VK_BACK, False, False)));
  AssertEquals('Escape keysym', FLORIA_KS_ESCAPE, Int32(Win32VkToKeySym(VK_ESCAPE, False, False)));
  AssertEquals('Delete keysym', FLORIA_KS_DELETE, Int32(Win32VkToKeySym(VK_DELETE, False, False)));
  AssertEquals('Left arrow keysym', FLORIA_KS_LEFT, Int32(Win32VkToKeySym(VK_LEFT, False, False)));
  AssertEquals('Right arrow keysym', FLORIA_KS_RIGHT, Int32(Win32VkToKeySym(VK_RIGHT, False, False)));
  AssertEquals('F1 keysym', FLORIA_KS_F1, Int32(Win32VkToKeySym(VK_F1, False, False)));
  AssertEquals('F12 keysym', FLORIA_KS_F1 + 11, Int32(Win32VkToKeySym(VK_F12, False, False)));
end;

procedure TFloriaWin32Test.TestModifierMaskMapping();
var
  mods: UInt32;
begin
  mods := Win32FlagsToModifiers(True, False, True, False, False);
  AssertEquals('Shift + Ctrl mask', FLORIA_MOD_SHIFT or FLORIA_MOD_CONTROL, Int32(mods));
  mods := Win32FlagsToModifiers(False, True, False, True, True);
  AssertEquals('Caps + Alt + Super mask', FLORIA_MOD_CAPSLOCK or FLORIA_MOD_ALT or FLORIA_MOD_SUPER, Int32(mods));
end;

procedure TFloriaWin32Test.TestConsumeWideCharSurrogatePair();
var
  hi: UInt16;
  outUtf8: string;
begin
  hi := 0;
  AssertFalse('Control char ignored', Win32ConsumeWideChar(13, hi, outUtf8));
  AssertTrue('BMP char produced', Win32ConsumeWideChar($3042, hi, outUtf8));
  AssertEquals('Hiragana A', CodePointToUtf8($3042), outUtf8);

  AssertFalse('High surrogate buffered', Win32ConsumeWideChar($D83D, hi, outUtf8));
  AssertEquals('High surrogate stored', $D83D, Int32(hi));
  AssertTrue('Low surrogate completes emoji', Win32ConsumeWideChar($DE00, hi, outUtf8));
  AssertEquals('High surrogate cleared', 0, Int32(hi));
  AssertEquals('Decoded emoji matches', CodePointToUtf8($1F600), outUtf8);
end;

procedure TFloriaWin32Test.TestDecodeLogicalDriveMask();
var
  drives: TWinStringArray;
begin
  // Bit 2 = C:\, Bit 3 = D:\, Bit 25 = Z:\
  drives := Win32DecodeDriveMask((UInt32(1) shl 2) or (UInt32(1) shl 3) or (UInt32(1) shl 25));
  AssertEquals('3 drives decoded', 3, Length(drives));
  AssertEquals('Drive 0 is C:\', 'C:\', drives[0]);
  AssertEquals('Drive 1 is D:\', 'D:\', drives[1]);
  AssertEquals('Drive 2 is Z:\', 'Z:\', drives[2]);

  drives := Win32DecodeDriveMask(0);
  AssertEquals('Empty mask gives 0 drives', 0, Length(drives));

  {$IFDEF WINDOWS}
  drives := Win32GetLogicalDriveList();
  AssertTrue('Windows/Wine reports at least one logical drive', Length(drives) >= 1);
  AssertTrue('System DPI is sensible', Win32GetSystemDpi() >= 48);
  // Exercise advapi32 RegGetValueW and user32 DPI awareness without crashing
  Win32EnablePerMonitorDpiAwareness();
  Win32DetectWindowsDarkMode(False);
  {$ENDIF}
end;

end.
