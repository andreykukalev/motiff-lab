using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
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

    private static readonly Dictionary<string, (string Degree, HarmonicFunction Function)> s_steps = new(StringComparer.Ordinal)
    {
        ["C"] = ("I", HarmonicFunction.Tonic),
        ["F"] = ("IV", HarmonicFunction.Subdominant),
        ["G"] = ("V", HarmonicFunction.Dominant),
        ["Am"] = ("i", HarmonicFunction.Tonic),
        ["E"] = ("V", HarmonicFunction.Dominant),
        ["A7"] = ("I7", HarmonicFunction.None),
    };

    /// <summary>A map whose harmony lane holds a chord a bar from bar 1: "-" for a bar without one, "?" after a symbol for an unclear one.</summary>
    private static PieceDna Map(IReadOnlyList<DnaSection> form, params string[] bars) =>
        new PieceDna(1, bars.Length, DnaStatus.Partial, form, DnaStatus.NotYet, [], DnaStatus.Partial, [], DnaStatus.Ready, [])
        {
            BarStarts = [.. Enumerable.Range(0, bars.Length + 1).Select(static i => i * Bar)],
            Harmony = [.. bars.Select((chord, i) => (Chord: chord, Bar: i + 1)).Where(static bar => bar.Chord != "-").Select(static bar =>
            {
                string symbol = bar.Chord.TrimEnd('?');
                (string degree, HarmonicFunction function) = s_steps[symbol];
                return new DnaChord(bar.Bar, new TickSpan(new Tick((bar.Bar - 1) * Bar), Bar), symbol, !bar.Chord.EndsWith('?')) { Degree = degree, Function = function };
            })],
        };

    private static DnaSection Section(string id, string label, int first, int last) =>
        new(id, label, new TickSpan(new Tick((first - 1) * Bar), (last - first + 1) * Bar), first, last, []);

    [Fact]
    public void Fur_Elise_stands_on_i_V_i_in_its_A_sections_and_names_two_more_moves()
    {
        JsonObject ru = Harmony("ru");
        JsonArray progressions = ru["progressions"]!.AsArray();
        Assert.Equal(
            ["Раздел A стоит на Am → E → Am · T → D → T · 7 раз", "В разделе A: Emaj7 → Am → E → Am · Vmaj7 → i → V → i · 3 раза", "В разделе C: A7 → Dm · I7 → iv · 2 раза"],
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
        Assert.Equal("Раздел A стоит на Am → E → Am · T → D → T · 7 раз", sections[0]!["stands"]!["line"]!.GetValue<string>());

        Assert.Equal("Section A stands on Am → E → Am · T → D → T · 7 times", Harmony("en")["progressions"]![0]!["line"]!.GetValue<string>());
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

    private static JsonObject Harmony(string language)
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        JsonNode opened = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), $$"""{"language":"{{language}}"}"""))!;
        return JsonNode.Parse(facade.Call(opened["piece"]!.GetValue<int>(), "dna", """{"ideas":"musical"}"""))!["harmony"]!.AsObject();
    }
}
