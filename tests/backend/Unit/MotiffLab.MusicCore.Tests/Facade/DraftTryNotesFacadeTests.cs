using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Править ноты руками» through the facade (build 1.37, #1147; canvas B-31), on bars 1–8 of Für Elise.</summary>
public class DraftTryNotesFacadeTests
{
    private const string At = """ "draft": "d_0001", "now": "2026-12-31T10:00:00Z" """;

    private static MusicCoreFacade Elise()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "ru"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {"first": 1, "last": 8}, {{At}}}""".Replace(""" "draft": "d_0001",""", "", StringComparison.Ordinal));
        return facade;
    }

    private static JsonElement Edit(MusicCoreFacade facade, string edit) => Call(facade, "drafts.tryNote", $$"""{ {{At}}, {{edit}} }""");

    private static JsonElement Notes(MusicCoreFacade facade, string variant) => Call(facade, "drafts.tryNotes", $$"""{"draft": "d_0001", "variant": "{{variant}}"}""");

    private static string Text(JsonElement of, string name) => of.GetProperty(name).GetString()!;

    private static (int Changed, bool Undo, bool Redo) State(MusicCoreFacade facade, string variant)
    {
        JsonElement notes = Notes(facade, variant);
        return (notes.GetProperty("changed").GetArrayLength(), notes.GetProperty("undo").GetBoolean(), notes.GetProperty("redo").GetBoolean());
    }

    /// <summary>The second note of the place, the D♯ of bar 1, as drafts.open answers it.</summary>
    private static string DSharp(MusicCoreFacade facade) => Saved(facade).FindDraft("d_0001")!.Variants.First().Music.Notes.Where(static note => note.Pitch.MidiNumber == 75).MinBy(static note => note.Span.Onset)!.Id;

    [Fact]
    public void The_first_change_makes_the_try_and_tells_what_was_written()
    {
        MusicCoreFacade facade = Elise();
        string note = DSharp(facade);

        JsonElement made = Edit(facade, $$""" "edit": "change", "note": "{{note}}", "pitch": 71 """);

        string variant = Text(made, "variant");
        Assert.NotEqual("v_0001", variant);
        Assert.Equal(note, Text(made, "note"));
        JsonElement change = Assert.Single(Notes(facade, variant).GetProperty("changed").EnumerateArray());
        Assert.Equal((note, "D♯", 75), (Text(change, "id"), Text(change.GetProperty("was"), "name"), change.GetProperty("was").GetProperty("pitch").GetInt32()));
        JsonElement row = Call(facade, "drafts.lanes", """{"draft": "d_0001"}""").GetProperty("tries")[0];
        Assert.Equal(("ноты изменены вами", true, true), (Text(row, "changes"), row.GetProperty("changeable").GetBoolean(), row.GetProperty("fits").GetBoolean()));
        Assert.Empty(row.GetProperty("change").EnumerateObject());
    }

    /// <summary>A note the pattern made is called on the sheet as its element is, not as its id.</summary>
    [Fact]
    public void A_note_the_pattern_made_is_named_as_the_sheet_has_it()
    {
        MusicCoreFacade facade = Elise();
        string variant = Text(Call(facade, "drafts.try", $$"""{ {{At}}, "pattern": "bassOctaves" }"""), "variant");
        string octave = Saved(facade).FindDraft("d_0001")!.Variants.Single(each => each.Id == variant).Music.Notes.First(static note => note.Id.Contains('~', StringComparison.Ordinal)).Id;

        Edit(facade, $$""" "variant": "{{variant}}", "edit": "change", "note": "{{octave}}", "length": 60 """);

        JsonElement change = Assert.Single(Notes(facade, variant).GetProperty("changed").EnumerateArray());
        JsonElement written = Call(facade, "drafts.notation", """{"draft": "d_0001"}""");
        string prefix = Text(written.GetProperty("rows").EnumerateArray().Single(row => Text(row, "variant") == variant), "ids");
        Assert.NotEqual(octave, Text(change, "element"));
        Assert.Contains($"\"{prefix}{Text(change, "element")}", written.GetRawText().Replace("\u0022", "\"", StringComparison.Ordinal), StringComparison.Ordinal);
    }

    [Fact]
    public void A_note_of_an_accompaniment_is_changed_over_its_chords_and_a_chord_that_would_lose_it_is_refused()
    {
        MusicCoreFacade facade = Elise();
        string variant = Text(Call(facade, "drafts.try", $$"""{ {{At}}, "copy": true, "accompaniment": "boogie" }"""), "variant");
        Note first = Saved(facade).FindDraft("d_0001")!.Variants.Single(each => each.Id == variant).Music.Notes[0];

        Edit(facade, $$""" "variant": "{{variant}}", "edit": "change", "note": "{{first.Id}}", "pitch": {{first.Pitch.MidiNumber - 1}} """);

        Assert.Equal(first.Pitch.MidiNumber, Assert.Single(Notes(facade, variant).GetProperty("changed").EnumerateArray()).GetProperty("was").GetProperty("pitch").GetInt32());
        int bar = Saved(facade).FindDraft("d_0001")!.Variants.Single(each => each.Id == variant).Music.Bars.ToList().FindIndex(each => each.Span.Contains(first.Span.Onset));
        Assert.Equal("unavailable", Error(facade, "drafts.try", $$"""{ {{At}}, "variant": "{{variant}}", "chords": [{"bar": {{bar}}}] }"""));
    }

    [Fact]
    public void A_try_that_stands_in_the_piece_is_there_with_its_notes_changed()
    {
        MusicCoreFacade facade = Elise();
        string variant = Text(Call(facade, "drafts.putIn", $$"""{ {{At}}, "variant": "v_0001" }"""), "variant");
        string note = DSharp(facade);

        JsonElement changed = Edit(facade, $$""" "variant": "{{variant}}", "edit": "change", "note": "{{note}}", "pitch": 71 """);

        Assert.False(changed.GetProperty("returned").GetBoolean());
        Assert.Equal(variant, Text(Assert.Single(Call(facade, "drafts.standing", "{}").GetProperty("tries").EnumerateArray()), "variant"));
        Assert.DoesNotContain(note, Ids("""{"written": false}"""));
        Assert.Contains(note, Ids("""{"written": true}"""));

        string[] Ids(string shown) => [.. Call(facade, "roll", shown).GetProperty("ids").EnumerateArray().Select(static id => id.GetString()!)];
    }

    [Fact]
    public void Undo_and_redo_go_back_and_forth_until_another_change_is_made()
    {
        MusicCoreFacade facade = Elise();
        string note = DSharp(facade);
        string variant = Text(Edit(facade, $$""" "edit": "change", "note": "{{note}}", "pitch": 71 """), "variant");
        string of = $$""" "variant": "{{variant}}", """;
        string added = Text(Edit(facade, of + """ "edit": "add", "onset": 960, "length": 120 """), "note");
        Assert.Equal((2, true, false), State(facade, variant));

        Assert.Null(Edit(facade, of + """ "edit": "undo" """).GetProperty("note").GetString());
        Assert.Equal(note, Text(Edit(facade, of + """ "edit": "undo" """), "note"));
        Assert.Equal((0, false, true), State(facade, variant));
        Assert.Equal("unavailable", Error(facade, "drafts.tryNote", $$"""{ {{At}}, {{of}} "edit": "undo" }"""));

        Edit(facade, of + """ "edit": "redo" """);
        Assert.Equal(added, Text(Edit(facade, of + """ "edit": "redo" """), "note"));
        Assert.Equal((2, true, false), State(facade, variant));

        Edit(facade, of + """ "edit": "undo" """);
        Edit(facade, of + $$""" "edit": "remove", "note": "{{note}}" """);
        Assert.Equal((1, true, false), State(facade, variant));

        // At another pace the note put back would stand at another beat.
        Edit(facade, of + """ "edit": "undo" """);
        Edit(facade, of + """ "edit": "undo" """);
        Assert.Equal((0, false, true), State(facade, variant));
        Call(facade, "drafts.try", $$"""{ {{At}}, {{of}} "rhythm": "longer" }""");
        Assert.Equal((0, false, false), State(facade, variant));
        Assert.Equal("unavailable", Error(facade, "drafts.tryNote", $$"""{ {{At}}, {{of}} "edit": "redo" }"""));
    }

    [Fact]
    public void A_try_with_only_its_rhythm_says_why_its_notes_cannot_be_changed()
    {
        MusicCoreFacade facade = Elise();
        string variant = Text(Call(facade, "drafts.try", $$"""{ {{At}}, "rhythmOnly": true }"""), "variant");

        Assert.Contains("Только ритм", Text(Notes(facade, variant), "reason"));
        Assert.Equal((0, false, false), State(facade, variant));
        Assert.Equal("unavailable", Error(facade, "drafts.tryNote", $$"""{ {{At}}, "variant": "{{variant}}", "edit": "add", "onset": 0, "length": 120 }"""));
    }
}