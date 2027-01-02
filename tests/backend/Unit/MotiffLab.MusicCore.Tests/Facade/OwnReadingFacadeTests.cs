using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.OwnReadingTests;
using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The musician's own chords, keys and sections through the facade (brief 4.6.4, 4.7.17; decision record 0046): each set,
/// changed and cleared in one step that answers the state before it for Undo, an older place giving way said in words,
/// the same notes elsewhere only offered, and everything named in the key shown and kept in the piece's own.
/// </summary>
public class OwnReadingFacadeTests
{
    private const int Bar = 720;

    private readonly MusicCoreFacade _facade = Elise("ru");

    /// <summary>The example the app carries («К Элизе»), opened as piece 1.</summary>
    internal static MusicCoreFacade Elise(string language)
    {
        var facade = new MusicCoreFacade();
        byte[] file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Assert.Equal(1, Json(facade.Open("FurElise.musicxml", file, $$"""{"id": "p_elise", "language": "{{language}}"}""")).GetProperty("piece").GetInt32());
        return facade;
    }

    /// <summary>Bars of «К Элизе» as {"onset", "end"}: a pickup of an eighth, then bars of 3/8; in bar 8, the first repeat's end, a bar of two eighths.</summary>
    internal static (long Onset, long End) Bars(int first, int last) => (At(first), At(last + 1));

    private static long At(int bar) => bar == 0 ? 0 : bar <= 8 ? 240 + ((bar - 1) * Bar) : 240 + (7 * Bar) + 480 + ((bar - 9) * Bar);

    internal static string Place(int first, int last) => Bars(first, last) is var (onset, end) ? $$"""{"onset": {{onset}}, "end": {{end}} }""" : "";

    internal static string Set(string root, string type, params int[] bars) =>
        $$"""{"chord": {"places": [{{string.Join(", ", bars.Select(static bar => Place(bar, bar)))}}], "step": {{"CDEFGAB".IndexOf(root, StringComparison.Ordinal)}}, "alter": 0, "type": "{{type}}"}, "now": "2026-12-23T09:00:00Z"}""";

    internal static string Section(int first, int last, string? name) =>
        Bars(first, last) is var (onset, end) ? $$"""{"section": {"onset": {{onset}}, "end": {{end}}, "name": {{JsonSerializer.Serialize(name)}} } }""" : "";

    private JsonElement Edit(string request) => Call(_facade, "ownReading.edit", request);

    private JsonElement Undo(JsonElement step) =>
        Edit($$"""{"restore": {{step.GetProperty("previous").GetRawText()}}, "expected": {{step.GetProperty("state").GetRawText()}} }""");

    private static (int, int, string)[] Chords(JsonElement answer) => [.. answer.GetProperty("chords").EnumerateArray().Select(static chord => (
        chord.GetProperty("firstBar").GetInt32(), chord.GetProperty("lastBar").GetInt32(), chord.GetProperty("symbol").GetString()!))];

    private static (int, int, string?)[] Sections(JsonElement answer) => [.. answer.GetProperty("sections").EnumerateArray().Select(static section => (
        section.GetProperty("firstBar").GetInt32(), section.GetProperty("lastBar").GetInt32(), section.GetProperty("name").GetString()))];

    private static string[] GaveWay(JsonElement answer, string text = "text") => [.. answer.GetProperty("gaveWay").EnumerateArray().Select(place => place.GetProperty(text).GetString()!)];

    [Fact]
    public void A_piece_opens_with_nothing_of_the_musicians()
    {
        JsonElement none = Call(_facade, "ownReading");

        Assert.All(["chords", "keys", "sections", "meters"], list => Assert.Empty(none.GetProperty(list).EnumerateArray()));
        Assert.Equal(JsonValueKind.Null, none.GetProperty("tempo").ValueKind);
        Assert.Equal("""{"chords":[],"keys":[],"sections":[],"waiting":[]}""", none.GetProperty("state").GetRawText().Replace(" ", "", StringComparison.Ordinal).ReplaceLineEndings(""));
    }

    [Fact]
    public void A_place_inside_a_bar_goes_by_its_address()
    {
        long bar = Bars(4, 4).Onset;

        JsonElement answer = Edit($$"""{"section": {"onset": {{bar + 240}}, "end": {{bar + Bar}}, "name": "Тема"} }""");

        JsonElement section = Assert.Single(answer.GetProperty("sections").EnumerateArray());
        Assert.Equal("4.2–4.3", section.GetProperty("address").GetString());
        Assert.NotEqual("4.2–4.3", section.GetProperty("addressSpoken").GetString());
    }

