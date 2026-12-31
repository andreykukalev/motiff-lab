using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Сопровождение» of a draft's place (build 1.37, #1152) and what the assistant proposes there (#1149), on bars 1–8 of Für Elise, the designer's own place (canvas B-50 to B-53).</summary>
public class DraftAccompanimentFacadeTests
{
    private const string Now = """ "now": "2026-12-31T10:00:00Z" """;

    private const string Boogie = """ "copy": true, "accompaniment": "boogie" """;

    private static MusicCoreFacade Elise(bool pickup = false)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "ru"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {"first": {{(pickup ? 0 : 1)}}, "last": 8}, {{Now}}}""");
        return facade;
    }

    private static JsonElement Lanes(MusicCoreFacade facade, string more = "") => Call(facade, "drafts.lanes", $$"""{"draft": "d_0001"{{more}}}""");

    private static JsonElement Last(JsonElement lanes) => lanes.GetProperty("tries").EnumerateArray().Last();

    private static string Text(JsonElement of, string name) => of.GetProperty(name).GetString()!;

    private static string Try(MusicCoreFacade facade, string change) => Text(Call(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, {{change}}}"""), "variant");

    private static string Symbols(JsonElement of) => string.Join(' ', of.GetProperty("chords").EnumerateArray().Select(static chord => Text(chord, "state") == "chord" ? Text(chord, "symbol") : Text(chord, "state")));

    [Fact]
    public void The_place_is_offered_every_pattern_with_its_meter_and_the_chords_the_notes_screen_shows()
    {
        MusicCoreFacade facade = Elise();

        JsonElement offers = Call(facade, "drafts.accompaniments", """{"draft": "d_0001"}""");

        Assert.Equal(["Буги-вуги [4,4] False", "Страйд [4,4] False", "Альбертиев бас [3,8] True", "Аккорды на 2 и 4 [4,4] False"],
            offers.GetProperty("styles").EnumerateArray().Select(static each => $"{Text(each, "title")} {each.GetProperty("meter").GetRawText()} {each.GetProperty("own").GetBoolean()}"));
        Assert.Equal(JsonValueKind.Null, offers.GetProperty("reason").ValueKind);
        Assert.Equal(string.Join(' ', Call(facade, "playback.chords", """{"span": {"onset": 240, "end": 5760}}""").GetProperty("bars").EnumerateArray().Select(static bar => Text(bar, "state") == "chord" ? Text(bar, "symbol") : Text(bar, "state"))), Symbols(offers));
        Assert.Equal("silent Am E Am silent Am E unnamed", Symbols(offers));
        Assert.Contains("minor7 m7 малый минорный септаккорд", offers.GetProperty("qualities").EnumerateArray().Select(static each => $"{Text(each, "quality")} {Text(each, "suffix")} {Text(each, "title")}"));
    }

    [Fact]
    public void The_assistant_is_told_the_numbers_the_musician_sees_over_the_place()
    {
        JsonElement question = Call(Elise(), "drafts.context", """{"draft": "d_0001", "place": "pl_0001"}""").GetProperty("context").GetProperty("question");

        Assert.Equal(Call(Elise(), "drafts.lanes", """{"draft": "d_0001"}""").GetProperty("written").GetProperty("bars")[0].GetProperty("number").GetInt32(), question.GetProperty("seenFirst").GetInt32());
    }

    [Fact]
    public void The_assistant_is_told_what_a_try_changes_and_never_the_musicians_name_for_it()
    {
        MusicCoreFacade facade = Elise();
        string variant = Try(facade, """ "variant": "v_0001", "pattern": "leftChords", "name": "Для Ани" """);

        string sent = Call(facade, "drafts.context", $$"""{"draft": "d_0001", "place": "pl_0001", "variant": "{{variant}}"}""").GetProperty("context").GetRawText();
        string techniques = facade.Call(1, "drafts.call", $$$"""{"draft": "d_0001", "place": "pl_0001", "variant": "{{{variant}}}", "tool": "place.techniques", "parameters": {}}""");

        Assert.Contains("\"source.variant\"", sent, StringComparison.Ordinal);
        Assert.DoesNotContain("Для Ани", System.Text.RegularExpressions.Regex.Unescape(sent), StringComparison.Ordinal);
        Assert.Contains("\"ok\":true", techniques, StringComparison.Ordinal);
        Assert.DoesNotContain("Для Ани", System.Text.RegularExpressions.Regex.Unescape(techniques), StringComparison.Ordinal);
    }

    [Fact]
    public void An_offer_is_shown_written_and_opened_and_nothing_of_it_is_kept()
    {
        MusicCoreFacade facade = Elise();
        string before = SavedFile(facade).ToString()!;
        const string offer = """, "offer": {"accompaniment": "boogie"}""";

        JsonElement lanes = Lanes(facade, offer);

        JsonElement row = Assert.Single(lanes.GetProperty("tries").EnumerateArray());
        Assert.Equal(("offer", "Буги-вуги", "8 × 4/4", "bars", false), (Text(row, "variant"), Text(row, "title"), Text(row, "size"), Text(row, "time"), row.GetProperty("fits").GetBoolean()));
        Assert.Equal(["v_0001", "offer"], Call(facade, "drafts.notation", $$"""{"draft": "d_0001"{{offer}}}""").GetProperty("rows").EnumerateArray().Select(static each => Text(each, "variant")));
        Assert.True(Call(facade, "drafts.open", $$"""{"draft": "d_0001", "variant": "offer"{{offer}}}""").GetProperty("piece").GetInt32() > 0);
        Assert.Equal(before, SavedFile(facade).ToString());
    }

    [Fact]
    public void An_accompaniment_put_is_a_try_named_by_its_pattern_that_changes_and_is_copied_as_any()
    {
        MusicCoreFacade facade = Elise();

        string id = Try(facade, Boogie);
        Try(facade, $$""" "variant": "{{id}}", "semitones": 3 """);

        JsonElement row = Last(Lanes(facade));
        Assert.Equal((2, "Буги-вуги", "сопровождение по аккордам места, в до миноре"), (row.GetProperty("number").GetInt32(), Text(row, "title"), Text(row, "changes")));
        Assert.Equal("silent Cm G Cm silent Cm G unnamed", Symbols(row.GetProperty("accompaniment")));

        Try(facade, $$""" "variant": "{{id}}", "copy": true, "accompaniment": "alberti" """);
        row = Last(Lanes(facade));
        Assert.Equal(("Альбертиев бас", true, "silent Cm G Cm silent Cm G unnamed"), (Text(row, "title"), row.GetProperty("fits").GetBoolean(), Symbols(row.GetProperty("accompaniment"))));
        Assert.Empty(row.GetProperty("differences").EnumerateArray());
        Try(facade, $$""" "variant": "{{id}}", "rhythm": "longer" """);
        Assert.Equal("own", Text(Lanes(facade).GetProperty("tries")[1], "time"));
    }

    [Fact]
    public void A_touched_chord_builds_its_bar_again_and_the_pieces_chords_stay()
    {
        MusicCoreFacade facade = Elise();
        string id = Try(facade, Boogie);
        string chords = Call(facade, "playback.chords", """{"span": {"onset": 240, "end": 5760}}""").GetRawText();
        long[] Onsets() => [.. Saved(facade).FindDraft("d_0001")!.Variants.Single(each => each.Id == id).Music.Notes.Select(static note => note.Span.Onset.Value / 1920).Distinct()];
        Assert.Equal([1L, 2, 3, 5, 6], Onsets());

        Try(facade, $$""" "variant": "{{id}}", "chords": [{"bar": 0, "step": 5, "alter": 0, "quality": "minor"}, {"bar": 2}] """);

        Assert.Equal("Am Am silent Am silent Am E unnamed", Symbols(Last(Lanes(facade)).GetProperty("accompaniment")));
        Assert.Equal([0L, 1, 3, 5, 6], Onsets());
        Assert.Equal(chords, Call(facade, "playback.chords", """{"span": {"onset": 240, "end": 5760}}""").GetRawText());
    }

    [Theory]
    [InlineData(""" "chords": [{"bar": 1}] """)]
    [InlineData(""" "accompaniment": "stride", "chords": [{"bar": 8}] """)]
    [InlineData(""" "accompaniment": "bossaNova" """)]
    [InlineData(""" "accompaniment": "stride", "chords": [{"bar": 0, "step": 7, "quality": "major"}] """)]
    public void A_chord_there_is_no_place_for_and_a_pattern_there_is_none_of_are_refused(string change) =>
        Assert.Equal("badRequest", Error(Elise(), "drafts.try", $$"""{"draft": "d_0001", {{Now}}, {{change}}}"""));

    [Fact]
    public void The_pickup_is_silent_and_keeps_its_length()
    {
        MusicCoreFacade facade = Elise(pickup: true);

        Try(facade, Boogie);

        JsonElement row = Last(Lanes(facade));
        Assert.Equal(("1/8 + 8 × 4/4", "silent silent Am E Am silent Am E unnamed"), (Text(row, "size"), Symbols(row.GetProperty("accompaniment"))));
    }

    [Theory]
    [InlineData("place.accompaniment", """{"style": "boogie", "chords": null}""", "Буги-вуги", "Сопровождение по аккордам места. Аккорды: Am, E, Am, Am, E. Аккорда нет, там тишина: такты 1, 5. Аккорд без имени, там тишина: такт 8. В пьесе здесь 8 × 3/8.")]
    [InlineData("place.change", """{"from": "written", "pattern": "leftChords", "rhythm": null, "meter": null, "rhythmOnly": null, "ornaments": null, "octave": null, "semitones": null}""", "Левая рука аккордами", "Левая рука аккордами.")]
    public void What_the_assistant_proposes_is_the_try_its_offer_puts_with_its_mark(string tool, string parameters, string title, string explanation)
    {
        MusicCoreFacade facade = Elise();

        JsonElement proposal = Call(facade, "drafts.call", $$"""{"draft": "d_0001", "place": "pl_0001", "tool": "{{tool}}", "parameters": {{parameters}}, {{Now}}}""").GetProperty("drafts")[0];

        Assert.Equal(title, Text(proposal, "title"));
        Assert.StartsWith(explanation, Text(proposal, "explanation"), StringComparison.Ordinal);
        string offer = proposal.GetProperty("offer").GetRawText();
        JsonElement shown = Last(Lanes(facade, $$""", "offer": {{offer}}"""));
        string id = Try(facade, offer.Trim()[1..^1]);
        JsonElement put = Last(Lanes(facade));
        Assert.Equal((id, true, Text(shown, "changes")), (Text(put, "variant"), put.GetProperty("assistant").GetBoolean(), Text(put, "changes")));

        // A copy of it is the musician's own.
        Try(facade, $$""" "variant": "{{id}}", "copy": true """);
        Assert.False(Last(Lanes(facade)).GetProperty("assistant").GetBoolean());
    }

    [Fact]
    public void The_assistant_changes_the_chords_of_the_accompaniment_it_is_asked_about_and_refuses_what_is_none()
    {
        MusicCoreFacade facade = Elise();
        const string chords = """ "tool": "place.accompaniment", "parameters": {"style": null, "chords": [{"bar": 1, "root": "F♯", "quality": "diminished7"}, {"bar": 2, "root": null, "quality": "major"}]} """;
        Assert.False(Call(facade, "drafts.call", $$"""{"draft": "d_0001", "place": "pl_0001", {{chords}}, {{Now}}}""").GetProperty("ok").GetBoolean());
        string id = Try(facade, Boogie);

        JsonElement answer = Call(facade, "drafts.call", $$"""{"draft": "d_0001", "place": "pl_0001", "variant": "{{id}}", {{chords}}, {{Now}}}""");

        JsonElement row = Last(Lanes(facade, $$""", "offer": {{answer.GetProperty("drafts")[0].GetProperty("offer").GetRawText()}}"""));
        Assert.Equal("F♯dim7 silent E Am silent Am E unnamed", Symbols(row.GetProperty("accompaniment")));
    }

    [Fact]
    public void With_several_tries_the_assistant_changes_the_one_it_is_asked_about()
    {
        MusicCoreFacade facade = Elise();
        Try(facade, """ "copy": true, "accompaniment": "stride" """);
        string id = Try(facade, Boogie);
        Try(facade, $$""" "variant": "{{id}}", "chords": [{"bar": 1, "step": 3, "alter": 0, "quality": "major"}] """);

        JsonElement answer = Call(facade, "drafts.call", $$"""{"draft": "d_0001", "place": "pl_0001", "variant": "{{id}}", "tool": "place.accompaniment", "parameters": {"style": null, "chords": [{"bar": 3, "root": null, "quality": "major"}]}, {{Now}}}""");

        JsonElement proposal = answer.GetProperty("drafts")[0];
        Assert.Equal("Буги-вуги", Text(proposal, "title"));
        JsonElement row = Last(Lanes(facade, $$""", "offer": {{proposal.GetProperty("offer").GetRawText()}}"""));
        Assert.Equal("silent F silent Am silent Am E unnamed", Symbols(row.GetProperty("accompaniment")));
    }

    [Fact]
    public void What_the_assistant_proposes_names_the_bars_the_musician_sees_over_the_place()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "ru"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {"first": 5, "last": 8}, {{Now}}}""");

        JsonElement proposal = Call(facade, "drafts.call", $$"""{"draft": "d_0001", "place": "pl_0001", "tool": "place.accompaniment", "parameters": {"style": "boogie", "chords": [{"bar": 2, "root": null, "quality": "major"}]}, {{Now}}}""").GetProperty("drafts")[0];

        int first = Lanes(facade).GetProperty("written").GetProperty("bars")[0].GetProperty("number").GetInt32();
        Assert.Matches($@"там тишина: такты? (\d+, )*{first + 1}\b", Text(proposal, "explanation"));
    }
}