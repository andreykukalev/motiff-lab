using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The harmony scheme (v1.19 «Схема гармонии», <see cref="HarmonyMap"/>): nodes in three zones, steps, the moves heard again
/// with their hand and words, «По порядку», a descent, a later same section, an unclear one and a long one cut at a close
/// home; on maps built here, then Für Elise's real answer.
/// </summary>
public class HarmonyMapTests
{
    private const long Bar = 1920;

    private static readonly MusicalKey s_aMinor = new(0, KeyMode.Minor);

    private static readonly Dictionary<string, int> s_roots = new(StringComparer.Ordinal)
    {
        ["C"] = 0,
        ["D"] = 2,
        ["E♭"] = 3,
        ["E"] = 4,
        ["F"] = 5,
        ["F♯"] = 6,
        ["G"] = 7,
        ["G♯"] = 8,
        ["A♭"] = 8,
        ["A"] = 9,
        ["B♭"] = 10,
        ["B"] = 11,
    };

    private static readonly Dictionary<string, ChordQuality> s_qualities = new(StringComparer.Ordinal)
    {
        [""] = ChordQuality.Major,
        ["m"] = ChordQuality.Minor,
        ["7"] = ChordQuality.Dominant7,
        ["maj7"] = ChordQuality.Major7,
        ["dim"] = ChordQuality.Diminished,
        ["dim7"] = ChordQuality.Diminished7,
        ["m7"] = ChordQuality.Minor7,
        ["+"] = ChordQuality.Augmented,
        ["sus4"] = ChordQuality.Suspended4,
    };

    /// <summary>
    /// A map in <paramref name="key"/> whose harmony lane holds a chord a bar from bar 1, "Am", "C/E", "-" for a bar without
    /// one, "?" after a symbol for an unclear one; the form given, a full close at each bar of <paramref name="full"/>.
    /// </summary>
    private static PieceDna Map(MusicalKey key, IReadOnlyList<DnaSection> form, string[] bars, params int[] full) =>
        new PieceDna(1, bars.Length, DnaStatus.Partial, form, DnaStatus.NotYet, [], DnaStatus.Partial,
            [new DnaKey(key, new TickSpan(Tick.Zero, bars.Length * Bar), 1, bars.Length, false)], DnaStatus.Ready, [])
        {
            BarStarts = [.. Enumerable.Range(0, bars.Length + 1).Select(static i => i * Bar)],
            Harmony = [.. bars.Select((symbol, i) => (Symbol: symbol, Bar: i + 1)).Where(static bar => bar.Symbol != "-").Select(bar => Chord(bar.Symbol, bar.Bar, key))],
            Cadences = [.. full.Select(static bar => new DnaCadence(bar, new Tick((bar - 1) * Bar), CloseKind.Full))],
        };

    private static DnaChord Chord(string written, int bar, MusicalKey key)
    {
        string[] parts = written.TrimEnd('?').Split('/');
        string root = s_roots.Keys.Where(name => parts[0].StartsWith(name, StringComparison.Ordinal)).MaxBy(static name => name.Length)!;
        var chord = new ChordLabel(s_roots[root], s_qualities[parts[0][root.Length..]]);
        int bass = parts.Length > 1 ? s_roots[parts[1]] : chord.Root;
        return new DnaChord(bar, new TickSpan(new Tick((bar - 1) * Bar), Bar), chord.Symbol(key, bass), !written.EndsWith('?'))
        {
            Degree = HarmonyAnalyzer.Numeral(chord, key),
            Function = HarmonyAnalyzer.FunctionOf(chord, key),
            Chord = chord,
            Key = key,
            Bass = new Pitch(36 + bass),
        };
    }

    private static DnaSection Section(string id, string label, int first, int last) =>
        new(id, label, new TickSpan(new Tick((first - 1) * Bar), (last - first + 1) * Bar), first, last, []);

