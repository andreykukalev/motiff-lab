using System.Text.Json;
using System.Xml.Linq;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Export;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Другая тональность» through the facade (version 1.10, decision record 0027 section 10): "semitones" on the calls that
/// show and play the Notes, the key the notation says, and «Сохранить в этой тональности» as a draft of the whole piece.
/// </summary>
public class KeyFacadeTests
{
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";

    /// <summary>Für Elise (A minor) open in <paramref name="language"/>.</summary>
    private static MusicCoreFacade FurElise(string language = "ru")
    {
        var facade = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Json(facade.Open("FurElise.musicxml", data, $$"""{"language": "{{language}}", "id": "p_key"}"""));
        return facade;
    }

    private static string[] DraftNames(MusicCoreFacade facade) =>
        [.. Call(facade, "sources.layers").GetProperty("drafts").EnumerateArray().Select(static draft => draft.GetProperty("name").GetString()!)];

    /// <summary>Für Elise as a MIDI file that states no key signature.</summary>
    private static MusicCoreFacade WithoutKey()
    {
        ImportedPiece piece = PieceImporter.Import("fur-elise.musicxml", Fixture("fur-elise-original.musicxml")).Piece!;
        var facade = new MusicCoreFacade();
        Json(facade.Open("Etude.mid", MidiExporter.Export(piece.Notes, [], piece.Meter, "Etude"), """{"language": "ru", "id": "p_nokey"}"""));
        return facade;
    }

    /// <summary>The written notes of an MEI: letter and accidental, shown or implied («fs», «g»).</summary>
    private static HashSet<string> Spelled(JsonElement answer) =>
        [.. XDocument.Parse(answer.GetProperty("mei").GetString()!).Descendants(s_mei + "note")
            .Select(note => $"{(string?)note.Attribute("pname")}{(string?)note.Attribute("accid") ?? (string?)note.Attribute("accid.ges")}")];

    /// <summary>The notes as they sound by their letters: letter and accidental, a natural as no accidental, whatever the key signature.</summary>
    private static HashSet<string> Letters(JsonElement answer) => [.. Spelled(answer).Select(name => name.TrimEnd('n'))];

    private static string KeySignature(JsonElement answer) =>
        (string)XDocument.Parse(answer.GetProperty("mei").GetString()!).Descendants(s_mei + "scoreDef").First().Attribute("keysig")!;

    private static string[] NoteIds(JsonElement answer) =>
        [.. XDocument.Parse(answer.GetProperty("mei").GetString()!).Descendants(s_mei + "note").Select(note => (string)note.Attribute(XNamespace.Xml + "id")!).Order(StringComparer.Ordinal)];

    [Fact]
    public void The_notation_in_c_minor_writes_three_flats_and_f_sharp_keeps_the_note_ids_and_says_both_keys()
    {
        MusicCoreFacade facade = FurElise();

        JsonElement written = Call(facade, "notation");
        JsonElement moved = Call(facade, "notation", """{"semitones": 3}""");

        Assert.Equal("3f", KeySignature(moved));
        Assert.Contains("fs", Spelled(moved));
        Assert.DoesNotContain("gf", Spelled(moved));
        Assert.Equal(NoteIds(written), NoteIds(moved));
        JsonElement key = moved.GetProperty("key");
        Assert.Equal(3, key.GetProperty("semitones").GetInt32());
        Assert.Equal(("ля минор", "до минор"), (key.GetProperty("original").GetProperty("name").GetString(), key.GetProperty("shown").GetProperty("name").GetString()));
        Assert.Equal((-3, "minor"), (key.GetProperty("shown").GetProperty("fifths").GetInt32(), key.GetProperty("shown").GetProperty("mode").GetString()));
        Assert.False(key.GetProperty("original").GetProperty("inferred").GetBoolean());
        Assert.Equal("Пьеса написана в ля миноре", key.GetProperty("written").GetString());
        Assert.Equal("ля минор", written.GetProperty("key").GetProperty("shown").GetProperty("name").GetString());
        JsonElement[] circle = [.. key.GetProperty("circle").EnumerateArray()];
        Assert.Equal(Enumerable.Range(-6, 12), circle.Select(each => each.GetProperty("fifths").GetInt32()));
        Assert.Equal(3, circle.Single(each => each.GetProperty("name").GetString() == "до минор").GetProperty("semitones").GetInt32());
        Assert.Equal(-3, circle.Single(each => each.GetProperty("name").GetString() == "фа-диез минор").GetProperty("semitones").GetInt32());
    }