    [Fact]
    public void In_other_notes_a_section_renamed_keeps_its_place_and_undo_puts_back_what_waits_there()
    {
        const int bar = 4 * 480;
        Project piece = FollowedWorkTests.Piece("C4 E4 G4 C5 | D4 F4 A4 D5 | B4 A4 G4 F4", "C4 E4 G4 C5 | D4 F4 A4 D5") with
        {
            OwnReading = OwnReading.Of(
                [Chord(2 * bar, 3 * bar, 'G')], [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Major)), new OwnKey(new Tick(2 * bar), new MusicalKey(1, KeyMode.Major))], [new OwnSection(Span(bar, 3 * bar), "Тема")]),
        };
        var facade = new MusicCoreFacade();
        facade.Open("a.motiff.json", ProjectFile.Write(piece));
        Call(facade, "sources.makeWorking", """{"id": "n_2"}""");

        JsonElement there = Call(facade, "ownReading").GetProperty("state");
        JsonElement cleared = Call(facade, "ownReading.edit", """{"clearKey": {}}""");
        Assert.Equal(["chord"], cleared.GetProperty("state").GetProperty("waiting").EnumerateArray().Select(static word => word.GetProperty("kind").GetString()));
        JsonElement undone = Call(facade, "ownReading.edit", $$"""{"restore": {{cleared.GetProperty("previous").GetRawText()}}, "expected": {{cleared.GetProperty("state").GetRawText()}} }""");
        Assert.Equal(there.GetRawText(), undone.GetProperty("state").GetRawText());

        Call(facade, "ownReading.edit", $$"""{"section": {"onset": {{bar}}, "end": {{2 * bar}}, "was": {{bar}}, "name": "Середина"} }""");
        Call(facade, "sources.makeWorking", """{"id": "n_1"}""");

        JsonElement back = Call(facade, "ownReading");
        Assert.Equal([(2, 3, "Середина")], Sections(back));
        Assert.Equal([(3, 3, "G")], Chords(back));
        Assert.Equal(2, back.GetProperty("keys").GetArrayLength());
        Assert.Empty(back.GetProperty("state").GetProperty("waiting").EnumerateArray());
    }

    [Fact]
    public void A_chord_the_app_did_not_name_is_set_and_the_same_notes_elsewhere_are_only_offered()
    {
        // O-05: «Те же ноты, ми и си. Ещё в 2 местах. 51. без имени, 95. без имени».
        JsonElement set = Edit(Set("E", "major", 13));

        Assert.Equal([(13, 13, "E")], Chords(set));
        Assert.Equal("ми, мажорное трезвучие", set.GetProperty("chords")[0].GetProperty("name").GetString());
        JsonElement sheet = Call(_facade, "ownReading.chord", $$"""{"place": {{Place(13, 13)}} }""");
        Assert.Equal(["E", "B"], sheet.GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("name").GetString()));
        Assert.Equal(JsonValueKind.Null, sheet.GetProperty("app").ValueKind);
        Assert.Equal("E", sheet.GetProperty("own").GetProperty("symbol").GetString());
        Assert.Equal([(51, null), (95, null)], sheet.GetProperty("same").EnumerateArray().Select(static place => (place.GetProperty("firstBar").GetInt32(), place.GetProperty("app").GetString())));
        // The offer changed nothing; the places tapped are set together, one step.
        Assert.Equal([(13, 13, "E")], Chords(Call(_facade, "ownReading")));
        JsonElement both = Edit(Set("E", "major", 51, 95));
        Assert.Equal([(13, 13, "E"), (51, 51, "E"), (95, 95, "E")], Chords(both));
        Assert.Empty(Call(_facade, "ownReading.chord", $$"""{"place": {{Place(13, 13)}} }""").GetProperty("same").EnumerateArray());
        Assert.Equal([(13, 13, "E")], Chords(Undo(both)));
    }

    [Theory]
    [InlineData(8, 5, "minor", "Звучат только A и E. Третьего звука нет, поэтому приложение не дало аккорду имя.")]
    [InlineData(13, 2, "major", "Звучат только E и B. Третьего звука нет, поэтому приложение не дало аккорду имя.")]
    [InlineData(3, 2, "major", "Приложение читает здесь E.")]
    public void A_chords_sheet_says_why_it_has_no_name_and_opens_with_a_chord_to_change(int bar, int step, string type, string why)
    {
        JsonElement sheet = Call(_facade, "ownReading.chord", $$"""{"place": {{Place(bar, bar)}} }""");

        Assert.Equal(why, sheet.GetProperty("why").GetString());
        Assert.Equal((step, 0, type), First(sheet));
        Assert.Equal(10, sheet.GetProperty("types").GetArrayLength());
        int[] sounding = [.. sheet.GetProperty("sounding").EnumerateArray().Select(static midi => midi.GetInt32())];
        Assert.Equal(sounding.Distinct().Order(), sounding);
        Assert.Equal(sheet.GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("pitchClass").GetInt32()).Order(), sounding.Select(static midi => midi % 12).Distinct().Order());
    }

    [Fact]
    public void A_chords_sheet_opens_with_the_musicians_chord_and_in_the_key_shown()
    {
        Edit(Set("F", "major7", 8));

        JsonElement up = Call(_facade, "ownReading.chord", $$"""{"place": {{Place(8, 8)}}, "semitones": 2}""");

        Assert.Equal((4, 0, "major7"), First(up));
        Assert.StartsWith("Звучат только B и F♯.", up.GetProperty("why").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void The_round_says_which_chord_is_the_musicians()
    {
        Edit(Set("A", "minor", 8));

        JsonElement[] bars = [.. Call(_facade, "playback.chords", $$"""{"span": {{Place(7, 8)}} }""").GetProperty("bars").EnumerateArray()];

        Assert.Equal([false, true], bars.Select(static bar => bar.GetProperty("own").GetBoolean()));
        Assert.Equal("Am", bars[1].GetProperty("symbol").GetString());
    }

    private static (int, int, string?) First(JsonElement sheet) => sheet.GetProperty("first") is var first
        ? (first.GetProperty("step").GetInt32(), first.GetProperty("alter").GetInt32(), first.GetProperty("type").GetString()) : default;

    [Fact]
    public void A_place_with_the_same_notes_and_another_chord_of_the_musicians_is_offered_with_it()
    {
        Edit(Set("C", "major", 51));
        Edit(Set("E", "major", 13));

        JsonElement sheet = Call(_facade, "ownReading.chord", $$"""{"place": {{Place(13, 13)}} }""");

        Assert.Equal([(51, "C"), (95, null)], sheet.GetProperty("same").EnumerateArray().Select(static place => (place.GetProperty("firstBar").GetInt32(), place.GetProperty("own").GetString())));
    }

    [Fact]
    public void A_chord_taken_off_leaves_the_apps_reading_as_it_was()
    {
        string before = Call(_facade, "ownReading.chord", $$"""{"place": {{Place(2, 2)}} }""").GetRawText();
        Assert.Equal("Am", Json(before).GetProperty("app").GetString());

        Edit(Set("C", "major", 2));
        Assert.Equal("Am", Call(_facade, "ownReading.chord", $$"""{"place": {{Place(2, 2)}} }""").GetProperty("app").GetString());

        Assert.Empty(Chords(Edit($$"""{"clearChord": {{Place(2, 2)}} }""")));
        Assert.Equal(before, Call(_facade, "ownReading.chord", $$"""{"place": {{Place(2, 2)}} }""").GetRawText());
    }

    [Fact]
    public void A_key_is_named_for_the_whole_piece_or_from_a_place_on_and_cleared()
    {
        JsonElement whole = Edit("""{"key": {"fifths": 0, "mode": "minor"}}""");
        JsonElement key = Assert.Single(whole.GetProperty("keys").EnumerateArray());
        Assert.Equal(("ля минор", true, 0L), (key.GetProperty("name").GetString(), key.GetProperty("whole").GetBoolean(), key.GetProperty("from").GetInt64()));

        JsonElement later = Edit($$"""{"key": {"from": {{Bars(24, 24).Onset}}, "fifths": -1, "mode": "major"} }""");
        Assert.Equal([(0, "ля минор", false), (24, "фа мажор", false)], later.GetProperty("keys").EnumerateArray().Select(static each => (each.GetProperty("bar").GetInt32(), each.GetProperty("name").GetString()!, each.GetProperty("whole").GetBoolean())));

        Assert.Single(Edit($$"""{"clearKey": {"from": {{Bars(24, 24).Onset}} } }""").GetProperty("keys").EnumerateArray());
        JsonElement cleared = Edit("""{"clearKey": {}}""");
        Assert.Empty(cleared.GetProperty("keys").EnumerateArray());
        Assert.Single(Undo(cleared).GetProperty("keys").EnumerateArray());
    }

    [Fact]
    public void A_section_over_an_older_one_makes_it_give_way_which_the_answer_says_and_undo_takes_back()
    {
        Edit(Section(1, 23, "Тема"));
        JsonElement two = Edit(Section(24, 39, null));
        Assert.Equal([(1, 23, "Тема"), (24, 39, null)], Sections(two));
        Assert.Empty(GaveWay(two));

        JsonElement over = Edit(Section(23, 40, "Середина"));

        Assert.Equal([(1, 22, "Тема"), (23, 40, "Середина")], Sections(over));
        Assert.Equal(["Раздел «Тема» уступил место новому и остался в 1–22.", "Раздел в 24–39 заменён новым."], GaveWay(over));
        Assert.Equal("Раздел «Тема» уступил место новому и остался в тактах 1–22.", GaveWay(over, "spoken")[0]);
        Assert.Equal(two.GetProperty("state").GetRawText(), Undo(over).GetProperty("state").GetRawText());
    }

    [Fact]
    public void A_section_is_renamed_moved_and_removed_and_two_may_bear_one_name()
    {
        Edit(Section(1, 23, "Тема"));
        Edit(Section(40, 61, "Тема"));
        (long onset, long end) = Bars(40, 60);

        JsonElement moved = Edit($$"""{"section": {"was": {{onset}}, "onset": {{onset}}, "end": {{end}} } }""");
        Assert.Equal([(1, 23, "Тема"), (40, 60, "Тема")], Sections(moved));
        Assert.Empty(GaveWay(moved));

        Assert.Equal([(1, 23, "Тема"), (40, 60, null)], Sections(Edit($$"""{"section": {"was": {{onset}}, "onset": {{onset}}, "end": {{end}}, "name": " "} }""")));
        Assert.Equal([(1, 23, "Тема")], Sections(Edit($$"""{"removeSection": {{onset}} }""")));
        Assert.Equal("badRequest", Error(_facade, "ownReading.edit", $$"""{"removeSection": {{onset}} }"""));
        // An upbeat: a section starts and ends where the musician puts it, not at a bar's line.
        Edit($$"""{"section": {"onset": {{end + 240}}, "end": {{end + 960}} } }""");
        Assert.Equal(end + 240, Call(_facade, "ownReading").GetProperty("sections")[1].GetProperty("onset").GetInt64());
    }

    [Fact]
    public void A_step_whose_reading_changed_since_is_not_undone()
    {
        JsonElement step = Edit(Set("E", "major", 13));
        Edit("""{"key": {"fifths": 0, "mode": "minor"}}""");

        JsonElement refused = Json(_facade.Call(1, "ownReading.edit", $$"""{"restore": {{step.GetProperty("previous").GetRawText()}}, "expected": {{step.GetProperty("state").GetRawText()}} }"""));

        Assert.Equal("unavailable", refused.GetProperty("error").GetString());
        Assert.Equal("Ваши аккорды, тональность или разделы с тех пор изменились, этот шаг уже не отменить.", refused.GetProperty("message").GetString());
        Assert.Single(Chords(Call(_facade, "ownReading")));
    }

    [Fact]
    public void In_another_key_the_chords_and_the_key_are_named_as_shown_and_kept_as_the_piece_is()
    {
        Edit("""{"key": {"fifths": -3, "mode": "minor"}, "semitones": 3}""");
        JsonElement shown = Edit(Set("G", "major", 13)[..^1] + """, "semitones": 3}""");

        Assert.Equal([(13, 13, "G")], Chords(shown));
        Assert.Equal("до минор", shown.GetProperty("keys")[0].GetProperty("name").GetString());
        JsonElement written = Call(_facade, "ownReading");
        Assert.Equal([(13, 13, "E")], Chords(written));
        Assert.Equal("ля минор", written.GetProperty("keys")[0].GetProperty("name").GetString());
        JsonElement sheet = Call(_facade, "ownReading.chord", $$"""{"place": {{Place(13, 13)}}, "semitones": 3}""");
        Assert.Equal(["G", "D"], sheet.GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("name").GetString()));
        Assert.Equal("Cm", Call(_facade, "ownReading.chord", $$"""{"place": {{Place(2, 2)}}, "semitones": 3}""").GetProperty("app").GetString());
    }

    /// <summary>A chord's letter moves with the page's key signature: E♭ major a semitone up is written in E major, B♭ major in C♭.</summary>
    [Theory]
    [InlineData(-3, 1, "E", -1, "E♭", "E")]
    [InlineData(-3, 1, "B", -1, "B♭", "B")]
    [InlineData(-5, 3, "D", -1, "D♭", "E")]
    [InlineData(-4, 1, "E", -1, "E♭", "E")]
    [InlineData(-2, 1, "F", 0, "F", "G♭")]
    [InlineData(4, -1, "G", 1, "G♯", "G")]
    [InlineData(0, 6, "F", 0, "F", "B")]
    public void In_another_key_a_chord_is_written_on_the_letter_the_notes_are(int fifths, int semitones, string root, int alter, string kept, string shown)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("piece.musicxml", System.Text.Encoding.UTF8.GetBytes($"""
            <score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1"><measure number="1">
            <attributes><divisions>1</divisions><key><fifths>{fifths}</fifths><mode>major</mode></key><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>G</sign><line>2</line></clef></attributes>
            <note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration><type>whole</type></note></measure></part></score-partwise>
            """), """{"language": "en"}"""));
        static string Named(string step, int alter, string more) =>
            $$"""{"chord": {"places": [{"onset": 0, "end": 1920}], "step": {{"CDEFGAB".IndexOf(step, StringComparison.Ordinal)}}, "alter": {{alter}}, "type": "major"}, "now": "2026-12-23T09:00:00Z"{{more}} }""";

        Assert.Equal([(1, 1, kept)], Chords(Call(facade, "ownReading.edit", Named(root, alter, ""))));
        Assert.Equal([(1, 1, shown)], Chords(Call(facade, "ownReading", $$"""{"semitones": {{semitones}} }""")));

        // Set as it is shown there, it is kept on the letter it had.
        Call(facade, "ownReading.edit", Named(shown[..1], shown.EndsWith('♯') ? 1 : shown.EndsWith('♭') ? -1 : 0, $$""", "semitones": {{semitones}}"""));
        Assert.Equal([(1, 1, kept)], Chords(Call(facade, "ownReading")));
    }

    [Fact]
    public void The_reading_is_saved_with_the_piece_and_there_when_it_is_opened_again()
    {
        JsonElement set = Edit(Set("E", "major", 13));

        var again = new MusicCoreFacade();
        Json(again.Open("piece.motiff.json", SavedFile(_facade), """{"language": "en"}"""));

        JsonElement read = Call(again, "ownReading");
        Assert.Equal(set.GetProperty("state").GetRawText(), read.GetProperty("state").GetRawText());
        Assert.Equal("E, major triad", read.GetProperty("chords")[0].GetProperty("name").GetString());
        Assert.Equal(["The chord E in 13. is replaced by the new one."], GaveWay(Call(again, "ownReading.edit", $$"""{"chord": {"places": [{{Place(12, 14)}}], "step": 5, "type": "minor"} }""")));
    }

    [Theory]
    [InlineData("""{}""")]
    [InlineData("""{"chord": {"step": 2, "type": "major"}}""")]
    [InlineData("""{"chord": {"places": [{"onset": 0, "end": 99999999}], "step": 2, "type": "major"}}""")]
    [InlineData("""{"chord": {"places": [{"onset": 0, "end": 240}], "step": 7, "type": "major"}}""")]
    [InlineData("""{"chord": {"places": [{"onset": 0, "end": 240}], "step": 2, "type": "major9"}}""")]
    [InlineData("""{"chord": {"places": [7], "step": 2, "type": "major"}}""")]
    [InlineData("""{"clearChord": {"onset": 240, "end": 240}}""")]
    [InlineData("""{"key": {"fifths": 8, "mode": "minor"}}""")]
    [InlineData("""{"key": {"fifths": 0}}""")]
    [InlineData("""{"key": {"from": -1, "fifths": 0, "mode": "minor"}}""")]
    [InlineData("""{"clearKey": {"from": 240}}""")]
    [InlineData("""{"section": {"onset": 0}}""")]
    [InlineData("""{"section": {"was": 240, "onset": 0, "end": 240}}""")]
    [InlineData("""{"restore": {}}""")]
    [InlineData("""{"restore": {"chords": [7]}, "expected": {"chords": [7]}}""")]
    public void What_is_no_edit_is_refused_and_changes_nothing(string request)
    {
        Assert.Equal("badRequest", Error(_facade, "ownReading.edit", request));
        Assert.Empty(Call(_facade, "ownReading").GetProperty("chords").EnumerateArray());
    }
}