    [Fact]
    public void A_section_between_the_tonic_and_the_dominant_has_two_zones_and_one_move_away_and_back()
    {
        PieceDna map = Map(s_aMinor, [Section("section_1", "A", 1, 8)], ["Am", "E", "Am", "E", "Am", "E", "Am", "Am"]);

        HarmonyStretch stretch = Assert.Single(HarmonyMap.Of(map, [], Words.English).Stretches);

        Assert.Equal((StretchKind.Web, "A minor", "section_1", "A"), (stretch.Kind, stretch.Key, stretch.Section, stretch.Label));
        Assert.Equal([("c1", "Am", ChordZone.Home, 5), ("c2", "E", ChordZone.Tension, 3)], stretch.Chords.Select(static chord => (chord.Id, chord.Symbol, chord.Zone, chord.Bars)));
        Assert.Equal(("A minor", "E major"), (stretch.Chords[0].Name, stretch.Chords[1].Name));
        Assert.Equal([("c1", "c2", 3, "m1"), ("c2", "c1", 3, "m1")], stretch.Steps.Select(static step => (step.From, step.To, step.Count, step.Move)));
        Assert.Equal("Section A moves between two chords, Am and E.", stretch.Lead);

        MapMove move = Assert.Single(stretch.Moves);
        Assert.Equal((MoveKind.AwayAndBack, "Away and back", "Am → E → Am · tonic → dominant → tonic"), (move.Kind, move.Name, move.Terms));
        Assert.Equal([[60, 64, 69], [59, 64, 68], [60, 64, 69]], move.Hand);
        Assert.False(move.HandWritten);
        Assert.Equal("E stays under the finger. C goes down to B, A goes down to G♯, and back again.", move.HandWords);
        Assert.Equal("Like this 3 times in section A.", move.Where);
        Assert.Equal([(1, 3), (3, 5), (5, 8)], move.Passages.Select(static passage => (passage.FirstBar, passage.LastBar)));
        Assert.Contains("<mei", move.Mei, StringComparison.Ordinal);

        HarmonyStretch russian = HarmonyMap.Of(map, [], Words.Russian).Stretches[0];
        Assert.Equal("Раздел A ходит между двумя аккордами, Am и E.", russian.Lead);
        Assert.Equal(("Уйти и вернуться", "Am → E → Am · тоника → доминанта → тоника"), (russian.Moves[0].Name, russian.Moves[0].Terms));
        Assert.Equal("Ми остаётся под пальцем. До опускается на си, ля опускается на соль-диез и обратно.", russian.Moves[0].HandWords);
        Assert.Equal("Так 3 раза в разделе A.", russian.Moves[0].Where);
    }

    /// <summary>
    /// Each kind of move on a built map, the path heard twice with two empty bars between: a path that comes back is checked
    /// first, so i–VI–i and I–vi–I go away and back (one note moves, but they return), and only a path that never comes back
    /// by semitones slides.
    /// </summary>
    [Theory]
    [InlineData("Am E Am E Am", "A minor", nameof(MoveKind.AwayAndBack), "Away and back")]
    [InlineData("Am F Am F Am", "A minor", nameof(MoveKind.AwayAndBack), "Away and back")]
    [InlineData("C Am C Am C", "C major", nameof(MoveKind.AwayAndBack), "Away and back")]
    [InlineData("Am C Am C Am", "A minor", nameof(MoveKind.MajorAndBack), "Through the major and back")]
    [InlineData("Am C E Am - - Am C E Am", "A minor", nameof(MoveKind.MajorAndBack), "Through the major and back")]
    [InlineData("C F G C - - C F G C", "C major", nameof(MoveKind.CircleThrough), "A circle through G")]
    [InlineData("C Cm A♭ - - C Cm A♭", "C major", nameof(MoveKind.Slide), "The chord slides one note at a time")]
    [InlineData("Dm G C - - Dm G C", "C major", nameof(MoveKind.Home), "Home")]
    [InlineData("C Am D7 G - - C Am D7 G", "C major", nameof(MoveKind.Plain), "C → Am → D7 → G")]
    public void Each_kind_of_move_is_named_on_a_built_map(string bars, string key, string kind, string name)
    {
        PieceDna map = Map(key == "C major" ? MusicalKey.CMajor : s_aMinor, [], bars.Split(' '));

        MapMove move = HarmonyMap.Of(map, [], Words.English).Stretches[0].Moves[0];

        Assert.Equal((kind, name), (move.Kind.ToString(), move.Name));
    }