    [Fact]
    public void A_piece_that_states_no_key_says_so_and_names_none()
    {
        JsonElement key = Call(WithoutKey(), "notation", """{"semitones": 3}""").GetProperty("key");

        Assert.Equal(JsonValueKind.Null, key.GetProperty("original").ValueKind);
        Assert.Equal(JsonValueKind.Null, key.GetProperty("shown").ValueKind);
        Assert.Equal("Тональность в пьесе не указана", key.GetProperty("written").GetString());
        Assert.Equal(0, key.GetProperty("circle").GetArrayLength());
    }

    [Theory]
    [InlineData(-2, "Guitar · melody · in G minor")]
    [InlineData(12, "Guitar · melody · an octave up")]
    [InlineData(0, "Guitar · melody")]
    public void A_guitar_draft_in_another_key_says_it_as_a_draft_in_that_key_does(int semitones, string name)
    {
        JsonElement added = Call(FurElise("en"), "drafts.newGuitar", $$"""{"semitones": {{semitones}}, "now": "2026-12-04T10:00:00Z"}""");

        Assert.Equal(name, added.GetProperty("drafts")[0].GetProperty("name").GetString());
    }

    [Fact]
    public void Notes_heard_with_no_key_stated_name_the_key_the_app_worked_out_and_the_score_writes()
    {
        JsonElement answer = Call(Heard(), "notation", """{"semitones": 1}""");

        JsonElement key = answer.GetProperty("key");
        JsonElement original = key.GetProperty("original");
        Assert.True(original.GetProperty("inferred").GetBoolean());
        Assert.Equal($"Тональность определена приложением: {original.GetProperty("name").GetString()}", key.GetProperty("written").GetString());
        Assert.Equal(12, key.GetProperty("circle").GetArrayLength());
        int shown = key.GetProperty("shown").GetProperty("fifths").GetInt32();
        Assert.Equal(shown == 0 ? "0" : $"{Math.Abs(shown)}{(shown > 0 ? "s" : "f")}", KeySignature(answer));
    }

    [Fact]
    public void Drafts_of_notes_heard_with_no_key_stated_are_named_by_their_semitones_not_by_a_key_their_page_does_not_show()
    {
        MusicCoreFacade facade = Heard();

        JsonElement inKey = Call(facade, "drafts.newInKey", """{"semitones": 3, "now": "2026-12-04T10:00:00Z"}""");
        JsonElement guitar = Call(facade, "drafts.newGuitar", """{"semitones": 12, "now": "2026-12-04T10:01:00Z"}""");

        Assert.Equal("+3 полутона", inKey.GetProperty("drafts")[0].GetProperty("name").GetString());
        Assert.Equal("Гитара · мелодия · на октаву выше", guitar.GetProperty("drafts")[1].GetProperty("name").GetString());
    }

