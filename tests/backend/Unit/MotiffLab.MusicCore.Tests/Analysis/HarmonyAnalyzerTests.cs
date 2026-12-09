using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>Chords and bass where notes sound together (S1-A3, #46): labels with inversion and alternatives, all inferred.</summary>
public class HarmonyAnalyzerTests
{
    private const long Quarter = 480;
    private const long Bar = 4 * Quarter;

    private static readonly MusicalKey s_cMajor = new(0, KeyMode.Major);

    private static Note N(string id, int pitch, long onset, long duration, int track = 0) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = track,
        Attribution = Attribution.Imported,
    };

    /// <summary>C – F/C – G7/B – C in whole-bar block chords under a melody: a plain cadence.</summary>
    public static Note[] Cadence() =>
    [
        N("c1", 48, 0, Bar), N("c2", 55, 0, Bar), N("c3", 64, 0, Bar), N("m1", 72, 0, Bar),
        N("f1", 48, Bar, Bar), N("f2", 57, Bar, Bar), N("f3", 65, Bar, Bar), N("m2", 72, Bar, Bar),
        N("g1", 47, 2 * Bar, Bar), N("g2", 53, 2 * Bar, Bar), N("g3", 55, 2 * Bar, Bar), N("m3", 74, 2 * Bar, Bar),
        N("e1", 48, 3 * Bar, Bar), N("e2", 55, 3 * Bar, Bar), N("e3", 64, 3 * Bar, Bar), N("m4", 72, 3 * Bar, Bar),
    ];

    /// <summary>Whole-bar block chords, one to a bar, each from its pitches.</summary>
    private static Note[] Blocks(params int[][] chords) =>
        [.. chords.SelectMany((pitches, bar) => pitches.Select((pitch, voice) => N($"b{bar + 1}.{voice + 1}", pitch, bar * Bar, Bar)))];

    private static readonly int[] s_c = [48, 52, 55];
    private static readonly int[] s_f = [53, 57, 60];
    private static readonly int[] s_g = [55, 59, 62];

    /// <summary>C over two octaves and a 3rd, 19 semitones; G over two and a half, 31: both open, wider than an octave.</summary>
    private static readonly int[] s_openC = [48, 64, 67];
    private static readonly int[] s_openG = [43, 59, 74];

    private static MotifFact Fact(Note[] notes, string id, string language) =>
        HarmonyAnalyzer.Analyze(notes, MeterMap.Default, All(notes), s_cMajor, Words.For(language)).Facts.Single(fact => fact.Id == id);

    private static MotifSelection All(Note[] notes) => MotifSelector.Select(notes, MeterMap.Default, TickSpan.FromBounds(Tick.Zero, new Tick(notes.Max(note => note.Span.End.Value))), SelectionFilter.All);

    [Fact]
    public void A_cadence_reads_as_its_chords_with_inversions()
    {
        Note[] notes = Cadence();
        IReadOnlyList<ChordSpan> chords = HarmonyAnalyzer.FindChords(notes, MeterMap.Default, All(notes).Span);

        Assert.Equal(["C", "F/C", "G7/B", "C"], chords.Select(chord => chord.Symbol(s_cMajor)));
        Assert.Equal([0, 2, 1, 0], chords.Select(chord => chord.Inversion));
        Assert.Equal([0, Bar, 2 * Bar, 3 * Bar], chords.Select(chord => chord.Span.Onset.Value));
    }

    [Fact]
    public void Fur_elise_opening_reads_as_a_minor_and_e_major()
    {
        ImportedPiece piece = PieceImporter.Import("fur-elise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", "fur-elise-original.musicxml"))).Piece!;
        TickSpan span = TickSpan.FromBounds(piece.Meter.GetBar(1).Span.Onset, piece.Meter.GetBar(8).Span.End);
        MotifSelection selection = MotifSelector.Select(piece.Notes, piece.Meter, span, SelectionFilter.All);
        HarmonyAnalysis harmony = HarmonyAnalyzer.Analyze(piece.Notes, piece.Meter, selection, new MusicalKey(0, KeyMode.Minor));

        MotifFact chords = harmony.Facts.Single(fact => fact.Id == "harmony.chords");
        Assert.Equal(FactLens.Harmony, chords.Lens);
        Assert.Equal("6 chords read from the notes: Am from bar 2, E from bar 3, Am from bar 4, Am from bar 6, E from bar 7, Am from bar 8.", chords.Text);
        Assert.Equal(["Am", "E", "Am", "Am", "E", "Am"], harmony.Chords.Select(chord => chord.Symbol(new MusicalKey(0, KeyMode.Minor))));
        // The bare fifth A–E of bar 8 is Am or A; Asus4 without its fourth is no longer a reading (v1.19, E-hmap-5).
        Assert.Contains("Am from bar 8: A.", chords.Basis, StringComparison.Ordinal);
        Assert.Equal(FactCertainty.Uncertain, chords.Certainty);
        Assert.Equal("The chord changes 4 times in 8 bars: about every 2 bars.", harmony.Facts.Single(fact => fact.Id == "harmony.rhythm").Text);
        Assert.StartsWith("The bass plays 6 notes: A2 E2 A2 A2 E2 A2.", harmony.Facts.Single(fact => fact.Id == "harmony.bass").Text, StringComparison.Ordinal);
        Assert.Contains("Am–E: E", harmony.Facts.Single(fact => fact.Id == "harmony.shared").Text, StringComparison.Ordinal);

        HarmonyAnalysis russian = HarmonyAnalyzer.Analyze(piece.Notes, piece.Meter, selection, new MusicalKey(0, KeyMode.Minor), Words.Russian);
        Assert.Equal(harmony.Facts.Select(fact => fact.Id), russian.Facts.Select(fact => fact.Id));
        Assert.All(russian.Facts, fact => Assert.Matches("[А-Яа-я]", fact.Text));
    }

    /// <summary>
    /// v1.19 plan item 1: where the hands take turns on E and D♯ over the E of bar 13 (Für Elise, bars 14–15) the E lasts
    /// through the turn, no «Emaj7», and bar 16, the melody alone, holds none: a neighbour note is not a chord tone (E-hmap-1).
    /// </summary>
    [Fact]
    public void A_semitone_turned_between_the_hands_is_no_chord_of_its_own()
    {
        ImportedPiece piece = PieceImporter.Import("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"))).Piece!;
        TickSpan span = TickSpan.FromBounds(piece.Meter.GetBar(13).Span.Onset, piece.Meter.GetBar(17).Span.End);

        IReadOnlyList<ChordSpan> chords = HarmonyAnalyzer.FindChords(piece.Notes, piece.Meter, span, new MusicalKey(0, KeyMode.Minor));

        Assert.Equal(["E", "Am"], chords.Select(chord => chord.Chord.Symbol(new MusicalKey(0, KeyMode.Minor))));
        Assert.Equal([13, 17], chords.Select(chord => piece.Meter.BarAt(chord.Span.Onset).Number));
        Assert.Equal(15, piece.Meter.BarAt(new Tick(chords[0].Span.End.Value - 1)).Number);
    }

    /// <summary>
    /// v1.19 plan item 1: a chord is spelled by its letters in the key, root, third, fifth and seventh each on its own
    /// letter, so Für Elise's B♭ is no «A♯» and the bass after the slash is the chord tone it is (E-hmap-2).
    /// </summary>
    [Theory]
    [InlineData(10, ChordQuality.Major, 0, KeyMode.Minor, null, "B♭")] // Für Elise, bar 73
    [InlineData(3, ChordQuality.Major, 0, KeyMode.Minor, 10, "E♭/B♭")] // Für Elise, bar 74
    [InlineData(10, ChordQuality.Major7, 0, KeyMode.Minor, 5, "B♭maj7/F")] // Für Elise, bar 28
    [InlineData(3, ChordQuality.Diminished7, 0, KeyMode.Minor, null, "D♯dim7")] // Für Elise, bar 67
    [InlineData(8, ChordQuality.Minor, 0, KeyMode.Minor, null, "G♯m")]
    [InlineData(5, ChordQuality.Minor, 0, KeyMode.Major, 8, "Fm/A♭")] // a black-key bass on the letter of its chord tone
    [InlineData(0, ChordQuality.Dominant7, 1, KeyMode.Minor, 10, "C7/B♭")] // Chopin, op. 28/4, bar 23
    [InlineData(6, ChordQuality.Diminished, -2, KeyMode.Minor, null, "F♯dim")] // Tchaikovsky, Old French Song, bar 7
    [InlineData(6, ChordQuality.Augmented, 1, KeyMode.Major, null, "F♯+")] // a tone of the key keeps the key's letter
    [InlineData(5, ChordQuality.HalfDiminished7, 1, KeyMode.Minor, null, "Fm7♭5")] // Chopin, op. 28/4, bar 15: a white key stays natural
    [InlineData(1, ChordQuality.Major, 0, KeyMode.Major, null, "D♭")]
    [InlineData(7, ChordQuality.Major, 0, KeyMode.Minor, 6, "G/F♯")] // a bass outside the chord is spelled by the key
    public void A_chord_is_spelled_by_its_letters_in_the_key(int root, ChordQuality quality, int fifths, KeyMode mode, int? bass, string symbol) =>
        Assert.Equal(symbol, new ChordLabel(root, quality).Symbol(new MusicalKey(fifths, mode), bass));

    /// <summary>
    /// v1.19 (E-hmap-14): a diminished seventh is the same four notes on any of its tones, so its root is read in the key,
    /// the leading tone of a step (the tonic's first), not the bass the finder heard: Bach's prelude in C, bar 12, is C♯°7
    /// over G (C♯ E G B♭ as written), bar 14 B°7 over F, bar 23 B°7 over A♭, bar 22 F♯°7 as it was; Für Elise, bar 76,
    /// G♯°7 over B and bar 67 D♯°7 as it was. Any other chord keeps its root.
    /// </summary>
    [Theory]
    [InlineData(7, ChordQuality.Diminished7, 0, KeyMode.Major, "C♯dim7/G")]
    [InlineData(5, ChordQuality.Diminished7, 0, KeyMode.Major, "Bdim7/F")]
    [InlineData(8, ChordQuality.Diminished7, 0, KeyMode.Major, "Bdim7/A♭")]
    [InlineData(6, ChordQuality.Diminished7, 0, KeyMode.Major, "F♯dim7")]
    [InlineData(11, ChordQuality.Diminished7, 0, KeyMode.Minor, "G♯dim7/B")]
    [InlineData(3, ChordQuality.Diminished7, 0, KeyMode.Minor, "D♯dim7")]
    [InlineData(5, ChordQuality.Minor, 0, KeyMode.Major, "Fm")]
    public void A_diminished_seventh_is_rooted_on_a_leading_tone_of_the_key(int root, ChordQuality quality, int fifths, KeyMode mode, string symbol)
    {
        var key = new MusicalKey(fifths, mode);

        Assert.Equal(symbol, HarmonyAnalyzer.RootedIn(new ChordLabel(root, quality), key).Symbol(key, root));
    }

    /// <summary>The leading tone's diminished seventh is the dominant also in a major key, where its seventh is borrowed (B D F A♭ in C).</summary>
    [Fact]
    public void A_major_keys_leading_tone_diminished_seventh_is_a_dominant() =>
        Assert.Equal(HarmonicFunction.Dominant, HarmonyAnalyzer.FunctionOf(new ChordLabel(11, ChordQuality.Diminished7), s_cMajor));

    /// <summary>The step follows the letter the chord is spelled on: Für Elise's E♭ of bar 74 is ♭V in A minor, not ♯IV.</summary>
    [Theory]
    [InlineData(3, ChordQuality.Major, 0, KeyMode.Minor, "♭V")]
    [InlineData(10, ChordQuality.Major, 0, KeyMode.Minor, "♭II")]
    [InlineData(3, ChordQuality.Diminished7, 0, KeyMode.Minor, "♯iv°7")]
    [InlineData(8, ChordQuality.Diminished, 0, KeyMode.Minor, "vii°")]
    [InlineData(6, ChordQuality.Major, 0, KeyMode.Major, "♯IV")]
    [InlineData(1, ChordQuality.Major, 0, KeyMode.Major, "♭II")]
    public void A_chord_s_step_is_counted_by_its_letter(int root, ChordQuality quality, int fifths, KeyMode mode, string numeral) =>
        Assert.Equal(numeral, HarmonyAnalyzer.Numeral(new ChordLabel(root, quality), new MusicalKey(fifths, mode)));

    /// <summary>
    /// v1.19 plan item 1 (E-hmap-5): any two tones of an augmented or a suspended chord belong to a plainer chord, so it is
    /// read only when all its tones sound. Für Elise, bar 26: D over B♭ is B♭, not D+; bar 30: E and A are Am, not Esus4.
    /// </summary>
    [Fact]
    public void An_augmented_or_suspended_chord_is_read_only_when_all_its_tones_sound()
    {
        Note[] sixth = [N("d", 62, 0, Bar), N("b", 70, 0, Bar)];
        Note[] fourth = [N("e", 52, 0, Bar), N("a", 57, 0, Bar), N("e2", 76, 0, Bar)];
        Note[] whole = [N("c", 48, 0, Bar), N("f", 53, 0, Bar), N("g", 55, 0, Bar)];
        MusicalKey aMinor = new(0, KeyMode.Minor);

        Assert.Equal("B♭/D", HarmonyAnalyzer.FindChords(sixth, MeterMap.Default, All(sixth).Span, aMinor).Single().Symbol(aMinor));
        Assert.Equal("Am/E", HarmonyAnalyzer.FindChords(fourth, MeterMap.Default, All(fourth).Span, aMinor).Single().Symbol(aMinor));
        Assert.Equal("Csus4", HarmonyAnalyzer.FindChords(whole, MeterMap.Default, All(whole).Span, s_cMajor).Single().Symbol(s_cMajor));
    }

    /// <summary>
    /// Bach's figure in BWV 846, bar by bar: the bass held for a half bar, the tenor a sixteenth later, three sixteenths
    /// above played twice, and the half bar again; <paramref name="halves"/> gives each half bar's five pitches.
    /// </summary>
    private static Note[] Prelude(params int[][] halves) =>
        [.. halves.SelectMany((pitches, half) =>
        {
            long at = half * (Bar / 2);
            long sixteenth = Quarter / 4;
            return (Note[])[
                N($"h{half}.bass", pitches[0], at, Bar / 2),
                N($"h{half}.tenor", pitches[1], at + sixteenth, (Bar / 2) - sixteenth),
                .. Enumerable.Range(2, 6).Select(step => N($"h{half}.{step}", pitches[2 + ((step - 2) % 3)], at + (step * sixteenth), sixteenth)),
            ];
        })];

    /// <summary>
    /// v1.19 (E-hmap-13): a bar that plays one figure twice is one chord, every tone of its figure a chord tone. Bach's G7/B
    /// shows its seventh only from the second beat: it was G/B, Bdim, G/B, Bdim, all unsure; Am7's G was too short to be sure.
    /// A bar whose halves differ keeps a chord a half.
    /// </summary>
    [Fact]
    public void A_bar_that_plays_one_figure_twice_is_one_chord()
    {
        int[] g7 = [47, 50, 55, 62, 65];
        int[] am7 = [45, 48, 64, 67, 72];
        Note[] repeated = Prelude(g7, g7, am7, am7);
        Note[] changing = Prelude([48, 52, 55, 60, 64], [48, 52, 57, 60, 64]);

        IReadOnlyList<ChordSpan> chords = HarmonyAnalyzer.FindChords(repeated, MeterMap.Default, TickSpan.FromBounds(Tick.Zero, new Tick(2 * Bar)), s_cMajor);
        IReadOnlyList<ChordSpan> halves = HarmonyAnalyzer.FindChords(changing, MeterMap.Default, TickSpan.FromBounds(Tick.Zero, new Tick(Bar)), s_cMajor);

        Assert.Equal(["G7/B", "Am7"], chords.Select(chord => chord.Symbol(s_cMajor)));
        Assert.Equal([0, Bar], chords.Select(chord => chord.Span.Onset.Value));
        Assert.All(chords, chord => Assert.False(chord.IsUncertain));
        Assert.Equal(["C", "Am/C"], halves.Select(chord => chord.Symbol(s_cMajor)));
    }

    /// <summary>Two bars in a row of one figure each on the same chord are that chord held, no change between them (E-hmap-13).</summary>
    [Fact]
    public void Two_bars_of_one_figure_on_the_same_chord_are_one_chord()
    {
        int[] c = [48, 52, 55, 60, 64];
        int[] cHigh = [48, 55, 60, 64, 67];
        Note[] notes = Prelude(c, c, cHigh, cHigh);

        IReadOnlyList<ChordSpan> chords = HarmonyAnalyzer.FindChords(notes, MeterMap.Default, TickSpan.FromBounds(Tick.Zero, new Tick(2 * Bar)), s_cMajor);

        ChordSpan chord = Assert.Single(chords);
        Assert.Equal(("C", 0L, 2 * Bar), (chord.Symbol(s_cMajor), chord.Span.Onset.Value, chord.Span.End.Value));
    }

    [Fact]
    public void A_single_line_has_no_chords()
    {
        Note[] line = [N("a", 60, 0, Quarter), N("b", 64, Quarter, Quarter), N("c", 67, 2 * Quarter, Quarter), N("d", 72, 3 * Quarter, Quarter)];

        Assert.Empty(HarmonyAnalyzer.FindChords(line, MeterMap.Default, All(line).Span, s_cMajor));
        Assert.Empty(HarmonyAnalyzer.Analyze(line, MeterMap.Default, All(line), s_cMajor).Facts);
    }

    [Fact]
    public void Finding_chords_is_deterministic_and_marks_its_facts_inferred_or_uncertain()
    {
        Note[] notes = Cadence();
        HarmonyAnalysis first = HarmonyAnalyzer.Analyze(notes, MeterMap.Default, All(notes), s_cMajor);
        HarmonyAnalysis second = HarmonyAnalyzer.Analyze([.. notes.Reverse()], MeterMap.Default, All(notes), s_cMajor);

        Assert.Equal(first.Facts.Select(fact => fact.Text), second.Facts.Select(fact => fact.Text));
        Assert.All(first.Facts, fact => Assert.Equal(FactLens.Harmony, fact.Lens));
        Assert.All(first.Facts.Where(fact => fact.Id is not ("harmony.voicing" or "harmony.chords" or "harmony.motion")), fact => Assert.Equal(FactCertainty.Inferred, fact.Certainty));

        // G7 over B has a near rival, so the chords fact is uncertain and names it.
        IReadOnlyList<ChordSpan> chords = HarmonyAnalyzer.FindChords(notes, MeterMap.Default, All(notes).Span, s_cMajor);
        Assert.True(chords[0].Confidence >= HarmonyAnalyzer.ClearConfidence);
        Assert.Equal(FactCertainty.Uncertain, first.Facts.Single(fact => fact.Id == "harmony.chords").Certainty);
        Assert.True(chords[2].Confidence < HarmonyAnalyzer.ClearConfidence);
        Assert.NotEmpty(chords[2].Alternatives);
        Assert.Contains("G7/B from bar 3: ", first.Facts.Single(fact => fact.Id == "harmony.chords").Basis, StringComparison.Ordinal);
    }

    /// <summary>
    /// v1.12 plan item 8: the stream's line counts the open chords in a sentence that agrees with the count: both of two,
    /// all of more, «Все 21 аккорд», and one of two that is.
    /// </summary>
    [Theory]
    [InlineData(2, "en", "Both chords are open, wider than an octave.")]
    [InlineData(2, "ru", "Оба аккорда — в широком расположении, шире октавы.")]
    [InlineData(5, "en", "All 5 chords are open, wider than an octave.")]
    [InlineData(5, "ru", "Все 5 аккордов — в широком расположении, шире октавы.")]
    [InlineData(21, "en", "All 21 chords are open, wider than an octave.")]
    [InlineData(21, "ru", "Все 21 аккорд — в широком расположении, шире октавы.")]
    public void Open_chords_are_counted_in_a_sentence(int count, string language, string brief)
    {
        Note[] notes = Blocks([.. Enumerable.Range(0, count).Select(chord => chord % 2 == 0 ? s_openC : s_openG)]);

        Assert.Equal(brief, Fact(notes, "harmony.voicing", language).Brief);
    }

    [Theory]
    [InlineData("en", "1 of 2 chords is open, wider than an octave.")]
    [InlineData("ru", "1 из 2 аккордов — в широком расположении, шире октавы.")]
    public void Some_open_chords_are_counted_out_of_all(string language, string brief) =>
        Assert.Equal(brief, Fact(Blocks(s_c, s_openG), "harmony.voicing", language).Brief);

    /// <summary>
    /// v1.12 plan item 8: the shared notes in a sentence: at a single change the two chords beside it, at every change, or
    /// at some of them.
    /// </summary>
    [Theory]
    [InlineData("C F", "en", "The chords on either side of the change share notes.")]
    [InlineData("C F", "ru", "У аккордов по обе стороны смены есть общие звуки.")]
    [InlineData("C F C", "en", "Neighbouring chords share notes at every change.")]
    [InlineData("C F C", "ru", "У соседних аккордов есть общие звуки при каждой смене.")]
    [InlineData("C F G", "en", "Neighbouring chords share notes at 1 of 2 changes.")]
    [InlineData("C F G", "ru", "У соседних аккордов есть общие звуки в 1 из 2 смен.")]
    public void Shared_notes_read_as_a_sentence(string chords, string language, string brief)
    {
        // F to G shares no note.
        Note[] notes = Blocks([.. chords.Split(' ').Select(chord => chord switch
        {
            "C" => s_c,
            "F" => s_f,
            _ => s_g,
        })]);

        Assert.Equal(brief, Fact(notes, "harmony.shared", language).Brief);
    }
}