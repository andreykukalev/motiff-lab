using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The tries of a draft (build 1.35, #1146; instruction of 29 December, part 3) on bars 1–8 of Für Elise, the designer's own
/// place: the rows bar under bar, whether a try fits the piece, changes added to one another; and every draft of an older
/// project file, opened from a copy.
/// </summary>
public class DraftTriesFacadeTests
{
    private const string Now = """ "now": "2026-12-30T10:00:00Z" """;

    private static MusicCoreFacade Elise(string language = "ru", string bars = """{"first": 1, "last": 8}""")
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), $$"""{"language": "{{language}}"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {{bars}}, {{Now}}}""");
        return facade;
    }

    private static JsonElement Lanes(MusicCoreFacade facade) => Call(facade, "drafts.lanes", """{"draft": "d_0001"}""");

    private static JsonElement[] Tries(MusicCoreFacade facade) => [.. Lanes(facade).GetProperty("tries").EnumerateArray()];

    private static string Try(MusicCoreFacade facade, string change) => Text(Call(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, {{change}}}"""), "variant");

    private static string Text(JsonElement of, string name) => of.GetProperty(name).GetString()!;

    /// <summary>The bars of the piece's numbers a hand's frames enclose: "left 2–4".</summary>
    private static string[] Frames(JsonElement row) => [.. row.GetProperty("differences").EnumerateArray().Select(frame =>
    {
        JsonElement[] bars = [.. row.GetProperty("bars").EnumerateArray().Where(bar => bar.GetProperty("onset").GetInt64() >= frame.GetProperty("onset").GetInt64() && bar.GetProperty("end").GetInt64() <= frame.GetProperty("end").GetInt64())];
        return $"{Text(frame, "hand")} {bars[0].GetProperty("number")}–{bars[^1].GetProperty("number")}";
    })];

    private static DraftVariant Variant(MusicCoreFacade facade, string id) => Saved(facade).FindDraft("d_0001")!.Variants.Single(variant => variant.Id == id);

    [Fact]
    public void A_place_just_taken_shows_one_try_as_written_and_nothing_is_in_the_file_for_it()
    {
        MusicCoreFacade facade = Elise();

        JsonElement lanes = Lanes(facade);

        Assert.True(lanes.GetProperty("plain").GetBoolean());
        JsonElement only = Assert.Single(lanes.GetProperty("tries").EnumerateArray());
        Assert.Equal(("v_0001", 1, "", "8 × 3/8", "same", true), (Text(only, "variant"), only.GetProperty("number").GetInt32(), Text(only, "changes"), Text(only, "size"), Text(only, "time"), only.GetProperty("fits").GetBoolean()));
        Assert.Equal(["1", "2", "3", "4", "5", "6", "7", "8"], lanes.GetProperty("written").GetProperty("bars").EnumerateArray().Select(bar => bar.GetProperty("number").ToString()));
        Assert.Equal(240, lanes.GetProperty("written").GetProperty("inPiece").GetProperty("onset").GetInt64());
        Assert.Single(Saved(facade).FindDraft("d_0001")!.Places[0].Variants);
    }

    [Theory]
    [InlineData("leftChords", "левая рука аккордами", "left 2–4, left 6–8")]
    [InlineData("bassOctaves", "бас октавами", "left 2–4, left 6–8")]
    [InlineData("simpler", "проще", "left 2–4, left 6–8")]
    public void A_pattern_changes_the_left_hand_where_it_plays_and_the_try_still_fits(string pattern, string changes, string frames)
    {
        MusicCoreFacade facade = Elise();

        Try(facade, $$"""  "pattern": "{{pattern}}" """);

        JsonElement lanes = Lanes(facade), made = lanes.GetProperty("tries")[0];
        Assert.False(lanes.GetProperty("plain").GetBoolean());
        Assert.Equal((changes, "same", true, frames), (Text(made, "changes"), Text(made, "time"), made.GetProperty("fits").GetBoolean(), string.Join(", ", Frames(made))));
    }

    [Fact]
    public void The_left_hand_in_chords_holds_what_it_played()
    {
        MusicCoreFacade facade = Elise();

        string chords = Try(facade, """ "pattern": "leftChords" """);

        // Bar 2, A minor: A2, E3 and A3 held for the bar.
        Assert.Equal([(45, 720L), (52, 720L), (57, 720L)], Variant(facade, chords).Music.Notes
            .Where(static note => note.Span.Onset.Value == 720 && note.Pitch.MidiNumber < 60).Select(static note => (note.Pitch.MidiNumber, note.Span.Duration)));
    }

    [Fact]
    public void Dotted_changes_only_the_bars_whose_six_even_notes_one_hand_plays()
    {
        MusicCoreFacade facade = Elise();

        Try(facade, """ "rhythm": "dotted" """);

        Assert.Equal(["right 1–1", "right 5–5"], Frames(Tries(facade)[0]));
    }

    [Fact]
    public void The_bass_in_octaves_adds_only_the_octave_below_the_note_each_figure_starts_from()
    {
        MusicCoreFacade facade = Elise();

        string octaves = Try(facade, """ "pattern": "bassOctaves" """);

        // Bar 2, A minor: A2 with A1 below it, E3 and A3 as written.
        Assert.Equal([33, 45, 52, 57], Variant(facade, octaves).Music.Notes.Where(static note => note.Span.Onset.Value is >= 720 and < 1440 && note.Pitch.MidiNumber < 60).Select(static note => note.Pitch.MidiNumber));
    }

    [Fact]
    public void The_bass_in_single_notes_holds_the_note_each_figure_starts_from()
    {
        MusicCoreFacade facade = Elise();

        string single = Try(facade, """ "pattern": "bassSingle" """);

        // Bar 2, A minor: A2 for A2, E3 and A3.
        Assert.Equal([(45, 720L)], Variant(facade, single).Music.Notes.Where(static note => note.Span.Onset.Value is >= 720 and < 1440 && note.Pitch.MidiNumber < 60).Select(static note => (note.Pitch.MidiNumber, note.Span.Duration)));
    }

    [Theory]
    [InlineData("dotted", "пунктир", "В тактах 1 и 5 ровные ноты правой руки стали парами: долгая и короткая. Ноты те же, ритм остальных тактов прежний.")]
    [InlineData("swing", "свинг", "В тактах 1 и 5 ровные ноты правой руки стали парами мягче пунктира: первая чуть дольше, вторая чуть короче. Ноты те же, ритм остальных тактов прежний.")]
    [InlineData("earlier", "на восьмую раньше", "Правая рука звучит на восьмую раньше. Место той же длины: что вышло за его начало, звучит в конце.")]
    [InlineData("later", "на восьмую позже", "Правая рука звучит на восьмую позже. Место той же длины: что вышло за его конец, звучит в начале.")]
    [InlineData("longer", "вдвое длиннее", "Каждая нота вдвое длиннее: 16 тактов вместо 8.")]
    [InlineData("shorter", "вдвое короче", "Каждая нота вдвое короче: 4 такта вместо 8.")]
    [InlineData("otherMeter", "другой размер", "Ноты те же и в то же время, черты тактов стоят по 6/8.")]
    public void The_panel_says_what_the_chosen_rhythm_did_and_the_row_names_it(string rhythm, string named, string explained)
    {
        MusicCoreFacade facade = Elise();

        string id = Try(facade, rhythm == "otherMeter" ? """ "meter": [6, 8] """ : $$""" "rhythm": "{{rhythm}}" """);

        JsonElement offers = Offers(facade, id);
        Assert.Equal((named, explained), (Text(Tries(facade)[0], "changes"), Text(offers, "explanation")));
        Assert.Equal(rhythm, Text(Assert.Single(offers.GetProperty("rhythms").EnumerateArray(), static each => each.GetProperty("chosen").GetBoolean()), "change"));
    }

    [Fact]
    public void The_panel_offers_every_change_with_what_it_gives_or_why_not_and_changes_nothing()
    {
        MusicCoreFacade facade = Elise();
        string before = SavedFile(facade).ToString()!;

        JsonElement offers = Offers(facade, "v_0001");

        Assert.Equal(["asWritten", "simpler", "leftChords", "bassOctaves", "bassSingle"], offers.GetProperty("patterns").EnumerateArray().Select(static each => Text(each, "change")));
        Assert.Equal(["earlier null", "later null", "dotted null", "swing null", "straight null", "longer [1,16]", "shorter [1,4]", "otherMeter null"], offers.GetProperty("rhythms").EnumerateArray().Skip(1).Select(static each => $"{Text(each, "change")} {(each.GetProperty("bars").ValueKind == JsonValueKind.Null ? "null" : each.GetProperty("bars").GetRawText())}"));
        Assert.Empty(Refused("patterns"));
        Assert.Equal(["straight"], Refused("rhythms"));
        Assert.Equal("[6,8]", offers.GetProperty("meters")[0].GetRawText());
        Assert.False(offers.GetProperty("rhythmOnly").GetProperty("on").GetBoolean());
        Assert.True(offers.GetProperty("ornaments").GetProperty("on").GetBoolean());
        Assert.Contains("не звучат ни форшлаги, ни трели", Text(offers.GetProperty("ornaments"), "reason"), StringComparison.Ordinal);
        Assert.Equal("ля минор", Text(offers.GetProperty("semitones"), "key"));
        Assert.Equal(before, SavedFile(facade).ToString());

        string[] Refused(string list) => [.. offers.GetProperty(list).EnumerateArray().Where(static each => each.GetProperty("reason").ValueKind == JsonValueKind.String).Select(static each => Text(each, "change"))];
    }

    [Fact]
    public void The_acceptance_of_the_panel_bass_in_octaves_dotted_and_another_key_are_one_try()
    {
        MusicCoreFacade facade = Elise();
        string id = Try(facade, """ "pattern": "bassOctaves" """);
        Try(facade, $$""" "variant": "{{id}}", "rhythm": "dotted" """);
        Try(facade, $$""" "variant": "{{id}}", "semitones": 3 """);

        Assert.Equal("бас октавами, пунктир, в до миноре", Text(Assert.Single(Tries(facade)), "changes"));
        // Bar 1 dotted a minor third up; bar 2 starts from C1 and C2.
        Assert.Equal([(79, 180L), (78, 60L)], Variant(facade, id).Music.Notes.Take(2).Select(static note => (note.Pitch.MidiNumber, note.Span.Duration)));
        Assert.Equal([36, 48], Variant(facade, id).Music.Notes.Where(static note => note.Span.Onset.Value == 720 && note.Pitch.MidiNumber < 60).Select(static note => note.Pitch.MidiNumber));
        Assert.Equal("до минор", Text(Offers(facade, id).GetProperty("semitones"), "key"));
    }

    private static JsonElement Offers(MusicCoreFacade facade, string variant) => Call(facade, "drafts.tryOffers", $$"""{"draft": "d_0001", "variant": "{{variant}}"}""");

    [Fact]
    public void Changes_add_to_one_another_in_whatever_order_they_are_chosen_and_each_is_taken_back_alone()
    {
        MusicCoreFacade one = Elise(), other = Elise();
        string id = Try(one, """ "pattern": "leftChords" """);
        Try(one, $$""" "variant": "{{id}}", "rhythm": "dotted" """);
        Try(one, $$""" "variant": "{{id}}", "semitones": 3 """);
        Try(other, """ "semitones": 3 """);
        Try(other, $$""" "variant": "{{id}}", "rhythm": "dotted" """);
        Try(other, $$""" "variant": "{{id}}", "pattern": "leftChords" """);

        Assert.Equal(Played(one), Played(other));
        Assert.Equal("левая рука аккордами, пунктир, в до миноре", Text(Tries(one)[0], "changes"));
        Assert.True(Tries(one)[0].GetProperty("fits").GetBoolean());

        Try(one, $$""" "variant": "{{id}}", "pattern": "asWritten", "semitones": 0 """);
        MusicCoreFacade dotted = Elise();
        Try(dotted, """ "rhythm": "dotted" """);
        Assert.Equal(Played(dotted), Played(one));
        Try(one, $$""" "variant": "{{id}}", "rhythm": "asWritten" """);
        Assert.True(Lanes(one).GetProperty("plain").GetBoolean());

        (int, long, long)[] Played(MusicCoreFacade facade) => [.. Variant(facade, id).Music.Notes.Select(note => (note.Pitch.MidiNumber, note.Span.Onset.Value, note.Span.Duration))];
    }

    [Fact]
    public void Another_meter_keeps_notes_under_notes_with_its_own_bar_lines_and_does_not_fit_the_piece()
    {
        MusicCoreFacade facade = Elise();

        Try(facade, """ "name": "на 6/8", "rhythm": "otherMeter", "meter": [6, 8] """);

        JsonElement made = Tries(facade)[0];
        Assert.Equal(("на 6/8", "другой размер", "4 × 6/8", "beats"), (Text(made, "name"), Text(made, "changes"), Text(made, "size"), Text(made, "time")));
        Assert.False(made.GetProperty("fits").GetBoolean());
        Assert.Equal("В пьесе здесь 8 × 3/8. Эту пробу слушают и играют в черновике, в пьесу она не встанет.", Text(made, "reason"));
        Assert.Equal([(1, 0L, 1440L), (2, 1440L, 2880L)], made.GetProperty("bars").EnumerateArray().Take(2).Select(bar => (bar.GetProperty("number").GetInt32(), bar.GetProperty("at").GetInt64(), bar.GetProperty("atEnd").GetInt64())));
        Assert.Empty(Frames(made));
    }

    [Theory]
    [InlineData("longer", "16 × 3/8", 11040)]
    [InlineData("shorter", "4 × 3/8", 2760)]
    public void Twice_as_long_or_short_goes_at_its_own_pace(string rhythm, string size, long end)
    {
        MusicCoreFacade facade = Elise();

        Try(facade, $$""" "rhythm": "{{rhythm}}" """);

        JsonElement made = Tries(facade)[0];
        Assert.Equal((size, end, "own", false), (Text(made, "size"), made.GetProperty("end").GetInt64(), Text(made, "time"), made.GetProperty("fits").GetBoolean()));
        Assert.All(made.GetProperty("bars").EnumerateArray(), bar => Assert.False(bar.TryGetProperty("at", out _)));
    }

    [Fact]
    public void A_new_try_beside_the_one_as_written_brings_both_into_the_draft_and_copies_the_changes_of_the_try_it_is_from()
    {
        MusicCoreFacade facade = Elise();

        string copy = Try(facade, """ "copy": true """);
        Try(facade, $$""" "variant": "{{copy}}", "name": "аккорды", "pattern": "leftChords" """);
        Try(facade, $$""" "variant": "{{copy}}", "copy": true, "octave": 1 """);

        Assert.Equal([("", null), ("левая рука аккордами", "аккорды"), ("левая рука аккордами, на октаву выше", null)], Tries(facade).Select(row => (Text(row, "changes"), row.GetProperty("name").GetString())));
        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Assert.Equal(2, Tries(facade).Length);
    }

    [Fact]
    public void A_try_taken_away_leaves_its_copies_and_comes_back_with_undo()
    {
        MusicCoreFacade facade = Elise();
        string first = Try(facade, """ "pattern": "leftChords" """), copy = Try(facade, """ "variant": "v_0002", "copy": true """);

        Call(facade, "drafts.removeTry", $$"""{"draft": "d_0001", "variant": "{{first}}"}""");

        Assert.Equal([copy], Tries(facade).Select(row => Text(row, "variant")));
        Try(facade, $$""" "variant": "{{copy}}", "octave": 1 """);
        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Assert.Equal([first, copy], Tries(facade).Select(row => Text(row, "variant")));
        Assert.Equal("unavailable", Error(facade, "drafts.removeTry", """{"draft": "d_0001", "variant": "v_0001"}"""));
    }

    [Fact]
    public void What_the_notes_cannot_take_is_refused_in_words_and_changes_nothing()
    {
        MusicCoreFacade facade = Elise(bars: """{"first": 1, "last": 1}""");
        string before = facade.Call(1, "project.save");

        Assert.Equal("unavailable", Error(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, "pattern": "leftChords"}"""));
        Assert.Equal("unavailable", Error(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, "octave": 3, "semitones": 12}"""));
        Assert.Equal("badRequest", Error(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, "octave": 4}"""));
        Assert.Equal("badRequest", Error(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, "rhythm": "otherMeter"}"""));
        Assert.Equal(before, facade.Call(1, "project.save"));
    }

    [Fact]
    public void A_try_is_kept_in_the_file_as_any_variant_and_changes_on_after_it_is_opened_again()
    {
        MusicCoreFacade facade = Elise();
        string id = Try(facade, """ "pattern": "leftChords", "rhythm": "dotted" """);
        var again = new MusicCoreFacade();
        Json(again.Open("a.motiff.json", SavedFile(facade), """{"language": "ru"}"""));

        Assert.Equal(Lanes(facade).ToString(), Lanes(again).ToString());
        Try(again, $$""" "variant": "{{id}}", "rhythm": "asWritten" """);
        Assert.Equal("левая рука аккордами", Text(Tries(again)[0], "changes"));
    }

    [Fact]
    public void A_try_in_another_key_is_written_as_the_same_place_moved_by_the_piece()
    {
        MusicCoreFacade facade = Elise(), moved = Elise();
        string id = Try(facade, """ "semitones": 3 """);
        Call(moved, "drafts.transpose", $$"""{"draft": "d_0001", "place": "pl_0001", "semitones": 3, {{Now}}}""");

        Assert.Equal(Letters(moved, """{"draft": "d_0001"}"""), Letters(facade, $$"""{"draft": "d_0001", "variant": "{{id}}"}"""));
    }

    [Theory]
    [InlineData(""" "name": "mine" """, 3)]
    [InlineData(""" "semitones": 2 """, 5)]
    public void A_try_from_a_place_moved_before_is_written_as_the_place_moved_at_once(string change, int semitones)
    {
        MusicCoreFacade facade = Elise(), moved = Elise();
        Call(facade, "drafts.transpose", $$"""{"draft": "d_0001", "place": "pl_0001", "semitones": 3, {{Now}}}""");
        Call(moved, "drafts.transpose", $$"""{"draft": "d_0001", "place": "pl_0001", "semitones": {{semitones}}, {{Now}}}""");
        string id = Text(Call(facade, "drafts.try", $$"""{"draft": "d_0001", "variant": "result", {{change}}, {{Now}}}"""), "variant");

        Assert.Equal(Letters(moved, """{"draft": "d_0001"}"""), Letters(facade, $$"""{"draft": "d_0001", "variant": "{{id}}"}"""));
    }

    [Fact]
    public void A_place_made_longer_makes_its_tries_again_bar_under_bar()
    {
        MusicCoreFacade facade = Elise(bars: """{"first": 1, "last": 4}""");
        Try(facade, """ "pattern": "leftChords" """);

        Call(facade, "drafts.resize", $$"""{"draft": "d_0001", "place": "pl_0001", "bars": {"first": 1, "last": 8}, {{Now}}}""");

        Assert.Equal(("8 × 3/8", "left 2–4, left 6–8"), (Text(Tries(facade)[0], "size"), string.Join(", ", Frames(Tries(facade)[0]))));
    }

    /// <summary>The golden files, of every version since 17, whose piece has a draft.</summary>
    public static TheoryData<string> OldDrafts => [.. Directory.EnumerateFiles(Path.Combine(AppContext.BaseDirectory, "Golden"), "v*.motiff.json").Order(StringComparer.Ordinal)
        .Where(static path => JsonNode.Parse(File.ReadAllText(path))?["workspace"]?["drafts"] is JsonArray { Count: > 0 }).Select(static path => Path.GetFileName(path))];

    [Theory]
    [MemberData(nameof(OldDrafts))]
    public void Every_draft_of_an_older_file_opens_in_rows_changes_nothing_by_it_and_takes_a_try_from_each_row(string name)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open(name, File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", name)), """{"language": "ru"}"""));
        string before = facade.Call(1, "project.save");
        foreach (Draft draft in Saved(facade).Drafts)
        {
            foreach (DraftPlace place in draft.Places)
            {
                string at = $$""" "draft": "{{draft.Id}}", "place": "{{place.Id}}" """;
                JsonElement[] rows = [.. Call(facade, "drafts.lanes", $$"""{{{at}}}""").GetProperty("tries").EnumerateArray()];
                Assert.True(rows.Length >= Math.Max(1, place.Variants.Count - 1));
                Assert.Equal(before, facade.Call(1, "project.save"));
                foreach (JsonElement row in rows)
                {
                    string made = Text(Call(facade, "drafts.try", $$"""{{{at}}, "variant": "{{Text(row, "variant")}}", "semitones": 1, {{Now}}}"""), "variant");
                    Draft changed = Saved(facade).FindDraft(draft.Id)!;
                    Assert.Equal(draft.Steps.Count, changed.Steps.Count);
                    Assert.All(place.Variants, was => Assert.Equal(was.Music.Notes, changed.FindPlace(place.Id)!.Find(was.Id)!.Music.Notes));
                    Assert.NotNull(TryRecipe.Of(changed.FindPlace(place.Id)!.Find(made)!));
                    Call(facade, "drafts.undo", $$"""{{{at}}}""");
                }
            }
        }
    }

    private static string[] Letters(MusicCoreFacade facade, string opened)
    {
        int shown = Call(facade, "drafts.open", opened).GetProperty("piece").GetInt32();
        string mei = Text(Json(facade.Call(shown, "notation", "{}")), "mei");
        return [.. Regex.Matches(mei, """(pname|oct|accid|accid\.ges)="[^"]*""").Select(static match => match.Value)];
    }
}