    [Fact]
    public void A_draft_of_notes_heard_with_no_key_stated_writes_every_move_as_the_view_writes_it()
    {
        MusicCoreFacade facade = Heard();

        foreach (int semitones in Enumerable.Range(-12, 25).Where(semitones => semitones != 0))
        {
            JsonElement view = Call(facade, "notation", $$"""{"semitones": {{semitones}}}""");
            string id = Call(facade, "drafts.newInKey", $$"""{"semitones": {{semitones}}, "now": "2026-12-04T10:00:00Z"}""").GetProperty("draft").GetString()!;
            int shown = Call(facade, "drafts.open", $$"""{"draft": "{{id}}"}""").GetProperty("piece").GetInt32();
            JsonElement drafted = Json(facade.Call(shown, "notation"));

            Assert.Equal((semitones, KeySignature(view)), (semitones, KeySignature(drafted)));
            Assert.Equal((semitones, KeySignature(view)), (semitones, Signature(view.GetProperty("key").GetProperty("shown").GetProperty("fifths").GetInt32())));
            Assert.True(Letters(view).SetEquals(Letters(drafted)), $"{semitones}: {string.Join(" ", Letters(view))} | {string.Join(" ", Letters(drafted))}");
            Assert.True(Spelled(view).SetEquals(Spelled(drafted)), $"{semitones}: {string.Join(" ", Spelled(view))} | {string.Join(" ", Spelled(drafted))}");
        }

        foreach (int semitones in new[] { -1, 2 })
        {
            string asked = $$""" "level": "melody", "semitones": {{semitones}} """;
            JsonElement guitar = Call(facade, "guitar.view", $$"""{{{asked}}}""");
            string draft = Call(facade, "drafts.newGuitar", $$"""{{{asked}}, "now": "2026-12-04T10:00:00Z"}""").GetProperty("draft").GetString()!;
            JsonElement drafted = Call(facade, "drafts.guitar", $$"""{"draft": "{{draft}}"}""");

            Assert.Equal(KeySignature(guitar), KeySignature(drafted));
            Assert.Equal(Letters(guitar), Letters(drafted));
        }

        static string Signature(int fifths) => fifths == 0 ? "0" : $"{Math.Abs(fifths)}{(fifths > 0 ? "s" : "f")}";
    }

    [Fact]
    public void A_draft_with_no_transposition_open_to_be_shown_refuses_another_key()
    {
        MusicCoreFacade facade = FurElise();
        Call(facade, "drafts.newGuitar", """{"now": "2026-12-04T10:00:00Z"}""");
        Call(facade, "drafts.add", """{"bars": {"first": 1, "last": 4}, "now": "2026-12-04T10:01:00Z"}""");

        foreach (string draft in new[] { "d_0001", "d_0002" })
        {
            int shown = Call(facade, "drafts.open", $$"""{"draft": "{{draft}}"}""").GetProperty("piece").GetInt32();

            Assert.Equal("unavailable", Json(facade.Call(shown, "notation", """{"semitones": 2}""")).GetProperty("error").GetString());
            Assert.False(Json(facade.Call(shown, "notation")).TryGetProperty("error", out _));
        }
    }

    [Fact]
    public void A_draft_in_another_key_is_undone_in_one_step_as_the_app_undoes_a_new_draft()
    {
        MusicCoreFacade facade = FurElise();
        string before = facade.Call(1, "project.save");
        Call(facade, "drafts.newInKey", """{"semitones": 3, "now": "2026-12-04T10:00:00Z"}""");

        Call(facade, "drafts.remove", """{"draft": "d_0001"}""");

        Assert.Equal(before, facade.Call(1, "project.save"));
    }

    [Theory]
    [InlineData("drafts.newInKey")]
    [InlineData("drafts.newGuitar")]
    public void The_transposition_a_draft_was_made_with_is_not_undone_inside_it_and_a_later_one_is(string call)
    {
        MusicCoreFacade facade = FurElise();
        Call(facade, call, """{"semitones": 3, "now": "2026-12-04T10:00:00Z"}""");

        Assert.Equal("unavailable", Error(facade, "drafts.undo", """{"draft": "d_0001"}"""));
        Call(facade, "drafts.transpose", """{"draft": "d_0001", "place": "pl_0001", "semitones": 2, "now": "2026-12-04T10:05:00Z"}""");
        JsonElement undone = Call(facade, "drafts.undo", """{"draft": "d_0001"}""");

        Assert.Equal([2], undone.GetProperty("undone").EnumerateArray().Select(step => step.GetInt32()));
        DraftStep made = Assert.Single(Saved(facade).FindDraft("d_0001")!.Steps);
        Assert.Equal(3, Assert.IsType<DraftTranspose>(made).Semitones);
        Assert.True(Draft.MadeWith(made));
        Assert.Equal("unavailable", Error(facade, "drafts.undo", """{"draft": "d_0001"}"""));
    }

