using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The map's «Знакомство» (v1.15 plan item 4): the chords the piece and each section are built on (<see cref="MainChords"/>,
/// lead decision 2: by bars held, clear only, at most six) and the metre lane (<see cref="PieceDna.Meter"/>).
/// </summary>
public class PieceDnaMainChordsTests
{
    private static DnaChord Chord(int bar, string symbol, string degree, HarmonicFunction function, bool clear = true) =>
        new(bar, default, symbol, clear) { Degree = degree, Function = function };

    private static PieceDna Map(int first, int last, params DnaChord[] harmony) =>
        new(first, last, DnaStatus.NotYet, [], DnaStatus.NotYet, [], DnaStatus.NotYet, [], DnaStatus.NotYet, []) { Harmony = harmony };

    private static readonly DnaChord[] s_lane =
    [
        Chord(1, "Am", "i", HarmonicFunction.Tonic),
        Chord(2, "E", "V", HarmonicFunction.Dominant),
        Chord(3, "Am", "i", HarmonicFunction.Tonic),
        Chord(4, "Dm", "iv", HarmonicFunction.Subdominant, clear: false),
        Chord(5, "Dm", "iv", HarmonicFunction.Subdominant, clear: false),
        Chord(6, "Dm", "iv", HarmonicFunction.Subdominant, clear: false),
        Chord(7, "C", "III", HarmonicFunction.None),
        Chord(8, "E", "V", HarmonicFunction.Dominant),
        Chord(9, "Am", "i", HarmonicFunction.Tonic),
    ];

    [Fact]
    public void The_main_chords_are_the_clear_ones_held_longest_with_their_bars_step_and_function()
    {
        IReadOnlyList<MainChord> main = MainChords.Of(Map(1, 9, s_lane), 1, 9);

        // Dm holds three bars but is drawn as uncertain: the map does not name it.
        Assert.Equal(["Am", "E", "C"], main.Select(chord => chord.Symbol));
        Assert.Equal([1, 3, 9], main[0].Bars);
        Assert.Equal(("i", HarmonicFunction.Tonic), (main[0].Degree, main[0].Function));
        Assert.Equal(("V", HarmonicFunction.Dominant), (main[1].Degree, main[1].Function));
        Assert.Equal(HarmonicFunction.None, main[2].Function);

        // A section counts only its own bars: one bar each, so the order they come in.
        Assert.Equal(["C", "E", "Am"], MainChords.Of(Map(1, 9, s_lane), 7, 9).Select(chord => chord.Symbol));
    }

    [Fact]
    public void Held_counts_every_chord_and_breaks_a_tie_by_the_first_bar_for_the_assistants_digest()
    {
        IReadOnlyList<MainChord> held = MainChords.Held(s_lane);

        Assert.Equal([("Am", 3), ("Dm", 3), ("E", 2), ("C", 1)], held.Select(chord => (chord.Symbol, chord.Bars.Count)));
    }

    [Fact]
    public void At_most_six_are_named_and_a_stretch_is_clear_when_half_its_bars_hold_a_clear_chord()
    {
        DnaChord[] many = [.. Enumerable.Range(1, 8).Select(bar => Chord(bar, $"X{bar}", "I", HarmonicFunction.Tonic))];
        Assert.Equal(MainChords.Max, MainChords.Of(Map(1, 8, many), 1, 8).Count);

        PieceDna dna = Map(1, 9, s_lane);
        Assert.True(MainChords.AreClear(dna, 1, 4));   // 3 of 4
        Assert.True(MainChords.AreClear(dna, 2, 5));   // 2 of 4: half
        Assert.False(MainChords.AreClear(dna, 4, 7));  // 1 of 4
        Assert.False(MainChords.AreClear(Map(1, 1), 1, 1));
    }

    [Fact]
    public void Fur_Elise_is_built_on_A_minor_and_E_and_its_opening_section_is_clear()
    {
        ImportedPiece piece = PieceDnaMapTests.FurElise();
        PieceDna dna = PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, null, null, default, PieceDnaMapTests.Structure(piece));

        IReadOnlyList<MainChord> main = MainChords.Of(dna, dna.FirstBar, dna.LastBar);
        Assert.InRange(main.Count, 2, MainChords.Max);
        Assert.Equal(("Am", "i", HarmonicFunction.Tonic), (main[0].Symbol, main[0].Degree, main[0].Function));
        Assert.Contains(main, chord => chord.Symbol == "E" && chord.Function == HarmonicFunction.Dominant);
        Assert.Equal(main.Select(chord => chord.Bars.Count).OrderDescending(), main.Select(chord => chord.Bars.Count));
        Assert.True(MainChords.AreClear(dna, dna.Form[0].FirstBar, dna.Form[0].LastBar));
    }

    [Fact]
    public void The_metre_lane_is_one_span_for_a_piece_in_one_time_with_its_pickup()
    {
        ImportedPiece piece = PieceDnaMapTests.FurElise();
        PieceDna dna = PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, null, null);

        DnaMeter only = Assert.Single(dna.Meter);
        Assert.Equal(("3/8", 0, dna.LastBar), (only.Signature.ToString(), only.FirstBar, only.LastBar));
    }

    [Fact]
    public void The_metre_lane_follows_each_change_and_joins_a_change_to_the_same_time()
    {
        var three = new TimeSignature(3, 4);
        var two = new TimeSignature(2, 4);
        // 3/4 in bars 1–2, 2/4 in bars 3–4, 2/4 again from bar 5 (a repeated signature), 3/4 from bar 6.
        var meter = new MeterMap(
        [
            new MeterChange(Tick.Zero, three),
            new MeterChange(new Tick(2 * three.BarTicks), two),
            new MeterChange(new Tick((2 * three.BarTicks) + (2 * two.BarTicks)), two),
            new MeterChange(new Tick((2 * three.BarTicks) + (3 * two.BarTicks)), three),
        ]);
        Note[] notes = [.. Enumerable.Range(1, 8).Select(bar => new Note
        {
            Id = $"n{bar}",
            Pitch = new Pitch(60 + bar),
            Span = new TickSpan(meter.GetBar(bar).Span.Onset, 240),
            Velocity = 80,
            Track = 0,
            Attribution = Attribution.Imported,
        })];

        PieceDna dna = PieceDna.Build(notes, meter, [], meter.GetBar(8).Span.End, null, null);

        Assert.Equal([("3/4", 1, 2), ("2/4", 3, 5), ("3/4", 6, 8)], dna.Meter.Select(span => (span.Signature.ToString(), span.FirstBar, span.LastBar)));
        Assert.Empty(PieceDna.Build([], meter, [], Tick.Zero, null, null).Meter);
    }
}