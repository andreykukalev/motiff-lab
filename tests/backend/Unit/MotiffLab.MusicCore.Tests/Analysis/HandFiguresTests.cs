using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// «Из каких кусков» (v1.16, <see cref="HandFigures"/>): what each hand plays, bar by bar, by the figure a musician names,
/// bars with the same figure joined, the chords said as a move only where every bar's chord is clear; never a guess.
/// </summary>
public class HandFiguresTests
{
    private const long Quarter = 480;
    private const long Eighth = 240;
    private const long Bar = 4 * Quarter;

    private static int s_id;

    private static Note N(int pitch, long onset, long duration, Hand? hand, int track = 0) => new()
    {
        Id = $"f{Interlocked.Increment(ref s_id):D5}",
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = track,
        Hand = hand is { } given ? new Attributed<Hand>(given, Attribution.Imported) : null,
        Attribution = Attribution.Imported,
    };

    /// <summary>One hand's bars, each a list of onsets (a note or a chord) evenly spread over the bar of 4/4.</summary>
    private static List<Note> Played(Hand? hand, params int[][][] bars) =>
        [.. bars.SelectMany((bar, b) => bar.SelectMany((chord, i) => chord.Select(pitch => N(pitch, (b * Bar) + (i * Bar / bar.Length), Bar / bar.Length, hand))))];

    private static Figure? Of(Hand hand, params int[][] onsets) => HandFigures.Of(HandLeaps.Struck(Played(hand, onsets)), hand);

    private static MotifFact? Fact(List<Note> notes, Words w, IReadOnlyList<ChordSpan>? chords = null) =>
        HandFigures.Fact(notes, StaffHands.Of(notes), MeterMap.Default, chords ?? [], MusicalKey.CMajor, w);

    [Fact]
    public void Each_figure_is_named_from_the_hands_onsets_in_a_bar()
    {
        Assert.Equal(new Figure(FigureKind.Alberti), Of(Hand.Left, [48], [55], [52], [55], [48], [55], [52], [55]));
        Assert.Equal(new Figure(FigureKind.RootFifth), Of(Hand.Left, [48], [55], [48], [55]));
        Assert.Equal(new Figure(FigureKind.BassChord), Of(Hand.Left, [36], [52, 55, 60], [43], [52, 55, 59]));
        Assert.Equal(new Figure(FigureKind.Chords), Of(Hand.Right, [60, 64, 67], [59, 62, 67]));
        Assert.Equal(new Figure(FigureKind.Octaves), Of(Hand.Left, [36, 48], [38, 50]));
        Assert.Equal(new Figure(FigureKind.OneNote), Of(Hand.Left, [45], [45]));
        Assert.Equal(new Figure(FigureKind.Repeated), Of(Hand.Right, [64], [64], [64], [64]));
        Assert.Equal(new Figure(FigureKind.Held), Of(Hand.Right, [64]));
        Assert.Equal(new Figure(FigureKind.Broken, WorkShape.Up), Of(Hand.Left, [45], [52], [57], [60]));
        Assert.Equal(new Figure(FigureKind.Scale, WorkShape.Down), Of(Hand.Right, [72], [71], [69], [67]));
        Assert.Equal(new Figure(FigureKind.Steps), Of(Hand.Right, [64], [65], [67], [65], [64], [62]));
        Assert.Equal(new Figure(FigureKind.Leaps), Of(Hand.Right, [60], [67], [62], [71], [64], [65]));

        // Single notes and chords mixed, not a bass and a chord in turn: no name, no guess.
        Assert.Null(Of(Hand.Right, [60, 64], [67], [65], [60, 64, 67], [62, 65]));
    }

    /// <summary>One hand's notes in a meter: each bar a list of (onset in eighths from the bar's start, pitches).</summary>
    private static List<Note> InMeter(TimeSignature signature, Hand hand, params (int Eighth, int[] Pitches)[][] bars) =>
        [.. bars.SelectMany((bar, b) => bar.SelectMany(onset => onset.Pitches.Select(pitch => N(pitch, (b * signature.BarTicks) + (onset.Eighth * Eighth), Eighth, hand))))];

    private static Figure? OfBar(TimeSignature signature, Hand hand, params (int Eighth, int[] Pitches)[] onsets)
    {
        var meter = new MeterMap([new MeterChange(Tick.Zero, signature)]);
        return HandFigures.Of(HandLeaps.Struck(InMeter(signature, hand, onsets)), hand, meter.GetBar(1));
    }

