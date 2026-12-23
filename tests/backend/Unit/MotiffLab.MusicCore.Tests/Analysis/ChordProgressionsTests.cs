using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The harmony's moves (v1.15, <see cref="ChordProgressions"/>; Andrei 2026-12-07 20:54Z: a chord is heard after the one
/// before it): successions of 2–4 clear chords heard again, named in their longest form, and what each section stands on.
/// </summary>
public class ChordProgressionsTests
{
    private const long Bar = 1920;

    private static readonly MusicalKey s_aMinor = new(0, KeyMode.Minor);

    /// <summary>The chord each symbol stands for and the key it is spelt in.</summary>
    private static readonly Dictionary<string, (ChordLabel Chord, MusicalKey Key)> s_chords = new(StringComparer.Ordinal)
    {
        ["C"] = (new ChordLabel(0, ChordQuality.Major), MusicalKey.CMajor),
        ["F"] = (new ChordLabel(5, ChordQuality.Major), MusicalKey.CMajor),
        ["G"] = (new ChordLabel(7, ChordQuality.Major), MusicalKey.CMajor),
        ["Am"] = (new ChordLabel(9, ChordQuality.Minor), s_aMinor),
        ["E"] = (new ChordLabel(4, ChordQuality.Major), s_aMinor),
        ["Emaj7"] = (new ChordLabel(4, ChordQuality.Major7), s_aMinor),
        ["A7"] = (new ChordLabel(9, ChordQuality.Dominant7), new MusicalKey(3, KeyMode.Major)),
        ["D7"] = (new ChordLabel(2, ChordQuality.Dominant7), MusicalKey.CMajor),
        ["Em"] = (new ChordLabel(4, ChordQuality.Minor), new MusicalKey(1, KeyMode.Minor)),
        ["B"] = (new ChordLabel(11, ChordQuality.Major), new MusicalKey(1, KeyMode.Minor)),
    };

    /// <summary>A map whose harmony lane holds a chord a bar from bar 1: "-" for a bar without one, "?" after a symbol for an unclear one.</summary>
    internal static PieceDna Map(IReadOnlyList<DnaSection> form, params string[] bars) =>
        new PieceDna(1, bars.Length, DnaStatus.Partial, form, DnaStatus.NotYet, [], DnaStatus.Partial, [], DnaStatus.Ready, [])
        {
            BarStarts = [.. Enumerable.Range(0, bars.Length + 1).Select(static i => i * Bar)],
            Harmony = [.. bars.Select((chord, i) => (Chord: chord, Bar: i + 1)).Where(static bar => bar.Chord != "-").Select(static bar =>
            {
                string symbol = bar.Chord.TrimEnd('?');
                (ChordLabel chord, MusicalKey key) = s_chords[symbol];
                return new DnaChord(bar.Bar, new TickSpan(new Tick((bar.Bar - 1) * Bar), Bar), symbol, !bar.Chord.EndsWith('?'))
                {
                    Degree = HarmonyAnalyzer.Numeral(chord, key),
                    Function = HarmonyAnalyzer.FunctionOf(chord, key),
                    Chord = chord,
                    Key = key,
                };
            })],
        };

    internal static DnaSection Section(string id, string label, int first, int last) =>
        new(id, label, new TickSpan(new Tick((first - 1) * Bar), (last - first + 1) * Bar), first, last, []);

    [Fact]
    public void Fur_Elise_stands_on_i_V_i_in_its_A_sections_and_names_two_more_moves()
    {
        JsonObject ru = Harmony("ru");
        JsonArray progressions = ru["progressions"]!.AsArray();
        Assert.Equal(
            ["Раздел A стоит на Am → E → Am · T → D → T · 9 раз, ещё в C", "В разделе A: Am → C → G → Am · i → III → VII → i · 3 раза", "В разделе C: A7 → Dm · D к iv · 2 раза"],
            progressions.Select(progression => progression!["line"]!.GetValue<string>()));
        JsonObject main = progressions[0]!.AsObject();
        Assert.Equal(["i", "V", "i"], main["chords"]!.AsArray().Select(chord => chord!["degree"]!.GetValue<string>()));
        Assert.Equal(("Am → E → Am", "T → D → T"), (main["symbols"]!.GetValue<string>(), main["steps"]!.GetValue<string>()));
        Assert.Equal((2, 6), (main["passages"]![0]!["firstBar"]!.GetValue<int>(), main["passages"]![0]!["lastBar"]!.GetValue<int>()));
        Assert.Equal(["section_1", "section_3", "section_4", "section_5"], main["sections"]!.AsArray().Select(id => id!.GetValue<string>()));

        // The A sections stand on it; B's chords are mostly unclear and C's moves cover less than a third of it.
        JsonArray sections = ru["sections"]!.AsArray();
        Assert.Equal(
            [true, false, true, false, true],
            sections.Select(section => section!["stands"] is JsonObject));
        Assert.Equal("Раздел A стоит на Am → E → Am · T → D → T · 9 раз, ещё в C", sections[0]!["stands"]!["line"]!.GetValue<string>());

        Assert.Equal("Section A stands on Am → E → Am · T → D → T · 9 times, also in C", Harmony("en")["progressions"]![0]!["line"]!.GetValue<string>());
        Assert.Equal("A7 → Dm · D of iv", Harmony("en")["progressions"]![2]!["symbols"]!.GetValue<string>() + " · " + Harmony("en")["progressions"]![2]!["steps"]!.GetValue<string>());
    }