    /// <summary>A recording heard as Für Elise a tone up, open in Russian: MIDI from the engine states no key signature.</summary>
    private static MusicCoreFacade Heard()
    {
        var recorded = new MusicCoreFacade();
        Json(recorded.Open("Etude.m4a", System.Text.Encoding.ASCII.GetBytes("RIFF....WAVEfmt a take"), """{"id": "p_heard", "now": "2026-11-20T09:00:00Z", "language": "ru", "recording": {"durationMs": 183500}}"""));
        ImportedPiece piece = PieceImporter.Import("fur-elise.musicxml", Fixture("fur-elise-original.musicxml")).Piece!;
        string midi = Convert.ToBase64String(MidiExporter.Export([.. piece.Notes.Select(note => note with { Pitch = new Pitch(note.Pitch.MidiNumber + 2) })], [], piece.Meter, "heard"));
        Call(recorded, "sources.notes.hear", $$$"""{"original": "src_rec", "engine": "transkun", "milliseconds": 60000, "parts": [{"index": 0, "midi": "{{{midi}}}"}], "now": "2026-11-20T09:10:00Z"}""");
        var facade = new MusicCoreFacade();
        Json(facade.Open("p_heard.motiff.json", SavedFile(recorded), """{"language": "ru"}"""));
        return facade;
    }

    [Fact]
    public void Playback_and_the_roll_move_the_same_notes_and_the_roll_names_them_as_the_score_writes_them()
    {
        MusicCoreFacade facade = FurElise();

        static (long, long)[] Heard(JsonElement answer, int by) =>
            [.. answer.GetProperty("notes").EnumerateArray().Select(note => (note.GetProperty("onset").GetInt64(), note.GetProperty("pitch").GetInt64() - by)).Order()];

        Assert.Equal(Heard(Call(facade, "playback"), 0), Heard(Call(facade, "playback", """{"semitones": -5}"""), -5));
        JsonElement roll = Call(facade, "roll", """{"semitones": 3}""");
        Assert.Equal(Call(facade, "roll").GetProperty("ids").EnumerateArray().Select(id => id.GetString()), roll.GetProperty("ids").EnumerateArray().Select(id => id.GetString()));
        Assert.Equal(["G", "F♯", "G", "F♯", "G"], roll.GetProperty("names").GetProperty("short").EnumerateArray().Take(5).Select(name => name.GetString()));
        Call(facade, "language", """{"language": "ru", "naming": "syllables"}""");
        JsonElement sharp = Call(facade, "roll", """{"semitones": 4}""");
        Assert.Equal(["соль♯", "фа𝄪"], sharp.GetProperty("names").GetProperty("short").EnumerateArray().Take(2).Select(name => name.GetString()));
    }

    [Fact]
    public void The_guitar_version_in_another_key_chooses_its_capo_again_and_plays_what_it_shows()
    {
        MusicCoreFacade facade = FurElise();
        const string Asked = """ "level": "melodyAndChords", "capo": "auto" """;

        int[] capos = [.. Enumerable.Range(-6, 12).Select(semitones => Call(facade, "guitar.view", $$"""{{{Asked}}, "semitones": {{semitones}}}""").GetProperty("capo").GetProperty("fret").GetInt32())];
        JsonElement moved = Call(facade, "guitar.view", $$"""{{{Asked}}, "semitones": 3}""");
        JsonElement played = Call(facade, "playback", $$"""{"of": "guitar", {{Asked}}, "semitones": 3}""");

        Assert.True(capos.Distinct().Count() > 1, string.Join(", ", capos));
        Assert.Equal("3f", KeySignature(moved));
        Assert.Equal(
            moved.GetProperty("notes").EnumerateArray().Select(note => note.GetProperty("pitch").GetInt32()).Order(),
            played.GetProperty("notes").EnumerateArray().Select(note => note.GetProperty("pitch").GetInt32()).Order());
    }

