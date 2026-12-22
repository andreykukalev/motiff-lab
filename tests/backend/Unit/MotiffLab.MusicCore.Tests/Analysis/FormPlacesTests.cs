using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// A place named by its role in the form (v1.15, <see cref="FormPlaces"/>; Andrei 2026-12-07 20:53Z): the start, middle or
/// end of its section, the end before a return, a passage from one section into the next, a phrase's end by its number.
/// </summary>
public class FormPlacesTests
{
    private const long Bar = 1920;

    private static DnaSection Section(string id, string label, int first, int last) =>
        new(id, label, new TickSpan(new Tick((first - 1) * Bar), (last - first + 1) * Bar), first, last, []);

    /// <summary>A B A, eight bars each.</summary>
    private static readonly DnaSection[] s_form = [Section("s1", "A", 1, 8), Section("s2", "B", 9, 16), Section("s3", "A", 17, 24)];

    private static TickSpan Bars(int first, int last) => new(new Tick((first - 1) * Bar), (last - first + 1) * Bar);

    [Fact]
    public void A_place_is_at_the_start_in_the_middle_or_at_the_end_of_its_section_by_quarters()
    {
        Assert.Equal("Start of section A", FormPlaces.Name(s_form, Bars(1, 2), Words.English));
        Assert.Equal("Middle of section A", FormPlaces.Name(s_form, Bars(4, 5), Words.English));
        Assert.Equal("End of section A", FormPlaces.Name(s_form, Bars(8, 8), Words.English));
        Assert.Equal("Начало раздела A", FormPlaces.Name(s_form, Bars(1, 2), Words.Russian));
        Assert.Equal("Середина раздела A", FormPlaces.Name(s_form, Bars(4, 5), Words.Russian));
        Assert.Equal("в середине раздела A", FormPlaces.In(s_form, Bars(4, 5), Words.Russian));
        Assert.Equal("at the start of section A", FormPlaces.In(s_form, Bars(1, 2), Words.English));
        Assert.Equal("середина A", FormPlaces.Short(s_form, Bars(4, 5), Words.Russian));
    }

    [Fact]
    public void The_end_of_a_section_before_a_letter_heard_already_says_it_returns()
    {
        Assert.Equal("End of section B, before A returns", FormPlaces.Name(s_form, Bars(15, 16), Words.English));
        Assert.Equal("Конец раздела B, перед возвращением A", FormPlaces.Name(s_form, Bars(15, 16), Words.Russian));
        Assert.Equal("в конце раздела B, перед возвращением A", FormPlaces.In(s_form, Bars(15, 16), Words.Russian));
        Assert.Equal("конец B", FormPlaces.Short(s_form, Bars(15, 16), Words.Russian));
        Assert.Equal("Конец раздела A", FormPlaces.Name(s_form, Bars(7, 8), Words.Russian));
        Assert.Equal("Конец раздела A", FormPlaces.Name(s_form, Bars(23, 24), Words.Russian));

        DnaSection[] twice = [Section("s1", "A", 1, 8), Section("s2", "A′", 9, 16)];
        Assert.Equal("Конец раздела A, перед повтором A′", FormPlaces.Name(twice, Bars(8, 8), Words.Russian));
    }

    [Fact]
    public void A_place_across_two_sections_is_the_passage_from_one_into_the_other_when_each_holds_a_quarter()
    {
        Assert.Equal("Passage from A into B", FormPlaces.Name(s_form, Bars(7, 10), Words.English));
        Assert.Equal("Переход от A к B", FormPlaces.Name(s_form, Bars(6, 9), Words.Russian));
        Assert.Equal("на переходе от A к B", FormPlaces.In(s_form, Bars(7, 10), Words.Russian));
        Assert.Equal("переход A → B", FormPlaces.Short(s_form, Bars(7, 10), Words.Russian));
        Assert.Equal("Конец раздела A", FormPlaces.Name(s_form, Bars(5, 9), Words.Russian));
    }

    [Fact]
    public void A_phrase_ends_by_its_number_in_its_section_and_the_last_ends_the_section()
    {
        TickSpan[] phrases = [Bars(1, 4), Bars(5, 8), Bars(9, 12), Bars(13, 16)];

        Assert.Equal("Конец первой фразы A", FormPlaces.PhraseEnd(s_form, phrases, phrases[0], Words.Russian));
        Assert.Equal("End of the first phrase of A", FormPlaces.PhraseEnd(s_form, phrases, phrases[0], Words.English));
        Assert.Equal("Конец раздела A", FormPlaces.PhraseEnd(s_form, phrases, phrases[1], Words.Russian));
        Assert.Equal("Конец раздела B, перед возвращением A", FormPlaces.PhraseEnd(s_form, phrases, phrases[3], Words.Russian));
    }

    [Fact]
    public void Without_a_form_nothing_is_named_and_the_callers_say_the_bars()
    {
        Assert.Equal("", FormPlaces.Name([], Bars(1, 2), Words.Russian));
        Assert.Equal("", FormPlaces.In([], Bars(1, 2), Words.Russian));
        Assert.Equal("", FormPlaces.PhraseEnd([], [Bars(1, 2)], Bars(1, 2), Words.Russian));
    }

    [Fact]
    public void Fur_Elise_names_its_closes_by_their_phrase_and_its_ideas_without_their_bars()
    {
        JsonObject ru = Dna("ru");
        JsonArray cadences = ru["harmony"]!["cadences"]!.AsArray();
        Assert.Equal(
            [(4, "Конец первой фразы A: половинный каданс"), (8, "Конец второй фразы A: полный каданс"), (31, "Конец первой фразы B: половинный каданс")],
            cadences.Take(4).Where(cadence => cadence!["bar"]!.GetValue<int>() != 19).Select(cadence => (cadence!["bar"]!.GetValue<int>(), cadence["title"]!.GetValue<string>())));
        Assert.Equal("Конец раздела A: полный каданс", cadences[^1]!["title"]!.GetValue<string>());
        Assert.Equal("End of the second phrase of A: full close", Dna("en")["harmony"]!["cadences"]![1]!["title"]!.GetValue<string>());

        JsonObject theme = ru["ideas"]!["items"]![0]!.AsObject();
        Assert.Equal(("Тема", "Тема · такты 0–7"), (theme["name"]!.GetValue<string>(), theme["title"]!.GetValue<string>()));
        Assert.Equal("Контраст · B", ru["ideas"]!["items"]![1]!["name"]!.GetValue<string>());
    }

    private static JsonObject Dna(string language)
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        JsonNode opened = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), $$"""{"language":"{{language}}"}"""))!;
        Facade.FacadePhrases.Mark(facade, opened["piece"]!.GetValue<int>(), Phrased.FurElise);
        return JsonNode.Parse(facade.Call(opened["piece"]!.GetValue<int>(), "dna", """{"ideas":"musical"}"""))!.AsObject();
    }
}