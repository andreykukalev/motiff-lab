using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.ChordProgressionsTests;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// «Где ещё звучит эта гармония» (v1.17 plan item 1, <see cref="HarmonyReturns"/>): the selection's move by the progressions'
/// chain rule, found again by step and function in each place's key, the selection itself and unclear chords left out.
/// </summary>
public class HarmonyReturnsTests
{
    private const long Bar = 1920;

    /// <summary>A note a bar, so each place has notes to ring.</summary>
    private static List<Note> Notes(int bars) =>
        [.. Enumerable.Range(0, bars).Select(static bar => new Note
        {
            Id = $"r{bar + 1:D3}",
            Pitch = new Pitch(57),
            Span = new TickSpan(new Tick(bar * Bar), Bar),
            Velocity = 80,
            Track = 0,
            Attribution = Attribution.Imported,
        })];

    private static MotifFact? Fact(PieceDna map, int first, int last, Words w, OwnPhrases? own = null) =>
        HarmonyReturns.Fact(map, Notes(map.LastBar), first, last, own ?? OwnPhrases.None, w);

    [Fact]
    public void A_move_is_found_again_in_its_own_key_and_in_another_which_the_place_names()
    {
        // The musician marked three phrases of four bars and named the second and the third; the app's form letters are never said.
        DnaSection[] form = [Section("s1", "A", 1, 4), Section("s2", "B", 5, 8), Section("s3", "A′", 9, 12)];
        PieceDna map = Map(form, "Am", "E", "Am", "-", "Em", "B", "Em", "-", "Am", "E", "Am", "-");
        OwnPhrases own = OwnPhrases.Of(
            OwnPhrases.InRow([new Tick(4 * Bar), new Tick(8 * Bar), new Tick(12 * Bar)]), [], [new PhraseName(new Tick(4 * Bar), "Ответ"), new PhraseName(new Tick(8 * Bar), "Тема")], [], null);

        MotifFact fact = Fact(map, 1, 3, Words.Russian, own)!;

        Assert.Equal((HarmonyReturns.FactId, FactLens.Harmony, FactCertainty.Inferred), (fact.Id, fact.Lens, fact.Certainty));
        Assert.Equal("Am → E → Am · T → D → T звучит ещё 2 раза.", fact.Text);
        Assert.Equal(["Ответ, в ми миноре", "Тема"], fact.Places.Select(static place => place.Label));
        Assert.Equal(["такты 5–7", "такты 9–11"], fact.Places.Select(static place => place.Bars));
        Assert.Equal(["r005", "r006", "r007"], fact.Places[0].NoteIds);
        Assert.Equal(new TickSpan(new Tick(4 * Bar), 3 * Bar), fact.Places[0].Span);
        Assert.Equal("Am → E → Am · T → D → T is heard twice more.", Fact(map, 1, 3, Words.English)!.Text);

        // Without a name of the musician's a place is its bars.
        Assert.Equal(["Bars 5–7, in E minor", "Bars 9–11"], Fact(map, 1, 3, Words.English)!.Places.Select(static place => place.Label));
        Assert.All(Fact(map, 1, 3, Words.English)!.Places, static place => Assert.Null(place.Bars));
    }

    [Fact]
    public void Fewer_than_two_chords_say_nothing_and_a_move_heard_nowhere_else_says_so()
    {
        PieceDna map = Map([], "Am", "Am", "Am", "E", "-", "-", "C", "F");

        // E-harmony-1: inside one chord, one bar, or bars without a clear chord: no row.
        Assert.Null(Fact(map, 1, 3, Words.Russian));
        Assert.Null(Fact(map, 4, 4, Words.Russian));
        Assert.Null(Fact(map, 5, 6, Words.Russian));

        MotifFact none = Fact(map, 2, 4, Words.Russian)!;
        Assert.Equal("Am → E · T → D: этот ход больше нигде не звучит.", none.Text);
        Assert.Empty(none.Places);
        Assert.Equal("Am → E · T → D: this move is heard nowhere else.", Fact(map, 2, 4, Words.English)!.Text);
    }

