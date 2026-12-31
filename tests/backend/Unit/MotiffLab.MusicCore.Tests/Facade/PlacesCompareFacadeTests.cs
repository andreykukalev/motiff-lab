using System.Text.Json;
using System.Xml.Linq;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Две фразы рядом» through the facade (<c>places.compare</c>; canvas F-07, F-19, F-21): what is said, what differs, what of
/// each place is heard, and both rows written as one document. On «К Элизе», by its first phrases.
/// </summary>
public class PlacesCompareFacadeTests
{
    private const long End = 75600;
    private const long Bar = 720;

    /// <summary>The theme, 0.3–4.2, and what follows it, 4.3–8.2.</summary>
    private const string Phrases = """ "first": {"onset": 0, "end": 2880}, "second": {"onset": 2880, "end": 5760}""";

    private static readonly byte[] s_file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";

    private readonly MusicCoreFacade _facade = new();

    public PlacesCompareFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", s_file, """{"id": "p_compare", "language": "ru"}""")).GetProperty("piece").GetInt32());

    private JsonElement Compare(string request) => Call(_facade, "places.compare", $"{{{request}}}");

    /// <summary>Where a bar begins: after the pickup, bar 8 an eighth short.</summary>
    private static long At(int bar) => 240 + ((bar - 1) * Bar) - (bar > 8 ? 240 : 0);

    private static string Places(int first, int firstLast, int second, int secondLast) =>
        $$""" "first": {"onset": {{At(first)}}, "end": {{At(firstLast + 1)}} }, "second": {"onset": {{At(second)}}, "end": {{At(secondLast + 1)}} }""";

    private static (string?, string?, bool)[] Bars(JsonElement compared) =>
        [.. compared.GetProperty("bars").EnumerateArray().Select(static bar => (bar.GetProperty("first").ToString(), bar.GetProperty("second").ToString(), bar.GetProperty("same").GetBoolean()))];

    private static string[] Texts(JsonElement list) => [.. list.EnumerateArray().Select(static each => each.GetString()!)];

    private static string[][] Lines(JsonElement compared) => [.. compared.GetProperty("differences").EnumerateArray().Select(static each => Texts(each.GetProperty("lines")))];

    [Fact]
    public void Nearly_equal_phrases_name_the_bars_that_differ_and_what_became_what()
    {
        JsonElement compared = Compare(Phrases);

        Assert.Equal("differing", compared.GetProperty("are").GetString());
        Assert.Equal("Отличаются: 3. и 7., 4. и 8.", compared.GetProperty("line").GetString());
        Assert.Equal("Отличаются: такт 3 и такт 7, такт 4 и такт 8", compared.GetProperty("spoken").GetString());
        Assert.Equal([("0", "4", true), ("1", "5", true), ("2", "6", true), ("3", "7", false), ("4", "8", false)], Bars(compared));
        Assert.Equal([["G♯ → C"], ["C, E → A"]], Lines(compared));
        JsonElement end = compared.GetProperty("differences")[1];
        Assert.Equal("C, E, во второй A", end.GetProperty("spoken").GetString());
        Assert.Equal((At(3), 2880L), Span(end.GetProperty("first").GetProperty("hear")));
        Assert.Equal((At(7), 5760L), Span(end.GetProperty("second").GetProperty("hear")));
        Assert.Equal(2, end.GetProperty("first").GetProperty("notes").GetArrayLength());

        Assert.Equal("Differ: 3. and 7., 4. and 8.", InEnglish().GetProperty("line").GetString());
    }

    private JsonElement InEnglish()
    {
        Call(_facade, "language", """{"language": "en"}""");
        return Compare(Phrases);
    }

    private static (long, long) Span(JsonElement span) => (span.GetProperty("onset").GetInt64(), span.GetProperty("end").GetInt64());

    /// <summary>The first eight bars and their return in 16–23 (canvas B-21): only the end differs, the last note goes on.</summary>
    [Fact]
    public void Only_the_end_differing_is_said_so()
    {
        JsonElement compared = Compare(Places(1, 8, 16, 23));

        Assert.Equal("Отличается только конец: 8. и 23.", compared.GetProperty("line").GetString());
        Assert.Equal([["A держится → A, B, C, D"]], Lines(compared));
        JsonElement fold = Assert.Single(compared.GetProperty("folds").EnumerateArray());
        Assert.Equal((0, 5), (fold.GetProperty("from").GetInt32(), fold.GetProperty("to").GetInt32()));
        Assert.Equal((At(1), At(7)), Span(fold.GetProperty("first")));
        Assert.Equal((At(16), At(22)), Span(fold.GetProperty("second")));
    }

    [Fact]
    public void The_same_and_places_with_little_in_common_have_no_differences()
    {
        JsonElement same = Compare($$"""{{Places(1, 2, 5, 6)}}, "phrases": true""");
        JsonElement little = Compare(Places(1, 4, 9, 12));

        Assert.Equal(("same", "Фразы одинаковые нота в ноту"), (same.GetProperty("are").GetString(), same.GetProperty("line").GetString()));
        Assert.Equal("Места одинаковые нота в ноту", Compare(Places(1, 2, 5, 6)).GetProperty("line").GetString());
        Assert.Equal(("littleInCommon", "Общего мало, отличия не отмечены"), (little.GetProperty("are").GetString(), little.GetProperty("line").GetString()));
        Assert.All(new[] { same, little }, static each => Assert.Empty(each.GetProperty("differences").EnumerateArray()));
    }

    /// <summary>Both rows are one document: what sounds together shares a measure, each note that differs is in it by its id.</summary>
    [Fact]
    public void Both_places_are_written_one_under_the_other()
    {
        JsonElement compared = Compare(Phrases);
        XElement document = XElement.Parse(compared.GetProperty("document").GetString()!);

        Assert.Equal(5, document.Descendants(s_mei + "measure").Count());
        Assert.All(document.Descendants(s_mei + "measure"), static measure => Assert.Equal(4, measure.Elements(s_mei + "staff").Count()));
        HashSet<string> written = [.. document.Descendants().Select(static each => each.Attribute(XNamespace.Xml + "id")?.Value).OfType<string>()];
        string[] marked = [.. compared.GetProperty("differences").EnumerateArray().SelectMany(static each => Texts(each.GetProperty("first").GetProperty("notes")).Concat(Texts(each.GetProperty("second").GetProperty("notes"))))];
        Assert.Equal(5, marked.Length);
        Assert.Subset(written, marked.ToHashSet());
    }

    /// <summary>A bar one place has not is an empty stretch of its row, and is heard with the bars around it in both.</summary>
    [Fact]
    public void A_bar_only_one_place_has_leaves_the_other_row_empty_there()
    {
        JsonElement compared = Compare(Places(1, 3, 5, 6));

        Assert.Equal("Отличается: 3., которого во второй нет", compared.GetProperty("line").GetString());
        Assert.Equal([["3. есть только в первой"]], Lines(compared));
        Assert.Equal((At(6), At(7)), Span(compared.GetProperty("differences")[0].GetProperty("second").GetProperty("hear")));
        XElement last = XElement.Parse(compared.GetProperty("document").GetString()!).Descendants(s_mei + "measure").Last();
        Assert.Equal(2, last.Elements(s_mei + "staff").Count());
    }

    [Fact]
    public void A_place_ends_by_the_pieces_end()
    {
        Assert.Equal("badRequest", Error(_facade, "places.compare", """{"first": {"onset": 0, "end": 2880}}"""));
        Assert.Equal("badRequest", Error(_facade, "places.compare", $$"""{"first": {"onset": 0, "end": 2880}, "second": {"onset": 0, "end": {{End + 720}} } }"""));
    }

    /// <summary>In the key shown, the notes are written and named as the page writes them.</summary>
    [Fact]
    public void The_key_shown_moves_both_rows() =>
        Assert.Equal([["B → E♭"], ["E♭, G → C"]], Lines(Compare($$"""{{Phrases}}, "semitones": 3""")));
}