    [Fact]
    public void The_forms_of_one_chord_are_one_node_and_a_secondary_dominant_pulls_to_its_chord()
    {
        // C, C/E and Cmaj7 are one node; A7 leads to Dm, so it is aside and pulls to Dm.
        PieceDna map = Map(MusicalKey.CMajor, [], ["C", "C/E", "A7", "Dm", "G", "Cmaj7", "A7", "Dm", "G", "C"]);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.English).Stretches[0];

        MapChord c = stretch.Chords[0];
        Assert.Equal(("C", 4), (c.Symbol, c.Bars));
        Assert.Equal(["C", "C/E", "Cmaj7"], c.Variants);
        Assert.Equal([[60, 64, 67], [64, 67, 72], [60, 64, 67, 71]], c.Voicings);
        MapChord a7 = stretch.Chords.Single(static chord => chord.Symbol == "A7");
        Assert.Equal((ChordZone.Aside, "Dm", "A seven"), (a7.Zone, a7.Pull, a7.Name));
        Assert.Null(stretch.Section);
        Assert.Equal("", stretch.Label);
    }

    /// <summary>
    /// The lead's decision on the 1.19 review: a triad and its own dominant seventh doing the same in the key are one node,
    /// named by the triad (G and G7 «G», E and E7 when both are the dominant); C7 (I7, no function) stays apart from C. The
    /// scheme's alone: the chains the progressions and the returns read keep G7 a chord of its own.
    /// </summary>
    [Fact]
    public void A_triad_and_its_dominant_seventh_doing_the_same_are_one_node_on_the_scheme_alone()
    {
        PieceDna map = Map(MusicalKey.CMajor, [], ["C", "G7/B", "C", "G", "C", "C7", "F", "G7", "C"]);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.English).Stretches[0];

        Assert.Equal(["C", "G", "C7", "F"], stretch.Chords.Select(static chord => chord.Symbol));
        MapChord g = stretch.Chords[1];
        Assert.Equal((3, "G major", ChordZone.Tension), (g.Bars, g.Name, g.Zone));
        Assert.Equal(["G7/B", "G", "G7"], g.Variants);
        Assert.Equal(["C", "G7", "C", "G", "C", "C7", "F", "G7", "C"], ChordProgressions.Chains(map, 1, 9).SelectMany(static chain => chain).Select(static link => link.Chord.Symbol));

        PieceDna minor = Map(s_aMinor, [], ["Am", "E", "Am", "E7", "Am"]);
        Assert.Equal(["Am", "E"], HarmonyMap.Of(minor, [], Words.English).Stretches[0].Chords.Select(static chord => chord.Symbol));
    }

    /// <summary>
    /// Bach's A · 1 in small: C → Am → D7 → G → C turned twice, then Dm → G → C. The move sets out from home (not G → C → Am
    /// → D7, the same round from its dominant), and a move whose steps an earlier one holds is none: «Домой» keeps its own.
    /// </summary>
    [Fact]
    public void Moves_set_out_from_home_and_never_share_a_step()
    {
        PieceDna map = Map(MusicalKey.CMajor, [], ["C", "Dm", "G", "C", "Am", "D7", "G", "C", "Am", "D7", "G", "Dm", "G", "C"]);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.English).Stretches[0];

        Assert.Equal(["C → Am → D7 → G", "Home"], stretch.Moves.Select(static move => move.Name));
        Assert.All(stretch.Moves, move => Assert.All(
            Enumerable.Range(1, move.Chords.Count - 1),
            i => Assert.Equal(move.Id, stretch.Steps.Single(step => step.From == move.Chords[i - 1] && step.To == move.Chords[i]).Move)));
    }

    /// <summary>A chord's name reads as a musician says it: «септаккорд от ми», not «ми, септаккорд».</summary>
    [Fact]
    public void A_chords_name_reads_as_a_musician_says_it()
    {
        PieceDna map = Map(s_aMinor, [], ["E7", "G♯dim7", "Bdim", "C+", "Gsus4", "Am"]);

        Assert.Equal(
            ["септаккорд от ми", "уменьшённый септаккорд от соль-диез", "уменьшённое трезвучие от си", "увеличенное трезвучие от до", "соль с квартой (sus4)", "ля минор"],
            HarmonyMap.Of(map, [], Words.Russian).Stretches[0].Chords.Select(static chord => chord.Name));
        Assert.Equal(
            ["E seven", "G♯ diminished seventh", "B diminished", "C augmented", "G with a fourth (sus4)", "A minor"],
            HarmonyMap.Of(map, [], Words.English).Stretches[0].Chords.Select(static chord => chord.Name));
    }

    [Fact]
    public void A_circle_through_the_dominant_is_named_by_its_note_and_said_in_the_lead()
    {
        PieceDna map = Map(MusicalKey.CMajor, [Section("section_1", "A", 1, 10)], ["C", "F", "G", "C", "F", "G", "C", "F", "G", "C"]);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.Russian).Stretches[0];

        MapMove move = Assert.Single(stretch.Moves);
        Assert.Equal((MoveKind.CircleThrough, "Круг через соль"), (move.Kind, move.Name));
        Assert.Equal("Раздел A 3 раза проходит круг через соль.", stretch.Lead);
        Assert.Equal("Section A goes round a circle through G 3 times.", HarmonyMap.Of(map, [], Words.English).Stretches[0].Lead);
    }

    [Fact]
    public void A_later_section_with_the_same_letter_shows_the_first_ones_scheme_with_its_own_bars()
    {
        DnaSection[] form = [Section("section_1", "A", 1, 4), Section("section_2", "B", 5, 8), Section("section_3", "A", 9, 12)];
        PieceDna map = Map(s_aMinor, form, ["Am", "E", "Am", "E", "C", "G", "C", "G", "Am", "E", "Am", "Am"]);

        IReadOnlyList<HarmonyStretch> stretches = HarmonyMap.Of(map, [], Words.English).Stretches;

        Assert.Equal([("h1", null), ("h2", null), ("h3", "h1")], stretches.Select(static stretch => (stretch.Id, stretch.SameAs)));
        Assert.Empty(stretches[2].Chords);
        Assert.Empty(stretches[2].Moves);
        Assert.Equal(["c1", "c2", "c1", "c1"], stretches[2].Order.Select(static bar => bar.Chord));
        Assert.Equal("Like this 3 times in section A.", stretches[0].Moves[0].Where);
    }

    [Fact]
    public void A_later_section_with_a_chord_the_first_scheme_lacks_draws_its_own()
    {
        // The second A brings F, which the first A never plays: sharing would write its F as a bar without a chord.
        DnaSection[] form = [Section("section_1", "A", 1, 4), Section("section_2", "A", 5, 8)];
        PieceDna map = Map(s_aMinor, form, ["Am", "E", "Am", "E", "Am", "F", "Am", "E"]);

        IReadOnlyList<HarmonyStretch> stretches = HarmonyMap.Of(map, [], Words.English).Stretches;

        Assert.Equal([null, null], stretches.Select(static stretch => stretch.SameAs));
        Assert.Equal(["c1", "c2", "c1", "c3"], stretches[1].Order.Select(static bar => bar.Chord));
    }

    [Fact]
    public void A_later_section_shares_the_scheme_of_the_first_of_its_letter_that_is_not_unclear()
    {
        DnaSection[] form = [Section("section_1", "A", 1, 4), Section("section_2", "A", 5, 8), Section("section_3", "A", 9, 12)];
        PieceDna map = Map(s_aMinor, form, ["Am", "E?", "Am?", "E?", "Am", "E", "Am", "E", "Am", "E", "Am", "Am"]);

        IReadOnlyList<HarmonyStretch> stretches = HarmonyMap.Of(map, [], Words.English).Stretches;

        Assert.Equal([(StretchKind.Unclear, null), (StretchKind.Web, null), (StretchKind.Web, "h2")], stretches.Select(static stretch => (stretch.Kind, stretch.SameAs)));
    }

    [Fact]
    public void Bars_in_order_name_their_node_and_say_where_a_chord_is_unsure_or_missing_and_where_a_close_falls()
    {
        PieceDna map = Map(s_aMinor, [], ["-", "Am", "E?", "Am", "E", "Am"], 6);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.English).Stretches[0];

        Assert.Equal(
            [(1, null, false, null), (2, "c1", false, null), (3, null, true, null), (4, "c1", false, null), (5, "c2", false, null), (6, "c1", false, (CloseKind?)CloseKind.Full)],
            stretch.Order.Select(static bar => (bar.Bar, bar.Chord, bar.Unsure, bar.Close)));
    }

    [Fact]
    public void A_stretch_whose_chords_hardly_come_back_is_a_descent_of_beads_at_their_bass()
    {
        PieceDna map = Map(s_aMinor, [Section("section_1", "A", 1, 6)], ["Am", "G", "F", "E?", "Dm", "E"]);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.English).Stretches[0];

        Assert.Equal(StretchKind.Descent, stretch.Kind);
        Assert.Equal([("Am", 45, false), ("G", 43, false), ("F", 41, false), (null, 40, true), ("Dm", 38, false), ("E", 40, false)], stretch.Descent.Select(static bead => (bead.Symbol, bead.Low, bead.Unsure)));
        Assert.Equal([0L, Bar, 2 * Bar, 3 * Bar, 4 * Bar, 5 * Bar], stretch.Descent.Select(static bead => bead.At));
        Assert.Equal("Section A slides down chord by chord and hardly comes back.", stretch.Lead);
    }

    [Fact]
    public void A_stretch_with_more_than_half_its_bars_unsure_has_no_scheme_only_its_line()
    {
        PieceDna map = Map(s_aMinor, [Section("section_1", "A", 1, 6)], ["Am", "E", "Am?", "E?", "Am?", "E?"]);

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.Russian).Stretches[0];

        Assert.Equal((StretchKind.Unclear, "Аккорды раздела A найдены неуверенно."), (stretch.Kind, stretch.Lead));
        Assert.Empty(stretch.Steps);
        Assert.Empty(stretch.Moves);
        // Its clear chords stay nodes, so no clear bar reads as a melody alone.
        Assert.Equal(["Am", "E"], stretch.Chords.Select(static chord => chord.Symbol));
        Assert.Equal([("c1", false), ("c2", false), (null, true), (null, true), (null, true), (null, true)], stretch.Order.Select(static bar => (bar.Chord, bar.Unsure)));
        Assert.Equal(DnaStatus.Partial, HarmonyMap.Of(map, [], Words.Russian).Status);
    }

    [Fact]
    public void Bars_of_a_melody_alone_do_not_make_a_stretch_unclear()
    {
        // Four bars of the melody alone, then three clear chords: nothing is unsure, so the scheme is drawn.
        PieceDna map = Map(s_aMinor, [Section("section_1", "A", 1, 7)], ["-", "-", "-", "-", "Am", "E", "Am"]);

        Assert.Equal(StretchKind.Web, HarmonyMap.Of(map, [], Words.English).Stretches[0].Kind);
    }

    [Fact]
    public void A_stretch_says_the_key_at_its_start_and_each_chord_stands_in_its_own_bars_key()
    {
        // A minor for four bars, then C major: the stretch is «A minor», and C, the tonic of its own bars, is home.
        PieceDna map = Map(s_aMinor, [Section("section_1", "A", 1, 8)], ["Am", "E", "Am", "E", "C", "G", "C", "G"]) with
        {
            Keys = [new DnaKey(s_aMinor, new TickSpan(Tick.Zero, 4 * Bar), 1, 4, false), new DnaKey(MusicalKey.CMajor, new TickSpan(new Tick(4 * Bar), 4 * Bar), 5, 8, false)],
        };
        map = map with { Harmony = [.. map.Harmony.Select(chord => chord.Bar <= 4 ? chord : Chord(chord.Symbol, chord.Bar, MusicalKey.CMajor))] };

        HarmonyStretch stretch = HarmonyMap.Of(map, [], Words.English).Stretches[0];

        Assert.Equal("A minor", stretch.Key);
        Assert.Equal([("Am", ChordZone.Home), ("E", ChordZone.Tension), ("C", ChordZone.Home), ("G", ChordZone.Tension)], stretch.Chords.Select(static chord => (chord.Symbol, chord.Zone)));
        Assert.All(stretch.Chords, static chord => Assert.Null(chord.Pull)); // G is C major's own dominant, no pull
    }

    [Fact]
    public void A_long_section_with_many_chords_is_cut_at_its_close_home()
    {
        // 18 bars, nine chords; the C of bar 9 after G closes home, with eight bars or more on each side.
        string[] bars = ["C", "Dm", "Em", "F", "Am", "D7", "E", "G", "C", "F", "Dm", "B♭", "Am", "Dm", "G", "C", "F", "C"];
        PieceDna map = Map(MusicalKey.CMajor, [Section("section_1", "A", 1, 18)], bars);

        IReadOnlyList<HarmonyStretch> stretches = HarmonyMap.Of(map, [], Words.English).Stretches;

        Assert.Equal([("A · 1", 1, 9), ("A · 2", 10, 18)], stretches.Select(static stretch => (stretch.Label, stretch.FirstBar, stretch.LastBar)));
        Assert.Equal([0L, 9 * Bar], stretches.Select(static stretch => stretch.Span.Onset.Value));
        Assert.All(stretches, static stretch => Assert.Equal("section_1", stretch.Section));
    }

    [Fact]
    public void A_tonic_after_an_unsure_dominant_is_no_close_home_to_cut_at()
    {
        // As above, but the G of bar 8 is unsure: the C after it closes nothing that was heard surely.
        string[] bars = ["C", "Dm", "Em", "F", "Am", "D7", "E", "G?", "C", "F", "Dm", "B♭", "Am", "Dm", "G", "C", "F", "C"];
        PieceDna map = Map(MusicalKey.CMajor, [Section("section_1", "A", 1, 18)], bars);

        HarmonyStretch stretch = Assert.Single(HarmonyMap.Of(map, [], Words.English).Stretches);

        Assert.Equal(("A", 1, 18), (stretch.Label, stretch.FirstBar, stretch.LastBar));
    }

    [Fact]
    public void The_lead_names_the_relative_major_it_goes_into_unless_it_is_one_of_the_two_chords()
    {
        // F is major itself: «заходит в мажор» would not say which; the visit to C is named.
        PieceDna map = Map(s_aMinor, [Section("section_1", "A", 1, 9)], ["F", "Am", "F", "Am", "F", "Am", "C", "F", "Am"]);
        Assert.Equal("Раздел A ходит между двумя аккордами, F и Am, и один раз заходит в до мажор.", HarmonyMap.Of(map, [], Words.Russian).Stretches[0].Lead);
        Assert.Equal("Section A moves between two chords, F and Am, and goes into C major once.", HarmonyMap.Of(map, [], Words.English).Stretches[0].Lead);

        // Between Am and C itself: no visit to say.
        PieceDna between = Map(s_aMinor, [Section("section_1", "A", 1, 6)], ["Am", "C", "Am", "C", "Am", "C"]);
        Assert.Equal("Раздел A ходит между двумя аккордами, Am и C.", HarmonyMap.Of(between, [], Words.Russian).Stretches[0].Lead);
    }

    [Fact]
    public void A_section_of_many_chords_says_how_many_and_where_home_is()
    {
        // No two chords hold two thirds of it, no circle and no descent: the count and home. A split's number never runs
        // into the count: «Раздел A · 1: 9 аккордов» (Bach's prelude), not «В разделе A · 1 9 аккордов».
        string[] bars = ["C", "F", "Am", "Dm", "C", "F", "Am", "Dm", "C", "Em"];
        PieceDna map = Map(MusicalKey.CMajor, [Section("section_1", "A", 1, 10)], bars);

        Assert.Equal("Раздел A: 5 аккордов, дом — до мажор.", HarmonyMap.Of(map, [], Words.Russian).Stretches[0].Lead);
        Assert.Equal("Section A has 5 chords; home is C major.", HarmonyMap.Of(map, [], Words.English).Stretches[0].Lead);
    }

    [Fact]
    public void The_hands_words_take_each_leaving_note_to_the_nearest_arriving_one_when_the_chords_differ_in_size()
    {
        // G7 in four voices to C in three (Bach's prelude): F falls to E, B rises to C, never «фа поднимается на до».
        PieceDna map = Map(MusicalKey.CMajor, [], ["Dm", "G7", "C", "-", "-", "Dm", "G7", "C"]);

        MapMove move = HarmonyMap.Of(map, [], Words.Russian).Stretches[0].Moves[0];

        Assert.Equal([[62, 65, 69], [62, 65, 67, 71], [64, 67, 72]], move.Hand);
        Assert.Equal("Ля опускается на соль, добавляется си. Потом ре поднимается на ми, фа опускается на ми, си поднимается на до.", move.HandWords);

        // A note with nowhere to go is lifted.
        PieceDna lifted = Map(MusicalKey.CMajor, [], ["C7", "C", "-", "-", "C7", "C"]);
        Assert.Equal("C, E and G stay under the fingers. B♭ is lifted.", HarmonyMap.Of(lifted, [], Words.English).Stretches[0].Moves[0].HandWords);
    }

    [Fact]
    public void Block_chords_of_the_left_hand_are_the_moves_hand_as_written()
    {
        PieceDna map = Map(MusicalKey.CMajor, [], ["C", "G", "C", "G", "C"]);
        int[][] blocks = [[48, 52, 55], [47, 50, 55], [48, 52, 55], [47, 50, 55], [48, 52, 55]];
        Note[] notes = [.. blocks.SelectMany((chord, bar) => chord.Select((pitch, voice) => new Note
        {
            Id = $"n{bar}.{voice}",
            Pitch = new Pitch(pitch),
            Span = new TickSpan(new Tick(bar * Bar), Bar),
            Velocity = 80,
            Track = 0,
            Attribution = Attribution.Imported,
            Hand = new Attributed<Hand>(Hand.Left, Attribution.Imported),
        }))];

        MapMove move = HarmonyMap.Of(map, notes, Words.English).Stretches[0].Moves[0];

        Assert.True(move.HandWritten);
        Assert.Equal([[48, 52, 55], [47, 50, 55], [48, 52, 55]], move.Hand);
        Assert.Equal("G stays under the finger. C goes down to B, E goes down to D, and back again.", move.HandWords);
    }

    [Fact]
    public void A_piece_without_a_form_is_one_stretch_said_as_the_piece()
    {
        PieceDna map = Map(s_aMinor, [], ["Am", "E", "Am", "E", "Am"]);

        HarmonyStretch stretch = Assert.Single(HarmonyMap.Of(map, [], Words.Russian).Stretches);

        Assert.Equal(("h1", null, "", 1, 5), (stretch.Id, stretch.Section, stretch.Label, stretch.FirstBar, stretch.LastBar));
        Assert.Equal("Пьеса ходит между двумя аккордами, Am и E.", stretch.Lead);
        Assert.Equal("Так 2 раза в пьесе.", stretch.Moves[0].Where);
    }

    [Fact]
    public void A_map_without_harmony_has_no_scheme()
    {
        PieceDna map = Map(s_aMinor, [], ["-", "-"]);

        Assert.Equal((DnaStatus.NotYet, 0), (HarmonyMap.Of(map, [], Words.English).Status, HarmonyMap.Of(map, [], Words.English).Stretches.Count));
    }

    /// <summary>Für Elise's answer (the golden holds all of it): section A, C's own scheme and the A sections after them.</summary>
    [Fact]
    public void Fur_elises_scheme_moves_between_am_and_e_and_its_later_a_sections_show_the_first()
    {
        JsonObject ru = HarmonyMapOf("ru");
        JsonArray stretches = ru["stretches"]!.AsArray();
        Assert.Equal("ready", ru["status"]!.GetValue<string>());
        Assert.Equal(["A", "B", "A", "C", "A"], stretches.Select(static stretch => stretch!["label"]!.GetValue<string>()));
        Assert.Equal([null, null, "h1", null, "h1"], stretches.Select(static stretch => stretch!["sameAs"]?.GetValue<string>()));
        JsonObject a = stretches[0]!.AsObject();
        Assert.Equal("Раздел A ходит между двумя аккордами, Am и E, и один раз заходит в до мажор.", a["lead"]!.GetValue<string>());
        Assert.Equal(["home", "tension", "aside"], a["chords"]!.AsArray().Select(static chord => chord!["zone"]!.GetValue<string>()));
        JsonObject move = a["moves"]![0]!.AsObject();
        Assert.Equal(("Уйти и вернуться", "Так 6 раз в разделе A и ещё в C."), (move["name"]!.GetValue<string>(), move["where"]!.GetValue<string>()));
        // Bar 76's diminished seventh is the key's own, G♯°7 over B (E-hmap-14), in tension; not «Bdim7» aside.
        JsonObject dim = stretches[3]!["chords"]!.AsArray().Single(static chord => chord!["degree"]!.GetValue<string>() == "vii°7")!.AsObject();
        Assert.Equal(("G♯dim7", "tension", "dominant"), (dim["symbol"]!.GetValue<string>(), dim["zone"]!.GetValue<string>(), dim["function"]!.GetValue<string>()));
        Assert.Equal("Section A moves between two chords, Am and E, and goes into C major once.", HarmonyMapOf("en")["stretches"]![0]!["lead"]!.GetValue<string>());
        Assert.Equal("Раздел B ходит между двумя аккордами, F и Am, и один раз заходит в до мажор.", stretches[1]!["lead"]!.GetValue<string>());
    }

    /// <summary>
    /// Each node as the app's one chord card takes it (dna's "card", as the Assistant's chord items give a chord,
    /// <c>DigestChord.Of</c>): its root spelled in its key (B♭, not A♯), the Reference's chord type, and its step and
    /// function there in words.
    /// </summary>
    [Fact]
    public void Each_node_carries_the_chord_card_the_app_opens_for_it()
    {
        JsonArray stretches = HarmonyMapOf("ru")["stretches"]!.AsArray();
        Assert.Equal(["5 0 minor i · тоника", "2 0 major V · доминанта", "0 0 major III"], stretches[0]!["chords"]!.AsArray().Select(static chord => Card(chord!)));
        JsonNode bFlat = stretches[3]!["chords"]!.AsArray().Single(static chord => chord!["symbol"]!.GetValue<string>() == "B♭")!;
        Assert.Equal("6 -1 major ♭II", Card(bFlat));
        Assert.Equal("2 0 major V · dominant", Card(HarmonyMapOf("en")["stretches"]![0]!["chords"]![1]!));
    }

    private static string Card(JsonNode chord)
    {
        JsonNode card = chord["card"]!;
        string? role = card["role"]?.GetValue<string>();
        return $"{card["step"]} {card["alter"]} {card["type"]}{(role is null ? "" : " " + role)}";
    }

    private static JsonObject HarmonyMapOf(string language)
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        JsonNode opened = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), $$"""{"language":"{{language}}"}"""))!;
        Facade.FacadePhrases.Mark(facade, opened["piece"]!.GetValue<int>(), Phrased.FurElise);
        return JsonNode.Parse(facade.Call(opened["piece"]!.GetValue<int>(), "dna", "{}"))!["harmonyMap"]!.AsObject();
    }
}