    [Fact]
    public void A_round_is_named_once_in_its_longest_form_and_the_piece_without_a_form_stands_on_it()
    {
        PieceProgressions found = ChordProgressions.Of(Map([], "C", "F", "G", "C", "F", "G", "C", "F", "G", "C"), Words.English);

        ChordProgression round = Assert.Single(found.Piece);
        Assert.Equal("The piece stands on C → F → G → C · T → S → D → T · 3 times", round.Line);
        Assert.Equal([(1, 4), (4, 7), (7, 10)], round.Passages.Select(passage => (passage.FirstBar, passage.LastBar)));
        Assert.Equal("Пьеса стоит на C → F → G → C · T → S → D → T · 3 раза", ChordProgressions.Of(Map([], "C", "F", "G", "C", "F", "G", "C", "F", "G", "C"), Words.Russian).Piece[0].Line);
    }

    [Fact]
    public void A_pair_said_twice_over_is_its_round_and_a_chord_held_over_bars_is_one()
    {
        PieceProgressions found = ChordProgressions.Of(Map([Section("s1", "A", 1, 8)], "Am", "Am", "E", "Am", "E", "E", "Am", "E"), Words.Russian);

        Assert.Equal("Раздел A стоит на Am → E → Am · T → D → T · 2 раза", Assert.Single(found.Piece).Line);
        Assert.Equal(found.Piece[0].Line, found.Stands["s1"].Line);
        Assert.Equal([(1, 4), (4, 7)], found.Piece[0].Passages.Select(passage => (passage.FirstBar, passage.LastBar)));
    }

    [Fact]
    public void A_major_seventh_is_named_by_its_triad_so_it_joins_the_same_move()
    {
        PieceProgressions found = ChordProgressions.Of(Map([], "Am", "Emaj7", "Am", "-", "Am", "E", "Am"), Words.English);

        ChordProgression move = Assert.Single(found.Piece);
        Assert.Equal(new ProgressionChord("E", "V", HarmonicFunction.Dominant), move.Chords[1]);
        Assert.Equal("The piece stands on Am → E → Am · T → D → T · twice", move.Line);
    }

    [Fact]
    public void A_dominant_seventh_keeps_its_seventh()
    {
        Assert.Equal("A7 → Am", Assert.Single(ChordProgressions.Of(Map([], "A7", "Am", "-", "A7", "Am"), Words.English).Piece).Symbols);
    }

    [Fact]
    public void A_standing_line_counts_the_places_in_its_sections_and_names_the_others_it_is_heard_in()
    {
        // B hears it once, in a quarter of its bars: too few to stand on it.
        DnaSection[] form = [Section("s1", "A", 1, 6), Section("s2", "B", 7, 18), Section("s3", "A", 19, 24)];
        string[] bars = [.. Enumerable.Repeat("-", 24)];
        foreach (int start in new[] { 0, 6, 18 })
        {
            (bars[start], bars[start + 1], bars[start + 2]) = ("Am", "E", "Am");
        }

        PieceProgressions found = ChordProgressions.Of(Map(form, bars), Words.Russian);

        Assert.Equal("Раздел A стоит на Am → E → Am · T → D → T · 2 раза, ещё в B", found.Piece[0].Line);
        Assert.Equal(found.Piece[0].Line, found.Stands["s3"].Line);
        Assert.False(found.Stands.ContainsKey("s2"));
        Assert.Equal("Section A stands on Am → E → Am · T → D → T · twice, also in B", ChordProgressions.Of(Map(form, bars), Words.English).Piece[0].Line);
    }