    [Fact]
    public void A_bass_note_then_a_chord_twice_in_each_group_of_three_beats_is_the_waltz_bass()
    {
        var waltz = new Figure(FigureKind.Waltz);
        Assert.Equal(waltz, OfBar(new TimeSignature(3, 4), Hand.Left, (0, [36]), (2, [52, 55]), (4, [52, 55])));
        Assert.Equal(waltz, OfBar(new TimeSignature(3, 8), Hand.Left, (0, [36]), (1, [52, 55, 60]), (2, [52, 55, 60])));
        Assert.Equal(waltz, OfBar(new TimeSignature(6, 8), Hand.Left, (0, [36]), (1, [52, 55]), (2, [52, 55]), (3, [43]), (4, [53, 59]), (5, [53, 59])));

        // Not in three, a chord under its bass, or a group off its beat: no name, never a guess.
        Assert.Null(OfBar(new TimeSignature(4, 4), Hand.Left, (0, [36]), (2, [52, 55]), (4, [52, 55])));
        Assert.Null(OfBar(new TimeSignature(3, 4), Hand.Left, (0, [60]), (2, [52, 55]), (4, [52, 55])));
        Assert.Null(OfBar(new TimeSignature(6, 8), Hand.Left, (1, [36]), (2, [52, 55]), (3, [52, 55])));

        // Without the bar, as before 1.17: a bass and a chord in turn or nothing.
        Assert.Null(HandFigures.Of(HandLeaps.Struck(InMeter(new TimeSignature(3, 4), Hand.Left, [(0, [36]), (2, [52, 55]), (4, [52, 55])])), Hand.Left));
    }

    [Fact]
    public void The_waltz_bass_is_said_in_words_with_its_bars()
    {
        var threeFour = new TimeSignature(3, 4);
        List<Note> notes = InMeter(threeFour, Hand.Left, [(0, [36]), (2, [52, 55]), (4, [52, 55])], [(0, [43]), (2, [53, 59]), (4, [53, 59])]);
        var meter = new MeterMap([new MeterChange(Tick.Zero, threeFour)]);

        MotifFact fact = HandFigures.Fact(notes, StaffHands.Of(notes), meter, [], MusicalKey.CMajor, Words.Russian)!;

        Assert.Equal(("Левая: вальсовый бас (бас, потом аккорд дважды)", "такты 1–2"), (fact.Places[0].Label, fact.Places[0].Bars));
        Assert.Equal("Left hand: waltz bass (a bass note, then the chord twice).", HandFigures.Fact(notes, StaffHands.Of(notes), meter, [], MusicalKey.CMajor, Words.English)!.Text);
    }

    [Fact]
    public void Bars_with_the_same_figure_are_one_line_and_no_move_is_said_where_a_bars_chord_is_unclear()
    {
        // Left: open fifths broken up, C and G in bar 1, G and D in bar 2, C and G in bar 3, under a long C, D, C: no third
        // says major or minor, so the chords come out unclear and the line names the figure and no move (Für Elise below has
        // one). Until v1.19 full C and G triads served here, read as a suspended or augmented guess (E-hmap-5).
        List<Note> notes = [.. Played(Hand.Left, [[48], [55], [60], [67]], [[43], [50], [55], [62]], [[48], [55], [60], [67]]), .. Played(Hand.Right, [[72]], [[74]], [[72]])];
        IReadOnlyList<ChordSpan> chords = HarmonyAnalyzer.FindChords(notes, MeterMap.Default, TickSpan.FromBounds(Tick.Zero, new Tick(3 * Bar)), MusicalKey.CMajor);
        Assert.Contains(chords, static chord => chord.IsUncertain);

        MotifFact fact = Fact(notes, Words.Russian, chords)!;
        Assert.Equal((HandFigures.FactId, FactCertainty.Detected), (fact.Id, fact.Certainty));
        Assert.Equal(["Правая: долгая нота", "Левая: разложенный аккорд вверх"], fact.Places.Select(static place => place.Label));
        Assert.Equal(["такты 1–3", "такты 1–3"], fact.Places.Select(static place => place.Bars));
        Assert.Equal("Right hand: a long note; Left hand: broken chord up.", Fact(notes, Words.English, chords)!.Text);
    }

