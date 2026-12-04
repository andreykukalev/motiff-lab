using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Export;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The guitar draft through the facade (decision record 0038, section 8; version 1.9 я-2): «Сохранить для гитары» from
/// the guitar version shown, read with its own places, «другая струна» as a step undone by drafts.undo, saved and opened
/// again the same.
/// </summary>
public class DraftGuitarFacadeTests
{
    private const string Asked = """ "level": "melodyAndBass", "capo": 0 """;

    /// <summary>The example open in Russian, saved for the guitar while bars 1–8 are shown: the whole piece is saved.</summary>
    private static MusicCoreFacade Saved(out JsonElement added)
    {
        var facade = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Json(facade.Open("FurElise.musicxml", data, """{"language": "ru", "id": "p_guitar"}"""));
        added = Call(facade, "drafts.newGuitar", $$"""{{{Asked}}, "bars": {"first": 1, "last": 8}, "now": "2026-11-20T10:00:00Z"}""");
        return facade;
    }

    private static JsonElement Read(MusicCoreFacade facade) => Call(facade, "drafts.guitar", """{"draft": "d_0001"}""");

    /// <summary>A note with another place to go, and that place.</summary>
    private static (string Note, int String, int Fret) Movable(JsonElement guitar)
    {
        JsonElement note = guitar.GetProperty("notes").EnumerateArray().First(each => each.GetProperty("alternatives").GetArrayLength() > 0);
        JsonElement to = note.GetProperty("alternatives")[0];
        return (note.GetProperty("id").GetString()!, to.GetProperty("string").GetInt32(), to.GetProperty("fret").GetInt32());
    }

    /// <summary>The key signature the answer's MEI starts in.</summary>
    private static string KeySignature(JsonElement answer) => Regex.Match(answer.GetProperty("mei").GetString()!, "keysig=\"([^\"]*)\"").Groups[1].Value;

    private static string Moving((string Note, int String, int Fret) to, string now = "2026-11-20T10:05:00Z") =>
        $$"""{"draft": "d_0001", "note": "{{to.Note}}", "string": {{to.String}}, "fret": {{to.Fret}}, "now": "{{now}}"}""";

    private static Draft Kept(MusicCoreFacade facade) => FacadeCalls.Saved(facade).FindDraft("d_0001")!;

    [Fact]
    public void Saving_for_the_guitar_makes_a_guitar_draft_named_by_its_level_that_the_sources_show()
    {
        MusicCoreFacade facade = Saved(out JsonElement added);

        Assert.Equal(("d_0001", "pl_0001", "v_0001"), (added.GetProperty("draft").GetString(), added.GetProperty("place").GetString(), added.GetProperty("variant").GetString()));
        JsonElement draft = added.GetProperty("drafts")[0];
        Assert.Equal("Гитара · мелодия и бас", draft.GetProperty("name").GetString());
        JsonElement guitar = draft.GetProperty("guitar");
        Assert.Equal(("melodyAndBass", "comfortable", 0), (guitar.GetProperty("level").GetString(), guitar.GetProperty("strategy").GetString(), guitar.GetProperty("capo").GetInt32()));
        Assert.False(Call(facade, "drafts.add", """{"bars": {"first": 1, "last": 4}, "now": "2026-11-20T10:01:00Z"}""").GetProperty("drafts")[1].TryGetProperty("guitar", out _));
    }

    [Fact]
    public void The_summary_says_the_piece_has_a_guitar_draft_for_the_library_and_only_then()
    {
        var plain = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Json(plain.Open("FurElise.musicxml", data, """{"language": "ru", "id": "p_plain"}"""));
        Call(plain, "drafts.add", """{"bars": {"first": 1, "last": 4}, "now": "2026-11-20T10:01:00Z"}""");
        MusicCoreFacade facade = Saved(out _);

        Assert.True(Summary(SavedFile(facade)).GetProperty("guitar").GetBoolean());
        Assert.False(Summary(SavedFile(plain)).TryGetProperty("guitar", out _));
    }

    /// <summary>project.summary of a saved project file, as the library reads it.</summary>
    private static JsonElement Summary(byte[] file) =>
        Json(new MusicCoreFacade().Call(0, "project.summary", JsonSerializer.Serialize(new { file = Encoding.UTF8.GetString(file) }))).GetProperty("project");