    [Fact]
    public void An_unclear_chord_or_two_bars_without_one_break_the_chain_and_one_bar_without_is_passed_over()
    {
        Assert.Empty(ChordProgressions.Of(Map([], "Am", "E", "Am?", "E", "Am"), Words.English).Piece);
        Assert.Empty(ChordProgressions.Of(Map([], "Am?", "E?", "Am?", "E?", "Am?", "E?"), Words.English).Piece);
        Assert.Empty(ChordProgressions.Of(Map([], "-", "-", "-"), Words.English).Stands);

        Assert.Equal("Am → E → Am", Assert.Single(ChordProgressions.Of(Map([], "Am", "E", "-", "Am", "E", "-", "Am"), Words.English).Piece).Symbols);
        Assert.Equal("The piece stands on Am → E · T → D · twice", Assert.Single(ChordProgressions.Of(Map([], "Am", "E", "-", "-", "Am", "E", "-", "-", "Am"), Words.English).Piece).Line);
    }

    [Fact]
    public void A_progression_no_section_stands_on_names_the_sections_it_is_heard_in_with_steps_where_a_chord_has_no_function()
    {
        DnaSection[] form = [Section("s1", "A", 1, 12), Section("s2", "B", 13, 24)];
        string[] bars = [.. Enumerable.Repeat("-", 24)];
        (bars[0], bars[1], bars[12], bars[13]) = ("A7", "C", "A7", "C");

        PieceProgressions found = ChordProgressions.Of(Map(form, bars), Words.Russian);

        Assert.Equal("В разделах A и B: A7 → C · I7 → I · 2 раза", Assert.Single(found.Piece).Line);
        Assert.Empty(found.Stands);
    }

    [Fact]
    public void A_secondary_dominant_and_the_chord_it_leads_to_read_as_one_step_D_of_it()
    {
        // D7 → G in C major lends G a dominant: «D к V», not «II7 → V»; the key's own G → C keeps its letters elsewhere.
        ChordProgression move = Assert.Single(ChordProgressions.Of(Map([], "C", "D7", "G", "C", "-", "C", "D7", "G", "C"), Words.Russian).Piece);
        Assert.Equal(("C → D7 → G → C", "I → D к V → I"), (move.Symbols, move.Steps));
        Assert.Equal("I → D of V → I", ChordProgressions.Of(Map([], "C", "D7", "G", "C", "-", "C", "D7", "G", "C"), Words.English).Piece[0].Steps);
        Assert.Equal("T → S → D → T", ChordProgressions.Of(Map([], "C", "F", "G", "C", "F", "G", "C"), Words.Russian).Piece[0].Steps);
    }

    [Theory]
    [InlineData(9, ChordQuality.Dominant7, 2, ChordQuality.Minor, 0, KeyMode.Minor, true)] // A7 → Dm in A minor: D of iv
    [InlineData(2, ChordQuality.Major, 7, ChordQuality.Major, 0, KeyMode.Major, true)] // D → G in C: D of V
    [InlineData(4, ChordQuality.Dominant7, 9, ChordQuality.Minor, 0, KeyMode.Major, true)] // E7 → Am in C: D of vi
    [InlineData(4, ChordQuality.Dominant7, 9, ChordQuality.Minor, 0, KeyMode.Minor, false)] // E7 → Am in A minor: the key's own dominant
    [InlineData(7, ChordQuality.Dominant7, 0, ChordQuality.Major, 0, KeyMode.Major, false)] // G7 → C: the dominant to the tonic
    [InlineData(9, ChordQuality.Dominant7, 2, ChordQuality.Diminished, 0, KeyMode.Major, false)] // to a diminished chord: no key lent
    [InlineData(2, ChordQuality.Minor, 7, ChordQuality.Major, 0, KeyMode.Major, false)] // Dm → G: ii → V, of the key
    public void A_secondary_dominant_is_a_major_chord_out_of_the_key_a_fifth_above_a_chord_of_the_key_not_its_tonic(int root, ChordQuality quality, int nextRoot, ChordQuality nextQuality, int fifths, KeyMode mode, bool secondary)
    {
        Assert.Equal(secondary, HarmonyAnalyzer.IsSecondaryDominant(new ChordLabel(root, quality), new ChordLabel(nextRoot, nextQuality), new MusicalKey(fifths, mode)));
    }

    private static JsonObject Harmony(string language)
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        JsonNode opened = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), $$"""{"language":"{{language}}"}"""))!;
        Facade.FacadePhrases.Mark(facade, opened["piece"]!.GetValue<int>(), Phrased.FurElise);
        return JsonNode.Parse(facade.Call(opened["piece"]!.GetValue<int>(), "dna", """{"ideas":"musical"}"""))!["harmony"]!.AsObject();
    }
}