    [Fact]
    public void A_melody_heard_again_a_step_lower_in_the_next_bar_is_a_sequence()
    {
        List<Note> notes = [.. Played(Hand.Right, [[72], [74], [76], [74]], [[70], [72], [74], [72]]), .. Played(Hand.Left, [[48]], [[47]])];
        Assert.Equal("Правая: мелодия по ступеням; дальше тот же рисунок на ступень ниже", Fact(notes, Words.Russian)!.Places[0].Label);
    }

    [Fact]
    public void Both_hands_on_the_same_figure_over_the_same_bars_are_one_line_and_a_hand_apart_joins_its_bars()
    {
        List<Note> octaves = [.. Played(Hand.Right, [[72, 84], [74, 86]]), .. Played(Hand.Left, [[36, 48], [38, 50]])];
        Assert.Equal("Обе руки: октавы", Assert.Single(Fact(octaves, Words.Russian)!.Places).Label);

        // Chords in bars 1 and 3, a scale between: one line «такты 1, 3».
        List<Note> apart = Played(Hand.Left, [[48, 52, 55], [48, 52, 55]], [[48], [50], [52], [53]], [[47, 50, 55], [47, 50, 55]]);
        FactPlace chords = Fact(apart, Words.Russian)!.Places.Single(place => place.Label == "Левая: аккорды целиком");
        Assert.Equal("такты 1, 3", chords.Bars);
    }

    [Fact]
    public void A_both_hands_line_counts_in_each_hands_two_so_the_row_says_four_lines_at_most()
    {
        // Bars 1–3: octaves in both hands; bars 4–5 and 6 two more figures in each hand: five lines, a hand three with the
        // both-hands one, cut to two a hand: the both-hands line and each hand's longer one.
        List<Note> notes =
        [
            .. Played(Hand.Right, [[72, 84], [74, 86]], [[72, 84], [74, 86]], [[72, 84], [74, 86]], [[60, 64, 67], [60, 64, 67]], [[60, 64, 67], [60, 64, 67]], [[64], [64], [64], [64]]),
            .. Played(Hand.Left, [[36, 48], [38, 50]], [[36, 48], [38, 50]], [[36, 48], [38, 50]], [[36], [36]], [[36], [36]], [[48], [55], [52], [55]]),
        ];

        MotifFact fact = Fact(notes, Words.Russian)!;
        Assert.Equal(["Обе руки: октавы", "Правая: аккорды целиком", "Левая: бас одной нотой"], fact.Places.Select(static place => place.Label));
        Assert.Equal(["такты 1–3", "такты 4–5", "такты 4–5"], fact.Places.Select(static place => place.Bars));
    }

    [Fact]
    public void A_hand_two_tracks_share_says_nothing_and_guessed_hands_make_the_fact_inferred()
    {
        List<Note> twoTracks = [.. Played(Hand.Right, [[72], [74], [76], [74]]), .. Played(Hand.Right, [[60], [62], [64], [62]]).Select(static note => note with { Track = 1 })];
        Assert.Null(Fact(twoTracks, Words.Russian));

        List<Note> guessed = [.. Played(null, [[72], [74], [76], [74]]), .. Played(null, [[45], [52], [57], [60]])];
        MotifFact fact = Fact(guessed, Words.Russian)!;
        Assert.Equal(FactCertainty.Inferred, fact.Certainty);
        Assert.EndsWith("Руки определены приложением, проверьте.", fact.Basis);
    }

    [Fact]
    public void Fur_Elises_opening_is_a_melody_by_step_then_a_broken_chord_in_each_hand_over_Am_E_Am()
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        int piece = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), """{"language":"ru"}"""))!["piece"]!.GetValue<int>();
        facade.Call(piece, "select", """{"bars":{"first":1,"last":4}}""");
        JsonNode figures = JsonNode.Parse(facade.Call(piece, "understand", null))!["character"]!.AsArray().Single(fact => fact!["id"]!.GetValue<string>() == HandFigures.FactId)!;

        Assert.Equal(
            [
                ("Правая: мелодия по ступеням", "такт 1"),
                ("Правая: разложенный аккорд вниз и обратно, по аккорду на такт: Am → E → Am", "такты 2–4"),
                ("Левая: разложенный аккорд вверх, по аккорду на такт: Am → E → Am", "такты 2–4"),
            ],
            figures["places"]!.AsArray().Select(static place => (place!["label"]!.GetValue<string>(), place["bars"]!.GetValue<string>())));
    }
}