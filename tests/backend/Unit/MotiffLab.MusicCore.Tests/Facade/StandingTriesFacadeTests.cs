using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Поставить в пьесу» and «Вернуть написанное» (build 1.37, #1148; brief 4.10.24) on bars 1–8 of Für Elise, the designer's own
/// place: the piece is read and heard with the try, its written notes stay, and whatever happens to the try happens there.
/// </summary>
public class StandingTriesFacadeTests
{
    private const string Now = """ "now": "2026-12-30T10:00:00Z" """;

    private const string Put = """{"draft": "d_0001", "variant": "v_0002", "now": "2026-12-30T11:00:00Z"}""";

    /// <summary>The place's start and end: bars 1–8, whose last is short: the upbeat back to bar 1 fills it.</summary>
    private const long From = 240, To = 5760;

    private static MusicCoreFacade Elise(string bars = """{"first": 1, "last": 8}""", string part = "all")
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "ru"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {{bars}}, "part": "{{part}}", {{Now}}}""");
        return facade;
    }

    private static JsonElement Try(MusicCoreFacade facade, string change) => Call(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, {{change}}}""");

    /// <summary>Für Elise with the left hand of bars 1–8 in chords put in the piece.</summary>
    private static MusicCoreFacade WithChords()
    {
        MusicCoreFacade facade = Elise();
        Try(facade, """ "pattern": "leftChords" """);
        Call(facade, "drafts.putIn", Put);
        return facade;
    }

    private static (int Pitch, long Onset, long Duration)[] Heard(MusicCoreFacade facade, string request = "{}") =>
        [.. Call(facade, "playback", request).GetProperty("notes").EnumerateArray().Select(note => (note.GetProperty("pitch").GetInt32(), note.GetProperty("onset").GetInt64(), note.GetProperty("duration").GetInt64())).Order()];

    private static string Mei(MusicCoreFacade facade, string request = "{}") => Call(facade, "notation", request).GetProperty("mei").GetString()!;

    /// <summary>What stands: "d_0001 v_0002 240–5760".</summary>
    private static string[] Standing(MusicCoreFacade facade) => [.. Call(facade, "drafts.standing").GetProperty("tries").EnumerateArray()
        .Select(each => $"{each.GetProperty("draft").GetString()} {each.GetProperty("variant").GetString()} {each.GetProperty("onset")}–{each.GetProperty("end")}")];

    private static string[] Stands(MusicCoreFacade facade) => [.. Call(facade, "drafts.lanes", """{"draft": "d_0001"}""").GetProperty("tries").EnumerateArray()
        .Where(each => each.GetProperty("stands").GetBoolean()).Select(each => each.GetProperty("variant").GetString()!)];

    [Fact]
    public void Where_a_try_stands_only_the_melody_is_offered_to_play_at_once()
    {
        MusicCoreFacade facade = WithChords();
        int Basses(long onset, long end) => Call(facade, "playback.now", $$"""{"span": {"onset": {{onset}}, "end": {{end}} } }""").GetProperty("basses").GetArrayLength();

        Assert.Equal(0, Basses(0, 2880));
        Assert.Equal(3, Basses(To, To + 2880));

        Call(facade, "drafts.takeOut", """{"draft": "d_0001"}""");

        Assert.Equal(3, Basses(0, 2880));
    }

    private static MusicCoreFacade Reopened(MusicCoreFacade facade)
    {
        var again = new MusicCoreFacade();
        Json(again.Open("elise.motiff.json", SavedFile(facade), """{"language": "ru"}"""));
        return again;
    }

    [Fact]
    public void A_try_put_in_sounds_and_reads_in_its_bars_alone_and_the_written_notes_stay()
    {
        MusicCoreFacade facade = Elise();
        var written = Heard(facade);
        Try(facade, """ "pattern": "leftChords" """);
        Assert.Equal(written, Heard(facade));

        Call(facade, "drafts.putIn", Put);

        var heard = Heard(facade);
        Assert.NotEqual(written, heard);
        Assert.Equal(written.Where(note => note.Onset is < From or >= To), heard.Where(note => note.Onset is < From or >= To));
        Assert.Equal(Heard(facade, """{"hands": "right"}"""), Heard(facade, """{"hands": "right", "written": true}"""));
        Assert.Equal(written, Heard(facade, """{"written": true}"""));
        Assert.Equal(heard.Length, Call(facade, "roll").GetProperty("ids").GetArrayLength());
        Assert.Contains("t240_", Mei(facade), StringComparison.Ordinal);
        Assert.DoesNotContain("t240_", Mei(facade, """{"written": true}"""), StringComparison.Ordinal);
        Assert.Contains(Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 8}}""").GetProperty("notes").EnumerateArray(), note => note.GetProperty("id").GetString()!.StartsWith("t240_", StringComparison.Ordinal));
        Assert.Equal(["d_0001 v_0002 240–5760"], Standing(facade));
        Assert.Equal(["v_0002"], Stands(facade));
    }

    [Fact]
    public void The_rhythm_shown_and_tapped_is_of_the_try_in_the_chosen_place_too()
    {
        MusicCoreFacade facade = Elise();
        Call(facade, "select", """{"bars": {"first": 1, "last": 8}}""");
        string written = Call(facade, "rhythm.hands").ToString(), count = Call(facade, "rhythm.count").ToString();
        Try(facade, """ "pattern": "leftChords" """);

        Call(facade, "drafts.putIn", Put);

        JsonElement hands = Call(facade, "rhythm.hands");
        Assert.NotEqual(written, hands.ToString());
        Assert.Equal(hands.GetProperty("left").ToString(), Call(facade, "rhythm.hands", """{"span": {"onset": 240, "end": 5760}}""").GetProperty("left").ToString());
        Call(facade, "drafts.takeOut", """{"draft": "d_0001"}""");
        Assert.Equal((written, count), (Call(facade, "rhythm.hands").ToString(), Call(facade, "rhythm.count").ToString()));
    }

    [Fact]
    public void It_stands_when_the_piece_is_opened_again_and_the_file_names_it_without_its_notes()
    {
        MusicCoreFacade facade = WithChords();

        MusicCoreFacade again = Reopened(facade);

        Assert.Equal(Heard(facade), Heard(again));
        Assert.Equal(Mei(facade), Mei(again));
        Assert.Equal(["d_0001 v_0002 240–5760"], Standing(again));
        Assert.Equal("""{"onset":240,"duration":5520,"draft":"d_0001","place":"pl_0001","variant":"v_0002","at":"2026-12-30T11:00:00.0000000\u002B00:00"}""", Assert.Single(Saved(again).Tries).Raw);
        Assert.Equal(28, ProjectFile.Version);
    }

    [Fact]
    public void Taken_out_the_written_notes_are_back_at_once_and_the_try_stays_in_the_draft()
    {
        MusicCoreFacade facade = Elise();
        (var written, string page) = (Heard(facade), Mei(facade));
        Try(facade, """ "pattern": "leftChords" """);
        Call(facade, "drafts.putIn", Put);

        JsonElement answer = Call(facade, "drafts.takeOut", """{"draft": "d_0001", "place": "pl_0001"}""");

        Assert.Equal("v_0002", Assert.Single(answer.GetProperty("taken").EnumerateArray()).GetProperty("variant").GetString());
        Assert.Equal((written.Length, page), (Heard(facade).Length, Mei(facade)));
        Assert.Equal(written, Heard(facade));
        Assert.Empty(Standing(facade));
        Assert.NotNull(Saved(facade).FindDraft("d_0001")!.Places[0].Find("v_0002"));
    }

    [Fact]
    public void Changed_in_the_draft_it_changes_in_the_piece_and_where_it_no_longer_fits_the_written_notes_are_back_until_undo()
    {
        MusicCoreFacade facade = WithChords();
        string before = Music();
        var chords = Heard(facade);

        Assert.False(Try(facade, """ "variant": "v_0002", "octave": 1 """).GetProperty("returned").GetBoolean());
        var higher = Heard(facade);
        Assert.NotEqual(chords, higher);
        Assert.NotEqual(before, Music());

        Assert.True(Try(facade, """ "variant": "v_0002", "meter": [6, 8] """).GetProperty("returned").GetBoolean());
        Assert.Equal(Heard(facade, """{"written": true}"""), Heard(facade));
        Assert.Empty(Saved(facade).Tries);

        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Assert.Equal(higher, Heard(facade));
        Assert.Equal(["v_0002"], Stands(facade));

        string Music() => Call(facade, "drafts.standing").GetProperty("tries")[0].GetProperty("music").GetString()!;
    }

    [Fact]
    public void A_try_or_a_draft_taken_away_leaves_the_piece_and_comes_back_with_it()
    {
        MusicCoreFacade facade = WithChords();
        var chords = Heard(facade);

        Assert.True(Call(facade, "drafts.removeTry", """{"draft": "d_0001", "variant": "v_0002"}""").GetProperty("returned").GetBoolean());
        Assert.Empty(Saved(facade).Tries);
        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Assert.Equal(chords, Heard(facade));

        Call(facade, "drafts.remove", """{"draft": "d_0001"}""");
        Assert.Empty(Saved(facade).Tries);
        Assert.Equal(Heard(facade, """{"written": true}"""), Heard(facade));
    }

    [Fact]
    public void Another_try_over_the_same_bars_takes_its_place_and_undo_of_the_first_never_displaces_it()
    {
        MusicCoreFacade facade = WithChords();
        Try(facade, """ "copy": true, "octave": 1 """);
        Try(facade, """ "variant": "v_0002", "meter": [6, 8] """);
        Call(facade, "drafts.putIn", """{"draft": "d_0001", "variant": "v_0003", "now": "2026-12-30T12:00:00Z"}""");
        Assert.Equal(["v_0003"], Stands(facade));

        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Assert.Equal(["v_0003"], Stands(facade));

        Call(facade, "drafts.putIn", Put);
        Assert.Equal(["d_0001 v_0002 240–5760"], Standing(facade));
        Assert.NotNull(Saved(facade).FindDraft("d_0001")!.Places[0].Find("v_0003"));
    }

    [Fact]
    public void A_try_of_other_bars_is_refused_in_the_words_of_its_card()
    {
        MusicCoreFacade facade = Elise();
        Try(facade, """ "meter": [6, 8] """);

        JsonElement refused = Json(facade.Call(1, "drafts.putIn", Put));

        Assert.Equal(("unavailable", "В пьесе здесь 8 × 3/8. Эту пробу слушают и играют в черновике, в пьесу она не встанет."), (refused.GetProperty("error").GetString(), refused.GetProperty("message").GetString()));
        Assert.Empty(Standing(facade));
    }

    [Fact]
    public void The_first_try_put_in_as_written_comes_into_the_draft_and_its_next_change_is_heard()
    {
        MusicCoreFacade facade = Elise();
        var written = Heard(facade);

        string put = Call(facade, "drafts.putIn", """{"draft": "d_0001", "variant": "v_0001", "now": "2026-12-30T11:00:00Z"}""").GetProperty("variant").GetString()!;

        Assert.Equal("v_0002", put);
        Assert.Equal(["v_0002"], Stands(facade));
        Assert.Equal(written, Heard(facade));
        Try(facade, """ "variant": "v_0002", "pattern": "leftChords" """);
        Assert.NotEqual(written, Heard(facade));
    }

    [Fact]
    public void A_try_of_one_hand_leaves_the_other_as_written()
    {
        MusicCoreFacade facade = Elise(part: "right");
        Try(facade, """ "octave": 1 """);

        Call(facade, "drafts.putIn", Put);

        Assert.Equal(Heard(facade, """{"hands": "left", "written": true}"""), Heard(facade, """{"hands": "left"}"""));
        Assert.Equal(Heard(facade, """{"hands": "right", "written": true}""").Select(note => note.Onset is >= From and < To ? note with { Pitch = note.Pitch + 12 } : note).Order(), Heard(facade, """{"hands": "right"}"""));
    }

    [Theory]
    [InlineData(0, "3f", "0", "D♯ F♯")]
    [InlineData(2, "1f", "2s", "")]
    public void A_try_in_another_key_has_its_signature_and_the_piece_has_its_own_back_after_it(int shown, string over, string after, string letters)
    {
        MusicCoreFacade facade = Elise();
        Try(facade, """ "semitones": 3 """);
        Call(facade, "drafts.putIn", Put);

        string mei = Mei(facade, $$"""{"semitones": {{shown}}}""");

        // The piece's own signature at the start, the try's over bars 1–8 and the piece's again.
        string[] signatures = [.. Regex.Matches(mei, "key(?:\\.|)sig=\"([^\"]+)\"").Select(match => match.Groups[1].Value)];
        Assert.Equal([after, over, after], Runs(signatures).Take(3));
        if (letters.Length > 0)
        {
            // Für Elise's D♯ is F♯ in C minor, not the G♭ its signature would give.
            Assert.Contains("F♯", Named(2), StringComparison.Ordinal);
            Assert.DoesNotContain("G♭", Named(2), StringComparison.Ordinal);
            Assert.Contains("D♯", Named(16), StringComparison.Ordinal);
        }

        string Named(int last) => string.Join(' ', Call(facade, "reading.anchors", $$"""{"bars": {"first": {{last - 1}}, "last": {{last}}}, "semitones": {{shown}}}""").GetProperty("notes").EnumerateArray().Select(note => note.GetProperty("name").GetString()));

        static IEnumerable<string> Runs(string[] each) => each.Where((value, index) => index == 0 || value != each[index - 1]);
    }

    [Fact]
    public void The_place_chosen_holds_the_notes_the_score_shows_there()
    {
        MusicCoreFacade facade = WithChords();
        HashSet<string> page = [.. Call(facade, "roll").GetProperty("ids").EnumerateArray().Select(id => id.GetString()!)];

        string[] chosen = [.. Call(facade, "select", """{"bars": {"first": 1, "last": 8}}""").GetProperty("selection").GetProperty("noteIds").EnumerateArray().Select(id => id.GetString()!)];
        string[] after = [.. Call(facade, "select", """{"bars": {"first": 9, "last": 10}}""").GetProperty("selection").GetProperty("noteIds").EnumerateArray().Select(id => id.GetString()!)];

        Assert.All(chosen, id => Assert.Contains(id, page));
        Assert.Contains(chosen, id => id.StartsWith("t240_", StringComparison.Ordinal));
        Assert.Contains(chosen, id => !id.StartsWith("t240_", StringComparison.Ordinal));
        Assert.DoesNotContain(after, id => id.StartsWith("t240_", StringComparison.Ordinal));
        Call(facade, "understand");
    }

    [Theory]
    [InlineData(240, 5760)]
    [InlineData(1680, 3120)]
    public void The_place_chosen_holds_the_notes_a_try_only_adds(long from, long to)
    {
        MusicCoreFacade facade = Elise();
        Try(facade, """ "pattern": "bassOctaves" """);
        Call(facade, "drafts.putIn", Put);
        JsonElement roll = Call(facade, "roll");
        long[] packed = [.. roll.GetProperty("notes").EnumerateArray().Select(static value => value.GetInt64())];
        int each = packed.Length / roll.GetProperty("ids").GetArrayLength();
        string[] page = [.. roll.GetProperty("ids").EnumerateArray().Where((_, index) => packed[index * each] >= from && packed[index * each] < to).Select(id => id.GetString()!).Order(StringComparer.Ordinal)];

        string[] chosen = [.. Call(facade, "select", $$"""{"span": {"onset": {{from}}, "end": {{to}} } }""").GetProperty("selection").GetProperty("noteIds").EnumerateArray().Select(id => id.GetString()!).Order(StringComparer.Ordinal)];

        Assert.Contains(chosen, id => id.EndsWith("~o", StringComparison.Ordinal));
        Assert.Equal(page, chosen);
    }

    [Fact]
    public void A_note_of_the_try_picked_chooses_its_bar_and_one_it_replaced_is_still_known()
    {
        MusicCoreFacade facade = WithChords();
        HashSet<string> page = [.. Call(facade, "roll").GetProperty("ids").EnumerateArray().Select(id => id.GetString()!)];
        string replaced = Call(facade, "roll", """{"written": true}""").GetProperty("ids").EnumerateArray().Select(id => id.GetString()!).First(id => !page.Contains(id));
        Call(facade, "select", $$"""{"notes": ["{{replaced}}"], "picked": true}""");
        string note = Call(facade, "roll").GetProperty("ids").EnumerateArray().Select(id => id.GetString()!).First(id => id.StartsWith("t240_", StringComparison.Ordinal));

        JsonElement chosen = Call(facade, "select", $$"""{"notes": ["{{note}}"], "picked": true}""").GetProperty("selection");

        Assert.Contains(note, chosen.GetProperty("noteIds").EnumerateArray().Select(id => id.GetString()));
        Assert.Equal(chosen.GetProperty("firstBar").GetInt32(), chosen.GetProperty("lastBar").GetInt32());
        Call(facade, "understand");
    }

    [Theory]
    [InlineData("d_9", "pl_0001", "v_0002")]
    [InlineData("d_0001", "pl_9", "v_0002")]
    [InlineData("d_0001", "pl_0001", "v_9")]
    [InlineData("d_0001", "pl_0001", "v_0003")]
    public void An_entry_whose_try_is_gone_or_fits_no_more_is_read_as_none_and_kept(string draft, string place, string variant)
    {
        MusicCoreFacade facade = WithChords();
        Try(facade, """ "copy": true, "rhythm": "longer" """);
        string file = Encoding.UTF8.GetString(SavedFile(facade));
        var again = new MusicCoreFacade();

        again.Open("elise.motiff.json", Encoding.UTF8.GetBytes(Regex.Replace(file, """
            "draft":\s*"d_0001",\s*"place":\s*"pl_0001",\s*"variant":\s*"v_0002"
            """.Trim(), $$""" "draft": "{{draft}}", "place": "{{place}}", "variant": "{{variant}}" """)), """{"language": "ru"}""");

        Assert.Empty(Standing(again));
        Assert.Equal(Heard(facade, """{"written": true}"""), Heard(again));
        Assert.Equal((draft, place, variant), Assert.Single(Saved(again).Tries).Named());
    }

    [Fact]
    public void A_piece_of_a_later_build_is_heard_with_its_try_and_none_is_put_in_or_taken_out()
    {
        string file = Encoding.UTF8.GetString(SavedFile(WithChords()));
        var later = new MusicCoreFacade();

        later.Open("elise.motiff.json", Encoding.UTF8.GetBytes(Regex.Replace(file, "\"version\":\\s*\\d+", "\"version\": 30")), """{"language": "ru"}""");

        Assert.Equal(["d_0001 v_0002 240–5760"], Standing(later));
        Assert.Equal("readOnly", Error(later, "drafts.takeOut", """{"draft": "d_0001"}"""));
        Assert.Equal("readOnly", Error(later, "drafts.putIn", Put));
    }
}