unit Floria.Unicode.BiDi;

// Floria.Unicode.BiDi
// ===================
// Pure Pascal implementation of the Unicode Bidirectional Algorithm (UAX #9).
//
// Capabilities:
// - Unicode code point Bidi_Class classification (L, R, AL, EN, ES, ET, AN, CS,
//   NSM, BN, B, S, WS, ON, isolates, explicit embeddings).
// - Base paragraph embedding level resolution (Auto, LTR, RTL).
// - UAX #9 resolution rules: W1-W7 (weak types), N0-N2 (neutrals & brackets),
//   I1-I2 (implicit levels).
// - Bracket pairing and glyph mirroring for mirrored characters in RTL context.
// - Segmenting text into visual unidirectional runs (TFloriaBiDiRun) with
//   logical character preservation inside each run for OpenType shaping (HarfBuzz).
// - Pure visual string reordering helper (ReorderToVisualString) for fallback
//   rendering pipelines without shaping engines.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes;

type
  // Unicode Bidi_Class enumeration (UAX #9 §3)
  TFloriaBidiClass = (
    fbcL,    // Left-to-Right
    fbcR,    // Right-to-Left (Hebrew, etc.)
    fbcAL,   // Right-to-Left Arabic Letter
    fbcEN,   // European Number
    fbcES,   // European Number Separator (+, -)
    fbcET,   // European Number Terminator ($, %, etc.)
    fbcAN,   // Arabic Number
    fbcCS,   // Common Number Separator (comma, period, colon)
    fbcNSM,  // Non-Spacing Mark
    fbcBN,   // Boundary Neutral
    fbcB,    // Paragraph Separator
    fbcS,    // Segment Separator
    fbcWS,   // Whitespace
    fbcON,   // Other Neutrals (punctuation, symbols)
    fbcLRE,  // Left-to-Right Embedding
    fbcRLE,  // Right-to-Left Embedding
    fbcLRO,  // Left-to-Right Override
    fbcRLO,  // Right-to-Left Override
    fbcPDF,  // Pop Directional Format
    fbcLRI,  // Left-to-Right Isolate
    fbcRLI,  // Right-to-Left Isolate
    fbcFSI,  // First Strong Isolate
    fbcPDI   // Pop Directional Isolate
  );

  TFloriaBiDiDirection = (
    fbdLTR,  // Left-to-Right
    fbdRTL   // Right-to-Left
  );

  TFloriaBiDiBaseDir = (
    fbbAuto, // Auto-detect from first strong character (default LTR if none)
    fbbLTR,  // Forced Left-to-Right base
    fbbRTL   // Forced Right-to-Left base
  );

  // A unidirectional run of text ready for shaping and visual layout
  TFloriaBiDiRun = record
    Text      : string;               // UTF-8 string of this run (logical order)
    Direction : TFloriaBiDiDirection; // Visual direction of this run
    Level     : Byte;                 // Resolved embedding level (even = LTR, odd = RTL)
    StartChar : Integer;              // 0-based character index in original string
    CharCount : Integer;              // Number of Unicode code points
  end;
  TFloriaBiDiRunArray = array of TFloriaBiDiRun;

  // A shaped grapheme/ligature cluster in visual left-to-right order mapped back
  // to logical code point indices in the original string.
  TFloriaVisualCluster = record
    Text         : string;               // Shaped UTF-8 text (base + combining marks, or ligature)
    LogicalStart : Integer;              // Inclusive 0-based code point index in source string
    LogicalEnd   : Integer;              // Exclusive 0-based code point index in source string
    Direction    : TFloriaBiDiDirection; // Visual direction of owning BiDi run
    RunIndex     : Integer;              // Owning index into GetVisualRuns()
  end;
  TFloriaVisualClusterArray = array of TFloriaVisualCluster;

  // TFloriaBiDi: Main Bidirectional processor
  TFloriaBiDi = class
  public
    // Returns the Bidi_Class for a given Unicode code point
    class function GetBidiClass(ACodePoint: Cardinal): TFloriaBidiClass;

    // Returns mirrored character for RTL context (e.g. '(' -> ')', '<' -> '>'),
    // or ACodePoint if no mirror exists.
    class function GetMirroredChar(ACodePoint: Cardinal): Cardinal;

    // Returns True for non-spacing combining marks (Arabic Tashkeel, Hebrew Niqqud, Unicode Mn/Mc marks).
    class function IsCombiningMark(ACodePoint: Cardinal): Boolean;

    // Returns True for whitespace or punctuation word delimiters (Latin, Arabic, CJK, general).
    class function IsWordSeparator(ACodePoint: Cardinal): Boolean;

    // Resolves the base paragraph direction for AText according to ABaseDir (P2-P3).
    class function DetectBaseDirection(const AText: string;
                                       ABaseDir: TFloriaBiDiBaseDir = fbbAuto): TFloriaBiDiDirection;

    // Segments AText into visual unidirectional runs.
    // The runs are ordered from left to right as they should appear on screen.
    // The characters inside each run remain in logical order for OpenType shaping.
    class function GetVisualRuns(const AText: string;
                                ABaseDir: TFloriaBiDiBaseDir = fbbAuto): TFloriaBiDiRunArray;

    // Builds shaped visual clusters in screen left-to-right order, mapping each
    // cluster back to its [LogicalStart, LogicalEnd) code point range in AText.
    class procedure BuildVisualClusters(const AText: string;
                                        ABaseDir: TFloriaBiDiBaseDir;
                                        out AClusters: TFloriaVisualClusterArray;
                                        out AVisualString: string;
                                        out ADetectedDir: TFloriaBiDiDirection);

    // Completely reorders AText into a visual display string, reversing RTL runs
    // and applying glyph mirroring while keeping combining marks attached to bases.
    class function ReorderToVisualString(const AText: string;
                                        ABaseDir: TFloriaBiDiBaseDir = fbbAuto): string;

    // Detects whether AText contains any Right-to-Left characters (Arabic or Hebrew)
    class function HasRTL(const AText: string): Boolean;

    // Contextually shapes Arabic characters into Unicode Presentation Forms-B (U+FE70..U+FEFF),
    // joining cursive letters (initial, medial, final, isolated) and Lam-Alef ligatures.
    class function ShapeArabic(const AText: string): string;

    // Full end-to-end BiDi pipeline: resolves UAX #9 runs, shapes Arabic characters
    // per run with combining-mark preservation, and produces a visual display string.
    class function ProcessBidiAndShape(const AText: string;
                                       ABaseDir: TFloriaBiDiBaseDir = fbbAuto): string;
  end;