    [Fact]
    public void Saving_in_this_key_makes_one_draft_of_the_whole_piece_named_by_its_key_written_as_the_view_writes_it()
    {
        MusicCoreFacade facade = FurElise();
        JsonElement view = Call(facade, "notation", """{"semitones": 3}""");

        JsonElement added = Call(facade, "drafts.newInKey", """{"semitones": 3, "bars": {"first": 1, "last": 2}, "now": "2026-12-04T10:00:00Z"}""");

        Assert.Equal(("d_0001", "pl_0001", "v_0001"), (added.GetProperty("draft").GetString(), added.GetProperty("place").GetString(), added.GetProperty("variant").GetString()));
        Assert.Equal("В до миноре", added.GetProperty("drafts")[0].GetProperty("name").GetString());
        Draft kept = Saved(facade).FindDraft("d_0001")!;
        Assert.Equal(3, Assert.IsType<DraftTranspose>(Assert.Single(kept.Steps)).Semitones);
        Assert.Equal(Call(facade, "roll").GetProperty("ids").GetArrayLength(), kept.Places[0].BaseVariant.Music.Notes.Count);
        int shown = Call(facade, "drafts.open", """{"draft": "d_0001"}""").GetProperty("piece").GetInt32();
        JsonElement draft = Json(facade.Call(shown, "notation"));
        Assert.Equal("3f", KeySignature(draft));
        Assert.Equal(Spelled(view), Spelled(draft));
        Assert.Equal("unavailable", Json(facade.Call(shown, "notation", """{"semitones": 2}""")).GetProperty("error").GetString());
    }

    [Theory]
    [InlineData("ru", 3, "В до миноре")]
    [InlineData("en", -2, "In G minor")]
    [InlineData("ru", 12, "На октаву выше")]
    public void A_draft_in_another_key_is_named_by_it(string language, int semitones, string name)
    {
        JsonElement added = Call(FurElise(language), "drafts.newInKey", $$"""{"semitones": {{semitones}}, "now": "2026-12-04T10:00:00Z"}""");

        Assert.Equal(name, added.GetProperty("drafts")[0].GetProperty("name").GetString());
    }

    [Fact]
    public void A_name_the_app_gave_is_said_in_the_apps_language_and_the_musicians_own_stays()
    {
        MusicCoreFacade facade = FurElise();
        Call(facade, "drafts.newInKey", """{"semitones": 3, "now": "2026-12-04T10:00:00Z"}""");
        Call(facade, "drafts.newGuitar", """{"level": "melody", "now": "2026-12-04T10:00:00Z"}""");
        Call(facade, "drafts.newInKey", """{"semitones": 3, "name": "К концерту", "now": "2026-12-04T10:00:00Z"}""");

        Assert.Equal(["В до миноре", "Гитара · мелодия", "К концерту"], DraftNames(facade));
        var english = new MusicCoreFacade();
        Json(english.Open("FurElise.motiff.json", MusicCore.Projects.ProjectFile.Write(Saved(facade)), """{"language": "en"}"""));
        Assert.Equal(["In C minor", "Guitar · melody", "К концерту"], DraftNames(english));
        Assert.Equal("In C minor", Call(english, "drafts.open", """{"draft": "d_0001"}""").GetProperty("draft").GetProperty("name").GetString());
        Assert.Contains("Guitar · melody", Call(english, "drafts.guitar", """{"draft": "d_0002"}""").GetRawText().Replace("\\u00B7", "·", StringComparison.Ordinal), StringComparison.Ordinal);
        JsonElement offered = Call(english, "drafts.sheet", """{"span": {"onset": 0, "end": 5760}, "part": "all"}""");
        Assert.Equal(["In C minor", "Guitar · melody", "К концерту"], [.. offered.GetProperty("drafts").EnumerateArray().Select(static draft => draft.GetProperty("name").GetString()!)]);
        Call(english, "sources.original.add", """{"kind": "pdf", "fileName": "Henle.pdf", "kept": "link", "now": "2026-12-04T10:00:00Z"}""");
        JsonElement goes = Call(english, "sources.notes.removing", """{"id": "n_1", "now": "2026-12-04T10:00:00Z"}""").GetProperty("goes");
        Assert.Equal(["In C minor", "Guitar · melody", "К концерту"], [.. goes.GetProperty("drafts").EnumerateArray().Select(static name => name.GetString()!)]);
    }