    [Fact]
    public void The_guitar_draft_reads_as_the_guitar_version_it_was_saved_from_with_no_place_chosen()
    {
        MusicCoreFacade facade = Saved(out _);

        JsonElement view = Call(facade, "guitar.view", $$"""{{{Asked}}}""");
        JsonElement draft = Read(facade);

        Assert.Equal("d_0001", draft.GetProperty("draft").GetString());
        Assert.Equal(
            view.GetProperty("notes").EnumerateArray().Select(note => ("v_0001." + note.GetProperty("id").GetString(), note.GetProperty("string").GetInt32(), note.GetProperty("fret").GetInt32())),
            draft.GetProperty("notes").EnumerateArray().Select(note => (note.GetProperty("id").GetString()!, note.GetProperty("string").GetInt32(), note.GetProperty("fret").GetInt32())));
        Assert.All(draft.GetProperty("notes").EnumerateArray(), note => Assert.False(note.GetProperty("chosen").GetBoolean()));
        Assert.All(view.GetProperty("notes").EnumerateArray(), note => Assert.False(note.TryGetProperty("chosen", out _)));
        Assert.Contains("<mei", draft.GetProperty("mei").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void Bars_of_the_guitar_draft_read_as_guitar_view_reads_the_same_bars_of_the_piece()
    {
        MusicCoreFacade facade = Saved(out _);

        JsonElement view = Call(facade, "guitar.view", $$"""{{{Asked}}, "bars": {"first": 2, "last": 3} }""");
        JsonElement draft = Call(facade, "drafts.guitar", """{"draft": "d_0001", "bars": {"first": 2, "last": 3}}""");

        Assert.Equal(view.GetProperty("excerpt").ToString(), draft.GetProperty("excerpt").ToString());
        Assert.Equal(
            view.GetProperty("notes").EnumerateArray().Select(note => "v_0001." + note.GetProperty("id").GetString()),
            draft.GetProperty("notes").EnumerateArray().Select(note => note.GetProperty("id").GetString()));
        Assert.True(draft.GetProperty("notes").GetArrayLength() < Read(facade).GetProperty("notes").GetArrayLength());
        Assert.Equal("badRequest", Error(facade, "drafts.guitar", """{"draft": "d_0001", "bars": "selection"}"""));
    }

    [Fact]
    public void A_guitar_draft_of_notes_heard_with_no_key_stated_is_written_in_the_key_guitar_view_writes()
    {
        // A recording heard as Für Elise a tone up: MIDI from the engine states no key signature, the notes have sharps.
        var recorded = new MusicCoreFacade();
        Json(recorded.Open("Etude.m4a", Encoding.ASCII.GetBytes("RIFF....WAVEfmt a take"), """{"id": "p_heard", "now": "2026-11-20T09:00:00Z", "language": "en", "recording": {"durationMs": 183500}}"""));
        var piece = PieceImporter.Import("fur-elise.musicxml", Fixture("fur-elise-original.musicxml")).Piece!;
        string midi = Convert.ToBase64String(MidiExporter.Export([.. piece.Notes.Select(note => note with { Pitch = new Pitch(note.Pitch.MidiNumber + 2) })], [], piece.Meter, "heard"));
        Call(recorded, "sources.notes.hear", $$$"""{"original": "src_rec", "engine": "transkun", "milliseconds": 60000, "parts": [{"index": 0, "midi": "{{{midi}}}"}], "now": "2026-11-20T09:10:00Z"}""");
        var facade = new MusicCoreFacade();
        Json(facade.Open("p_heard.motiff.json", SavedFile(recorded), """{"language": "en"}"""));
        string draft = Call(facade, "drafts.newGuitar", $$"""{{{Asked}}, "now": "2026-11-20T10:00:00Z"}""").GetProperty("draft").GetString()!;

        string shown = KeySignature(Call(facade, "guitar.view", $$"""{{{Asked}}}"""));

        Assert.NotEqual("0", shown);
        Assert.Equal(shown, KeySignature(Call(facade, "drafts.guitar", $$"""{"draft": "{{draft}}"}""")));
    }

    /// <summary>
    /// Four bars a scan server read (detected notes, MusicXML) with no key signature stated: D major's notes, F♯ and C♯ in
    /// them, so the key that fits them has two sharps.
    /// </summary>
    private static byte[] ScannedWithNoKey()
    {
        (string Step, int Alter, int Octave)[] notes =
        [
            ("D", 0, 4), ("F", 1, 4), ("A", 0, 4), ("D", 0, 5), ("F", 1, 4), ("A", 0, 4), ("C", 1, 5), ("E", 0, 5),
            ("G", 0, 4), ("B", 0, 4), ("D", 0, 5), ("F", 1, 5), ("A", 0, 4), ("C", 1, 5), ("E", 0, 5), ("D", 0, 5),
        ];
        static string Note((string Step, int Alter, int Octave) note) =>
            $"<note><pitch><step>{note.Step}</step>{(note.Alter == 0 ? "" : $"<alter>{note.Alter}</alter>")}<octave>{note.Octave}</octave></pitch><duration>1</duration><type>quarter</type></note>";
        string measures = string.Concat(notes.Chunk(4).Select((bar, index) =>
            $"<measure number=\"{index + 1}\">{(index == 0 ? "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>G</sign><line>2</line></clef></attributes>" : "")}{string.Concat(bar.Select(Note))}</measure>"));
        return Encoding.UTF8.GetBytes($"<?xml version=\"1.0\" encoding=\"UTF-8\"?><score-partwise version=\"3.1\"><part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">{measures}</part></score-partwise>");
    }

    [Fact]
    public void A_guitar_draft_of_scanned_notes_with_no_key_stated_is_written_in_the_key_its_draft_page_writes()
    {
        MusicCoreFacade facade = DraftsFacadeTests.Opened(musicXml: ScannedWithNoKey());
        string draft = Call(facade, "drafts.newGuitar", """{"now": "2026-11-20T10:00:00Z"}""").GetProperty("draft").GetString()!;
        int page = Call(facade, "drafts.open", $$"""{"draft": "{{draft}}"}""").GetProperty("piece").GetInt32();

        string onPage = KeySignature(Json(facade.Call(page, "notation", "{}")));

        // The draft page counts notes a scan read as heard, so it writes the key that fits them; drafts.guitar the same.
        Assert.Equal("2s", onPage);
        Assert.Equal(onPage, KeySignature(Call(facade, "drafts.guitar", $$"""{"draft": "{{draft}}"}""")));
    }

    [Fact]
    public void A_note_moved_to_another_string_takes_the_finger_of_its_new_place_and_the_fingers_are_written_when_asked()
    {
        MusicCoreFacade facade = Saved(out _);
        JsonElement open = Read(facade).GetProperty("notes").EnumerateArray().First(note =>
            note.GetProperty("fret").GetInt32() == 0 && note.GetProperty("alternatives").EnumerateArray().Any(to => to.GetProperty("fret").GetInt32() > 0));
        string id = open.GetProperty("id").GetString()!;
        JsonElement to = open.GetProperty("alternatives").EnumerateArray().First(each => each.GetProperty("fret").GetInt32() > 0);
        Assert.Equal(0, open.GetProperty("finger").GetInt32());
        Assert.DoesNotContain("<fing", Read(facade).GetProperty("mei").GetString(), StringComparison.Ordinal);

        Call(facade, "drafts.guitarString", Moving((id, to.GetProperty("string").GetInt32(), to.GetProperty("fret").GetInt32())));

        JsonElement fingered = Call(facade, "drafts.guitar", """{"draft": "d_0001", "fingers": true}""");
        JsonElement moved = fingered.GetProperty("notes").EnumerateArray().Single(note => note.GetProperty("id").GetString() == id);
        int finger = moved.GetProperty("finger").GetInt32();
        Assert.InRange(finger, 1, 4);
        Assert.Contains($"startid=\"#{id}\" staff=\"1\" place=\"above\" type=\"suggested\">{finger}</fing>", fingered.GetProperty("mei").GetString(), StringComparison.Ordinal);
        Assert.Contains($"startid=\"#tab-{id}\"", fingered.GetProperty("mei").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void Bars_of_the_guitar_draft_answer_the_fingers_of_the_whole_draft_and_fingers_is_true_or_false()
    {
        MusicCoreFacade facade = Saved(out _);
        Dictionary<string, int> whole = Read(facade).GetProperty("notes").EnumerateArray()
            .ToDictionary(static note => note.GetProperty("id").GetString()!, static note => note.GetProperty("finger").GetInt32());

        JsonElement bars = Call(facade, "drafts.guitar", """{"draft": "d_0001", "bars": {"first": 3, "last": 4}}""").GetProperty("notes");

        Assert.NotEqual(0, bars.GetArrayLength());
        Assert.All(bars.EnumerateArray(), note => Assert.Equal(whole[note.GetProperty("id").GetString()!], note.GetProperty("finger").GetInt32()));
        Assert.Equal("badRequest", Error(facade, "drafts.guitar", """{"draft": "d_0001", "fingers": "yes"}"""));
    }

    [Fact]
    public void Another_string_is_saved_as_the_players_step_shown_chosen_with_its_fact_and_undone()
    {
        MusicCoreFacade facade = Saved(out _);
        (string Note, int String, int Fret) to = Movable(Read(facade));

        JsonElement moved = Call(facade, "drafts.guitarString", Moving(to));

        Assert.Equal(("d_0001", "pl_0001", 1), (moved.GetProperty("draft").GetString(), moved.GetProperty("place").GetString(), moved.GetProperty("step").GetInt32()));
        JsonElement read = Read(facade);
        JsonElement note = read.GetProperty("notes").EnumerateArray().Single(each => each.GetProperty("id").GetString() == to.Note);
        Assert.Equal((to.String, to.Fret, true), (note.GetProperty("string").GetInt32(), note.GetProperty("fret").GetInt32(), note.GetProperty("chosen").GetBoolean()));
        JsonElement fact = read.GetProperty("facts").EnumerateArray().Single(each => each.GetProperty("id").GetString() == "guitar.chosen");
        Assert.StartsWith("На струне, которую выбрали вы: 1 нота", fact.GetProperty("text").GetString(), StringComparison.Ordinal);
        DraftString step = Assert.IsType<DraftString>(Assert.Single(Kept(facade).Steps));
        Assert.Null(step.Origin);

        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");

        Assert.Empty(Kept(facade).Steps);
        Assert.All(Read(facade).GetProperty("notes").EnumerateArray(), each => Assert.False(each.GetProperty("chosen").GetBoolean()));
    }

    [Fact]
    public void A_saved_guitar_draft_opens_again_with_the_same_places()
    {
        MusicCoreFacade facade = Saved(out _);
        Call(facade, "drafts.guitarString", Moving(Movable(Read(facade))));
        string before = Read(facade).GetProperty("notes").ToString();
        byte[] file = SavedFile(facade);

        var again = new MusicCoreFacade();
        Json(again.Open("p_guitar.motiff.json", file, """{"language": "ru"}"""));

        Assert.Equal(before, Read(again).GetProperty("notes").ToString());
    }

    [Fact]
    public void A_place_that_is_not_listed_is_unavailable_with_the_reason_and_what_is_not_there_a_bad_request()
    {
        MusicCoreFacade facade = Saved(out _);
        JsonElement first = Read(facade).GetProperty("notes").EnumerateArray().First(note => note.GetProperty("fret").GetInt32() < 12);
        string id = first.GetProperty("id").GetString()!;
        (string, int, int) here = (id, first.GetProperty("string").GetInt32(), first.GetProperty("fret").GetInt32());

        JsonElement refused = Json(facade.Call(1, "drafts.guitarString", Moving((id, here.Item2, here.Item3 + 1))));

        Assert.Equal("unavailable", refused.GetProperty("error").GetString());
        Assert.Equal("Здесь эту ноту не сыграть вместе с нотами, которые звучат с ней.", refused.GetProperty("message").GetString());
        Assert.Equal("badRequest", Error(facade, "drafts.guitarString", Moving(here)));
        Assert.Equal("badRequest", Error(facade, "drafts.guitarString", Moving(("v_0001.none", 1, 0))));
        Call(facade, "drafts.add", """{"bars": {"first": 1, "last": 4}, "now": "2026-11-20T10:01:00Z"}""");
        Assert.Equal("badRequest", Error(facade, "drafts.guitar", """{"draft": "d_0002"}"""));
        Assert.Equal("badRequest", Error(facade, "drafts.guitar", """{"draft": "d_0009"}"""));
        Assert.Empty(Kept(facade).Steps);
    }
}