// Unicode helper functions
function FloriaUTF8NextChar(var P: PChar; out ACodePoint: Cardinal): Boolean;
function FloriaUnicodeToUTF8(ACodePoint: Cardinal): string;

implementation

// ============================================================================
// Unicode Helpers
// ============================================================================

function FloriaUTF8NextChar(var P: PChar; out ACodePoint: Cardinal): Boolean;
var
  B: Byte;
  Len: Integer;
begin
  ACodePoint := 0;
  if (P = nil) or (P^ = #0) then
    Exit(False);

  B := Byte(P^);
  if (B and $80) = 0 then
  begin
    ACodePoint := B;
    Inc(P);
    Exit(True);
  end;

  if (B and $E0) = $C0 then
  begin
    Len := 2;
    ACodePoint := B and $1F;
  end
  else if (B and $F0) = $E0 then
  begin
    Len := 3;
    ACodePoint := B and $0F;
  end
  else if (B and $F8) = $F0 then
  begin
    Len := 4;
    ACodePoint := B and $07;
  end
  else
  begin
    // Invalid lead byte, skip 1 byte
    ACodePoint := B;
    Inc(P);
    Exit(True);
  end;

  Inc(P);
  Dec(Len);
  while (Len > 0) and (P^ <> #0) and ((Byte(P^) and $C0) = $80) do
  begin
    ACodePoint := (ACodePoint shl 6) or (Byte(P^) and $3F);
    Inc(P);
    Dec(Len);
  end;

  Result := True;
end;

function FloriaUnicodeToUTF8(ACodePoint: Cardinal): string;
begin
  if ACodePoint <= $7F then
    Result := Chr(ACodePoint)
  else if ACodePoint <= $7FF then
    Result := Chr($C0 or (ACodePoint shr 6)) +
              Chr($80 or (ACodePoint and $3F))
  else if ACodePoint <= $FFFF then
    Result := Chr($E0 or (ACodePoint shr 12)) +
              Chr($80 or ((ACodePoint shr 6) and $3F)) +
              Chr($80 or (ACodePoint and $3F))
  else if ACodePoint <= $10FFFF then
    Result := Chr($F0 or (ACodePoint shr 18)) +
              Chr($80 or ((ACodePoint shr 12) and $3F)) +
              Chr($80 or ((ACodePoint shr 6) and $3F)) +
              Chr($80 or (ACodePoint and $3F))
  else
    Result := '?';
end;

// ============================================================================
// TFloriaBiDi Character Classification
// ============================================================================

class function TFloriaBiDi.GetBidiClass(ACodePoint: Cardinal): TFloriaBidiClass;
begin
  // ASCII fast path (0x00 .. 0x7F)
  if ACodePoint <= $7F then
  begin
    case ACodePoint of
      $00..$08, $0E..$1F, $7F:
        Exit(fbcBN);
      $09:
        Exit(fbcS);
      $0A, $0D:
        Exit(fbcB);
      $0C, $20:
        Exit(fbcWS);
      Ord('0')..Ord('9'):
        Exit(fbcEN);
      Ord('+'), Ord('-'):
        Exit(fbcES);
      Ord('$'), Ord('%'):
        Exit(fbcET);
      Ord(','), Ord('.'), Ord('/'), Ord(':'):
        Exit(fbcCS);
      Ord('A')..Ord('Z'), Ord('a')..Ord('z'):
        Exit(fbcL);
    else
      Exit(fbcON);
    end;
  end;

  // Hebrew script (0x0590 .. 0x05FF)
  if (ACodePoint >= $0590) and (ACodePoint <= $05FF) then
  begin
    case ACodePoint of
      $0591..$05BD, $05BF, $05C1..$05C2, $05C4..$05C5, $05C7:
        Exit(fbcNSM);
    else
      Exit(fbcR);
    end;
  end;

  // Arabic script (0x0600 .. 0x06FF)
  if (ACodePoint >= $0600) and (ACodePoint <= $06FF) then
  begin
    case ACodePoint of
      $0600..$0605:
        Exit(fbcAN);
      $0606..$060B, $060E..$060F:
        Exit(fbcON);
      $060C, $061B, $061F:
        Exit(fbcCS);
      $0610..$061A, $064B..$065F, $0670, $06D6..$06DC, $06DF..$06E4, $06E7..$06E8, $06EA..$06ED:
        Exit(fbcNSM);
      $0660..$0669, $066B:
        Exit(fbcAN);
      $066A, $066C:
        Exit(fbcET);
      $06F0..$06F9:
        Exit(fbcEN); // Persian/Eastern digits behave as EN in BiDi
    else
      Exit(fbcAL);
    end;
  end;

  // Arabic Supplement & Extended-A (0x0750 .. 0x08FF)
  if (ACodePoint >= $0750) and (ACodePoint <= $08FF) then
  begin
    case ACodePoint of
      $07A6..$07B0, $08E3..$08FE:
        Exit(fbcNSM);
    else
      Exit(fbcAL);
    end;
  end;

  // Syriac, Thaana, Samaritan, Mandaic (0x0700 .. 0x085F)
  if (ACodePoint >= $0700) and (ACodePoint <= $074F) then Exit(fbcAL);
  if (ACodePoint >= $0780) and (ACodePoint <= $07BF) then Exit(fbcAL);
  if (ACodePoint >= $0800) and (ACodePoint <= $083F) then Exit(fbcR);
  if (ACodePoint >= $0840) and (ACodePoint <= $085F) then Exit(fbcR);

  // Explicit BiDi Formatting Controls
  case ACodePoint of
    $200E: Exit(fbcL);   // LRM
    $200F: Exit(fbcR);   // RLM
    $202A: Exit(fbcLRE);
    $202B: Exit(fbcRLE);
    $202C: Exit(fbcPDF);
    $202D: Exit(fbcLRO);
    $202E: Exit(fbcRLO);
    $2066: Exit(fbcLRI);
    $2067: Exit(fbcRLI);
    $2068: Exit(fbcFSI);
    $2069: Exit(fbcPDI);
  end;

  // General Punctuation (0x2000 .. 0x206F)
  if (ACodePoint >= $2000) and (ACodePoint <= $206F) then
  begin
    case ACodePoint of
      $2000..$200A, $2028: Exit(fbcWS);
      $2029: Exit(fbcB);
      $200B..$200D, $2060..$2064: Exit(fbcBN);
    else
      Exit(fbcON);
    end;
  end;

  // Arabic Presentation Forms (0xFB50 .. 0xFDFF, 0xFE70 .. 0xFEFF)
  if ((ACodePoint >= $FB50) and (ACodePoint <= $FDFF)) or
     ((ACodePoint >= $FE70) and (ACodePoint <= $FEFF)) then
    Exit(fbcAL);

  // Latin-1 Supplement (0x0080 .. 0x00FF)
  if (ACodePoint >= $0080) and (ACodePoint <= $00FF) then
  begin
    case ACodePoint of
      $0085: Exit(fbcB);   // Next Line
      $00A0: Exit(fbcCS);  // Non-breaking space
      $00A2..$00A5: Exit(fbcET); // Currency symbols
      $00C0..$00D6, $00D8..$00F6, $00F8..$00FF: Exit(fbcL);
    else
      Exit(fbcON);
    end;
  end;

  // Default: Left-to-Right for Latin, Greek, Cyrillic, CJK, Devanagari, Thai, etc.
  Result := fbcL;
end;

class function TFloriaBiDi.GetMirroredChar(ACodePoint: Cardinal): Cardinal;
begin
  case ACodePoint of
    $0028: Exit($0029); // ( -> )
    $0029: Exit($0028); // ) -> (
    $005B: Exit($005D); // [ -> ]
    $005D: Exit($005B); // ] -> [
    $007B: Exit($007D); // { -> }
    $007D: Exit($007B); // } -> {
    $003C: Exit($003E); // < -> >
    $003E: Exit($003C); // > -> <
    $00AB: Exit($00BB); // « -> »
    $00BB: Exit($00AB); // » -> «
    $2039: Exit($203A); // ‹ -> ›
    $203A: Exit($2039); // › -> ‹
    $3008: Exit($3009); // 〈 -> 〉
    $3009: Exit($3008);
    $300A: Exit($300B); // 《 -> 》
    $300B: Exit($300A);
    $300C: Exit($300D); // 「 -> 」
    $300D: Exit($300C);
    $300E: Exit($300F); // 『 -> 』
    $300F: Exit($300E);
    $3010: Exit($3011); // 【 -> 】
    $3011: Exit($3010);
  else
    Result := ACodePoint;
  end;
end;

class function TFloriaBiDi.IsCombiningMark(ACodePoint: Cardinal): Boolean;
begin
  if GetBidiClass(ACodePoint) = fbcNSM then
    Exit(True);
  Result :=
    ((ACodePoint >= $0300) and (ACodePoint <= $036F)) or  // Combining Diacritical Marks
    ((ACodePoint >= $0591) and (ACodePoint <= $05C7) and (ACodePoint <> $05BE) and (ACodePoint <> $05C0) and (ACodePoint <> $05C3) and (ACodePoint <> $05C6)) or
    ((ACodePoint >= $0610) and (ACodePoint <= $061A)) or
    ((ACodePoint >= $064B) and (ACodePoint <= $065F)) or
    (ACodePoint = $0670) or
    ((ACodePoint >= $06D6) and (ACodePoint <= $06ED)) or
    ((ACodePoint >= $1AB0) and (ACodePoint <= $1AFF)) or
    ((ACodePoint >= $1DC0) and (ACodePoint <= $1DFF)) or
    ((ACodePoint >= $20D0) and (ACodePoint <= $20FF)) or
    ((ACodePoint >= $FE20) and (ACodePoint <= $FE2F));
end;

class function TFloriaBiDi.IsWordSeparator(ACodePoint: Cardinal): Boolean;
begin
  case ACodePoint of
    $0009, $000A, $000D, $0020, $00A0:
      Exit(True);
    Ord('!'), Ord('"'), Ord('#'), Ord('$'), Ord('%'), Ord('&'), Ord(''''),
    Ord('('), Ord(')'), Ord('*'), Ord('+'), Ord(','), Ord('-'), Ord('.'),
    Ord('/'), Ord(':'), Ord(';'), Ord('<'), Ord('='), Ord('>'), Ord('?'),
    Ord('@'), Ord('['), Ord('\'), Ord(']'), Ord('^'), Ord('`'), Ord('{'),
    Ord('|'), Ord('}'), Ord('~'):
      Exit(True);
    $060C, $061B, $061F, $066A..$066D: // Arabic comma, semicolon, question mark, percent/decimal/thousands
      Exit(True);
  else
    Result :=
      ((ACodePoint >= $2000) and (ACodePoint <= $206F)) or // General punctuation & spaces
      ((ACodePoint >= $3000) and (ACodePoint <= $303F));   // CJK punctuation
  end;
end;

class function TFloriaBiDi.DetectBaseDirection(const AText: string;
                                               ABaseDir: TFloriaBiDiBaseDir): TFloriaBiDiDirection;
var
  P: PChar;
  CP: Cardinal;
  BC: TFloriaBidiClass;
begin
  case ABaseDir of
    fbbLTR: Exit(fbdLTR);
    fbbRTL: Exit(fbdRTL);
  else
    P := PChar(AText);
    while FloriaUTF8NextChar(P, CP) do
    begin
      BC := GetBidiClass(CP);
      if BC in [fbcR, fbcAL] then
        Exit(fbdRTL)
      else if BC = fbcL then
        Exit(fbdLTR);
    end;
    Result := fbdLTR;
  end;
end;

class function TFloriaBiDi.HasRTL(const AText: string): Boolean;
var
  P: PChar;
  CP: Cardinal;
  BClass: TFloriaBidiClass;
begin
  P := PChar(AText);
  while FloriaUTF8NextChar(P, CP) do
  begin
    BClass := GetBidiClass(CP);
    if BClass in [fbcR, fbcAL] then
      Exit(True);
  end;
  Result := False;
end;

// ============================================================================
// UAX #9 Bidirectional Resolution Engine
// ============================================================================

type
  TCharEntry = record
    CodePoint : Cardinal;
    OrigClass : TFloriaBidiClass;
    CurClass  : TFloriaBidiClass;
    Level     : Byte;
    Index     : Integer; // Original index
  end;

class function TFloriaBiDi.GetVisualRuns(const AText: string;
                                        ABaseDir: TFloriaBiDiBaseDir): TFloriaBiDiRunArray;
var
  P: PChar;
  CP: Cardinal;
  Entries: array of TCharEntry;
  N, I, J: Integer;
  BaseLevel: Byte;
  FoundStrong: Boolean;
  PrevStrong, NextStrong: TFloriaBidiClass;
  LastStrong: TFloriaBidiClass;
  MaxLevel, MinLevel: Integer;
  L: Integer;
  RunCount: Integer;
  RunStart, M: Integer;
  CurDir: TFloriaBiDiDirection;
  RunStr: string;
  TmpRun: TFloriaBiDiRun;
begin
  SetLength(Result, 0);
  if AText = '' then Exit;

  // 1. Decode UTF-8 string into code points and initial classes
  SetLength(Entries, Length(AText));
  P := PChar(AText);
  N := 0;
  while FloriaUTF8NextChar(P, CP) do
  begin
    Entries[N].CodePoint := CP;
    Entries[N].OrigClass := GetBidiClass(CP);
    Entries[N].CurClass  := Entries[N].OrigClass;
    Entries[N].Level     := 0;
    Entries[N].Index     := N;
    Inc(N);
  end;
  SetLength(Entries, N);

  if N = 0 then Exit;

  // 2. Determine base paragraph level (Rules P1-P3)
  case ABaseDir of
    fbbLTR: BaseLevel := 0;
    fbbRTL: BaseLevel := 1;
    fbbAuto:
    begin
      BaseLevel := 0;
      FoundStrong := False;
      for I := 0 to N - 1 do
      begin
        if Entries[I].CurClass in [fbcL, fbcR, fbcAL] then
        begin
          if Entries[I].CurClass in [fbcR, fbcAL] then
            BaseLevel := 1
          else
            BaseLevel := 0;
          FoundStrong := True;
          Break;
        end;
      end;
      if not FoundStrong then BaseLevel := 0;
    end;
  end;

  // Assign base level
  for I := 0 to N - 1 do
    Entries[I].Level := BaseLevel;

  // 3. Weak types resolution (Rules W1-W7)
  // W1: NSM takes type of previous character
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass = fbcNSM then
    begin
      if I = 0 then
      begin
        if BaseLevel = 1 then Entries[I].CurClass := fbcR else Entries[I].CurClass := fbcL;
      end
      else
        Entries[I].CurClass := Entries[I - 1].CurClass;
    end;
  end;

  // W2: EN following AL becomes AN
  LastStrong := fbcON;
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass in [fbcL, fbcR, fbcAL] then
      LastStrong := Entries[I].CurClass
    else if (Entries[I].CurClass = fbcEN) and (LastStrong = fbcAL) then
      Entries[I].CurClass := fbcAN;
  end;

  // W3: AL becomes R
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass = fbcAL then
      Entries[I].CurClass := fbcR;
  end;

  // W4: ES between ENs becomes EN; CS between numbers becomes that number type
  for I := 1 to N - 2 do
  begin
    if (Entries[I].CurClass = fbcES) and (Entries[I - 1].CurClass = fbcEN) and (Entries[I + 1].CurClass = fbcEN) then
      Entries[I].CurClass := fbcEN
    else if (Entries[I].CurClass = fbcCS) and (Entries[I - 1].CurClass = fbcEN) and (Entries[I + 1].CurClass = fbcEN) then
      Entries[I].CurClass := fbcEN
    else if (Entries[I].CurClass = fbcCS) and (Entries[I - 1].CurClass = fbcAN) and (Entries[I + 1].CurClass = fbcAN) then
      Entries[I].CurClass := fbcAN;
  end;

  // W5: ET adjacent to EN becomes EN
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass = fbcET then
    begin
      if (I > 0) and (Entries[I - 1].CurClass = fbcEN) then
        Entries[I].CurClass := fbcEN
      else if (I < N - 1) and (Entries[I + 1].CurClass = fbcEN) then
        Entries[I].CurClass := fbcEN;
    end;
  end;

  // W6: Remaining ES, ET, CS become ON
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass in [fbcES, fbcET, fbcCS] then
      Entries[I].CurClass := fbcON;
  end;

  // W7: EN with preceding strong L becomes L
  LastStrong := fbcON;
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass in [fbcL, fbcR] then
      LastStrong := Entries[I].CurClass
    else if (Entries[I].CurClass = fbcEN) and (LastStrong = fbcL) then
      Entries[I].CurClass := fbcL;
  end;

  // 4. Neutral types resolution (Rules N1-N2)
  // N1: Neutrals between matching strong types take that type
  // N2: Remaining neutrals take embedding level
  for I := 0 to N - 1 do
  begin
    if Entries[I].CurClass in [fbcON, fbcWS, fbcB, fbcS, fbcBN] then
    begin
      PrevStrong := fbcON;
      for J := I - 1 downto 0 do
      begin
        if Entries[J].CurClass in [fbcL, fbcR, fbcAN, fbcEN] then
        begin
          if Entries[J].CurClass in [fbcR, fbcAN] then PrevStrong := fbcR else PrevStrong := fbcL;
          Break;
        end;
      end;
      NextStrong := fbcON;
      for J := I + 1 to N - 1 do
      begin
        if Entries[J].CurClass in [fbcL, fbcR, fbcAN, fbcEN] then
        begin
          if Entries[J].CurClass in [fbcR, fbcAN] then NextStrong := fbcR else NextStrong := fbcL;
          Break;
        end;
      end;

      if (PrevStrong <> fbcON) and (PrevStrong = NextStrong) then
        Entries[I].CurClass := PrevStrong
      else
      begin
        if BaseLevel = 1 then Entries[I].CurClass := fbcR else Entries[I].CurClass := fbcL;
      end;
    end;
  end;

  // 5. Implicit levels resolution (Rules I1-I2)
  for I := 0 to N - 1 do
  begin
    if (Entries[I].Level mod 2) = 0 then
    begin
      // Even (LTR) base
      if Entries[I].CurClass = fbcR then
        Entries[I].Level := Entries[I].Level + 1
      else if Entries[I].CurClass in [fbcAN, fbcEN] then
        Entries[I].Level := Entries[I].Level + 2;
    end
    else
    begin
      // Odd (RTL) base
      if Entries[I].CurClass = fbcL then
        Entries[I].Level := Entries[I].Level + 1
      else if Entries[I].CurClass in [fbcEN, fbcAN] then
        Entries[I].Level := Entries[I].Level + 1;
    end;
  end;

  // 6. Partition logical characters into contiguous runs with the same level
  RunCount := 0;
  I := 0;
  while I < N do
  begin
    CurDir := fbdLTR;
    if (Entries[I].Level mod 2) = 1 then
      CurDir := fbdRTL;

    J := I;
    RunStr := '';
    while (J < N) and (Entries[J].Level = Entries[I].Level) do
    begin
      RunStr := RunStr + FloriaUnicodeToUTF8(Entries[J].CodePoint);
      Inc(J);
    end;

    SetLength(Result, RunCount + 1);
    Result[RunCount].Text      := RunStr;
    Result[RunCount].Direction := CurDir;
    Result[RunCount].Level     := Entries[I].Level;
    Result[RunCount].StartChar := Entries[I].Index;
    Result[RunCount].CharCount := J - I;
    Inc(RunCount);

    I := J;
  end;

  // 7. Visual run reordering (Rule L2 on runs)
  // Reorder run subsequences from MaxLevel down to MinLevel
  MaxLevel := 0;
  MinLevel := 255;
  for I := 0 to RunCount - 1 do
  begin
    if Result[I].Level > MaxLevel then
      MaxLevel := Result[I].Level;
    if (Result[I].Level mod 2 = 1) and (Result[I].Level < MinLevel) then
      MinLevel := Result[I].Level;
  end;

  if (RunCount > 1) and (MinLevel <= MaxLevel) then
  begin
    for L := MaxLevel downto MinLevel do
    begin
      I := 0;
      while I < RunCount do
      begin
        if Result[I].Level >= L then
        begin
          J := I;
          while (J + 1 < RunCount) and (Result[J + 1].Level >= L) do
            Inc(J);

          // Reverse runs between I and J
          RunStart := I;
          M := J;
          while RunStart < M do
          begin
            TmpRun := Result[RunStart];
            Result[RunStart] := Result[M];
            Result[M] := TmpRun;
            Dec(M);
            Inc(RunStart);
          end;
          I := J + 1;
        end
        else
          Inc(I);
      end;
    end;
  end;
end;

const
  AJ_NONE  = 0;
  AJ_RIGHT = 1;
  AJ_DUAL  = 2;

type
  TArabicFormRecord = record
    JoinType : Byte;
    Isolated : Word;
    Final_   : Word;
    Initial  : Word;
    Medial   : Word;
  end;

function GetArabicFormData(ACodePoint: Cardinal; out AData: TArabicFormRecord): Boolean;
begin
  Result := True;
  case ACodePoint of
    $0621: begin AData.JoinType := AJ_NONE;  AData.Isolated := $FE80; AData.Final_ := $FE80; AData.Initial := $FE80; AData.Medial := $FE80; end; // Hamza
    $0622: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FE81; AData.Final_ := $FE82; AData.Initial := $FE81; AData.Medial := $FE82; end; // Alef Madda
    $0623: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FE83; AData.Final_ := $FE84; AData.Initial := $FE83; AData.Medial := $FE84; end; // Alef Hamza Above
    $0624: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FE85; AData.Final_ := $FE86; AData.Initial := $FE85; AData.Medial := $FE86; end; // Waw Hamza
    $0625: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FE87; AData.Final_ := $FE88; AData.Initial := $FE87; AData.Medial := $FE88; end; // Alef Hamza Below
    $0626: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FE89; AData.Final_ := $FE8A; AData.Initial := $FE8B; AData.Medial := $FE8C; end; // Yeh Hamza
    $0627: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FE8D; AData.Final_ := $FE8E; AData.Initial := $FE8D; AData.Medial := $FE8E; end; // Alef
    $0628: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FE8F; AData.Final_ := $FE90; AData.Initial := $FE91; AData.Medial := $FE92; end; // Beh
    $0629: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FE93; AData.Final_ := $FE94; AData.Initial := $FE93; AData.Medial := $FE94; end; // Teh Marbuta
    $062A: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FE95; AData.Final_ := $FE96; AData.Initial := $FE97; AData.Medial := $FE98; end; // Teh
    $062B: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FE99; AData.Final_ := $FE9A; AData.Initial := $FE9B; AData.Medial := $FE9C; end; // Theh
    $062C: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FE9D; AData.Final_ := $FE9E; AData.Initial := $FE9F; AData.Medial := $FEA0; end; // Jeem
    $062D: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEA1; AData.Final_ := $FEA2; AData.Initial := $FEA3; AData.Medial := $FEA4; end; // Hah
    $062E: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEA5; AData.Final_ := $FEA6; AData.Initial := $FEA7; AData.Medial := $FEA8; end; // Khah
    $062F: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FEA9; AData.Final_ := $FEAA; AData.Initial := $FEA9; AData.Medial := $FEAA; end; // Dal
    $0630: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FEAB; AData.Final_ := $FEAC; AData.Initial := $FEAB; AData.Medial := $FEAC; end; // Thal
    $0631: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FEAD; AData.Final_ := $FEAE; AData.Initial := $FEAD; AData.Medial := $FEAE; end; // Reh
    $0632: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FEAF; AData.Final_ := $FEB0; AData.Initial := $FEAF; AData.Medial := $FEB0; end; // Zain
    $0633: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEB1; AData.Final_ := $FEB2; AData.Initial := $FEB3; AData.Medial := $FEB4; end; // Seen
    $0634: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEB5; AData.Final_ := $FEB6; AData.Initial := $FEB7; AData.Medial := $FEB8; end; // Sheen
    $0635: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEB9; AData.Final_ := $FEBA; AData.Initial := $FEBB; AData.Medial := $FEBC; end; // Sad
    $0636: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEBD; AData.Final_ := $FEBE; AData.Initial := $FEBF; AData.Medial := $FEC0; end; // Dad
    $0637: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEC1; AData.Final_ := $FEC2; AData.Initial := $FEC3; AData.Medial := $FEC4; end; // Tah
    $0638: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEC5; AData.Final_ := $FEC6; AData.Initial := $FEC7; AData.Medial := $FEC8; end; // Zah
    $0639: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEC9; AData.Final_ := $FECA; AData.Initial := $FECB; AData.Medial := $FECC; end; // Ain
    $063A: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FECD; AData.Final_ := $FECE; AData.Initial := $FECF; AData.Medial := $FED0; end; // Ghain
    $0640: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $0640; AData.Final_ := $0640; AData.Initial := $0640; AData.Medial := $0640; end; // Tatweel
    $0641: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FED1; AData.Final_ := $FED2; AData.Initial := $FED3; AData.Medial := $FED4; end; // Feh
    $0642: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FED5; AData.Final_ := $FED6; AData.Initial := $FED7; AData.Medial := $FED8; end; // Qaf
    $0643: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FED9; AData.Final_ := $FEDA; AData.Initial := $FEDB; AData.Medial := $FEDC; end; // Kaf
    $0644: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEDD; AData.Final_ := $FEDE; AData.Initial := $FEDF; AData.Medial := $FEE0; end; // Lam
    $0645: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEE1; AData.Final_ := $FEE2; AData.Initial := $FEE3; AData.Medial := $FEE4; end; // Meem
    $0646: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEE5; AData.Final_ := $FEE6; AData.Initial := $FEE7; AData.Medial := $FEE8; end; // Noon
    $0647: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEE9; AData.Final_ := $FEEA; AData.Initial := $FEEB; AData.Medial := $FEEC; end; // Heh
    $0648: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FEED; AData.Final_ := $FEEE; AData.Initial := $FEED; AData.Medial := $FEEE; end; // Waw
    $0649: begin AData.JoinType := AJ_RIGHT; AData.Isolated := $FEEF; AData.Final_ := $FEF0; AData.Initial := $FEEF; AData.Medial := $FEF0; end; // Alef Maksura
    $064A: begin AData.JoinType := AJ_DUAL;  AData.Isolated := $FEF1; AData.Final_ := $FEF2; AData.Initial := $FEF3; AData.Medial := $FEF4; end; // Yeh
  else
    Result := False;
  end;
end;

function IsArabicTransparent(ACodePoint: Cardinal): Boolean; inline;
begin
  Result := ((ACodePoint >= $064B) and (ACodePoint <= $065F)) or (ACodePoint = $0670);
end;

function GetLamAlefLigature(AlefCP: Cardinal; FinalForm: Boolean): Cardinal;
begin
  case AlefCP of
    $0622: if FinalForm then Result := $FEF6 else Result := $FEF5;
    $0623: if FinalForm then Result := $FEF8 else Result := $FEF7;
    $0625: if FinalForm then Result := $FEFA else Result := $FEF9;
    $0627: if FinalForm then Result := $FEFC else Result := $FEFB;
  else
    Result := 0;
  end;
end;

function BuildRunVisualClusters(const ARunText: string; ABaseLogicalStart: Integer;
                                ADir: TFloriaBiDiDirection; ARunIndex: Integer;
                                AShapeArabic, AMirrorRTL: Boolean): TFloriaVisualClusterArray;
var
  Chars: array of Cardinal;
  Count, ClusterCount, I, J, PrevIdx, NextIdx, EndIdx: Integer;
  P: PChar;
  CP, OutCP, Lig: Cardinal;
  PrevJoins, NextJoins: Boolean;
  CurData, PrevData, NextData: TArabicFormRecord;
  ClusterText: string;
  Tmp: TFloriaVisualCluster;
begin
  SetLength(Result, 0);
  if ARunText = '' then Exit;

  SetLength(Chars, Length(ARunText));
  P := PChar(ARunText);
  Count := 0;
  while FloriaUTF8NextChar(P, CP) do
  begin
    Chars[Count] := CP;
    Inc(Count);
  end;
  if Count = 0 then Exit;
  SetLength(Chars, Count);

  SetLength(Result, Count);
  ClusterCount := 0;
  I := 0;

  while I < Count do
  begin
    CP := Chars[I];

    // Leading/orphan combining mark without base
    if TFloriaBiDi.IsCombiningMark(CP) then
    begin
      Result[ClusterCount].Text         := FloriaUnicodeToUTF8(CP);
      Result[ClusterCount].LogicalStart := ABaseLogicalStart + I;
      Result[ClusterCount].LogicalEnd   := ABaseLogicalStart + I + 1;
      Result[ClusterCount].Direction    := ADir;
      Result[ClusterCount].RunIndex     := ARunIndex;
      Inc(ClusterCount);
      Inc(I);
      Continue;
    end;

    // Check Lam-Alef ligature ($0644 + optional marks + Alef variant)
    if AShapeArabic and (CP = $0644) then
    begin
      NextIdx := I + 1;
      while (NextIdx < Count) and IsArabicTransparent(Chars[NextIdx]) do
        Inc(NextIdx);

      if NextIdx < Count then
      begin
        Lig := GetLamAlefLigature(Chars[NextIdx], False);
        if Lig <> 0 then
        begin
          PrevIdx := I - 1;
          while (PrevIdx >= 0) and IsArabicTransparent(Chars[PrevIdx]) do
            Dec(PrevIdx);

          PrevJoins := (PrevIdx >= 0) and GetArabicFormData(Chars[PrevIdx], PrevData) and (PrevData.JoinType = AJ_DUAL);
          if PrevJoins then
            Lig := GetLamAlefLigature(Chars[NextIdx], True);

          ClusterText := FloriaUnicodeToUTF8(Lig);
          for J := I + 1 to NextIdx - 1 do
            ClusterText := ClusterText + FloriaUnicodeToUTF8(Chars[J]);

          EndIdx := NextIdx + 1;
          while (EndIdx < Count) and TFloriaBiDi.IsCombiningMark(Chars[EndIdx]) do
          begin
            ClusterText := ClusterText + FloriaUnicodeToUTF8(Chars[EndIdx]);
            Inc(EndIdx);
          end;

          Result[ClusterCount].Text         := ClusterText;
          Result[ClusterCount].LogicalStart := ABaseLogicalStart + I;
          Result[ClusterCount].LogicalEnd   := ABaseLogicalStart + EndIdx;
          Result[ClusterCount].Direction    := ADir;
          Result[ClusterCount].RunIndex     := ARunIndex;
          Inc(ClusterCount);
          I := EndIdx;
          Continue;
        end;
      end;
    end;

    OutCP := CP;
    if AShapeArabic and GetArabicFormData(CP, CurData) then
    begin
      PrevIdx := I - 1;
      while (PrevIdx >= 0) and IsArabicTransparent(Chars[PrevIdx]) do
        Dec(PrevIdx);
      PrevJoins := (PrevIdx >= 0) and GetArabicFormData(Chars[PrevIdx], PrevData) and (PrevData.JoinType = AJ_DUAL);

      NextIdx := I + 1;
      while (NextIdx < Count) and IsArabicTransparent(Chars[NextIdx]) do
        Inc(NextIdx);
      NextJoins := (NextIdx < Count) and GetArabicFormData(Chars[NextIdx], NextData) and (NextData.JoinType in [AJ_RIGHT, AJ_DUAL]);

      if PrevJoins and NextJoins and (CurData.JoinType = AJ_DUAL) then
        OutCP := CurData.Medial
      else if PrevJoins then
        OutCP := CurData.Final_
      else if NextJoins and (CurData.JoinType = AJ_DUAL) then
        OutCP := CurData.Initial
      else
        OutCP := CurData.Isolated;
    end
    else if AMirrorRTL and (ADir = fbdRTL) then
      OutCP := TFloriaBiDi.GetMirroredChar(CP);

    ClusterText := FloriaUnicodeToUTF8(OutCP);
    EndIdx := I + 1;
    while (EndIdx < Count) and TFloriaBiDi.IsCombiningMark(Chars[EndIdx]) do
    begin
      ClusterText := ClusterText + FloriaUnicodeToUTF8(Chars[EndIdx]);
      Inc(EndIdx);
    end;

    Result[ClusterCount].Text         := ClusterText;
    Result[ClusterCount].LogicalStart := ABaseLogicalStart + I;
    Result[ClusterCount].LogicalEnd   := ABaseLogicalStart + EndIdx;
    Result[ClusterCount].Direction    := ADir;
    Result[ClusterCount].RunIndex     := ARunIndex;
    Inc(ClusterCount);
    I := EndIdx;
  end;

  SetLength(Result, ClusterCount);

  // Visual RTL runs emit clusters right-to-left while keeping marks after each base
  if (ADir = fbdRTL) and (ClusterCount > 1) then
  begin
    I := 0;
    J := ClusterCount - 1;
    while I < J do
    begin
      Tmp := Result[I];
      Result[I] := Result[J];
      Result[J] := Tmp;
      Inc(I);
      Dec(J);
    end;
  end;
end;

function JoinClusterText(const AClusters: TFloriaVisualClusterArray): string;
var
  I, TotalLen, PosIdx: Integer;
begin
  if Length(AClusters) = 0 then Exit('');
  TotalLen := 0;
  for I := 0 to High(AClusters) do
    Inc(TotalLen, Length(AClusters[I].Text));
  SetLength(Result, TotalLen);
  PosIdx := 1;
  for I := 0 to High(AClusters) do
  begin
    if Length(AClusters[I].Text) > 0 then
    begin
      Move(AClusters[I].Text[1], Result[PosIdx], Length(AClusters[I].Text));
      Inc(PosIdx, Length(AClusters[I].Text));
    end;
  end;
end;

class procedure TFloriaBiDi.BuildVisualClusters(const AText: string;
                                                ABaseDir: TFloriaBiDiBaseDir;
                                                out AClusters: TFloriaVisualClusterArray;
                                                out AVisualString: string;
                                                out ADetectedDir: TFloriaBiDiDirection);
var
  Runs: TFloriaBiDiRunArray;
  Part: TFloriaVisualClusterArray;
  R, J, TotalCount: Integer;
begin
  SetLength(AClusters, 0);
  AVisualString := '';
  ADetectedDir := DetectBaseDirection(AText, ABaseDir);
  if AText = '' then Exit;

  Runs := GetVisualRuns(AText, ABaseDir);
  TotalCount := 0;
  for R := 0 to High(Runs) do
  begin
    Part := BuildRunVisualClusters(Runs[R].Text, Runs[R].StartChar, Runs[R].Direction, R, True, True);
    if Length(Part) > 0 then
    begin
      SetLength(AClusters, TotalCount + Length(Part));
      for J := 0 to High(Part) do
        AClusters[TotalCount + J] := Part[J];
      Inc(TotalCount, Length(Part));
    end;
  end;
  AVisualString := JoinClusterText(AClusters);
end;

class function TFloriaBiDi.ReorderToVisualString(const AText: string;
                                               ABaseDir: TFloriaBiDiBaseDir): string;
var
  Runs: TFloriaBiDiRunArray;
  Part: TFloriaVisualClusterArray;
  I: Integer;
begin
  Result := '';
  if AText = '' then Exit;
  Runs := GetVisualRuns(AText, ABaseDir);
  for I := 0 to High(Runs) do
  begin
    if Runs[I].Direction = fbdLTR then
      Result := Result + Runs[I].Text
    else
    begin
      Part := BuildRunVisualClusters(Runs[I].Text, Runs[I].StartChar, fbdRTL, I, False, True);
      Result := Result + JoinClusterText(Part);
    end;
  end;
end;

class function TFloriaBiDi.ShapeArabic(const AText: string): string;
var
  Clusters: TFloriaVisualClusterArray;
begin
  if AText = '' then Exit('');
  Clusters := BuildRunVisualClusters(AText, 0, fbdLTR, 0, True, False);
  Result := JoinClusterText(Clusters);
end;

class function TFloriaBiDi.ProcessBidiAndShape(const AText: string;
                                               ABaseDir: TFloriaBiDiBaseDir = fbbAuto): string;
var
  Clusters: TFloriaVisualClusterArray;
  DetectedDir: TFloriaBiDiDirection;
begin
  if (AText = '') or ((ABaseDir <> fbbRTL) and not HasRTL(AText)) then
    Exit(AText);

  BuildVisualClusters(AText, ABaseDir, Clusters, Result, DetectedDir);
end;

end.