    [Fact]
    public void A_draft_of_a_piece_with_no_key_is_named_by_its_semitones()
    {
        JsonElement added = Call(WithoutKey(), "drafts.newInKey", """{"semitones": -2, "now": "2026-12-04T10:00:00Z"}""");

        Assert.Equal("−2 полутона", added.GetProperty("drafts")[0].GetProperty("name").GetString());
    }

    [Fact]
    public void A_guitar_draft_saved_in_another_key_keeps_it_as_a_step_and_shows_what_the_view_showed()
    {
        MusicCoreFacade facade = FurElise();
        const string Asked = """ "level": "melodyAndChords", "capo": "auto", "semitones": 3 """;
        JsonElement view = Call(facade, "guitar.view", $$"""{{{Asked}}}""");

        JsonElement added = Call(facade, "drafts.newGuitar", $$"""{{{Asked}}, "now": "2026-12-04T10:00:00Z"}""");
        JsonElement draft = Call(facade, "drafts.guitar", """{"draft": "d_0001"}""");

        Assert.Equal("Гитара · мелодия и аккорды · в до миноре", added.GetProperty("drafts")[0].GetProperty("name").GetString());

        Draft kept = Saved(facade).FindDraft("d_0001")!;
        Assert.NotNull(kept.Guitar);
        Assert.Equal(3, Assert.IsType<DraftTranspose>(Assert.Single(kept.Steps)).Semitones);
        Assert.Equal(view.GetProperty("capo").GetProperty("fret").GetInt32(), draft.GetProperty("capo").GetProperty("fret").GetInt32());
        Assert.Equal(KeySignature(view), KeySignature(draft));
        Assert.Equal(Spelled(view), Spelled(draft));
        Assert.Equal(
            view.GetProperty("notes").EnumerateArray().Select(note => (note.GetProperty("pitch").GetInt32(), note.GetProperty("string").GetInt32(), note.GetProperty("fret").GetInt32())),
            draft.GetProperty("notes").EnumerateArray().Select(note => (note.GetProperty("pitch").GetInt32(), note.GetProperty("string").GetInt32(), note.GetProperty("fret").GetInt32())));
    }

    [Theory]
    [InlineData("notation", """{"semitones": 13}""")]
    [InlineData("playback", """{"semitones": -13}""")]
    [InlineData("roll", """{"semitones": "3"}""")]
    [InlineData("guitar.view", """{"semitones": 2.5}""")]
    [InlineData("drafts.newGuitar", """{"semitones": 20}""")]
    [InlineData("drafts.newInKey", """{"semitones": 0}""")]
    [InlineData("drafts.newInKey", "{}")]
    public void Semitones_out_of_range_or_not_a_whole_number_are_refused_with_the_range(string call, string request)
    {
        JsonElement answer = Json(FurElise().Call(1, call, request));

        Assert.Equal("badRequest", answer.GetProperty("error").GetString());
        Assert.Contains("−12 to 12", answer.GetProperty("message").GetString(), StringComparison.Ordinal);
    }
}