    [Fact]
    public void An_unclear_chord_never_matches_and_the_selection_and_places_overlapping_it_are_not_listed()
    {
        // E-harmony-4: bars 5–7 hear the move with an unclear E; bars 3–5 share bar 3 with the selection.
        PieceDna unclear = Map([], "Am", "E", "Am", "-", "Am", "E?", "Am");
        Assert.Empty(Fact(unclear, 1, 3, Words.English)!.Places);

        PieceDna overlapping = Map([], "Am", "E", "Am", "E", "Am", "-", "-", "Am", "E", "Am");
        Assert.Equal(["Bars 8–10"], Fact(overlapping, 1, 3, Words.English)!.Places.Select(static place => place.Label));
        Assert.Null(Fact(overlapping, 1, 3, Words.English)!.Places[0].Bars);
    }

    [Theory]
    [InlineData("Am E? C? F G C", 1, 4, "Ответа нет: половина аккордов этого места осталась без имени.")]
    [InlineData("Am E? C? F G C", 2, 2, "Ответа нет: ни один аккорд этого места не назван.")]
    [InlineData("Am E C? F? G? C?", 1, 2, "Ответа нет: больше половины аккордов пьесы осталось без имени.")]
    public void Where_half_the_chords_have_no_name_it_says_why_there_is_no_answer(string bars, int first, int last, string said)
    {
        // Board B-05: neither a move pieced together from the rest nor "nowhere else".
        MotifFact fact = Fact(Map([], bars.Split(' ')), first, last, Words.Russian)!;

        Assert.Equal((said, FactCertainty.Uncertain), (fact.Text, fact.Certainty));
        Assert.Empty(fact.Places);
    }

    [Fact]
    public void Across_a_section_boundary_the_move_is_one_chain_and_more_than_eight_places_are_counted_and_cut()
    {
        // E-harmony-2: the selection crosses from A into B; two bars without a chord end each chain.
        string[] bars = [.. Enumerable.Range(0, 50).Select(static bar => (bar % 5) switch { 0 => "Am", 1 => "E", 2 => "Am", _ => "-" })];
        DnaSection[] form = [Section("s1", "A", 1, 2), Section("s2", "B", 3, 50)];

        MotifFact fact = Fact(Map(form, bars), 1, 3, Words.Russian)!;

        Assert.Equal("Am → E → Am · T → D → T звучит ещё 9 раз; здесь первые 8.", fact.Text);
        Assert.Equal(HarmonyReturns.MostPlaces, fact.Places.Count);
        Assert.Equal("Такты 6–8", fact.Places[0].Label);
    }

    [Fact]
    public void Fur_Elises_opening_move_is_heard_again_in_each_return_of_the_theme_named_by_its_bars()
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        int piece = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), """{"language":"ru"}"""))!["piece"]!.GetValue<int>();
        Facade.FacadePhrases.Mark(facade, piece, Phrased.FurElise);
        facade.Call(piece, "select", """{"bars":{"first":2,"last":6}}""");

        JsonNode returns = JsonNode.Parse(facade.Call(piece, "understand", null))!["returns"]!;

        Assert.Equal("Am → E → Am · T → D → T звучит ещё 6 раз.", returns["text"]!.GetValue<string>());
        Assert.Equal(
            ["Такты 17–21", "Такты 41–45"],
            returns["places"]!.AsArray().Take(2).Select(static place => place!["label"]!.GetValue<string>()));

        // E-harmony-6: in the key shown, the chords are named as the score shows them.
        JsonNode moved = JsonNode.Parse(facade.Call(piece, "understand", """{"semitones":2}"""))!["returns"]!;
        Assert.StartsWith("Bm → F♯ → Bm · T → D → T", moved["text"]!.GetValue<string>());

        facade.Call(piece, "select", """{"bars":{"first":1,"last":1}}""");
        Assert.Null(JsonNode.Parse(facade.Call(piece, "understand", null))!["returns"]);
    }
}